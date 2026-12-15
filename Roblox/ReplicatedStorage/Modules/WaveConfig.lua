local WaveConfig = {}

WaveConfig.EnemyTypes = {
	CinderRunner = {
		DisplayName = "Cinder Runner",
		ModelName = "CinderRunner",
		MaxHealth = 40, -- was 65 (playtest 14-12-2026: wave 1 niet te halen)
		WalkSpeed = 13, -- was 16
		RewardCash = 12,
		BaseDamage = 1,
	},
	ObsidianBrute = {
		DisplayName = "Obsidian Brute",
		ModelName = "ObsidianBrute",
		MaxHealth = 220, -- was 260
		WalkSpeed = 8,
		RewardCash = 28,
		BaseDamage = 3,
	},
	EmberFiend = {
		DisplayName = "Ember Fiend",
		ModelName = "EmberFiend",
		MaxHealth = 90, -- was 120
		WalkSpeed = 10, -- was 12
		RewardCash = 18,
		BaseDamage = 2,
	},
	-- Nieuwe vijanden (GDD hoofdstuk 9). HP is de waarde op wave 1, net als hierboven.
	PrismSentinel = {
		DisplayName = "Prism Sentinel",
		ModelName = "PrismSentinel",
		MaxHealth = 110,
		Shield = 140, -- schild gaat eerst kapot; zolang het er is werken slows en stuns half
		WalkSpeed = 9,
		RewardCash = 30,
		BaseDamage = 3,
	},
	Mossmender = {
		DisplayName = "Mossmender",
		ModelName = "Mossmender",
		MaxHealth = 160,
		Regen = { Percent = 0.04, Delay = 2 }, -- 4% van max HP per seconde, na 2 s zonder schade. Vuur stopt dit.
		WalkSpeed = 10,
		RewardCash = 24,
		BaseDamage = 2,
	},
	VoidHatcher = {
		DisplayName = "Void Hatcher",
		ModelName = "VoidHatcher",
		MaxHealth = 220,
		SplitInto = { Type = "Voidling", Count = 3 }, -- valt bij zijn dood uiteen
		WalkSpeed = 8,
		RewardCash = 20,
		BaseDamage = 3,
	},
	Voidling = {
		DisplayName = "Voidling",
		ModelName = "Voidling",
		MaxHealth = 30,
		WalkSpeed = 14,
		RewardCash = 4,
		BaseDamage = 1,
	},
	RuneboundColossus = {
		DisplayName = "Runebound Colossus",
		ModelName = "RuneboundColossus",
		MaxHealth = 900, -- GDD: 2.400 (voor 30 waves); afgestemd op 15 waves
		SpeedAura = { Radius = 12, Bonus = 0.2 }, -- vijanden in de buurt +20% snelheid
		Slam = { AtHealth = 0.5, Radius = 8, Duration = 2 }, -- op 50% HP: Guardians binnen 8 studs 2 s uit
		WalkSpeed = 6,
		RewardCash = 200,
		BaseDamage = 10, -- GDD: 15
	},
	-- Boss van Lanternroot Glade (GDD hoofdstuk 10). De BossService voert de fases uit.
	Thornmaw = {
		DisplayName = "Thornmaw",
		ModelName = "Thornmaw",
		-- GDD: 25.000 HP en snelheid 4 (voor 30 waves). Afgestemd op 15 waves met de simulatie
		-- (15-12-2026): op wave 15 x2,4 = 2.160 HP. Een gemiddelde verdediging wint met ~30 levens over.
		MaxHealth = 900,
		WalkSpeed = 3.5,
		RewardCash = 500,
		BaseDamage = 60, -- haalt hij de basis, dan ben je bijna altijd af
		CrowdControlResist = 0.5, -- slows en stuns werken half
		Boss = {
			Title = "Thornmaw, de Overwoekering",
			-- Boss-intro (battle-start stap 3). Alles is optioneel; wat ontbreekt komt uit
			-- WaveConfig.BossIntro. Name/Subtitle: standaard de Title, gesplitst bij de komma.
			Intro = {
				Color = Color3.fromRGB(150, 220, 90), -- groen: overwoekering
			},
			-- Fases op vaste HP-percentages. Iedere aanval krijgt 2 s vooraf een waarschuwing.
			Phases = {
				{
					Name = "Doornmuur",
					Hint = "Een Guardian raakt ingesloten door doornen",
					AtHealth = 1.0,
					Attack = { Kind = "Bramble", Every = 12, Warning = 2, Duration = 4 },
				},
				{
					Name = "Zaadstorm",
					Hint = "Thornmaw laat Mossmenders achter",
					AtHealth = 0.6,
					Attack = { Kind = "SeedBurst", Every = 9, Warning = 2, Spawn = "Mossmender", Count = 2 },
				},
				{
					Name = "Bloei van Verderf",
					Hint = "Thornmaw geneest, behalve als hij brandt!",
					AtHealth = 0.25,
					Regen = 0.005, -- 0,5% van zijn max HP per seconde (GDD: 1%); vuurschade houdt dit tegen
				},
			},
		},
	},
}

