--[[
	WaveManager
	Plek in Studio: ServerScriptService > WaveManager (Script)

	Start de waves. Het spawnen en bewegen van vijanden gebeurt in
	ServerScriptService > Services > EnemyService.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local WaveConfig = require(ModulesFolder:WaitForChild("WaveConfig"))

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local EnemyService = require(ServicesFolder:WaitForChild("EnemyService"))
local BaseService = require(ServicesFolder:WaitForChild("BaseService"))

local pathOk = EnemyService.Init()
if not pathOk then
	warn("[WaveManager] Geen geldig pad gevonden. Waves worden niet gestart.")
	return
end

local EnemiesFolder = EnemyService.GetEnemiesFolder()

-- Basis: 100 levens (GDD hoofdstuk 3). Een vijand aan het einde doet zijn BaseDamage.
BaseService.Reset(100)
EnemyService.EnemyReachedEnd:Connect(function(enemyTypeKey, baseDamage)
	BaseService.ApplyDamage(baseDamage, enemyTypeKey)
end)

local function runWave(waveNumber: number)
	print(string.format("[WaveManager] Start Wave %d", waveNumber))
	local groups = WaveConfig.GetWaveGroups(waveNumber)

	for _, group in ipairs(groups) do
		for _ = 1, group.Count do
			EnemyService.Spawn(group.Type, waveNumber)
			task.wait(group.Interval)
		end
		if group.DelayAfter and group.DelayAfter > 0 then
			task.wait(group.DelayAfter)
		end
	end

	-- Wacht tot alle enemies van deze wave zijn verslagen of het einde hebben bereikt
	while #EnemiesFolder:GetChildren() > 0 do
		task.wait(0.5)
	end

	print(string.format("[WaveManager] Wave %d voltooid!", waveNumber))
end

-- Voorbeeldloop: start wave 1 t/m 5 met pauze tussendoor
-- (wordt in stap 3 van de audit configureerbaar gemaakt, zie BUG-004)
task.spawn(function()
	task.wait(3)
	for wave = 1, 5 do
		if BaseService.IsDestroyed() then
			print("[WaveManager] De basis is vernietigd. Er starten geen nieuwe waves.")
			return
		end
		runWave(wave)
		task.wait(5) -- Intermission tussen waves
	end
end)
