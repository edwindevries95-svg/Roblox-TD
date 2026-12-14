--[[
	GuardianConfig
	Plek in Studio: ReplicatedStorage > Modules > GuardianConfig (ModuleScript)

	Alle getallen voor Guardians in het potje. Pas deze getallen aan in plaats van de code.
	De server gebruikt ze om te controleren en te rekenen, de client om knoppen en de
	range-cirkel te tonen. De server beslist altijd.

	Startwaarden uit het GDD (hoofdstuk 4 en 5). De Boogschutter heeft de waarden van een
	Common DPS-Guardian (gelijk aan Thornling).
]]

local GuardianConfig = {}

-- Per Guardian:
--   DisplayName     naam op de knop
--   ModelName       naam van het model in ReplicatedStorage > GuardianTemplates
--   Cost            plaatsingskosten in Essence
--   Damage          schade per aanval
--   AttackInterval  seconden tussen twee aanvallen
--   Range           bereik in studs (gemeten vanaf het midden van de Guardian, in de breedte)
--   MaxOnField      hoeveel van deze Guardian één speler tegelijk mag hebben (GDD: Common 6)
--   Targets         op hoeveel vijanden hij tegelijk schiet (standaard 1)
--   SplashRadius    (optioneel) schade aan alle vijanden binnen deze straal rond het doel
--   SlowPercent     (optioneel) hoeveel procent langzamer een geraakte vijand loopt
--   SlowDuration    (optioneel) hoe lang die vertraging duurt, in seconden. Slows stapelen
--                   niet: de sterkste telt (GDD hoofdstuk 5, Frostpup).
--   Effect          hoe de client de aanval tekent: "Arrow", "Bolt", "Slam" of "Slash"
--   EffectColor     kleur van dat effect
--   Paths           de twee upgradepaden (A en B) vanaf upgrade 3. Per upgrade-niveau de
--                   aanpassingen bovenop de algemene upgrades (zie GuardianConfig.Upgrades):
--                   DamageMult, RangeMult, RangeAdd, IntervalMult (lager = sneller), Targets,
--                   RadiusAdd, SlowAdd (procentpunten), SlowDurationAdd (seconden)
GuardianConfig.Guardians = {
	Boogschutter = {
		DisplayName = "Boogschutter",
		ModelName = "Boogschutter",
		Cost = 200,
		Damage = 15, -- was 12 (playtest 14-12-2026)
		AttackInterval = 1.0,
		Range = 14,
		MaxOnField = 6,
		Targets = 1,
		Effect = "Arrow",
		EffectColor = Color3.fromRGB(190, 90, 255),
		Paths = {
			A = {
				DisplayName = "Dubbel schot",
				Description = "Schiet op 2 vijanden tegelijk (-20% schade per pijl). Upgrade 4: 3 vijanden.",
				[3] = { Targets = 2, DamageMult = 0.8 },
				[4] = { Targets = 3, DamageMult = 1.15 },
			},
			B = {
				DisplayName = "Zware pijl",
				Description = "+60% schade en +4 range. Upgrade 4: nog sterker en sneller.",
				[3] = { DamageMult = 1.6, RangeAdd = 4 },
				[4] = { DamageMult = 1.35, IntervalMult = 0.85 },
			},
		},
	},

	-- Splash: slaat op de grond en raakt iedereen rond het doel. Kort bereik, traag maar zwaar.
	Lavahamer = {
		DisplayName = "Lavahamer",
		ModelName = "Lavahamer",
		Cost = 350,
		Damage = 20,
		AttackInterval = 2.0,
		Range = 9,
		MaxOnField = 5,
		Targets = 1,
		SplashRadius = 5,
		Effect = "Slam",
		EffectColor = Color3.fromRGB(255, 110, 30),
		Paths = {
			A = {
				DisplayName = "Brede slag",
				Description = "Splash-straal +2. Upgrade 4: nog +1 straal en +20% schade.",
				[3] = { RadiusAdd = 2 },
				[4] = { RadiusAdd = 1, DamageMult = 1.2 },
			},
			B = {
				DisplayName = "Magmakern",
				Description = "+70% schade. Upgrade 4: +40% schade en sneller slaan.",
				[3] = { DamageMult = 1.7 },
				[4] = { DamageMult = 1.4, IntervalMult = 0.85 },
			},
		},
	},

	-- Vertragen: magische schoten die vijanden langzamer maken (GDD: 30% slow, 2 seconden).
	Kristalmagier = {
		DisplayName = "Kristalmagiër",
		ModelName = "Kristalmagier",
		Cost = 250,
		Damage = 5,
		AttackInterval = 1.2,
		Range = 12,
		MaxOnField = 6,
		Targets = 1,
		SlowPercent = 30,
		SlowDuration = 2,
		Effect = "Bolt",
		EffectColor = Color3.fromRGB(110, 170, 255),
		Paths = {
			A = {
				DisplayName = "Kristalveld",
				Description = "Vertraagt 2 vijanden tegelijk, 40% slow. Upgrade 4: 3 vijanden, 50% slow.",
				[3] = { Targets = 2, SlowAdd = 10 },
				[4] = { Targets = 3, SlowAdd = 10 },
			},
			B = {
				DisplayName = "Arcane schicht",
				Description = "+100% schade en +3 range. Upgrade 4: slow duurt 1 seconde langer.",
				[3] = { DamageMult = 2.0, RangeAdd = 3 },
				[4] = { DamageMult = 1.3, SlowDurationAdd = 1 },
			},
		},
	},

	-- Sterk van dichtbij: veel schade op één doel, kort bereik. Goed tegen de Obsidian Brute.
	GehoorndeRidder = {
		DisplayName = "Gehoornde Ridder",
		ModelName = "GehoorndeRidder",
		Cost = 400,
		Damage = 38,
		AttackInterval = 1.6,
		Range = 8,
		MaxOnField = 5,
		Targets = 1,
		Effect = "Slash",
		EffectColor = Color3.fromRGB(255, 150, 60),
		Paths = {
			A = {
				DisplayName = "Vlammend zwaard",
				Description = "+50% schade. Upgrade 4: slaat 25% sneller.",
				[3] = { DamageMult = 1.5 },
				[4] = { IntervalMult = 0.75 },
			},
			B = {
				DisplayName = "Wijde zwaai",
				Description = "Raakt 2 vijanden tegelijk, +2 range. Upgrade 4: 3 vijanden.",
				[3] = { Targets = 2, RangeAdd = 2 },
				[4] = { Targets = 3, DamageMult = 1.2 },
			},
		},
	},
}

