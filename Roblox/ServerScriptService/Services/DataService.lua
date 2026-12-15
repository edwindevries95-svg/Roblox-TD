--[[
	DataService
	Plek in Studio: ServerScriptService > Services > DataService (ModuleScript)

	Taak: bewaren wat een speler houdt tussen potjes (GDD hoofdstuk 12 en 16):
	- Coins
	- welke Guardians je hebt (Owned)
	- je team voor het volgende potje (Loadout, maximaal ProfileConfig.LoadoutSize)
	- het level en de XP van iedere Guardian (Levels, GDD hoofdstuk 7)
	- statistieken (Stats): potjes, overwinningen, hoogste wave en geopende kisten. Ook als
	  speler-attributen StatVictories, StatHighestWave, StatGuardians en StatMatches.
	- hoeveel gratis kisten je vandaag al opende
	- welke Robux-aankopen al verwerkt zijn (zodat niemand iets twee keer krijgt)
	- valuta's (Currencies): Gems, Shards, PrismShards en EventTokens per event (EconomyConfig).
	  Coins staan om historische redenen los in het profiel, maar werken net zo.
	- logboek (Ledger): de laatste transacties, met reden

	Opslag: DataStore ProfileConfig.DataStoreName, sleutel "Player_<UserId>".
	Laden bij binnenkomen, opslaan bij weggaan, bij het afsluiten van de server, iedere
	ProfileConfig.AutosaveInterval seconden en direct na een aankoop.

	Profielversie (ProfileConfig.Version): een ouder profiel wordt bij het laden omgezet door
	ProfileMigrations. Daarvoor wordt het oude profiel één keer als backup bewaard in
	ProfileConfig.BackupDataStoreName ("Player_<UserId>_v<oude versie>"). Is een profiel nieuwer
	dan deze code, dan wordt het nooit opgeslagen (tijdelijk profiel).

	Sessie-lock (ProfileConfig.Session): bij het laden schrijft de server zijn sessie in het
	profiel (Session = { Id, Time }). Iedere autosave ververst de tijd; bij weggaan wordt de lock
	vrijgegeven. Heeft een andere server de lock nog, dan wacht deze server even (die is
	waarschijnlijk nog aan het opslaan). Lukt het binnen WaitSeconds niet, dan krijgt de speler
	een nette melding om zo terug te komen. Een lock die LockExpire seconden niet ververst is
	(gecrashte server), mag overgenomen worden. In Studio mag een Studio-sessie een oude
	Studio-lock altijd overnemen. Neemt een andere server de lock over terwijl je speelt, dan
	stopt deze server met opslaan, zodat er nooit oude gegevens over nieuwe heen gaan.

	Werkt opslaan niet (bijvoorbeeld in Studio zonder "Enable Studio Access to API Services"),
	dan speel je gewoon verder met een tijdelijk profiel. In de Output staat dan een waarschuwing.
	Kon een bestaand profiel niet geladen worden, dan wordt het tijdelijke profiel NOOIT
	opgeslagen, zodat je echte gegevens niet overschreven worden.

	Remotes:
	- ProfileRequest (RemoteFunction): de client vraagt "Get" (alles ophalen),
	  "SetLoadout" (nieuw team, alleen in de lobby) of "LevelUp" (Guardian een level
	  omhoog voor Coins, alleen in de lobby, alleen als zijn XP-balk vol is).
	- ProfileChanged (RemoteEvent, server -> client): stuurt het nieuwe overzicht na iedere wijziging.
	Speler-attributen Coins, Gems, Shards en PrismShards staan altijd gelijk aan het profiel.

	Alleen in Studio (test): zet op de server het speler-attribuut StudioGrant, bijvoorbeeld
	"Gems 100", "Shards -20" of "EventTokens Kerst2026 5". De server voert het uit als een
	gewone transactie en wist het attribuut daarna.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))
local EconomyConfig = require(ModulesFolder:WaitForChild("EconomyConfig"))
local ProfileMigrations = require(ServerScriptService:WaitForChild("Services"):WaitForChild("ProfileMigrations"))
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local Signal = require(ModulesFolder:WaitForChild("Util"):WaitForChild("Signal"))

local LOG_PREFIX = "[DataService]"
local LOAD_RETRIES = 3
local REQUEST_COOLDOWN = 0.3
local MAX_ID_LENGTH = 50
local MAX_PURCHASES_KEPT = 100
local MAX_EVENT_ID_LENGTH = 40
local CLOSE_TIMEOUT = 25 -- seconden die BindToClose maximaal wacht op het opslaan

local DataService = {}

-- Vuurt als het profiel van een speler geladen is. Argument: player
DataService.ProfileLoaded = Signal.new()

local initialized = false
local dataStore: DataStore? = nil
local backupStore: DataStore? = nil
-- Unieke naam van deze server-sessie (voor de sessie-lock).
local SESSION_ID = HttpService:GenerateGUID(false)
local profiles: { [Player]: any } = {}
local lastRequest: { [Player]: number } = {}
local changedRemote: RemoteEvent

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

local function today(): string
	return os.date("!%Y-%m-%d") :: string
end

