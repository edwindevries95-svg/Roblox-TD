--[[
	EconomyConfig
	Plek in Studio: ReplicatedStorage > Modules > EconomyConfig (ModuleScript)

	De centrale plek voor de economie (GDD hoofdstuk 12): welke valuta's er zijn, wat je
	verdient en wat dingen kosten. Pas de getallen hier aan, niet in de code.

	De vijf valuta's (besluit eigenaar 15-12-2026):
	- Coins         basisprogressie: potjes, levels, kisten
	- Gems          eieren en speciale unlocks; later ook te koop met Robux
	- Shards        evolutie (Awakening en Ascension)
	- PrismShards   zeldzaam: fusion en de hoogste evolutie
	- EventTokens   per event een eigen teller (bijvoorbeeld EventTokens van "Kerst2026")
	Essence is geen valuta van het profiel: dat geld bestaat alleen tijdens een potje (WaveConfig.Essence).
	Mastery is voortgang per Guardian, geen valuta.

	Alleen de server verandert valuta's (DataService.AddCurrency en TrySpendCurrency).
	Iedere verandering komt in het logboek (Ledger) van het profiel, met de reden.

	Andere modules lezen hun getallen hier:
	- ProfileConfig.StartCoins, .CoinRewards en .Levels.CoinsPerLevel
	- ShopConfig: prijs van de Kristalkist en de Coins voor een dubbele Guardian
]]

local EconomyConfig = {}

-- Volgorde in schermen.
EconomyConfig.CurrencyOrder = { "Coins", "Gems", "Shards", "PrismShards", "EventTokens" }

-- Per valuta:
--   DisplayName  naam in beeld
--   Color        kleur in beeld
--   Start        hoeveel een nieuwe speler krijgt
--   Max          nooit meer dan dit (beschermt tegen fouten en misbruik)
--   PerEvent     true = een aparte teller per event (alleen EventTokens)
EconomyConfig.Currencies = {
	Coins = { DisplayName = "Coins", Color = Color3.fromRGB(255, 205, 90), Start = 500, Max = 1000000000 },
	Gems = { DisplayName = "Gems", Color = Color3.fromRGB(110, 220, 255), Start = 0, Max = 100000000 },
	Shards = { DisplayName = "Shards", Color = Color3.fromRGB(150, 230, 170), Start = 0, Max = 10000000 },
	PrismShards = { DisplayName = "Prism Shards", Color = Color3.fromRGB(255, 140, 230), Start = 0, Max = 1000000 },
	EventTokens = { DisplayName = "Event Tokens", Color = Color3.fromRGB(255, 170, 80), Start = 0, Max = 10000000, PerEvent = true },
}

--------------------------------------------------------------------------------
-- Bronnen: wat je verdient
--------------------------------------------------------------------------------
EconomyConfig.Sources = {
	-- Na een potje, voor iedere speler in de arena (MatchService).
	-- Gewonnen: VictoryBase + PerWave x gehaalde waves. Verloren of gestopt: PerWave x gehaalde waves.
	MatchCoins = {
		VictoryBase = 100,
		PerWave = 30,
	},
	-- Een Guardian uit een kist die je al hebt, wordt Coins (ShopService).
	DuplicateCoins = {
		Common = 40,
		Uncommon = 80,
		Rare = 150,
		Epic = 300,
		Legendary = 800,
		Mythic = 2000,
		-- Nieuwe rarities (Fase A stap 2). Deze Guardians komen nog niet uit kisten.
		Celestial = 4000,
		Divine = 8000,
		Secret = 10000,
	},
}

--------------------------------------------------------------------------------
-- Uitgaven: wat dingen kosten
--------------------------------------------------------------------------------
EconomyConfig.Sinks = {
	-- Een Guardian een level omhoog: CoinsPerLevel x het nieuwe level (DataService.TryLevelUp).
	LevelUpCoinsPerLevel = 25,
	-- Kisten die je met Coins koopt (ShopService). nil = niet te koop met Coins.
	BoxCoinPrice = {
		Kristalkist = 300,
	},
}

--------------------------------------------------------------------------------
-- Logboek
--------------------------------------------------------------------------------
EconomyConfig.Ledger = {
	Keep = 50, -- zoveel laatste transacties bewaart het profiel (voor controle bij problemen)
	PrintToOutput = true, -- iedere transactie ook in de Output van Studio
}

-- Hoe lang een reden in het logboek mag zijn (tekens).
EconomyConfig.MaxReasonLength = 40

return EconomyConfig