-- Algemene upgrades in het potje (GDD hoofdstuk 4). Geldt voor iedere Guardian.
-- CostMult: kosten als factor van de plaatsingskosten. Volledig upgraden kost 6,1 x de plaatsingskosten.
GuardianConfig.Upgrades = {
	[1] = { CostMult = 0.6, DamageMult = 1.3 },
	[2] = { CostMult = 0.9, DamageMult = 1.2, RangeMult = 1.1 },
	[3] = { CostMult = 1.4 }, -- plus het gekozen pad
	[4] = { CostMult = 2.2 }, -- plus het gekozen pad
}
GuardianConfig.MaxUpgrade = 4
GuardianConfig.PathChoiceLevel = 3 -- bij deze upgrade kies je pad A of B

-- Verkopen (GDD hoofdstuk 3): 70% terug, 100% in dezelfde wave waarin je hem plaatste.
GuardianConfig.SellRefund = 0.7
GuardianConfig.SellRefundSameWave = 1.0

-- Doelkeuze (GDD hoofdstuk 4). De eerste is de standaard.
GuardianConfig.TargetModes = { "First", "Last", "Strongest", "Weakest", "Closest" }
GuardianConfig.TargetModeNames = {
	First = "Eerste",
	Last = "Laatste",
	Strongest = "Sterkste",
	Weakest = "Zwakste",
	Closest = "Dichtstbij",
}