-- Elke wave bevat een lijst met groepen: { Type, Count, Interval, DelayAfter }
WaveConfig.Waves = {
	[1] = {
		-- Leerwave: met het startbudget (2 Boogschutters) moet je deze kunnen halen.
		{ Type = "CinderRunner", Count = 5, Interval = 2.0, DelayAfter = 2.0 },
	},
	[2] = {
		{ Type = "CinderRunner", Count = 8, Interval = 1.4, DelayAfter = 2.5 },
		{ Type = "EmberFiend", Count = 3, Interval = 1.4, DelayAfter = 2.0 },
	},
	[3] = {
		{ Type = "CinderRunner", Count = 10, Interval = 0.75, DelayAfter = 2.0 },
		{ Type = "ObsidianBrute", Count = 2, Interval = 2.2, DelayAfter = 3.0 },
		{ Type = "EmberFiend", Count = 5, Interval = 1.1, DelayAfter = 0 },
	},
	[4] = {
		{ Type = "EmberFiend", Count = 7, Interval = 1.1, DelayAfter = 2.0 },
		{ Type = "CinderRunner", Count = 8, Interval = 0.7, DelayAfter = 2.0 },
		{ Type = "ObsidianBrute", Count = 2, Interval = 2.2, DelayAfter = 0 },
	},
	[5] = {
		-- Rustwave: makkelijke vijanden en extra Essence (RestWaves) om te upgraden.
		{ Type = "CinderRunner", Count = 14, Interval = 0.7, DelayAfter = 0 },
	},
	[6] = {
		-- Nieuw: Prism Sentinel. Eerst één alleen, dan een kleine groep.
		{ Type = "PrismSentinel", Count = 1, Interval = 1.0, DelayAfter = 4.0 },
		{ Type = "EmberFiend", Count = 6, Interval = 1.0, DelayAfter = 2.0 },
		{ Type = "PrismSentinel", Count = 3, Interval = 2.5, DelayAfter = 0 },
	},
	[7] = {
		{ Type = "CinderRunner", Count = 12, Interval = 0.55, DelayAfter = 2.0 },
		{ Type = "PrismSentinel", Count = 3, Interval = 2.0, DelayAfter = 2.0 },
		{ Type = "ObsidianBrute", Count = 3, Interval = 2.0, DelayAfter = 0 },
	},
	[8] = {
		-- Nieuw: Mossmender. Constante schade en vuur houden hem klein.
		{ Type = "Mossmender", Count = 1, Interval = 1.0, DelayAfter = 4.0 },
		{ Type = "EmberFiend", Count = 8, Interval = 0.9, DelayAfter = 2.0 },
		{ Type = "Mossmender", Count = 3, Interval = 2.0, DelayAfter = 0 },
	},
	[9] = {
		{ Type = "Mossmender", Count = 4, Interval = 1.8, DelayAfter = 2.0 },
		{ Type = "PrismSentinel", Count = 3, Interval = 2.0, DelayAfter = 2.0 },
		{ Type = "CinderRunner", Count = 14, Interval = 0.5, DelayAfter = 0 },
	},
	[10] = {
		-- Elite: Runebound Colossus met begeleiding.
		{ Type = "EmberFiend", Count = 6, Interval = 1.0, DelayAfter = 1.0 },
		{ Type = "RuneboundColossus", Count = 1, Interval = 1.0, DelayAfter = 1.0 },
		{ Type = "EmberFiend", Count = 6, Interval = 1.0, DelayAfter = 0 },
	},
	[11] = {
		-- Rustwave
		{ Type = "CinderRunner", Count = 16, Interval = 0.6, DelayAfter = 2.0 },
		{ Type = "EmberFiend", Count = 6, Interval = 1.0, DelayAfter = 0 },
	},
	[12] = {
		-- Nieuw: Void Hatcher. Splash-schade ruimt de Voidlings op.
		{ Type = "VoidHatcher", Count = 1, Interval = 1.0, DelayAfter = 5.0 },
		{ Type = "CinderRunner", Count = 12, Interval = 0.6, DelayAfter = 2.0 },
		{ Type = "VoidHatcher", Count = 3, Interval = 2.5, DelayAfter = 0 },
	},
	[13] = {
		{ Type = "VoidHatcher", Count = 3, Interval = 2.2, DelayAfter = 2.0 },
		{ Type = "PrismSentinel", Count = 4, Interval = 1.8, DelayAfter = 2.0 },
		{ Type = "Mossmender", Count = 3, Interval = 1.8, DelayAfter = 0 },
	},
	[14] = {
		{ Type = "CinderRunner", Count = 18, Interval = 0.45, DelayAfter = 2.0 },
		{ Type = "ObsidianBrute", Count = 5, Interval = 1.6, DelayAfter = 2.0 },
		{ Type = "VoidHatcher", Count = 3, Interval = 2.0, DelayAfter = 2.0 },
		{ Type = "PrismSentinel", Count = 4, Interval = 1.6, DelayAfter = 0 },
	},
	[15] = {
		-- Finale: lichte begeleiding, dan de boss Thornmaw (de Colossus zit niet meer in deze wave).
		{ Type = "PrismSentinel", Count = 3, Interval = 1.5, DelayAfter = 2.0 },
		{ Type = "Mossmender", Count = 2, Interval = 1.5, DelayAfter = 2.0 },
		{ Type = "VoidHatcher", Count = 2, Interval = 2.0, DelayAfter = 8.0 },
		{ Type = "Thornmaw", Count = 1, Interval = 1.0, DelayAfter = 0 },
	},
}

