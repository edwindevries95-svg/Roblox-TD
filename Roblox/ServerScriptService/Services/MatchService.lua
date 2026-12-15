--[[
	MatchService
	Plek in Studio: ServerScriptService > Services > MatchService (ModuleScript)

	Taak: de reis van een speler, van lobby naar arena en weer terug (GDD hoofdstuk 15 en 16).

	1. Iedere speler begint in Prism Haven, de lobby. Het speler-attribuut Location is dan "Lobby".
	2. Hij gaat op de tegel voor een portaal staan. Dan begint een aftelling van
	   MapConfig.Lobby.QueueSeconds seconden (standaard 5). Stapt iedereen eraf, dan stopt die.
	   Tijdens de aftelling hebben de spelers op de tegel de attributen QueueWorld (naam van
	   de wereld) en QueueEndsAt (servertijd), voor de HUD.
	3. Na de aftelling gaan alle spelers die op de tegel staan naar de arena.
	   Is er nog geen potje bezig: de MapService bouwt de map, de EnemyService laadt het pad
	   en de WaveService start het potje (30 seconden voorbereiding).
	   Is er al een potje op die map bezig: de spelers doen mee.
	4. Na Victory, Defeat of Stopped gaan de spelers in de arena na MapConfig.ReturnToLobbyDelay
	   seconden terug naar de lobby. De Guardians en vijanden worden opgeruimd.

	Vangnet (MapConfig.Boundary): iedere CheckInterval seconden (standaard 0,5) kijkt de server
	of iedere speler nog binnen het veld staat (MapService.IsInBounds). Zo niet (weggeslingerd,
	van de rand gevallen, door een gat gezakt), dan gaat hij terug naar de startplek van de lobby
	of de arena. De onzichtbare muren van de MapService houden spelers normaal al binnen.

	Remote: ReplicatedStorage > Remotes > SetReady (RemoteEvent, argument true/false). De knop
	"Klaar" in de HUD vuurt deze af. De WaveService beslist wanneer het gevecht begint.

	Controles bij de start: wie naar de arena gaat, moet een geladen profiel en een team hebben.
	Zo niet, dan blijft hij in de lobby met een melding (speler-attribuut LobbyNotice).

	MVP: lobby en arena staan in dezelfde place. Ze zijn wel aparte services, zodat de
	arena later naar een eigen place kan (GDD hoofdstuk 16).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local MapConfig = require(ModulesFolder:WaitForChild("MapConfig"))
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local MapService = require(ServicesFolder:WaitForChild("MapService"))
local EnemyService = require(ServicesFolder:WaitForChild("EnemyService"))
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))
local GuardianService = require(ServicesFolder:WaitForChild("GuardianService"))
local DataService = require(ServicesFolder:WaitForChild("DataService"))

local LOG_PREFIX = "[MatchService]"
local REQUEST_COOLDOWN = 0.5 -- seconden tussen twee verzoeken van dezelfde speler
local QUEUE_CHECK_INTERVAL = 0.25 -- seconden; zo vaak wordt gekeken wie op een tegel staat
local NOTICE_SECONDS = 6 -- zo lang staat een melding (LobbyNotice) in beeld
local PAD_HEIGHT = 8 -- tot zo hoog boven de tegel telt een speler als "op de tegel"
local LOBBY = "Lobby"
local ARENA = "Arena"

local MatchService = {}

local initialized = false
local testMode = false -- WaveConfig.Match.AutoStart: geen lobby, iedereen speelt op de testopstelling
local starting = false -- true terwijl de map gebouwd wordt
local returnToken = 0 -- een nieuw potje annuleert een geplande terugreis naar de lobby
local lastRequest: { [Player]: number } = {}
-- Per wereld de aftelling: { Remaining = seconden, Players = { Player } }
local queues = {}

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

local function allowRequest(player: Player): boolean
	local now = os.clock()
	local last = lastRequest[player]
	if last and now - last < REQUEST_COOLDOWN then
		return false
	end
	lastRequest[player] = now
	return true
end

-- Zet een speler neer op een plek (als hij een character heeft).
local function teleport(player: Player, position: Vector3)
	local character = player.Character
	if character and character.Parent then
		character:PivotTo(CFrame.new(position))
	end
