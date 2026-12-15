--[[
	VFXController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > VFXController (ModuleScript)

	Tekent de aanvallen van Guardians. Alleen voor het oog: de server heeft de schade
	al gedaan (GDD hoofdstuk 16: projectielen zijn alleen visueel op de client).

	Luistert naar ReplicatedStorage > Remotes > GuardianFired (model, van, naar).
	Het effect hangt af van GuardianConfig (Effect en EffectColor):
	- "Arrow": een pijl die naar het doel vliegt (Boogschutter)
	- "Bolt":  een gloeiende bol die naar het doel vliegt (Kristalmagiër)
	- "Slam":  een vuurring op de grond, zo groot als de splash-straal; met AOE.Center = "Self"
	           rond de Guardian zelf (Lavahamer)
	- "Slash": een korte flits bij het doel (Gehoornde Ridder, Vesper)
	- "Chain": een bliksemflits van doel naar doel (Sparkwright)
	- "Mortar": een kogel in een boog, een ontploffing en een lavaplas die even blijft liggen (Ignar)
	- "Flask":  een fles in een boog en een gifplas in de kleur van de Guardian (Grimspore)
	- "Pulse": een golf rond de Guardian, zo groot als zijn range (Sylvaran)
	- "Harvest": gouden vonkjes boven de Guardian na een wave (Mossback Tender)
	- "None": niets (Seraphine: haar aura-ring staat al op het model)
	Zijn "van" en "naar" hetzelfde punt, dan is het een golf rond de Guardian
	(bijvoorbeeld de lichtgolf van Kael).
	Gebiedsaanvallen in een vorm (4e argument van GuardianFired, zie AOE in GuardianConfig):
	- "Line":   een lichtstraal zo breed en lang als de lijn
	- "Cone":   een waaier van stralen over de hoek van de kegel
	- "Global": een grote golf over het veld en een flits bij het doel
	AOE.VisualEffect kan een ander van deze effecten kiezen ("Line", "Cone" of "Global").

	AOE-debug (alleen Studio, attribuut AOEDebug op je speler): Remotes > AOEDebug stuurt de
	vorm en de treffers van je eigen gebiedsaanvallen. Die worden 1 seconde doorzichtig rood
	getekend, met de schade per vijand (geel = crit).

	Vertraagde vijanden (attribuut SlowPercent) kleuren blauw, alleen op dit scherm.
	Vijanden met een schild (attribuut Shield > 0, Prism Sentinel) krijgen een lichtblauwe gloed.
	Remotes > EnemyEffect("Slam", positie, straal): een donkerpaarse schokgolf (Colossus).
	Guardians met het attribuut Disabled (door die schokgolf) worden grijs tot ze weer werken.

	Extra feedback (alleen op dit scherm, de server weet er niets van):
	- Boven iedere vijand een eigen levensbalk (groen → geel → rood) met een lichtblauwe
	  balk voor het schild. Elites (Colossus) krijgen een grotere balk met hun naam.
	  De standaard Roblox-balk wordt verborgen.
	- Schadegetallen die omhoog zweven. Per vijand opgeteld per 0,2 s, zodat het niet
	  te druk wordt (maximaal 30 tegelijk). Wit = schade, lichtblauw = schild, oranje = vuur.
	- Een vijand die doodgaat, spat uit elkaar in glasscherven, met "+beloning" in paars.
	- Een nieuwe Guardian landt met een ring en vonken in de kleur van zijn rarity.
	- Een upgrade geeft gouden vonken en de tekst "UPGRADE!".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GuardianConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GuardianConfig"))
local WaveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("WaveConfig"))
local ProfileConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ProfileConfig"))
local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

local PROJECTILE_SPEED = 70 -- studs per seconde (niet te snel, zodat je de pijl ziet vliegen)
local DEFAULT_COLOR = Color3.fromRGB(190, 90, 255)
local SLOW_TINT = Color3.fromRGB(120, 180, 255)
local SHIELD_COLOR = Color3.fromRGB(150, 230, 255)
local SLAM_COLOR = Color3.fromRGB(110, 40, 160)
local DISABLED_COLOR = Color3.fromRGB(90, 90, 100)
local BURN_COLOR = Color3.fromRGB(255, 150, 60)
local HEALTH_HIGH = Color3.fromRGB(90, 230, 110)
local HEALTH_MID = Color3.fromRGB(255, 210, 60)
local HEALTH_LOW = Color3.fromRGB(255, 70, 80)
local MAX_FLOATING_TEXTS = 30 -- maximaal zoveel schadegetallen tegelijk in beeld
local DAMAGE_FLUSH_TIME = 0.2 -- schade per vijand wordt zo lang opgeteld

local VFXController = {}

local function isFiniteVector(value): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	for _, number in ipairs({ value.X, value.Y, value.Z }) do
		if number ~= number or number == math.huge or number == -math.huge then
			return false
		end
	end
	return true
end

local function makeEffectPart(name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- De hoogte van de vloer onder een punt (issue #1). Kijkt recht omlaag en slaat vijanden,
-- Guardians en je eigen personage over (effecten hebben CanQuery uit). Lukt dat niet, dan de oude
-- schatting: fallbackDrop studs onder het punt.
local GROUND_RAY_UP = 2
local GROUND_RAY_DOWN = 40
local function groundY(position: Vector3, fallbackDrop: number): number
	local exclude = {}
	for _, name in ipairs({ "ActiveEnemies", "ActiveGuardians", "Waypoints" }) do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(exclude, folder)
		end
	end
	local localPlayer = game:GetService("Players").LocalPlayer
	if localPlayer and localPlayer.Character then
		table.insert(exclude, localPlayer.Character)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local origin = position + Vector3.new(0, GROUND_RAY_UP, 0)
	local result = Workspace:Raycast(origin, Vector3.new(0, -(GROUND_RAY_UP + GROUND_RAY_DOWN), 0), params)
	if result then
		return result.Position.Y
	end
	return position.Y - fallbackDrop
end

-- Een plat schijfje (cilinder) dat net boven de vloer ligt, met de bovenkant op lift studs.
local function onGround(position: Vector3, thickness: number, lift: number, fallbackDrop: number): CFrame
	local y = groundY(position, fallbackDrop) + lift - thickness / 2
	return CFrame.new(position.X, y, position.Z) * CFrame.Angles(0, 0, math.rad(90))
end

local function destroyAfter(part: Instance, seconds: number)
	task.delay(seconds, function()
		part:Destroy()
	end)
end

-- Een pijl of bol die van "from" naar "to" vliegt.
local function flyProjectile(from: Vector3, to: Vector3, color: Color3, isBolt: boolean)
	local distance = (to - from).Magnitude
	if distance < 0.1 then
		return
	end
	-- Een korte flits bij de schutter, zodat je ziet wie er schiet.
	local flash = makeEffectPart("MuzzleFlash", Vector3.new(1, 1, 1), color)
	flash.Shape = Enum.PartType.Ball
	flash.Transparency = 0.2
	flash.CFrame = CFrame.new(from)
	flash.Parent = Workspace
	TweenService:Create(flash, TweenInfo.new(0.15), { Size = Vector3.new(2, 2, 2), Transparency = 1 }):Play()
	destroyAfter(flash, 0.15)

	local size = if isBolt then Vector3.new(1, 1, 1) else Vector3.new(0.35, 0.35, 2.5)
	local projectile = makeEffectPart(if isBolt then "Bolt" else "Arrow", size, color)
	if isBolt then
		projectile.Shape = Enum.PartType.Ball
	end
	projectile.CFrame = CFrame.lookAt(from, to)
	projectile.Parent = Workspace

	local duration = math.clamp(distance / PROJECTILE_SPEED, 0.1, 0.5)
	TweenService:Create(projectile, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		CFrame = CFrame.lookAt(to, to + (to - from).Unit),
	}):Play()
	destroyAfter(projectile, duration)
end

-- Een vuurring op de grond die groter wordt en vervaagt.
local function slam(at: Vector3, radius: number, color: Color3)
	local diameter = math.max(radius * 2, 1)
	local ring = makeEffectPart("Slam", Vector3.new(0.3, 1, 1), color)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.3
	-- Een cilinder ligt standaard op zijn zij; 90 graden draaien maakt hem plat.
	ring.CFrame = onGround(at, 0.3, 0.25, 1.5)
	ring.Parent = Workspace

	local duration = 0.3
	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, diameter, diameter),
		Transparency = 1,
	}):Play()
	destroyAfter(ring, duration)
