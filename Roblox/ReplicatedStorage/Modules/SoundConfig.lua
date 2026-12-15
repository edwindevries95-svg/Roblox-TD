--[[
	SoundConfig
	Plek in Studio: ReplicatedStorage > Modules > SoundConfig (ModuleScript)

	Alle geluiden en muziek van de game op één plek. De SoundController (client) speelt ze af.

	Een geluid invullen (in Studio):
	1. Open de Toolbox (View > Toolbox) en kies bovenaan "Audio".
	2. Zoek op de zoekterm die bij de plek staat (Search), luister met de afspeelknop.
	3. Rechtsklik op het geluid > "Copy Asset ID".
	4. Plak het hier achter Id, zo: Id = "rbxassetid://1234567890".
	Kies bij voorkeur geluiden van Roblox zelf (de maker heet "Roblox"): die mag iedere game gebruiken.

	Id = "" betekent: stil. Dat geeft geen foutmelding. Zo kun je plek voor plek invullen.
	Volume: 0 tot 1 (soms iets meer). MinGap: minimaal zoveel seconden tussen twee keer
	hetzelfde geluid (zodat 20 Boogschutters niet 20 keer tegelijk klinken).
	Spatial = true: het geluid klinkt vanaf de plek in de wereld (zachter als je verder weg staat).

	De twee ingevulde ID's komen uit de officiële Roblox-documentatie (create.roblox.com):
	"an upbeat audio track" en "a cheerful, celebratory audio track".
]]

local SoundConfig = {}

SoundConfig.Sounds = {
	----------------------------------------------------------------------------
	-- Muziek (loopt door; wisselt met zachte overgang)
	----------------------------------------------------------------------------
	LobbyMusic = { Id = "rbxassetid://1841461968", Volume = 0.25, Music = true, Search = "upbeat adventure" },
	BattleMusic = { Id = "", Volume = 0.25, Music = true, Search = "battle music loop" },
	BossMusic = { Id = "", Volume = 0.3, Music = true, Search = "boss battle epic" },
	VictoryMusic = { Id = "rbxassetid://1846248593", Volume = 0.35, Music = true, Once = true, Search = "victory fanfare" },
	DefeatMusic = { Id = "", Volume = 0.35, Music = true, Once = true, Search = "game over sad" },

	----------------------------------------------------------------------------
	-- Guardians die aanvallen (in de wereld)
	----------------------------------------------------------------------------
	ShotArrow = { Id = "", Volume = 0.35, MinGap = 0.08, Spatial = true, Search = "arrow bow shoot" },
	ShotBolt = { Id = "", Volume = 0.35, MinGap = 0.08, Spatial = true, Search = "magic bolt" },
	ShotSlash = { Id = "", Volume = 0.4, MinGap = 0.1, Spatial = true, Search = "sword slash" },
	ShotSlam = { Id = "", Volume = 0.45, MinGap = 0.15, Spatial = true, Search = "hammer impact" },
	ShotChain = { Id = "", Volume = 0.35, MinGap = 0.12, Spatial = true, Search = "electric zap" },
	ShotMortar = { Id = "", Volume = 0.5, MinGap = 0.15, Spatial = true, Search = "explosion small" },
	Pulse = { Id = "", Volume = 0.35, MinGap = 0.2, Spatial = true, Search = "magic wave" },
	Harvest = { Id = "", Volume = 0.45, MinGap = 0.1, Search = "coin collect" },

	----------------------------------------------------------------------------
	-- Vijanden, basis en boss
	----------------------------------------------------------------------------
	EnemyDeath = { Id = "", Volume = 0.35, MinGap = 0.06, Spatial = true, Search = "glass shatter" },
	BaseHit = { Id = "", Volume = 0.5, MinGap = 0.25, Search = "damage hit" },
	Quake = { Id = "", Volume = 0.6, MinGap = 0.3, Spatial = true, Search = "ground slam" },
	BossRoar = { Id = "", Volume = 0.7, Search = "monster roar" },
	BossWarning = { Id = "", Volume = 0.5, MinGap = 0.3, Search = "warning alarm" },
	Bramble = { Id = "", Volume = 0.5, MinGap = 0.3, Spatial = true, Search = "vines thorns" },
	BossPhase = { Id = "", Volume = 0.6, Search = "power up dark" },

	----------------------------------------------------------------------------
	-- Spel en schermen (niet in de wereld)
	----------------------------------------------------------------------------
	WaveStart = { Id = "", Volume = 0.5, Search = "horn wave start" },
	CountdownTick = { Id = "", Volume = 0.5, Search = "countdown beep" }, -- 3, 2, 1
	BattleStart = { Id = "", Volume = 0.6, Search = "battle start horn" }, -- BATTLE START!
	Place = { Id = "", Volume = 0.5, MinGap = 0.1, Search = "place build pop" },
	Upgrade = { Id = "", Volume = 0.5, MinGap = 0.1, Search = "upgrade level up" },
	Click = { Id = "", Volume = 0.35, MinGap = 0.05, Search = "ui click" },
	LevelUp = { Id = "", Volume = 0.6, Search = "level up" },
	BoxShake = { Id = "", Volume = 0.5, Search = "chest shake" },
	BoxReveal = { Id = "", Volume = 0.6, Search = "reward reveal" },
}

-- Welk geluid hoort bij welk aanvalseffect (GuardianConfig: Effect).
SoundConfig.EffectSounds = {
	Arrow = "ShotArrow",
	Bolt = "ShotBolt",
	Slash = "ShotSlash",
	Slam = "ShotSlam",
	Chain = "ShotChain",
	Mortar = "ShotMortar",
	Flask = "ShotMortar", -- Grimspore: zelfde geluid bij de inslag
	Pulse = "Pulse",
	Harvest = "Harvest",
}

-- Hoe ver je een geluid in de wereld nog hoort (studs).
SoundConfig.SpatialMaxDistance = 150

return SoundConfig
