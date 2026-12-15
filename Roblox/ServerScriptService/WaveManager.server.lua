--[[
	WaveManager
	Plek in Studio: ServerScriptService > WaveManager (Script)

	Opstartscript: zet alle services klaar.

	Volgorde:
	1. DataService     (Coins, je Guardians en je team laden en opslaan)
	2. WaveService     (zet ook EnemyService, BaseService en EssenceService klaar)
	3. GuardianService (plaatsen; alleen Guardians uit je team)
	4. CombatService   (Guardians laten aanvallen)
	5. BossService     (fases en aanvallen van bosses, zoals Thornmaw in wave 15)
	6. GameSpeedService (snelheid 1x/2x: iedereen moet akkoord zijn; de klok zelf is GameClock)
	7. ShopService     (kisten in de lobby: Coins, gratis en Robux)
	8. MatchService    (lobby Prism Haven, wereld kiezen, naar de arena en terug)
	9. LeaderboardService (de drie ranglijsten in de lobby; niet in testmodus)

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
local DataService = require(ServicesFolder:WaitForChild("DataService"))
local ShopService = require(ServicesFolder:WaitForChild("ShopService"))
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))
local GuardianService = require(ServicesFolder:WaitForChild("GuardianService"))
local CombatService = require(ServicesFolder:WaitForChild("CombatService"))
local BossService = require(ServicesFolder:WaitForChild("BossService"))
local GameSpeedService = require(ServicesFolder:WaitForChild("GameSpeedService"))
local MatchService = require(ServicesFolder:WaitForChild("MatchService"))
local LeaderboardService = require(ServicesFolder:WaitForChild("LeaderboardService"))

DataService.Init()
local hasTestPath = WaveService.Init()
GuardianService.Init()
CombatService.Init()
BossService.Init()
GameSpeedService.Init()
ShopService.Init()

if WaveService.ShouldAutoStart() then
	MatchService.Init(true)
	if hasTestPath then
		MatchService.StartTestMatch()
	else
		warn("[WaveManager] AutoStart staat aan, maar er is geen Workspace > Waypoints. Het potje wordt niet gestart.")
	end
else
	MatchService.Init(false)
	-- Na MatchService.Init: dan staat de lobby er en zijn de ranglijstborden gebouwd.
	LeaderboardService.Init()
	print("[WaveManager] Klaar. Stap op een tegel bij een portaal om een wereld te kiezen.")
end
