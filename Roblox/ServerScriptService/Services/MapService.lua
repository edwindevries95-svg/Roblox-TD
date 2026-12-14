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

	Lobby (BuildLobby): een zwevend eiland met de Heartshard in het midden en een
	portaal per wereld. Een open wereld heeft een ProximityPrompt; een wereld op slot
	toont "Binnenkort". Wat er gebeurt als je een portaal kiest, regelt de MatchService.

	Waarom terrain in code: terrain kan niet in een model in ServerStorage bewaard worden.
	Daarom bouwt deze service het terrain bij de start van het potje. Een vaste seed zorgt
	dat de map er iedere keer hetzelfde uitziet.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local MapConfig = require(ModulesFolder:WaitForChild("MapConfig"))
local PathMath = require(ModulesFolder:WaitForChild("Util"):WaitForChild("PathMath"))
local Signal = require(ModulesFolder:WaitForChild("Util"):WaitForChild("Signal"))

local LOG_PREFIX = "[MapService]"
local GROUND_DEPTH = 8 -- dikte van de terrain-laag
local LOBBY_FLOOR_THICKNESS = 4

local MapService = {}

-- Vuurt als een speler een open portaal kiest. Argumenten: player, worldId
MapService.PortalChosen = Signal.new()

local currentMapId: string? = nil
local mapFolder: Folder? = nil
local lobbyFolder: Folder? = nil
local lobbySpawnPosition: Vector3? = nil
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

--------------------------------------------------------------------------------
-- Onderdelen van de arena
--------------------------------------------------------------------------------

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

local function buildTree(folder: Instance, position: Vector3, random: Random, accent: Color3)
	local tree = Instance.new("Model")
	tree.Name = "Lanternroot"
	tree.Parent = folder

	local height = random:NextNumber(9, 14)
	local groundY = groundHeightAt(position.X, position.Z, position.Y)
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

-- Bouwt Prism Haven, de lobby. Eén keer aanroepen bij het opstarten.
function MapService.BuildLobby()
	if lobbyFolder then
		return
	end
	local config = MapConfig.Lobby
	local center = config.Position

	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	folder.Parent = Workspace
	lobbyFolder = folder

	-- Het eiland: een ronde vloer van wit steen met een jade rand.
	local floor = makePart(folder, "Floor", Vector3.new(LOBBY_FLOOR_THICKNESS, config.Radius * 2, config.Radius * 2), CFrame.new(center - Vector3.new(0, LOBBY_FLOOR_THICKNESS / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(235, 230, 215), Enum.Material.Marble)
	floor.Shape = Enum.PartType.Cylinder
	local rim = makePart(folder, "Rim", Vector3.new(1, config.Radius * 2 + 2, config.Radius * 2 + 2), CFrame.new(center - Vector3.new(0, LOBBY_FLOOR_THICKNESS + 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(80, 200, 150), Enum.Material.Neon)
	rim.Shape = Enum.PartType.Cylinder
	local underside = makePart(folder, "Underside", Vector3.new(config.Radius * 1.2, config.Radius * 0.8, config.Radius * 1.2), CFrame.new(center - Vector3.new(0, LOBBY_FLOOR_THICKNESS + config.Radius * 0.3, 0)), Color3.fromRGB(120, 110, 100), Enum.Material.Rock)
	underside.Shape = Enum.PartType.Ball

	-- Een onzichtbare rand zodat niemand er per ongeluk af loopt.
	for index = 1, 16 do
		local angle = math.rad(index * 22.5)
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (config.Radius + 0.5) + Vector3.new(0, 4, 0)
		local wall = makePart(folder, "Edge", Vector3.new(1, 8, config.Radius * 0.42), CFrame.lookAt(position, center + Vector3.new(0, 4, 0)) * CFrame.Angles(0, math.rad(90), 0), Color3.new(1, 1, 1), nil, false)
		wall.Transparency = 1
	end

	-- De Heartshard in het midden: een gebroken kristal (GDD hoofdstuk 15).
	makePart(folder, "HeartshardBase", Vector3.new(8, 1.5, 8), CFrame.new(center + Vector3.new(0, 0.75, 0)), Color3.fromRGB(220, 200, 140), Enum.Material.Marble)
	makePart(folder, "Heartshard", Vector3.new(3.5, 9, 3.5), CFrame.new(center + Vector3.new(0, 7, 0)) * CFrame.Angles(0, math.rad(45), math.rad(6)), Color3.fromRGB(140, 230, 255), Enum.Material.Neon)
	for index = 1, 5 do
		local angle = math.rad(index * 72)
		local offset = Vector3.new(math.cos(angle) * 3.5, 0, math.sin(angle) * 3.5)
		makePart(folder, "HeartshardPiece", Vector3.new(1.2, 2.5, 1.2), CFrame.new(center + offset + Vector3.new(0, 3.5 + index % 2, 0)) * CFrame.Angles(math.rad(25), angle, math.rad(15)), Color3.fromRGB(140, 230, 255), Enum.Material.Glass)
	end

	-- Spawnplek in de lobby.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(center + Vector3.new(0, 0.5, config.Radius * 0.55))
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(80, 200, 150)
	spawn.Material = Enum.Material.Neon
	spawn.Parent = folder
	lobbySpawnPosition = spawn.Position + Vector3.new(0, 3, 0)

	-- Portal Room: een portaal per wereld in een halve cirkel.
	local count = #MapConfig.WorldOrder
	for index, worldId in ipairs(MapConfig.WorldOrder) do
		local world = MapConfig.Worlds[worldId]
		local angle = math.rad(-150 + (index - 1) * (120 / math.max(count - 1, 1)))
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * config.PortalDistance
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

		local label = Instance.new("BillboardGui")
		label.Size = UDim2.fromOffset(220, 60)
		label.StudsOffset = Vector3.new(0, 7.5, 0)
		label.AlwaysOnTop = false
		label.Adornee = glow
		label.Parent = glow
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBold
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(255, 255, 255)
		text.TextStrokeTransparency = 0.3
		text.Text = if world.Unlocked then world.DisplayName else world.DisplayName .. "\nBinnenkort"
		text.Parent = label

		if world.Unlocked then
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Kies deze wereld"
			prompt.ObjectText = world.DisplayName
			prompt.HoldDuration = 0.3
			prompt.MaxActivationDistance = 12
			prompt.RequiresLineOfSight = false
			prompt.Parent = glow
			prompt.Triggered:Connect(function(player)
				MapService.PortalChosen:Fire(player, worldId)
			end)
		end
	end

	print(LOG_PREFIX, "Lobby Prism Haven gebouwd")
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
