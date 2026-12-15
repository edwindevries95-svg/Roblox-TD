--[[
	SelectionController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > SelectionController (ModuleScript)

	Klik op een van je eigen Guardians om hem te selecteren (GDD hoofdstuk 4 en 15).
	Rechts verschijnt een paneel met:
	- de naam in de kleur van de rarity, de rol en het upgrade-niveau als bolletjes
	- de stats (schade, range, snelheid, aantal doelen). Met een groen pijltje zie je wat
	  de volgende upgrade oplevert (bijvoorbeeld "Schade 15 → 18").
	- Upgrade (met prijs). Bij upgrade 3 kies je tussen pad A en pad B.
	- Doel: wisselt tussen Eerste, Laatste, Sterkste, Zwakste en Dichtstbij
	- Verkopen (met hoeveel je terugkrijgt)
	Klik ergens anders of druk op Q om het paneel te sluiten.

	De client vraagt alleen. De server (GuardianService) controleert en beslist via
	ReplicatedStorage > Remotes > GuardianAction. De getallen in het paneel komen uit
	dezelfde GuardianConfig die de server gebruikt.

	Opmaak via UITheme (StarterPlayerScripts > UI).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GuardianConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GuardianConfig"))
local ProfileConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ProfileConfig"))
local PlacementController = require(script.Parent:WaitForChild("PlacementController"))
local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

local player = Players.LocalPlayer

local TEXT_COLOR = UITheme.Colors.Text
local GOOD_COLOR = UITheme.Colors.Good
local BAD_COLOR = UITheme.Colors.Bad
local PANEL_WIDTH = 290
local PIP_EMPTY_COLOR = Color3.fromRGB(85, 75, 125)
local RANGE_COLOR = Color3.fromRGB(200, 150, 255)
local MESSAGE_TIME = 2.5

local SelectionController = {}

local actionRemote: RemoteFunction
local panel: Frame
local titleLabel: TextLabel
local subtitleLabel: TextLabel
local pipsFrame: Frame
local panelScale: UIScale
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

local function makeButton(parent: Instance, order: number, color: string): TextButton
	local button = UITheme.Button(parent, "", color, 17)
	button.LayoutOrder = order
	button.Size = UDim2.new(1, 0, 0, 42)
	return button
end

local function makeLabel(parent: Instance, order: number, height: number, size: number): TextLabel
	local label = UITheme.Text(parent, "", size, TEXT_COLOR)
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, height)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	return label
end

-- Een regel in het stats-blok: "Schade  15 → 18". Zonder volgende waarde alleen "Schade  15".
local function statLine(name: string, now: number, nextValue: number?, suffix: string?, lowerIsBetter: boolean?): string
	local unit = suffix or ""
	local line = string.format('<font color="#B4AECB">%s</font>  <b>%s%s</b>', name, tostring(now), unit)
	if nextValue and nextValue ~= now then
		local better = if lowerIsBetter then nextValue < now else nextValue > now
		local color = if better then "#5AE682" else "#FF6B6B"
		line ..= string.format('  <font color="%s">→ %s%s</font>', color, tostring(nextValue), unit)
	end
	return line
end

-- Rondt af op 2 decimalen voor nette getallen in het paneel.
local function tidy(value: number): number
	return math.floor(value * 100 + 0.5) / 100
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
	-- Blijvend level van de Guardian (Team-scherm): bonus op schade, oogst en buff.
	local guardianLevel = model:GetAttribute("GuardianLevel") or 1
	local levelMultiplier = ProfileConfig.GetLevelMultiplier(guardianLevel)
	local stats = GuardianConfig.GetStats(guardianId, level, path, levelMultiplier)
	local essence = player:GetAttribute("Essence") or 0

	local rarity = GuardianConfig.Rarities[base.Rarity]
	titleLabel.Text = base.DisplayName
	titleLabel.TextColor3 = if rarity then rarity.Color else TEXT_COLOR
	local pathName = if path and base.Paths and base.Paths[path] then string.format("  ·  Pad %s: %s", path, base.Paths[path].DisplayName) else ""
	subtitleLabel.Text = string.format("Lv %d  ·  %s  ·  %s%s", guardianLevel, if rarity then rarity.DisplayName else "", base.Role or "", pathName)

	-- Upgrade-niveau als bolletjes (goud = gehaald).
	for _, pip in ipairs(pipsFrame:GetChildren()) do
		if pip:IsA("Frame") then
			local pipLevel = pip.LayoutOrder
			pip.BackgroundColor3 = if pipLevel <= level then UITheme.Colors.Gold else PIP_EMPTY_COLOR
		end
	end

	local nextLevel = level + 1
	local choosingPath = nextLevel == GuardianConfig.PathChoiceLevel and base.Paths ~= nil
	local cost = GuardianConfig.GetUpgradeCost(guardianId, nextLevel)
	-- Wat de volgende upgrade oplevert (niet bij een padkeuze: die staat op de knoppen).
	local nextStats = nil
	if cost and nextLevel <= GuardianConfig.MaxUpgrade and not choosingPath then
		local ok, result = pcall(GuardianConfig.GetStats, guardianId, nextLevel, path, levelMultiplier)
		if ok then
			nextStats = result
		end
	end

	local lines = {
		-- Een gifplas (Persistent) heeft geen inslag: dan staat hier de schade per seconde.
		if stats.AOEType == "Persistent" then statLine("Schade", tidy(stats.LavaDps), nextStats and tidy(nextStats.LavaDps), "/s") else statLine("Schade", tidy(stats.Damage), nextStats and tidy(nextStats.Damage)),
		statLine("Range", tidy(stats.Range), nextStats and tidy(nextStats.Range), " studs"),
		statLine("Aanval elke", tidy(stats.AttackInterval), nextStats and tidy(nextStats.AttackInterval), " s", true),
		statLine("Doelen", stats.Targets, nextStats and nextStats.Targets),
	}
	if stats.SplashRadius > 0 then
		table.insert(lines, statLine(if stats.AOEType == "Persistent" then "Plas" else "Splash", tidy(stats.SplashRadius), nextStats and tidy(nextStats.SplashRadius), " studs"))
	end
	if stats.SlowPercent > 0 then
		table.insert(lines, statLine("Vertraagt", tidy(stats.SlowPercent), nextStats and tidy(nextStats.SlowPercent), "%"))
	end
	statsLabel.Text = table.concat(lines, "\n")

	-- Upgrade-knoppen

	upgradeButton.Visible = not choosingPath
	pathAButton.Visible = choosingPath
	pathBButton.Visible = choosingPath

	if nextLevel > GuardianConfig.MaxUpgrade or not cost then
		upgradeButton.Text = "MAX"
		upgradeButton.BackgroundColor3 = UITheme.ButtonColors.Gold
	elseif choosingPath then
		local affordable = essence >= cost
		for _, item in ipairs({ { pathAButton, "A", UITheme.ButtonColors.Purple }, { pathBButton, "B", UITheme.ButtonColors.Blue } }) do
			local button, key, color = item[1], item[2], item[3]
			local info = base.Paths[key]
			button.Text = string.format("Pad %s: %s (%d)\n%s", key, info.DisplayName, cost, info.Description)
			button.BackgroundColor3 = if affordable then color else UITheme.ButtonColors.Gray
		end
	else
		upgradeButton.Text = string.format("Upgrade  ·  %d Essence", cost)
		upgradeButton.BackgroundColor3 = if essence >= cost then UITheme.ButtonColors.Green else UITheme.ButtonColors.Gray
	end

	targetButton.Text = "Doel: " .. (GuardianConfig.TargetModeNames[mode] or mode)
	sellButton.Text = string.format("Verkopen  ·  +%d", GuardianConfig.GetSellValue(invested, sameWave))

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
	local switching = panel.Visible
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
	if not switching then
		UITheme.Pop(panel, panelScale.Scale)
	end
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
	if success and action == "Upgrade" then
		UITheme.Bounce(panel, 0.04)
	end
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
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Name = "GuardianPanel"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = player:WaitForChild("PlayerGui")

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -16, 0.5, 0)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Visible = false
	panel.Parent = screenGui
	UITheme.StylePanel(panel)

	-- Op een klein scherm (telefoon) wordt het paneel kleiner.
	panelScale = UITheme.GetScale(panel)
	local function fitScreen()
		local camera = Workspace.CurrentCamera
		if camera then
			panelScale.Scale = math.clamp((camera.ViewportSize.Y - 40) / 560, 0.6, 1)
		end
	end
	fitScreen()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
	end

	local padding = Instance.new("UIPadding")
	for _, side in ipairs({ "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" }) do
		padding[side] = UDim.new(0, 14)
	end
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = panel

	titleLabel = UITheme.Title(panel, "", 26)
	titleLabel.LayoutOrder = 1
	titleLabel.Size = UDim2.new(1, 0, 0, 30)
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left

	subtitleLabel = makeLabel(panel, 2, 0, 14)
	subtitleLabel.AutomaticSize = Enum.AutomaticSize.Y
	subtitleLabel.TextColor3 = UITheme.Colors.Muted

	-- Bolletjes voor het upgrade-niveau.
	pipsFrame = Instance.new("Frame")
	pipsFrame.LayoutOrder = 3
	pipsFrame.Size = UDim2.new(1, 0, 0, 16)
	pipsFrame.BackgroundTransparency = 1
	pipsFrame.Parent = panel
	local pipsLayout = Instance.new("UIListLayout")
	pipsLayout.FillDirection = Enum.FillDirection.Horizontal
	pipsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pipsLayout.Padding = UDim.new(0, 6)
	pipsLayout.Parent = pipsFrame
	for pipLevel = 1, GuardianConfig.MaxUpgrade do
		local pip = Instance.new("Frame")
		pip.LayoutOrder = pipLevel
		pip.Size = UDim2.fromOffset(32, 14)
		pip.BackgroundColor3 = PIP_EMPTY_COLOR
		pip.BorderSizePixel = 0
		pip.Parent = pipsFrame
		UITheme.Corner(pip, 7)
		UITheme.Stroke(pip, UITheme.Colors.Outline, 2)
	end

	statsLabel = makeLabel(panel, 4, 0, 16)
	statsLabel.AutomaticSize = Enum.AutomaticSize.Y
	statsLabel.RichText = true
	statsLabel.LineHeight = 1.15

	upgradeButton = makeButton(panel, 5, "Green")
	upgradeButton.Size = UDim2.new(1, 0, 0, 48)
	upgradeButton.TextSize = 20
	pathAButton = makeButton(panel, 6, "Purple")
	pathAButton.Size = UDim2.new(1, 0, 0, 70)
	pathAButton.TextSize = 15
	pathBButton = makeButton(panel, 7, "Blue")
	pathBButton.Size = UDim2.new(1, 0, 0, 70)
	pathBButton.TextSize = 15
	targetButton = makeButton(panel, 8, "Dark")
	sellButton = makeButton(panel, 9, "Red")
	local closeButton = makeButton(panel, 10, "Gray")
	closeButton.Text = "Sluiten (Q)"
	closeButton.Size = UDim2.new(1, 0, 0, 34)
	closeButton.TextSize = 15

	messageLabel = makeLabel(panel, 11, 0, 15)
	messageLabel.AutomaticSize = Enum.AutomaticSize.Y
	messageLabel.Font = UITheme.Fonts.Title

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