end

-- Een korte, schuine flits bij het doel.
local function slash(from: Vector3, to: Vector3, color: Color3)
	local flash = makeEffectPart("Slash", Vector3.new(0.2, 0.2, 4), color)
	local flatFrom = Vector3.new(from.X, to.Y, from.Z)
	local look = if (to - flatFrom).Magnitude > 0.05 then CFrame.lookAt(flatFrom, to) else CFrame.new(to)
	flash.CFrame = CFrame.new(to) * look.Rotation * CFrame.Angles(0, math.rad(90), math.rad(35))
	flash.Parent = Workspace

	local duration = 0.18
	TweenService:Create(flash, TweenInfo.new(duration), { Transparency = 1 }):Play()
	destroyAfter(flash, duration)
end

-- De stats van een geplaatste Guardian (level en pad staan als attribuut op het model).
local function statsFor(model: Instance, guardianId: string)
	local level = model:GetAttribute("Level") or 0
	local path = model:GetAttribute("Path")
	local levelMultiplier = ProfileConfig.GetLevelMultiplier(model:GetAttribute("GuardianLevel"))
	return GuardianConfig.GetStats(guardianId, level, if path == "" then nil else path, levelMultiplier)
end

-- Een bliksemflits: een paar korte, schuine stukjes tussen twee punten.
local function lightning(from: Vector3, to: Vector3, color: Color3)
	local segments = 4
	local previous = from
	local random = Random.new()
	for index = 1, segments do
		local point = from:Lerp(to, index / segments)
		if index < segments then
			point += Vector3.new(random:NextNumber(-0.8, 0.8), random:NextNumber(-0.8, 0.8), random:NextNumber(-0.8, 0.8))
		end
		local length = (point - previous).Magnitude
		if length > 0.05 then
			local bolt = makeEffectPart("Lightning", Vector3.new(0.25, 0.25, length), color)
			bolt.CFrame = CFrame.lookAt(previous:Lerp(point, 0.5), point)
			bolt.Parent = Workspace
			TweenService:Create(bolt, TweenInfo.new(0.2), { Transparency = 1 }):Play()
			destroyAfter(bolt, 0.2)
		end
		previous = point
	end
end

-- Een golf rond de Guardian die uitdijt tot zijn range.
local function pulse(center: Vector3, radius: number, color: Color3)
	local diameter = math.max(radius * 2, 1)
	local ring = makeEffectPart("Pulse", Vector3.new(0.2, 2, 2), color)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.5
	ring.CFrame = onGround(center, 0.2, 0.2, 1.8)
	ring.Parent = Workspace
	local duration = 0.4
	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, diameter, diameter),
		Transparency = 1,
	}):Play()
	destroyAfter(ring, duration)
