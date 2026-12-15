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
	  Er is geen tweede schadesysteem: alle schade van Guardians loopt hierlangs.

	Attributie (wie deed de schade):
	- DealDamage(model, amount, executeBelow, burns, source, hitType). `source` is optioneel en
	  komt van de CombatService: { GuardianId, GuardianUid, Player, AttackType, IsCrit, AttackId,
	  MatchId, BossMultiplier }. hitType is "Normal", "AOE" of "DoT".
	- Zonder source werkt DealDamage precies als vroeger (oude aanroepen blijven gelijk).
	- Met source vuurt het signaal DamageDealt(info) na iedere treffer, en krijgt EnemyKilled
	  als vierde argument wie de laatste treffer deed. Mastery, quests, achievements, World Boss
	  en statistieken luisteren hiernaar; niemand telt zelf schade.
	- Schadevolgorde: basis (met level, upgrades, Support en crit; CombatService) → afname over
	  afstand (CombatService) → boss-vermenigvuldiger → Fracture → schild → afmaken.

	Speciale vijanden (GDD hoofdstuk 9), ingesteld in WaveConfig.EnemyTypes:
	- Shield (Prism Sentinel): een schild dat eerst kapot moet. Zolang het er is, werken
	  slows en stuns maar half. Attributen Shield en MaxShield op het model.
	- Regen (Mossmender): na een tijdje zonder schade geneest hij zichzelf. Vuur (lava,
	  Lavahamer) houdt dat even tegen. Attribuut Burning op het model.
	- SplitInto (Void Hatcher): valt bij zijn dood uiteen in kleinere vijanden.
	- SpeedAura (Runebound Colossus): vijanden in de buurt lopen sneller.
	- Slam (Runebound Colossus): zakt hij onder een deel van zijn HP, dan vuurt het signaal
	  EnemySlam; de CombatService schakelt dan Guardians in de buurt even uit.
	- CrowdControlResist (bosses): slows en stuns werken minder (0,5 = half zo sterk).
	- Boss (Thornmaw): de fases en aanvallen doet de BossService. Die hoort via het signaal
	  EnemySpawned dat er een boss is, en gebruikt SetRegen, GetDistance en Spawn.

	Modellen van meerdere delen: delen die in het template vastgezet (Anchored) zijn,
	worden bij het spawnen aan het HumanoidRootPart gelast, zodat ze meebewegen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local WaveConfig = require(ModulesFolder:WaitForChild("WaveConfig"))
local Signal = require(ModulesFolder:WaitForChild("Util"):WaitForChild("Signal"))
local PathMath = require(ModulesFolder:WaitForChild("Util"):WaitForChild("PathMath"))
local GameClock = require(game:GetService("ServerScriptService"):WaitForChild("Services"):WaitForChild("GameClock")) -- 1x/2x: één spelklok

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
-- Argumenten: enemyTypeKey (string), reward (number, RewardCash uit WaveConfig), model (Model),
-- killer (tabel of nil): wie de laatste treffer deed, met dezelfde velden als DamageDealt
-- (GuardianId, GuardianUid, Player, UserId, AttackType, HitType, IsCrit, AttackId, MatchId, Time).
EnemyService.EnemyKilled = Signal.new()

-- Vuurt na iedere treffer met een bron (een Guardian). Eén argument, een tabel:
-- GuardianId, GuardianUid, Player, UserId, EnemyModel, EnemyType, IsBoss,
-- Damage (echte schade, inclusief schild), ShieldDamage, Killed (true als deze treffer doodde),
-- AttackType ("Single", "Circle", "Chain", "Aura", "Pulse", "Persistent", ...),
-- HitType ("Normal", "AOE" of "DoT"), IsCrit, AttackId, MatchId, Time (os.time()).
EnemyService.DamageDealt = Signal.new()

-- Vuurt één keer als een vijand met Slam onder zijn grens zakt (Runebound Colossus).
-- Argumenten: model, positie (Vector3), straal (studs), duur (seconden)
EnemyService.EnemySlam = Signal.new()

-- Vuurt als een vijand gespawnd is. Argumenten: model, enemyTypeKey (string)
EnemyService.EnemySpawned = Signal.new()

