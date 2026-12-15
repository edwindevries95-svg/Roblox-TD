--[[
	GuardianConfig
	Plek in Studio: ReplicatedStorage > Modules > GuardianConfig (ModuleScript)

	Alle getallen voor Guardians in het potje. Pas deze getallen aan in plaats van de code.
	De server gebruikt ze om te controleren en te rekenen, de client om knoppen en de
	range-cirkel te tonen. De server beslist altijd.

	Startwaarden uit het GDD (hoofdstuk 4 en 5). De Boogschutter heeft de waarden van een
	Common DPS-Guardian (gelijk aan Thornling).

	Dit is DE Guardian-database (Fase A stap 2), gemaakt voor honderden Guardians:
	- De sleutel (bijvoorbeeld "Boogschutter") is het permanente Guardian-ID. Dat staat in de
	  opgeslagen profielen: NOOIT veranderen of hergebruiken. Een andere naam in beeld kan via
	  DisplayName.
	- Nieuwe Guardians kunnen hier, of in een eigen ModuleScript in de map
	  ReplicatedStorage > Modules > GuardianPacks (bijvoorbeeld één pack per wereld of seizoen).
	  Een pack geeft een tabel terug: { [GuardianId] = { ...dezelfde velden... } }.
	- Nieuwe rarities en elementen: alleen een regel in Rarities/RarityOrder of Elements erbij.
	- Bij het opstarten controleert de server alle gegevens (GuardianConfig.Validate). Fouten
	  komen als waarschuwing in de Output.

	Velden uit de opdracht en waar ze staan:
	  BaseDamage = Damage, AttackSpeed = 1 / AttackInterval, SpecialAbility = Ability (of Role),
	  Model = ModelName, EvolutionStages = Evolution, MasteryLevels = Mastery,
	  AvailableSkins = Skins, UnlockRequirements, ObtainableFrom, IsLimited, IsExclusive.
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
--   AOE             (optioneel) gebiedsaanval, zie "AOE-tabel" hieronder. Nieuwe Guardians
--                   gebruiken deze tabel. De oude losse velden (SplashRadius, ChainCount,
--                   ChainFalloff, ChainRange, LavaDps, LavaDuration) werken nog, maar niet
--                   samen met een AOE-tabel.
--   SplashRadius    (oud, optioneel) schade aan alle vijanden binnen deze straal rond het doel
--   SlowPercent     (optioneel) hoeveel procent langzamer een geraakte vijand loopt
--   SlowDuration    (optioneel) hoe lang die vertraging duurt, in seconden. Slows stapelen
--                   niet: de sterkste telt (GDD hoofdstuk 5, Frostpup).
--   Effect          hoe de client de aanval tekent: "Arrow", "Bolt", "Slam" of "Slash"
--   EffectColor     kleur van dat effect
--   Burns           true = vuurschade (houdt de genezing van een Mossmender tegen)
--   Rarity          sleutel uit GuardianConfig.Rarities (intern "Mythic", in beeld "Mythical")
--   Element         sleutel uit GuardianConfig.Elements; SecondaryElement (optioneel) voor een tweede
--   Role, Description  rol en uitleg in beeld
--   Ability         (optioneel) { Name, Description }: de speciale vaardigheid in beeld
--   Evolution       (optioneel) per stadium uit GuardianConfig.EvolutionStages een tabel
--                   { DisplayName, ModelName, Ability }. Ontbreekt iets, dan geldt de standaard:
--                   model "<ModelName>_<Stadium>" (bijvoorbeeld "Kael_Awakened"), en zolang dat
--                   model er niet is het basismodel of een placeholder (zie GuardianModels).
--   Variants        (optioneel) lijst met toegestane varianten; nil = alle standaardvarianten
--   Skins           (optioneel) lijst met skin-ID's
--   Animations      (optioneel) { Idle = "rbxassetid://...", Attack = "rbxassetid://..." }
--   Mastery         (optioneel) eigen mastery-instellingen; nil = de standaard (komt in Fase C)
--   ObtainableFrom  (optioneel) lijst uit GuardianConfig.ObtainSources; nil = { "Boxes" }
--   IsLimited       (optioneel) true = alleen tijdelijk te krijgen (event, seizoen)
--   IsExclusive     (optioneel) true = alleen als beloning (bijvoorbeeld top 10); nooit uit een kist
--   UnlockRequirements (optioneel) tabel, bijvoorbeeld { World = "FrostfallKingdom" }
--
-- AOE-tabel (GuardianConfig.AOETypes):
--   Type            "Circle"     cirkel rond het doel (of rond de Guardian met Center = "Self")
--                   "Chain"      springt van vijand naar vijand
--                   "Persistent" laat alleen een gebied achter dat schade doet (geen inslag)
--                   "Line"       rechthoek vanaf de Guardian richting het doel
--                   "Cone"       kegel vanaf de Guardian richting het doel
--                   "Global"     iedere vijand op het veld (begrensd door MaxTargets)
--   Enabled         (optioneel) false = de AOE staat uit, de Guardian valt gewoon één doel aan
--   Radius          straal in studs (Circle, Persistent). "Range" = zo groot als de range van
--                   de Guardian, en groeit mee met range-upgrades (RadiusAdd komt erbovenop)
--   Center          "Target" (standaard) of "Self" (Circle)
--   Width, Length   breedte en lengte in studs (Line; Length ook voor Cone). Standaard
--                   Length = de range van de Guardian, Width = 2
--   Angle           openingshoek in graden (Cone, standaard 60)
--   MaxTargets      maximaal aantal vijanden per aanval. Bij Chain: het aantal sprongen
--                   inclusief het eerste doel. Standaard Combat.MaxAreaTargets
--   Damage          schade van de gebiedstreffers als deel van de aanvalsschade (standaard 1)
--   DamageFalloff   0-1. Circle, Line, Cone: zoveel minder schade aan de rand (lineair).
--                   Chain: zoveel minder per sprong
--   ChainRange      hoe ver een sprong mag zijn (Chain)
--   Cooldown        (optioneel) seconden tussen twee gebiedsaanvallen; daartussen valt de
--                   Guardian alleen zijn doel aan. Standaard 0 = iedere aanval
--   DOTDamage, DOTDuration, DOTInterval  (optioneel) gebied dat blijft liggen op de plek van
--                   de inslag: DOTDamage per seconde, DOTDuration seconden lang, iedere
--                   DOTInterval seconden een tik (standaard Combat.DotInterval)
--   VisualEffect, Animation  (optioneel) naam van het effect en de animatie voor de client
--
--   CritEnabled     (optioneel) true = deze Guardian kan Critical Hits doen. Standaard uit.
--   CritChance      (optioneel) kans op een crit per aanval, 0-1 (0,1 = 10%). Telt alleen met CritEnabled.
--   CritMultiplier  (optioneel) schade bij een crit (1,5 = +50%). Standaard Combat.DefaultCritMultiplier.
--                   De server gooit één keer per aanval; een crit telt voor alle vijanden van die
--                   aanval, per vijand één keer. Schade over tijd (lava) doet geen crits.
--   BossDamageMultiplier (optioneel) schade tegen bosses (1 = gewoon, standaard 1)
--   Paths           de twee upgradepaden (A en B) vanaf upgrade 3. Per upgrade-niveau de
--                   aanpassingen bovenop de algemene upgrades (zie GuardianConfig.Upgrades):
--                   DamageMult, RangeMult, RangeAdd, IntervalMult (lager = sneller), Targets,
--                   RadiusAdd, SlowAdd (procentpunten), SlowDurationAdd (seconden),
--                   CritChanceAdd (bijvoorbeeld 0,05 = +5% kans)
GuardianConfig.Guardians = {
	Boogschutter = {
		DisplayName = "Boogschutter",
		ModelName = "Boogschutter",
		Rarity = "Common",
		Element = "Verdant",
		Role = "Schade op één doel",
		Description = "Goedkoop en betrouwbaar. De ruggengraat van ieder team.",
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
		Rarity = "Common",
		Element = "Flame",
		Role = "Splash",
		Description = "Slaat met zijn hamer op de grond: een vuurring rond zichzelf raakt iedereen binnen zijn range. Vuur: Mossmenders genezen niet.",
		Cost = 350,
		Damage = 30, -- was 20 (balans 15 waves)
		AttackInterval = 1.6, -- was 2.0
		Range = 9,
		MaxOnField = 5,
		Targets = 1,
		AOE = { Type = "Circle", Center = "Self", Radius = "Range" }, -- vuurring rond zichzelf (keuze eigenaar, 8.6)
		Effect = "Slam",
		EffectColor = Color3.fromRGB(255, 110, 30),
		Burns = true, -- vuurschade: houdt de genezing van een Mossmender tegen
		Paths = {
			A = {
				DisplayName = "Brede slag",
				Description = "Vuurring +2 studs. Upgrade 4: nog +1 en +20% schade.",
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
		Rarity = "Common",
		Element = "Frost",
		Role = "Vertragen",
		Description = "Magische schoten die vijanden 30% langzamer maken.",
		Cost = 250,
		Damage = 8, -- was 5 (balans 15 waves)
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
		Rarity = "Uncommon",
		Element = "Radiant",
		Role = "Sterk van dichtbij",
		Description = "Veel schade op één doel, kort bereik. Goed tegen tanks.",
		Cost = 400,
		Damage = 45, -- was 38 (balans 15 waves)
		AttackInterval = 1.4, -- was 1.6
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
	----------------------------------------------------------------------------
	-- Tien nieuwe Guardians (GDD hoofdstuk 5). Te krijgen uit kisten.
	----------------------------------------------------------------------------

	-- Chain: bliksem springt van vijand naar vijand.
	Sparkwright = {
		DisplayName = "Sparkwright",
		ModelName = "Sparkwright",
		Rarity = "Uncommon",
		Element = "Storm",
		Role = "Kettingbliksem",
		Description = "Bliksem springt naar 3 vijanden (-15% schade per sprong).",
		Cost = 400,
		Damage = 15, -- was 10 (power-budget)
		AttackInterval = 1.3,
		Range = 12,
		AOE = { Type = "Chain", MaxTargets = 3, DamageFalloff = 0.15, ChainRange = 9 },
		Effect = "Chain",
		EffectColor = Color3.fromRGB(120, 200, 255),
		Paths = {
			A = {
				DisplayName = "Overcharge",
				Description = "Springt naar 5 vijanden. Upgrade 4: 6 vijanden en +20% schade.",
				[3] = { ChainCount = 5 },
				[4] = { ChainCount = 6, DamageMult = 1.2 },
			},
			B = {
				DisplayName = "Ion Lance",
				Description = "Eén doel voor 250% schade. Upgrade 4: +40% schade.",
				[3] = { ChainCount = 1, DamageMult = 2.5 },
				[4] = { DamageMult = 1.4 },
			},
		},
	},

	-- Farm: valt niet aan, maar geeft na iedere wave extra Essence.
	MossbackTender = {
		DisplayName = "Mossback Tender",
		ModelName = "MossbackTender",
		Rarity = "Uncommon",
		Element = "Verdant",
		Role = "Essence verdienen",
		Description = "Valt niet aan. Geeft na iedere wave Essence: 60 / 120 / 195 / 285 / 390 per upgrade.",
		Kind = "Farm",
		Cost = 350,
		Damage = 0,
		AttackInterval = 1,
		Range = 6,
		MaxOnField = 3,
		IncomeByLevel = { [0] = 60, [1] = 120, [2] = 195, [3] = 285, [4] = 390 }, -- GDD: 40/80/130/190/260 (voor 30 waves)
		Effect = "Harvest",
		EffectColor = Color3.fromRGB(255, 210, 90),
		Paths = {
			A = {
				DisplayName = "Rijke oogst",
				Description = "+15% Essence. Upgrade 4: +30%.",
				[3] = { IncomeMult = 1.15 },
				[4] = { IncomeMult = 1.13 },
			},
			B = {
				DisplayName = "Kristalfruit",
				Description = "+25% Essence. Upgrade 4: +40%.",
				[3] = { IncomeMult = 1.25 },
				[4] = { IncomeMult = 1.12 },
			},
		},
	},

	-- Crowd control: zware splash, iedere 3e klap stunt.
	Brakka = {
		DisplayName = "Brakka",
		ModelName = "Brakka",
		Rarity = "Rare",
		Element = "Verdant",
		Role = "Stunnen en splash",
		Description = "Stenen golem. Splash rond het doel; iedere 3e klap staan vijanden 1 seconde stil.",
		Cost = 550,
		Damage = 50, -- was 30 (power-budget)
		AttackInterval = 2.5,
		Range = 8,
		AOE = { Type = "Circle", Radius = 6 },
		StunEvery = 3,
		StunDuration = 1,
		Effect = "Slam",
		EffectColor = Color3.fromRGB(140, 220, 120),
		Paths = {
			A = {
				DisplayName = "Earthshaker",
				Description = "Stun duurt 1,5 seconde. Upgrade 4: iedere 2e klap stunt.",
				[3] = { StunDurationAdd = 0.5 },
				[4] = { StunEvery = 2 },
			},
			B = {
				DisplayName = "Kristalvuist",
				Description = "+60% schade. Upgrade 4: +30% schade en +2 splash.",
				[3] = { DamageMult = 1.6 },
				[4] = { DamageMult = 1.3, RadiusAdd = 2 },
			},
		},
	},

	-- Sniper: heel ver, zware schoten, mikt standaard op de sterkste.
	Lyra = {
		DisplayName = "Lyra Coldwhisper",
		ModelName = "Lyra",
		Rarity = "Rare",
		Element = "Frost",
		Role = "Sluipschutter",
		Description = "Zeer lange range en zware schoten. +25% schade tegen vertraagde vijanden.",
		Cost = 650,
		Damage = 70, -- was 60 (power-budget)
		AttackInterval = 2.8,
		Range = 30,
		DefaultTargetMode = "Strongest",
		BonusVsSlowed = 0.25,
		Effect = "Arrow",
		EffectColor = Color3.fromRGB(170, 230, 255),
		Paths = {
			A = {
				DisplayName = "Piercing Cold",
				Description = "Het schot gaat door 3 vijanden. Upgrade 4: 5 vijanden.",
				[3] = { Targets = 3 },
				[4] = { Targets = 5 },
			},
			B = {
				DisplayName = "Deadeye",
				Description = "+80% schade, iets trager. Upgrade 4: +40% schade.",
				[3] = { DamageMult = 1.8, IntervalMult = 1.14 },
				[4] = { DamageMult = 1.4 },
			},
		},
	},

	-- Debuffer: elke treffer maakt een vijand kwetsbaarder voor iedereen.
	Hexa = {
		DisplayName = "Hexa",
		ModelName = "Hexa",
		Rarity = "Rare",
		Element = "Void",
		Role = "Vijanden verzwakken",
		Description = "Elke treffer: vijand krijgt 4% meer schade van alles (max 5 keer, 4 seconden).",
		Cost = 500,
		Damage = 18, -- was 6 (power-budget, versterkt Fracture)
		AttackInterval = 1.0,
		Range = 13,
		FractureStep = 0.04,
		FractureMax = 5,
		FractureDuration = 4,
		Effect = "Bolt",
		EffectColor = Color3.fromRGB(170, 80, 255),
		Paths = {
			A = {
				DisplayName = "Shatterpoint",
				Description = "Maximaal 8 keer. Upgrade 4: 6% per keer.",
				[3] = { FractureMaxAdd = 3 },
				[4] = { FractureStepAdd = 0.02 },
			},
			B = {
				DisplayName = "Hex Field",
				Description = "Raakt 3 vijanden tegelijk. Upgrade 4: 4 vijanden.",
				[3] = { Targets = 3 },
				[4] = { Targets = 4 },
			},
		},
	},

	-- Buffer: valt niet aan, maakt Guardians in de buurt sterker.
	Seraphine = {
		DisplayName = "Seraphine",
		ModelName = "Seraphine",
		Rarity = "Epic",
		Element = "Radiant",
		Role = "Team versterken",
		Description = "Valt niet aan. Guardians binnen haar gouden cirkel doen +15% schade en krijgen +10% range.",
		Kind = "Support",
		Cost = 600, -- GDD: 850. Epic en hoger 30% goedkoper en zwakker voor 15 waves
		Damage = 0,
		AttackInterval = 1,
		Range = 12,
		BuffDamage = 0.15,
		BuffRange = 0.10,
		ShowAura = true,
		Effect = "None",
		EffectColor = Color3.fromRGB(255, 215, 110),
		Paths = {
			A = {
				DisplayName = "Choir",
				Description = "Cirkel +4 studs. Upgrade 4: nog +2.",
				[3] = { RangeAdd = 4 },
				[4] = { RangeAdd = 2, BuffDamageAdd = 0.05 },
			},
			B = {
				DisplayName = "Radiant Edict",
				Description = "+15% extra schade in de cirkel. Upgrade 4: nog +10%.",
				[3] = { BuffDamageAdd = 0.15 },
				[4] = { BuffDamageAdd = 0.10 },
			},
		},
	},

	-- Zware splash plus lava: inslagen laten een plas achter die schade blijft doen.
	Ignar = {
		DisplayName = "Ignar Cindermaw",
		ModelName = "Ignar",
		Rarity = "Epic",
		Element = "Flame",
		Role = "Splash + lava",
		Description = "Mortier met splash. De inslag laat 4 seconden lava achter: 10 schade per seconde. Lava brandt: Mossmenders genezen niet. Schiet niet dichterbij dan 8 studs.",
		Cost = 700, -- GDD: 1.000
		Damage = 56, -- GDD 55; ×0,7 met de lagere prijs
		AttackInterval = 3.0,
		Range = 26,
		MinRange = 8,
		AOE = { Type = "Circle", Radius = 6, DOTDamage = 10, DOTDuration = 4 },
		Effect = "Mortar",
		EffectColor = Color3.fromRGB(255, 90, 20),
		Burns = true, -- vuurschade: houdt de genezing van een Mossmender tegen
		Paths = {
			A = {
				DisplayName = "Twin Bore",
				Description = "2 granaten per salvo. Upgrade 4: +25% schade.",
				[3] = { Targets = 2 },
				[4] = { DamageMult = 1.25 },
			},
			B = {
				DisplayName = "Magma Core",
				Description = "+70% schade, lava duurt 7 seconden. Upgrade 4: +30% schade.",
				[3] = { DamageMult = 1.7, LavaDurationAdd = 3 },
				[4] = { DamageMult = 1.3 },
			},
		},
	},

	-- Boss-killer: snel en hard, maakt zwakke vijanden direct af.
	-- Gifplas (Persistent AOE): gooit een sporenfles; waar die landt, blijft een gifplas liggen.
	-- Geen inslagschade: alle schade komt uit de plas. Gif is geen vuur: Mossmenders genezen gewoon.
	Grimspore = {
		DisplayName = "Grimspore",
		ModelName = "Grimspore",
		Rarity = "Epic",
		Element = "Verdant",
		SecondaryElement = "Void",
		Role = "Gifplas",
		Description = "Gooit een sporenfles. Waar die landt, blijft 4 seconden een gifplas liggen: 16 schade per seconde voor iedereen erin. Sterk tegen groepen, zwak tegen snelle vijanden.",
		Ability = {
			Name = "Rottende sporen",
			Description = "Iedere fles laat een gifplas achter (straal 5). Plassen stapelen: twee plassen op dezelfde plek doen dubbel.",
		},
		Cost = 700,
		Damage = 0, -- geen inslag; de schade staat in AOE.DOTDamage
		AttackInterval = 2.0,
		Range = 20,
		Targets = 1,
		AOE = { Type = "Persistent", Radius = 5, DOTDamage = 16, DOTDuration = 4, DOTInterval = 0.5 },
		Effect = "Flask",
		EffectColor = Color3.fromRGB(140, 255, 90),
		Paths = {
			A = {
				DisplayName = "Giftige nevel",
				Description = "Plas +1,5 straal en +30% schade. Upgrade 4: plas duurt 2 s langer en +20% schade.",
				[3] = { RadiusAdd = 1.5, DamageMult = 1.3 },
				[4] = { LavaDurationAdd = 2, DamageMult = 1.2 },
			},
			B = {
				DisplayName = "Sporenregen",
				Description = "2 flessen tegelijk. Upgrade 4: +30% schade en sneller gooien.",
				[3] = { Targets = 2 },
				[4] = { DamageMult = 1.3, IntervalMult = 0.85 },
			},
		},
	},

	Vesper = {
		DisplayName = "Vesper",
		ModelName = "Vesper",
		Rarity = "Legendary",
		Element = "Void",
		Role = "Afmaken",
		Description = "Snelle zware slagen. Vijanden onder 12% HP worden direct gedood.",
		Cost = 1000, -- GDD: 1.400
		Damage = 66, -- GDD 45; power-budget, ×0,7 met de lagere prijs
		AttackInterval = 0.9,
		Range = 16,
		ExecuteBelow = 0.12,
		Effect = "Slash",
		EffectColor = Color3.fromRGB(200, 120, 255),
		Paths = {
			A = {
				DisplayName = "Crescent",
				Description = "Raakt 2 vijanden tegelijk. Upgrade 4: 3 vijanden.",
				[3] = { Targets = 2 },
				[4] = { Targets = 3 },
			},
			B = {
				DisplayName = "Hunter's Oath",
				Description = "Doodt onder 20% HP, +30% schade. Upgrade 4: +30% schade.",
				[3] = { ExecuteAdd = 0.08, DamageMult = 1.3 },
				[4] = { DamageMult = 1.3 },
			},
		},
	},

	-- Constante AOE: wortels rond hem doen schade aan iedereen in de cirkel en vertragen.
	Sylvaran = {
		DisplayName = "Sylvaran",
		ModelName = "Sylvaran",
		Rarity = "Legendary",
		Element = "Verdant",
		Role = "Schadeveld (constant)",
		Description = "Wortelveld: alle vijanden in de cirkel krijgen 20 schade per seconde en lopen 40% langzamer.",
		Kind = "Aura",
		Cost = 900, -- GDD: 1.300
		Damage = 10, -- per 0,5 seconde = 20 per seconde (GDD 9; power-budget, ×0,7 met de lagere prijs)
		AttackInterval = 0.5,
		Range = 14,
		AuraSlow = 40,
		ShowAura = true,
		Effect = "Pulse",
		EffectColor = Color3.fromRGB(90, 220, 110),
		Paths = {
			A = {
				DisplayName = "Deep Roots",
				Description = "Cirkel +4 studs. Upgrade 4: nog +3.",
				[3] = { RangeAdd = 4 },
				[4] = { RangeAdd = 3 },
			},
			B = {
				DisplayName = "Thorn Bloom",
				Description = "+60% schade. Upgrade 4: +40% schade.",
				[3] = { DamageMult = 1.6 },
				[4] = { DamageMult = 1.4 },
			},
		},
	},

	-- Mythic hybride: zware treffer op één doel, of een lichtgolf op iedereen als er een groep is.
	Kael = {
		DisplayName = "Kael",
		ModelName = "Kael",
		Rarity = "Mythic",
		Element = "Radiant",
		SecondaryElement = "Void", -- GDD: Radiant/Void
		Role = "Hybride",
		Description = "Twee kronen. Eén vijand: 125 schade per 1,6 s. Drie of meer: een lichtgolf van 25 schade per 0,5 s op iedereen in range.",
		Kind = "Hybrid",
		Cost = 1550, -- GDD: 2.200
		Damage = 125, -- GDD 140; power-budget, ×0,7 met de lagere prijs
		AttackInterval = 1.6,
		Range = 18,
		PulseDamage = 25, -- GDD 30
		PulseInterval = 0.5,
		PulseMinEnemies = 3,
		ShowAura = true,
		Effect = "Bolt",
		EffectColor = Color3.fromRGB(255, 220, 120),
		Paths = {
			A = {
				DisplayName = "Sovereign Light",
				Description = "Lichtgolf +50% schade. Upgrade 4: al vanaf 2 vijanden.",
				[3] = { PulseDamageMult = 1.5 },
				[4] = { PulseMinEnemies = 2 },
			},
			B = {
				DisplayName = "Voidbrand",
				Description = "Treffer op één doel +50%. Upgrade 4: +30% en sneller.",
				[3] = { SingleDamageMult = 1.5 },
				[4] = { SingleDamageMult = 1.3, IntervalMult = 0.85 },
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

-- Rarities (GDD hoofdstuk 6), van laag naar hoog: kleur en hoeveel er per speler op het veld
-- mogen. Een Guardian met een eigen MaxOnField gebruikt die waarde.
-- Nieuwe rarity: een regel in RarityOrder en in Rarities. Interne ID's (sleutels) nooit
-- veranderen; DisplayName mag wel.
GuardianConfig.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Celestial", "Divine", "Secret" }
GuardianConfig.Rarities = {
	Common = { DisplayName = "Common", Color = Color3.fromRGB(200, 200, 205), MaxOnField = 6 },
	Uncommon = { DisplayName = "Uncommon", Color = Color3.fromRGB(90, 210, 110), MaxOnField = 5 },
	Rare = { DisplayName = "Rare", Color = Color3.fromRGB(80, 150, 255), MaxOnField = 4 },
	Epic = { DisplayName = "Epic", Color = Color3.fromRGB(180, 90, 255), MaxOnField = 3 },
	Legendary = { DisplayName = "Legendary", Color = Color3.fromRGB(255, 200, 60), MaxOnField = 2 },
	Mythic = { DisplayName = "Mythical", Color = Color3.fromRGB(255, 80, 150), MaxOnField = 1 }, -- intern "Mythic" (opgeslagen data)
	Celestial = { DisplayName = "Celestial", Color = Color3.fromRGB(185, 225, 255), MaxOnField = 1 },
	Divine = { DisplayName = "Divine", Color = Color3.fromRGB(255, 240, 175), MaxOnField = 1 },
	Secret = { DisplayName = "Secret", Color = Color3.fromRGB(235, 55, 70), MaxOnField = 1 },
}

-- Elementen (GDD hoofdstuk 4). StrongAgainst: +25% schade tegen dat element. Dat wordt in een
-- latere stap gebruikt; vijanden hebben nog geen element, dus nu heeft het nog geen effect.
GuardianConfig.ElementOrder = { "Flame", "Frost", "Verdant", "Storm", "Radiant", "Void" }
GuardianConfig.Elements = {
	Flame = { DisplayName = "Flame", Color = Color3.fromRGB(255, 120, 50), StrongAgainst = "Verdant" },
	Frost = { DisplayName = "Frost", Color = Color3.fromRGB(140, 210, 255), StrongAgainst = "Flame" },
	Verdant = { DisplayName = "Verdant", Color = Color3.fromRGB(90, 220, 120), StrongAgainst = "Storm" },
	Storm = { DisplayName = "Storm", Color = Color3.fromRGB(255, 230, 90), StrongAgainst = "Frost" },
	Radiant = { DisplayName = "Radiant", Color = Color3.fromRGB(255, 245, 200), StrongAgainst = "Void" },
	Void = { DisplayName = "Void", Color = Color3.fromRGB(150, 70, 230), StrongAgainst = "Radiant" },
}

-- Evolutiestadia (GDD hoofdstuk 7). De echte evolutie komt in Fase C; hier staan alleen de
-- stadia, zodat iedere Guardian er nu al gegevens en modellen voor kan krijgen.
GuardianConfig.EvolutionStages = {
	{ Id = "Base", DisplayName = "Base", MaxLevel = 20, StatBonus = 0 },
	{ Id = "Awakened", DisplayName = "Awakened", MaxLevel = 40, StatBonus = 0.10 },
	{ Id = "Ascended", DisplayName = "Ascended", MaxLevel = 60, StatBonus = 0.15 },
}

-- Manieren om een Guardian te krijgen. "Boxes" = uit kisten en eieren. Alleen Guardians met
-- "Boxes" (en zonder IsExclusive of IsLimited) kunnen uit een kist komen.
GuardianConfig.ObtainSources = {
	Starter = "Startset",
	Boxes = "Kisten en eieren",
	Quest = "Quests",
	Event = "Events",
	Season = "Seizoensbeloning",
	Fusion = "Fusion",
	Achievement = "Achievements",
	Boss = "Boss-drop",
}
GuardianConfig.DefaultObtainableFrom = { "Boxes" }

-- Volgorde in lijsten (team kiezen, knoppen). Ook de volgorde van de knoppen onderin.
-- Guardians die hier niet staan (bijvoorbeeld uit een GuardianPack) komen er vanzelf
-- achter, op rarity en daarna op naam.
GuardianConfig.ButtonOrder = {
	"Boogschutter", "Kristalmagier", "Lavahamer", "GehoorndeRidder", "Sparkwright", "MossbackTender",
	"Brakka", "Lyra", "Hexa", "Seraphine", "Ignar", "Grimspore", "Vesper", "Sylvaran", "Kael",
}

-- Hoeveel per speler op het veld mag: eigen MaxOnField, anders die van de rarity.
function GuardianConfig.GetMaxOnField(guardianId: string): number
	local base = GuardianConfig.Guardians[guardianId]
	if not base then
		return 0
	end
	if base.MaxOnField then
		return base.MaxOnField
	end
	local rarity = GuardianConfig.Rarities[base.Rarity or "Common"]
	return if rarity then rarity.MaxOnField else 6
end

-- Algemene combat-instellingen (CombatService, EnemyService).
GuardianConfig.Combat = {
	DefaultCritMultiplier = 1.5, -- crit-schade als een Guardian zelf geen CritMultiplier heeft
	MaxCritChance = 1, -- hoger kan niet, ook niet met upgrades
	MaxAreaTargets = 100, -- maximaal aantal vijanden dat één gebiedsaanval raakt
	DotInterval = 0.5, -- seconden tussen twee tikken van een blijvend gebied (lava)
	MinPoolRadius = 3, -- een blijvend gebied is minstens zo groot (studs)
	DefaultLineWidth = 2, -- studs
	DefaultConeAngle = 60, -- graden
}

-- TESTINSTELLINGEN, ALLEEN IN ROBLOX STUDIO. In de live game doet dit niets.
-- Unlocked: deze Guardians heb je in Studio altijd. Dit wordt niet opgeslagen.
-- Cost: prijs in Essence in Studio (ook de upgrades worden daardoor bijna gratis).
-- Klaar met testen? Zet Enabled op false of maak de lijsten leeg.
GuardianConfig.StudioTest = {
	Enabled = true,
	Unlocked = { "Grimspore" },
	Cost = { Grimspore = 1 },
}

local function studioTestActive(): boolean
	local ok, isStudio = pcall(function()
		return game:GetService("RunService"):IsStudio()
	end)
	return ok and isStudio == true and GuardianConfig.StudioTest.Enabled == true
end

-- De Guardians die in Studio vrijgespeeld zijn (lege lijst in de live game).
function GuardianConfig.GetStudioTestUnlocks(): { string }
	if not studioTestActive() then
		return {}
	end
	local list = {}
	for _, guardianId in ipairs(GuardianConfig.StudioTest.Unlocked or {}) do
		if GuardianConfig.Guardians[guardianId] then
			table.insert(list, guardianId)
		end
	end
	return list
end

local function applyStudioTestCosts()
	if not studioTestActive() then
		return
	end
	for guardianId, cost in pairs(GuardianConfig.StudioTest.Cost or {}) do
		local data = GuardianConfig.Guardians[guardianId]
		if data and type(cost) == "number" and cost >= 1 then
			data.Cost = math.floor(cost)
			print(string.format("[GuardianConfig] STUDIO-TEST: %s kost %d Essence", guardianId, data.Cost))
		end
	end
end

-- De soorten gebiedsaanvallen (AOE.Type). "Ultimate" komt met de evolutie (Fase C).
GuardianConfig.AOETypes = {
	Circle = "Cirkel",
	Chain = "Ketting",
	Persistent = "Blijvend gebied",
	Line = "Lijn",
	Cone = "Kegel",
	Global = "Hele veld",
}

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

-- De AOE-tabel van een Guardian, of nil (geen tabel, of Enabled = false).
function GuardianConfig.GetAOE(guardianId: string)
	local base = GuardianConfig.Guardians[guardianId]
	local aoe = base and base.AOE
	if type(aoe) ~= "table" or aoe.Enabled == false or GuardianConfig.AOETypes[aoe.Type] == nil then
		return nil
	end
	return aoe
end

-- De stats van een Guardian op een bepaald upgrade-niveau (0-4) met pad "A", "B" of nil.
-- Geeft een tabel met alle stats terug (Damage, Range, AttackInterval, Targets, SplashRadius,
-- SlowPercent, SlowDuration, en de speciale stats van de nieuwe Guardians), of nil als de
-- Guardian niet bestaat. Een stat die een Guardian niet heeft is 0.
-- level = upgrade in het potje (0-4), path = "A" of "B".
-- levelMultiplier (optioneel): bonus van het blijvende level van de Guardian
-- (ProfileConfig.GetLevelMultiplier). Werkt op schade, lava, lichtgolf, oogst en buff.
function GuardianConfig.GetStats(guardianId: string, level: number, path: string?, levelMultiplier: number?)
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
		Kind = base.Kind or "Projectile",
		ChainCount = base.ChainCount or 0,
		ChainFalloff = base.ChainFalloff or 0,
		ChainRange = base.ChainRange or 0,
		StunEvery = base.StunEvery or 0,
		StunDuration = base.StunDuration or 0,
		BonusVsSlowed = base.BonusVsSlowed or 0,
		FractureStep = base.FractureStep or 0,
		FractureMax = base.FractureMax or 0,
		FractureDuration = base.FractureDuration or 0,
		LavaDps = base.LavaDps or 0,
		LavaDuration = base.LavaDuration or 0,
		MinRange = base.MinRange or 0,
		ExecuteBelow = base.ExecuteBelow or 0,
		AuraSlow = base.AuraSlow or 0,
		BuffDamage = base.BuffDamage or 0,
		BuffRange = base.BuffRange or 0,
		Income = if base.IncomeByLevel then (base.IncomeByLevel[math.clamp(level, 0, GuardianConfig.MaxUpgrade)] or 0) else 0,
		PulseDamage = base.PulseDamage or 0,
		PulseInterval = base.PulseInterval or 0,
		PulseMinEnemies = base.PulseMinEnemies or 0,
		AOEType = "None",
		AOECenter = "Target",
		AOEWidth = 0,
		AOELength = 0,
		AOEAngle = 0,
		AOEMaxTargets = GuardianConfig.Combat.MaxAreaTargets,
		AOEDamage = 1,
		AOEFalloff = 0,
		AOECooldown = 0,
		DOTInterval = GuardianConfig.Combat.DotInterval,
		AOEVisualEffect = nil,
		AOEAnimation = nil,
		CritChance = if base.CritEnabled == true then (base.CritChance or 0) else 0,
		CritMultiplier = base.CritMultiplier or GuardianConfig.Combat.DefaultCritMultiplier,
		BossDamageMultiplier = base.BossDamageMultiplier or 1,
	}
	-- AOE-tabel → dezelfde stats als de oude velden, zodat upgrades, scherm en effecten
	-- precies zo blijven werken.
	local aoe = GuardianConfig.GetAOE(guardianId)
	local radiusFollowsRange = false
	if aoe then
		local aoeType = aoe.Type
		stats.AOEType = aoeType
		stats.AOECenter = if aoe.Center == "Self" then "Self" else "Target"
		if aoeType == "Chain" then
			stats.ChainCount = aoe.MaxTargets or 0
			stats.ChainFalloff = aoe.DamageFalloff or 0
			stats.ChainRange = aoe.ChainRange or 0
		else
			if aoe.Radius == "Range" then
				radiusFollowsRange = true
				stats.SplashRadius = 0 -- de range komt erbij na de upgrades
			else
				stats.SplashRadius = if aoeType == "Circle" or aoeType == "Persistent" then (aoe.Radius or 0) else 0
			end
			stats.AOEMaxTargets = aoe.MaxTargets or stats.AOEMaxTargets
			stats.AOEFalloff = aoe.DamageFalloff or 0
		end
		stats.AOEWidth = if aoeType == "Line" then (aoe.Width or GuardianConfig.Combat.DefaultLineWidth) else 0
		stats.AOELength = if aoeType == "Line" or aoeType == "Cone" then (aoe.Length or stats.Range) else 0
		stats.AOEAngle = if aoeType == "Cone" then (aoe.Angle or GuardianConfig.Combat.DefaultConeAngle) else 0
		stats.AOEDamage = aoe.Damage or 1
		stats.AOECooldown = aoe.Cooldown or 0
		if aoe.DOTDamage and aoe.DOTDuration then
			stats.LavaDps = aoe.DOTDamage
			stats.LavaDuration = aoe.DOTDuration
		end
		stats.DOTInterval = aoe.DOTInterval or stats.DOTInterval
		stats.AOEVisualEffect = aoe.VisualEffect
		stats.AOEAnimation = aoe.Animation
	end
	local lengthFollowsRange = aoe ~= nil and aoe.Length == nil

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
			-- Lava en de lichtgolf groeien mee met de schade.
			stats.LavaDps *= change.DamageMult or 1
			stats.PulseDamage *= (change.DamageMult or 1) * (change.PulseDamageMult or 1)
			stats.Damage *= change.SingleDamageMult or 1
			stats.ChainCount = change.ChainCount or stats.ChainCount
			stats.StunEvery = change.StunEvery or stats.StunEvery
			stats.StunDuration += change.StunDurationAdd or 0
			stats.FractureMax += change.FractureMaxAdd or 0
			stats.FractureStep += change.FractureStepAdd or 0
			stats.LavaDuration += change.LavaDurationAdd or 0
			stats.ExecuteBelow += change.ExecuteAdd or 0
			stats.BuffDamage += change.BuffDamageAdd or 0
			stats.Income *= change.IncomeMult or 1
			stats.PulseMinEnemies = change.PulseMinEnemies or stats.PulseMinEnemies
			if base.CritEnabled == true then
				stats.CritChance += change.CritChanceAdd or 0
			end
		end
	end
	local bonus = levelMultiplier or 1
	if type(bonus) ~= "number" or bonus ~= bonus or bonus < 1 or bonus > 3 then
		bonus = 1
	end
	stats.Damage *= bonus
	stats.LavaDps *= bonus
	stats.PulseDamage *= bonus
	stats.Income *= bonus
	stats.BuffDamage *= bonus
	stats.Damage = math.floor(stats.Damage * 10 + 0.5) / 10
	stats.Range = math.floor(stats.Range * 10 + 0.5) / 10
	stats.AttackInterval = math.floor(stats.AttackInterval * 100 + 0.5) / 100
	stats.SlowPercent = math.clamp(stats.SlowPercent, 0, 90)
	stats.LavaDps = math.floor(stats.LavaDps * 10 + 0.5) / 10
	stats.PulseDamage = math.floor(stats.PulseDamage * 10 + 0.5) / 10
	stats.Income = math.floor(stats.Income + 0.5)
	stats.CritChance = math.clamp(stats.CritChance, 0, GuardianConfig.Combat.MaxCritChance)
	-- Een ring zo groot als de range (Radius = "Range") groeit mee met range-upgrades.
	if radiusFollowsRange then
		stats.SplashRadius += stats.Range
	end
	-- Een lijn of kegel zonder eigen lengte groeit mee met de range.
	if lengthFollowsRange and stats.AOELength > 0 then
		stats.AOELength = stats.Range
	end
	-- Het soort aanval na upgrades (een upgrade kan splash geven of de ketting weghalen).
	if stats.AOEType == "None" then
		if stats.SplashRadius > 0 then
			stats.AOEType = "Circle"
		elseif stats.ChainCount > 1 then
			stats.AOEType = "Chain"
		end
	elseif stats.AOEType == "Chain" and stats.ChainCount <= 1 then
		stats.AOEType = if stats.SplashRadius > 0 then "Circle" else "None"
	end
	return stats
end

-- Korte uitleg van de gebiedsaanval voor in beeld, of nil als de Guardian er geen heeft.
-- Gebruikt de stats van GetStats, dus upgrades en level tellen mee.
-- Bijvoorbeeld "Cirkel · straal 5" of "Ketting · 3 doelen · −15% per sprong".
local function short(value: number): string
	local rounded = math.floor(value * 10 + 0.5) / 10
	if rounded == math.floor(rounded) then
		return tostring(math.floor(rounded))
	end
	return (string.gsub(tostring(rounded), "%.", ","))
end

function GuardianConfig.DescribeAOE(stats): string?
	if type(stats) ~= "table" then
		return nil
	end
	local parts = {}
	local aoeType = stats.AOEType
	if stats.Kind == "Aura" then
		table.insert(parts, "Aura · alles binnen de range")
	elseif stats.Kind == "Hybrid" and (stats.PulseMinEnemies or 0) > 0 then
		table.insert(parts, string.format("Lichtgolf bij %d+ vijanden", stats.PulseMinEnemies))
	elseif aoeType == "Circle" then
		table.insert(parts, "Cirkel · straal " .. short(stats.SplashRadius) .. (if stats.AOECenter == "Self" then " rond zichzelf" else ""))
	elseif aoeType == "Chain" then
		table.insert(parts, string.format("Ketting · %d doelen", stats.ChainCount))
		if (stats.ChainFalloff or 0) > 0 then
			table.insert(parts, string.format("−%d%% per sprong", math.floor(stats.ChainFalloff * 100 + 0.5)))
		end
	elseif aoeType == "Persistent" then
		table.insert(parts, "Blijvend gebied · straal " .. short(stats.SplashRadius))
	elseif aoeType == "Line" then
		table.insert(parts, "Lijn · " .. short(stats.AOEWidth) .. " × " .. short(stats.AOELength) .. " studs")
	elseif aoeType == "Cone" then
		table.insert(parts, "Kegel · " .. short(stats.AOEAngle) .. "° · " .. short(stats.AOELength) .. " studs")
	elseif aoeType == "Global" then
		table.insert(parts, "Hele veld")
	else
		return nil
	end
	local maxTargets = stats.AOEMaxTargets or GuardianConfig.Combat.MaxAreaTargets
	if aoeType ~= "Chain" and stats.Kind ~= "Aura" and stats.Kind ~= "Hybrid" and maxTargets < GuardianConfig.Combat.MaxAreaTargets then
		table.insert(parts, string.format("max %d doelen", maxTargets))
	end
	if (stats.AOEDamage or 1) ~= 1 then
		table.insert(parts, string.format("%d%% schade", math.floor(stats.AOEDamage * 100 + 0.5)))
	end
	if (stats.AOEFalloff or 0) > 0 then
		table.insert(parts, string.format("−%d%% aan de rand", math.floor(stats.AOEFalloff * 100 + 0.5)))
	end
	if (stats.AOECooldown or 0) > 0 then
		table.insert(parts, "elke " .. short(stats.AOECooldown) .. " s")
	end
	if (stats.LavaDps or 0) > 0 and (stats.LavaDuration or 0) > 0 then
		local prefix = if aoeType == "Persistent" then "" else "blijft liggen: "
		table.insert(parts, prefix .. short(stats.LavaDps) .. "/s, " .. short(stats.LavaDuration) .. " s lang")
	end
	return table.concat(parts, " · ")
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

--------------------------------------------------------------------------------
-- Guardian-packs: extra Guardians uit ReplicatedStorage > Modules > GuardianPacks
--------------------------------------------------------------------------------

-- Problemen die bij het samenvoegen gevonden zijn (Validate meldt ze).
local packProblems: { string } = {}

local function loadPacks()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local modules = ReplicatedStorage:FindFirstChild("Modules")
	local packs = modules and modules:FindFirstChild("GuardianPacks")
	if not packs then
		return
	end
	local children = packs:GetChildren()
	table.sort(children, function(a, b)
		return a.Name < b.Name
	end)
	for _, pack in ipairs(children) do
		if pack:IsA("ModuleScript") then
			local ok, result = pcall(require, pack)
			if not ok or type(result) ~= "table" then
				table.insert(packProblems, string.format("pack %s kon niet geladen worden: %s", pack.Name, tostring(result)))
			else
				for guardianId, data in pairs(result) do
					if type(guardianId) ~= "string" or type(data) ~= "table" then
						table.insert(packProblems, string.format("pack %s: ongeldige regel", pack.Name))
					elseif GuardianConfig.Guardians[guardianId] then
						table.insert(packProblems, string.format("pack %s: ID %s bestaat al (overgeslagen)", pack.Name, guardianId))
					else
						GuardianConfig.Guardians[guardianId] = data
					end
				end
			end
		end
	end
end

local function rarityRank(guardianId: string): number
	local data = GuardianConfig.Guardians[guardianId]
	return data and table.find(GuardianConfig.RarityOrder, data.Rarity) or 0
end

-- ButtonOrder: alleen bestaande ID's, en ontbrekende Guardians achteraan (rarity, dan naam).
local function completeButtonOrder()
	local order, seen = {}, {}
	for _, guardianId in ipairs(GuardianConfig.ButtonOrder) do
		if GuardianConfig.Guardians[guardianId] and not seen[guardianId] then
			seen[guardianId] = true
			table.insert(order, guardianId)
		end
	end
	local extra = {}
	for guardianId in pairs(GuardianConfig.Guardians) do
		if not seen[guardianId] then
			table.insert(extra, guardianId)
		end
	end
	table.sort(extra, function(a, b)
		local ra, rb = rarityRank(a), rarityRank(b)
		if ra ~= rb then
			return ra < rb
		end
		local na = tostring(GuardianConfig.Guardians[a].DisplayName or a)
		local nb = tostring(GuardianConfig.Guardians[b].DisplayName or b)
		if na ~= nb then
			return na < nb
		end
		return a < b
	end)
	for _, guardianId in ipairs(extra) do
		table.insert(order, guardianId)
	end
	GuardianConfig.ButtonOrder = order
end

--------------------------------------------------------------------------------
-- Opzoeken (met standaardwaarden)
--------------------------------------------------------------------------------

function GuardianConfig.GetRarity(guardianId: string)
	local data = GuardianConfig.Guardians[guardianId]
	return data and GuardianConfig.Rarities[data.Rarity]
end

-- Element-tabellen van een Guardian: { eerste, tweede? }
function GuardianConfig.GetElements(guardianId: string)
	local data = GuardianConfig.Guardians[guardianId]
	local list = {}
	if data then
		for _, key in ipairs({ data.Element, data.SecondaryElement }) do
			if GuardianConfig.Elements[key] then
				table.insert(list, GuardianConfig.Elements[key])
			end
		end
	end
	return list
end

-- Aanvallen per seconde (AttackSpeed), 0 als hij niet aanvalt.
function GuardianConfig.GetAttackSpeed(guardianId: string): number
	local data = GuardianConfig.Guardians[guardianId]
	if not data or type(data.AttackInterval) ~= "number" or data.AttackInterval <= 0 then
		return 0
	end
	return 1 / data.AttackInterval
end

-- Naam van het model in ReplicatedStorage > GuardianTemplates (standaard: het ID).
function GuardianConfig.GetModelName(guardianId: string): string
	local data = GuardianConfig.Guardians[guardianId]
	return (data and data.ModelName) or guardianId
end

-- Alle evolutiestadia van een Guardian, met standaardwaarden ingevuld:
-- { Id, DisplayName, ModelName, StatBonus, MaxLevel, Ability }
function GuardianConfig.GetStages(guardianId: string)
	local data = GuardianConfig.Guardians[guardianId]
	if not data then
		return {}
	end
	local baseName = data.DisplayName or guardianId
	local baseModel = GuardianConfig.GetModelName(guardianId)
	local overrides = if type(data.Evolution) == "table" then data.Evolution else {}
	local stages = {}
	for index, stage in ipairs(GuardianConfig.EvolutionStages) do
		local own = if type(overrides[stage.Id]) == "table" then overrides[stage.Id] else {}
		table.insert(stages, {
			Id = stage.Id,
			DisplayName = own.DisplayName or (if index == 1 then baseName else stage.DisplayName .. " " .. baseName),
			ModelName = own.ModelName or (if index == 1 then baseModel else baseModel .. "_" .. stage.Id),
			StatBonus = stage.StatBonus,
			MaxLevel = stage.MaxLevel,
			Ability = own.Ability or data.Ability,
		})
	end
	return stages
end

-- Eén stadium (nil of onbekend = het eerste stadium).
function GuardianConfig.GetStage(guardianId: string, stageId: string?)
	local stages = GuardianConfig.GetStages(guardianId)
	for _, stage in ipairs(stages) do
		if stage.Id == stageId then
			return stage
		end
	end
	return stages[1]
end

function GuardianConfig.GetObtainableFrom(guardianId: string): { string }
	local data = GuardianConfig.Guardians[guardianId]
	if data and type(data.ObtainableFrom) == "table" then
		return data.ObtainableFrom
	end
	return GuardianConfig.DefaultObtainableFrom
end

-- Mag deze Guardian uit een kist of ei komen? Exclusieve en limited Guardians nooit.
function GuardianConfig.CanDropFromBoxes(guardianId: string): boolean
	local data = GuardianConfig.Guardians[guardianId]
	if not data or data.IsExclusive or data.IsLimited then
		return false
	end
	return table.find(GuardianConfig.GetObtainableFrom(guardianId), "Boxes") ~= nil
end

-- Rarities waar minstens één Guardian van bestaat (voor filters in schermen).
function GuardianConfig.GetRaritiesInUse(): { string }
	local used = {}
	for _, data in pairs(GuardianConfig.Guardians) do
		used[data.Rarity] = true
	end
	local list = {}
	for _, rarityId in ipairs(GuardianConfig.RarityOrder) do
		if used[rarityId] then
			table.insert(list, rarityId)
		end
	end
	return list
end

--------------------------------------------------------------------------------
-- Controle van alle gegevens
--------------------------------------------------------------------------------

local function isNumber(value, minimum: number): boolean
	return type(value) == "number" and value == value and value >= minimum and value < math.huge
end

-- Geeft een lijst met problemen (leeg = alles in orde). De server toont ze bij het starten.
function GuardianConfig.Validate(): { string }
	local problems = table.clone(packProblems)
	local seenRarity = {}
	for _, rarityId in ipairs(GuardianConfig.RarityOrder) do
		if seenRarity[rarityId] then
			table.insert(problems, "rarity dubbel in RarityOrder: " .. rarityId)
		end
		seenRarity[rarityId] = true
		if not GuardianConfig.Rarities[rarityId] then
			table.insert(problems, "rarity zonder gegevens: " .. rarityId)
		end
	end
	local stageIds = {}
	for _, stage in ipairs(GuardianConfig.EvolutionStages) do
		stageIds[stage.Id] = true
	end
	for guardianId, data in pairs(GuardianConfig.Guardians) do
		local function problem(text: string)
			table.insert(problems, string.format("%s: %s", guardianId, text))
		end
		if not string.match(guardianId, "^[%w_]+$") or #guardianId > 50 then
			problem("ID mag alleen letters, cijfers en _ bevatten (max 50 tekens)")
		end
		if type(data.DisplayName) ~= "string" or data.DisplayName == "" then
			problem("DisplayName ontbreekt")
		end
		if not seenRarity[data.Rarity] then
			problem("onbekende Rarity " .. tostring(data.Rarity))
		end
		if not GuardianConfig.Elements[data.Element] then
			problem("onbekend of ontbrekend Element " .. tostring(data.Element))
		end
		if data.SecondaryElement ~= nil and not GuardianConfig.Elements[data.SecondaryElement] then
			problem("onbekend SecondaryElement " .. tostring(data.SecondaryElement))
		end
		for _, field in ipairs({ "Cost", "Damage", "AttackInterval", "Range" }) do
			if not isNumber(data[field], 0) then
				problem(field .. " moet een getal van 0 of meer zijn")
			end
		end
		if data.ModelName ~= nil and type(data.ModelName) ~= "string" then
			problem("ModelName moet tekst zijn")
		end
		if data.ObtainableFrom ~= nil then
			if type(data.ObtainableFrom) ~= "table" then
				problem("ObtainableFrom moet een lijst zijn")
			else
				for _, source in ipairs(data.ObtainableFrom) do
					if not GuardianConfig.ObtainSources[source] then
						problem("onbekende ObtainableFrom " .. tostring(source))
					end
				end
			end
		end
		if data.AOE ~= nil then
			local aoe = data.AOE
			if type(aoe) ~= "table" then
				problem("AOE moet een tabel zijn")
			else
				local aoeType = aoe.Type
				if aoeType == "Ultimate" then
					problem("AOE.Type Ultimate komt pas met de evolutie (Fase C)")
				elseif GuardianConfig.AOETypes[aoeType] == nil then
					problem("onbekend AOE.Type " .. tostring(aoeType))
				end
				for _, field in ipairs({ "Radius", "Width", "Length", "ChainRange", "Cooldown", "DOTDamage", "DOTDuration" }) do
					if aoe[field] ~= nil and not isNumber(aoe[field], 0) and not (field == "Radius" and aoe[field] == "Range") then
						problem("AOE." .. field .. " moet een getal van 0 of meer zijn")
					end
				end
				if aoe.Damage ~= nil and not isNumber(aoe.Damage, 0) then
					problem("AOE.Damage moet een getal van 0 of meer zijn")
				end
				if aoe.DamageFalloff ~= nil and not (isNumber(aoe.DamageFalloff, 0) and aoe.DamageFalloff <= 1) then
					problem("AOE.DamageFalloff moet tussen 0 en 1 liggen")
				end
				if aoe.MaxTargets ~= nil and not (isNumber(aoe.MaxTargets, 1) and aoe.MaxTargets % 1 == 0) then
					problem("AOE.MaxTargets moet een heel getal van 1 of meer zijn")
				end
				if aoe.DOTInterval ~= nil and not isNumber(aoe.DOTInterval, 0.05) then
					problem("AOE.DOTInterval moet minstens 0,05 seconde zijn")
				end
				if aoe.Angle ~= nil and not (isNumber(aoe.Angle, 1) and aoe.Angle <= 360) then
					problem("AOE.Angle moet tussen 1 en 360 graden liggen")
				end
				if aoe.Center ~= nil and aoe.Center ~= "Target" and aoe.Center ~= "Self" then
					problem("AOE.Center moet Target of Self zijn")
				end
				if (aoeType == "Circle" or aoeType == "Persistent") and not isNumber(aoe.Radius, 0.1) and aoe.Radius ~= "Range" then
					problem("AOE.Radius is nodig voor " .. aoeType)
				end
				if aoeType == "Chain" and not (isNumber(aoe.MaxTargets, 2) and isNumber(aoe.ChainRange, 0.1)) then
					problem("AOE Chain heeft MaxTargets (2 of meer) en ChainRange nodig")
				end
				if aoeType == "Persistent" and not (isNumber(aoe.DOTDamage, 0.01) and isNumber(aoe.DOTDuration, 0.1)) then
					problem("AOE Persistent heeft DOTDamage en DOTDuration nodig")
				end
				if (aoe.DOTDamage == nil) ~= (aoe.DOTDuration == nil) then
					problem("AOE: DOTDamage en DOTDuration horen bij elkaar")
				end
				for _, old in ipairs({ "SplashRadius", "ChainCount", "ChainFalloff", "ChainRange", "LavaDps", "LavaDuration" }) do
					if data[old] ~= nil then
						problem("gebruik AOE of het oude veld " .. old .. ", niet allebei")
					end
				end
			end
		end
		if data.CritEnabled ~= nil and type(data.CritEnabled) ~= "boolean" then
			problem("CritEnabled moet true of false zijn")
		end
		if data.CritChance ~= nil and not (isNumber(data.CritChance, 0) and data.CritChance <= 1) then
			problem("CritChance moet tussen 0 en 1 liggen")
		end
		if data.CritMultiplier ~= nil and not isNumber(data.CritMultiplier, 1) then
			problem("CritMultiplier moet 1 of meer zijn")
		end
		if data.BossDamageMultiplier ~= nil and not isNumber(data.BossDamageMultiplier, 0) then
			problem("BossDamageMultiplier moet een getal van 0 of meer zijn")
		end
		if data.Evolution ~= nil then
			if type(data.Evolution) ~= "table" then
				problem("Evolution moet een tabel zijn")
			else
				for stageId in pairs(data.Evolution) do
					if not stageIds[stageId] then
						problem("onbekend evolutiestadium " .. tostring(stageId))
					end
				end
			end
		end
	end
	table.sort(problems)
	return problems
end

loadPacks()
completeButtonOrder()
applyStudioTestCosts()

return GuardianConfig
