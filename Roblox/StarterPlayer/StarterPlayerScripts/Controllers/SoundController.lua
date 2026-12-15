--[[
	SoundController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > SoundController (ModuleScript)

	Speelt muziek en geluidseffecten af (alleen op jouw scherm). Welke geluiden er zijn,
	staat in ReplicatedStorage > Modules > SoundConfig. Een lege plek (Id = "") blijft stil.

	Muziek (wisselt met een zachte overgang):
	- In de lobby: LobbyMusic.
	- In de arena: BattleMusic; zodra er een boss leeft BossMusic.
	- Gewonnen: VictoryMusic (één keer), verloren: DefeatMusic (één keer).

	Effecten, gekoppeld aan wat er al gebeurt:
	- Remotes > GuardianFired      schot / klap / bliksem / mortier / golf (in de wereld), munt
	- Remotes > EnemyEffect        Quake (de klap van een Colossus)
	- Remotes > BossEvent          waarschuwing, doornmuur, nieuwe fase
	- Remotes > BoxOpened          schudden en onthullen in de winkel
	- Workspace > ActiveEnemies    vijand kapot (Health 0), boss verschijnt (BossRoar)
	- Workspace > ActiveGuardians  jouw Guardian geplaatst of geüpgraded
	- Workspace-attributen         BaseHealth omlaag (BaseHit), nieuwe wave (WaveStart)
	- ProfileController.Changed    een Guardian gaat een level omhoog (LevelUp)
	- UITheme.OnClick              klik op een knop

	Knop "Geluid" rechtsboven (onder je Coins): alles aan -> muziek uit -> alles uit.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SoundConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SoundConfig"))
local GuardianConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GuardianConfig"))
local WaveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("WaveConfig"))
local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))
local ProfileController = require(script.Parent:WaitForChild("ProfileController"))

local SoundController = {}

local player = Players.LocalPlayer

local FADE_TIME = 1.2 -- seconden voor de overgang tussen twee muziekstukken
local MAX_EFFECT_TIME = 12 -- een effect wordt uiterlijk na zoveel seconden opgeruimd
local MAX_EFFECTS = 24 -- maximaal zoveel effecten tegelijk
local BOX_SHAKE_TIME = 0.9 -- gelijk aan SHAKE_TIME in de ShopController

-- Volume-standen van de knop.
local MODES = {
	{ Name = "Geluid: aan", Music = 1, Effects = 1 },
	{ Name = "Muziek: uit", Music = 0, Effects = 1 },
	{ Name = "Geluid: uit", Music = 0, Effects = 0 },
}

local musicGroup: SoundGroup
local effectsGroup: SoundGroup
local modeIndex = 1
local modeButton: TextButton? = nil

local lastPlayed: { [string]: number } = {}
local activeEffects = 0

local currentMusicKey: string? = nil
local currentMusic: Sound? = nil

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

-- De instellingen van een geluid, of nil als de plek leeg of onbekend is.
local function getEntry(key: string)
	local entry = SoundConfig.Sounds[key]
	if type(entry) ~= "table" or type(entry.Id) ~= "string" or entry.Id == "" then
		return nil
	end
	return entry
end

local function isFiniteVector(value): boolean
	return typeof(value) == "Vector3"
		and value.X == value.X and value.Y == value.Y and value.Z == value.Z
		and math.abs(value.X) < 1e6 and math.abs(value.Y) < 1e6 and math.abs(value.Z) < 1e6
end

-- Mag dit geluid nu (MinGap), en is er nog plek?
local function allowed(key: string, entry): boolean
	if activeEffects >= MAX_EFFECTS then
		return false
	end
	local now = os.clock()
	local gap = entry.MinGap or 0
	local last = lastPlayed[key]
	if last and now - last < gap then
		return false
	end
	lastPlayed[key] = now
	return true
end

local function newSound(entry, group: SoundGroup): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = entry.Id
	sound.Volume = entry.Volume or 0.5
	sound.SoundGroup = group
	return sound
end

-- Ruimt een effect op als het klaar is (of uiterlijk na MAX_EFFECT_TIME).
local function playAndClean(sound: Sound, holder: Instance)
	activeEffects += 1
	local cleaned = false
	local function clean()
		if cleaned then
			return
		end
		cleaned = true
		activeEffects -= 1
		holder:Destroy()
	end
	sound.Ended:Connect(clean)
	task.delay(MAX_EFFECT_TIME, clean)
	sound:Play()