local BURN_BLOCK_TIME = 4 -- seconden dat vuurschade genezing tegenhoudt (langer dan de 2 s wachttijd van een Mossmender)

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
	deltaTime = GameClock.Scale(deltaTime) -- op 2x lopen, branden, genezen en slows twee keer zo snel

	local parts = {}
	local cframes = {}

	-- Vijanden met een snelheids-aura (Colossus): eerst die verzamelen.
	local auras = nil
	for _, enemy in ipairs(activeEnemies) do
		if enemy.SpeedAura and enemy.Alive then
			auras = auras or {}
			table.insert(auras, enemy)
		end
	end

	local index = 1
	while index <= #activeEnemies do
		local enemy = activeEnemies[index]

		if not enemy.Alive or enemy.Model.Parent == nil then
			-- Dood of door iets anders verwijderd: niet meer bewegen.
			removeActiveEnemyAt(index)
		else
			local speed = math.max(enemy.Humanoid.WalkSpeed, 0)
			if auras then
				local position = enemy.Root.Position
				for _, source in ipairs(auras) do
					if source ~= enemy then
						local offset = source.Root.Position - position
						local radius = source.SpeedAura.Radius
						if offset.X * offset.X + offset.Z * offset.Z <= radius * radius then
							speed *= 1 + source.SpeedAura.Bonus
							break
						end
					end
				end
			end
			-- Genezen (Mossmender): niet als hij net geraakt is of brandt.
			enemy.TimeSinceDamage += deltaTime
			if enemy.BurnTimeLeft > 0 then
				enemy.BurnTimeLeft -= deltaTime
				if enemy.BurnTimeLeft <= 0 then
					enemy.Model:SetAttribute("Burning", false)
				end
			end
			if enemy.Regen and enemy.TimeSinceDamage >= enemy.Regen.Delay and enemy.BurnTimeLeft <= 0 then
				local humanoid = enemy.Humanoid
				if humanoid.Health > 0 and humanoid.Health < humanoid.MaxHealth then
					humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * enemy.Regen.Percent * deltaTime)
				end
			end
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
	Strongest = function(enemy) return enemy.Humanoid.Health + enemy.Shield end,
	Weakest = function(enemy) return -(enemy.Humanoid.Health + enemy.Shield) end,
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

