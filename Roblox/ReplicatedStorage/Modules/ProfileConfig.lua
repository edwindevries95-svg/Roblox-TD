--[[
	ProfileConfig
	Plek in Studio: ReplicatedStorage > Modules > ProfileConfig (ModuleScript)

	Instellingen voor wat bewaard blijft tussen potjes (GDD hoofdstuk 7, 12 en 16):
	Coins, welke Guardians je hebt, je team (loadout) en het level van iedere Guardian.
	Pas de getallen hier aan in plaats van de code.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EconomyConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("EconomyConfig"))

local ProfileConfig = {}

-- Naam van de DataStore. Verander je dit, dan begint iedereen opnieuw.
ProfileConfig.DataStoreName = "SR_PlayerData_v1"
-- Versie van het profiel. Versie 2 (Fase A stap 1): valuta's (Gems, Shards, Prism Shards,
-- Event Tokens), logboek en sessie-lock. Oude profielen worden bij het laden omgezet
-- (ProfileMigrations); de oude versie wordt eerst als backup bewaard.
ProfileConfig.Version = 2

-- Backup van een profiel van voor de omzetting, sleutel "Player_<UserId>_v<oude versie>".
ProfileConfig.BackupDataStoreName = "SR_PlayerData_Backup_v1"

-- Sessie-lock: een profiel is steeds van één server tegelijk. Zo kan een tweede server
-- nooit oudere gegevens over nieuwere heen schrijven.
ProfileConfig.Session = {
	LockExpire = 300, -- seconden; is een lock zo lang niet ververst (server gecrasht), dan mag een andere server hem overnemen
	WaitSeconds = 40, -- zo lang wacht een nieuwe server op een lock van een andere server (die slaat dan nog op)
	RetryInterval = 7, -- seconden tussen twee pogingen (Roblox staat max. 1 schrijfactie per 6 s per sleutel toe)
	SaveRetries = 3, -- pogingen bij opslaan als je weggaat of de server stopt
}

-- Nieuwe speler
ProfileConfig.StartCoins = EconomyConfig.Currencies.Coins.Start -- instellen in EconomyConfig
ProfileConfig.StarterGuardians = { "Boogschutter", "Kristalmagier", "Lavahamer", "GehoorndeRidder" }

-- Team (loadout): zoveel Guardians neem je mee naar een potje (GDD: 5).
ProfileConfig.LoadoutSize = 5

-- Coins na een potje, voor iedere speler in de arena.
-- Gewonnen: VictoryBase + PerWave x aantal gehaalde waves. Verloren of gestopt: PerWave x gehaalde waves.
ProfileConfig.CoinRewards = EconomyConfig.Sources.MatchCoins -- instellen in EconomyConfig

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
	CoinsPerLevel = EconomyConfig.Sinks.LevelUpCoinsPerLevel, -- Coins voor een level (instellen in EconomyConfig): 25 x het nieuwe level (1 naar 20 samen 5.225)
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