end

-- Een effect zonder plek (klinkt overal even hard).
function SoundController.Play(key: string)
	local entry = getEntry(key)
	if not entry or not allowed(key, entry) then
		return
	end
	local sound = newSound(entry, effectsGroup)
	sound.Name = key
	sound.Parent = SoundService
	playAndClean(sound, sound)
end

-- Een effect op een plek in de wereld (zachter als je verder weg staat).
-- Staat Spatial niet aan in SoundConfig, dan klinkt het gewoon zonder plek.
function SoundController.PlayAt(key: string, position: Vector3)
	local entry = getEntry(key)
	if not entry then
		return
	end
	if not entry.Spatial or not isFiniteVector(position) then
		SoundController.Play(key)
		return
	end
	if not allowed(key, entry) then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "Sound_" .. key
	attachment.WorldPosition = position
	local sound = newSound(entry, effectsGroup)
	sound.Name = key
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 15
	sound.RollOffMaxDistance = SoundConfig.SpatialMaxDistance or 150
	sound.Parent = attachment
	attachment.Parent = Workspace.Terrain
	playAndClean(sound, attachment)
end

--------------------------------------------------------------------------------
-- Muziek
--------------------------------------------------------------------------------

local function fadeOut(sound: Sound)
	local tween = TweenService:Create(sound, TweenInfo.new(FADE_TIME), { Volume = 0 })
	tween.Completed:Connect(function()
		sound:Destroy()
	end)
	tween:Play()
end

local function setMusic(key: string?)
	if key == currentMusicKey then
		return
	end
	currentMusicKey = key
	if currentMusic then
		fadeOut(currentMusic)
		currentMusic = nil
	end
	local entry = key and getEntry(key)
	if not entry then
		return -- lege plek: dan is het stil
	end
	local sound = newSound(entry, musicGroup)
	sound.Name = key :: string
	sound.Looped = not entry.Once
	sound.Volume = 0
	sound.Parent = SoundService
	sound:Play()
	TweenService:Create(sound, TweenInfo.new(FADE_TIME), { Volume = entry.Volume or 0.3 }):Play()
	currentMusic = sound
	if entry.Once then
		sound.Ended:Connect(function()
			if currentMusic == sound then
				currentMusic = nil
				sound:Destroy()
			end
		end)
	end
end

local function isBossModel(model: Instance): boolean
	local typeKey = model:GetAttribute("EnemyType")
	local stats = typeKey and WaveConfig.EnemyTypes[typeKey]
	return stats ~= nil and stats.Boss ~= nil
end

local function bossAlive(): boolean
	local folder = Workspace:FindFirstChild("ActiveEnemies")
	if not folder then
		return false
	end
	for _, child in ipairs(folder:GetChildren()) do
		local humanoid = child:FindFirstChildOfClass("Humanoid")
		if isBossModel(child) and (humanoid == nil or humanoid.Health > 0) then
			return true
		end
	end
	return false
end

local function updateMusic()
	local location = player:GetAttribute("Location")
	if location ~= "Arena" then
		setMusic("LobbyMusic")
		return
	end
	local state = Workspace:GetAttribute("MatchState")
	if state == "Victory" then
		setMusic("VictoryMusic")
	elseif state == "Defeat" then
		setMusic("DefeatMusic")
	elseif bossAlive() then
		setMusic("BossMusic")
	else
		setMusic("BattleMusic")
	end
end

--------------------------------------------------------------------------------
-- Gebeurtenissen
--------------------------------------------------------------------------------

local function onGuardianFired(model, from, to)
	local guardianId = typeof(model) == "Instance" and model:GetAttribute("GuardianId") or nil
	local base = guardianId and GuardianConfig.Guardians[guardianId]
	local effect = base and base.Effect or "Arrow"
	local key = SoundConfig.EffectSounds[effect]
	if not key then
		return
	end
	if effect == "Harvest" then
		-- Alleen je eigen boerderij laat de munt klinken.
		if typeof(model) == "Instance" and model:GetAttribute("OwnerUserId") == player.UserId then
			SoundController.Play(key)
		end
		return
	end
	-- Een mortier klinkt waar hij inslaat, de rest waar de Guardian staat.
	local position = if effect == "Mortar" or effect == "Flask" then to else from
	SoundController.PlayAt(key, position)
