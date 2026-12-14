--[[
	MatchService
	Plek in Studio: ServerScriptService > Services > MatchService (ModuleScript)

	Taak: de reis van een speler, van lobby naar arena en weer terug (GDD hoofdstuk 15 en 16).

	1. Iedere speler begint in Prism Haven, de lobby. Het speler-attribuut Location is dan "Lobby".
	2. Hij loopt naar een portaal en houdt E ingedrukt (ProximityPrompt van de MapService).
	3. Is er nog geen potje bezig: de MapService bouwt de map, de EnemyService laadt het pad,
	   alle spelers gaan naar de arena (Location "Arena") en de WaveService start het potje.
	   De voorbereiding duurt WaveConfig.Match.StartDelay seconden (standaard 30).
	   Is er al een potje bezig: de speler gaat naar de arena en doet mee.
	4. Na Victory, Defeat of Stopped gaat iedereen na MapConfig.ReturnToLobbyDelay seconden
	   terug naar de lobby. De Guardians en vijanden worden opgeruimd.

	Remote: ReplicatedStorage > Remotes > RequestEarlyStart (RemoteEvent). De knop "Start nu"
	in de HUD vuurt deze af. De WaveService telt de stemmen.

	MVP: lobby en arena staan in dezelfde place. Ze zijn wel aparte services, zodat de
	arena later naar een eigen place kan (GDD hoofdstuk 16).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local MapConfig = require(ModulesFolder:WaitForChild("MapConfig"))

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local MapService = require(ServicesFolder:WaitForChild("MapService"))
local EnemyService = require(ServicesFolder:WaitForChild("EnemyService"))
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))
local GuardianService = require(ServicesFolder:WaitForChild("GuardianService"))

local LOG_PREFIX = "[MatchService]"
local REQUEST_COOLDOWN = 0.5 -- seconden tussen twee verzoeken van dezelfde speler
local LOBBY = "Lobby"
local ARENA = "Arena"

local MatchService = {}

local initialized = false
local testMode = false -- WaveConfig.Match.AutoStart: geen lobby, iedereen speelt op de testopstelling
local starting = false -- true terwijl de map gebouwd wordt
local returnToken = 0 -- een nieuw potje annuleert een geplande terugreis naar de lobby
local lastRequest: { [Player]: number } = {}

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

-- Een speler kiest een wereld bij een portaal.
local function chooseWorld(player: Player, worldId: string)
	local world = MapConfig.Worlds[worldId]
	if not world or not world.Unlocked or not world.Map then
		return
	end
	if player:GetAttribute("Location") ~= LOBBY then
		return
	end

	-- Er is al een potje: meedoen.
	if WaveService.IsMatchActive() then
		if MapService.GetCurrentMapId() == world.Map then
			sendToArena(player)
		end
		return
	end
	if starting then
		return
	end

	starting = true
	returnToken += 1
	print(string.format("%s %s kiest %s", LOG_PREFIX, player.Name, world.DisplayName))

	local ok, err = pcall(function()
		GuardianService.ClearAll()
		local waypoints = MapService.BuildMap(world.Map)
		if not waypoints or not EnemyService.LoadPath(waypoints) then
			warn(LOG_PREFIX, "De map kon niet gebouwd worden:", world.Map)
			return
		end
		Workspace:SetAttribute("ReturnToLobbyAt", nil)
		for _, other in ipairs(Players:GetPlayers()) do
			sendToArena(other)
		end
		WaveService.Start()
	end)
	starting = false
	if not ok then
		warn(LOG_PREFIX, "Fout bij het starten van het potje:", err)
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
			sendToLobby(player)
		end
	end)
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

	if not testMode then
		MapService.BuildLobby()
		MapService.PortalChosen:Connect(chooseWorld)
		WaveService.MatchEnded:Connect(onMatchEnded)
	end

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local earlyStart = Instance.new("RemoteEvent")
	earlyStart.Name = "RequestEarlyStart"
	earlyStart.Parent = remotes
	earlyStart.OnServerEvent:Connect(function(player: Player)
		if not allowRequest(player) then
			return
		end
		if player:GetAttribute("Location") ~= ARENA then
			return
		end
		WaveService.RequestEarlyStart(player)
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
