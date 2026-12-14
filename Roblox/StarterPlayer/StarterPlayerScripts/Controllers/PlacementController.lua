--[[
	PlacementController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > PlacementController (ModuleScript)

	Guardians plaatsen vanaf de client (GDD hoofdstuk 15 en 16).

	1. Onderin staat per Guardian uit je team een knop met naam en prijs (rand in de kleur
	   van de rarity). Je team stel je samen in de lobby (LoadoutController).
	2. Klik je op een knop, dan volgt een doorzichtig voorbeeld met range-cirkel je muis.
	   Groen = de plek lijkt goed, rood = de plek is niet goed of je hebt te weinig Essence.
	3. Klik op de grond: de client vraagt de server om te plaatsen (Remotes > PlaceGuardian).
	   De server controleert alles opnieuw en beslist. Het antwoord verschijnt in beeld.
	4. Annuleren: druk op Q, of klik nog een keer op dezelfde knop.

	Op een telefoon of tablet: tik op de knop en tik daarna op de plek.

	In de lobby (speler-attribuut Location = "Lobby") is de knoppenbalk verborgen.

	Tijdelijke opmaak. De echte UI komt in Fase 8; dan verhuist de ScreenGui naar StarterGui.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))
local ProfileController = require(script.Parent:WaitForChild("ProfileController"))
local PathMath = require(ModulesFolder:WaitForChild("Util"):WaitForChild("PathMath"))

local player = Players.LocalPlayer

local VALID_COLOR = Color3.fromRGB(80, 220, 120)
local INVALID_COLOR = Color3.fromRGB(230, 70, 70)
local BUTTON_COLOR = Color3.fromRGB(40, 32, 60)
local BUTTON_SELECTED_COLOR = Color3.fromRGB(110, 70, 170)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local TEXT_DISABLED_COLOR = Color3.fromRGB(150, 150, 160)
local MESSAGE_TIME = 2.5 -- seconden
local RAY_LENGTH = 1000 -- studs

local PlacementController = {}

local templatesFolder: Instance
local placeRemote: RemoteFunction
local messageLabel: TextLabel
local hintLabel: TextLabel
local buttons: { [string]: TextButton } = {}
local guardianBar: Frame

-- Toestand tijdens het plaatsen
local selectedId: string? = nil
local ghost: Model? = nil
local ghostPivotHeight = 0
local rangeCircle: Part? = nil
local pathPoints: { Vector3 } = {}
local currentPosition: Vector3? = nil
local busy = false
local renderConnection: RBXScriptConnection? = nil
local messageToken = 0

--------------------------------------------------------------------------------
-- Berichten en knoppen
--------------------------------------------------------------------------------

local function showMessage(text: string, color: Color3?)
	messageToken += 1
	local myToken = messageToken
	messageLabel.Text = text
	messageLabel.TextColor3 = color or TEXT_COLOR
	messageLabel.Visible = true
	task.delay(MESSAGE_TIME, function()
		if messageToken == myToken then
			messageLabel.Visible = false
		end
	end)
end

local function refreshButtons()
	local essence = player:GetAttribute("Essence") or 0
	for guardianId, button in pairs(buttons) do
		local stats = GuardianConfig.Guardians[guardianId]
		button.BackgroundColor3 = if guardianId == selectedId then BUTTON_SELECTED_COLOR else BUTTON_COLOR
		button.TextColor3 = if essence >= stats.Cost then TEXT_COLOR else TEXT_DISABLED_COLOR
	end
	hintLabel.Visible = selectedId ~= nil
end

--------------------------------------------------------------------------------
-- Voorbeeldmodel (ghost) en controle op de client
--------------------------------------------------------------------------------

local function getRaycastParams(): RaycastParams
	local exclude = {}
	for _, name in ipairs({ "ActiveEnemies", "ActiveGuardians", "Waypoints" }) do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(exclude, folder)
		end
	end
	if ghost then
		table.insert(exclude, ghost)
	end
	if rangeCircle then
		table.insert(exclude, rangeCircle)
	end
	if player.Character then
		table.insert(exclude, player.Character)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	return params
end

