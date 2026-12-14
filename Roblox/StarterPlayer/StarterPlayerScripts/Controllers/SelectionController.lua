--[[
	SelectionController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > SelectionController (ModuleScript)

	Klik op een van je eigen Guardians om hem te selecteren (GDD hoofdstuk 4 en 15).
	Rechts verschijnt een paneel met:
	- de stats (schade, range, snelheid, aantal doelen) en het upgrade-niveau
	- Upgrade (met prijs). Bij upgrade 3 kies je tussen pad A en pad B.
	- Doel: wisselt tussen Eerste, Laatste, Sterkste, Zwakste en Dichtstbij
	- Verkopen (met hoeveel je terugkrijgt)
	Klik ergens anders of druk op Q om het paneel te sluiten.

	De client vraagt alleen. De server (GuardianService) controleert en beslist via
	ReplicatedStorage > Remotes > GuardianAction. De getallen in het paneel komen uit
	dezelfde GuardianConfig die de server gebruikt.

	Tijdelijke opmaak. De echte UI komt in Fase 8.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GuardianConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GuardianConfig"))
local PlacementController = require(script.Parent:WaitForChild("PlacementController"))

local player = Players.LocalPlayer

local PANEL_COLOR = Color3.fromRGB(20, 18, 30)
local BUTTON_COLOR = Color3.fromRGB(40, 32, 60)
local SELL_COLOR = Color3.fromRGB(120, 40, 40)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local GOOD_COLOR = Color3.fromRGB(80, 220, 120)
local BAD_COLOR = Color3.fromRGB(230, 70, 70)
local RANGE_COLOR = Color3.fromRGB(200, 150, 255)
local MESSAGE_TIME = 2.5

local SelectionController = {}

local actionRemote: RemoteFunction
local panel: Frame
local titleLabel: TextLabel
local statsLabel: TextLabel
local messageLabel: TextLabel
local upgradeButton: TextButton
local pathAButton: TextButton
local pathBButton: TextButton
local targetButton: TextButton
local sellButton: TextButton

local selectedModel: Model? = nil
local highlight: Highlight? = nil
local rangeCircle: Part? = nil
local attributeConnections: { RBXScriptConnection } = {}
local busy = false
local messageToken = 0

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

local function makeButton(parent: Instance, order: number, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.LayoutOrder = order
	button.Size = UDim2.new(1, 0, 0, 36)
	button.BackgroundColor3 = color
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.TextColor3 = TEXT_COLOR
	button.TextWrapped = true
	button.AutoButtonColor = true
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = button
	return button
end

local function makeLabel(parent: Instance, order: number, height: number, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Gotham
	label.TextSize = size
	label.TextColor3 = TEXT_COLOR
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Text = ""
	label.Parent = parent
	return label
end

local function showMessage(text: string, color: Color3)
	messageToken += 1
	local myToken = messageToken
	messageLabel.Text = text
	messageLabel.TextColor3 = color
	task.delay(MESSAGE_TIME, function()
		if messageToken == myToken then
			messageLabel.Text = ""
		end
	end)
end

-- Zoekt het Guardian-model onder ActiveGuardians waar een geraakt part bij hoort.
local function findGuardianModel(part: Instance): Model?
	local folder = Workspace:FindFirstChild("ActiveGuardians")
	if not folder then
		return nil
	end
	local current = part
	while current and current.Parent ~= folder do
		current = current.Parent
	end
	if current and current:IsA("Model") then
		return current
	end
	return nil
end

--------------------------------------------------------------------------------
-- Paneel bijwerken
--------------------------------------------------------------------------------

local function refreshPanel()
	local model = selectedModel
	if not model or not model.Parent then
		return
	end

	local guardianId = model:GetAttribute("GuardianId")
	local base = GuardianConfig.Guardians[guardianId]
	if not base then
		return
	end
	local level = model:GetAttribute("Level") or 0
	local path = model:GetAttribute("Path")
	if path == "" then
		path = nil
	end
	local mode = model:GetAttribute("TargetMode") or GuardianConfig.TargetModes[1]
	local invested = model:GetAttribute("Invested") or base.Cost
	local sameWave = model:GetAttribute("PlacedWave") == Workspace:GetAttribute("CurrentWave")
	local stats = GuardianConfig.GetStats(guardianId, level, path)
	local essence = player:GetAttribute("Essence") or 0

	titleLabel.Text = string.format("%s  ·  upgrade %d/%d", base.DisplayName, level, GuardianConfig.MaxUpgrade)
	local pathText = if path and base.Paths and base.Paths[path] then string.format("\nPad %s: %s", path, base.Paths[path].DisplayName) else ""
	local extraText = ""
	if stats.SplashRadius > 0 then
		extraText ..= string.format("\nSplash-straal: %s studs", tostring(stats.SplashRadius))
	end
	if stats.SlowPercent > 0 then
		extraText ..= string.format("\nVertraagt: %d%% voor %s s", stats.SlowPercent, tostring(stats.SlowDuration))
	end
	statsLabel.Text = string.format(
		"Schade: %s\nRange: %s studs\nAanval elke %s s\nDoelen tegelijk: %d%s%s",
		tostring(stats.Damage), tostring(stats.Range), tostring(stats.AttackInterval), stats.Targets, extraText, pathText
	)

	-- Upgrade-knoppen
	local nextLevel = level + 1
	local choosingPath = nextLevel == GuardianConfig.PathChoiceLevel and base.Paths ~= nil
	local cost = GuardianConfig.GetUpgradeCost(guardianId, nextLevel)

	upgradeButton.Visible = not choosingPath
	pathAButton.Visible = choosingPath
	pathBButton.Visible = choosingPath

	if nextLevel > GuardianConfig.MaxUpgrade or not cost then
		upgradeButton.Text = "Maximaal geüpgraded"
		upgradeButton.TextColor3 = Color3.fromRGB(150, 150, 160)
	elseif choosingPath then
		local textColor = if essence >= cost then TEXT_COLOR else BAD_COLOR
		for _, item in ipairs({ { pathAButton, "A" }, { pathBButton, "B" } }) do
			local button, key = item[1], item[2]
			local info = base.Paths[key]
			button.Text = string.format("Pad %s: %s (%d)\n%s", key, info.DisplayName, cost, info.Description)
			button.TextColor3 = textColor
		end
	else
		upgradeButton.Text = string.format("Upgrade naar %d (%d Essence)", nextLevel, cost)
		upgradeButton.TextColor3 = if essence >= cost then TEXT_COLOR else BAD_COLOR
	end

	targetButton.Text = "Doel: " .. (GuardianConfig.TargetModeNames[mode] or mode)
	sellButton.Text = string.format("Verkopen (+%d Essence)", GuardianConfig.GetSellValue(invested, sameWave))

	if rangeCircle then
		local position = model:GetPivot().Position
		local boxCFrame, boxSize = model:GetBoundingBox()
		local groundY = boxCFrame.Position.Y - boxSize.Y / 2
		rangeCircle.Size = Vector3.new(0.2, stats.Range * 2, stats.Range * 2)
		rangeCircle.CFrame = CFrame.new(position.X, groundY + 0.1, position.Z) * CFrame.Angles(0, 0, math.rad(90))
	end
end

--------------------------------------------------------------------------------
-- Selecteren
--------------------------------------------------------------------------------

local function deselect()
	selectedModel = nil
	for _, connection in ipairs(attributeConnections) do
		connection:Disconnect()
	end
	table.clear(attributeConnections)
	if highlight then
		highlight:Destroy()
		highlight = nil
	end
	if rangeCircle then
		rangeCircle:Destroy()
		rangeCircle = nil
	end
	panel.Visible = false
end

local function selectGuardian(model: Model)
	deselect()
	selectedModel = model

	local newHighlight = Instance.new("Highlight")
	newHighlight.Adornee = model
	newHighlight.FillTransparency = 0.85
	newHighlight.OutlineColor = RANGE_COLOR
	newHighlight.Parent = model
	highlight = newHighlight

	local circle = Instance.new("Part")
	circle.Name = "SelectedRange"
	circle.Shape = Enum.PartType.Cylinder
	circle.Material = Enum.Material.Neon
	circle.Color = RANGE_COLOR
	circle.Transparency = 0.8
	circle.Anchored = true
	circle.CanCollide = false
	circle.CanQuery = false
	circle.CanTouch = false
	circle.CastShadow = false
	circle.Parent = Workspace
	rangeCircle = circle

	-- Bijwerken als de server iets verandert (upgrade, doelkeuze) of als het model verdwijnt.
	for _, name in ipairs({ "Level", "Path", "TargetMode", "Invested" }) do
		table.insert(attributeConnections, model:GetAttributeChangedSignal(name):Connect(refreshPanel))
	end
	table.insert(attributeConnections, model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) then
			deselect()
		end
	end))

	panel.Visible = true
	messageLabel.Text = ""
	refreshPanel()
end

local function sendAction(action: string, extra: any)
	local model = selectedModel
	if busy or not model then
		return
	end
	local uid = model:GetAttribute("Uid")
	busy = true
	local ok, success, message = pcall(function()
		return actionRemote:InvokeServer(action, uid, extra)
	end)
	busy = false
	if not ok then
		showMessage("Geen antwoord van de server.", BAD_COLOR)
		return
	end
	showMessage(tostring(message or ""), if success then GOOD_COLOR else BAD_COLOR)
	if success and action == "Sell" then
		deselect()
	end
end

local function nextTargetMode(): string
	local current = selectedModel and selectedModel:GetAttribute("TargetMode") or GuardianConfig.TargetModes[1]
	local index = table.find(GuardianConfig.TargetModes, current) or 0
	return GuardianConfig.TargetModes[index % #GuardianConfig.TargetModes + 1]
end

--------------------------------------------------------------------------------
-- Scherm opbouwen
--------------------------------------------------------------------------------

local function buildGui()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "GuardianPanel"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = player:WaitForChild("PlayerGui")

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -16, 0.5, 0)
	panel.Size = UDim2.fromOffset(260, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.2
	panel.Visible = false
	panel.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = panel

	local padding = Instance.new("UIPadding")
	for _, side in ipairs({ "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" }) do
		padding[side] = UDim.new(0, 10)
	end
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = panel

	titleLabel = makeLabel(panel, 1, 22, 17)
	titleLabel.Font = Enum.Font.GothamBold
	statsLabel = makeLabel(panel, 2, 0, 15)
	statsLabel.AutomaticSize = Enum.AutomaticSize.Y

	upgradeButton = makeButton(panel, 3, BUTTON_COLOR)
	pathAButton = makeButton(panel, 4, BUTTON_COLOR)
	pathAButton.Size = UDim2.new(1, 0, 0, 64)
	pathBButton = makeButton(panel, 5, BUTTON_COLOR)
	pathBButton.Size = UDim2.new(1, 0, 0, 64)
	targetButton = makeButton(panel, 6, BUTTON_COLOR)
	sellButton = makeButton(panel, 7, SELL_COLOR)
	local closeButton = makeButton(panel, 8, BUTTON_COLOR)
	closeButton.Text = "Sluiten (Q)"

	messageLabel = makeLabel(panel, 9, 36, 15)
	messageLabel.Font = Enum.Font.GothamBold

	upgradeButton.Activated:Connect(function()
		sendAction("Upgrade", nil)
	end)
	pathAButton.Activated:Connect(function()
		sendAction("Upgrade", "A")
	end)
	pathBButton.Activated:Connect(function()
		sendAction("Upgrade", "B")
	end)
	targetButton.Activated:Connect(function()
		sendAction("SetTargetMode", nextTargetMode())
	end)
	sellButton.Activated:Connect(function()
		sendAction("Sell", nil)
	end)
	closeButton.Activated:Connect(deselect)
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

function SelectionController.Init()
	actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GuardianAction")
	buildGui()

	player:GetAttributeChangedSignal("Essence"):Connect(refreshPanel)
	Workspace:GetAttributeChangedSignal("CurrentWave"):Connect(refreshPanel)
	-- Terug naar de lobby: paneel dicht.
	player:GetAttributeChangedSignal("Location"):Connect(function()
		if player:GetAttribute("Location") == "Lobby" then
			deselect()
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			if not PlacementController.IsPlacing() then
				deselect()
			end
			return
		end

		local isClick = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		if not isClick or PlacementController.IsPlacing() then
			return
		end

		local camera = Workspace.CurrentCamera
		local ray
		if input.UserInputType == Enum.UserInputType.Touch then
			ray = camera:ScreenPointToRay(input.Position.X, input.Position.Y)
		else
			local mouse = UserInputService:GetMouseLocation()
			ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		end

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = if player.Character then { player.Character } else {}
		local result = Workspace:Raycast(ray.Origin, ray.Direction.Unit * 1000, params)

		local model = result and findGuardianModel(result.Instance)
		if model and model:GetAttribute("OwnerUserId") == player.UserId then
			selectGuardian(model)
		else
			deselect()
		end
	end)
end

return SelectionController
