--[[
	ShopConfig
	Plek in Studio: ReplicatedStorage > Modules > ShopConfig (ModuleScript)

	De kisten in de lobby. Server en scherm gebruiken precies deze getallen: de kansen die je
	in beeld ziet, zijn de kansen waarmee de server trekt (GDD hoofdstuk 6, Roblox-regels).

	Per kist:
	  DisplayName   naam in beeld
	  CoinPrice     prijs in Coins (nil = niet te koop met Coins)
	  ProductId     Developer Product voor Robux (0 = nog niet ingesteld). Maak het product aan
	                op create.roblox.com > jouw game > Monetization > Developer Products en zet
	                het nummer hier.
	  RobuxPrice    prijs die in beeld staat (moet gelijk zijn aan de prijs van het product)
	  FreePerDay    zoveel keer per dag gratis te openen (telt per UTC-dag, niet opsparen)
	  Odds          kans per rarity in procenten (samen 100)
	  Color         kleur van de kist in de lobby
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EconomyConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("EconomyConfig"))

local ShopConfig = {}

ShopConfig.BoxOrder = { "Kristalkist", "Prismakist" }

ShopConfig.Boxes = {
	Kristalkist = {
		DisplayName = "Kristalkist",
		CoinPrice = EconomyConfig.Sinks.BoxCoinPrice.Kristalkist, -- instellen in EconomyConfig
		FreePerDay = 5,
		Odds = { Common = 40, Uncommon = 35, Rare = 18, Epic = 6, Legendary = 0.9, Mythic = 0.1 },
		Color = Color3.fromRGB(110, 220, 255),
	},
	Prismakist = {
		DisplayName = "Prismakist",
		ProductId = 0,
		RobuxPrice = 99,
		Odds = { Rare = 50, Epic = 35, Legendary = 12, Mythic = 3 },
		Color = Color3.fromRGB(255, 120, 200),
	},
}

-- Heb je een Guardian al, dan krijg je Coins in plaats daarvan.
ShopConfig.DuplicateCoins = EconomyConfig.Sources.DuplicateCoins -- instellen in EconomyConfig

-- Minimaal zoveel seconden tussen twee kisten van dezelfde speler (GDD: max 2 per seconde).
ShopConfig.RequestCooldown = 0.5

return ShopConfig