end

local function onBossEvent(kind, ...)
	local args = table.pack(...)
	if kind == "Warn" then
		SoundController.Play("BossWarning")
	elseif kind == "Bramble" then
		SoundController.PlayAt("Bramble", args[1])
	elseif kind == "SeedBurst" then
		SoundController.PlayAt("Pulse", args[1])
	elseif kind == "Phase" then
		SoundController.Play("BossPhase")
	end
end

local function onEnemyEffect(kind, position)
	if kind == "Slam" then
		SoundController.PlayAt("Quake", position)
	end
end

local function watchEnemy(model: Instance)
	if not model:IsA("Model") then
		return
	end
	-- Levens staan in de Humanoid van de vijand (net als bij de VFXController).
	task.spawn(function()
		local humanoid = model:WaitForChild("Humanoid", 5) :: Humanoid?
		if not humanoid then
			return
		end
		local dead = false
		humanoid.HealthChanged:Connect(function(health)
			if dead or health > 0 then
				return
			end
			dead = true
			local root = (model :: Model).PrimaryPart or model:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				SoundController.PlayAt("EnemyDeath", root.Position)
			end
			if isBossModel(model) then
				updateMusic()
			end
		end)
	end)

	-- De server zet EnemyType soms net na het toevoegen.
	local function onType()
		if isBossModel(model) then
			SoundController.Play("BossRoar")
			updateMusic()
		end
	end
	if model:GetAttribute("EnemyType") ~= nil then
		onType()
	else
		local connection
		connection = model:GetAttributeChangedSignal("EnemyType"):Connect(function()
			connection:Disconnect()
			onType()
		end)
	end
end

local function watchGuardian(model: Instance, isNew: boolean)
	if model:GetAttribute("OwnerUserId") == nil then
		-- Attributen kunnen net na het model binnenkomen: even wachten.
		local connection
		connection = model:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
			connection:Disconnect()
			watchGuardian(model, isNew)
		end)
		return
	end
	if model:GetAttribute("OwnerUserId") ~= player.UserId then
		return
	end
	if isNew then
		SoundController.Play("Place")
	end
	local lastLevel = model:GetAttribute("Level") or 0
	model:GetAttributeChangedSignal("Level"):Connect(function()
		local level = model:GetAttribute("Level") or 0
		if type(level) == "number" and type(lastLevel) == "number" and level > lastLevel then
			SoundController.Play("Upgrade")
		end
		lastLevel = level
	end)
end

-- Onthoudt per Guardian het level, zodat we een level-up horen.
local knownLevels: { [string]: number }? = nil
local function onProfileChanged(snapshot)
	if type(snapshot) ~= "table" or type(snapshot.Levels) ~= "table" then
		return
	end
	local levels: { [string]: number } = {}
	local leveledUp = false
	for id, info in pairs(snapshot.Levels) do
		local level = type(info) == "table" and info.Level or nil
		if type(id) == "string" and type(level) == "number" then
			levels[id] = level
			if knownLevels and knownLevels[id] and level > knownLevels[id] then
				leveledUp = true
			end
		end
	end
	knownLevels = levels
	if leveledUp then
		SoundController.Play("LevelUp")
	end
end

--------------------------------------------------------------------------------
-- Knop
--------------------------------------------------------------------------------

local function applyMode()
	local mode = MODES[modeIndex]
	musicGroup.Volume = mode.Music
	effectsGroup.Volume = mode.Effects
	if modeButton then
		modeButton.Text = mode.Name
		modeButton.BackgroundColor3 = if mode.Effects > 0 then UITheme.ButtonColors.Dark else UITheme.ButtonColors.Red
	end
end

local function buildButton()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SoundToggle"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = player:WaitForChild("PlayerGui")

	-- Zelfde schaal en bovenrand als de HUD: de knop staat netjes onder je Coins.
	local root = UITheme.ScaledRoot(screenGui, "Root", 58)
	local button = UITheme.Button(root, MODES[1].Name, "Dark", 15)
	button.Name = "Toggle"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Size = UDim2.fromOffset(130, 32)
	button.Position = UDim2.new(1, -16, 0, 56)
	button.Activated:Connect(function()
		modeIndex = modeIndex % #MODES + 1
		applyMode()
	end)
	modeButton = button
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