-- Aantal seconden (Unix-tijd) van de volgende UTC-middernacht: dan komen de gratis kisten terug.
local function nextDayStart(): number
	local now = os.time()
	return now - now % 86400 + 86400
end

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in pairs(value) do
		copy[key] = deepCopy(inner)
	end
	return copy
end

local function isStudio(): boolean
	return RunService:IsStudio()
end

-- De lock die deze server in het profiel schrijft.
local function makeLock()
	return { Id = SESSION_ID, Job = game.JobId, Time = os.time(), Studio = isStudio() }
end

-- Mag deze server een profiel met deze lock overnemen?
local function canTakeLock(lock): boolean
	if type(lock) ~= "table" then
		return true
	end
	if lock.Id == SESSION_ID then
		return true
	end
	local age = os.time() - (tonumber(lock.Time) or 0)
	if age > ProfileConfig.Session.LockExpire then
		return true -- niet meer ververst: die server is weg
	end
	if isStudio() and lock.Studio == true then
		return true -- Studio-test: een vorige Play-sessie
	end
	return false
end

-- Een geldig, geheel getal tussen 0 en max.
local function cleanAmount(value, max: number): number
	local number = tonumber(value) or 0
	if number ~= number or number < 0 then
		return 0
	end
	return math.min(math.floor(number), max)
end

local function newCurrencies()
	local currencies = {}
	for id, info in pairs(EconomyConfig.Currencies) do
		if id ~= "Coins" then
			currencies[id] = if info.PerEvent then {} else info.Start or 0
		end
	end
	return currencies
end

local function newProfile()
	local owned = {}
	for _, id in ipairs(ProfileConfig.StarterGuardians) do
		owned[id] = true
	end
	return {
		Version = ProfileConfig.Version,
		Coins = ProfileConfig.StartCoins,
		Owned = owned,
		Loadout = table.clone(ProfileConfig.StarterGuardians),
		FreeBoxes = { Day = today(), Used = {} },
		Purchases = {},
		Stats = { BoxesOpened = 0, MatchesPlayed = 0, Victories = 0, HighestWave = 0 },
		Levels = {}, -- [guardianId] = { Level = 1, XP = 0 }
		Currencies = newCurrencies(), -- Gems, Shards, PrismShards, EventTokens = { [eventId] = n }
		Ledger = {}, -- laatste transacties: { T = tijd, C = valuta, A = verschil, B = saldo, R = reden }
	}
end

-- Zorgt dat een level-record klopt (geen onzin uit een oud of kapot profiel).
local function cleanLevel(entry)
	if type(entry) ~= "table" then
		return { Level = 1, XP = 0 }
	end
	local level = tonumber(entry.Level) or 1
	if level ~= level then
		level = 1
	end
	level = math.clamp(math.floor(level), 1, ProfileConfig.Levels.MaxLevel)
	local xp = tonumber(entry.XP) or 0
	if xp ~= xp or xp < 0 then
		xp = 0
	end
	-- Niet meer XP bewaren dan nodig voor het volgende level.
	xp = math.min(math.floor(xp), ProfileConfig.GetXPToNext(level))
	return { Level = level, XP = xp }
end

-- Alleen in Studio: test-Guardians (GuardianConfig.StudioTest) vrijspelen. Ze worden niet
-- opgeslagen (zie serialize) en tellen niet mee voor de ranglijst (zie countOwned).
local function applyStudioUnlocks(data)
	data._StudioUnlocked = {}
	for _, id in ipairs(GuardianConfig.GetStudioTestUnlocks()) do
		if not data.Owned[id] then
			data.Owned[id] = true
			data._StudioUnlocked[id] = true
		end
	end
end