end

-- Gouden vonkjes die omhoog zweven (oogst).
local function harvest(center: Vector3, color: Color3)
	local random = Random.new()
	for _ = 1, 6 do
		local spark = makeEffectPart("Harvest", Vector3.new(0.5, 0.5, 0.5), color)
		spark.Shape = Enum.PartType.Ball
		local start = center + Vector3.new(random:NextNumber(-1.5, 1.5), random:NextNumber(0, 1.5), random:NextNumber(-1.5, 1.5))
		spark.CFrame = CFrame.new(start)
		spark.Parent = Workspace
		TweenService:Create(spark, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(start + Vector3.new(0, 4, 0)),
			Transparency = 1,
		}):Play()
		destroyAfter(spark, 1)
	end
end

-- Een kogel in een boog, dan een ontploffing en (als de Guardian dat heeft) een lavaplas.
-- poolColor (optioneel): kleur van de plas; standaard lava-oranje. isFlask: een kleine fles.
local function mortar(from: Vector3, to: Vector3, color: Color3, stats, poolColor: Color3?, isFlask: boolean?)
	local shellSize = if isFlask then Vector3.new(0.7, 0.9, 0.7) else Vector3.new(1.2, 1.2, 1.2)
	local shell = makeEffectPart(if isFlask then "SporeFlask" else "MortarShell", shellSize, color)
	shell.Shape = Enum.PartType.Ball
	shell.CFrame = CFrame.new(from)
	shell.Parent = Workspace
	local duration = 0.6
	local height = math.max(6, (to - from).Magnitude * 0.35)
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = math.min(1, (os.clock() - started) / duration)
		local position = from:Lerp(to, alpha) + Vector3.new(0, math.sin(alpha * math.pi) * height, 0)
		shell.CFrame = CFrame.new(position)
		if alpha >= 1 then
			connection:Disconnect()
			shell:Destroy()
			local radius = if stats then stats.SplashRadius else 4
			slam(to, radius, color)
			local lavaDuration = if stats then stats.LavaDuration else 0
			if lavaDuration > 0 then
				local diameter = math.max(radius, 3) * 2
				-- Iets dikker en met de bovenkant 0,15 boven de vloer: zakt niet weg en flikkert niet.
				local pool = makeEffectPart(if isFlask then "PoisonPool" else "LavaPool", Vector3.new(0.3, diameter, diameter), poolColor or Color3.fromRGB(255, 80, 10))
				pool.Shape = Enum.PartType.Cylinder
				pool.Transparency = 0.35
				pool.CFrame = onGround(to, 0.3, 0.15, 1.9)
				pool.Parent = Workspace
				TweenService:Create(pool, TweenInfo.new(lavaDuration, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
				destroyAfter(pool, lavaDuration)
			end
		end
	end)
end

-- Een lichtstraal over de lijn van een Line-aanval.
local function lineBlast(from: Vector3, to: Vector3, width: number, color: Color3)
	local flatTo = Vector3.new(to.X, from.Y, to.Z)
	local length = (flatTo - from).Magnitude
	if length < 0.1 then
		return
	end
	local beam = makeEffectPart("LineBlast", Vector3.new(math.max(width, 0.5), 0.4, length), color)
	beam.Transparency = 0.25
	beam.CFrame = CFrame.lookAt(from:Lerp(flatTo, 0.5), flatTo)
	beam.Parent = Workspace
	local duration = 0.35
	TweenService:Create(beam, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(math.max(width, 0.5) * 0.2, 0.1, length),
		Transparency = 1,
	}):Play()
	destroyAfter(beam, duration)
end

