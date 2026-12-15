--[[
	LobbyController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > LobbyController (ModuleScript)

	Twee taken in Prism Haven (de lobby):

	1. Beweging. De server (MapService/LobbyKit) bouwt alles stil en zet attributen op
	   onderdelen die moeten bewegen: FX = true, plus FXSpin (graden per seconde),
	   FXBob (studs op en neer), FXBobSpeed (keer per seconde), FXOrbit (straal),
	   FXOrbitSpeed (graden per seconde), FXOrbitCenter (Vector3) en FXPhase (0-1).
	   Deze controller beweegt ze alleen op jouw scherm (vloeiend, geen netwerkverkeer),
	   en alleen als je in de lobby bent. Het zijn versieringen zonder botsing.

	2. "Mijn scores": E bij de ranglijsten (prompt met Kiosk = "Scores") opent een klein
	   scherm met je overwinningen, hoogste wave, aantal Guardians en potjes. De cijfers
	   komen van de server (speler-attributen StatVictories, StatHighestWave, StatGuardians,
	   StatMatches, gezet door de DataService).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

local LobbyController = {}

local player = Players.LocalPlayer
local PANEL_NAME = "Scores"

type Mover = {
	Part: BasePart,
	Base: CFrame,
	Spin: number,
	Bob: number,
	BobSpeed: number,
	Orbit: number,
	OrbitSpeed: number,
	OrbitCenter: Vector3?,
	Phase: number,
}

local movers: { Mover } = {}
local known: { [BasePart]: boolean } = {}

local scoresPanel: Frame
local scoreLabels: { [string]: TextLabel } = {}

--------------------------------------------------------------------------------
-- Beweging
--------------------------------------------------------------------------------

local function number(part: Instance, name: string, default: number): number
	local value = part:GetAttribute(name)
	if type(value) == "number" and value == value then
		return value
	end
	return default
end

local function addMover(part: Instance)
	if not part:IsA("BasePart") or known[part] or part:GetAttribute("FX") ~= true then
		return
	end
	known[part] = true
	local center = part:GetAttribute("FXOrbitCenter")
	table.insert(movers, {
		Part = part,
		Base = part.CFrame,
		Spin = math.rad(number(part, "FXSpin", 0)),
		Bob = number(part, "FXBob", 0),
		BobSpeed = number(part, "FXBobSpeed", 0.5),
		Orbit = number(part, "FXOrbit", 0),
		OrbitSpeed = math.rad(number(part, "FXOrbitSpeed", 0)),
		OrbitCenter = if typeof(center) == "Vector3" then center else nil,
		Phase = number(part, "FXPhase", 0),
	})
end

local function watchLobby(lobby: Instance)
	for _, descendant in ipairs(lobby:GetDescendants()) do
		addMover(descendant)
	end
	lobby.DescendantAdded:Connect(addMover)
end

local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function step()
	if player:GetAttribute("Location") == "Arena" or #movers == 0 then
		return
	end
	local now = os.clock()
	table.clear(parts)
	table.clear(frames)
	for _, mover in ipairs(movers) do
		local part = mover.Part
		if part.Parent then
			local base = mover.Base
			local position = base.Position
			if mover.Orbit > 0 and mover.OrbitCenter then
				local angle = now * mover.OrbitSpeed + mover.Phase * math.pi * 2
				position = mover.OrbitCenter + Vector3.new(math.cos(angle), 0, math.sin(angle)) * mover.Orbit
			end
			if mover.Bob ~= 0 then
				position += Vector3.new(0, math.sin((now * mover.BobSpeed + mover.Phase) * math.pi * 2) * mover.Bob, 0)
			end
			local rotation = base - base.Position
			if mover.Spin ~= 0 then
				rotation = CFrame.Angles(0, now * mover.Spin, 0) * rotation
			end
			table.insert(parts, part)
			table.insert(frames, CFrame.new(position) * rotation)
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

--------------------------------------------------------------------------------
-- Mijn scores
--------------------------------------------------------------------------------

local SCORES = {
	{ Key = "StatVictories", Name = "Overwinningen", Color = UITheme.Colors.Gold },
	{ Key = "StatHighestWave", Name = "Hoogste wave", Color = Color3.fromRGB(120, 225, 255) },
	{ Key = "StatGuardians", Name = "Guardians", Color = UITheme.Colors.Essence },
	{ Key = "StatMatches", Name = "Potjes gespeeld", Color = UITheme.Colors.Text },
}

local function refreshScores()
	for _, info in ipairs(SCORES) do
		local value = player:GetAttribute(info.Key)
		scoreLabels[info.Key].Text = if type(value) == "number" then tostring(value) else "-"
	end
end

function LobbyController.CloseScores()
	scoresPanel.Visible = false
	if player:GetAttribute("OpenPanel") == PANEL_NAME then
		player:SetAttribute("OpenPanel", nil)
	end
end

function LobbyController.OpenScores()
	if player:GetAttribute("Location") == "Arena" then
		return
	end
	refreshScores()
	player:SetAttribute("OpenPanel", PANEL_NAME)
	if not scoresPanel.Visible then
		scoresPanel.Visible = true
		UITheme.Pop(scoresPanel)
	end
end

local function buildScores()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Scores"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 5
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = player:WaitForChild("PlayerGui")
	local root = UITheme.ScaledRoot(screenGui, "Root", 58)

	scoresPanel = Instance.new("Frame")
	scoresPanel.Name = "Panel"
	scoresPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	scoresPanel.Position = UDim2.fromScale(0.5, 0.45)
	scoresPanel.Size = UDim2.fromOffset(400, 300)
	scoresPanel.Visible = false
	scoresPanel.Parent = root
	UITheme.StylePanel(scoresPanel, UITheme.Colors.Gold)

	local title = UITheme.Title(scoresPanel, "Mijn scores", 30, UITheme.Colors.Gold)
	title.Position = UDim2.fromOffset(0, 12)
	title.Size = UDim2.new(1, 0, 0, 36)

	for index, info in ipairs(SCORES) do
		local row = Instance.new("Frame")
		row.Name = info.Key
		row.Position = UDim2.fromOffset(24, 56 + (index - 1) * 46)
		row.Size = UDim2.new(1, -48, 0, 38)
		row.Parent = scoresPanel
		UITheme.StyleInner(row)
		local name = UITheme.Text(row, info.Name, 17, UITheme.Colors.Text, UITheme.Fonts.Body)
		name.Position = UDim2.fromOffset(14, 0)
		name.Size = UDim2.new(0.65, 0, 1, 0)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local value = UITheme.Title(row, "-", 22, info.Color)
		value.Name = "Value"
		value.AnchorPoint = Vector2.new(1, 0)
		value.Position = UDim2.new(1, -14, 0, 0)
		value.Size = UDim2.new(0.35, 0, 1, 0)
		value.TextXAlignment = Enum.TextXAlignment.Right
		scoreLabels[info.Key] = value
	end

	local close = UITheme.Button(scoresPanel, "Sluiten", "Gray", 17)
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(0.5, 1)
	close.Position = UDim2.new(0.5, 0, 1, -14)
	close.Size = UDim2.fromOffset(160, 38)
	close.Activated:Connect(LobbyController.CloseScores)
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

function LobbyController.Init()
	buildScores()

	for _, info in ipairs(SCORES) do
		player:GetAttributeChangedSignal(info.Key):Connect(function()
			if scoresPanel.Visible then
				refreshScores()
			end
		end)
	end
	player:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if scoresPanel.Visible and player:GetAttribute("OpenPanel") ~= PANEL_NAME then
			scoresPanel.Visible = false
		end
	end)
	player:GetAttributeChangedSignal("Location"):Connect(function()
		if player:GetAttribute("Location") == "Arena" then
			LobbyController.CloseScores()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:GetAttribute("Kiosk") == "Scores" then
			LobbyController.OpenScores()
		end
	end)

	task.spawn(function()
		local lobby = Workspace:WaitForChild("Lobby", 60)
		if lobby then
			watchLobby(lobby)
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return LobbyController