-- Vult ontbrekende velden aan (bijvoorbeeld na een nieuwe versie) en haalt onzin weg.
local function reconcile(data)
	local fresh = newProfile()
	if type(data) ~= "table" then
		return fresh
	end
	for key, value in pairs(fresh) do
		if type(data[key]) ~= type(value) then
			data[key] = value
		end
	end
	if data.Coins ~= data.Coins or data.Coins < 0 then
		data.Coins = 0
	end
	data.Coins = math.floor(data.Coins)
	-- Starters heb je altijd.
	for _, id in ipairs(ProfileConfig.StarterGuardians) do
		data.Owned[id] = true
	end
	-- Guardians die niet (meer) bestaan uit het team halen.
	local cleanLoadout = {}
	local seen = {}
	for _, id in ipairs(data.Loadout) do
		if type(id) == "string" and GuardianConfig.Guardians[id] and data.Owned[id] and not seen[id] and #cleanLoadout < ProfileConfig.LoadoutSize then
			seen[id] = true
			table.insert(cleanLoadout, id)
		end
	end
	if #cleanLoadout == 0 then
		cleanLoadout = table.clone(ProfileConfig.StarterGuardians)
	end
	data.Loadout = cleanLoadout
	local cleanLevels = {}
	-- Ook levels van Guardians die (tijdelijk) niet in GuardianConfig staan blijven bewaard:
	-- Guardian-ID's zijn permanent, dus een Guardian die terugkomt heeft zijn voortgang nog.
	for id, entry in pairs(data.Levels) do
		if type(id) == "string" and #id <= MAX_ID_LENGTH then
			cleanLevels[id] = cleanLevel(entry)
		end
	end
	data.Levels = cleanLevels
	-- Statistieken: altijd hele getallen van 0 of meer (ook in oude profielen zonder deze velden).
	for key in pairs(fresh.Stats) do
		local value = tonumber(data.Stats[key]) or 0
		if value ~= value or value < 0 then
			value = 0
		end
		data.Stats[key] = math.floor(value)
	end
	-- Valuta's: alleen bekende valuta's, altijd hele getallen van 0 tot het maximum.
	local currencies = {}
	for id, info in pairs(EconomyConfig.Currencies) do
		if id ~= "Coins" then
			local stored = data.Currencies[id]
			if info.PerEvent then
				local perEvent = {}
				if type(stored) == "table" then
					for eventId, amount in pairs(stored) do
						if type(eventId) == "string" and #eventId <= MAX_EVENT_ID_LENGTH then
							perEvent[eventId] = cleanAmount(amount, info.Max)
						end
					end
				end
				currencies[id] = perEvent
			else
				currencies[id] = cleanAmount(stored, info.Max)
			end
		end
	end
	data.Currencies = currencies
	data.Coins = math.min(data.Coins, EconomyConfig.Currencies.Coins.Max)
	-- Logboek: alleen tabellen, en niet meer dan Keep.
	local ledger = {}
	for _, entry in ipairs(data.Ledger) do
		if type(entry) == "table" then
			table.insert(ledger, entry)
		end
	end
	while #ledger > EconomyConfig.Ledger.Keep do
		table.remove(ledger, 1)
	end
	data.Ledger = ledger
	data.Session = nil -- de lock houdt de DataService zelf bij
	data.Version = ProfileConfig.Version
	return data
end

local function resetFreeBoxesIfNewDay(data)
	if data.FreeBoxes.Day ~= today() then
		data.FreeBoxes = { Day = today(), Used = {} }
	end
end

-- Coins, Gems, Shards en PrismShards als speler-attributen (voor HUD en schermen).
local function publishCoins(player: Player, data)
	player:SetAttribute("Coins", data.Coins)
	for id, info in pairs(EconomyConfig.Currencies) do
		if id ~= "Coins" and not info.PerEvent then
			player:SetAttribute(id, data.Currencies[id])
		end
	end
end

local function countOwned(data): number
	local count = 0
	local studioUnlocked = data._StudioUnlocked or {}
	for id in pairs(data.Owned) do
		-- Test-Guardians uit Studio tellen niet mee voor de ranglijst.
		if GuardianConfig.Guardians[id] and not studioUnlocked[id] then
			count += 1
		end
	end
	return count
end

-- Statistieken als speler-attributen, zodat de client "Mijn scores" kan tonen.
local function publishStats(player: Player, data)
	player:SetAttribute("StatVictories", data.Stats.Victories)
	player:SetAttribute("StatHighestWave", data.Stats.HighestWave)
	player:SetAttribute("StatGuardians", countOwned(data))
	player:SetAttribute("StatMatches", data.Stats.MatchesPlayed)
end

local function makeSnapshot(player: Player, data)
	resetFreeBoxesIfNewDay(data)
	local owned = {}
	for id in pairs(data.Owned) do
		if GuardianConfig.Guardians[id] then
			table.insert(owned, id)
		end
	end
	local levels = {}
	for _, id in ipairs(owned) do
		local entry = data.Levels[id] or { Level = 1, XP = 0 }
		levels[id] = { Level = entry.Level, XP = entry.XP }
	end
	return {
		Coins = data.Coins,
		Owned = owned,
		Levels = levels,
		Loadout = table.clone(data.Loadout),
		LoadoutSize = ProfileConfig.LoadoutSize,
		FreeUsed = table.clone(data.FreeBoxes.Used),
		Currencies = deepCopy(data.Currencies),
		NextFreeReset = nextDayStart(),
		Saving = dataStore ~= nil and not data._NoSave,
	}
end

local function serialize(data)
	local copy = {}
	for key, value in pairs(data) do
		if string.sub(key, 1, 1) ~= "_" then
			copy[key] = value
		end
	end
	-- Test-Guardians uit Studio worden niet opgeslagen.
	if type(data._StudioUnlocked) == "table" and next(data._StudioUnlocked) and type(data.Owned) == "table" then
		local owned = {}
		for id, value in pairs(data.Owned) do
			if not data._StudioUnlocked[id] then
				owned[id] = value
			end
		end
		copy.Owned = owned
	end
	return copy
end

local function profileKey(player: Player): string
	return "Player_" .. player.UserId
end

-- Bewaart het profiel van voor een omzetting, één keer per oude versie. Mislukt dit, dan gaat
-- het laden gewoon door: de omzetting gooit niets weg (zie ProfileMigrations).
local function backupOldProfile(player: Player, data, fromVersion: number)
	if not backupStore or type(data) ~= "table" or data.Coins == nil then
		return
	end
	local copy = deepCopy(data)
	copy.Session = nil
	local key = string.format("%s_v%d", profileKey(player), fromVersion)
	for attempt = 1, 2 do
		local ok, err = pcall(function()
			(backupStore :: DataStore):UpdateAsync(key, function(existing)
				if existing ~= nil then
					return nil -- er is al een backup van deze versie: niet overschrijven
				end
				return copy
			end)
		end)
		if ok then
			print(string.format("%s Backup van het profiel van %s (versie %d) bewaard", LOG_PREFIX, player.Name, fromVersion))
			return
		end
		warn(LOG_PREFIX, string.format("Backup mislukt voor %s (poging %d): %s", player.Name, attempt, tostring(err)))
		task.wait(attempt)
	end