-- Volgorde van de knoppen onderin het scherm.
GuardianConfig.ButtonOrder = { "Boogschutter", "Kristalmagier", "Lavahamer", "GehoorndeRidder" }

-- Regels voor plaatsen (GDD hoofdstuk 3 en 16).
GuardianConfig.Placement = {
	MaxPerPlayerSolo = 20, -- maximaal aantal Guardians als je alleen speelt
	MaxPerPlayerCoop = 12, -- maximaal aantal per speler in co-op
	MinDistanceFromPath = 6, -- studs vanaf het midden van het pad (de weg is 8 breed, dus 2 studs vanaf de rand)
	MinDistanceBetween = 3.5, -- studs tussen twee Guardians
	MaxGroundSlope = 30, -- graden; steilere grond telt niet als plaatsbaar
	RequestCooldown = 0.1, -- seconden tussen twee plaatsverzoeken van één speler (GDD: max 10 per seconde)
}

--------------------------------------------------------------------------------
-- Rekenfuncties. Server en client gebruiken dezelfde, zodat het scherm klopt met wat de server doet.
--------------------------------------------------------------------------------

-- De stats van een Guardian op een bepaald upgrade-niveau (0-4) met pad "A", "B" of nil.
-- Geeft { Damage, Range, AttackInterval, Targets, SplashRadius, SlowPercent, SlowDuration } terug,
-- of nil als de Guardian niet bestaat. SplashRadius en SlowPercent zijn 0 als hij dat niet heeft.
function GuardianConfig.GetStats(guardianId: string, level: number, path: string?)
	local base = GuardianConfig.Guardians[guardianId]
	if not base then
		return nil
	end
	local stats = {
		Damage = base.Damage,
		Range = base.Range,
		AttackInterval = base.AttackInterval,
		Targets = base.Targets or 1,
		SplashRadius = base.SplashRadius or 0,
		SlowPercent = base.SlowPercent or 0,
		SlowDuration = base.SlowDuration or 0,
	}
	for upgradeLevel = 1, math.min(level, GuardianConfig.MaxUpgrade) do
		local changes = { GuardianConfig.Upgrades[upgradeLevel] }
		if upgradeLevel >= GuardianConfig.PathChoiceLevel and path and base.Paths and base.Paths[path] then
			table.insert(changes, base.Paths[path][upgradeLevel])
		end
		for _, change in ipairs(changes) do
			stats.Damage *= change.DamageMult or 1
			stats.Range = stats.Range * (change.RangeMult or 1) + (change.RangeAdd or 0)
			stats.AttackInterval *= change.IntervalMult or 1
			stats.Targets = change.Targets or stats.Targets
			stats.SplashRadius += change.RadiusAdd or 0
			stats.SlowPercent += change.SlowAdd or 0
			stats.SlowDuration += change.SlowDurationAdd or 0
		end
	end
	stats.Damage = math.floor(stats.Damage * 10 + 0.5) / 10
	stats.Range = math.floor(stats.Range * 10 + 0.5) / 10
	stats.AttackInterval = math.floor(stats.AttackInterval * 100 + 0.5) / 100
	stats.SlowPercent = math.clamp(stats.SlowPercent, 0, 90)
	return stats
end

-- Wat kost de upgrade naar dit niveau (1-4)? Geeft nil als dat niveau niet bestaat.
function GuardianConfig.GetUpgradeCost(guardianId: string, toLevel: number): number?
	local base = GuardianConfig.Guardians[guardianId]
	local upgrade = GuardianConfig.Upgrades[toLevel]
	if not base or not upgrade then
		return nil
	end
	return math.floor(base.Cost * upgrade.CostMult + 0.5)
end

-- Hoeveel Essence krijg je terug bij verkopen?
-- invested: alles wat erin zit (plaatsen + upgrades). sameWave: verkocht in de wave van plaatsen.
function GuardianConfig.GetSellValue(invested: number, sameWave: boolean): number
	local factor = if sameWave then GuardianConfig.SellRefundSameWave else GuardianConfig.SellRefund
	return math.floor(invested * factor)
end

return GuardianConfig