-- Vijanden in een vorm (gebiedsaanvallen van de CombatService). Eén ronde langs alle vijanden.
-- shape = {
--   Type = "Line" | "Cone" | "Global",
--   Origin = Vector3, Direction = Vector3 (richting in de breedte; Y telt niet mee),
--   Length (Line, Cone), Width (Line), Angle (Cone, graden), Max (maximaal aantal vijanden)
-- }
-- Geeft { { Model, Humanoid, Root, Distance01 }, ... }: Distance01 is 0 bij de Guardian en 1
-- aan het einde van de vorm (voor afname naar de rand). Gesorteerd van dichtbij naar ver;
-- bij Global op "verst langs het pad" eerst.
function EnemyService.FindInShape(shape)
	if type(shape) ~= "table" then
		return {}
	end
	local shapeType = shape.Type
	local maximum = math.max(1, math.floor(tonumber(shape.Max) or 1))
	local origin: Vector3 = shape.Origin
	local length = tonumber(shape.Length) or 0
	local dirX, dirZ = 0, 0
	if shapeType == "Line" or shapeType == "Cone" then
		if typeof(origin) ~= "Vector3" or typeof(shape.Direction) ~= "Vector3" or not (length > 0) then
			return {}
		end
		local direction: Vector3 = shape.Direction
		local size = math.sqrt(direction.X * direction.X + direction.Z * direction.Z)
		if size < 1e-6 then
			return {}
		end
		dirX, dirZ = direction.X / size, direction.Z / size
	elseif shapeType ~= "Global" then
		return {}
	end
	local halfWidth = (tonumber(shape.Width) or 0) / 2
	local cosHalfAngle = math.cos(math.rad(math.clamp(tonumber(shape.Angle) or 60, 1, 360) / 2))

	local candidates = {}
	for _, enemy in ipairs(activeEnemies) do
		if enemy.Alive and enemy.Humanoid.Health > 0 then
			local inside, distance01, sortKey = false, 0, 0
			if shapeType == "Global" then
				inside = true
				sortKey = -enemy.Distance
			else
				local position = enemy.Root.Position
				local dx, dz = position.X - origin.X, position.Z - origin.Z
				if shapeType == "Line" then
					local along = dx * dirX + dz * dirZ
					local across = math.abs(dx * dirZ - dz * dirX)
					inside = along >= 0 and along <= length and across <= halfWidth
					distance01 = along / length
					sortKey = along
				else
					local distance = math.sqrt(dx * dx + dz * dz)
					if distance <= length then
						inside = distance < 1e-6 or (dx * dirX + dz * dirZ) / distance >= cosHalfAngle - 1e-9
					end
					distance01 = distance / length
					sortKey = distance
				end
			end
			if inside then
				table.insert(candidates, { Enemy = enemy, Key = sortKey, Distance01 = distance01 })
			end
		end
	end
	table.sort(candidates, function(a, b)
		return a.Key < b.Key
	end)
	local result = {}
	for index = 1, math.min(maximum, #candidates) do
		local item = candidates[index]
		local enemy = item.Enemy
		result[index] = { Model = enemy.Model, Humanoid = enemy.Humanoid, Root = enemy.Root, Distance01 = item.Distance01 }
	end
	return result
end

-- Vertraagt een vijand: percent (0-90) procent langzamer, duration seconden lang.
-- Slows stapelen niet. Een sterkere slow vervangt een zwakkere; een gelijke slow verlengt de tijd.
-- Attributie: één tabel per treffer, met wie, wat en bij welk potje.
local function makeInfo(source, hitType: string?)
	local player = source.Player
	return {
		GuardianId = source.GuardianId,
		GuardianUid = source.GuardianUid,
		Player = player,
		UserId = if typeof(player) == "Instance" and player:IsA("Player") then player.UserId else nil,
		AttackType = source.AttackType,
		HitType = hitType or "Normal",
		IsCrit = source.IsCrit == true,
		AttackId = source.AttackId,
		MatchId = source.MatchId,
		Time = os.time(),
	}
end

local function report(enemy, source, hitType: string?, dealt: number, absorbed: number, killed: boolean)
	local info = makeInfo(source, hitType)
	info.EnemyModel = enemy.Model
	info.EnemyType = enemy.TypeKey
	info.IsBoss = enemy.IsBoss
	info.Damage = dealt
	info.ShieldDamage = absorbed
	info.Killed = killed
	EnemyService.DamageDealt:Fire(info)
end

local function isFinitePositive(value): boolean
	return type(value) == "number" and value == value and value > 0 and value ~= math.huge
end

-- Laat een vijand `duration` seconden stilstaan. Een langere stun telt, kortere niet.
function EnemyService.ApplyStun(model: Model, duration: number)
	local enemy = enemyByModel[model]
	if not enemy or not enemy.Alive or not isFinitePositive(duration) then
		return
	end
	if enemy.Shield > 0 then
		duration /= 2 -- schild: stuns werken half
	end
	duration *= 1 - enemy.CrowdControlResist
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

-- Doet schade aan een vijand. Telt Fracture mee. Een schild (Prism Sentinel) vangt eerst
-- de schade op. executeBelow (0-1): zakt de vijand daarna onder dit deel van zijn max HP,
-- dan gaat hij direct dood (niet zolang hij een schild heeft). burns = vuurschade: houdt
-- genezing (Mossmender) even tegen. Geeft de gedane schade terug (schild + HP).
function EnemyService.DealDamage(model: Model, amount: number, executeBelow: number?, burns: boolean?, source: any?, hitType: string?): number
	local enemy = enemyByModel[model]
	if not enemy or not enemy.Alive or not isFinitePositive(amount) then
		return 0
	end
	local humanoid = enemy.Humanoid
	if humanoid.Health <= 0 then
		return 0
	end
	if type(source) ~= "table" then
		source = nil
	end
	-- Boss-vermenigvuldiger van de Guardian (standaard 1: dan verandert er niets).
	if source and enemy.IsBoss then
		local multiplier = source.BossMultiplier
		if type(multiplier) == "number" and multiplier == multiplier and multiplier >= 0 and multiplier ~= 1 and multiplier < math.huge then
			amount *= multiplier
			if amount <= 0 then
				return 0
			end
		end
	end
	if source then
		enemy.LastSource = source
		enemy.LastHitType = hitType or "Normal"
	end
	enemy.TimeSinceDamage = 0
	if burns then
		if enemy.BurnTimeLeft <= 0 then
			model:SetAttribute("Burning", true)
		end
		enemy.BurnTimeLeft = BURN_BLOCK_TIME
	end
	local total = amount * (1 + enemy.FractureStacks * enemy.FractureStep)
	local absorbed = 0
	if enemy.Shield > 0 then
		absorbed = math.min(enemy.Shield, total)
		enemy.Shield -= absorbed
		total -= absorbed
		model:SetAttribute("Shield", math.ceil(enemy.Shield))
		if total <= 0 then
			if source then
				report(enemy, source, hitType, absorbed, absorbed, false)
			end
			return absorbed
		end
	end
	local before = humanoid.Health
	humanoid:TakeDamage(total)
	if executeBelow and executeBelow > 0 and humanoid.Health > 0 and humanoid.Health < humanoid.MaxHealth * executeBelow then
		humanoid:TakeDamage(humanoid.Health)
	end
	-- Grondslag (Colossus): één keer, als hij onder de grens zakt.
	local slam = enemy.Slam
	if slam and not enemy.SlamDone and humanoid.Health > 0 and humanoid.Health < humanoid.MaxHealth * slam.AtHealth then
		enemy.SlamDone = true
		EnemyService.EnemySlam:Fire(model, enemy.Root.Position, slam.Radius, slam.Duration)
	end
	local dealt = absorbed + before - humanoid.Health
	if source then
		report(enemy, source, hitType, dealt, absorbed, before > 0 and humanoid.Health <= 0)
	end
	return dealt
end

-- Zet het genezen van een vijand aan of uit (BossService, fase 3 van Thornmaw).
-- regen = { Percent = deel van max HP per seconde, Delay = seconden zonder schade } of nil.
-- Vuurschade houdt genezen altijd even tegen.
function EnemyService.SetRegen(model: Model, regen: { Percent: number, Delay: number }?)
	local enemy = enemyByModel[model]
	if enemy then
		enemy.Regen = regen
	end
end

-- Hoe ver deze vijand langs het pad is (studs vanaf de start), of nil als hij niet (meer) loopt.
function EnemyService.GetDistance(model: Model): number?
	local enemy = enemyByModel[model]
	if enemy and enemy.Alive then
		return enemy.Distance
	end
	return nil
end

-- Brandt deze vijand nu (vuurschade in de laatste seconden)?
function EnemyService.IsBurning(model: Model): boolean
	local enemy = enemyByModel[model]
	return enemy ~= nil and enemy.BurnTimeLeft > 0
end

-- Hoeveel schild heeft deze vijand nog? (0 als hij geen schild heeft)
function EnemyService.GetShield(model: Model): number
	local enemy = enemyByModel[model]
	return if enemy then enemy.Shield else 0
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
	if enemy.Shield > 0 then
		percent /= 2 -- schild: slows werken half
	end
	percent *= 1 - enemy.CrowdControlResist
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
-- startDistance (optioneel): hoe ver langs het pad hij begint (voor Voidlings uit een Void Hatcher).
function EnemyService.Spawn(enemyTypeKey: string, waveNumber: number, startDistance: number?): Model?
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
	local shield = 0
	if type(stats.Shield) == "number" and stats.Shield > 0 then
		shield = math.round(stats.Shield * WaveConfig.GetHealthMultiplier(waveNumber))
		model:SetAttribute("MaxShield", shield)
		model:SetAttribute("Shield", shield)
	end

	model:SetAttribute("EnemyType", enemyTypeKey)
	model:SetAttribute("RewardCash", stats.RewardCash)
	model:SetAttribute("BaseDamage", stats.BaseDamage)

	-- Modellen van meerdere delen (zoals de boss): vastgezette delen aan het root part lassen,
	-- zodat ze meebewegen als het root part verplaatst wordt.
	local welded: { [BasePart]: boolean } = {}
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant ~= root and descendant.Anchored then
			welded[descendant] = true
			descendant.Anchored = false
			descendant.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = descendant
			weld.Parent = descendant
		end
	end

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
		Distance = math.clamp(startDistance or 0, 0, pathLength * 0.999),
		Segment = 1,
		Alive = true,
		SlowPercent = 0,
		SlowTimeLeft = 0,
		StunTimeLeft = 0,
		FractureStacks = 0,
		FractureStep = 0,
		FractureTimeLeft = 0,
		Wave = waveNumber,
		Shield = shield,
		Regen = stats.Regen,
		TimeSinceDamage = 0,
		BurnTimeLeft = 0,
		SplitInto = stats.SplitInto,
		SpeedAura = stats.SpeedAura,
		Slam = stats.Slam,
		SlamDone = false,
		CrowdControlResist = if type(stats.CrowdControlResist) == "number" then math.clamp(stats.CrowdControlResist, 0, 1) else 0,
		IsBoss = type(stats.Boss) == "table",
		LastSource = nil, -- bron van de laatste treffer (attributie van de kill)
		LastHitType = nil,
	}
	enemyByModel[model] = enemy

	root.CFrame = getPathCFrame(enemy)
	model.Parent = enemiesFolder

	-- Losse parts die niet aan het root part vastzitten, zouden vallen en een
	-- netwerk-eigenaar kunnen krijgen. Die zetten we vast en melden we.
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and not welded[descendant] and not descendant.Anchored and descendant.AssemblyRootPart ~= root then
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
		-- Void Hatcher: uiteenvallen in kleinere vijanden, net achter zijn plek.
		local split = enemy.SplitInto
		if split and type(split.Type) == "string" and type(split.Count) == "number" then
			for index = 1, math.floor(split.Count) do
				EnemyService.Spawn(split.Type, enemy.Wave, enemy.Distance - (index - 1) * 1.5)
			end
		end
		local killer = nil
		local source = enemy.LastSource
		if source then
			killer = makeInfo(source, enemy.LastHitType)
		end
		EnemyService.EnemyKilled:Fire(enemy.TypeKey, enemy.Reward, model, killer)
		task.delay(DEATH_CLEANUP_DELAY, function()
			if model.Parent then
				model:Destroy()
			end
		end)
	end)

	table.insert(activeEnemies, enemy)
	EnemyService.EnemySpawned:Fire(model, enemyTypeKey)
	return model
end

return EnemyService