-- Rustwaves (GDD hoofdstuk 9): na deze waves krijgt iedere speler extra Essence.
WaveConfig.RestWaves = {
	[5] = 150,
	[11] = 250,
}

-- Instellingen voor het verloop van een potje. Pas deze getallen aan in plaats van de code.
-- Ongeldige waarden worden door de WaveService vervangen door de standaardwaarde (met een waarschuwing).
WaveConfig.Match = {
	AutoStart = false, -- false: spelers kiezen eerst een wereld in de lobby. true: testmodus, het potje start meteen op de Waypoints uit de testopstelling
	StartDelay = 30, -- plaatstijd voor wave 1 in seconden. Is iedereen "Klaar", dan kan het eerder
	MinDeploymentSeconds = 10, -- zo lang mag je minstens plaatsen, ook als iedereen al klaar is
	CountdownSeconds = 3, -- aftellen 3-2-1 vóór "BATTLE START!"
	TotalWaves = 15, -- aantal waves in een potje (was 5; het GDD gaat uit van 30 per map)
	Intermission = 5, -- seconden pauze tussen twee waves
	BaseMaxHealth = 100, -- levens van de basis (GDD hoofdstuk 3)
}

-- Snelheid (battle-start stap 4): 1x of 2x tijdens het gevecht. De server bepaalt het.
-- Een verandering moet door ALLE spelers in de arena goedgekeurd worden; zegt iemand nee of
-- is de tijd om, dan blijft de huidige snelheid. Alleen jij in de arena = meteen.
-- Op 2x loopt alles twee keer zo snel (zie GameClock); de schade per aanval blijft gelijk.
WaveConfig.Speed = {
	Options = { 1, 2 }, -- de knop wisselt hiertussen (3x kan later: { 1, 2, 3 })
	VoteSeconds = 15, -- zo lang hebben de anderen om ja of nee te zeggen
}