end

local function getArenaSpawn(): Vector3?
	local spawnPosition = MapService.GetArenaSpawn()
	if spawnPosition and EnemyService.HasPath() then
		return spawnPosition
	end
	return nil
end

local function sendToLobby(player: Player)
	player:SetAttribute("Location", LOBBY)
	teleport(player, MapService.GetLobbySpawn())
end

local function sendToArena(player: Player)
	local spawnPosition = getArenaSpawn()
	if not spawnPosition then
		return
	end
	player:SetAttribute("Location", ARENA)
	teleport(player, spawnPosition)
end

-- Waarom een speler (nog) niet naar de arena kan, of nil als alles klopt.
local function startProblem(player: Player): string?
	if not DataService.GetProfile(player) then
		return "Je gegevens worden nog geladen. Probeer het zo opnieuw."
	end
	if #DataService.GetLoadout(player) == 0 then
		return "Je team is leeg. Kies eerst Guardians bij de Teamzuil."
	end
	return nil
end

-- Spelers gaan naar een wereld (na de aftelling op de tegel).
local function enterWorld(group: { Player }, worldId: string)
	local world = MapConfig.Worlds[worldId]
	if not world or not world.Unlocked or not world.Map then
		return
	end
	local travellers = {}
	for _, player in ipairs(group) do
		if player.Parent and player:GetAttribute("Location") == LOBBY then
			local problem = startProblem(player)
			if problem then
				player:SetAttribute("LobbyNotice", problem)
				print(LOG_PREFIX, player.Name, "kan nog niet mee:", problem)
				task.delay(NOTICE_SECONDS, function()
					if player.Parent and player:GetAttribute("LobbyNotice") == problem then
						player:SetAttribute("LobbyNotice", nil)
					end
				end)
			else
				player:SetAttribute("LobbyNotice", nil)
				table.insert(travellers, player)
			end
		end
	end
	if #travellers == 0 then
		return
	end

	-- Er is al een potje: meedoen (alleen als het dezelfde map is).
	if WaveService.IsMatchActive() then
		if MapService.GetCurrentMapId() == world.Map then
			for _, player in ipairs(travellers) do
				sendToArena(player)
			end
		end
		return
	end
	if starting then
		return
	end

	starting = true
	returnToken += 1
	print(string.format("%s %d speler(s) naar %s", LOG_PREFIX, #travellers, world.DisplayName))

	local ok, err = pcall(function()
		GuardianService.ClearAll()
		local waypoints = MapService.BuildMap(world.Map)
		if not waypoints or not EnemyService.LoadPath(waypoints) then
			warn(LOG_PREFIX, "De map kon niet gebouwd worden:", world.Map)
			return
		end
		Workspace:SetAttribute("ReturnToLobbyAt", nil)
		for _, player in ipairs(travellers) do
			sendToArena(player)
		end
		WaveService.Start()
	end)
	starting = false
	if not ok then
		warn(LOG_PREFIX, "Fout bij het starten van het potje:", err)
	end
end

-- Staat deze speler op de tegel?
local function isOnPad(player: Player, pad: BasePart): boolean
	if player:GetAttribute("Location") ~= LOBBY then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local offset = pad.CFrame:PointToObjectSpace(root.Position)
	local half = pad.Size / 2
	return math.abs(offset.X) <= half.X + 0.5 and math.abs(offset.Z) <= half.Z + 0.5 and offset.Y >= 0 and offset.Y <= PAD_HEIGHT
end

local function setQueueAttributes(player: Player, worldName: string?, endsAt: number?)
	if player:GetAttribute("QueueWorld") ~= worldName then
		player:SetAttribute("QueueWorld", worldName)
	end
	if player:GetAttribute("QueueEndsAt") ~= endsAt then
		player:SetAttribute("QueueEndsAt", endsAt)
	end
end

-- Eén ronde van de wachtrij: wie staat waar, aftellen, en vertrekken.
local function updateQueues(deltaTime: number)
	local queueSeconds = MapConfig.Lobby.QueueSeconds
	local queued: { [Player]: boolean } = {}

	for _, padInfo in ipairs(MapService.GetQueuePads()) do
		local worldId = padInfo.WorldId
		local world = MapConfig.Worlds[worldId]
		if world and world.Unlocked then
			local onPad = {}
			for _, player in ipairs(Players:GetPlayers()) do
				if isOnPad(player, padInfo.Part) then
					table.insert(onPad, player)
				end
			end

			local queue = queues[worldId]
			if #onPad == 0 then
				if queue then
					queues[worldId] = nil
					MapService.SetPadText(worldId, "Stap op de tegel")
				end
			else
				if not queue then
					queue = { Remaining = queueSeconds }
					queues[worldId] = queue
				else
					queue.Remaining -= deltaTime
				end
				local busy = WaveService.IsMatchActive() and MapService.GetCurrentMapId() ~= world.Map
				if busy then
					queue.Remaining = queueSeconds
					MapService.SetPadText(worldId, "Er is al een ander potje bezig")
				elseif queue.Remaining <= 0 then
					queues[worldId] = nil
					MapService.SetPadText(worldId, "Stap op de tegel")
					for _, player in ipairs(onPad) do
						setQueueAttributes(player, nil, nil)
					end
					enterWorld(onPad, worldId)
				else
					local seconds = math.ceil(queue.Remaining)
					MapService.SetPadText(worldId, string.format("%s over %d s  (%d)", world.DisplayName, seconds, #onPad))
					local endsAt = Workspace:GetServerTimeNow() + queue.Remaining
					for _, player in ipairs(onPad) do
						queued[player] = true
						-- Alleen bijwerken als het echt verandert, zodat er niet elke ronde iets naar de clients gaat.
						local current = player:GetAttribute("QueueEndsAt")
						if player:GetAttribute("QueueWorld") ~= world.DisplayName or type(current) ~= "number" or math.abs(current - endsAt) > 0.5 then
							setQueueAttributes(player, world.DisplayName, endsAt)
						end
					end
				end
			end
		end
	end

	-- Wie niet (meer) op een tegel staat, staat ook niet in de wachtrij.
	for _, player in ipairs(Players:GetPlayers()) do
		if not queued[player] and player:GetAttribute("QueueWorld") ~= nil then
			setQueueAttributes(player, nil, nil)
		end
	end
end

-- Welke Guardians iedere speler in dit potje echt plaatste (voor extra XP).
local placedThisMatch: { [Player]: { [string]: boolean } } = {}

-- XP voor de Guardians in het team van een speler (GDD hoofdstuk 7).
-- Geeft de XP terug die een niet-geplaatste Guardian kreeg (voor de uitslag op het scherm).
local function awardXP(player: Player, result: string, wavesCleared: number): number
	local levels = ProfileConfig.Levels
	local xp = wavesCleared * levels.XPPerWave + (if result == "Victory" then levels.VictoryXP else 0)
	if xp <= 0 then
		return 0
	end
	local placed = placedThisMatch[player] or {}
	local total = 0
	for _, guardianId in ipairs(DataService.GetLoadout(player)) do
		local amount = if placed[guardianId] then math.floor(xp * (1 + levels.PlacedBonus)) else xp
		total += DataService.AddXP(player, guardianId, amount)
	end
	print(string.format("%s %s: +%d XP voor het team (%d bijgeschreven)", LOG_PREFIX, player.Name, xp, total))
	return xp
end

-- Coins en XP voor iedereen in de arena: per gehaalde wave, plus een bonus bij Victory.
local function awardCoins(result: string, lastWave: number?)
	local wavesCleared = lastWave or 0
	if result ~= "Victory" then
		wavesCleared = math.max(0, wavesCleared - 1)
	end
	local coins = wavesCleared * ProfileConfig.CoinRewards.PerWave
	if result == "Victory" then
		coins += ProfileConfig.CoinRewards.VictoryBase
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if testMode or player:GetAttribute("Location") == ARENA then
			player:SetAttribute("LastXP", awardXP(player, result, wavesCleared))
			DataService.RecordMatch(player, result, wavesCleared)
			if coins > 0 then
				DataService.AddCoins(player, coins, result)
			else
				DataService.PushSnapshot(player) -- de nieuwe XP naar de client
			end
			player:SetAttribute("LastReward", coins)
		end
	end
end

local function onMatchEnded(result: string)
	returnToken += 1
	local myToken = returnToken
	local delaySeconds = MapConfig.ReturnToLobbyDelay
	Workspace:SetAttribute("ReturnToLobbyAt", Workspace:GetServerTimeNow() + delaySeconds)
	print(string.format("%s %s. Over %d s terug naar de lobby.", LOG_PREFIX, result, delaySeconds))

	task.delay(delaySeconds, function()
		if returnToken ~= myToken or WaveService.IsMatchActive() then
			return
		end
		Workspace:SetAttribute("ReturnToLobbyAt", nil)
		GuardianService.ClearAll()
		EnemyService.ClearAll()
		for _, player in ipairs(Players:GetPlayers()) do
			if player:GetAttribute("Location") ~= LOBBY then
				sendToLobby(player)
			end
		end
	end)
end

-- Vangnet: zet spelers die buiten het veld zijn terug op de startplek.
local function checkBounds()
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local location = player:GetAttribute("Location")
			if location == LOBBY or location == ARENA then
				if not MapService.IsInBounds(location, root.Position) then
					local target = if location == ARENA then getArenaSpawn() else MapService.GetLobbySpawn()
					if target then
						root.AssemblyLinearVelocity = Vector3.zero
						teleport(player, target)
						print(LOG_PREFIX, player.Name, "was buiten het veld en is teruggezet")
					end
				end
			end
		end
	end
end

local function onCharacterAdded(player: Player, character: Model)
	-- Wacht een frame zodat Roblox het character eerst zelf neerzet.
	task.defer(function()
		if character.Parent == nil then
			return
		end
		if player:GetAttribute("Location") == ARENA and getArenaSpawn() then
			teleport(player, getArenaSpawn() :: Vector3)
		else
			player:SetAttribute("Location", LOBBY)
			teleport(player, MapService.GetLobbySpawn())
		end
	end)
end

local function onPlayerAdded(player: Player)
	if testMode then
		player:SetAttribute("Location", ARENA)
		return
	end
	player:SetAttribute("Location", LOBBY)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Eén keer aanroepen, na WaveService.Init en GuardianService.Init.
-- isTestMode = true: geen lobby; spelers blijven waar Roblox ze neerzet (de testopstelling).
function MatchService.Init(isTestMode: boolean?)
	if initialized then
		return
	end
	initialized = true
	testMode = isTestMode == true

	-- Coins na ieder potje, ook in testmodus.
	WaveService.MatchEnded:Connect(awardCoins)
	WaveService.MatchStarted:Connect(function()
		table.clear(placedThisMatch)
	end)
	GuardianService.GuardianPlaced:Connect(function(player: Player, guardianId: string)
		placedThisMatch[player] = placedThisMatch[player] or {}
		placedThisMatch[player][guardianId] = true
	end)
	Players.PlayerRemoving:Connect(function(player)
		placedThisMatch[player] = nil
	end)

	if not testMode then
		MapService.BuildLobby()
		WaveService.MatchEnded:Connect(onMatchEnded)
		task.spawn(function()
			while true do
				local elapsed = task.wait(QUEUE_CHECK_INTERVAL)
				local ok, err = pcall(updateQueues, elapsed)
				if not ok then
					warn(LOG_PREFIX, "Fout in de wachtrij:", err)
				end
			end
		end)
		task.spawn(function()
			while true do
				task.wait(MapConfig.Boundary.CheckInterval)
				local ok, err = pcall(checkBounds)
				if not ok then
					warn(LOG_PREFIX, "Fout in het vangnet:", err)
				end
			end
		end)
	end

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local setReady = Instance.new("RemoteEvent")
	setReady.Name = "SetReady"
	setReady.Parent = remotes
	setReady.OnServerEvent:Connect(function(player: Player, ready)
		if type(ready) ~= "boolean" or not allowRequest(player) then
			return
		end
		if not testMode and player:GetAttribute("Location") ~= ARENA then
			return
		end
		WaveService.SetReady(player, ready)
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

-- Testmodus (WaveConfig.Match.AutoStart): start meteen een potje op de Waypoints van de testopstelling.
function MatchService.StartTestMatch(): boolean
	if not EnemyService.HasPath() then
		return false
	end
	return WaveService.Start()
end

return MatchService