-- Een waaier van stralen over de hoek van een Cone-aanval.
local function coneBlast(from: Vector3, to: Vector3, angle: number, color: Color3)
	local flatTo = Vector3.new(to.X, from.Y, to.Z)
	local length = (flatTo - from).Magnitude
	if length < 0.1 then
		return
	end
	local rays = 5
	local half = math.rad(math.clamp(angle, 1, 360) / 2)
	for index = 0, rays - 1 do
		local turn = if rays > 1 then -half + (2 * half) * index / (rays - 1) else 0
		local direction = (CFrame.Angles(0, turn, 0) * (flatTo - from).Unit)
		local tip = from + direction * length
		local ray = makeEffectPart("ConeRay", Vector3.new(0.4, 0.3, length), color)
		ray.Transparency = 0.35
		ray.CFrame = CFrame.lookAt(from:Lerp(tip, 0.5), tip)
		ray.Parent = Workspace
		TweenService:Create(ray, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		destroyAfter(ray, 0.3)
	end
end

local function onGuardianFired(model, from, to, shape)
	if not isFiniteVector(from) or not isFiniteVector(to) then
		return
	end
	if shape == "Line" or shape == "Cone" or shape == "Global" then
		local guardianId = typeof(model) == "Instance" and model:GetAttribute("GuardianId") or nil
		local base = guardianId and GuardianConfig.Guardians[guardianId]
		local color = base and base.EffectColor or DEFAULT_COLOR
		local stats = if guardianId then statsFor(model, guardianId) else nil
		local visual = stats and stats.AOEVisualEffect
		if visual ~= "Line" and visual ~= "Cone" and visual ~= "Global" then
			visual = shape
		end
		if visual == "Line" then
			lineBlast(from, to, if stats then stats.AOEWidth else 2, color)
		elseif visual == "Cone" then
			coneBlast(from, to, if stats and stats.AOEAngle > 0 then stats.AOEAngle else 60, color)
		else
			pulse(from, 60, color)
			slam(to, 3, color)
		end
		return
	end

	local guardianId = typeof(model) == "Instance" and model:GetAttribute("GuardianId") or nil
	local base = guardianId and GuardianConfig.Guardians[guardianId]
	local effect = base and base.Effect or "Arrow"
	local color = base and base.EffectColor or DEFAULT_COLOR

	if effect == "None" then
		return
	end
	local stats = if guardianId then statsFor(model, guardianId) else nil

	if effect == "Harvest" then
		harvest(from, color)
	elseif (to - from).Magnitude < 0.1 then
		-- Golf rond de Guardian (Sylvaran, lichtgolf van Kael).
		pulse(from, if stats then stats.Range else 10, color)
	elseif effect == "Slam" then
		local at = to
		if stats and stats.AOECenter == "Self" and typeof(model) == "Instance" and model:IsA("Model") then
			-- Vuurring rond de Guardian zelf (Lavahamer). slam() zoekt de vloer eronder.
			local boxCFrame, boxSize = model:GetBoundingBox()
			at = Vector3.new(boxCFrame.Position.X, boxCFrame.Position.Y - boxSize.Y / 2 + 1.5, boxCFrame.Position.Z)
		end
		slam(at, stats and stats.SplashRadius or 4, color)
	elseif effect == "Slash" then
		slash(from, to, color)
	elseif effect == "Chain" then
		lightning(from, to, color)
	elseif effect == "Mortar" then
		mortar(from, to, color, stats)
	elseif effect == "Flask" then
		mortar(from, to, color, stats, color, true)
	else
		flyProjectile(from, to, color, effect == "Bolt")
	end
end

--------------------------------------------------------------------------------
-- Zwevende tekst, glasscherven, levensbalken
--------------------------------------------------------------------------------

local floatingTexts = 0

-- Tekst die op een plek in de wereld verschijnt, omhoog zweeft en vervaagt.
local function floatingText(position: Vector3, text: string, color: Color3, size: number, rise: number?, duration: number?)
	if floatingTexts >= MAX_FLOATING_TEXTS then
		return
	end
	floatingTexts += 1
	local lifetime = duration or 0.8
	local attachment = Instance.new("Attachment")
	attachment.Name = "FloatingText"
	attachment.Parent = Workspace.Terrain
	attachment.WorldPosition = position

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(160, 44)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 180
	billboard.Parent = attachment

	local label = UITheme.Title(billboard, text, size, color)
	label.Size = UDim2.fromScale(1, 1)
	UITheme.Pop(label)
	TweenService:Create(billboard, TweenInfo.new(lifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(0, rise or 2.5, 0),
	}):Play()
	task.delay(lifetime * 0.55, function()
		local fade = TweenInfo.new(lifetime * 0.45)
		TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
		end
	end)
	task.delay(lifetime, function()
		attachment:Destroy()
		floatingTexts -= 1
	end)
end

-- Een vijand spat uit elkaar in een paar glasscherven ("Gebroken glas en licht").
local function shatter(position: Vector3, color: Color3)
	local random = Random.new()
	for _ = 1, 6 do
		local shard = makeEffectPart("Shard", Vector3.new(random:NextNumber(0.3, 0.7), random:NextNumber(0.5, 1.1), 0.15), color)
		shard.Material = Enum.Material.Glass
		shard.Transparency = 0.15
		local start = CFrame.new(position) * CFrame.Angles(random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), 0)
		shard.CFrame = start
		shard.Parent = Workspace
		local direction = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.4, 1.2), random:NextNumber(-1, 1)).Unit
		TweenService:Create(shard, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(position + direction * random:NextNumber(2.5, 4.5)) * CFrame.Angles(random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), 0),
			Transparency = 1,
			Size = shard.Size * 0.4,
		}):Play()
		destroyAfter(shard, 0.55)
	end
	-- Een korte lichtflits in het midden.
	local flash = makeEffectPart("ShatterFlash", Vector3.new(1, 1, 1), UITheme.Lighten(color, 0.5))
	flash.Shape = Enum.PartType.Ball
	flash.Transparency = 0.3
	flash.CFrame = CFrame.new(position)
	flash.Parent = Workspace
	TweenService:Create(flash, TweenInfo.new(0.2), { Size = Vector3.new(3.5, 3.5, 3.5), Transparency = 1 }):Play()
	destroyAfter(flash, 0.2)
end

local function isElite(typeKey: string?): boolean
	local stats = typeKey and WaveConfig.EnemyTypes[typeKey]
	return stats ~= nil and (stats.Slam ~= nil or stats.SpeedAura ~= nil or stats.Boss ~= nil)
end

local function healthColor(fraction: number): Color3
	if fraction > 0.5 then
		return HEALTH_MID:Lerp(HEALTH_HIGH, (fraction - 0.5) * 2)
	end
	return HEALTH_LOW:Lerp(HEALTH_MID, fraction * 2)
end

-- Opgetelde schade per vijand, wordt iedere DAMAGE_FLUSH_TIME getoond.
type PendingDamage = { Health: number, Shield: number, Burning: boolean, Root: BasePart, Top: number }
local pendingDamage: { [Model]: PendingDamage } = {}