function SoundController.Init()
	musicGroup = Instance.new("SoundGroup")
	musicGroup.Name = "Music"
	musicGroup.Parent = SoundService
	effectsGroup = Instance.new("SoundGroup")
	effectsGroup.Name = "Effects"
	effectsGroup.Parent = SoundService

	-- Kleine extra's mogen nooit het spel stoppen: ieder stuk apart in pcall.
	local ok, err = pcall(buildButton)
	if not ok then
		warn("[SoundController] Knop niet gemaakt:", err)
	end
	applyMode()

	UITheme.OnClick = function(button)
		if button ~= modeButton then
			SoundController.Play("Click")
		end
	end

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	task.spawn(function()
		remotes:WaitForChild("GuardianFired").OnClientEvent:Connect(onGuardianFired)
	end)
	task.spawn(function()
		remotes:WaitForChild("EnemyEffect").OnClientEvent:Connect(onEnemyEffect)
	end)
	task.spawn(function()
		remotes:WaitForChild("BossEvent").OnClientEvent:Connect(onBossEvent)
	end)
	task.spawn(function()
		remotes:WaitForChild("BoxOpened").OnClientEvent:Connect(function()
			SoundController.Play("BoxShake")
			task.delay(BOX_SHAKE_TIME, function()
				SoundController.Play("BoxReveal")
			end)
		end)
	end)

	task.spawn(function()
		local enemies = Workspace:WaitForChild("ActiveEnemies")
		enemies.ChildAdded:Connect(watchEnemy)
		enemies.ChildRemoved:Connect(function(child)
			if isBossModel(child) then
				updateMusic()
			end
		end)
		for _, child in ipairs(enemies:GetChildren()) do
			watchEnemy(child)
		end
	end)
	task.spawn(function()
		local guardians = Workspace:WaitForChild("ActiveGuardians")
		guardians.ChildAdded:Connect(function(child)
			watchGuardian(child, true)
		end)
		for _, child in ipairs(guardians:GetChildren()) do
			watchGuardian(child, false)
		end
	end)

	local lastHealth = Workspace:GetAttribute("BaseHealth")
	Workspace:GetAttributeChangedSignal("BaseHealth"):Connect(function()
		local health = Workspace:GetAttribute("BaseHealth")
		if type(health) == "number" and type(lastHealth) == "number" and health < lastHealth
			and player:GetAttribute("Location") == "Arena" then
			SoundController.Play("BaseHit")
		end
		lastHealth = health
	end)

	local lastWave = Workspace:GetAttribute("CurrentWave") or 0
	Workspace:GetAttributeChangedSignal("CurrentWave"):Connect(function()
		local wave = Workspace:GetAttribute("CurrentWave") or 0
		if type(wave) == "number" and type(lastWave) == "number" and wave > lastWave
			and player:GetAttribute("Location") == "Arena" then
			SoundController.Play("WaveStart")
		end
		lastWave = wave
	end)

	-- Aftellen 3-2-1 (één tik per getal) en "BATTLE START!".
	local lastTick = 0
	RunService.Heartbeat:Connect(function()
		local phaseEndsAt = Workspace:GetAttribute("PhaseEndsAt")
		if Workspace:GetAttribute("MatchPhase") ~= "Countdown" or type(phaseEndsAt) ~= "number"
			or player:GetAttribute("Location") == "Lobby" then
			lastTick = 0
			return
		end
		local number = math.ceil(phaseEndsAt - Workspace:GetServerTimeNow())
		if number >= 1 and number ~= lastTick then
			lastTick = number
			SoundController.Play("CountdownTick")
		end
	end)
	Workspace:GetAttributeChangedSignal("BattleStartedAt"):Connect(function()
		if type(Workspace:GetAttribute("BattleStartedAt")) == "number" and player:GetAttribute("Location") ~= "Lobby" then
			SoundController.Play("BattleStart")
		end
	end)

	ProfileController.Changed:Connect(onProfileChanged)
	onProfileChanged(ProfileController.Get())

	player:GetAttributeChangedSignal("Location"):Connect(updateMusic)
	Workspace:GetAttributeChangedSignal("MatchState"):Connect(updateMusic)
	updateMusic()
end

return SoundController
