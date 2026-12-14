--[[
	VFXController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > VFXController (ModuleScript)

	Tekent een pijl als een Guardian schiet. Alleen voor het oog: de server heeft de
	schade al gedaan (GDD hoofdstuk 16: projectielen zijn alleen visueel op de client).

	Luistert naar ReplicatedStorage > Remotes > GuardianFired (model, van, naar).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ARROW_SPEED = 120 -- studs per seconde
local ARROW_COLOR = Color3.fromRGB(190, 90, 255)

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

local function drawArrow(from: Vector3, to: Vector3)
	local distance = (to - from).Magnitude
	if distance < 0.1 then
		return
	end

	local arrow = Instance.new("Part")
	arrow.Name = "Arrow"
	arrow.Size = Vector3.new(0.15, 0.15, 1.4)
	arrow.Color = ARROW_COLOR
	arrow.Material = Enum.Material.Neon
	arrow.Anchored = true
	arrow.CanCollide = false
	arrow.CanQuery = false
	arrow.CanTouch = false
	arrow.CastShadow = false
	arrow.CFrame = CFrame.lookAt(from, to)
	arrow.Parent = Workspace

	local duration = math.clamp(distance / ARROW_SPEED, 0.05, 0.4)
	local tween = TweenService:Create(arrow, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		CFrame = CFrame.lookAt(to, to + (to - from).Unit),
	})
	tween:Play()
	task.delay(duration, function()
		arrow:Destroy()
	end)
end

function VFXController.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local firedRemote = remotes:WaitForChild("GuardianFired")
	firedRemote.OnClientEvent:Connect(function(_model, from, to)
		if isFiniteVector(from) and isFiniteVector(to) then
			drawArrow(from, to)
		end
	end)
end

return VFXController