-- Alleen voor de kleur groen of rood. De server controleert alles nog een keer.
local function looksValid(stats, result: RaycastResult): boolean
	local placement = GuardianConfig.Placement
	if result.Normal.Y < math.cos(math.rad(placement.MaxGroundSlope)) then
		return false
	end
	if result.Material == Enum.Material.Water then
		return false
	end
	for _, blockedName in ipairs({ "Map", "Lobby" }) do
		local folder = Workspace:FindFirstChild(blockedName)
		if folder and result.Instance:IsDescendantOf(folder) then
			return false
		end
	end
	local zones = Workspace:FindFirstChild("PlacementZones")
	if zones and not result.Instance:IsDescendantOf(zones) then
		return false
	end
	if (player:GetAttribute("Essence") or 0) < stats.Cost then
		return false
	end
	if PathMath.HorizontalDistanceToPath(result.Position, pathPoints) < placement.MinDistanceFromPath then
		return false
	end
	local guardiansFolder = Workspace:FindFirstChild("ActiveGuardians")
	if guardiansFolder then
		local minDistance = placement.MinDistanceBetween
		for _, model in ipairs(guardiansFolder:GetChildren()) do
			if model:IsA("Model") then
				local position = model:GetPivot().Position
				local dx = position.X - result.Position.X
				local dz = position.Z - result.Position.Z
				if dx * dx + dz * dz < minDistance * minDistance then
					return false
				end
			end
		end
	end
	return true
end

