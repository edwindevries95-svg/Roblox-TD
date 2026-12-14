--[[
	HUDController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > HUDController (ModuleScript)

	Toont linksboven de levens van de basis, de wave en je Essence (GDD hoofdstuk 15).
	Leest alleen wat de server publiceert:
	- Workspace-attributen BaseHealth, BaseMaxHealth, CurrentWave en MatchState
	- het attribuut Essence op je eigen Player

	Tijdelijke opmaak. De echte UI komt in Fase 8; dan verhuist de ScreenGui naar StarterGui.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WaveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("WaveConfig"))

local player = Players.LocalPlayer

local STATE_TEXT = {
	Idle = "Wacht op start",
	Starting = "Het potje begint zo",
	Running = "Bezig",
	Intermission = "Pauze",
	Victory = "Gewonnen!",
	Defeat = "Verloren",
	Stopped = "Gestopt",
}

local HUDController = {}

local function makeLabel(parent: Instance, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, 26)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.5
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = parent
	return label
end

function HUDController.Init()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "HUD"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = player:WaitForChild("PlayerGui")

	local frame = Instance.new("Frame")
	frame.Name = "Stats"
	frame.Position = UDim2.fromOffset(16, 60)
	frame.Size = UDim2.fromOffset(240, 90)
	frame.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
	frame.BackgroundTransparency = 0.35
	frame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 6)
	padding.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local healthLabel = makeLabel(frame, 1)
	local waveLabel = makeLabel(frame, 2)
	local essenceLabel = makeLabel(frame, 3)
	essenceLabel.TextColor3 = Color3.fromRGB(200, 150, 255)

	local function updateHealth()
		local health = Workspace:GetAttribute("BaseHealth") or 0
		local maxHealth = Workspace:GetAttribute("BaseMaxHealth") or 0
		healthLabel.Text = string.format("Basis: %d / %d", health, maxHealth)
	end

	local function updateWave()
		local wave = Workspace:GetAttribute("CurrentWave") or 0
		local state = Workspace:GetAttribute("MatchState") or "Idle"
		local total = (WaveConfig.Match and WaveConfig.Match.TotalWaves) or 0
		waveLabel.Text = string.format("Wave %d / %d  ·  %s", wave, total, STATE_TEXT[state] or state)
	end

	local function updateEssence()
		essenceLabel.Text = string.format("Essence: %d", player:GetAttribute("Essence") or 0)
	end

	Workspace:GetAttributeChangedSignal("BaseHealth"):Connect(updateHealth)
	Workspace:GetAttributeChangedSignal("BaseMaxHealth"):Connect(updateHealth)
	Workspace:GetAttributeChangedSignal("CurrentWave"):Connect(updateWave)
	Workspace:GetAttributeChangedSignal("MatchState"):Connect(updateWave)
	player:GetAttributeChangedSignal("Essence"):Connect(updateEssence)

	updateHealth()
	updateWave()
	updateEssence()
end

return HUDController
