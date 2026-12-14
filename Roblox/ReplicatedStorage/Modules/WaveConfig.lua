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
}

-- Instellingen voor het verloop van een potje. Pas deze getallen aan in plaats van de code.
-- Ongeldige waarden worden door de WaveService vervangen door de standaardwaarde (met een waarschuwing).
WaveConfig.Match = {
	AutoStart = false, -- false: spelers kiezen eerst een wereld in de lobby. true: testmodus, het potje start meteen op de Waypoints uit de testopstelling
	StartDelay = 30, -- seconden voorbereiding voor wave 1 (Guardians plaatsen). "Start nu" kan dit inkorten
	TotalWaves = 5, -- aantal waves in een potje (het GDD gaat uit van 30 per map)
	Intermission = 5, -- seconden pauze tussen twee waves
	BaseMaxHealth = 100, -- levens van de basis (GDD hoofdstuk 3)
}

-- Essence: het geld tijdens een potje (GDD hoofdstuk 3). Alleen de server deelt het uit.
-- Een kill levert de RewardCash van het vijandtype op (zie EnemyTypes hierboven).
WaveConfig.Essence = {
	Start = 500, -- startbudget per speler
	WaveBonusBase = 100, -- wave-bonus = WaveBonusBase + WaveBonusPerWave x wavenummer
	WaveBonusPerWave = 10,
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

function WaveConfig.GetHealthMultiplier(waveNumber: number): number
	return 1 + (waveNumber - 1) * 0.22
end

return WaveConfig