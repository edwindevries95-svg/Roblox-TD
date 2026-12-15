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

	Lobby (BuildLobby): een zwevend eiland met gras, paden, bomen en lantaarns, de
	Heartshard in het midden en een portaal per wereld. Voor ieder portaal ligt een
	tegel. Wie erop staat, regelt de MatchService (aftelling en dan naar de arena).
	Een wereld op slot heeft een grijze tegel met "Binnenkort".
	Aan de oostkant (+X) staat de Kistenhoek: een kist per ShopConfig-kist op een sokkel.
	Aan de westkant (-X) staat de Teamzuil. Beide hebben een ProximityPrompt (toets E);
	de client opent dan het scherm (ShopController / LoadoutController).
	Attributen op de prompt: BoxId (kist) of Kiosk = "Team".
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
local PathMath = require(ModulesFolder:WaitForChild("Util"):WaitForChild("PathMath"))

local LOG_PREFIX = "[MapService]"
local GROUND_DEPTH = 8 -- dikte van de terrain-laag
local LOBBY_FLOOR_THICKNESS = 4

local MapService = {}

local currentMapId: string? = nil
local mapFolder: Folder? = nil
local lobbyFolder: Folder? = nil
local lobbySpawnPosition: Vector3? = nil
local queuePads: { { WorldId: string, Part: BasePart, Label: TextLabel } } = {}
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

-- Een rechte strook (pad of rand) tussen twee punten op de vloer.
local function makeStrip(parent: Instance, name: string, from: Vector3, to: Vector3, width: number, y: number, color: Color3, material: Enum.Material)
	local a = Vector3.new(from.X, y, from.Z)
	local b = Vector3.new(to.X, y, to.Z)
	local length = (b - a).Magnitude
	if length < 0.1 then
		return
	end
	makePart(parent, name, Vector3.new(width, 0.2, length), CFrame.lookAt((a + b) / 2, b), color, material)
end

-- Bouwt Prism Haven, de lobby. Eén keer aanroepen bij het opstarten.
-- Voor iedere wereld staat er een tegel voor het portaal. De MatchService kijkt wie
-- erop staat en start na een aftelling het potje (zie GetQueuePads en SetPadText).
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

-- Kistenhoek: een rond plein met een kist per soort (ShopConfig.BoxOrder).
local function buildShopArea(folder: Instance, center: Vector3, floorY: number, stone: Color3, gold: Color3)
	local areaCenter = center + Vector3.new(25, 0, 0)
	local area = Instance.new("Model")
	area.Name = "ShopArea"
	area.Parent = folder
	local plaza = makePart(area, "Plaza", Vector3.new(0.4, 16, 16), CFrame.new(areaCenter.X, floorY + 0.15, areaCenter.Z) * CFrame.Angles(0, 0, math.rad(90)), stone, Enum.Material.Marble)
	plaza.Shape = Enum.PartType.Cylinder
	local rim = makePart(area, "PlazaRim", Vector3.new(0.3, 17, 17), CFrame.new(areaCenter.X, floorY + 0.05, areaCenter.Z) * CFrame.Angles(0, 0, math.rad(90)), gold, Enum.Material.Neon, false)
	rim.Shape = Enum.PartType.Cylinder
	makeStrip(folder, "Path", center + Vector3.new(12.5, 0, 0), areaCenter - Vector3.new(8, 0, 0), 4, floorY + 0.1, stone, Enum.Material.Marble)

	local sign = makePart(area, "Sign", Vector3.new(0.6, 0.6, 0.6), CFrame.new(areaCenter + Vector3.new(4, 9, 0)), gold, Enum.Material.Neon, false)
	sign.Transparency = 1
	sign.CanCollide = false
	addLabel(sign, "Kistenhoek", 0, 260, gold)

	local count = #ShopConfig.BoxOrder
	for index, boxId in ipairs(ShopConfig.BoxOrder) do
		local box = ShopConfig.Boxes[boxId]
		local offsetZ = (index - (count + 1) / 2) * 7
		local base = areaCenter + Vector3.new(1, 0, offsetZ)
		local look = CFrame.lookAt(base, base - Vector3.new(1, 0, 0)) -- kijkt naar het midden van de lobby
		local chest = Instance.new("Model")
		chest.Name = "ShopChest_" .. boxId
		chest.Parent = area
		makePart(chest, "Pedestal", Vector3.new(4, 1.6, 4), look * CFrame.new(0, floorY - base.Y + 1.1, 0), stone, Enum.Material.Marble)
		local body = makePart(chest, "Body", Vector3.new(3, 1.8, 2.2), look * CFrame.new(0, floorY - base.Y + 2.8, 0), Color3.fromRGB(120, 80, 50), Enum.Material.Wood)
		makePart(chest, "Lid", Vector3.new(3.2, 0.7, 2.4), look * CFrame.new(0, floorY - base.Y + 4.05, 0), box.Color, Enum.Material.Glass)
		makePart(chest, "Band", Vector3.new(0.4, 2.6, 2.5), look * CFrame.new(0, floorY - base.Y + 3.1, 0), gold, Enum.Material.Metal)
		local glow = makePart(chest, "Glow", Vector3.new(1.2, 1.2, 1.2), look * CFrame.new(0, floorY - base.Y + 5.4, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), box.Color, Enum.Material.Neon, false)
		glow.CanCollide = false
		local light = Instance.new("PointLight")
		light.Color = box.Color
		light.Range = 12
		light.Brightness = 2
		light.Parent = glow
		local priceText = if box.CoinPrice then string.format("%d Coins", box.CoinPrice) else string.format("%d Robux", box.RobuxPrice or 0)
		addLabel(glow, box.DisplayName .. "\n" .. priceText, 2.6, 200, box.Color)
		local prompt = addPrompt(body, "Bekijken", box.DisplayName)
		prompt:SetAttribute("BoxId", boxId)
	end