-- Levensbalk, schadegetallen en scherven voor één vijand.
local function setupEnemyFeedback(model: Model)
	local humanoid = model:WaitForChild("Humanoid", 5) :: Humanoid?
	local root = (model.PrimaryPart or model:WaitForChild("HumanoidRootPart", 5)) :: BasePart?
	if not humanoid or not root or not model.Parent then
		return
	end
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	local boxCFrame, boxSize = model:GetBoundingBox()
	local top = boxCFrame.Position.Y + boxSize.Y / 2 - root.Position.Y
	local typeKey = model:GetAttribute("EnemyType")
	local elite = isElite(typeKey)
	local mainColor = DEFAULT_COLOR
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 1 then
			mainColor = part.Color
			break
		end
	end

	-- De balk: in studs, zodat hij met de afstand meeschaalt.
	local width = if elite then 9 else math.clamp(boxSize.X * 1.3, 3, 6)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthBar"
	billboard.Adornee = root
	billboard.Size = UDim2.new(width, 0, if elite then 1.6 else 0.5, 0)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, top + (if elite then 1.6 else 0.9), 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 220
	billboard.Parent = model

	local barHolder = Instance.new("Frame")
	barHolder.AnchorPoint = Vector2.new(0, 1)
	barHolder.Position = UDim2.fromScale(0, 1)
	barHolder.Size = UDim2.fromScale(1, if elite then 0.45 else 1)
	barHolder.BackgroundColor3 = Color3.fromRGB(25, 20, 35)
	barHolder.BorderSizePixel = 0
	barHolder.Parent = billboard
	UITheme.Corner(barHolder, 6)
	UITheme.Stroke(barHolder, UITheme.Colors.Outline, 1.5)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = HEALTH_HIGH
	fill.BorderSizePixel = 0
	fill.Parent = barHolder
	UITheme.Corner(fill, 6)
	UITheme.Gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))

	local shieldFill: Frame? = nil
	if model:GetAttribute("MaxShield") then
		local shieldBar = Instance.new("Frame")
		shieldBar.Size = UDim2.fromScale(1, 0.5)
		shieldBar.BackgroundColor3 = SHIELD_COLOR
		shieldBar.BorderSizePixel = 0
		shieldBar.ZIndex = 2
		shieldBar.Parent = barHolder
		UITheme.Corner(shieldBar, 4)
		shieldFill = shieldBar
	end

	if elite then
		local nameLabel = UITheme.Title(billboard, (WaveConfig.EnemyTypes[typeKey] or {}).DisplayName or "", 16, Color3.fromRGB(255, 150, 210))
		nameLabel.Size = UDim2.fromScale(1, 0.5)
		nameLabel.TextScaled = true
	end

	local lastHealth = humanoid.Health
	local lastShield = model:GetAttribute("Shield") or 0
	local dead = false
	local function pending(): PendingDamage
		local entry = pendingDamage[model]
		if not entry then
			entry = { Health = 0, Shield = 0, Burning = false, Root = root, Top = top }
			pendingDamage[model] = entry
		end
		return entry
	end

	local function updateBar()
		local maxHealth = math.max(humanoid.MaxHealth, 1)
		local fraction = math.clamp(humanoid.Health / maxHealth, 0, 1)
		TweenService:Create(fill, TweenInfo.new(0.12), { Size = UDim2.fromScale(fraction, 1) }):Play()
		fill.BackgroundColor3 = healthColor(fraction)
		fill.Visible = fraction > 0.001
		if shieldFill then
			local maxShield = math.max(model:GetAttribute("MaxShield") or 1, 1)
			local shieldFraction = math.clamp((model:GetAttribute("Shield") or 0) / maxShield, 0, 1)
			shieldFill.Size = UDim2.fromScale(shieldFraction, 0.5)
			shieldFill.Visible = shieldFraction > 0.001
		end
	end

	humanoid.HealthChanged:Connect(function(health)
		local lost = lastHealth - health
		lastHealth = health
		if lost > 0 then
			local entry = pending()
			entry.Health += lost
			entry.Burning = model:GetAttribute("Burning") == true
		end
		updateBar()
		if health <= 0 and not dead then
			dead = true
			billboard.Enabled = false
			local position = root.Position
			shatter(position, mainColor)
			local reward = model:GetAttribute("RewardCash")
			if type(reward) == "number" and reward > 0 then
				floatingText(position + Vector3.new(0, top + 0.5, 0), "+" .. reward, UITheme.Colors.Essence, 20, 3, 1)
			end
		end
	end)
	model:GetAttributeChangedSignal("Shield"):Connect(function()
		local shield = model:GetAttribute("Shield") or 0
		local lost = lastShield - shield
		lastShield = shield
		if lost > 0 then
			pending().Shield += lost
		end
		updateBar()
	end)
	model.AncestryChanged:Connect(function()
		if not model.Parent then
			pendingDamage[model] = nil
		end
	end)
	updateBar()
end

-- Toont de opgetelde schade van alle vijanden als zwevende getallen.
local function flushDamage()
	local random = Random.new()
	for model, entry in pairs(pendingDamage) do
		local jitter = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1))
		local position = entry.Root.Position + Vector3.new(0, entry.Top + 0.3, 0) + jitter
		if entry.Shield >= 0.5 then
			floatingText(position, tostring(math.floor(entry.Shield + 0.5)), SHIELD_COLOR, 18)
		end
		if entry.Health >= 0.5 then
			local amount = math.floor(entry.Health + 0.5)
			local size = 18 + math.clamp(amount / 8, 0, 14)
			floatingText(position + Vector3.new(0, 0.6, 0), tostring(amount), if entry.Burning then BURN_COLOR else Color3.new(1, 1, 1), size)
		end
		pendingDamage[model] = nil
	end
end