end

-- Probeert het profiel te laden en de sessie-lock te nemen (één poging, atomair met UpdateAsync).
-- Geeft: status ("ok", "locked" of "error"), opgeslagen data (nil = nieuwe speler), foutmelding
local function tryLoadAndLock(player: Player)
	local status, stored = "error", nil
	local ok, err = pcall(function()
		(dataStore :: DataStore):UpdateAsync(profileKey(player), function(old)
			local lock = if type(old) == "table" then old.Session else nil
			if not canTakeLock(lock) then
				status, stored = "locked", nil
				return nil -- niets schrijven
			end
			status = "ok"
			stored = deepCopy(old)
			local record = if type(old) == "table" then old else {}
			record.Session = makeLock()
			return record
		end)
	end)
	if not ok then
		return "error", nil, err
	end
	if type(stored) == "table" then
		stored.Session = nil
	end
	return status, stored, nil
end

-- Geeft alleen de sessie-lock vrij (als hij nog van deze server is), zonder gegevens te schrijven.
local function releaseLockOnly(player: Player)
	if not dataStore then
		return
	end
	pcall(function()
		(dataStore :: DataStore):UpdateAsync(profileKey(player), function(old)
			if type(old) == "table" and type(old.Session) == "table" and old.Session.Id == SESSION_ID then
				old.Session = nil
				return old
			end
			return nil
		end)
	end)
end