end

-- Teamzuil: hier stel je je team samen (kan ook met de knop "Team" in beeld).
local function buildTeamKiosk(folder: Instance, center: Vector3, floorY: number, stone: Color3, jade: Color3)
	local kioskCenter = center + Vector3.new(-24, 0, 0)
	local kiosk = Instance.new("Model")
	kiosk.Name = "TeamKiosk"
	kiosk.Parent = folder
	local plaza = makePart(kiosk, "Plaza", Vector3.new(0.4, 11, 11), CFrame.new(kioskCenter.X, floorY + 0.15, kioskCenter.Z) * CFrame.Angles(0, 0, math.rad(90)), stone, Enum.Material.Marble)
	plaza.Shape = Enum.PartType.Cylinder
	makeStrip(folder, "Path", center - Vector3.new(12.5, 0, 0), kioskCenter + Vector3.new(5.5, 0, 0), 4, floorY + 0.1, stone, Enum.Material.Marble)
	local pillar = makePart(kiosk, "Pillar", Vector3.new(2.4, 4, 2.4), CFrame.new(kioskCenter.X, floorY + 2.2, kioskCenter.Z), stone, Enum.Material.Marble)
	local crystal = makePart(kiosk, "Crystal", Vector3.new(1.6, 3.2, 1.6), CFrame.new(kioskCenter.X, floorY + 6, kioskCenter.Z) * CFrame.Angles(0, math.rad(45), 0), jade, Enum.Material.Neon, false)
	crystal.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = jade
	light.Range = 12
	light.Brightness = 2
	light.Parent = crystal
	addLabel(crystal, "Teamzuil", 3, 220, jade)
	local prompt = addPrompt(pillar, "Team kiezen", "Teamzuil")
	prompt:SetAttribute("Kiosk", "Team")
end

