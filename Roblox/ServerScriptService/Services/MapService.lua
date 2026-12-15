--[[
	MapService
	Plek in Studio: ServerScriptService > Services > MapService (ModuleScript)

	Taak: de arena (een map) en de lobby (Prism Haven) bouwen, met gegevens uit MapConfig.

	Arena (BuildMap):
	- Terrain: gras, heuvels, rotsen en vijvers. De weg is van wit steen in het terrain.
	- Langs de weg: gouden lantaarnpalen, en gouden pijlen op de weg die de looprichting tonen.
	- Lanternroot-bomen met hangende lantaarns (GDD hoofdstuk 11).
	- Start: een paarse Rift. Einde: de Rift Anchor (de basis).
	- Workspace > Waypoints: onzichtbare punten 1, 2, 3, ... voor de EnemyService.
	  Een oude map Waypoints (bijvoorbeeld van de testopstelling) wordt vervangen.
	Alles behalve het terrain staat in Workspace > Map.

	Lobby (BuildLobby): Prism Haven, een zwevend eiland in de stijl "gebroken glas en licht".
	De bouwstenen (kristallen, zuilen, paden, poorten, borden, gebouwen) staan in LobbyKit.
	- Midden: het plein met de Heartshard, een groot zwevend kristal met scherven eromheen.
	- Zuid: de spawn en de welkomstpoort "PRISM HAVEN" met een wegwijzer.
	- Noord: de portalen. Open werelden in het midden (Verdant Gate), werelden op slot
	  ernaast ("Binnenkort"). Voor ieder portaal ligt een tegel. Wie erop staat, regelt de
	  MatchService (aftelling en dan naar de arena). Een wereld openzetten: in MapConfig
	  Unlocked = true en Map = "<mapnaam>"; dan wordt het vanzelf een groot portaal.
	- Oost: de Kristalwerkplaats met een kist per ShopConfig-kist en twee summon-machines.
	  Prompts met attribuut BoxId: de client opent de winkel (ShopController).
	- West: de Guardian-bibliotheek (toren) met de Teamzuil. Prompt met Kiosk = "Team":
	  de client opent "Jouw Guardians" (LoadoutController).
	- Zuidwest: de Upgrade-schrijn. Prompt met Kiosk = "Upgrade": "Jouw Guardians" opent bij
	  het level-vak (zelfde level-up als in het Team-scherm).
	- Zuidoost: drie ranglijsten. De LeaderboardService vult ze (GetLeaderboards). Prompt met
	  Kiosk = "Scores" op het middelste bord: je eigen scores (LobbyController).
	Bewegende delen (draaien, zweven) hebben attributen FX...; de LobbyController (client)
	laat ze bewegen.
	Ook het licht (Lighting: zon, waas, bloom) en de wolken worden hier ingesteld.

	Randen (MapConfig.Boundary): om de arena staan vier onzichtbare muren en om de lobby een
	onzichtbare ronde muur, allemaal WallHeight studs hoog (standaard 200). Ze heten "Boundary"
	en zijn niet te zien, niet te raken met klikken (CanQuery uit) en hebben geen schaduw.
	MapService.IsInBounds(location, position) zegt of een punt binnen het veld ligt; de
	MatchService gebruikt dat als vangnet.

	Waarom terrain in code: terrain kan niet in een model in ServerStorage bewaard worden.
	Daarom bouwt deze service het terrain bij de start van het potje. Een vaste seed zorgt
	dat de map er iedere keer hetzelfde uitziet.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local MapConfig = require(ModulesFolder:WaitForChild("MapConfig"))
local ShopConfig = require(ModulesFolder:WaitForChild("ShopConfig"))
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local GuardianModels = require(ModulesFolder:WaitForChild("GuardianModels"))
local LobbyKit = require(game:GetService("ServerScriptService"):WaitForChild("Services"):WaitForChild("LobbyKit"))
local PathMath = require(ModulesFolder:WaitForChild("Util"):WaitForChild("PathMath"))

local LOG_PREFIX = "[MapService]"
local GROUND_DEPTH = 8 -- dikte van de terrain-laag
local LOBBY_FLOOR_THICKNESS = 4
local PLAZA_RADIUS = 16 -- het plein rond de Heartshard

local MapService = {}

local currentMapId: string? = nil
local mapFolder: Folder? = nil
local lobbyFolder: Folder? = nil
local lobbySpawnPosition: Vector3? = nil
local queuePads: { { WorldId: string, Part: BasePart, Label: TextLabel } } = {}
local leaderboards: { { Stat: string, Title: TextLabel, Rows: { TextLabel } } } = {}
local arenaSpawnPosition: Vector3? = nil

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

local function makePart(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?, canQuery: boolean?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = true
	part.CanQuery = if canQuery == nil then true else canQuery
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Zoekt de grond (het terrain) onder een punt. Geeft de hoogte terug.
local function groundHeightAt(x: number, z: number, fallback: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local result = Workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), params)
	if result then
		return result.Position.Y
	end
	return fallback
end

-- Ligt een punt vrij van het pad en van de kijkplek? Voor het plaatsen van versiering.
local function isFreeSpot(position: Vector3, radius: number, map, pathPoints: { Vector3 }): boolean
	local clearance = map.PathWidth / 2 + map.DecorPathClearance + radius
	if PathMath.HorizontalDistanceToPath(position, pathPoints) < clearance then
		return false
	end
	local view = map.Center + map.ViewPoint
	local dx, dz = position.X - view.X, position.Z - view.Z
	return math.sqrt(dx * dx + dz * dz) > 14 + radius
end

-- Een willekeurige plek op het gras, met `margin` studs afstand tot de rand.
local function randomSpot(random: Random, map, margin: number): Vector3
	local half = map.Size / 2 - 4 - margin
	return map.Center + Vector3.new(random:NextNumber(-half, half), 0, random:NextNumber(-half, half))
end

-- Een onzichtbare muur van de rand: niet te zien, niet te klikken, geen schaduw.
local function makeBoundaryWall(parent: Instance, size: Vector3, cframe: CFrame): Part
	local wall = makePart(parent, "Boundary", size, cframe, Color3.new(1, 1, 1), nil, false)
	wall.Transparency = 1
	wall.CastShadow = false
	return wall
end

--------------------------------------------------------------------------------
-- Onderdelen van de arena
--------------------------------------------------------------------------------

-- Vier onzichtbare muren precies langs de rand van het gras.
local function buildArenaBoundary(folder: Instance, map)
	local settings = MapConfig.Boundary
	local half = map.Size / 2
	local thickness = settings.WallThickness
	local bottom = map.GroundHeight - GROUND_DEPTH - 2
	local height = settings.WallHeight + GROUND_DEPTH + 2
	local centerY = bottom + height / 2
	local length = map.Size + thickness * 2
	local boundary = Instance.new("Folder")
	boundary.Name = "Boundary"
	boundary.Parent = folder
	for _, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		local offset = Vector3.new(side[1], 0, side[2]) * (half + thickness / 2)
		local size = if side[1] ~= 0 then Vector3.new(thickness, height, length) else Vector3.new(length, height, thickness)
		makeBoundaryWall(boundary, size, CFrame.new(map.Center.X + offset.X, centerY, map.Center.Z + offset.Z))
	end
end

local function buildGround(map, pathPoints: { Vector3 })
	local terrain = Workspace.Terrain
	local top = map.GroundHeight
	terrain:SetMaterialColor(Enum.Material.Grass, map.GrassColor)
	terrain:SetMaterialColor(map.RoadMaterial, map.RoadColor)

	-- Gras over de hele arena.
	terrain:FillBlock(
		CFrame.new(map.Center.X, top - GROUND_DEPTH / 2, map.Center.Z),
		Vector3.new(map.Size, GROUND_DEPTH, map.Size),
		Enum.Material.Grass
	)

	-- De weg: per stuk pad een blok, en in iedere bocht een cilinder voor een ronde hoek.
	for index = 1, #pathPoints - 1 do
		local a, b = pathPoints[index], pathPoints[index + 1]
		local middle = (a + b) / 2
		local length = (b - a).Magnitude
		local cframe = CFrame.lookAt(Vector3.new(middle.X, top - GROUND_DEPTH / 2, middle.Z), Vector3.new(b.X, top - GROUND_DEPTH / 2, b.Z))
		terrain:FillBlock(cframe, Vector3.new(map.PathWidth, GROUND_DEPTH, length), map.RoadMaterial)
	end
	for _, point in ipairs(pathPoints) do
		terrain:FillCylinder(CFrame.new(point.X, top - GROUND_DEPTH / 2, point.Z), GROUND_DEPTH, map.PathWidth / 2, map.RoadMaterial)
	end
end

-- Geeft de vijvers terug ({ Position, Radius }), zodat er geen bomen in komen te staan.
local function buildTerrainDecor(map, pathPoints: { Vector3 }, random: Random): { { Position: Vector3, Radius: number } }
	local terrain = Workspace.Terrain
	local top = map.GroundHeight

	-- Heuvels: een bol die grotendeels onder de grond zit.
	local placed = 0
	for _ = 1, map.Hills * 20 do
		if placed >= map.Hills then
			break
		end
		local radius = random:NextNumber(10, 16)
		local spot = randomSpot(random, map, radius)
		if isFreeSpot(spot, radius, map, pathPoints) then
			terrain:FillBall(Vector3.new(spot.X, top - radius * 0.65, spot.Z), radius, Enum.Material.Grass)
			placed += 1
		end
	end

	-- Vijvers: een platte cilinder water, iets lager dan het gras.
	local ponds = {}
	placed = 0
	for _ = 1, map.Ponds * 20 do
		if placed >= map.Ponds then
			break
		end
		local radius = random:NextNumber(6, 10)
		local spot = randomSpot(random, map, radius + 2)
		if isFreeSpot(spot, radius + 2, map, pathPoints) then
			-- Eerst een kuil graven, dan een zandbodem met een oever, dan het water.
			terrain:FillCylinder(CFrame.new(spot.X, top + 1, spot.Z), 3.5, radius + 2, Enum.Material.Air)
			terrain:FillCylinder(CFrame.new(spot.X, top - 2, spot.Z), 2, radius + 2, Enum.Material.Sand)
			terrain:FillCylinder(CFrame.new(spot.X, top - 1.25, spot.Z), 1.5, radius, Enum.Material.Water)
			table.insert(ponds, { Position = spot, Radius = radius + 2 })
			placed += 1
		end
	end

	-- Rotsen.
	placed = 0
	for _ = 1, map.Rocks * 10 do
		if placed >= map.Rocks then
			break
		end
		local radius = random:NextNumber(2, 4)
		local spot = randomSpot(random, map, radius)
		if isFreeSpot(spot, radius, map, pathPoints) then
			terrain:FillBall(Vector3.new(spot.X, top, spot.Z), radius, Enum.Material.Rock)
			placed += 1
		end
	end
	return ponds
end

-- groundY: hoogte van de grond. Zonder groundY wordt het terrain eronder gezocht.
local function buildTree(folder: Instance, position: Vector3, random: Random, accent: Color3, groundY: number?)
	local tree = Instance.new("Model")
	tree.Name = "Lanternroot"
	tree.Parent = folder

	local height = random:NextNumber(9, 14)
	groundY = groundY or groundHeightAt(position.X, position.Z, position.Y)
	local base = Vector3.new(position.X, groundY, position.Z)

	makePart(tree, "Trunk", Vector3.new(1.6, height, 1.6), CFrame.new(base + Vector3.new(0, height / 2, 0)), Color3.fromRGB(105, 75, 50), Enum.Material.Wood)

	local leafColor = Color3.fromRGB(60, random:NextInteger(140, 175), random:NextInteger(85, 110))
	local crownSize = random:NextNumber(8, 11)
	local crown = makePart(tree, "Crown", Vector3.new(crownSize, crownSize * 0.8, crownSize), CFrame.new(base + Vector3.new(0, height + crownSize * 0.2, 0)), leafColor, Enum.Material.Grass)
	crown.Shape = Enum.PartType.Ball
	local small = makePart(tree, "CrownSmall", Vector3.new(crownSize * 0.7, crownSize * 0.6, crownSize * 0.7), CFrame.new(base + Vector3.new(crownSize * 0.3, height + crownSize * 0.55, crownSize * 0.15)), leafColor, Enum.Material.Grass)
	small.Shape = Enum.PartType.Ball

	-- Hangende kristallantaarns (het signatuur-object van Verdant Isles).
	for index = 1, 3 do
		local angle = math.rad(index * 120 + random:NextNumber(0, 40))
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * crownSize * 0.45
		local lanternTop = base + offset + Vector3.new(0, height - 0.5, 0)
		makePart(tree, "LanternString", Vector3.new(0.1, 1.2, 0.1), CFrame.new(lanternTop - Vector3.new(0, 0.6, 0)), Color3.fromRGB(70, 55, 40), nil, false)
		makePart(tree, "Lantern", Vector3.new(0.6, 0.8, 0.6), CFrame.new(lanternTop - Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, math.rad(45), 0), accent, Enum.Material.Neon, false)
	end
end

local function buildTrees(folder: Instance, map, pathPoints: { Vector3 }, random: Random, ponds)
	local placed = 0
	local spots = {}
	for _ = 1, map.Trees * 20 do
		if placed >= map.Trees then
			break
		end
		local spot = randomSpot(random, map, 6)
		local tooClose = false
		for _, pond in ipairs(ponds) do
			if (pond.Position - spot).Magnitude < pond.Radius + 5 then
				tooClose = true
				break
			end
		end
		for _, other in ipairs(spots) do
			if (other - spot).Magnitude < 9 then
				tooClose = true
				break
			end
		end
		if not tooClose and isFreeSpot(spot, 4, map, pathPoints) then
			table.insert(spots, spot)
			buildTree(folder, spot, random, map.AccentColor)
			placed += 1
		end
	end
end

-- Gouden lantaarnpalen langs de weg en pijlen op de weg die de looprichting tonen.
local function buildPathMarkers(folder: Instance, map, pathPoints: { Vector3 })
	local top = map.GroundHeight
	local accent = map.AccentColor
	local lanternDistance = 0
	local arrowDistance = map.ArrowSpacing / 2
	local side = 1

	for index = 1, #pathPoints - 1 do
		local a, b = pathPoints[index], pathPoints[index + 1]
		local length = (b - a).Magnitude
		local direction = (b - a).Unit
		local right = Vector3.new(-direction.Z, 0, direction.X)

		while arrowDistance < length do
			local point = a + direction * arrowDistance
			local center = Vector3.new(point.X, groundHeightAt(point.X, point.Z, top) + 0.1, point.Z)
			local look = CFrame.lookAt(center, center + direction)
			-- Een ">" van twee platte balkjes, wijzend in de looprichting.
			makePart(folder, "ArrowLeft", Vector3.new(0.5, 0.1, 2.4), look * CFrame.new(-0.75, 0, 0) * CFrame.Angles(0, math.rad(-35), 0), accent, Enum.Material.Neon, false)
			makePart(folder, "ArrowRight", Vector3.new(0.5, 0.1, 2.4), look * CFrame.new(0.75, 0, 0) * CFrame.Angles(0, math.rad(35), 0), accent, Enum.Material.Neon, false)
			arrowDistance += map.ArrowSpacing
		end
		arrowDistance -= length

		while lanternDistance < length do
			local point = a + direction * lanternDistance + right * side * (map.PathWidth / 2 + 1.5)
			local base = Vector3.new(point.X, groundHeightAt(point.X, point.Z, top), point.Z)
			makePart(folder, "LanternPost", Vector3.new(0.5, 5, 0.5), CFrame.new(base + Vector3.new(0, 2.5, 0)), Color3.fromRGB(80, 60, 45), Enum.Material.Wood)
			local lamp = makePart(folder, "LanternLight", Vector3.new(0.9, 0.9, 0.9), CFrame.new(base + Vector3.new(0, 5.3, 0)) * CFrame.Angles(0, math.rad(45), 0), accent, Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Color = accent
			light.Range = 10
			light.Brightness = 1
			light.Parent = lamp
			lanternDistance += map.LanternSpacing
			side = -side
		end
		lanternDistance -= length
	end
end

-- Start: een paarse Rift met kristalscherven. Einde: de Rift Anchor met een groot jade kristal.
local function buildStartAndEnd(folder: Instance, map, pathPoints: { Vector3 })
	local top = map.GroundHeight
	local voidColor = Color3.fromRGB(140, 60, 230)
	local cyan = Color3.fromRGB(90, 230, 255)

	local first, second = pathPoints[1], pathPoints[2]
	local backward = (first - second).Unit
	local riftCenter = Vector3.new(first.X, top, first.Z) + backward * 3
	local riftLook = CFrame.lookAt(riftCenter, riftCenter - backward)
	makePart(folder, "RiftLeft", Vector3.new(1.2, 12, 1.2), riftLook * CFrame.new(-5.5, 6, 0) * CFrame.Angles(0, 0, math.rad(-8)), Color3.fromRGB(40, 25, 60), Enum.Material.Slate)
	makePart(folder, "RiftRight", Vector3.new(1.2, 12, 1.2), riftLook * CFrame.new(5.5, 6, 0) * CFrame.Angles(0, 0, math.rad(8)), Color3.fromRGB(40, 25, 60), Enum.Material.Slate)
	local riftFill = makePart(folder, "RiftGlow", Vector3.new(10, 11, 0.4), riftLook * CFrame.new(0, 6, 0), voidColor, Enum.Material.Neon, false)
	riftFill.Transparency = 0.35
	riftFill.CanCollide = false
	makePart(folder, "RiftEdge", Vector3.new(10.5, 0.4, 0.5), riftLook * CFrame.new(0, 11.8, 0), cyan, Enum.Material.Neon, false)
	for index = 1, 6 do
		local angle = math.rad(index * 60)
		local offset = Vector3.new(math.cos(angle) * 7, 0, math.sin(angle) * 7)
		makePart(folder, "VoidShard", Vector3.new(1.2, 3 + index % 3, 1.2), CFrame.new(riftCenter + offset + Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.rad(15), angle, math.rad(20)), voidColor, Enum.Material.Glass)
	end

	local last = pathPoints[#pathPoints]
	local anchorBase = Vector3.new(last.X, top, last.Z)
	makePart(folder, "AnchorBase", Vector3.new(9, 1.2, 9), CFrame.new(anchorBase + Vector3.new(0, 0.6, 0)), Color3.fromRGB(235, 230, 215), Enum.Material.Marble)
	makePart(folder, "AnchorStep", Vector3.new(6, 1, 6), CFrame.new(anchorBase + Vector3.new(0, 1.7, 0)), Color3.fromRGB(220, 200, 140), Enum.Material.Marble)
	makePart(folder, "AnchorCrystal", Vector3.new(3, 8, 3), CFrame.new(anchorBase + Vector3.new(0, 6, 0)) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(90, 230, 170), Enum.Material.Neon)
	makePart(folder, "AnchorCrystalSmallA", Vector3.new(1.5, 4, 1.5), CFrame.new(anchorBase + Vector3.new(2.2, 4, 0.5)) * CFrame.Angles(0, 0, math.rad(-20)), Color3.fromRGB(90, 230, 170), Enum.Material.Neon)
	makePart(folder, "AnchorCrystalSmallB", Vector3.new(1.5, 3.5, 1.5), CFrame.new(anchorBase + Vector3.new(-2, 3.8, -0.8)) * CFrame.Angles(0, 0, math.rad(18)), Color3.fromRGB(90, 230, 170), Enum.Material.Neon)
end

local function buildWaypoints(pathPoints: { Vector3 }, top: number): Folder
	local old = Workspace:FindFirstChild("Waypoints")
	if old then
		old:Destroy()
	end
	local waypoints = Instance.new("Folder")
	waypoints.Name = "Waypoints"
	for index, point in ipairs(pathPoints) do
		local part = Instance.new("Part")
		part.Name = tostring(index)
		part.Size = Vector3.new(1, 1, 1)
		part.Position = Vector3.new(point.X, top + 0.5, point.Z)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Parent = waypoints
	end
	waypoints.Parent = Workspace
	return waypoints
end

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Bouwt een map. Geeft de map Workspace > Waypoints terug, of nil bij een fout.
-- Is deze map al gebouwd, dan gebeurt er niets en krijg je de bestaande Waypoints.
function MapService.BuildMap(mapId: string): Folder?
	local map = MapConfig.Maps[mapId]
	if not map then
		warn(LOG_PREFIX, "Onbekende map:", mapId)
		return nil
	end
	if currentMapId == mapId and mapFolder and mapFolder.Parent then
		return Workspace:FindFirstChild("Waypoints") :: Folder?
	end

	MapService.ClearMap()
	local started = os.clock()

	local pathPoints = {}
	for index, point in ipairs(map.Path) do
		pathPoints[index] = map.Center + Vector3.new(point.X, 0, point.Z)
	end

	local folder = Instance.new("Folder")
	folder.Name = "Map"
	folder.Parent = Workspace
	mapFolder = folder

	local random = Random.new(map.Seed)
	buildGround(map, pathPoints)
	local ponds = buildTerrainDecor(map, pathPoints, random)

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = folder
	buildTrees(decor, map, pathPoints, random, ponds)

	local markers = Instance.new("Folder")
	markers.Name = "PathMarkers"
	markers.Parent = folder
	buildPathMarkers(markers, map, pathPoints)
	buildStartAndEnd(folder, map, pathPoints)
	buildArenaBoundary(folder, map)

	local view = map.Center + map.ViewPoint
	arenaSpawnPosition = Vector3.new(view.X, groundHeightAt(view.X, view.Z, map.GroundHeight) + 3, view.Z)

	local waypoints = buildWaypoints(pathPoints, map.GroundHeight)
	currentMapId = mapId
	print(string.format("%s Map %s gebouwd in %.2f s", LOG_PREFIX, map.DisplayName, os.clock() - started))
	return waypoints
end

-- Haalt de huidige map weg: terrain, versiering en Waypoints.
function MapService.ClearMap()
	if mapFolder then
		mapFolder:Destroy()
		mapFolder = nil
	end
	if currentMapId then
		Workspace.Terrain:Clear()
	end
	currentMapId = nil
end

-- Licht en lucht voor de hele place: warm middaglicht, een zachte waas en wolken.
-- Alleen wat nog niet bestaat wordt gemaakt, zodat eigen instellingen in Studio blijven staan.
local function setupLighting()
	local Lighting = game:GetService("Lighting")
	Lighting.ClockTime = 15.5
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(70, 80, 90)
	Lighting.OutdoorAmbient = Color3.fromRGB(130, 140, 150)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5

	local function ensure(className: string, name: string, properties)
		local object = Lighting:FindFirstChild(name)
		if object then
			return
		end
		object = Instance.new(className)
		object.Name = name
		for key, value in pairs(properties) do
			object[key] = value
		end
		object.Parent = Lighting
	end

	ensure("Atmosphere", "SR_Atmosphere", {
		Density = 0.32,
		Offset = 0.2,
		Color = Color3.fromRGB(200, 225, 215),
		Decay = Color3.fromRGB(120, 150, 170),
		Glare = 0.3,
		Haze = 1.5,
	})
	ensure("BloomEffect", "SR_Bloom", { Intensity = 0.6, Size = 24, Threshold = 1.6 })
	ensure("ColorCorrectionEffect", "SR_ColorCorrection", {
		Saturation = 0.12,
		Contrast = 0.05,
		TintColor = Color3.fromRGB(255, 248, 235),
	})
	ensure("SunRaysEffect", "SR_SunRays", { Intensity = 0.06, Spread = 0.6 })

	if not Workspace.Terrain:FindFirstChild("SR_Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Name = "SR_Clouds"
		clouds.Cover = 0.55
		clouds.Density = 0.5
		clouds.Color = Color3.fromRGB(255, 255, 255)
		clouds.Parent = Workspace.Terrain
	end
end

-- Een naambordje dat boven een onderdeel zweeft.
local function addLabel(part: BasePart, text: string, offsetY: number, width: number?, color: Color3?)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(width or 200, 44)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 60
	gui.Adornee = part
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = color or Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	return label
end

local function addPrompt(part: BasePart, actionText: string, objectText: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

--------------------------------------------------------------------------------
-- Prism Haven (de lobby)
--
-- Bovenaanzicht (midden = de Heartshard, +Z = zuid, waar je binnenkomt):
--
--                 Binnenkort   VERDANT GATE   Binnenkort          (noord, -Z)
--            Binnenkort                             Binnenkort
--
--   GUARDIAN-BIBLIOTHEEK ---- [ PLEIN + HEARTSHARD ] ---- KRISTALWERKPLAATS
--   (west, Teamzuil)                 |                    (oost, kisten)
--                                 welkomstpoort
--        UPGRADE-SCHRIJN             |              RANGLIJSTEN
--        (zuidwest)                SPAWN            (zuidoost)
--------------------------------------------------------------------------------

-- Het eiland zelf: grond, rand, onderkant en de onzichtbare muur.
local function buildIsland(folder: Instance, center: Vector3, config, random: Random)
	local K = LobbyKit.Colors
	local ground = Instance.new("Folder")
	ground.Name = "Island"
	ground.Parent = folder
	local floor = LobbyKit.Disc(ground, "Floor", center - Vector3.new(0, LOBBY_FLOOR_THICKNESS / 2, 0), config.Radius, LOBBY_FLOOR_THICKNESS, K.Grass, Enum.Material.Grass)
	floor.Name = "Floor"
	LobbyKit.Disc(ground, "Rim", center - Vector3.new(0, LOBBY_FLOOR_THICKNESS + 0.5, 0), config.Radius + 1, 1, K.Violet, Enum.Material.Neon, false)
	local underside = LobbyKit.Part(ground, "Underside", Vector3.new(config.Radius * 1.5, config.Radius * 1.1, config.Radius * 1.5), CFrame.new(center - Vector3.new(0, LOBBY_FLOOR_THICKNESS + config.Radius * 0.42, 0)), K.Rock, Enum.Material.Rock, false)
	underside.Shape = Enum.PartType.Ball
	-- Hangende kristallen onder het eiland.
	for index = 1, 9 do
		local angle = math.rad(index * 40)
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(8, config.Radius * 0.55)
		local length = random:NextNumber(6, 13)
		local color = if index % 3 == 0 then K.Cyan elseif index % 3 == 1 then K.Violet else K.Blue
		LobbyKit.Part(ground, "UnderCrystal", Vector3.new(2, length, 2), CFrame.new(center + offset - Vector3.new(0, LOBBY_FLOOR_THICKNESS + config.Radius * 0.55 + length / 2, 0)) * CFrame.Angles(0, angle, 0), color, Enum.Material.Neon, false)
	end

	-- Een onzichtbare ronde muur (32 stukken die overlappen), zo hoog dat niemand eroverheen
	-- springt of klimt, ook niet vanaf een boom of lantaarnpaal.
	local boundary = Instance.new("Folder")
	boundary.Name = "Boundary"
	boundary.Parent = folder
	local wallHeight = MapConfig.Boundary.WallHeight
	local thickness = MapConfig.Boundary.WallThickness
	local segments = 32
	local segmentLength = 2 * math.pi * (config.Radius + thickness) / segments + 2
	for index = 1, segments do
		local angle = math.rad(index * 360 / segments)
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (config.Radius + thickness / 2) + Vector3.new(0, wallHeight / 2 - LOBBY_FLOOR_THICKNESS, 0)
		local look = CFrame.lookAt(position, Vector3.new(center.X, position.Y, center.Z))
		makeBoundaryWall(boundary, Vector3.new(segmentLength, wallHeight, thickness), look)
	end
end

-- Het plein met de Heartshard: een groot zwevend kristal dat langzaam draait.
local function buildPlaza(folder: Instance, center: Vector3, random: Random)
	local K = LobbyKit.Colors
	local plaza = Instance.new("Model")
	plaza.Name = "Plaza"
	plaza.Parent = folder
	LobbyKit.Disc(plaza, "OuterRing", center + Vector3.new(0, 0.06, 0), PLAZA_RADIUS + 3, 0.12, K.StoneDark, Enum.Material.Marble)
	LobbyKit.Disc(plaza, "PlazaRim", center + Vector3.new(0, 0.1, 0), PLAZA_RADIUS + 0.5, 0.16, K.Gold, Enum.Material.Neon, false)
	LobbyKit.Disc(plaza, "Plaza", center + Vector3.new(0, 0.12, 0), PLAZA_RADIUS, 0.2, K.Stone, Enum.Material.Marble)
	LobbyKit.RuneCircle(plaza, center + Vector3.new(0, 0.1, 0), 10, K.Cyan)

	-- Sokkel in drie treden.
	LobbyKit.Column(plaza, "HeartshardBase", center, 6, 0.8, K.StoneDark, Enum.Material.Marble)
	LobbyKit.Column(plaza, "HeartshardBase", center + Vector3.new(0, 0.8, 0), 4.6, 0.8, K.Stone, Enum.Material.Marble)
	LobbyKit.Column(plaza, "HeartshardTrim", center + Vector3.new(0, 1.55, 0), 4.8, 0.2, K.Gold, Enum.Material.Metal, false)
	local pool = LobbyKit.Column(plaza, "HeartshardPool", center + Vector3.new(0, 1.6, 0), 3.6, 0.15, K.Cyan, Enum.Material.Neon, false)
	pool.Transparency = 0.3

	-- De Heartshard: glazen omhulsel, lichtgevende kern en twee punten. Alle delen draaien
	-- om dezelfde as en zweven even hoog, dus ze bewegen samen als één kristal.
	local heartY = 12
	local shardFolder = Instance.new("Model")
	shardFolder.Name = "Heartshard"
	shardFolder.Parent = plaza
	local function heartPart(name: string, size: Vector3, offsetY: number, color: Color3, material: Enum.Material, tipRotation: boolean, transparency: number?)
		local rotation = if tipRotation then CFrame.Angles(math.rad(45), math.rad(45), 0) else CFrame.Angles(0, math.rad(45), 0)
		local part = LobbyKit.Part(shardFolder, name, size, CFrame.new(center + Vector3.new(0, heartY + offsetY, 0)) * rotation, color, material, false)
		part.Transparency = transparency or 0
		LobbyKit.Animate(part, { Spin = 18, Bob = 0.8, BobSpeed = 0.25 })
		return part
	end
	local core = heartPart("Core", Vector3.new(2.6, 8, 2.6), 0, K.Cyan, Enum.Material.Neon, false)
	heartPart("Shell", Vector3.new(4.4, 9, 4.4), 0, Color3.fromRGB(170, 235, 255), Enum.Material.Glass, false, 0.45)
	heartPart("TipTop", Vector3.new(3.1, 3.1, 3.1), 4.5, Color3.fromRGB(170, 235, 255), Enum.Material.Glass, true, 0.35)
	heartPart("TipBottom", Vector3.new(3.1, 3.1, 3.1), -4.5, Color3.fromRGB(170, 235, 255), Enum.Material.Glass, true, 0.35)
	LobbyKit.Light(core, K.Cyan, 32, 2)
	LobbyKit.Particles(core, K.Cyan, 12, 2.5, 0.4)
	shardFolder.PrimaryPart = core

	-- Scherven die rond de Heartshard cirkelen.
	for index = 1, 6 do
		local color = if index % 2 == 0 then K.Violet else K.Blue
		local shard = LobbyKit.Part(plaza, "OrbitShard", Vector3.new(0.9, 2, 0.9), CFrame.new(center + Vector3.new(7, heartY - 1 + (index % 3), 0)) * CFrame.Angles(0, math.rad(45), 0), color, Enum.Material.Neon, false)
		LobbyKit.Animate(shard, {
			Orbit = 7 + (index % 2) * 1.5,
			OrbitSpeed = if index % 2 == 0 then 22 else -16,
			OrbitCenter = center + Vector3.new(0, heartY - 1 + (index % 3), 0),
			Phase = index / 6,
			Spin = 90,
			Bob = 0.4,
			BobSpeed = 0.5,
		})
	end

	-- Kristalgroepjes en lantaarns rond het plein (niet op de paden).
	for index = 1, 4 do
		local angle = math.rad(45 + index * 90)
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (PLAZA_RADIUS - 3.5)
		LobbyKit.CrystalCluster(plaza, position, 1.1, { K.Violet, K.Cyan, K.Blue }, random)
	end
	for index = 1, 8 do
		local angle = math.rad(index * 45 + 22.5)
		LobbyKit.Lamp(plaza, center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (PLAZA_RADIUS + 1.5), if index % 2 == 0 then K.Cyan else K.Violet)
	end
end

-- Spawn, de welkomstpoort "PRISM HAVEN" en de wegwijzer.
local function buildSpawn(folder: Instance, center: Vector3, config): Vector3
	local K = LobbyKit.Colors
	local area = Instance.new("Model")
	area.Name = "SpawnArea"
	area.Parent = folder
	local spawnPosition = center + Vector3.new(0, 0, config.SpawnDistance)
	LobbyKit.Disc(area, "SpawnPlatform", spawnPosition + Vector3.new(0, 0.08, 0), 6.5, 0.16, K.StoneDark, Enum.Material.Marble)
	LobbyKit.RuneCircle(area, spawnPosition + Vector3.new(0, 0.1, 0), 6, K.Violet)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(spawnPosition + Vector3.new(0, 0.5, 0))
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = K.Stone
	spawn.Material = Enum.Material.Marble
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = folder
	for _, side in ipairs({ -1, 1 }) do
		LobbyKit.Pillar(area, spawnPosition + Vector3.new(side * 8, 0, 0), 6, K.Violet, true)
	end

	-- Welkomstpoort tussen de spawn en het plein, de tekst naar de spawn toe.
	local gatePosition = center + Vector3.new(0, 0, PLAZA_RADIUS + 10)
	local gateFrame = CFrame.lookAt(gatePosition, gatePosition + Vector3.new(0, 0, 1))
	LobbyKit.Arch(area, gateFrame, 9, 8, nil, K.Violet)
	LobbyKit.Sign(area, gateFrame * CFrame.new(0, 9.6, -1.3), 11, 2.6, "PRISM HAVEN", "Welkom, Guardian!", K.Gold)
	-- Ook vanaf het plein te lezen.
	LobbyKit.Sign(area, gateFrame * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 9.6, -1.3), 11, 2.6, "PRISM HAVEN", "Veel succes!", K.Gold)

	-- Wegwijzer naast het pad, net voor het plein.
	LobbyKit.Signpost(area, center + Vector3.new(6.5, 0, PLAZA_RADIUS + 5), {
		{ "Portalen", 90, K.Jade },
		{ "Kisten", 0, K.Cyan },
		{ "Team", 180, K.Jade },
		{ "Upgrades", -135, K.Violet },
		{ "Ranglijst", -45, K.Gold },
	})
	return spawnPosition
end

-- West: de Guardian-bibliotheek met de Teamzuil (opent "Jouw Guardians").
local function buildLibrary(folder: Instance, center: Vector3)
	local K = LobbyKit.Colors
	local area = Instance.new("Model")
	area.Name = "GuardianLibrary"
	area.Parent = folder
	local plazaCenter = center + Vector3.new(-36, 0, 0)
	LobbyKit.Disc(area, "LibraryPlaza", plazaCenter + Vector3.new(0, 0.1, 0), 12, 0.18, K.Stone, Enum.Material.Marble)
	LobbyKit.Disc(area, "LibraryRim", plazaCenter + Vector3.new(0, 0.08, 0), 12.5, 0.14, K.Jade, Enum.Material.Neon, false)

	-- De toren, deur naar het plein (oost).
	local towerBase = center + Vector3.new(-45, 0.1, 0)
	local tower = LobbyKit.Tower(area, towerBase, 7, 20, K.Jade, -90)
	tower.Name = "LibraryTower"
	local door = CFrame.new(towerBase) * CFrame.Angles(0, math.rad(-90), 0) * CFrame.new(0, 0, -7.4)
	LobbyKit.Sign(area, door * CFrame.new(0, 8.6, 0), 8, 1.8, "BIBLIOTHEEK", "Jouw Guardians en je team", K.Jade)
	-- Boeken die rond de toren zweven.
	local bookColors = { K.Violet, K.Cyan, K.Gold, K.Jade, K.Blue }
	for index, color in ipairs(bookColors) do
		local book = LobbyKit.Part(area, "FloatingBook", Vector3.new(1.4, 0.4, 1.9), CFrame.new(towerBase + Vector3.new(9, 15, 0)), color, Enum.Material.SmoothPlastic, false)
		LobbyKit.Animate(book, { Orbit = 9.5, OrbitSpeed = 14, OrbitCenter = towerBase + Vector3.new(0, 14 + index * 0.6, 0), Phase = index / #bookColors, Bob = 0.4, BobSpeed = 0.3 })
	end

	-- De Teamzuil (bestaand): de prompt met Kiosk = "Team" opent "Jouw Guardians".
	local kioskCenter = center + Vector3.new(-27, 0, 0)
	local kiosk = Instance.new("Model")
	kiosk.Name = "TeamKiosk"
	kiosk.Parent = area
	LobbyKit.RuneCircle(kiosk, kioskCenter + Vector3.new(0, 0.12, 0), 3.4, K.Jade)
	local pillar = LobbyKit.Part(kiosk, "Pillar", Vector3.new(2.6, 4, 2.6), CFrame.new(kioskCenter + Vector3.new(0, 2.2, 0)), K.Stone, Enum.Material.Marble)
	LobbyKit.Part(kiosk, "PillarTrim", Vector3.new(2.8, 0.3, 2.8), CFrame.new(kioskCenter + Vector3.new(0, 4.25, 0)), K.Gold, Enum.Material.Metal, false)
	local crystal = LobbyKit.Part(kiosk, "Crystal", Vector3.new(1.6, 3.2, 1.6), CFrame.new(kioskCenter + Vector3.new(0, 6.4, 0)) * CFrame.Angles(0, math.rad(45), 0), K.Jade, Enum.Material.Neon, false)
	LobbyKit.Light(crystal, K.Jade, 12, 2)
	LobbyKit.Animate(crystal, { Spin = 45, Bob = 0.3, BobSpeed = 0.5 })
	addLabel(crystal, "Teamzuil", 3, 220, K.Jade)
	local prompt = addPrompt(pillar, "Team kiezen", "Teamzuil")
	prompt:SetAttribute("Kiosk", "Team")

	-- Beelden van Guardians langs het plein (als de modellen er zijn).
	local statues = { { "Vesper", -33, -9 }, { "Sylvaran", -33, 9 }, { "Seraphine", -41, -10.5 }, { "Ignar", -41, 10.5 } }
	for _, entry in ipairs(statues) do
		-- Alleen een echt model als beeld (geen placeholder); anders alleen de sokkel.
		local template = if GuardianModels.HasModel(entry[1]) then GuardianModels.GetTemplate(entry[1]) else nil
		local base = center + Vector3.new(entry[2], 0.1, entry[3])
		LobbyKit.Statue(area, base, center + Vector3.new(entry[2], 0, 0), template, K.Jade)
	end
end

-- Oost: de Kristalwerkplaats met de kisten (bestaand: prompt met BoxId opent de winkel).
local function buildWorkshop(folder: Instance, center: Vector3)
	local K = LobbyKit.Colors
	local area = Instance.new("Model")
	area.Name = "CrystalWorkshop"
	area.Parent = folder
	local plazaCenter = center + Vector3.new(33, 0, 0)
	LobbyKit.Disc(area, "WorkshopPlaza", plazaCenter + Vector3.new(0, 0.1, 0), 12, 0.18, K.Stone, Enum.Material.Marble)
	LobbyKit.Disc(area, "WorkshopRim", plazaCenter + Vector3.new(0, 0.08, 0), 12.5, 0.14, K.Cyan, Enum.Material.Neon, false)

	-- De hal, open kant naar het plein.
	local hallPosition = center + Vector3.new(43, 0, 0)
	local hallFrame = CFrame.lookAt(hallPosition, Vector3.new(center.X, hallPosition.Y, center.Z))
	local hall = LobbyKit.Hall(area, hallFrame, 22, 9, 10, K.Cyan)
	hall.Name = "WorkshopHall"
	LobbyKit.Sign(area, hallFrame * CFrame.new(0, 12.4, -6.2), 12, 2.2, "KRISTALWERKPLAATS", "Open kisten, vind Guardians", K.Cyan)

	-- De kisten (bestaand systeem): een kist per ShopConfig-kist op een sokkel.
	local count = #ShopConfig.BoxOrder
	for index, boxId in ipairs(ShopConfig.BoxOrder) do
		local box = ShopConfig.Boxes[boxId]
		local offsetZ = (index - (count + 1) / 2) * 7
		local base = center + Vector3.new(31, 0, offsetZ)
		local look = CFrame.lookAt(base, base - Vector3.new(1, 0, 0)) -- kijkt naar het midden van de lobby
		local chest = Instance.new("Model")
		chest.Name = "ShopChest_" .. boxId
		chest.Parent = area
		LobbyKit.RuneCircle(chest, base + Vector3.new(0, 0.12, 0), 2.8, box.Color)
		LobbyKit.Part(chest, "Pedestal", Vector3.new(4, 1.6, 4), look * CFrame.new(0, 1.1, 0), K.Stone, Enum.Material.Marble)
		LobbyKit.Part(chest, "PedestalTrim", Vector3.new(4.2, 0.25, 4.2), look * CFrame.new(0, 1.95, 0), K.Gold, Enum.Material.Metal, false)
		local body = LobbyKit.Part(chest, "Body", Vector3.new(3, 1.8, 2.2), look * CFrame.new(0, 2.95, 0), Color3.fromRGB(120, 80, 50), Enum.Material.Wood)
		LobbyKit.Part(chest, "Lid", Vector3.new(3.2, 0.7, 2.4), look * CFrame.new(0, 4.2, 0), box.Color, Enum.Material.Glass, false)
		LobbyKit.Part(chest, "Band", Vector3.new(0.4, 2.6, 2.5), look * CFrame.new(0, 3.25, 0), K.Gold, Enum.Material.Metal, false)
		local glow = LobbyKit.Part(chest, "Glow", Vector3.new(1.2, 1.2, 1.2), look * CFrame.new(0, 5.6, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), box.Color, Enum.Material.Neon, false)
		LobbyKit.Light(glow, box.Color, 12, 2)
		LobbyKit.Animate(glow, { Spin = 60, Bob = 0.25, BobSpeed = 0.6 })
		local priceText = if box.CoinPrice then string.format("%d Coins", box.CoinPrice) else string.format("%d Robux", box.RobuxPrice or 0)
		addLabel(glow, box.DisplayName .. "\n" .. priceText, 2.6, 200, box.Color)
		local prompt = addPrompt(body, "Bekijken", box.DisplayName)
		prompt:SetAttribute("BoxId", boxId)
	end

	-- Twee summon-machines: energieringen rond een zwevend kristal. Ook deze openen de winkel.
	for _, side in ipairs({ -1, 1 }) do
		local base = center + Vector3.new(34, 0, side * 9.5)
		local machine = Instance.new("Model")
		machine.Name = "SummonMachine"
		machine.Parent = area
		LobbyKit.Column(machine, "Base", base, 2.6, 1, K.StoneDark, Enum.Material.Marble)
		LobbyKit.Column(machine, "BaseTrim", base + Vector3.new(0, 1, 0), 2.7, 0.25, K.Gold, Enum.Material.Metal)
		local plate = LobbyKit.Column(machine, "Plate", base + Vector3.new(0, 1.25, 0), 2, 0.12, K.Violet, Enum.Material.Neon, false)
		plate.Transparency = 0.2
		local ringColors = { K.Cyan, K.Violet, K.Blue }
		for ring = 1, 3 do
			local disc = LobbyKit.Part(machine, "EnergyRing", Vector3.new(0.12, 4.4 - ring * 0.5, 4.4 - ring * 0.5), CFrame.new(base + Vector3.new(0, 4, 0)) * CFrame.Angles(0, math.rad(ring * 60), 0), ringColors[ring], Enum.Material.Neon, false)
			disc.Shape = Enum.PartType.Cylinder
			disc.Transparency = 0.7
			LobbyKit.Animate(disc, { Spin = 40 + ring * 25 })
		end
		local gem = LobbyKit.Part(machine, "Gem", Vector3.new(1.2, 2.2, 1.2), CFrame.new(base + Vector3.new(0, 4, 0)) * CFrame.Angles(0, math.rad(45), 0), K.White, Enum.Material.Neon, false)
		LobbyKit.Light(gem, K.Violet, 14, 2)
		LobbyKit.Particles(gem, K.Violet, 6, 1.5, 0.3)
		LobbyKit.Animate(gem, { Spin = 120, Bob = 0.4, BobSpeed = 0.6 })
		local prompt = addPrompt(plate, "Kisten bekijken", "Summon-machine")
		prompt:SetAttribute("BoxId", ShopConfig.BoxOrder[1])
	end
end

-- Noord: de portalen. De Verdant Gate in het midden, werelden op slot ernaast.
-- Voor ieder portaal ligt een tegel; de MatchService regelt aftellen en teleporteren.
local function buildPortals(folder: Instance, center: Vector3, config)
	local K = LobbyKit.Colors
	local area = Instance.new("Model")
	area.Name = "PortalArea"
	area.Parent = folder
	table.clear(queuePads)

	-- Open werelden in het midden, de rest eromheen (links, rechts, links, ...).
	local order = {}
	for _, worldId in ipairs(MapConfig.WorldOrder) do
		if MapConfig.Worlds[worldId].Unlocked then
			table.insert(order, worldId)
		end
	end
	for _, worldId in ipairs(MapConfig.WorldOrder) do
		if not MapConfig.Worlds[worldId].Unlocked then
			table.insert(order, worldId)
		end
	end
	local slots = { { -90, 0 }, { -116, 1.5 }, { -64, 1.5 }, { -142, 3 }, { -38, 3 } } -- { hoek, minder ver }

	for index, worldId in ipairs(order) do
		local world = MapConfig.Worlds[worldId]
		local slot = slots[index] or { -90 + (index - 3) * 26, 3 }
		local angle = math.rad(slot[1])
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local distance = config.PortalDistance - slot[2]
		local position = center + direction * distance
		local look = CFrame.lookAt(position, Vector3.new(center.X, position.Y, center.Z))
		local big = world.Unlocked

		local portal = Instance.new("Model")
		portal.Name = "Portal_" .. worldId
		portal.Parent = area
		local glowColor = if big then world.Color else Color3.fromRGB(120, 115, 140)
		local _, field = LobbyKit.Arch(portal, look, if big then 9 else 6, if big then 11 else 8, glowColor, world.Color)
		if field then
			field.Name = "Glow"
			field.Transparency = if big then 0.3 else 0.75
			if big then
				LobbyKit.Particles(field, world.Color, 16, 1.5, 0.45)
				LobbyKit.Light(field, world.Color, 20, 2)
			end
			-- Naam boven het portaal.
			local nameGui = Instance.new("BillboardGui")
			nameGui.Size = UDim2.fromOffset(if big then 280 else 200, if big then 50 else 36)
			nameGui.StudsOffset = Vector3.new(0, if big then 11 else 8, 0)
			nameGui.MaxDistance = 90
			nameGui.Adornee = field
			nameGui.Parent = field
			local nameLabel = Instance.new("TextLabel")
			nameLabel.Size = UDim2.fromScale(1, 1)
			nameLabel.BackgroundTransparency = 1
			nameLabel.Font = Enum.Font.FredokaOne
			nameLabel.TextScaled = true
			nameLabel.TextColor3 = if big then world.Color else Color3.fromRGB(220, 220, 230)
			nameLabel.TextStrokeTransparency = 0
			nameLabel.Text = if big then string.upper(world.DisplayName) else world.DisplayName .. "\nBinnenkort"
			nameLabel.Parent = nameGui
		end

		-- De tegel: hier ga je op staan om deze wereld te kiezen.
		local padCenter = center + direction * (distance - config.PadDistance)
		local padColor = if big then world.Color else Color3.fromRGB(110, 110, 115)
		local pad = LobbyKit.Part(folder, "QueuePad_" .. worldId, Vector3.new(config.PadSize, 0.4, config.PadSize), CFrame.lookAt(padCenter + Vector3.new(0, 0.2, 0), Vector3.new(center.X, center.Y + 0.2, center.Z)), padColor, Enum.Material.Neon)
		pad.Transparency = if big then 0.15 else 0.5
		LobbyKit.Part(area, "PadBorder", Vector3.new(config.PadSize + 1, 0.3, config.PadSize + 1), pad.CFrame * CFrame.new(0, -0.08, 0), K.Stone, Enum.Material.Marble)
		if big then
			LobbyKit.RuneCircle(area, padCenter, config.PadSize * 0.75 + 1, world.Color)
			-- Twee zuilen met kristal naast de Verdant Gate.
			for _, side in ipairs({ -1, 1 }) do
				LobbyKit.Pillar(area, (look * CFrame.new(side * 9.5, 0, 1)).Position, 8, world.Color, true)
			end
		end
		LobbyKit.GlowPath(area, center + direction * (PLAZA_RADIUS + 0.5), padCenter - direction * (config.PadSize / 2 + 0.5), if big then 6 else 3.5, center.Y + 0.1, world.Color)

		local padGui = Instance.new("BillboardGui")
		padGui.Size = UDim2.fromOffset(240, 60)
		padGui.StudsOffset = Vector3.new(0, 3.5, 0)
		padGui.MaxDistance = 60
		padGui.Adornee = pad
		padGui.Parent = pad
		local padLabel = Instance.new("TextLabel")
		padLabel.Size = UDim2.fromScale(1, 1)
		padLabel.BackgroundTransparency = 1
		padLabel.Font = Enum.Font.GothamBold
		padLabel.TextScaled = true
		padLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		padLabel.TextStrokeTransparency = 0.3
		padLabel.Text = if big then "Stap op de tegel" else "Binnenkort"
		padLabel.Parent = padGui

		table.insert(queuePads, { WorldId = worldId, Part = pad, Label = padLabel })
	end
end

-- Zuidwest: de Upgrade-schrijn. De prompt (Kiosk = "Upgrade") opent "Jouw Guardians" bij
-- het level-vak; er is geen tweede upgrade-systeem.
local function buildShrine(folder: Instance, center: Vector3)
	local K = LobbyKit.Colors
	local area = Instance.new("Model")
	area.Name = "UpgradeShrine"
	area.Parent = folder
	local angle = math.rad(135)
	local shrineCenter = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 34
	LobbyKit.Column(area, "Platform", shrineCenter, 7.5, 0.6, K.StoneDark, Enum.Material.Marble)
	LobbyKit.Column(area, "PlatformTop", shrineCenter + Vector3.new(0, 0.6, 0), 6.8, 0.3, K.Stone, Enum.Material.Marble)
	LobbyKit.RuneCircle(area, shrineCenter + Vector3.new(0, 0.82, 0), 4.5, K.Violet)
	for index = 1, 6 do
		local a = math.rad(index * 60 + 30)
		LobbyKit.Pillar(area, shrineCenter + Vector3.new(math.cos(a) * 6, 0.9, math.sin(a) * 6), 7, if index % 2 == 0 then K.Violet else K.Cyan, true)
	end
	local altarCFrame = CFrame.lookAt(shrineCenter, Vector3.new(center.X, shrineCenter.Y, center.Z))
	local altar = LobbyKit.Part(area, "Altar", Vector3.new(3.4, 2.4, 2.6), altarCFrame * CFrame.new(0, 2.1, 0), K.Stone, Enum.Material.Marble)
	LobbyKit.Part(area, "AltarTop", Vector3.new(3.8, 0.4, 3), altarCFrame * CFrame.new(0, 3.5, 0), K.Gold, Enum.Material.Metal)
	local gem = LobbyKit.Part(area, "UpgradeGem", Vector3.new(1.6, 2.8, 1.6), altarCFrame * CFrame.new(0, 6, 0) * CFrame.Angles(0, math.rad(45), 0), K.Violet, Enum.Material.Neon, false)
	LobbyKit.Light(gem, K.Violet, 18, 2)
	LobbyKit.Particles(gem, K.Violet, 8, 1.2, 0.35)
	LobbyKit.Animate(gem, { Spin = 70, Bob = 0.5, BobSpeed = 0.4 })
	addLabel(gem, "Upgrade-schrijn", 3, 240, K.Violet)
	local prompt = addPrompt(altar, "Guardians upgraden", "Upgrade-schrijn")
	prompt:SetAttribute("Kiosk", "Upgrade")
	LobbyKit.GlowPath(folder, center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (PLAZA_RADIUS + 0.5), shrineCenter - Vector3.new(math.cos(angle), 0, math.sin(angle)) * 7.6, 3.5, center.Y + 0.1, K.Violet)
end

-- Zuidoost: drie ranglijsten. De LeaderboardService vult de tekst (GetLeaderboards).
local function buildLeaderboards(folder: Instance, center: Vector3)
	local K = LobbyKit.Colors
	local area = Instance.new("Model")
	area.Name = "LeaderboardArea"
	area.Parent = folder
	local angle = math.rad(50)
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local areaCenter = center + direction * 33
	LobbyKit.Disc(area, "BoardPlaza", areaCenter + Vector3.new(0, 0.1, 0), 10, 0.18, K.Stone, Enum.Material.Marble)
	LobbyKit.Disc(area, "BoardRim", areaCenter + Vector3.new(0, 0.08, 0), 10.5, 0.14, K.Gold, Enum.Material.Neon, false)
	LobbyKit.GlowPath(folder, center + direction * (PLAZA_RADIUS + 0.5), areaCenter - direction * 10, 3.5, center.Y + 0.1, K.Gold)

	table.clear(leaderboards)
	local boards = {
		{ Stat = "Victories", Title = "Meeste overwinningen", Color = K.Gold, Angle = 50 },
		{ Stat = "HighestWave", Title = "Hoogste wave", Color = K.Cyan, Angle = 30 },
		{ Stat = "Guardians", Title = "Meeste Guardians", Color = K.Violet, Angle = 70 },
	}
	for _, info in ipairs(boards) do
		local a = math.rad(info.Angle)
		local position = center + Vector3.new(math.cos(a), 0, math.sin(a)) * 39 + Vector3.new(0, 7.5, 0)
		local frame = CFrame.lookAt(position, Vector3.new(center.X, position.Y, center.Z))
		local model, title, rows = LobbyKit.Board(area, frame, info.Title, info.Color, 10)
		model.Name = "Leaderboard_" .. info.Stat
		for index, row in ipairs(rows) do
			row.Text = string.format("%d.  -", index)
		end
		if info.Stat == "Victories" then
			-- Op het middelste bord: je eigen scores bekijken (Kiosk = "Scores").
			local prompt = addPrompt(model.PrimaryPart :: BasePart, "Mijn scores", "Ranglijst")
			prompt.MaxActivationDistance = 14
			prompt:SetAttribute("Kiosk", "Scores")
		end
		table.insert(leaderboards, { Stat = info.Stat, Title = title, Rows = rows })
	end
end

-- Bomen, struiken en zwevende eilandjes rond Prism Haven.
local function buildDecorations(folder: Instance, center: Vector3, config, random: Random, spawnPosition: Vector3)
	local K = LobbyKit.Colors
	local decor = Instance.new("Folder")
	decor.Name = "Decorations"
	decor.Parent = folder
	local gold = K.Gold

	-- Lanternroot-bomen in de open stukken langs de rand.
	for _, degrees in ipairs({ 12, 168, 72, 108, -14, -166 }) do
		local angle = math.rad(degrees + random:NextNumber(-3, 3))
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(config.Radius - 8, config.Radius - 5)
		buildTree(decor, position, random, gold, center.Y)
	end
	-- Kristalgroepjes langs de rand.
	for _, degrees in ipairs({ 30, 60, 120, 150, 85, 95, -170, -10 }) do
		local angle = math.rad(degrees + random:NextNumber(-4, 4))
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(config.Radius - 4, config.Radius - 2)
		LobbyKit.CrystalCluster(decor, position, random:NextNumber(0.9, 1.4), { K.Violet, K.Cyan, K.Blue }, random)
	end
	-- Struikjes met bloemen.
	local flowerColors = { Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 160, 200), Color3.fromRGB(190, 160, 255) }
	for _ = 1, 16 do
		local angle = math.rad(random:NextNumber(20, 160))
		if math.abs(angle - math.rad(90)) < math.rad(14) then
			angle += math.rad(28)
		end
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(config.Radius - 12, config.Radius - 3)
		local toSpawn = position - spawnPosition
		if Vector3.new(toSpawn.X, 0, toSpawn.Z).Magnitude > 8 then
			local bushSize = random:NextNumber(1.6, 2.8)
			local bush = LobbyKit.Part(decor, "Bush", Vector3.new(bushSize, bushSize * 0.7, bushSize), CFrame.new(position + Vector3.new(0, bushSize * 0.25, 0)), Color3.fromRGB(70, random:NextInteger(140, 170), 85), Enum.Material.Grass, false)
			bush.Shape = Enum.PartType.Ball
			local flower = LobbyKit.Part(decor, "Flower", Vector3.new(0.5, 0.5, 0.5), CFrame.new(position + Vector3.new(0, bushSize * 0.55, 0)), flowerColors[random:NextInteger(1, #flowerColors)], Enum.Material.Neon, false)
			flower.Shape = Enum.PartType.Ball
		end
	end

	-- Zwevende kristallen en eilandjes rond het eiland.
	for index = 1, 14 do
		local angle = math.rad(index * (360 / 14) + random:NextNumber(-8, 8))
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(config.Radius + 8, config.Radius + 22) + Vector3.new(0, random:NextNumber(-6, 18), 0)
		local color = if index % 3 == 0 then K.Cyan elseif index % 3 == 1 then K.Violet else K.Blue
		local crystal = LobbyKit.Part(decor, "FloatingCrystal", Vector3.new(1.4, random:NextNumber(3, 6), 1.4), CFrame.new(position) * CFrame.Angles(math.rad(random:NextNumber(-25, 25)), angle, math.rad(random:NextNumber(-25, 25))), color, Enum.Material.Neon, false)
		LobbyKit.Animate(crystal, { Bob = random:NextNumber(0.6, 1.4), BobSpeed = random:NextNumber(0.15, 0.3), Phase = random:NextNumber(0, 1) })
	end
	for index = 1, 6 do
		local angle = math.rad(index * 60 + 20)
		local size = random:NextNumber(4, 7)
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(config.Radius + 22, config.Radius + 40) + Vector3.new(0, random:NextNumber(-14, 10), 0)
		local color = if index % 2 == 0 then K.Cyan else K.Violet
		LobbyKit.FloatingPlatform(decor, position, size, color, random)
		if index % 2 == 1 then
			buildTree(decor, position, random, gold, position.Y + 0.4)
		end
	end
end

-- Bouwt Prism Haven, de lobby. Eén keer aanroepen bij het opstarten.
-- Voor iedere wereld staat er een tegel voor het portaal. De MatchService kijkt wie
-- erop staat en start na een aftelling het potje (zie GetQueuePads en SetPadText).
function MapService.BuildLobby()
	if lobbyFolder then
		return
	end
	setupLighting()

	local config = MapConfig.Lobby
	local center = config.Position
	local random = Random.new(7)
	local K = LobbyKit.Colors

	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	folder.Parent = Workspace
	lobbyFolder = folder

	buildIsland(folder, center, config, random)
	buildPlaza(folder, center, random)
	local spawnPosition = buildSpawn(folder, center, config)
	lobbySpawnPosition = spawnPosition + Vector3.new(0, 4, 0)

	-- Paden van het plein naar spawn, bibliotheek en werkplaats (portalen, schrijn en
	-- ranglijsten maken hun eigen pad).
	local paths = Instance.new("Folder")
	paths.Name = "Paths"
	paths.Parent = folder
	LobbyKit.GlowPath(paths, center + Vector3.new(0, 0, PLAZA_RADIUS + 0.5), spawnPosition - Vector3.new(0, 0, 6.5), 6, center.Y + 0.1, K.Violet)
	LobbyKit.GlowPath(paths, center + Vector3.new(-(PLAZA_RADIUS + 0.5), 0, 0), center + Vector3.new(-24, 0, 0), 5, center.Y + 0.1, K.Jade)
	LobbyKit.GlowPath(paths, center + Vector3.new(PLAZA_RADIUS + 0.5, 0, 0), center + Vector3.new(21, 0, 0), 5, center.Y + 0.1, K.Cyan)

	buildLibrary(folder, center)
	buildWorkshop(folder, center)
	buildPortals(folder, center, config)
	buildShrine(folder, center)
	buildLeaderboards(folder, center)
	buildDecorations(folder, center, config, random, spawnPosition)

	local partCount = 0
	for _, descendant in ipairs(folder:GetDescendants()) do
		if descendant:IsA("BasePart") then
			partCount += 1
		end
	end
	print(LOG_PREFIX, string.format("Lobby Prism Haven gebouwd (%d onderdelen)", partCount))
end

-- De drie ranglijstborden: { Stat, Title (TextLabel), Rows ({ TextLabel }) }. Voor de LeaderboardService.
function MapService.GetLeaderboards()
	return leaderboards
end

-- De tegels in de lobby: { WorldId, Part } per wereld. Voor de MatchService.
function MapService.GetQueuePads()
	local list = {}
	for _, pad in ipairs(queuePads) do
		table.insert(list, { WorldId = pad.WorldId, Part = pad.Part })
	end
	return list
end

-- Zet de tekst boven een tegel (bijvoorbeeld "Start over 3 s").
function MapService.SetPadText(worldId: string, text: string)
	for _, pad in ipairs(queuePads) do
		if pad.WorldId == worldId then
			pad.Label.Text = text
		end
	end
end

-- Ligt een punt binnen het speelveld? location: "Lobby" of "Arena".
-- Buiten de rand (met OutsideMargin speling) of te ver onder de grond = false.
-- Is er (nog) geen arena gebouwd, dan telt alles in de arena als binnen.
function MapService.IsInBounds(location: string, position: Vector3): boolean
	local settings = MapConfig.Boundary
	if location == "Lobby" then
		local config = MapConfig.Lobby
		local dx, dz = position.X - config.Position.X, position.Z - config.Position.Z
		if math.sqrt(dx * dx + dz * dz) > config.Radius + settings.OutsideMargin then
			return false
		end
		return position.Y > config.Position.Y - LOBBY_FLOOR_THICKNESS - settings.FallDistance
	end
	local map = currentMapId and MapConfig.Maps[currentMapId]
	if not map then
		return true
	end
	local half = map.Size / 2 + settings.OutsideMargin
	if math.abs(position.X - map.Center.X) > half or math.abs(position.Z - map.Center.Z) > half then
		return false
	end
	return position.Y > map.GroundHeight - settings.FallDistance
end

-- Waar een speler neerkomt in de lobby en in de arena.
function MapService.GetLobbySpawn(): Vector3
	return lobbySpawnPosition or (MapConfig.Lobby.Position + Vector3.new(0, 4, 0))
end

function MapService.GetArenaSpawn(): Vector3?
	return arenaSpawnPosition
end

function MapService.GetCurrentMapId(): string?
	return currentMapId
end

return MapService
