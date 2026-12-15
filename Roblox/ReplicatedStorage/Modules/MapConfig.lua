--[[
	MapConfig
	Plek in Studio: ReplicatedStorage > Modules > MapConfig (ModuleScript)

	De werelden, de maps en de lobby (GDD hoofdstuk 1, 11 en 15).
	- Worlds: de vijf werelden. Alleen Verdant Isles is speelbaar in de MVP; de rest staat op slot.
	- Maps: per map het pad (Waypoints) en hoe de omgeving eruitziet.
	- Lobby: waar Prism Haven zweeft.

	De MapService bouwt een map met deze gegevens: terrain, het pad, lantaarns, bomen,
	de Rift (start) en de Rift Anchor (de basis aan het einde).
	Pas de getallen hier aan om de map te veranderen.
]]

local MapConfig = {}

-- Volgorde = volgorde van de portalen in de lobby, van links naar rechts.
MapConfig.WorldOrder = { "VerdantIsles", "Emberfall", "Frostveil", "NeonRift", "TheVoid" }

MapConfig.Worlds = {
	VerdantIsles = {
		DisplayName = "Verdant Isles",
		Unlocked = true,
		Map = "LanternrootGlade", -- de map die start als je deze wereld kiest
		Color = Color3.fromRGB(80, 220, 150), -- jadegroen
	},
	Emberfall = { DisplayName = "Emberfall", Unlocked = false, Color = Color3.fromRGB(255, 120, 40) },
	Frostveil = { DisplayName = "Frostveil", Unlocked = false, Color = Color3.fromRGB(150, 210, 255) },
	NeonRift = { DisplayName = "Neon Rift", Unlocked = false, Color = Color3.fromRGB(255, 60, 200) },
	TheVoid = { DisplayName = "The Void", Unlocked = false, Color = Color3.fromRGB(130, 60, 220) },
}

-- Schaal van het pad hieronder. Groter getal = langer pad.
local S = 0.65

MapConfig.Maps = {
	LanternrootGlade = {
		DisplayName = "Lanternroot Glade",
		Center = Vector3.new(0, 0, 0), -- midden van de arena
		Size = 240, -- breedte en lengte van het gras in studs
		GroundHeight = 1, -- hoogte van de bovenkant van het gras

		-- Het pad: punten van start (de Rift) naar einde (de Rift Anchor), in X en Z.
		-- Ongeveer 490 studs, met veel bochten.
		Path = {
			Vector3.new(-90 * S, 0, -90 * S),
			Vector3.new(-90 * S, 0, -30 * S),
			Vector3.new(-50 * S, 0, -10 * S),
			Vector3.new(-50 * S, 0, 40 * S),
			Vector3.new(-85 * S, 0, 60 * S),
			Vector3.new(-70 * S, 0, 95 * S),
			Vector3.new(-10 * S, 0, 95 * S),
			Vector3.new(0 * S, 0, 45 * S),
			Vector3.new(40 * S, 0, 30 * S),
			Vector3.new(55 * S, 0, 80 * S),
			Vector3.new(95 * S, 0, 75 * S),
			Vector3.new(95 * S, 0, 15 * S),
			Vector3.new(60 * S, 0, -20 * S),
			Vector3.new(80 * S, 0, -70 * S),
			Vector3.new(30 * S, 0, -90 * S),
			Vector3.new(0 * S, 0, -45 * S),
		},
		PathWidth = 8, -- breedte van de weg in studs

		-- Waar spelers in de arena neerkomen: een open plek midden in de map.
		ViewPoint = Vector3.new(-20 * S, 0, 10 * S),

		-- Kleuren en materialen (GDD: jadegroen, warm goud, wit steen).
		GrassColor = Color3.fromRGB(86, 160, 92),
		RoadMaterial = Enum.Material.Limestone,
		RoadColor = Color3.fromRGB(225, 215, 185),
		AccentColor = Color3.fromRGB(255, 205, 90), -- goud: lantaarns en pijlen op het pad

		-- Versiering. Seed = vaste startwaarde, zodat de map er iedere keer hetzelfde uitziet.
		Seed = 2026,
		Trees = 45, -- Lanternroot-bomen
		Rocks = 25,
		Hills = 7,
		Ponds = 2,
		LanternSpacing = 26, -- studs tussen twee lantaarnpalen langs het pad
		ArrowSpacing = 18, -- studs tussen twee richtingspijlen op het pad
		DecorPathClearance = 9, -- zoveel studs vanaf de rand van het pad blijft vrij van versiering
	},
}

-- Prism Haven, de lobby (GDD hoofdstuk 15): een zwevend eiland hoog boven de arena.
MapConfig.Lobby = {
	Position = Vector3.new(0, 300, 0), -- midden van het eiland
	Radius = 60, -- was 45: ruimte voor de bibliotheek, werkplaats, schrijn en ranglijsten
	PortalDistance = 47, -- afstand van het midden tot het grote portaal (Verdant Gate)
	PadSize = 7, -- breedte van de tegel voor een portaal
	PadDistance = 7, -- afstand van de tegel tot het portaal
	SpawnDistance = 44, -- afstand van het midden tot de spawn (zuid, +Z)
	QueueSeconds = 5, -- zo lang moet je op de tegel staan voordat je naar de map gaat
}

-- Randen om het speelveld (arena en lobby): onzichtbare muren, zodat niemand eruit kan
-- lopen, springen of klimmen. Plus een vangnet op de server: wie toch buiten het veld komt,
-- gaat terug naar de startplek.
MapConfig.Boundary = {
	WallHeight = 200, -- zo hoog zijn de onzichtbare muren (springen gaat maar ~7 studs hoog)
	WallThickness = 4, -- dikte van de muren
	FallDistance = 20, -- zakt een speler zoveel studs onder de grond, dan gaat hij terug
	OutsideMargin = 3, -- zoveel studs buiten de rand mag een speler komen voordat hij teruggaat
	CheckInterval = 0.5, -- seconden tussen twee controles van het vangnet
}

-- Na het einde van een potje: zoveel seconden tot iedereen terug naar de lobby gaat.
MapConfig.ReturnToLobbyDelay = 10

return MapConfig