function MapService.BuildLobby()
	if lobbyFolder then
		return
	end
	setupLighting()

	local config = MapConfig.Lobby
	local center = config.Position
	local floorY = center.Y
	local random = Random.new(7)
	local jade = Color3.fromRGB(80, 220, 150)
	local gold = Color3.fromRGB(255, 205, 90)
	local stone = Color3.fromRGB(238, 232, 218)

	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	folder.Parent = Workspace
	lobbyFolder = folder

	-- Het eiland: gras op een rotsblok, met een jade gloed aan de rand.
	local floor = makePart(folder, "Floor", Vector3.new(LOBBY_FLOOR_THICKNESS, config.Radius * 2, config.Radius * 2), CFrame.new(center - Vector3.new(0, LOBBY_FLOOR_THICKNESS / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(96, 168, 98), Enum.Material.Grass)
	floor.Shape = Enum.PartType.Cylinder
	local rim = makePart(folder, "Rim", Vector3.new(1, config.Radius * 2 + 2, config.Radius * 2 + 2), CFrame.new(center - Vector3.new(0, LOBBY_FLOOR_THICKNESS + 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), jade, Enum.Material.Neon)
	rim.Shape = Enum.PartType.Cylinder
	local underside = makePart(folder, "Underside", Vector3.new(config.Radius * 1.5, config.Radius * 1.1, config.Radius * 1.5), CFrame.new(center - Vector3.new(0, LOBBY_FLOOR_THICKNESS + config.Radius * 0.42, 0)), Color3.fromRGB(110, 100, 92), Enum.Material.Rock)
	underside.Shape = Enum.PartType.Ball
	-- Hangende kristallen onder het eiland.
	for index = 1, 7 do
		local angle = math.rad(index * 51)
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(8, config.Radius * 0.55)
		local length = random:NextNumber(5, 10)
		makePart(folder, "UnderCrystal", Vector3.new(1.6, length, 1.6), CFrame.new(center + offset - Vector3.new(0, LOBBY_FLOOR_THICKNESS + config.Radius * 0.55 + length / 2, 0)) * CFrame.Angles(0, angle, math.rad(random:NextNumber(-10, 10))), jade, Enum.Material.Neon, false)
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

	-- Plein van wit steen met een gouden rand rond de Heartshard.
	local plaza = makePart(folder, "Plaza", Vector3.new(0.2, 26, 26), CFrame.new(center + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), stone, Enum.Material.Marble)
	plaza.Shape = Enum.PartType.Cylinder
	local plazaRim = makePart(folder, "PlazaRim", Vector3.new(0.16, 27, 27), CFrame.new(center + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)), gold, Enum.Material.Neon, false)
	plazaRim.Shape = Enum.PartType.Cylinder

	-- De Heartshard in het midden: een gebroken kristal dat licht geeft (GDD hoofdstuk 15).
	makePart(folder, "HeartshardBase", Vector3.new(8, 1.5, 8), CFrame.new(center + Vector3.new(0, 0.75, 0)), Color3.fromRGB(220, 200, 140), Enum.Material.Marble)
	local heartshard = makePart(folder, "Heartshard", Vector3.new(3.5, 9, 3.5), CFrame.new(center + Vector3.new(0, 7, 0)) * CFrame.Angles(0, math.rad(45), math.rad(6)), Color3.fromRGB(140, 230, 255), Enum.Material.Neon)
	for index = 1, 5 do
		local angle = math.rad(index * 72)
		local offset = Vector3.new(math.cos(angle) * 3.5, 0, math.sin(angle) * 3.5)
		makePart(folder, "HeartshardPiece", Vector3.new(1.2, 2.5, 1.2), CFrame.new(center + offset + Vector3.new(0, 3.5 + index % 2, 0)) * CFrame.Angles(math.rad(25), angle, math.rad(15)), Color3.fromRGB(140, 230, 255), Enum.Material.Glass)
	end
	local heartLight = Instance.new("PointLight")
	heartLight.Color = Color3.fromRGB(140, 230, 255)
	heartLight.Range = 24
	heartLight.Brightness = 1.5
	heartLight.Parent = heartshard
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Sparkles"
	sparkles.Color = ColorSequence.new(Color3.fromRGB(160, 240, 255), Color3.fromRGB(255, 230, 150))
	sparkles.LightEmission = 1
	sparkles.Rate = 10
	sparkles.Lifetime = NumberRange.new(2, 4)
	sparkles.Speed = NumberRange.new(1, 3)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Size = NumberSequence.new(0.35, 0)
	sparkles.Parent = heartshard

	-- Lantaarnpalen rond het plein.
	for index = 1, 8 do
		local angle = math.rad(index * 45 + 22.5)
		local base = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 14.5
		makePart(folder, "LanternPost", Vector3.new(0.5, 5, 0.5), CFrame.new(base + Vector3.new(0, 2.5, 0)), Color3.fromRGB(80, 60, 45), Enum.Material.Wood)
		local lamp = makePart(folder, "LanternLight", Vector3.new(0.9, 0.9, 0.9), CFrame.new(base + Vector3.new(0, 5.3, 0)) * CFrame.Angles(0, math.rad(45), 0), gold, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = gold
		light.Range = 10
		light.Parent = lamp
	end

	-- Spawnplek in de lobby, met een stenen pad naar het plein.
	local spawnPosition = center + Vector3.new(0, 0, config.Radius * 0.6)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(spawnPosition + Vector3.new(0, 0.5, 0))
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = stone
	spawn.Material = Enum.Material.Marble
	spawn.Parent = folder
	lobbySpawnPosition = spawnPosition + Vector3.new(0, 4, 0)
	makeStrip(folder, "Path", spawnPosition, center + Vector3.new(0, 0, 12), 5, floorY + 0.1, stone, Enum.Material.Marble)

	-- Portal Room: een portaal per wereld in een halve cirkel, met een tegel ervoor.
	table.clear(queuePads)
	local count = #MapConfig.WorldOrder
	for index, worldId in ipairs(MapConfig.WorldOrder) do
		local world = MapConfig.Worlds[worldId]
		local angle = math.rad(-150 + (index - 1) * (120 / math.max(count - 1, 1)))
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local position = center + direction * config.PortalDistance
		local look = CFrame.lookAt(position, Vector3.new(center.X, position.Y, center.Z))

		local portal = Instance.new("Model")
		portal.Name = "Portal_" .. worldId
		portal.Parent = folder

		local frameColor = if world.Unlocked then Color3.fromRGB(220, 200, 140) else Color3.fromRGB(90, 90, 95)
		makePart(portal, "PillarLeft", Vector3.new(1.2, 10, 1.2), look * CFrame.new(-3.6, 5, 0), frameColor, Enum.Material.Marble)
		makePart(portal, "PillarRight", Vector3.new(1.2, 10, 1.2), look * CFrame.new(3.6, 5, 0), frameColor, Enum.Material.Marble)
		makePart(portal, "Top", Vector3.new(8.4, 1.2, 1.4), look * CFrame.new(0, 10.4, 0), frameColor, Enum.Material.Marble)
		local glow = makePart(portal, "Glow", Vector3.new(6, 9.4, 0.3), look * CFrame.new(0, 5, 0), world.Color, Enum.Material.Neon, false)
		glow.Transparency = if world.Unlocked then 0.25 else 0.8
		glow.CanCollide = false

		local nameGui = Instance.new("BillboardGui")
		nameGui.Size = UDim2.fromOffset(220, 40)
		nameGui.StudsOffset = Vector3.new(0, 7.5, 0)
		nameGui.MaxDistance = 80
		nameGui.Adornee = glow
		nameGui.Parent = glow
		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.fromScale(1, 1)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextScaled = true
		nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLabel.TextStrokeTransparency = 0.3
		nameLabel.Text = world.DisplayName
		nameLabel.Parent = nameGui

		-- De tegel: hier ga je op staan om deze wereld te kiezen.
		local padCenter = center + direction * (config.PortalDistance - config.PadDistance)
		local padColor = if world.Unlocked then world.Color else Color3.fromRGB(110, 110, 115)
		local pad = makePart(folder, "QueuePad_" .. worldId, Vector3.new(config.PadSize, 0.4, config.PadSize), CFrame.lookAt(padCenter + Vector3.new(0, 0.2, 0), Vector3.new(center.X, floorY + 0.2, center.Z)), padColor, Enum.Material.Neon)
		pad.Transparency = if world.Unlocked then 0.15 else 0.5
		makePart(folder, "PadBorder", Vector3.new(config.PadSize + 1, 0.3, config.PadSize + 1), pad.CFrame * CFrame.new(0, -0.08, 0), stone, Enum.Material.Marble)
		makeStrip(folder, "Path", center + direction * 12.5, padCenter - direction * (config.PadSize / 2), 4, floorY + 0.1, stone, Enum.Material.Marble)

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
		padLabel.Text = if world.Unlocked then "Stap op de tegel" else "Binnenkort"
		padLabel.Parent = padGui

		table.insert(queuePads, { WorldId = worldId, Part = pad, Label = padLabel })
	end

	-- Kistenhoek (oost) en Teamzuil (west).
	buildShopArea(folder, center, floorY, stone, gold)
	buildTeamKiosk(folder, center, floorY, stone, jade)

	-- Lanternroot-bomen langs de rand, aan de kant zonder portalen (en niet bij de kisten).
	for index = 1, 9 do
		local angle = math.rad(40 + (index - 1) * 12.5 + random:NextNumber(-3, 3))
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(36, 41)
		local toSpawn = position - spawnPosition
		if Vector3.new(toSpawn.X, 0, toSpawn.Z).Magnitude > 9 then
			buildTree(folder, position, random, gold, floorY)
		end
	end
	-- Twee bomen tussen de portalen en de pleintjes.
	for _, degrees in ipairs({ -165, -15 }) do
		local angle = math.rad(degrees)
		buildTree(folder, center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 38, random, gold, floorY)
	end

	-- Struikjes en bloemen op het gras.
	local flowerColors = { Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 160, 200), Color3.fromRGB(190, 160, 255) }
	for _ = 1, 26 do
		-- Alleen aan de kant zonder portalen, en niet op het pad naar de spawn.
		local angle = math.rad(random:NextNumber(32, 148))
		if math.abs(angle - math.rad(90)) < math.rad(12) then
			angle += math.rad(25)
		end
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(17, config.Radius - 3)
		local toSpawn = position - spawnPosition
		if Vector3.new(toSpawn.X, 0, toSpawn.Z).Magnitude > 6 then
			local bushSize = random:NextNumber(1.6, 2.8)
			local bush = makePart(folder, "Bush", Vector3.new(bushSize, bushSize * 0.7, bushSize), CFrame.new(position + Vector3.new(0, bushSize * 0.25, 0)), Color3.fromRGB(70, random:NextInteger(140, 170), 85), Enum.Material.Grass)
			bush.Shape = Enum.PartType.Ball
			bush.CanCollide = false
			local flower = makePart(folder, "Flower", Vector3.new(0.5, 0.5, 0.5), CFrame.new(position + Vector3.new(0, bushSize * 0.55, 0)), flowerColors[random:NextInteger(1, #flowerColors)], Enum.Material.Neon, false)
			flower.Shape = Enum.PartType.Ball
			flower.CanCollide = false
		end
	end

	-- Zwevende kristallen en eilandjes rond Prism Haven.
	for index = 1, 12 do
		local angle = math.rad(index * 30 + random:NextNumber(-10, 10))
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(config.Radius + 8, config.Radius + 20) + Vector3.new(0, random:NextNumber(-6, 16), 0)
		local color = if index % 3 == 0 then Color3.fromRGB(140, 230, 255) else jade
		makePart(folder, "FloatingCrystal", Vector3.new(1.4, random:NextNumber(3, 6), 1.4), CFrame.new(position) * CFrame.Angles(math.rad(random:NextNumber(-25, 25)), angle, math.rad(random:NextNumber(-25, 25))), color, Enum.Material.Neon, false)
	end
	for index = 1, 5 do
		local angle = math.rad(index * 72 + 20)
		local size = random:NextNumber(8, 14)
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(config.Radius + 25, config.Radius + 45) + Vector3.new(0, random:NextNumber(-14, 8), 0)
		local rock = makePart(folder, "FloatingIsland", Vector3.new(size, size * 0.8, size), CFrame.new(position - Vector3.new(0, size * 0.3, 0)), Color3.fromRGB(110, 100, 92), Enum.Material.Rock)
		rock.Shape = Enum.PartType.Ball
		local top = makePart(folder, "FloatingIslandTop", Vector3.new(0.8, size * 1.05, size * 1.05), CFrame.new(position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(96, 168, 98), Enum.Material.Grass)
		top.Shape = Enum.PartType.Cylinder
		if index % 2 == 1 then
			buildTree(folder, position, random, gold, position.Y + 0.5)
		end
	end

	print(LOG_PREFIX, "Lobby Prism Haven gebouwd")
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