local function updateFromRay(ray: Ray)
	if not selectedId or not ghost or not rangeCircle then
		return
	end
	local stats = GuardianConfig.Guardians[selectedId]
	local result = Workspace:Raycast(ray.Origin, ray.Direction.Unit * RAY_LENGTH, getRaycastParams())
	if not result then
		currentPosition = nil
		rangeCircle.Color = INVALID_COLOR
		return
	end

	currentPosition = result.Position
	ghost:PivotTo(CFrame.new(result.Position + Vector3.new(0, ghostPivotHeight, 0)))
	-- Een cilinder ligt standaard op zijn zij; 90 graden draaien maakt hem plat op de grond.
	rangeCircle.CFrame = CFrame.new(result.Position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	rangeCircle.Color = if looksValid(stats, result) then VALID_COLOR else INVALID_COLOR
end

local function stopPlacing()
	selectedId = nil
	currentPosition = nil
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	if rangeCircle then
		rangeCircle:Destroy()
		rangeCircle = nil
	end
	refreshButtons()
end

local function startPlacing(guardianId: string)
	stopPlacing()

	local stats = GuardianConfig.Guardians[guardianId]
	local template = templatesFolder:FindFirstChild(stats.ModelName)
	if not template or not template:IsA("Model") then
		showMessage("Deze Guardian heeft nog geen model.", INVALID_COLOR)
		return
	end

	-- Het pad, om groen/rood te kunnen tonen.
	local waypoints = Workspace:FindFirstChild("Waypoints")
	pathPoints = if waypoints then PathMath.GetWaypointPositions(waypoints) else {}

	-- Doorzichtige kopie van het model.
	local boxCFrame, boxSize = template:GetBoundingBox()
	ghostPivotHeight = template:GetPivot().Position.Y - (boxCFrame.Position.Y - boxSize.Y / 2)

	local newGhost = template:Clone()
	for _, descendant in ipairs(newGhost:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			if descendant.Transparency < 1 then
				descendant.Transparency = 0.5
			end
		elseif descendant:IsA("BaseScript") then
			descendant:Destroy()
		end
	end
	newGhost.Name = "PlacementGhost"
	newGhost.Parent = Workspace
	ghost = newGhost

	local circle = Instance.new("Part")
	circle.Name = "PlacementRange"
	circle.Shape = Enum.PartType.Cylinder
	circle.Size = Vector3.new(0.2, stats.Range * 2, stats.Range * 2)
	circle.Material = Enum.Material.Neon
	circle.Transparency = 0.75
	circle.Anchored = true
	circle.CanCollide = false
	circle.CanQuery = false
	circle.CanTouch = false
	circle.CastShadow = false
	circle.Color = INVALID_COLOR
	circle.Parent = Workspace
	rangeCircle = circle

	selectedId = guardianId
	refreshButtons()

	-- Met een muis volgt het voorbeeld de muis iedere frame.
	if UserInputService.MouseEnabled then
		renderConnection = RunService.RenderStepped:Connect(function()
			local camera = Workspace.CurrentCamera
			local mouse = UserInputService:GetMouseLocation()
			updateFromRay(camera:ViewportPointToRay(mouse.X, mouse.Y))
		end)
	end
end

local function requestPlace()
	if busy or not selectedId or not currentPosition then
		return
	end
	busy = true
	local guardianId = selectedId
	local ok, success, message = pcall(function()
		return placeRemote:InvokeServer(guardianId, currentPosition)
	end)
	busy = false

	if not ok then
		showMessage("Geen antwoord van de server.", INVALID_COLOR)
		return
	end
	showMessage(tostring(message or ""), if success then VALID_COLOR else INVALID_COLOR)
	if success then
		stopPlacing()
	end
end

--------------------------------------------------------------------------------
-- Scherm opbouwen
--------------------------------------------------------------------------------

-- Maakt de knoppen opnieuw voor de Guardians in je team (ProfileController).
-- Zolang je profiel nog laadt, staan de starters er.
local function rebuildButtons(loadout: { string })
	for _, button in pairs(buttons) do
		button:Destroy()
	end
	table.clear(buttons)
	if selectedId and not table.find(loadout, selectedId) then
		stopPlacing()
	end
	for order, guardianId in ipairs(loadout) do
		local stats = GuardianConfig.Guardians[guardianId]
		if stats then
			local button = Instance.new("TextButton")
			button.Name = guardianId
			button.LayoutOrder = order
			button.Size = UDim2.fromOffset(140, 70)
			button.BackgroundColor3 = BUTTON_COLOR
			button.Font = Enum.Font.GothamBold
			button.TextSize = 16
			button.TextColor3 = TEXT_COLOR
			button.Text = string.format("%s\n%d Essence", stats.DisplayName, stats.Cost)
			button.TextWrapped = true
			button.AutoButtonColor = true
			button.Parent = guardianBar

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = button
			local rarity = GuardianConfig.Rarities[stats.Rarity]
			if rarity then
				local stroke = Instance.new("UIStroke")
				stroke.Color = rarity.Color
				stroke.Thickness = 2
				stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				stroke.Parent = button
			end

			button.Activated:Connect(function()
				if selectedId == guardianId then
					stopPlacing()
				else
					startPlacing(guardianId)
				end
			end)
			buttons[guardianId] = button
		end
	end
	refreshButtons()
end

local function buildGui()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Placement"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = player:WaitForChild("PlayerGui")

	local bar = Instance.new("Frame")
	bar.Name = "GuardianBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -16)
	bar.Size = UDim2.fromOffset(0, 70)
	bar.AutomaticSize = Enum.AutomaticSize.X
	bar.BackgroundTransparency = 1
	bar.Parent = screenGui
	guardianBar = bar

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	hintLabel = Instance.new("TextLabel")
	hintLabel.Name = "Hint"
	hintLabel.AnchorPoint = Vector2.new(0.5, 1)
	hintLabel.Position = UDim2.new(0.5, 0, 1, -96)
	hintLabel.Size = UDim2.fromOffset(420, 24)
	hintLabel.BackgroundTransparency = 1
	hintLabel.Font = Enum.Font.Gotham
	hintLabel.TextSize = 16
	hintLabel.TextColor3 = TEXT_COLOR
	hintLabel.TextStrokeTransparency = 0.5
	hintLabel.Text = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		then "Tik op de grond om te plaatsen. Tik de knop opnieuw om te stoppen."
		else "Klik op de grond om te plaatsen. Q = stoppen."
	hintLabel.Visible = false
	hintLabel.Parent = screenGui

	messageLabel = Instance.new("TextLabel")
	messageLabel.Name = "Message"
	messageLabel.AnchorPoint = Vector2.new(0.5, 1)
	messageLabel.Position = UDim2.new(0.5, 0, 1, -124)
	messageLabel.Size = UDim2.fromOffset(420, 28)
	messageLabel.BackgroundTransparency = 1
	messageLabel.Font = Enum.Font.GothamBold
	messageLabel.TextSize = 20
	messageLabel.TextStrokeTransparency = 0.4
	messageLabel.Visible = false
	messageLabel.Parent = screenGui
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

-- True terwijl de speler een Guardian aan het plaatsen is. Gebruikt door de SelectionController.
function PlacementController.IsPlacing(): boolean
	return selectedId ~= nil
end

-- In de lobby: knoppen weg en stoppen met plaatsen.
local function refreshLocation()
	local inLobby = player:GetAttribute("Location") == "Lobby"
	guardianBar.Visible = not inLobby
	if inLobby then
		stopPlacing()
	end
end

function PlacementController.Init()
	templatesFolder = ReplicatedStorage:WaitForChild("GuardianTemplates")
	placeRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlaceGuardian")

	buildGui()
	local profile = ProfileController.Get()
	rebuildButtons(if profile then profile.Loadout else ProfileConfig.StarterGuardians)
	ProfileController.Changed:Connect(function(snapshot)
		rebuildButtons(snapshot.Loadout)
	end)
	player:GetAttributeChangedSignal("Essence"):Connect(refreshButtons)
	player:GetAttributeChangedSignal("Location"):Connect(refreshLocation)
	refreshLocation()

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not selectedId or gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			stopPlacing()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			requestPlace()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local camera = Workspace.CurrentCamera
			updateFromRay(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
			requestPlace()
		end
	end)
end

return PlacementController
