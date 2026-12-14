--[[
	CombatService
	Plek in Studio: ServerScriptService > Services > CombatService (ModuleScript)

	Taak: Guardians laten aanvallen (GDD hoofdstuk 16).

	- Eén Heartbeat-lus voor alle Guardians.
	- Iedere Guardian wacht AttackInterval seconden tussen twee aanvallen.
	- Doelen volgens de doelkeuze van de Guardian (Eerste, Laatste, Sterkste, Zwakste,
	  Dichtstbij). Met upgradepad "Dubbel schot" schiet hij op meerdere vijanden tegelijk.
	- Stats (schade, range, snelheid) komen uit de GuardianService, inclusief upgrades.
	- Splash (Lavahamer): schade aan iedere vijand binnen SplashRadius rond het doel.
	- Slow (Kristalmagiër): iedere geraakte vijand loopt een tijdje langzamer.
	  Iedere vijand wordt per aanval maar één keer geraakt.
	- De server doet de schade direct (Humanoid:TakeDamage). Er is geen echte pijl op de server.
	- Daarna stuurt de server ReplicatedStorage > Remotes > GuardianFired naar alle clients.
	  De client tekent een pijl (alleen voor het oog, zie VFXController).
	- De Guardian draait naar zijn doel.

	Een dode vijand levert Essence op via EnemyService.EnemyKilled (zie WaveService).

	Controle in de Output: bij de eerste aanval van een potje en na iedere wave schrijft
	deze service een regel, bijvoorbeeld "[CombatService] Wave 1: 34 aanvallen door 2 Guardians".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local EnemyService = require(ServicesFolder:WaitForChild("EnemyService"))
local GuardianService = require(ServicesFolder:WaitForChild("GuardianService"))
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))

local MUZZLE_FALLBACK_HEIGHT = 3 -- studs boven de grond als een model geen Muzzle-part heeft
local MAX_SPLASH_TARGETS = 100
local LOG_PREFIX = "[CombatService]"

local CombatService = {}

local initialized = false
local firedRemote: RemoteEvent
local attacksThisWave = 0
local firstAttackLogged = false

-- Draai de Guardian om zijn eigen as, zodat hij naar het doel kijkt.
local function faceTarget(record, targetPosition: Vector3)
	local pivot = record.Model:GetPivot()
	local from = pivot.Position
	local flatTarget = Vector3.new(targetPosition.X, from.Y, targetPosition.Z)
	if (flatTarget - from).Magnitude < 0.05 then
		return
	end
	record.Model:PivotTo(CFrame.lookAt(from, flatTarget))
end

local function getMuzzlePosition(record): Vector3
	if record.Muzzle and record.Muzzle.Parent then
		return record.Muzzle.Position
	end
	return record.Position + Vector3.new(0, MUZZLE_FALLBACK_HEIGHT, 0)
end

local function step(deltaTime: number)
	if not WaveService.IsMatchActive() then
		return
	end

	for _, record in ipairs(GuardianService.GetGuardians()) do
		record.Cooldown -= deltaTime
		if record.Cooldown <= 0 then
			local stats = record.Stats
			local targets = EnemyService.FindTargets(record.Position, stats.Range, record.TargetMode, stats.Targets)
			if #targets > 0 then
				record.Cooldown = stats.AttackInterval
				attacksThisWave += 1
				if not firstAttackLogged then
					firstAttackLogged = true
					print(string.format("%s Eerste aanval: %s op %s", LOG_PREFIX, record.GuardianId, targets[1].Model.Name))
				end
				faceTarget(record, targets[1].Root.Position)
				local muzzlePosition = getMuzzlePosition(record)
				local alreadyHit = {}

				local function hit(enemy)
					if alreadyHit[enemy.Humanoid] then
						return
					end
					alreadyHit[enemy.Humanoid] = true
					if stats.SlowPercent > 0 then
						EnemyService.ApplySlow(enemy.Model, stats.SlowPercent, stats.SlowDuration)
					end
					enemy.Humanoid:TakeDamage(stats.Damage)
				end

				for _, target in ipairs(targets) do
					local targetPosition = target.Root.Position
					if stats.SplashRadius > 0 then
						for _, nearby in ipairs(EnemyService.FindTargets(targetPosition, stats.SplashRadius, "First", MAX_SPLASH_TARGETS)) do
							hit(nearby)
						end
					else
						hit(target)
					end
					firedRemote:FireAllClients(record.Model, muzzlePosition, targetPosition)
				end
			else
				-- Niemand in range: klaar om meteen te schieten zodra er iemand komt.
				record.Cooldown = 0
			end
		end
	end
end

-- Eén keer aanroepen bij het opstarten van de server, ná GuardianService.Init().
function CombatService.Init()
	if initialized then
		return
	end
	initialized = true

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local existing = remotes:FindFirstChild("GuardianFired")
	if existing then
		firedRemote = existing
	else
		firedRemote = Instance.new("RemoteEvent")
		firedRemote.Name = "GuardianFired"
		firedRemote.Parent = remotes
	end

	RunService.Heartbeat:Connect(step)

	WaveService.MatchStarted:Connect(function()
		attacksThisWave = 0
		firstAttackLogged = false
	end)
	WaveService.WaveCompleted:Connect(function(waveNumber)
		print(string.format("%s Wave %d: %d aanvallen door %d Guardians", LOG_PREFIX, waveNumber, attacksThisWave, #GuardianService.GetGuardians()))
		attacksThisWave = 0
	end)
	print(LOG_PREFIX, "Klaar")
end

return CombatService
