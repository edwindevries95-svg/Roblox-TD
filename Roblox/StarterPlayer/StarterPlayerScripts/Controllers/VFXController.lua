--[[
	VFXController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > VFXController (ModuleScript)

	Tekent de aanvallen van Guardians. Alleen voor het oog: de server heeft de schade
	al gedaan (GDD hoofdstuk 16: projectielen zijn alleen visueel op de client).

	Luistert naar ReplicatedStorage > Remotes > GuardianFired (model, van, naar).
	Het effect hangt af van GuardianConfig (Effect en EffectColor):
	- "Arrow": een pijl die naar het doel vliegt (Boogschutter)
	- "Bolt":  een gloeiende bol die naar het doel vliegt (Kristalmagiër)
	- "Slam":  een vuurring op de grond, zo groot als de splash-straal (Lavahamer)
	- "Slash": een korte flits bij het doel (Gehoornde Ridder, Vesper)
	- "Chain": een bliksemflits van doel naar doel (Sparkwright)
	- "Mortar": een kogel in een boog, een ontploffing en een lavaplas die even blijft liggen (Ignar)
	- "Pulse": een golf rond de Guardian, zo groot als zijn range (Sylvaran)
	- "Harvest": gouden vonkjes boven de Guardian na een wave (Mossback Tender)
	- "None": niets (Seraphine: haar aura-ring staat al op het model)
	Zijn "van" en "naar" hetzelfde punt, dan is het een golf rond de Guardian
	(bijvoorbeeld de lichtgolf van Kael).

	Vertraagde vijanden (attribuut SlowPercent) kleuren blauw, alleen op dit scherm.
	Vijanden met een schild (attribuut Shield > 0, Prism Sentinel) krijgen een lichtblauwe gloed.
	Remotes > EnemyEffect("Slam", positie, straal): een donkerpaarse schokgolf (Colossus).
	Guardians met het attribuut Disabled (door die schokgolf) worden grijs tot ze weer werken.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GuardianConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GuardianConfig"))

local PROJECTILE_SPEED = 70 -- studs per seconde (niet te snel, zodat je de pijl ziet vliegen)
local DEFAULT_COLOR = Color3.fromRGB(190, 90, 255)
local SLOW_TINT = Color3.fromRGB(120, 180, 255)
local SHIELD_COLOR = Color3.fromRGB(150, 230, 255)
local SLAM_COLOR = Color3.fromRGB(110, 40, 160)
local DISABLED_COLOR = Color3.fromRGB(90, 90, 100)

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
	ring.CFrame = CFrame.new(at.X, at.Y - 1.5, at.Z) * CFrame.Angles(0, 0, math.rad(90))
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
	return GuardianConfig.GetStats(guardianId, level, if path == "" then nil else path)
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
	ring.CFrame = CFrame.new(center.X, center.Y - 1.8, center.Z) * CFrame.Angles(0, 0, math.rad(90))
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
local function mortar(from: Vector3, to: Vector3, color: Color3, stats)
	local shell = makeEffectPart("MortarShell", Vector3.new(1.2, 1.2, 1.2), color)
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
				local pool = makeEffectPart("LavaPool", Vector3.new(0.2, diameter, diameter), Color3.fromRGB(255, 80, 10))
				pool.Shape = Enum.PartType.Cylinder
				pool.Transparency = 0.35
				pool.CFrame = CFrame.new(to.X, to.Y - 1.9, to.Z) * CFrame.Angles(0, 0, math.rad(90))
				pool.Parent = Workspace
				TweenService:Create(pool, TweenInfo.new(lavaDuration, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
				destroyAfter(pool, lavaDuration)
			end
		end
	end)
end

local function onGuardianFired(model, from, to)
	if not isFiniteVector(from) or not isFiniteVector(to) then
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
		slam(to, stats and stats.SplashRadius or 4, color)
	elseif effect == "Slash" then
		slash(from, to, color)
	elseif effect == "Chain" then
		lightning(from, to, color)
	elseif effect == "Mortar" then
		mortar(from, to, color, stats)
	else
		flyProjectile(from, to, color, effect == "Bolt")
	end
end

-- Kleurt een vertraagde vijand blauw en zet de kleur terug als de slow voorbij is.
local function watchEnemy(model: Instance)
	if not model:IsA("Model") then
		return
	end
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

-- Een Guardian die door een grondslag is uitgeschakeld, wordt grijs.
local function watchGuardian(model: Instance)
	if not model:IsA("Model") then
		return
	end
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
local function onEnemyEffect(kind, position, radius)
	if kind == "Slam" and isFiniteVector(position) and type(radius) == "number" and radius == radius then
		pulse(position + Vector3.new(0, 2, 0), math.clamp(radius, 1, 50), SLAM_COLOR)
		slam(position, math.clamp(radius, 1, 50) * 0.6, SLAM_COLOR)
	end
end

function VFXController.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local firedRemote = remotes:WaitForChild("GuardianFired")
	firedRemote.OnClientEvent:Connect(onGuardianFired)
	task.spawn(function()
		remotes:WaitForChild("EnemyEffect").OnClientEvent:Connect(onEnemyEffect)
	end)
	task.spawn(function()
		local guardians = Workspace:WaitForChild("ActiveGuardians")
		guardians.ChildAdded:Connect(watchGuardian)
		for _, child in ipairs(guardians:GetChildren()) do
			watchGuardian(child)
		end
	end)

	task.spawn(function()
		local enemies = Workspace:WaitForChild("ActiveEnemies")
		enemies.ChildAdded:Connect(watchEnemy)
		for _, child in ipairs(enemies:GetChildren()) do
			watchEnemy(child)
		end
	end)
end

return VFXController
