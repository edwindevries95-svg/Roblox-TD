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

	Opslag: DataStore ProfileConfig.DataStoreName, sleutel "Player_<UserId>".
	Laden bij binnenkomen, opslaan bij weggaan, bij het afsluiten van de server, iedere
	ProfileConfig.AutosaveInterval seconden en direct na een aankoop.

	Werkt opslaan niet (bijvoorbeeld in Studio zonder "Enable Studio Access to API Services"),
	dan speel je gewoon verder met een tijdelijk profiel. In de Output staat dan een waarschuwing.
	Kon een bestaand profiel niet geladen worden, dan wordt het tijdelijke profiel NOOIT
	opgeslagen, zodat je echte gegevens niet overschreven worden.

	Remotes:
	- ProfileRequest (RemoteFunction): de client vraagt "Get" (alles ophalen),
	  "SetLoadout" (nieuw team, alleen in de lobby) of "LevelUp" (Guardian een level
	  omhoog voor Coins, alleen in de lobby, alleen als zijn XP-balk vol is).
	- ProfileChanged (RemoteEvent, server -> client): stuurt het nieuwe overzicht na iedere wijziging.
	Het speler-attribuut Coins staat altijd gelijk aan je Coins (voor de HUD).

	Nog niet gebouwd (GDD): sessie-locking (ProfileStore). Dat is pas nodig voor trading.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local Signal = require(ModulesFolder:WaitForChild("Util"):WaitForChild("Signal"))

local LOG_PREFIX = "[DataService]"
local LOAD_RETRIES = 3
local REQUEST_COOLDOWN = 0.3
local MAX_ID_LENGTH = 50
local MAX_PURCHASES_KEPT = 100

local DataService = {}

-- Vuurt als het profiel van een speler geladen is. Argument: player
DataService.ProfileLoaded = Signal.new()

local initialized = false
local dataStore: DataStore? = nil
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
	for id, entry in pairs(data.Levels) do
		if type(id) == "string" and GuardianConfig.Guardians[id] then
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
	data.Version = ProfileConfig.Version
	return data
end

local function resetFreeBoxesIfNewDay(data)
	if data.FreeBoxes.Day ~= today() then
		data.FreeBoxes = { Day = today(), Used = {} }
	end
end

local function publishCoins(player: Player, data)
	player:SetAttribute("Coins", data.Coins)
end

local function countOwned(data): number
	local count = 0
	for id in pairs(data.Owned) do
		if GuardianConfig.Guardians[id] then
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
	return copy
end

local function load(player: Player)
	local data = nil
	local noSave = false
	if dataStore then
		local key = "Player_" .. player.UserId
		local loaded = false
		for attempt = 1, LOAD_RETRIES do
			local ok, result = pcall(function()
				return (dataStore :: DataStore):GetAsync(key)
			end)
			if ok then
				data = result
				loaded = true
				break
			end
			warn(LOG_PREFIX, string.format("Laden mislukt voor %s (poging %d): %s", player.Name, attempt, tostring(result)))
			task.wait(attempt)
		end
		if not loaded then
			noSave = true
			warn(LOG_PREFIX, player.Name, "speelt met een tijdelijk profiel. Er wordt niets opgeslagen om je echte gegevens te beschermen.")
		end
	end
	if player.Parent == nil then
		return
	end
	local profile = reconcile(data)
	profile._NoSave = noSave
	profiles[player] = profile
	publishCoins(player, profile)
	publishStats(player, profile)
	DataService.ProfileLoaded:Fire(player)
	DataService.PushSnapshot(player)
	print(string.format("%s Profiel van %s geladen: %d Coins, %d Guardians", LOG_PREFIX, player.Name, profile.Coins, #makeSnapshot(player, profile).Owned))
end

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Slaat het profiel op. Geeft true als het gelukt is (of als opslaan uit staat in Studio).
-- Geeft false als opslaan echt mislukte; gebruik dat bij aankopen.
function DataService.Save(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if not dataStore then
		return true
	end
	if profile._NoSave then
		return false
	end
	local snapshot = serialize(profile)
	local ok, err = pcall(function()
		(dataStore :: DataStore):UpdateAsync("Player_" .. player.UserId, function()
			return snapshot
		end)
	end)
	if not ok then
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

function DataService.GetCoins(player: Player): number
	local profile = profiles[player]
	return if profile then profile.Coins else 0
end

function DataService.AddCoins(player: Player, amount: number, reason: string?)
	local profile = profiles[player]
	if not profile or type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return
	end
	profile.Coins += math.floor(amount)
	publishCoins(player, profile)
	DataService.PushSnapshot(player)
	print(string.format("%s %s: +%d Coins (%s), totaal %d", LOG_PREFIX, player.Name, math.floor(amount), reason or "?", profile.Coins))
end

-- Betaalt Coins als de speler genoeg heeft. Geeft true als het gelukt is.
function DataService.TrySpendCoins(player: Player, amount: number, reason: string?): boolean
	local profile = profiles[player]
	if not profile or type(amount) ~= "number" or amount ~= amount or amount < 0 or profile.Coins < amount then
		return false
	end
	profile.Coins -= amount
	publishCoins(player, profile)
	DataService.PushSnapshot(player)
	print(string.format("%s %s: -%d Coins (%s), totaal %d", LOG_PREFIX, player.Name, amount, reason or "?", profile.Coins))
	return true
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
	profile.Coins -= cost
	entry.Level = newLevel
	entry.XP = 0
	profile.Levels[guardianId] = entry
	publishCoins(player, profile)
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

	Players.PlayerAdded:Connect(function(player)
		task.spawn(load, player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		DataService.Save(player)
		profiles[player] = nil
		lastRequest[player] = nil
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			DataService.Save(player)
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