local function load(player: Player)
	local data = nil
	local noSave = false
	local hasLock = false
	if dataStore then
		local session = ProfileConfig.Session
		local started = os.clock()
		local errors = 0
		while player.Parent do
			local status, stored, err = tryLoadAndLock(player)
			if status == "ok" then
				data = stored
				hasLock = true
				break
			elseif status == "locked" then
				if os.clock() - started >= session.WaitSeconds then
					print(LOG_PREFIX, player.Name, "heeft nog een actieve sessie op een andere server")
					player:Kick("Je gegevens worden nog opgeslagen op een andere server. Wacht een minuut en kom dan terug.")
					return
				end
				print(LOG_PREFIX, player.Name, "zijn profiel is nog in gebruik op een andere server, even wachten...")
				task.wait(session.RetryInterval)
			else
				errors += 1
				warn(LOG_PREFIX, string.format("Laden mislukt voor %s (poging %d): %s", player.Name, errors, tostring(err)))
				if errors >= LOAD_RETRIES then
					noSave = true
					warn(LOG_PREFIX, player.Name, "speelt met een tijdelijk profiel. Er wordt niets opgeslagen om je echte gegevens te beschermen.")
					break
				end
				task.wait(2 ^ (errors - 1)) -- 1, 2, 4 seconden
			end
		end
	end
	if player.Parent == nil then
		if hasLock then
			releaseLockOnly(player) -- weg tijdens het laden: lock niet laten hangen
		end
		return
	end

	-- Oude versie? Eerst een backup, dan omzetten.
	if type(data) == "table" and not noSave then
		local fromVersion = ProfileMigrations.GetVersion(data)
		if fromVersion < ProfileConfig.Version then
			backupOldProfile(player, data, fromVersion)
		end
		local ok, _, message = ProfileMigrations.Run(data, ProfileConfig.Version)
		if not ok then
			noSave = true
			warn(LOG_PREFIX, player.Name, "speelt met een tijdelijk profiel (" .. tostring(message) .. "). Er wordt niets opgeslagen.")
		elseif fromVersion < ProfileConfig.Version then
			print(string.format("%s Profiel van %s omgezet van versie %d naar %d", LOG_PREFIX, player.Name, fromVersion, ProfileConfig.Version))
		end
	end
	if player.Parent == nil then
		if hasLock then
			releaseLockOnly(player)
		end
		return
	end

	-- Ook een tijdelijk profiel krijgt de echte gegevens te zien; het wordt alleen nooit opgeslagen.
	local profile = reconcile(data)
	applyStudioUnlocks(profile)
	profile._NoSave = noSave
	profile._HasLock = hasLock
	profiles[player] = profile
	publishCoins(player, profile)
	publishStats(player, profile)
	DataService.ProfileLoaded:Fire(player)
	DataService.PushSnapshot(player)
	print(string.format("%s Profiel van %s geladen: %d Coins, %d Gems, %d Guardians", LOG_PREFIX, player.Name, profile.Coins, profile.Currencies.Gems or 0, #makeSnapshot(player, profile).Owned))
end

-- De lock is van een andere server: niet meer opslaan en de speler netjes laten opnieuw joinen.
local function onLockLost(player: Player, profile)
	if profile._LockLost then
		return
	end
	profile._LockLost = true
	profile._NoSave = true
	warn(LOG_PREFIX, player.Name, "is op een andere server ingelogd; deze server slaat niets meer op")
	task.defer(function()
		if player.Parent then
			player:Kick("Je bent op een andere server verder gegaan.")
		end
	end)
end

-- Eén schrijfpoging. Geeft (gelukt, foutmelding).
local function writeProfile(player: Player, profile, release: boolean): (boolean, string?)
	local snapshot = serialize(profile)
	local lost = false
	local ok, err = pcall(function()
		(dataStore :: DataStore):UpdateAsync(profileKey(player), function(old)
			local lock = if type(old) == "table" then old.Session else nil
			if type(lock) ~= "table" or lock.Id ~= SESSION_ID then
				lost = true
				return nil -- een andere server heeft dit profiel: niets overschrijven
			end
			lost = false
			local record = deepCopy(snapshot)
			record.Session = if release then nil else makeLock()
			return record
		end)
	end)
	if not ok then
		return false, tostring(err)
	end
	if lost then
		onLockLost(player, profile)
		return false, "lock kwijt"
	end
	return true, nil
end

-- Slaat het profiel op. Geeft true als het gelukt is (of als opslaan uit staat in Studio).
-- Geeft false als opslaan echt mislukte; gebruik dat bij aankopen.
-- release = true: de speler gaat weg, geef de sessie-lock vrij (met extra pogingen).
function DataService.Save(player: Player, release: boolean?): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if not dataStore then
		return true
	end
	-- Wacht als er al een opslag van dit profiel bezig is (bijvoorbeeld autosave en weggaan tegelijk).
	while profile._Saving do
		task.wait(0.1)
	end
	if profile._Released then
		return true
	end
	if profile._NoSave then
		-- Tijdelijk profiel: nooit opslaan. Wel een eventuele lock vrijgeven.
		if release and profile._HasLock and not profile._LockLost then
			profile._Saving = true
			releaseLockOnly(player)
			profile._Saving = false
			profile._Released = true
		end
		return false
	end

	profile._Saving = true
	local attempts = if release then ProfileConfig.Session.SaveRetries else 1
	local ok, err = false, nil
	for attempt = 1, attempts do
		ok, err = writeProfile(player, profile, release == true)
		if ok or profile._LockLost then
			break
		end
		if attempt < attempts then
			task.wait(attempt)
		end
	end
	profile._Saving = false
	if ok and release then
		profile._Released = true
	end
	if not ok and not profile._LockLost then
		warn(LOG_PREFIX, "Opslaan mislukt voor", player.Name, err)
	end
	return ok
end

function DataService.GetProfile(player: Player)
	return profiles[player]
end

-- Stuurt het actuele overzicht naar de client.
function DataService.PushSnapshot(player: Player)
	local profile = profiles[player]
	if profile and changedRemote then
		changedRemote:FireClient(player, makeSnapshot(player, profile))
	end
end

--------------------------------------------------------------------------------
-- Valuta's (EconomyConfig). Alleen de server roept deze functies aan.
--------------------------------------------------------------------------------

local function validEventId(eventId): boolean
	return type(eventId) == "string" and #eventId >= 1 and #eventId <= MAX_EVENT_ID_LENGTH and string.match(eventId, "^[%w_]+$") ~= nil
end

local function readBalance(profile, currencyId: string, eventId: string?): number
	if currencyId == "Coins" then
		return profile.Coins
	end
	local info = EconomyConfig.Currencies[currencyId]
	if info.PerEvent then
		return profile.Currencies[currencyId][eventId :: string] or 0
	end
	return profile.Currencies[currencyId] or 0
end

local function writeBalance(profile, currencyId: string, eventId: string?, value: number)
	if currencyId == "Coins" then
		profile.Coins = value
	elseif EconomyConfig.Currencies[currencyId].PerEvent then
		profile.Currencies[currencyId][eventId :: string] = value
	else
		profile.Currencies[currencyId] = value
	end
end

-- Verandert een valuta met `delta` (positief = erbij, negatief = eraf). De enige plek waar
-- saldo's veranderen. Geeft (gelukt, werkelijk verschil, bericht).
local function changeCurrency(player: Player, currencyId: any, delta: any, reason: any, eventId: any): (boolean, number, string?)
	local profile = profiles[player]
	if not profile then
		return false, 0, "Je gegevens worden nog geladen."
	end
	local info = type(currencyId) == "string" and EconomyConfig.Currencies[currencyId]
	if not info then
		return false, 0, "Onbekende valuta."
	end
	if info.PerEvent then
		if not validEventId(eventId) then
			return false, 0, "Onbekend event."
		end
	else
		eventId = nil
	end
	if type(delta) ~= "number" or delta ~= delta or math.abs(delta) == math.huge then
		return false, 0, "Ongeldig bedrag."
	end
	delta = if delta >= 0 then math.floor(delta) else -math.floor(-delta)
	if delta == 0 then
		return true, 0, nil
	end
	local balance = readBalance(profile, currencyId, eventId)
	if delta < 0 and balance < -delta then
		return false, 0, string.format("Je hebt %d %s nodig.", -delta, info.DisplayName)
	end
	local newBalance = math.clamp(balance + delta, 0, info.Max)
	local actual = newBalance - balance
	if actual == 0 then
		return true, 0, nil -- al op het maximum
	end
	writeBalance(profile, currencyId, eventId, newBalance)

	-- Logboek
	local label = if eventId then currencyId .. ":" .. eventId else currencyId
	local why = string.sub(tostring(reason or "?"), 1, EconomyConfig.MaxReasonLength)
	table.insert(profile.Ledger, { T = os.time(), C = label, A = actual, B = newBalance, R = why })
	while #profile.Ledger > EconomyConfig.Ledger.Keep do
		table.remove(profile.Ledger, 1)
	end
	if EconomyConfig.Ledger.PrintToOutput then
		print(string.format("%s %s: %+d %s (%s), totaal %d", LOG_PREFIX, player.Name, actual, info.DisplayName .. (if eventId then " " .. eventId else ""), why, newBalance))
	end
	publishCoins(player, profile)
	DataService.PushSnapshot(player)
	return true, actual, nil
end

-- Saldo van een valuta (0 als er geen profiel is). eventId alleen voor EventTokens.
function DataService.GetCurrency(player: Player, currencyId: string, eventId: string?): number
	local profile = profiles[player]
	if not profile or not EconomyConfig.Currencies[currencyId] then
		return 0
	end
	if EconomyConfig.Currencies[currencyId].PerEvent and not validEventId(eventId) then
		return 0
	end
	return readBalance(profile, currencyId, eventId)
end

-- Geeft valuta. Geeft true als het gelukt is. reason komt in het logboek (bijvoorbeeld "Victory").
function DataService.AddCurrency(player: Player, currencyId: string, amount: number, reason: string?, eventId: string?): boolean
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return false
	end
	local ok = changeCurrency(player, currencyId, amount, reason, eventId)
	return ok
end

-- Betaalt valuta als de speler genoeg heeft. Geeft (gelukt, bericht).
function DataService.TrySpendCurrency(player: Player, currencyId: string, amount: number, reason: string?, eventId: string?): (boolean, string?)
	if type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false, "Ongeldig bedrag."
	end
	local ok, _, message = changeCurrency(player, currencyId, -amount, reason, eventId)
	return ok, message
end

-- Het logboek (kopie), nieuwste achteraan. Voor controle en tests.
function DataService.GetLedger(player: Player)
	local profile = profiles[player]
	return if profile then deepCopy(profile.Ledger) else {}
end

-- Coins: dezelfde functies als voorheen, nu via het valutasysteem (met logboek).
function DataService.GetCoins(player: Player): number
	return DataService.GetCurrency(player, "Coins")
end

function DataService.AddCoins(player: Player, amount: number, reason: string?)
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return
	end
	changeCurrency(player, "Coins", amount, reason)
end

-- Betaalt Coins als de speler genoeg heeft. Geeft true als het gelukt is.
function DataService.TrySpendCoins(player: Player, amount: number, reason: string?): boolean
	local ok = DataService.TrySpendCurrency(player, "Coins", amount, reason)
	return ok
end

function DataService.Owns(player: Player, guardianId: string): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.Owned[guardianId] == true
end

-- Geeft een Guardian. Geeft true als hij nieuw is, false als de speler hem al had.
function DataService.GrantGuardian(player: Player, guardianId: string): boolean
	local profile = profiles[player]
	if not profile or not GuardianConfig.Guardians[guardianId] then
		return false
	end
	-- Een test-Guardian uit Studio die je echt krijgt, is vanaf nu echt van jou.
	if profile._StudioUnlocked and profile._StudioUnlocked[guardianId] then
		profile._StudioUnlocked[guardianId] = nil
		return true
	end
	if profile.Owned[guardianId] then
		return false
	end
	profile.Owned[guardianId] = true
	-- Nog plek in het team? Zet hem er meteen in.
	if #profile.Loadout < ProfileConfig.LoadoutSize then
		table.insert(profile.Loadout, guardianId)
	end
	publishStats(player, profile)
	DataService.PushSnapshot(player)
	return true
end

-- Zit deze Guardian in het team van de speler? Zonder profiel (nog niet geladen) tellen de starters.
function DataService.IsInLoadout(player: Player, guardianId: string): boolean
	local profile = profiles[player]
	local loadout = if profile then profile.Loadout else ProfileConfig.StarterGuardians
	return table.find(loadout, guardianId) ~= nil
end

function DataService.GetLoadout(player: Player): { string }
	local profile = profiles[player]
	return table.clone(if profile then profile.Loadout else ProfileConfig.StarterGuardians)
end

-- Nieuw team. Geeft (gelukt, bericht).
function DataService.SetLoadout(player: Player, list: any): (boolean, string)
	local profile = profiles[player]
	if not profile then
		return false, "Je gegevens worden nog geladen."
	end
	if type(list) ~= "table" or #list < 1 or #list > ProfileConfig.LoadoutSize then
		return false, string.format("Kies 1 tot %d Guardians.", ProfileConfig.LoadoutSize)
	end
	local clean = {}
	for index = 1, #list do
		local id = list[index]
		if type(id) ~= "string" or #id > MAX_ID_LENGTH or not GuardianConfig.Guardians[id] then
			return false, "Ongeldig verzoek."
		end
		if not profile.Owned[id] then
			return false, "Die Guardian heb je nog niet."
		end
		if table.find(clean, id) then
			return false, "Iedere Guardian maar één keer."
		end
		table.insert(clean, id)
	end
	profile.Loadout = clean
	DataService.PushSnapshot(player)
	return true, "Team opgeslagen."
end

-- Level van een Guardian (1 als hij nog geen XP heeft gehad of het profiel er niet is).
function DataService.GetGuardianLevel(player: Player, guardianId: string): number
	local profile = profiles[player]
	local entry = profile and profile.Levels[guardianId]
	return if entry then entry.Level else 1
end

-- Geeft XP aan een Guardian die de speler heeft. De XP stopt bij een volle balk:
-- daarna moet de speler eerst een level omhoog. Geeft de XP terug die echt is bijgeschreven.
function DataService.AddXP(player: Player, guardianId: string, amount: number): number
	local profile = profiles[player]
	if not profile or not profile.Owned[guardianId] or type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	local entry = cleanLevel(profile.Levels[guardianId])
	local room = ProfileConfig.GetXPToNext(entry.Level) - entry.XP
	if entry.Level >= ProfileConfig.Levels.MaxLevel then
		room = 0
	end
	local added = math.clamp(math.floor(amount), 0, math.max(0, room))
	entry.XP += added
	profile.Levels[guardianId] = entry
	return added
end

-- Guardian een level omhoog. Kan als de XP-balk vol is en de speler genoeg Coins heeft.
-- Geeft (gelukt, bericht).
function DataService.TryLevelUp(player: Player, guardianId: string): (boolean, string)
	local profile = profiles[player]
	if not profile then
		return false, "Je gegevens worden nog geladen."
	end
	if type(guardianId) ~= "string" or #guardianId > MAX_ID_LENGTH or not GuardianConfig.Guardians[guardianId] then
		return false, "Ongeldig verzoek."
	end
	if not profile.Owned[guardianId] then
		return false, "Die Guardian heb je nog niet."
	end
	local entry = cleanLevel(profile.Levels[guardianId])
	if entry.Level >= ProfileConfig.Levels.MaxLevel then
		return false, string.format("Level %d is het maximum (Awakening komt later).", ProfileConfig.Levels.MaxLevel)
	end
	local needed = ProfileConfig.GetXPToNext(entry.Level)
	if entry.XP < needed then
		return false, string.format("Nog %d XP nodig. Speel potjes met deze Guardian in je team.", needed - entry.XP)
	end
	local newLevel = entry.Level + 1
	local cost = ProfileConfig.GetLevelCost(newLevel)
	if profile.Coins < cost then
		return false, string.format("Je hebt %d Coins nodig.", cost)
	end
	if not changeCurrency(player, "Coins", -cost, "level " .. guardianId) then
		return false, string.format("Je hebt %d Coins nodig.", cost)
	end
	entry.Level = newLevel
	entry.XP = 0
	profile.Levels[guardianId] = entry
	DataService.PushSnapshot(player)
	local name = GuardianConfig.Guardians[guardianId].DisplayName
	print(string.format("%s %s: %s naar level %d voor %d Coins", LOG_PREFIX, player.Name, name, newLevel, cost))
	return true, string.format("%s is nu level %d!", name, newLevel)
end

-- Gratis kisten: hoeveel heeft de speler vandaag nog over?
function DataService.GetFreeLeft(player: Player, boxId: string, perDay: number): number
	local profile = profiles[player]
	if not profile then
		return 0
	end
	resetFreeBoxesIfNewDay(profile)
	return math.max(0, perDay - (profile.FreeBoxes.Used[boxId] or 0))
end

function DataService.UseFree(player: Player, boxId: string, perDay: number): boolean
	if DataService.GetFreeLeft(player, boxId, perDay) <= 0 then
		return false
	end
	local profile = profiles[player]
	profile.FreeBoxes.Used[boxId] = (profile.FreeBoxes.Used[boxId] or 0) + 1
	return true
end

-- Robux-aankopen: is dit PurchaseId al verwerkt?
function DataService.HasPurchase(player: Player, purchaseId: string): boolean
	local profile = profiles[player]
	return profile ~= nil and table.find(profile.Purchases, purchaseId) ~= nil
end

function DataService.RecordPurchase(player: Player, purchaseId: string)
	local profile = profiles[player]
	if not profile then
		return
	end
	table.insert(profile.Purchases, purchaseId)
	while #profile.Purchases > MAX_PURCHASES_KEPT do
		table.remove(profile.Purchases, 1)
	end
end

function DataService.CountBoxOpened(player: Player)
	local profile = profiles[player]
	if profile then
		profile.Stats.BoxesOpened = (profile.Stats.BoxesOpened or 0) + 1
	end
end

-- Na ieder potje (MatchService): telt het potje, een overwinning en de hoogste wave.
-- wavesCleared = aantal gehaalde waves in dit potje.
function DataService.RecordMatch(player: Player, result: string, wavesCleared: number)
	local profile = profiles[player]
	if not profile or type(wavesCleared) ~= "number" or wavesCleared ~= wavesCleared then
		return
	end
	local stats = profile.Stats
	stats.MatchesPlayed += 1
	if result == "Victory" then
		stats.Victories += 1
	end
	stats.HighestWave = math.max(stats.HighestWave, math.clamp(math.floor(wavesCleared), 0, 1000))
	publishStats(player, profile)
end

-- De cijfers voor de ranglijsten: { Victories, HighestWave, Guardians }, of nil zonder profiel.
-- Saveable = false bij een tijdelijk profiel (dan niet op de ranglijst zetten).
function DataService.GetLeaderboardStats(player: Player)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	return {
		Victories = profile.Stats.Victories,
		HighestWave = profile.Stats.HighestWave,
		Guardians = countOwned(profile),
		Saveable = not profile._NoSave,
	}
end

-- Wacht tot het profiel geladen is (maximaal `timeout` seconden).
function DataService.WaitForProfile(player: Player, timeout: number?)
	local waited = 0
	while not profiles[player] and player.Parent and waited < (timeout or 15) do
		waited += task.wait(0.1)
	end
	return profiles[player]
end

-- True als opslaan werkt (DataStore bereikbaar).
function DataService.IsSaving(): boolean
	return dataStore ~= nil
end

-- Alleen in Studio: speler-attribuut StudioGrant uitvoeren ("Gems 100", "Shards -20",
-- "EventTokens Kerst2026 5"). Voor tests van het valutasysteem; werkt niet in een live game.
function DataService._StudioGrant(player: Player)
	local command = player:GetAttribute("StudioGrant")
	if not isStudio() or type(command) ~= "string" or command == "" then
		return
	end
	player:SetAttribute("StudioGrant", nil)
	local currencyId, a, b = string.match(command, "^%s*(%a+)%s+(%S+)%s*(%S*)%s*$")
	local eventId, amountText = nil, a
	if b and b ~= "" then
		eventId, amountText = a, b
	end
	local amount = tonumber(amountText)
	if not currencyId or not amount then
		warn(LOG_PREFIX, "StudioGrant: gebruik bijvoorbeeld \"Gems 100\" of \"EventTokens Kerst2026 5\"")
		return
	end
	if not DataService.WaitForProfile(player, 10) then
		return
	end
	local ok, _, message = changeCurrency(player, currencyId, amount, "Studio-test", eventId)
	if not ok then
		warn(LOG_PREFIX, "StudioGrant geweigerd:", message)
	end
end

-- Eén keer aanroepen bij het opstarten van de server, vóór GuardianService.Init.
function DataService.Init()
	if initialized then
		return
	end
	initialized = true

	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(ProfileConfig.DataStoreName)
	end)
	if ok and result then
		dataStore = result
		local backupOk, backupResult = pcall(function()
			return DataStoreService:GetDataStore(ProfileConfig.BackupDataStoreName)
		end)
		if backupOk and backupResult then
			backupStore = backupResult
		end
	else
		warn(LOG_PREFIX, "Opslaan staat uit (geen DataStore):", tostring(result), "- In Studio: Game Settings > Security > Enable Studio Access to API Services, en publiceer de game eerst.")
	end

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	changedRemote = Instance.new("RemoteEvent")
	changedRemote.Name = "ProfileChanged"
	changedRemote.Parent = remotes
	local requestRemote = Instance.new("RemoteFunction")
	requestRemote.Name = "ProfileRequest"
	requestRemote.Parent = remotes

	requestRemote.OnServerInvoke = function(player: Player, action, payload)
		local now = os.clock()
		if lastRequest[player] and now - lastRequest[player] < REQUEST_COOLDOWN then
			return false, "Even wachten."
		end
		lastRequest[player] = now
		local profile = DataService.WaitForProfile(player, 10)
		if not profile then
			return false, "Je gegevens worden nog geladen."
		end
		if action == "Get" then
			return true, makeSnapshot(player, profile)
		elseif action == "SetLoadout" then
			if player:GetAttribute("Location") == "Arena" then
				return false, "Je team kies je in de lobby."
			end
			local success, message = DataService.SetLoadout(player, payload)
			return success, message
		elseif action == "LevelUp" then
			if player:GetAttribute("Location") == "Arena" then
				return false, "Level-ups doe je in de lobby."
			end
			local success, message = DataService.TryLevelUp(player, payload)
			return success, message
		end
		return false, "Ongeldig verzoek."
	end

	local function onPlayerAdded(player: Player)
		task.spawn(load, player)
		if isStudio() then
			player:GetAttributeChangedSignal("StudioGrant"):Connect(function()
				DataService._StudioGrant(player)
			end)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
		DataService.Save(player, true) -- opslaan en de sessie-lock vrijgeven
		profiles[player] = nil
	end)

	-- Server stopt: iedereen tegelijk opslaan (Roblox geeft maximaal 30 seconden).
	game:BindToClose(function()
		local pending = 0
		for _, player in ipairs(Players:GetPlayers()) do
			if profiles[player] then
				pending += 1
				task.spawn(function()
					DataService.Save(player, true)
					pending -= 1
				end)
			end
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < CLOSE_TIMEOUT do
			task.wait(0.1)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(ProfileConfig.AutosaveInterval)
			for _, player in ipairs(Players:GetPlayers()) do
				task.spawn(DataService.Save, player)
			end
		end
	end)
end

return DataService
