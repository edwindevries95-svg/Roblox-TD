--[[
	WaveManager
	Plek in Studio: ServerScriptService > WaveManager (Script)

	Opstartscript: zet alle services klaar en start het potje als
	WaveConfig.Match.AutoStart aan staat.

	Volgorde:
	1. WaveService     (zet ook EnemyService, BaseService en EssenceService klaar)
	2. GuardianService (plaatsen; maakt ReplicatedStorage > Remotes)
	3. CombatService   (Guardians laten aanvallen)

	Het verloop van een potje staat in ServerScriptService > Services > WaveService.
	De instellingen (aantal waves, pauzes, levens) staan in
	ReplicatedStorage > Modules > WaveConfig, onder WaveConfig.Match.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))
local GuardianService = require(ServicesFolder:WaitForChild("GuardianService"))
local CombatService = require(ServicesFolder:WaitForChild("CombatService"))

if not WaveService.Init() then
	warn("[WaveManager] Geen geldig pad gevonden. Het potje wordt niet gestart.")
	return
end

GuardianService.Init()
CombatService.Init()

if WaveService.ShouldAutoStart() then
	WaveService.Start()
else
	print("[WaveManager] AutoStart staat uit (WaveConfig.Match.AutoStart). Het potje wacht op WaveService.Start().")
end