-- Boss-intro (battle-start stap 3): zodra een boss verschijnt, zien alle spelers een grote
-- naamkaart en een korte camerashot op de boss. Het spel pauzeert niet: de boss loopt gewoon.
-- Per boss te overschrijven met Boss.Intro (zelfde namen) in EnemyTypes.
WaveConfig.BossIntro = {
	Enabled = true, -- false: geen intro, alleen de bossbalk zoals eerst
	CardSeconds = 3.5, -- zo lang staat de naamkaart in beeld
	CameraSeconds = 2, -- camerashot op de boss; 0 = geen camerashot
	CameraDistance = 26, -- studs van de boss af
	CameraHeight = 12, -- studs boven de boss
	Color = Color3.fromRGB(200, 110, 255), -- kleur van de ondertitel en het effect
}

-- Essence: het geld tijdens een potje (GDD hoofdstuk 3). Alleen de server deelt het uit.
-- Een kill levert de RewardCash van het vijandtype op (zie EnemyTypes hierboven).
WaveConfig.Essence = {
	Start = 500, -- startbudget per speler
	WaveBonusBase = 150, -- wave-bonus = WaveBonusBase + WaveBonusPerWave x wavenummer (was 100; GDD: 100)
	WaveBonusPerWave = 25, -- was 10 (GDD: 10). Hoger zodat 15 waves met de starters te halen zijn.
	CoopKillMultiplier = 1.25, -- co-op: kill-Essence gedeeld door het aantal spelers, maal dit getal
}

-- Optionele scaling voor waves boven WaveConfig.Waves
function WaveConfig.GetWaveGroups(waveNumber: number)
	if WaveConfig.Waves[waveNumber] then
		return WaveConfig.Waves[waveNumber]
	end

	local extra = waveNumber - #WaveConfig.Waves
	return {
		{ Type = "CinderRunner", Count = 10 + extra * 3, Interval = 0.65, DelayAfter = 2.0 },
		{ Type = "EmberFiend", Count = 5 + extra * 2, Interval = 1.0, DelayAfter = 2.0 },
		{ Type = "ObsidianBrute", Count = 2 + math.floor(extra * 1.5), Interval = 1.8, DelayAfter = 0 },
	}
end

-- Hoeveel sterker vijanden per wave worden (0,10 = +10% HP per wave). Het GDD (hoofdstuk 9)
-- noemt 0,22, maar dat is voor 30 waves met Guardian-levels en evolutie, die er nog niet zijn.
WaveConfig.HealthPerWave = 0.10 -- was 0.22: afgestemd op 15 waves (simulatie 14-12-2026)

function WaveConfig.GetHealthMultiplier(waveNumber: number): number
	local perWave = WaveConfig.HealthPerWave
	if type(perWave) ~= "number" or perWave ~= perWave or perWave < 0 or perWave > 5 then
		perWave = 0.22
	end
	return 1 + (waveNumber - 1) * perWave
end

return WaveConfig