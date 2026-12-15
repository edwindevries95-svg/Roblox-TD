--[[
	WaveService
	Plek in Studio: ServerScriptService > Services > WaveService (ModuleScript)

	Taak: het verloop van een potje. (BUG-004)
	- Leest alle instellingen uit WaveConfig.Match (aantal waves, pauzes, levens).
	- Start(): begint een nieuw potje. Stop(): breekt het af.
	- Koppelt de EnemyService aan de BaseService: een vijand aan het einde kost levens.
	- Koppelt de EnemyService aan de EssenceService: een kill en een afgeronde wave leveren Essence op.
	- Eindigt met Victory (alle waves gehaald), Defeat (basis vernietigd) of Stopped.
	- Zet de attributen MatchState en CurrentWave op Workspace (voor de HUD later, en om te testen).
	- Start van het gevecht (battle-start stap 1, Architectuurvoorstel 8.5). MatchState blijft
	  "Starting" tot wave 1; de fase staat in MatchPhase:
	    "Deployment": Guardians plaatsen, StartDelay seconden (standaard 30).
	      Met SetReady(player, true/false) meldt een speler zich klaar. Zijn ALLE spelers in
	      de arena klaar, en is de minimale plaatstijd (MinDeploymentSeconds, 10) voorbij, dan
	      begint het aftellen. Is de tijd om, dan begint het aftellen ook.
	    "Countdown": 3-2-1 (CountdownSeconds, 3). Trekt iemand "Klaar" in, of komt er een
	      speler bij die nog niet klaar is, dan stopt het aftellen en gaat het plaatsen door.
	      (Niet als het aftellen begon omdat de tijd om was.)
	  Gaat een speler weg of terug naar de lobby, dan telt hij niet meer mee.
	  Workspace-attributen voor de HUD: MatchPhase, PhaseEndsAt (servertijd waarop de fase
	  eindigt), PrepEndsAt (hetzelfde, voor oudere code), MinDeployEndsAt, ReadyCount,
	  ReadyNeeded, BattleStartedAt (servertijd van "BATTLE START") en BattleEndedAt (einde
	  van het potje, voor de speltimer). Speler-attribuut Ready.

	De wave-logica (groepen, Interval, DelayAfter, wachten tot alle vijanden weg zijn)
	is precies dezelfde als in de oude WaveManager.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local WaveConfig = require(ModulesFolder:WaitForChild("WaveConfig"))
local Signal = require(ModulesFolder:WaitForChild("Util"):WaitForChild("Signal"))

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local EnemyService = require(ServicesFolder:WaitForChild("EnemyService"))
local GameClock = require(ServicesFolder:WaitForChild("GameClock"))
local BaseService = require(ServicesFolder:WaitForChild("BaseService"))
local EssenceService = require(ServicesFolder:WaitForChild("EssenceService"))

local LOG_PREFIX = "[WaveService]"
local WAVE_END_CHECK_INTERVAL = 0.5 -- seconden; hetzelfde als in de oude WaveManager
local PREP_CHECK_INTERVAL = 0.1 -- seconden; zo vaak kijkt de voorbereiding of iedereen klaar is

local DEFAULT_SETTINGS = {
	AutoStart = true,
	StartDelay = 30,
	MinDeploymentSeconds = 10,
	CountdownSeconds = 3,
	TotalWaves = 5,
	Intermission = 5,
	BaseMaxHealth = 100,
}

local WaveService = {}

WaveService.State = {
	Idle = "Idle", -- nog geen potje gestart
	Starting = "Starting", -- wachten op wave 1
	Running = "Running", -- een wave is bezig
	Intermission = "Intermission", -- pauze tussen waves
	Victory = "Victory", -- alle waves gehaald
	Defeat = "Defeat", -- basis vernietigd
	Stopped = "Stopped", -- afgebroken met Stop()
}

-- De fases van de voorbereiding (Workspace-attribuut MatchPhase).
WaveService.Phase = {
	Deployment = "Deployment", -- Guardians plaatsen
	Countdown = "Countdown", -- 3-2-1
}

-- Vuurt als een nieuw potje start, vóór wave 1. Geen argumenten.
WaveService.MatchStarted = Signal.new()
-- Argumenten: waveNumber
WaveService.WaveStarted = Signal.new()
WaveService.WaveCompleted = Signal.new()
-- Argumenten: result (Victory, Defeat of Stopped), lastWave
WaveService.MatchEnded = Signal.new()

local initialized = false
local state = WaveService.State.Idle
local currentWave = 0

-- Ieder potje krijgt een nummer. Stop() of game over verhoogt het nummer,
-- zodat de lus van het oude potje weet dat hij moet stoppen.
local runId = 0
local matchId: string? = nil -- uniek ID van het huidige potje (GetMatchId)

-- Wie "Klaar" heeft gedrukt: [UserId] = true. Alleen tijdens de voorbereiding.
local readyPlayers: { [number]: boolean } = {}
local inPreparation = false

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

local function setState(newState: string)
	state = newState
	Workspace:SetAttribute("MatchState", newState)
end

local function setWave(waveNumber: number)
	currentWave = waveNumber
	Workspace:SetAttribute("CurrentWave", waveNumber)
end

local function isMatchActive(): boolean
	return state == WaveService.State.Starting
		or state == WaveService.State.Running
		or state == WaveService.State.Intermission
end

local function isValidNumber(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Leest WaveConfig.Match en vervangt ontbrekende of ongeldige waarden door de standaard.
local function readSettings()
	local source = WaveConfig.Match
	if type(source) ~= "table" then
		warn(LOG_PREFIX, "WaveConfig.Match ontbreekt. Standaardinstellingen worden gebruikt.")
		source = {}
	end

	local settings = {}
	for key, default in pairs(DEFAULT_SETTINGS) do
		local value = source[key]
		local valid
		if type(default) == "number" then
			valid = isValidNumber(value) and value >= 0
		else
			valid = type(value) == type(default)
		end
		if valid then
			settings[key] = value
		else
			if value ~= nil then
				warn(LOG_PREFIX, string.format("Ongeldige waarde voor Match.%s (%s). Standaard %s wordt gebruikt.", key, tostring(value), tostring(default)))
			end
			settings[key] = default
		end
	end

	settings.TotalWaves = math.floor(settings.TotalWaves)
	if settings.TotalWaves < 1 then
		warn(LOG_PREFIX, "Match.TotalWaves moet minstens 1 zijn. Standaard", DEFAULT_SETTINGS.TotalWaves, "wordt gebruikt.")
		settings.TotalWaves = DEFAULT_SETTINGS.TotalWaves
	end
	if settings.BaseMaxHealth <= 0 then
		warn(LOG_PREFIX, "Match.BaseMaxHealth moet groter dan 0 zijn. Standaard", DEFAULT_SETTINGS.BaseMaxHealth, "wordt gebruikt.")
		settings.BaseMaxHealth = DEFAULT_SETTINGS.BaseMaxHealth
	end
	return settings
end

-- Wacht (in speltijd: op 2x half zo lang) en geeft false terug als het potje intussen gestopt is.
local function waitWhileCurrent(seconds: number, myRun: number): boolean
	if seconds > 0 then
		GameClock.Wait(seconds)
	end
	return runId == myRun
end

-- Wie meedoet aan het potje: iedereen in de arena. Spelers zonder Location (een testopstelling
-- zonder lobby) tellen ook mee; wie in de lobby staat niet.
local function participants(): { Player }
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local location = player:GetAttribute("Location")
		if location == nil or location == "Arena" then
			table.insert(list, player)
		end
	end
	return list
end

-- Geeft: aantal klaar, aantal deelnemers, en of iedereen klaar is.
local function readyState(): (number, number, boolean)
	local list = participants()
	local count = 0
	for _, player in ipairs(list) do
		if readyPlayers[player.UserId] then
			count += 1
		end
	end
	return count, #list, #list > 0 and count == #list
end

local function setIfChanged(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end

-- Zet de Ready-gegevens voor de HUD (overzicht wie klaar is).
local function publishReady()
	local count, needed = readyState()
	setIfChanged(Workspace, "ReadyCount", if inPreparation then count else nil)
	setIfChanged(Workspace, "ReadyNeeded", if inPreparation then needed else nil)
	for _, player in ipairs(Players:GetPlayers()) do
		setIfChanged(player, "Ready", if inPreparation then readyPlayers[player.UserId] == true else nil)
	end
end

local function setPhase(phase: string?, secondsLeft: number?)
	local endsAt = if secondsLeft then Workspace:GetServerTimeNow() + secondsLeft else nil
	Workspace:SetAttribute("MatchPhase", phase)
	Workspace:SetAttribute("PhaseEndsAt", endsAt)
	Workspace:SetAttribute("PrepEndsAt", endsAt)
end

local function clearPreparation()
	inPreparation = false
	table.clear(readyPlayers)
	setPhase(nil, nil)
	Workspace:SetAttribute("MinDeployEndsAt", nil)
	publishReady()
end

-- De voorbereiding voor wave 1: plaatsen en daarna 3-2-1 (zie de uitleg bovenaan).
-- Geeft false als het potje intussen gestopt is.
local function runPreparation(settings, myRun: number): boolean
	table.clear(readyPlayers)
	inPreparation = true
	local deployTime = settings.StartDelay
	local minTime = math.min(settings.MinDeploymentSeconds, deployTime)
	local elapsed = 0
	local phase = WaveService.Phase.Deployment
	local countdownLeft = 0
	local countdownForced = false
	setPhase(phase, deployTime)
	Workspace:SetAttribute("MinDeployEndsAt", Workspace:GetServerTimeNow() + minTime)
	publishReady()

	while true do
		if runId ~= myRun then
			return false
		end
		publishReady()
		local _, _, allReady = readyState()
		if phase == WaveService.Phase.Deployment then
			local timeUp = elapsed >= deployTime
			if timeUp or (allReady and elapsed >= minTime) then
				phase = WaveService.Phase.Countdown
				countdownForced = timeUp
				countdownLeft = settings.CountdownSeconds
				setPhase(phase, countdownLeft)
				print(LOG_PREFIX, if timeUp then "Plaatstijd om: aftellen" else "Iedereen klaar: aftellen")
			end
		elseif not countdownForced and not allReady then
			-- Iemand trok "Klaar" in (of er kwam iemand bij): verder met plaatsen.
			phase = WaveService.Phase.Deployment
			setPhase(phase, math.max(0, deployTime - elapsed))
			print(LOG_PREFIX, "Niet meer iedereen klaar: aftellen gestopt")
		end
		if phase == WaveService.Phase.Countdown and countdownLeft <= 0 then
			break
		end
		local deltaTime = task.wait(PREP_CHECK_INTERVAL)
		elapsed += deltaTime
		if phase == WaveService.Phase.Countdown then
			countdownLeft -= deltaTime
		end
	end
	clearPreparation()
	return runId == myRun
end

local function endMatch(result: string)
	if not isMatchActive() then
		return
	end
	runId += 1
	clearPreparation()
	if type(Workspace:GetAttribute("BattleStartedAt")) == "number" then
		Workspace:SetAttribute("BattleEndedAt", Workspace:GetServerTimeNow()) -- de speltimer stopt
	end
	setState(result)
	if result ~= WaveService.State.Victory then
		EnemyService.ClearAll()
	end
	print(string.format("%s Potje beëindigd: %s (wave %d)", LOG_PREFIX, result, currentWave))
	WaveService.MatchEnded:Fire(result, currentWave)
end

--------------------------------------------------------------------------------
-- Waves
--------------------------------------------------------------------------------

-- Speelt één wave af. Geeft false terug als het potje intussen gestopt is.
local function runWave(waveNumber: number, myRun: number): boolean
	print(string.format("%s Start Wave %d", LOG_PREFIX, waveNumber))
	local groups = WaveConfig.GetWaveGroups(waveNumber)

	for _, group in ipairs(groups) do
		for _ = 1, group.Count do
			if runId ~= myRun then
				return false
			end
			EnemyService.Spawn(group.Type, waveNumber)
			if not waitWhileCurrent(group.Interval, myRun) then
				return false
			end
		end
		if group.DelayAfter and group.DelayAfter > 0 then
			if not waitWhileCurrent(group.DelayAfter, myRun) then
				return false
			end
		end
	end

	-- Wacht tot alle vijanden van deze wave verslagen zijn of het einde hebben bereikt.
	local enemiesFolder = EnemyService.GetEnemiesFolder()
	while #enemiesFolder:GetChildren() > 0 do
		if not waitWhileCurrent(WAVE_END_CHECK_INTERVAL, myRun) then
			return false
		end
	end

	print(string.format("%s Wave %d voltooid!", LOG_PREFIX, waveNumber))
	return true
end

local function runMatch(settings, myRun: number)
	if not runPreparation(settings, myRun) then
		return
	end
	Workspace:SetAttribute("BattleStartedAt", Workspace:GetServerTimeNow())
	print(LOG_PREFIX, "BATTLE START!")

	for waveNumber = 1, settings.TotalWaves do
		setWave(waveNumber)
		setState(WaveService.State.Running)
		WaveService.WaveStarted:Fire(waveNumber)

		if not runWave(waveNumber, myRun) then
			return
		end
		EssenceService.AwardWaveBonus(waveNumber)
		WaveService.WaveCompleted:Fire(waveNumber)

		if waveNumber < settings.TotalWaves then
			setState(WaveService.State.Intermission)
			if not waitWhileCurrent(settings.Intermission, myRun) then
				return
			end
		end
	end

	endMatch(WaveService.State.Victory)
end

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Eén keer aanroepen bij het opstarten van de server.
-- Geeft true als er nu al een geldig pad is (bijvoorbeeld de Waypoints uit de testopstelling).
-- Zonder pad werkt alles wel, maar kan Start() pas na EnemyService.LoadPath().
function WaveService.Init(): boolean
	if initialized then
		return EnemyService.HasPath()
	end
	initialized = true

	local pathOk = EnemyService.Init()
	EssenceService.Init()

	EnemyService.EnemyReachedEnd:Connect(function(enemyTypeKey, baseDamage)
		if isMatchActive() then
			BaseService.ApplyDamage(baseDamage, enemyTypeKey)
		end
	end)

	EnemyService.EnemyKilled:Connect(function(enemyTypeKey, reward)
		if isMatchActive() then
			EssenceService.AwardKill(reward, enemyTypeKey)
		end
	end)

	BaseService.Destroyed:Connect(function()
		endMatch(WaveService.State.Defeat)
	end)

	-- Gaat een speler weg, dan telt hij niet meer mee voor "iedereen klaar".
	Players.PlayerRemoving:Connect(function(player)
		readyPlayers[player.UserId] = nil
		if inPreparation then
			task.defer(publishReady)
		end
	end)
	Players.PlayerAdded:Connect(function()
		if inPreparation then
			publishReady()
		end
	end)

	setWave(0)
	setState(WaveService.State.Idle)
	return pathOk
end

-- Leest WaveConfig.Match.AutoStart. Geeft true als het potje vanzelf moet starten.
function WaveService.ShouldAutoStart(): boolean
	return readSettings().AutoStart
end

-- Start een nieuw potje. Geeft false als dat niet kan.
function WaveService.Start(): boolean
	assert(initialized, "WaveService.Init() moet eerst worden aangeroepen")
	if not EnemyService.HasPath() then
		warn(LOG_PREFIX, "Geen geldig pad. Het potje kan niet starten.")
		return false
	end
	if isMatchActive() then
		warn(LOG_PREFIX, "Er is al een potje bezig.")
		return false
	end

	local settings = readSettings()
	EnemyService.ClearAll()
	BaseService.Reset(settings.BaseMaxHealth)
	EssenceService.ResetAll()

	runId += 1
	local myRun = runId
	-- Uniek ID per potje: schade, kills en (later) quests en statistieken horen bij dit potje.
	matchId = HttpService:GenerateGUID(false)
	Workspace:SetAttribute("BattleStartedAt", nil)
	Workspace:SetAttribute("BattleEndedAt", nil)
	setWave(0)
	setState(WaveService.State.Starting)
	print(string.format("%s Potje gestart: %d waves, %s levens", LOG_PREFIX, settings.TotalWaves, tostring(settings.BaseMaxHealth)))
	WaveService.MatchStarted:Fire()

	task.spawn(runMatch, settings, myRun)
	return true
end

-- Een speler meldt zich klaar (true) of trekt dat in (false), alleen tijdens de voorbereiding.
-- De server beslist alles; geeft true als het verwerkt is.
function WaveService.SetReady(player: Player, ready: boolean): boolean
	if not inPreparation or type(ready) ~= "boolean" then
		return false
	end
	if player:GetAttribute("Location") == "Lobby" then
		return false
	end
	readyPlayers[player.UserId] = if ready then true else nil
	publishReady()
	return true
end

-- Wie meedoet aan het potje (iedereen in de arena). Ook gebruikt door de GameSpeedService.
function WaveService.GetParticipants(): { Player }
	return participants()
end

-- De fase van de voorbereiding ("Deployment" of "Countdown"), of nil.
function WaveService.GetPhase(): string?
	return Workspace:GetAttribute("MatchPhase")
end

-- Breekt het huidige potje af en verwijdert alle vijanden. Geeft false als er geen potje bezig is.
function WaveService.Stop(): boolean
	if not isMatchActive() then
		return false
	end
	endMatch(WaveService.State.Stopped)
	return true
end

function WaveService.GetState(): string
	return state
end

function WaveService.GetCurrentWave(): number
	return currentWave
end

-- True tijdens een potje (wachten op wave 1, een wave of de pauze ertussen).
-- Het ID van het huidige (of laatste) potje, of nil als er nog geen potje was.
function WaveService.GetMatchId(): string?
	return matchId
end

function WaveService.IsMatchActive(): boolean
	return isMatchActive()
end

return WaveService
