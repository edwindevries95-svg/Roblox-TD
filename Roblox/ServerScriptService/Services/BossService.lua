--[[
	BossService
	Plek in Studio: ServerScriptService > Services > BossService (ModuleScript)

	Taak: de fases en aanvallen van bosses (GDD hoofdstuk 10). De eerste boss is
	Thornmaw, aan het eind van wave 15 op Lanternroot Glade.

	Hoe het werkt (een "fase-machine"):
	- Een boss is een gewone vijand uit WaveConfig.EnemyTypes, met een extra tabel Boss.
	  Daarin staan de fases: vanaf welk deel van zijn HP een fase begint (AtHealth), en
	  welke aanval hij in die fase doet. Een nieuwe boss is dus vooral data.
	- De EnemyService spawnt de boss en laat via het signaal EnemySpawned weten dat hij er is.
	- Iedere frame kijkt deze service per boss: is hij onder de grens van de volgende fase?
	  En is het tijd voor de volgende aanval?
	- Iedere aanval krijgt eerst een waarschuwing (standaard 2 s), zodat spelers zien wat er komt.
	  De server bepaalt alles; de client krijgt alleen signalen voor beeld en tekst.

	Aanvallen (Attack.Kind):
	- "Bramble"   (Doornmuur): één Guardian valt `Duration` seconden niet aan. Liefst een
	              Guardian die aanvalt (geen Farm) en nog niet uitgeschakeld is.
	- "SeedBurst" (Zaadstorm): `Count` vijanden van type `Spawn` verschijnen vlak achter de boss.
	Een fase kan ook Regen hebben (Bloei van Verderf): de boss geneest dat deel van zijn
	max HP per seconde. Vuurschade (Lavahamer, Ignar) houdt dat tegen.

	Voor de client:
	- Attributen op het boss-model: Boss (true), BossTitle, BossPhase (1, 2, 3), BossPhaseName.
	- Remotes > BossEvent (RemoteEvent, server naar alle clients):
	    ("Warn", aanvalsoort, positie, seconden)  waarschuwing vooraf
	    ("Bramble", positie, seconden)            doornmuur om een Guardian
	    ("SeedBurst", positie)                    zaden bij de boss
	    ("Phase", fasenummer, naam, uitleg)        nieuwe fase
	    ("Intro", model, vijandtype)               boss verschijnt: naamkaart en camerashot
	                                              (BossIntroController; WaveConfig.BossIntro)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local WaveConfig = require(ModulesFolder:WaitForChild("WaveConfig"))

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local EnemyService = require(ServicesFolder:WaitForChild("EnemyService"))
local GameClock = require(ServicesFolder:WaitForChild("GameClock"))
local GuardianService = require(ServicesFolder:WaitForChild("GuardianService"))
local CombatService = require(ServicesFolder:WaitForChild("CombatService"))

local LOG_PREFIX = "[BossService]"
local DEFAULT_WARNING = 2 -- seconden
local SEED_SPACING = 3 -- studs tussen de vijanden van een Zaadstorm

local BossService = {}

local initialized = false
local bossEvent: RemoteEvent

type Pending = { Attack: any, TimeLeft: number, Target: any?, Position: Vector3 }
type Boss = {
	Model: Model,
	Humanoid: Humanoid,
	Config: any,
	Phase: number,
	Timer: number,
	Pending: Pending?,
}

local bosses: { Boss } = {}

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

local function isNumber(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function rootOf(model: Model): BasePart?
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- Kiest een Guardian voor de Doornmuur: liefst een die aanvalt en nog niet uit staat.
local function pickBrambleTarget()
	local preferred, others = {}, {}
	for _, record in ipairs(GuardianService.GetGuardians()) do
		if record.Model and record.Model.Parent then
			local attacks = record.Stats == nil or record.Stats.Kind ~= "Farm"
			local disabled = (record.DisabledTime or 0) > 0
			if attacks and not disabled then
				table.insert(preferred, record)
			else
				table.insert(others, record)
			end
		end
	end
	local list = if #preferred > 0 then preferred else others
	if #list == 0 then
		return nil
	end
	return list[math.random(1, #list)]
end

-- Fase-nummer bij een deel van de HP: de laatste fase waarvan de grens bereikt is.
local function phaseFor(config, fraction: number): number
	local phase = 1
	for index, info in ipairs(config.Phases) do
		if isNumber(info.AtHealth) and fraction <= info.AtHealth then
			phase = index
		end
	end
	return phase
end

--------------------------------------------------------------------------------
-- Fases en aanvallen
--------------------------------------------------------------------------------

local function enterPhase(boss: Boss, phase: number)
	boss.Phase = phase
	boss.Timer = 0
	boss.Pending = nil
	local info = boss.Config.Phases[phase]
	boss.Model:SetAttribute("BossPhase", phase)
	boss.Model:SetAttribute("BossPhaseName", info.Name or "")
	if isNumber(info.Regen) and info.Regen > 0 then
		EnemyService.SetRegen(boss.Model, { Percent = info.Regen, Delay = 0 })
	end
	if phase > 1 then
		bossEvent:FireAllClients("Phase", phase, info.Name or "", info.Hint or "")
		print(string.format("%s %s gaat naar fase %d: %s", LOG_PREFIX, boss.Model.Name, phase, info.Name or "?"))
	end
end

-- Begint een aanval: kiest het doel en stuurt de waarschuwing.
local function prepareAttack(boss: Boss, attack)
	local root = rootOf(boss.Model)
	if not root then
		return
	end
	local warning = if isNumber(attack.Warning) then math.max(0, attack.Warning) else DEFAULT_WARNING
	local pending: Pending = { Attack = attack, TimeLeft = warning, Target = nil, Position = root.Position }
	if attack.Kind == "Bramble" then
		local target = pickBrambleTarget()
		if not target then
			-- Geen Guardians: niets om in te sluiten. Later opnieuw proberen.
			boss.Timer = 0
			return
		end
		pending.Target = target
		pending.Position = target.Position
	end
	boss.Pending = pending
	bossEvent:FireAllClients("Warn", attack.Kind, pending.Position, warning)
end

-- Voert een aanval uit na de waarschuwing.
local function performAttack(boss: Boss, pending: Pending)
	local attack = pending.Attack
	if attack.Kind == "Bramble" then
		local target = pending.Target
		-- De Guardian kan intussen verkocht zijn.
		if target and target.Model and target.Model.Parent then
			local duration = if isNumber(attack.Duration) then attack.Duration else 4
			CombatService.DisableGuardian(target, duration)
			bossEvent:FireAllClients("Bramble", target.Position, duration)
		end
	elseif attack.Kind == "SeedBurst" then
		local distance = EnemyService.GetDistance(boss.Model)
		local root = rootOf(boss.Model)
		if distance and root and type(attack.Spawn) == "string" then
			local wave = Workspace:GetAttribute("CurrentWave")
			local waveNumber = if isNumber(wave) and wave >= 1 then wave else 1
			local count = if isNumber(attack.Count) then math.clamp(math.floor(attack.Count), 1, 10) else 1
			for index = 1, count do
				EnemyService.Spawn(attack.Spawn, waveNumber, math.max(0, distance - index * SEED_SPACING))
			end
			bossEvent:FireAllClients("SeedBurst", root.Position)
		end
	else
		warn(LOG_PREFIX, "Onbekende aanval:", tostring(attack.Kind))
	end
end

local function stepBoss(boss: Boss, deltaTime: number)
	local humanoid = boss.Humanoid
	if humanoid.MaxHealth <= 0 then
		return
	end
	local fraction = humanoid.Health / humanoid.MaxHealth
	local phase = phaseFor(boss.Config, fraction)
	-- Fases gaan alleen vooruit: geneest hij boven de grens, dan blijft hij in zijn fase.
	if phase > boss.Phase then
		enterPhase(boss, phase)
	end

	local attack = boss.Config.Phases[boss.Phase].Attack
	if type(attack) ~= "table" then
		return
	end
	local pending = boss.Pending
	if pending then
		pending.TimeLeft -= deltaTime
		if pending.TimeLeft <= 0 then
			boss.Pending = nil
			boss.Timer = 0
			performAttack(boss, pending)
		end
		return
	end
	boss.Timer += deltaTime
	local every = if isNumber(attack.Every) and attack.Every > 0 then attack.Every else 10
	local warning = if isNumber(attack.Warning) then attack.Warning else DEFAULT_WARNING
	if boss.Timer >= math.max(0, every - warning) then
		prepareAttack(boss, attack)
	end
end

local function step(deltaTime: number)
	deltaTime = GameClock.Scale(deltaTime) -- fases en aanvallen volgen de spelklok
	local index = 1
	while index <= #bosses do
		local boss = bosses[index]
		if boss.Model.Parent == nil or boss.Humanoid.Health <= 0 then
			table.remove(bosses, index)
		else
			stepBoss(boss, deltaTime)
			index += 1
		end
	end
end

local function onEnemySpawned(model: Model, typeKey: string)
	local stats = WaveConfig.EnemyTypes[typeKey]
	local config = stats and stats.Boss
	if type(config) ~= "table" or type(config.Phases) ~= "table" or #config.Phases == 0 then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	model:SetAttribute("Boss", true)
	model:SetAttribute("BossTitle", config.Title or stats.DisplayName or typeKey)
	local boss: Boss = { Model = model, Humanoid = humanoid, Config = config, Phase = 1, Timer = 0, Pending = nil }
	table.insert(bosses, boss)
	enterPhase(boss, 1)
	-- Boss-intro voor iedereen. Alleen beeld en geluid; de server wacht nergens op.
	bossEvent:FireAllClients("Intro", model, typeKey)
	print(string.format("%s %s is verschenen (%d HP)", LOG_PREFIX, config.Title or typeKey, humanoid.MaxHealth))
end

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Aantal bosses dat nu leeft (voor tests).
function BossService.GetActiveCount(): number
	return #bosses
end

-- Eén keer aanroepen bij het opstarten van de server, ná CombatService.Init().
function BossService.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local existing = remotes:FindFirstChild("BossEvent")
	if existing and existing:IsA("RemoteEvent") then
		bossEvent = existing
	else
		bossEvent = Instance.new("RemoteEvent")
		bossEvent.Name = "BossEvent"
		bossEvent.Parent = remotes
	end

	EnemyService.EnemySpawned:Connect(onEnemySpawned)
	RunService.Heartbeat:Connect(step)
	print(LOG_PREFIX, "Klaar")
end

return BossService
