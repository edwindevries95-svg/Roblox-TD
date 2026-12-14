--[[
	EnemyService
	Plek in Studio: ServerScriptService > Services > EnemyService (ModuleScript)

	Taak: vijanden spawnen en ze op de server over het pad bewegen.

	Waarom zo:
	- Het HumanoidRootPart van iedere vijand is Anchored. Anchored parts hebben geen
	  physics, dus Roblox kan de netwerk-eigendom nooit aan een speler geven. Alleen
	  de server bepaalt waar een vijand staat. (BUG-002)
	- Vijanden lopen niet met Humanoid:MoveTo, maar de server houdt per vijand bij
	  hoe ver hij langs het pad is. Er is dus geen time-out van 8 seconden, en bochten
	  worden exact gevolgd. (BUG-001)
	- Eén Heartbeat-lus beweegt alle vijanden tegelijk met Workspace:BulkMoveTo.
	  Dat is veel lichter dan een aparte lus en physics per vijand.

	Wat hetzelfde blijft (voor bestaande torenscripts):
	- Vijanden staan in Workspace > ActiveEnemies.
	- Iedere vijand heeft een Humanoid (Health, MaxHealth, WalkSpeed, Died).
	- De attributen EnemyType, RewardCash en BaseDamage.
	- Het signaal EnemyKilled vuurt één keer als een vijand doodgaat (Health 0).
	  Niet als hij het einde haalt of als het potje stopt.
	- FindTargets() geeft Guardians hun doelen (Eerste, Laatste, Sterkste, Zwakste, Dichtstbij).
	- ApplySlow() vertraagt een vijand een tijdje. Slows stapelen niet: de sterkste telt.
	  Het attribuut SlowPercent op het model laat zien hoeveel (0 = niet vertraagd).
	- WalkSpeed wordt ieder frame gelezen: een toren die WalkSpeed verlaagt, vertraagt de vijand.
	- ApplyStun() laat een vijand even stilstaan (Brakka). Attribuut Stunned op het model.
	- ApplyFracture() maakt een vijand kwetsbaarder (Hexa): iedere stapel = meer schade van alles.
	  Attribuut Fracture op het model (aantal stapels).
	- DealDamage() is de manier om schade te doen: telt Fracture mee en kan afmaken (Vesper).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local WaveConfig = require(ModulesFolder:WaitForChild("WaveConfig"))
local Signal = require(ModulesFolder:WaitForChild("Util"):WaitForChild("Signal"))
local PathMath = require(ModulesFolder:WaitForChild("Util"):WaitForChild("PathMath"))

local LOG_PREFIX = "[EnemyService]"
local DEATH_CLEANUP_DELAY = 0.35 -- seconden; hetzelfde als in de oude WaveManager
local GROUND_RAY_LENGTH = 50 -- studs; hoe ver we onder een waypoint naar de grond zoeken

--------------------------------------------------------------------------------
-- Status
--------------------------------------------------------------------------------

local EnemyService = {}

-- Vuurt als een vijand het einde van het pad haalt.
-- Argumenten: enemyTypeKey (string), baseDamage (number), model (Model, wordt direct daarna verwijderd)
EnemyService.EnemyReachedEnd = Signal.new()

-- Vuurt één keer als een vijand doodgaat (Health op 0).
-- Argumenten: enemyTypeKey (string), reward (number, RewardCash uit WaveConfig), model (Model)
EnemyService.EnemyKilled = Signal.new()

local initialized = false
local enemiesFolder: Folder
local enemyTemplates: Instance

-- Het pad: punten op grondhoogte, de afstand vanaf de start tot ieder punt,
-- en de kijkrichting per stuk pad.
local pathPoints: { Vector3 } = {}
local pathDistances: { number } = {}
local pathDirections: { Vector3 } = {}
local pathLength = 0

-- Alle vijanden die nu lopen.
local activeEnemies = {}
-- Van model naar vijand-record, voor ApplySlow. Zwakke sleutels: verdwijnt vanzelf.
local enemyByModel = setmetatable({}, { __mode = "k" })

-- Per template: hoe hoog het HumanoidRootPart boven de voeten zit.
local heightOffsetCache: { [Instance]: number } = {}

--------------------------------------------------------------------------------
-- Pad opbouwen uit Workspace > Waypoints
--------------------------------------------------------------------------------

local function getOrderedWaypoints(waypointsFolder: Instance): { BasePart }
	local list = {}
	for _, child in ipairs(waypointsFolder:GetChildren()) do
		if child:IsA("BasePart") then
			if tonumber(child.Name) then
				table.insert(list, child)
			else
				warn(LOG_PREFIX, "Waypoint met een naam die geen getal is, wordt overgeslagen:", child:GetFullName())
			end
		end
	end
	table.sort(list, function(a, b)
		return tonumber(a.Name) < tonumber(b.Name)
	end)
	return list
end

-- Zoekt de grond onder een waypoint. Zo maakt het niet uit of een waypoint
-- op de grond ligt of een beetje zweeft.
local function findGroundPosition(waypoint: BasePart, rayParams: RaycastParams): Vector3
	local origin = waypoint.Position + Vector3.new(0, 2, 0)
	local result = Workspace:Raycast(origin, Vector3.new(0, -GROUND_RAY_LENGTH, 0), rayParams)
	if result then
		return result.Position
	end
	-- Geen grond gevonden: gebruik de onderkant van het waypoint zelf.
	return waypoint.Position - Vector3.new(0, waypoint.Size.Y / 2, 0)
end

local function buildPath(waypointsFolder: Instance): boolean
	pathLength = 0
	local waypoints = getOrderedWaypoints(waypointsFolder)
	if #waypoints < 2 then
		warn(LOG_PREFIX, "Er zijn minstens 2 waypoints nodig in Workspace > Waypoints. Gevonden:", #waypoints)
		return false
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = { waypointsFolder, enemiesFolder }
	-- Versiering van de map (zoals de Rift Anchor) telt niet als grond voor het pad.
	local mapFolder = Workspace:FindFirstChild("Map")
	if mapFolder then
		table.insert(exclude, mapFolder)
	end
	rayParams.FilterDescendantsInstances = exclude

	table.clear(pathPoints)
	table.clear(pathDistances)
	table.clear(pathDirections)

	for index, waypoint in ipairs(waypoints) do
		pathPoints[index] = findGroundPosition(waypoint, rayParams)
	end

	pathDistances[1] = 0
	local lastDirection = Vector3.new(0, 0, -1)
	for index = 1, #pathPoints - 1 do
		local from = pathPoints[index]
		local to = pathPoints[index + 1]
		pathDistances[index + 1] = pathDistances[index] + (to - from).Magnitude

		-- Kijkrichting zonder hoogteverschil, zodat vijanden rechtop blijven.
		local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		if flat.Magnitude > 0.001 then
			lastDirection = flat.Unit
		end
		pathDirections[index] = lastDirection
	end
	pathLength = pathDistances[#pathDistances]

	if pathLength <= 0 then
		warn(LOG_PREFIX, "Het pad heeft lengte 0. Staan alle waypoints op dezelfde plek?")
		return false
	end

	print(string.format("%s Pad geladen: %d waypoints, lengte %.1f studs", LOG_PREFIX, #pathPoints, pathLength))
	return true
end

--------------------------------------------------------------------------------
-- Positie langs het pad
--------------------------------------------------------------------------------

-- Geeft de CFrame van het HumanoidRootPart voor een vijand op zijn huidige afstand.
local function getPathCFrame(enemy): CFrame
	-- Schuif door naar het stuk pad waar de vijand nu is.
	local lastSegment = #pathPoints - 1
	while enemy.Segment < lastSegment and enemy.Distance > pathDistances[enemy.Segment + 1] do
		enemy.Segment += 1
	end

	local segment = enemy.Segment
	local from = pathPoints[segment]
	local to = pathPoints[segment + 1]
	local segmentLength = pathDistances[segment + 1] - pathDistances[segment]

	local alpha = 1
	if segmentLength > 0 then
		alpha = math.clamp((enemy.Distance - pathDistances[segment]) / segmentLength, 0, 1)
	end

	local position = from:Lerp(to, alpha) + Vector3.new(0, enemy.HeightOffset, 0)
	return CFrame.lookAt(position, position + pathDirections[segment])
end

--------------------------------------------------------------------------------
-- Hulpfuncties voor modellen
--------------------------------------------------------------------------------

-- Hoe hoog staat het HumanoidRootPart boven de onderkant van het model?
-- Werkt voor R6, R15 en eigen rigs, en wordt per template één keer berekend.
local function getHeightOffset(template: Model, templateRoot: BasePart): number
	local cached = heightOffsetCache[template]
	if cached then
		return cached
	end
	local boxCFrame, boxSize = template:GetBoundingBox()
	local bottomY = boxCFrame.Position.Y - boxSize.Y / 2
	local offset = templateRoot.Position.Y - bottomY
	heightOffsetCache[template] = offset
	return offset
end

local function findRoot(model: Model): BasePart?
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function removeActiveEnemyAt(index: number)
	local last = #activeEnemies
	activeEnemies[index] = activeEnemies[last]
	activeEnemies[last] = nil
end

--------------------------------------------------------------------------------
-- Beweging: één lus voor alle vijanden
--------------------------------------------------------------------------------

local function onReachedEnd(enemy)
	enemy.Alive = false
	EnemyService.EnemyReachedEnd:Fire(enemy.TypeKey, enemy.BaseDamage, enemy.Model)
	enemy.Model:Destroy()
end

local function step(deltaTime: number)
	if #activeEnemies == 0 then
		return
	end

	local parts = {}
	local cframes = {}

	local index = 1
	while index <= #activeEnemies do
		local enemy = activeEnemies[index]

		if not enemy.Alive or enemy.Model.Parent == nil then
			-- Dood of door iets anders verwijderd: niet meer bewegen.
			removeActiveEnemyAt(index)
		else
			local speed = math.max(enemy.Humanoid.WalkSpeed, 0)
			if enemy.FractureStacks > 0 then
				enemy.FractureTimeLeft -= deltaTime
				if enemy.FractureTimeLeft <= 0 then
					enemy.FractureStacks = 0
					enemy.Model:SetAttribute("Fracture", 0)
				end
			end
			if enemy.StunTimeLeft > 0 then
				enemy.StunTimeLeft -= deltaTime
				if enemy.StunTimeLeft <= 0 then
					enemy.Model:SetAttribute("Stunned", false)
				else
					speed = 0
				end
			end
			if enemy.SlowPercent > 0 then
				enemy.SlowTimeLeft -= deltaTime
				if enemy.SlowTimeLeft <= 0 then
					enemy.SlowPercent = 0
					enemy.Model:SetAttribute("SlowPercent", 0)
				else
					speed *= 1 - enemy.SlowPercent / 100
				end
			end
			enemy.Distance += speed * deltaTime

			if enemy.Distance >= pathLength then
				removeActiveEnemyAt(index)
				onReachedEnd(enemy)
			else
				table.insert(parts, enemy.Root)
				table.insert(cframes, getPathCFrame(enemy))
				index += 1
			end
		end
	end

	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Eén keer aanroepen bij het opstarten van de server.
-- Staat er al een map Workspace > Waypoints (zoals in de testopstelling), dan wordt
-- dat pad meteen geladen. Anders laadt de MatchService het pad met LoadPath zodra
-- een wereld gekozen is. Geeft true als er nu een geldig pad is.
function EnemyService.Init(): boolean
	if initialized then
		return pathLength > 0
	end
	initialized = true

	local existingFolder = Workspace:FindFirstChild("ActiveEnemies")
	if existingFolder and existingFolder:IsA("Folder") then
		enemiesFolder = existingFolder
	else
		enemiesFolder = Instance.new("Folder")
		enemiesFolder.Name = "ActiveEnemies"
		enemiesFolder.Parent = Workspace
	end

	enemyTemplates = ReplicatedStorage:WaitForChild("EnemyTemplates")
	local pathOk = false
	local waypointsFolder = Workspace:FindFirstChild("Waypoints")
	if waypointsFolder then
		pathOk = buildPath(waypointsFolder)
	end
	RunService.Heartbeat:Connect(step)
	return pathOk
end

-- Laadt een nieuw pad uit een map met waypoints (onderdelen 1, 2, 3, ...).
-- Alle vijanden die nog lopen worden eerst verwijderd. Geeft true als het pad geldig is.
function EnemyService.LoadPath(waypointsFolder: Instance): boolean
	assert(initialized, "EnemyService.Init() moet eerst worden aangeroepen")
	EnemyService.ClearAll()
	return buildPath(waypointsFolder)
end

-- True als er een geldig pad geladen is.
function EnemyService.HasPath(): boolean
	return pathLength > 0
end

function EnemyService.GetEnemiesFolder(): Folder
	return enemiesFolder
end

-- Aantal vijanden dat nu loopt (zonder vijanden die net dood zijn).
function EnemyService.GetActiveCount(): number
	return #activeEnemies
end

function EnemyService.GetPathLength(): number
	return pathLength
end

-- Kortste afstand (in de breedte) van een positie tot het pad. Voor het controleren van plaatsingen.
function EnemyService.GetDistanceToPath(position: Vector3): number
	return PathMath.HorizontalDistanceToPath(position, pathPoints)
end

-- Hoe goed past een vijand bij een doelkeuze? Hoger = liever.
local TARGET_SCORES = {
	First = function(enemy) return enemy.Distance end,
	Last = function(enemy) return -enemy.Distance end,
	Strongest = function(enemy) return enemy.Humanoid.Health end,
	Weakest = function(enemy) return -enemy.Humanoid.Health end,
	Closest = function(_enemy, distanceSquared) return -distanceSquared end,
}

-- Zoekt levende vijanden binnen range, gesorteerd volgens de doelkeuze:
-- "First" (verst langs het pad), "Last", "Strongest", "Weakest" of "Closest".
-- Range wordt in de breedte gemeten (X en Z), vanaf position. count = maximaal aantal doelen.
-- Geeft een lijst { { Model, Humanoid, Root }, ... } terug, de beste eerst. Leeg als niemand in range is.
function EnemyService.FindTargets(position: Vector3, range: number, mode: string?, count: number?, minRange: number?)
	local scoreOf = TARGET_SCORES[mode or "First"] or TARGET_SCORES.First
	local wanted = math.max(1, math.floor(count or 1))
	local rangeSquared = range * range
	local minSquared = (minRange or 0) * (minRange or 0)

	local candidates = {}
	for _, enemy in ipairs(activeEnemies) do
		if enemy.Alive and enemy.Humanoid.Health > 0 then
			local enemyPosition = enemy.Root.Position
			local dx = enemyPosition.X - position.X
			local dz = enemyPosition.Z - position.Z
			local distanceSquared = dx * dx + dz * dz
			if distanceSquared <= rangeSquared and distanceSquared >= minSquared then
				table.insert(candidates, { Enemy = enemy, Score = scoreOf(enemy, distanceSquared) })
			end
		end
	end

	table.sort(candidates, function(a, b)
		return a.Score > b.Score
	end)

	local targets = {}
	for index = 1, math.min(wanted, #candidates) do
		local enemy = candidates[index].Enemy
		targets[index] = { Model = enemy.Model, Humanoid = enemy.Humanoid, Root = enemy.Root }
	end
	return targets
end

-- Vertraagt een vijand: percent (0-90) procent langzamer, duration seconden lang.
-- Slows stapelen niet. Een sterkere slow vervangt een zwakkere; een gelijke slow verlengt de tijd.
local function isFinitePositive(value): boolean
	return type(value) == "number" and value == value and value > 0 and value ~= math.huge
end

-- Laat een vijand `duration` seconden stilstaan. Een langere stun telt, kortere niet.
function EnemyService.ApplyStun(model: Model, duration: number)
	local enemy = enemyByModel[model]
	if not enemy or not enemy.Alive or not isFinitePositive(duration) then
		return
	end
	if duration > enemy.StunTimeLeft then
		enemy.StunTimeLeft = duration
		model:SetAttribute("Stunned", true)
	end
end

-- Hexa: een stapel erbij (tot maxStacks). Iedere stapel = `step` meer schade (0,04 = 4%).
-- De stapels verdwijnen na `duration` seconden zonder nieuwe treffer.
function EnemyService.ApplyFracture(model: Model, step: number, maxStacks: number, duration: number)
	local enemy = enemyByModel[model]
	if not enemy or not enemy.Alive or not isFinitePositive(step) or not isFinitePositive(maxStacks) or not isFinitePositive(duration) then
		return
	end
	enemy.FractureStacks = math.min(enemy.FractureStacks + 1, math.floor(maxStacks))
	enemy.FractureStep = math.max(enemy.FractureStep, step)
	enemy.FractureTimeLeft = duration
	model:SetAttribute("Fracture", enemy.FractureStacks)
end

-- Doet schade aan een vijand. Telt Fracture mee. executeBelow (0-1): zakt de vijand daarna
-- onder dit deel van zijn max HP, dan gaat hij direct dood. Geeft de gedane schade terug.
function EnemyService.DealDamage(model: Model, amount: number, executeBelow: number?): number
	local enemy = enemyByModel[model]
	if not enemy or not enemy.Alive or not isFinitePositive(amount) then
		return 0
	end
	local humanoid = enemy.Humanoid
	if humanoid.Health <= 0 then
		return 0
	end
	local total = amount * (1 + enemy.FractureStacks * enemy.FractureStep)
	local before = humanoid.Health
	humanoid:TakeDamage(total)
	if executeBelow and executeBelow > 0 and humanoid.Health > 0 and humanoid.Health < humanoid.MaxHealth * executeBelow then
		humanoid:TakeDamage(humanoid.Health)
	end
	return before - humanoid.Health
end

-- Is deze vijand nu vertraagd? (voor Lyra: extra schade tegen vertraagde vijanden)
function EnemyService.IsSlowed(model: Model): boolean
	local enemy = enemyByModel[model]
	return enemy ~= nil and enemy.SlowPercent > 0
end

function EnemyService.ApplySlow(model: Model, percent: number, duration: number)
	local enemy = enemyByModel[model]
	if not enemy or not enemy.Alive then
		return
	end
	if type(percent) ~= "number" or type(duration) ~= "number" or percent ~= percent or duration ~= duration then
		return
	end
	percent = math.clamp(percent, 0, 90)
	if percent <= 0 or duration <= 0 then
		return
	end
	if percent > enemy.SlowPercent then
		enemy.SlowPercent = percent
		enemy.SlowTimeLeft = duration
		model:SetAttribute("SlowPercent", percent)
	elseif percent == enemy.SlowPercent then
		enemy.SlowTimeLeft = math.max(enemy.SlowTimeLeft, duration)
	end
end

-- Zoekt de levende vijand binnen range die het verst langs het pad is (targeting "Eerste").
-- Geeft model, humanoid en root part terug, of nil als er niemand in range is.
function EnemyService.FindFirstInRange(position: Vector3, range: number): (Model?, Humanoid?, BasePart?)
	local target = EnemyService.FindTargets(position, range, "First", 1)[1]
	if target then
		return target.Model, target.Humanoid, target.Root
	end
	return nil, nil, nil
end

-- Verwijdert alle vijanden direct, zonder schade aan de basis.
-- Gebruikt als een potje stopt of verloren is.
function EnemyService.ClearAll()
	for _, enemy in ipairs(activeEnemies) do
		enemy.Alive = false
	end
	table.clear(activeEnemies)
	if enemiesFolder then
		for _, child in ipairs(enemiesFolder:GetChildren()) do
			child:Destroy()
		end
	end
end

-- Spawnt één vijand aan het begin van het pad. Geeft het model terug, of nil bij een fout.
function EnemyService.Spawn(enemyTypeKey: string, waveNumber: number): Model?
	assert(initialized, "EnemyService.Init() moet eerst worden aangeroepen")

	if pathLength <= 0 then
		warn(LOG_PREFIX, "Geen geldig pad, vijand wordt niet gespawnd:", enemyTypeKey)
		return nil
	end

	local stats = WaveConfig.EnemyTypes[enemyTypeKey]
	if not stats then
		warn(LOG_PREFIX, "Onbekend enemy-type:", enemyTypeKey)
		return nil
	end

	local template = enemyTemplates:FindFirstChild(stats.ModelName)
	if not template or not template:IsA("Model") then
		warn(LOG_PREFIX, "Geen EnemyTemplate model gevonden voor:", stats.ModelName)
		return nil
	end

	local templateRoot = findRoot(template)
	if not template:FindFirstChildOfClass("Humanoid") or not templateRoot then
		warn(LOG_PREFIX, "Enemy mist Humanoid of PrimaryPart/HumanoidRootPart:", stats.ModelName)
		return nil
	end

	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = findRoot(model) :: BasePart

	local scaledHp = math.round(stats.MaxHealth * WaveConfig.GetHealthMultiplier(waveNumber))
	humanoid.MaxHealth = scaledHp
	humanoid.Health = scaledHp
	humanoid.WalkSpeed = stats.WalkSpeed

	model:SetAttribute("EnemyType", enemyTypeKey)
	model:SetAttribute("RewardCash", stats.RewardCash)
	model:SetAttribute("BaseDamage", stats.BaseDamage)

	-- Geen physics: het root part is anchored en niets botst.
	-- CanQuery en CanTouch blijven aan, zodat torens vijanden kunnen vinden.
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
		end
	end
	root.Anchored = true

	local enemy = {
		Model = model,
		Humanoid = humanoid,
		Root = root,
		TypeKey = enemyTypeKey,
		BaseDamage = stats.BaseDamage,
		Reward = stats.RewardCash,
		HeightOffset = getHeightOffset(template, templateRoot),
		Distance = 0,
		Segment = 1,
		Alive = true,
		SlowPercent = 0,
		SlowTimeLeft = 0,
		StunTimeLeft = 0,
		FractureStacks = 0,
		FractureStep = 0,
		FractureTimeLeft = 0,
	}
	enemyByModel[model] = enemy

	root.CFrame = getPathCFrame(enemy)
	model.Parent = enemiesFolder

	-- Losse parts die niet aan het root part vastzitten, zouden vallen en een
	-- netwerk-eigenaar kunnen krijgen. Die zetten we vast en melden we.
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and not descendant.Anchored and descendant.AssemblyRootPart ~= root then
			descendant.Anchored = true
			warn(LOG_PREFIX, "Los part zonder verbinding met het root part (vastgezet):", descendant:GetFullName())
		end
	end

	humanoid.Died:Connect(function()
		-- Alive is al false als de vijand het einde haalde of het potje stopte:
		-- dan geen kill-beloning.
		if not enemy.Alive then
			return
		end
		enemy.Alive = false
		EnemyService.EnemyKilled:Fire(enemy.TypeKey, enemy.Reward, model)
		task.delay(DEATH_CLEANUP_DELAY, function()
			if model.Parent then
				model:Destroy()
			end
		end)
	end)

	table.insert(activeEnemies, enemy)
	return model
end

return EnemyService
