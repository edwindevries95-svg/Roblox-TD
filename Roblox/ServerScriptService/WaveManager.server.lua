--[[
	WaveManager
	Plek in Studio: ServerScriptService > WaveManager (Script)

	Opstartscript: zet alle services klaar.

	Volgorde:
	1. WaveService     (zet ook EnemyService, BaseService en EssenceService klaar)
	2. GuardianService (plaatsen; maakt ReplicatedStorage > Remotes)
	3. CombatService   (Guardians laten aanvallen)
	4. MatchService    (lobby Prism Haven, wereld kiezen, naar de arena en terug)

	Normaal (WaveConfig.Match.AutoStart = false):
	  spelers beginnen in de lobby en kiezen bij een portaal een wereld. Dan bouwt de
	  MapService de map met terrain, en begint het potje met 30 seconden voorbereiding.

	Testmodus (WaveConfig.Match.AutoStart = true):
	  geen lobby. Het potje start meteen op Workspace > Waypoints uit de testopstelling.

	Het verloop van een potje staat in ServerScriptService > Services > WaveService.
	De instellingen (aantal waves, pauzes, levens) staan in
	ReplicatedStorage > Modules > WaveConfig, onder WaveConfig.Match.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))
local GuardianService = require(ServicesFolder:WaitForChild("GuardianService"))
local CombatService = require(ServicesFolder:WaitForChild("CombatService"))
local MatchService = require(ServicesFolder:WaitForChild("MatchService"))

local hasTestPath = WaveService.Init()
GuardianService.Init()
CombatService.Init()

if WaveService.ShouldAutoStart() then
	MatchService.Init(true)
	if hasTestPath then
		MatchService.StartTestMatch()
	else
		warn("[WaveManager] AutoStart staat aan, maar er is geen Workspace > Waypoints. Het potje wordt niet gestart.")
	end
else
	MatchService.Init(false)
	print("[WaveManager] Klaar. Kies een wereld bij een portaal in de lobby.")
end
