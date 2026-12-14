--[[
	ProfileConfig
	Plek in Studio: ReplicatedStorage > Modules > ProfileConfig (ModuleScript)

	Instellingen voor wat bewaard blijft tussen potjes (GDD hoofdstuk 12 en 16):
	Coins, welke Guardians je hebt en je team (loadout).
	Pas de getallen hier aan in plaats van de code.
]]

local ProfileConfig = {}

-- Naam van de DataStore. Verander je dit, dan begint iedereen opnieuw.
ProfileConfig.DataStoreName = "SR_PlayerData_v1"
ProfileConfig.Version = 1

-- Nieuwe speler
ProfileConfig.StartCoins = 500
ProfileConfig.StarterGuardians = { "Boogschutter", "Kristalmagier", "Lavahamer", "GehoorndeRidder" }

-- Team (loadout): zoveel Guardians neem je mee naar een potje (GDD: 5).
ProfileConfig.LoadoutSize = 5

-- Coins na een potje, voor iedere speler in de arena.
-- Gewonnen: VictoryBase + PerWave x aantal gehaalde waves. Verloren of gestopt: PerWave x gehaalde waves.
ProfileConfig.CoinRewards = {
	VictoryBase = 100,
	PerWave = 30,
}

-- Automatisch opslaan, in seconden.
ProfileConfig.AutosaveInterval = 60

return ProfileConfig
