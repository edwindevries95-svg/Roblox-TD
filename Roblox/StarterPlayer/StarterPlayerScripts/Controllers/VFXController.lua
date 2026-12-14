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
	- "Slash": een korte flits bij het doel (Gehoornde Ridder)

	Vertraagde vijanden (attribuut SlowPercent) kleuren blauw, alleen op dit scherm.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GuardianConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GuardianConfig"))

local PROJECTILE_SPEED = 70 -- studs per seconde (niet te snel, zodat je de pijl ziet vliegen)
local DEFAULT_COLOR = Color3.fromRGB(190, 90, 255)
local SLOW_TINT = Color3.fromRGB(120, 180, 255)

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

local function onGuardianFired(model, from, to)
	if not isFiniteVector(from) or not isFiniteVector(to) then
		return
	end

	local guardianId = typeof(model) == "Instance" and model:GetAttribute("GuardianId") or nil
	local base = guardianId and GuardianConfig.Guardians[guardianId]
	local effect = base and base.Effect or "Arrow"
	local color = base and base.EffectColor or DEFAULT_COLOR

	if effect == "Slam" then
		local level = model:GetAttribute("Level") or 0
		local path = model:GetAttribute("Path")
		local stats = GuardianConfig.GetStats(guardianId, level, if path == "" then nil else path)
		slam(to, stats and stats.SplashRadius or 4, color)
	elseif effect == "Slash" then
		slash(from, to, color)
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
end

function VFXController.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local firedRemote = remotes:WaitForChild("GuardianFired")
	firedRemote.OnClientEvent:Connect(onGuardianFired)

	task.spawn(function()
		local enemies = Workspace:WaitForChild("ActiveEnemies")
		enemies.ChildAdded:Connect(watchEnemy)
		for _, child in ipairs(enemies:GetChildren()) do
			watchEnemy(child)
		end
	end)
end

return VFXController