-- Kleurt een vertraagde vijand blauw en zet de kleur terug als de slow voorbij is.
local function watchEnemy(model: Instance)
	if not model:IsA("Model") then
		return
	end
	task.spawn(setupEnemyFeedback, model)
	local originalColors: { [BasePart]: Color3 } = {}

	local function update()
		local slowed = (model:GetAttribute("SlowPercent") or 0) > 0
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and part.Transparency < 1 then
				if slowed then
					if not originalColors[part] then
						originalColors[part] = part.Color
					end
					part.Color = originalColors[part]:Lerp(SLOW_TINT, 0.6)
				elseif originalColors[part] then
					part.Color = originalColors[part]
					originalColors[part] = nil
				end
			end
		end
	end

	model:GetAttributeChangedSignal("SlowPercent"):Connect(update)
	update()

	-- Schild (Prism Sentinel): gloed zolang het schild er is.
	if model:GetAttribute("MaxShield") then
		local highlight = Instance.new("Highlight")
		highlight.Name = "ShieldGlow"
		highlight.FillColor = SHIELD_COLOR
		highlight.FillTransparency = 0.6
		highlight.OutlineColor = SHIELD_COLOR
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Parent = model
		local function updateShield()
			if (model:GetAttribute("Shield") or 0) <= 0 then
				highlight:Destroy()
			end
		end
		model:GetAttributeChangedSignal("Shield"):Connect(updateShield)
		updateShield()
	end
end

-- Ring en vonken als een Guardian geplaatst wordt, gouden vonken bij een upgrade.
local function guardianGround(model: Model): Vector3
	local boxCFrame, boxSize = model:GetBoundingBox()
	return Vector3.new(boxCFrame.Position.X, boxCFrame.Position.Y - boxSize.Y / 2 + 2, boxCFrame.Position.Z)
end

-- Eigen Guardians herkennen (battle-start stap 2): onder je eigen Guardians ligt een groene
-- ring. Wijs je de Guardian van een ander aan, dan zie je van wie hij is. Alleen op de client.
local OWN_RING_COLOR = Color3.fromRGB(90, 230, 130)
local function markOwner(model: Model)
	local ownerId = model:GetAttribute("OwnerUserId")
	local Players = game:GetService("Players")
	local localPlayer = Players.LocalPlayer
	if type(ownerId) ~= "number" or not localPlayer then
		return
	end
	if ownerId == localPlayer.UserId then
		if model:FindFirstChild("OwnerRing") then
			return
		end
		local boxCFrame, boxSize = model:GetBoundingBox()
		local ring = makeEffectPart("OwnerRing", Vector3.new(0.12, 3.6, 3.6), OWN_RING_COLOR)
		ring.Shape = Enum.PartType.Cylinder
		ring.Transparency = 0.35
		local bottom = boxCFrame.Position - Vector3.new(0, boxSize.Y / 2, 0)
		ring.CFrame = CFrame.new(bottom + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = model -- draait en beweegt mee met de Guardian
		return
	end
	if model:FindFirstChild("OwnerTag") then
		return
	end
	local owner = Players:GetPlayerByUserId(ownerId)
	local tag = Instance.new("BillboardGui")
	tag.Name = "OwnerTag"
	tag.Size = UDim2.fromOffset(160, 26)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	tag.AlwaysOnTop = true
	tag.Enabled = false
	tag.Adornee = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local label = UITheme.Text(tag, "Van " .. (if owner then owner.DisplayName else "een andere speler"), 15, UITheme.Colors.Text)
	label.Size = UDim2.fromScale(1, 1)
	UITheme.TextStroke(label)
	tag.Parent = model
end

local function watchGuardianEffects(model: Model, isNew: boolean)
	local function rarityColor(): Color3
		local base = GuardianConfig.Guardians[model:GetAttribute("GuardianId") or ""]
		local rarity = base and GuardianConfig.Rarities[base.Rarity]
		return if rarity then rarity.Color else UITheme.Colors.Gold
	end
	if isNew then
		-- De server zet GuardianId net na het toevoegen; even wachten.
		task.defer(function()
			if not model.Parent then
				return
			end
			local color = rarityColor()
			local ground = guardianGround(model)
			pulse(ground, 6, color)
			harvest(ground, color)
		end)
	end
	-- De server zet OwnerUserId net na het toevoegen.
	task.defer(markOwner, model)
	model:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		markOwner(model)
	end)

	local lastLevel = model:GetAttribute("Level") or 0
	model:GetAttributeChangedSignal("Level"):Connect(function()
		local level = model:GetAttribute("Level") or 0
		if level > lastLevel and model.Parent then
			local ground = guardianGround(model)
			harvest(ground + Vector3.new(0, 1, 0), UITheme.Colors.Gold)
			pulse(ground, 4, UITheme.Colors.Gold)
			local _, boxSize = model:GetBoundingBox()
			floatingText(ground + Vector3.new(0, boxSize.Y, 0), "UPGRADE!", UITheme.Colors.Gold, 24, 3, 1.1)
		end
		lastLevel = level
	end)
end

-- Een Guardian die door een grondslag is uitgeschakeld, wordt grijs.
local function watchGuardian(model: Instance, isNew: boolean?)
	if not model:IsA("Model") then
		return
	end
	watchGuardianEffects(model, isNew == true)
	local highlight: Highlight? = nil
	local function update()
		if model:GetAttribute("Disabled") == true then
			if not highlight then
				highlight = Instance.new("Highlight")
				highlight.Name = "DisabledGlow"
				highlight.FillColor = DISABLED_COLOR
				highlight.FillTransparency = 0.3
				highlight.OutlineColor = SLAM_COLOR
				highlight.Parent = model
			end
		elseif highlight then
			highlight:Destroy()
			highlight = nil
		end
	end
	model:GetAttributeChangedSignal("Disabled"):Connect(update)
	update()
end

-- Schokgolf van een Colossus.
--------------------------------------------------------------------------------
-- Boss (Remotes > BossEvent)
--------------------------------------------------------------------------------

