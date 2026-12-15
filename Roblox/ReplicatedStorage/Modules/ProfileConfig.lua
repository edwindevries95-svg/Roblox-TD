--[[
	ProfileConfig
	Plek in Studio: ReplicatedStorage > Modules > ProfileConfig (ModuleScript)

	Instellingen voor wat bewaard blijft tussen potjes (GDD hoofdstuk 7, 12 en 16):
	Coins, welke Guardians je hebt, je team (loadout) en het level van iedere Guardian.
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

-- Levels van Guardians (GDD hoofdstuk 7). Een level blijft bewaard, ook na het potje.
-- Na een potje krijgen alle Guardians in je team XP. Is de XP-balk vol, dan kun je in het
-- Team-scherm een level omhoog voor Coins.
ProfileConfig.Levels = {
	MaxLevel = 20, -- daarna komt (later) de Awakening
	BonusPerLevel = 0.012, -- +1,2% schade, oogst en buff per level boven level 1
	XPPerWave = 10, -- per gehaalde wave, voor iedere Guardian in je team
	VictoryXP = 50, -- extra bij winst
	PlacedBonus = 0.5, -- +50% XP voor Guardians die je echt plaatste
	XPBase = 40, -- XP voor het volgende level: XPBase + XPPerLevel x huidig level
	XPPerLevel = 20,
	CoinsPerLevel = 25, -- Coins voor een level: 25 x het nieuwe level (1 naar 20 samen 5.225)
}

-- Hoeveel XP heeft een Guardian op `level` nodig voor het volgende level?
function ProfileConfig.GetXPToNext(level: number): number
	local levels = ProfileConfig.Levels
	return levels.XPBase + levels.XPPerLevel * level
end

-- Wat kost het om naar `newLevel` te gaan, in Coins?
function ProfileConfig.GetLevelCost(newLevel: number): number
	return ProfileConfig.Levels.CoinsPerLevel * newLevel
end

-- Hoeveel sterker is een Guardian op dit level? (1 = geen bonus; level 20 = 1,228)
function ProfileConfig.GetLevelMultiplier(level: number?): number
	local clamped = math.clamp(math.floor(tonumber(level) or 1), 1, ProfileConfig.Levels.MaxLevel)
	return 1 + (clamped - 1) * ProfileConfig.Levels.BonusPerLevel
end

-- Automatisch opslaan, in seconden.
ProfileConfig.AutosaveInterval = 60

-- Ranglijsten in de lobby (LeaderboardService). Een OrderedDataStore per lijst.
-- Nieuwe naam (bijvoorbeeld _v2) = een lege lijst; de oude blijft bewaard.
ProfileConfig.Leaderboards = {
	Stores = {
		Victories = "SR_Victories_v1",
		HighestWave = "SR_HighestWave_v1",
		Guardians = "SR_Guardians_v1",
	},
	WriteInterval = 60, -- iedere zoveel seconden veranderde cijfers opslaan
	RefreshInterval = 120, -- iedere zoveel seconden de borden opnieuw lezen
	ReadSpacing = 1, -- seconden tussen het lezen van de drie lijsten
}

return ProfileConfig