local BOSS_WARN_COLOR = Color3.fromRGB(255, 60, 90)
local THORN_COLOR = Color3.fromRGB(30, 22, 36)
local SEED_COLOR = Color3.fromRGB(120, 220, 80)

-- Een rode cirkel op de grond die knippert: hier komt over `seconds` een aanval.
local function warningMarker(at: Vector3, seconds: number, radius: number)
	local diameter = radius * 2
	local disk = makeEffectPart("BossWarning", Vector3.new(0.2, diameter, diameter), BOSS_WARN_COLOR)
	disk.Shape = Enum.PartType.Cylinder
	disk.Transparency = 0.35
	disk.CFrame = CFrame.new(at.X, at.Y + 0.15, at.Z) * CFrame.Angles(0, 0, math.rad(90))
	disk.Parent = Workspace
	local blink = TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(disk, blink, { Transparency = 0.8 }):Play()
	floatingText(at + Vector3.new(0, 5, 0), "!", BOSS_WARN_COLOR, 40, 1, seconds)
	destroyAfter(disk, seconds)
end

-- Doornen schieten rondom een Guardian uit de grond en zakken na `duration` weer weg.
local function brambleWall(at: Vector3, duration: number)
	local random = Random.new()
	local count = 9
	for index = 1, count do
		local angle = (index / count) * math.pi * 2 + random:NextNumber(-0.15, 0.15)
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 2.4
		local height = random:NextNumber(3.5, 5)
		local thorn = makeEffectPart("Bramble", Vector3.new(0.6, height, 0.6), THORN_COLOR)
		thorn.Material = Enum.Material.SmoothPlastic -- doornen gloeien niet
		-- Schuin naar buiten, onder de grond beginnen.
		local tilt = CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, 0, math.rad(-18))
		local up = CFrame.new(at + offset + Vector3.new(0, height / 2 - 0.3, 0)) * tilt
		local down = up + Vector3.new(0, -height, 0)
		thorn.CFrame = down
		thorn.Parent = Workspace
		TweenService:Create(thorn, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = up }):Play()
		task.delay(duration, function()
			if thorn.Parent then
				TweenService:Create(thorn, TweenInfo.new(0.4), { CFrame = down, Transparency = 1 }):Play()
			end
		end)
		destroyAfter(thorn, duration + 0.4)
	end
	slam(at + Vector3.new(0, 1.5, 0), 3, THORN_COLOR)
	floatingText(at + Vector3.new(0, 6, 0), "INGESLOTEN!", BOSS_WARN_COLOR, 24, 2, 1.2)
end

-- Groene zaden spatten uit de boss (Zaadstorm).
local function seedBurst(at: Vector3)
	local random = Random.new()
	for _ = 1, 10 do
		local seed = makeEffectPart("Seed", Vector3.new(0.7, 0.7, 0.7), SEED_COLOR)
		seed.Shape = Enum.PartType.Ball
		seed.CFrame = CFrame.new(at)
		seed.Parent = Workspace
		local target = at + Vector3.new(random:NextNumber(-6, 6), random:NextNumber(1, 4), random:NextNumber(-6, 6))
		TweenService:Create(seed, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(target),
			Transparency = 1,
		}):Play()
		destroyAfter(seed, 0.6)
	end
	pulse(at, 8, SEED_COLOR)
end

local function onBossEvent(kind, ...)
	local args = table.pack(...)
	if kind == "Warn" then
		local attackKind, position, seconds = args[1], args[2], args[3]
		if isFiniteVector(position) and type(seconds) == "number" and seconds == seconds then
			local radius = if attackKind == "Bramble" then 3 else 6
			warningMarker(position, math.clamp(seconds, 0.2, 5), radius)
		end
	elseif kind == "Bramble" then
		local position, duration = args[1], args[2]
		if isFiniteVector(position) and type(duration) == "number" and duration == duration then
			brambleWall(position, math.clamp(duration, 0.5, 10))
		end
	elseif kind == "SeedBurst" then
		local position = args[1]
		if isFiniteVector(position) then
			seedBurst(position)
		end
	elseif kind == "Intro" then
		-- Boss verschijnt: een golf en een schokring in de kleur van zijn intro.
		local model, typeKey = args[1], args[2]
		local root = typeof(model) == "Instance" and model:IsA("Model") and (model.PrimaryPart or model:FindFirstChild("HumanoidRootPart"))
		if root and root:IsA("BasePart") then
			local stats = WaveConfig.EnemyTypes[typeKey]
			local intro = stats and stats.Boss and stats.Boss.Intro
			local color = (type(intro) == "table" and typeof(intro.Color) == "Color3" and intro.Color)
				or (typeof(WaveConfig.BossIntro and WaveConfig.BossIntro.Color) == "Color3" and WaveConfig.BossIntro.Color)
				or Color3.fromRGB(200, 110, 255)
			pulse(root.Position, 14, color)
			slam(root.Position, 9, color)
		end
	end
	-- "Phase" laat de HUDController zien (grote aankondiging), "Intro" de BossIntroController.
end

local function onEnemyEffect(kind, position, radius)
	if kind == "Slam" and isFiniteVector(position) and type(radius) == "number" and radius == radius then
		pulse(position + Vector3.new(0, 2, 0), math.clamp(radius, 1, 50), SLAM_COLOR)
		slam(position, math.clamp(radius, 1, 50) * 0.6, SLAM_COLOR)
	end
end

-- AOE-debug: de vorm doorzichtig rood, met de schade per vijand. Alleen voor jezelf, in Studio.
local DEBUG_COLOR = Color3.fromRGB(255, 60, 60)
local function debugPart(name: string, size: Vector3, cframe: CFrame, shape: Enum.PartType?)
	local part = makeEffectPart(name, size, DEBUG_COLOR)
	part.Material = Enum.Material.ForceField
	part.Transparency = 0.55
	if shape then
		part.Shape = shape
	end
	part.CFrame = cframe
	part.Parent = Workspace
	destroyAfter(part, 1)
end

local function onAOEDebug(guardianId, shapes, hits)
	if type(shapes) ~= "table" then
		return
	end
	for _, shape in ipairs(shapes) do
		local origin = shape.Origin
		if type(shape) == "table" and isFiniteVector(origin) then
			if shape.Type == "Circle" and type(shape.Radius) == "number" then
				local diameter = shape.Radius * 2
				debugPart("AOEDebugCircle", Vector3.new(0.2, diameter, diameter), onGround(origin, 0.2, 0.3, 1.5), Enum.PartType.Cylinder)
			elseif (shape.Type == "Line" or shape.Type == "Cone") and isFiniteVector(shape.Direction) and type(shape.Length) == "number" then
				local direction = Vector3.new(shape.Direction.X, 0, shape.Direction.Z)
				if direction.Magnitude > 1e-3 then
					direction = direction.Unit
					if shape.Type == "Line" then
						local tip = origin + direction * shape.Length
						debugPart("AOEDebugLine", Vector3.new(math.max(shape.Width or 1, 0.2), 0.3, shape.Length), CFrame.lookAt(origin:Lerp(tip, 0.5), tip))
					else
						local half = math.rad(math.clamp(shape.Angle or 60, 1, 360) / 2)
						for _, turn in ipairs({ -half, 0, half }) do
							local tip = origin + (CFrame.Angles(0, turn, 0) * direction) * shape.Length
							debugPart("AOEDebugCone", Vector3.new(0.3, 0.3, shape.Length), CFrame.lookAt(origin:Lerp(tip, 0.5), tip))
						end
					end
				end
			elseif shape.Type == "Global" then
				debugPart("AOEDebugGlobal", Vector3.new(0.2, 8, 8), CFrame.new(origin) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
			end
		end
	end
	if type(hits) == "table" then
		for _, hitInfo in ipairs(hits) do
			if type(hitInfo) == "table" and isFiniteVector(hitInfo.Position) and type(hitInfo.Damage) == "number" then
				local color = if hitInfo.Crit then Color3.fromRGB(255, 220, 60) else DEBUG_COLOR
				floatingText(hitInfo.Position + Vector3.new(0, 4, 0), string.format("%.1f", hitInfo.Damage), color, 18, 2, 1)
			end
		end
	end
	if type(guardianId) == "string" then
		print(string.format("[AOE-debug] %s: %d vorm(en), %d treffer(s)", guardianId, #shapes, if type(hits) == "table" then #hits else 0))
	end
end

function VFXController.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	task.spawn(function()
		-- Bestaat alleen in Studio (CombatService); in een gepubliceerde game wacht dit gewoon.
		local debugRemote = remotes:WaitForChild("AOEDebug", 30)
		if debugRemote then
			debugRemote.OnClientEvent:Connect(onAOEDebug)
		end
	end)
	local firedRemote = remotes:WaitForChild("GuardianFired")
	firedRemote.OnClientEvent:Connect(onGuardianFired)
	task.spawn(function()
		remotes:WaitForChild("EnemyEffect").OnClientEvent:Connect(onEnemyEffect)
	end)
	task.spawn(function()
		remotes:WaitForChild("BossEvent").OnClientEvent:Connect(onBossEvent)
	end)
	task.spawn(function()
		local guardians = Workspace:WaitForChild("ActiveGuardians")
		guardians.ChildAdded:Connect(function(child)
			watchGuardian(child, true)
		end)
		for _, child in ipairs(guardians:GetChildren()) do
			watchGuardian(child, false)
		end

		-- Aanwijzen met de muis: het label "Van ..." boven de Guardian van een ander.
		local UserInputService = game:GetService("UserInputService")
		local shownTag: BillboardGui? = nil
		local hoverElapsed = 0
		RunService.Heartbeat:Connect(function(deltaTime)
			hoverElapsed += deltaTime
			if hoverElapsed < 0.1 then
				return
			end
			hoverElapsed = 0
			local camera = Workspace.CurrentCamera
			local found: BillboardGui? = nil
			if camera and UserInputService.MouseEnabled then
				local mouse = UserInputService:GetMouseLocation()
				local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { guardians }
				local result = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
				local hit = result and result.Instance
				while hit and hit.Parent ~= guardians do
					hit = hit.Parent
				end
				local tag = hit and hit:FindFirstChild("OwnerTag")
				if tag and tag:IsA("BillboardGui") then
					found = tag
				end
			end
			if found ~= shownTag then
				if shownTag then
					shownTag.Enabled = false
				end
				if found then
					found.Enabled = true
				end
				shownTag = found
			end
		end)
	end)

	task.spawn(function()
		-- Schadegetallen iedere DAMAGE_FLUSH_TIME tonen.
		local elapsed = 0
		RunService.Heartbeat:Connect(function(deltaTime)
			elapsed += deltaTime
			if elapsed >= DAMAGE_FLUSH_TIME then
				elapsed = 0
				flushDamage()
			end
		end)

		local enemies = Workspace:WaitForChild("ActiveEnemies")
		enemies.ChildAdded:Connect(watchEnemy)
		for _, child in ipairs(enemies:GetChildren()) do
			watchEnemy(child)
		end
	end)
end

return VFXController
