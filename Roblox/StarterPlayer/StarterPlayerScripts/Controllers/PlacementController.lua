--[[
	PlacementController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > PlacementController (ModuleScript)

	Guardians plaatsen vanaf de client (GDD hoofdstuk 15 en 16).

	1. Onderin staat per Guardian uit je team een kaart: het 3D-model, de naam, de prijs,
	   hoeveel je er hebt staan (bijvoorbeeld 2/6) en de sneltoets (1-5). Rand en verloop
	   in de kleur van de rarity. Te duur = grijs. Je team stel je samen in de lobby
	   (LoadoutController).
	2. Klik je op een kaart (of druk je op 1-5), dan volgt een doorzichtig voorbeeld met
	   range-cirkel je muis. Groen = de plek lijkt goed, rood = de plek is niet goed of je
	   hebt te weinig Essence.
	3. Klik op de grond: de client vraagt de server om te plaatsen (Remotes > PlaceGuardian).
	   De server controleert alles opnieuw en beslist. Het antwoord verschijnt in beeld.
	4. Annuleren: druk op Q, of klik nog een keer op dezelfde kaart.

	Op een telefoon of tablet: tik op de kaart en tik daarna op de plek. Het voorbeeld gaat
	daarheen en er verschijnen twee knoppen: "Plaats" (bevestigen) en "Annuleer". Zo zet je
	niet per ongeluk een Guardian neer met een verkeerde tik (battle-start stap 2).

	In de lobby (speler-attribuut Location = "Lobby") is de knoppenbalk verborgen.

	Opmaak via UITheme (StarterPlayerScripts > UI).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local GuardianModels = require(ModulesFolder:WaitForChild("GuardianModels"))
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))
local ProfileController = require(script.Parent:WaitForChild("ProfileController"))
local PathMath = require(ModulesFolder:WaitForChild("Util"):WaitForChild("PathMath"))
local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

local player = Players.LocalPlayer

local VALID_COLOR = Color3.fromRGB(80, 220, 120)
local INVALID_COLOR = Color3.fromRGB(230, 70, 70)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local CARD_WIDTH = 104
local CARD_HEIGHT = 128
local HOTKEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
local MESSAGE_TIME = 2.5 -- seconden
local RAY_LENGTH = 1000 -- studs

local PlacementController = {}

local templatesFolder: Instance
local placeRemote: RemoteFunction
local messageLabel: TextLabel
local messageStroke: UIStroke
local hintLabel: TextLabel
local touchBar: Frame -- "Plaats" / "Annuleer" op telefoon en tablet
local touchPlace: TextButton
-- Per Guardian de kaart en de onderdelen die verversen.
type Card = {
	Button: TextButton,
	Stroke: UIStroke,
	View: ViewportFrame,
	Cost: TextLabel,
	Count: TextLabel,
	Lift: Frame,
}
local cards: { [string]: Card } = {}
local cardOrder: { string } = {}
local guardianBar: Frame

-- Toestand tijdens het plaatsen
local selectedId: string? = nil
local ghost: Model? = nil
local ghostPivotHeight = 0
local rangeCircle: Part? = nil
local ghostHighlight: Highlight? = nil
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
	messageStroke.Color = color or TEXT_COLOR
	messageLabel.Visible = true
	UITheme.Pop(messageLabel)
	task.delay(MESSAGE_TIME, function()
		if messageToken == myToken then
			messageLabel.Visible = false
		end
	end)
end

-- Hoeveel van deze Guardian heb ik nu staan?
local function countPlaced(guardianId: string): number
	local folder = Workspace:FindFirstChild("ActiveGuardians")
	if not folder then
		return 0
	end
	local count = 0
	for _, model in ipairs(folder:GetChildren()) do
		if model:GetAttribute("OwnerUserId") == player.UserId and model:GetAttribute("GuardianId") == guardianId then
			count += 1
		end
	end
	return count
end

local function refreshButtons()
	local essence = player:GetAttribute("Essence") or 0
	for guardianId, card in pairs(cards) do
		local stats = GuardianConfig.Guardians[guardianId]
		local rarity = GuardianConfig.Rarities[stats.Rarity]
		local affordable = essence >= stats.Cost
		local selected = guardianId == selectedId
		local placed = countPlaced(guardianId)
		local maxOnField = GuardianConfig.GetMaxOnField(guardianId)
		local full = maxOnField ~= nil and placed >= maxOnField

		card.View.ImageColor3 = if affordable and not full then Color3.new(1, 1, 1) else Color3.fromRGB(90, 90, 100)
		card.Cost.TextColor3 = if affordable then TEXT_COLOR else UITheme.Colors.Bad
		card.Count.Text = if maxOnField then string.format("%d/%d", placed, maxOnField) else tostring(placed)
		card.Count.TextColor3 = if full then UITheme.Colors.Bad else UITheme.Colors.Muted
		card.Stroke.Color = if selected then Color3.new(1, 1, 1) elseif rarity then rarity.Color else UITheme.Colors.Outline
		card.Stroke.Thickness = if selected then 4 else 2.5
		-- Geselecteerde kaart komt een stukje omhoog.
		TweenService:Create(card.Button, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
			Position = UDim2.fromOffset(0, if selected then -14 else 0),
		}):Play()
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

-- Alleen aanraken (telefoon/tablet, geen muis): dan bevestig je met de knop "Plaats".
local function touchOnly(): boolean
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

-- Toont de knoppen "Plaats" en "Annuleer" tijdens het plaatsen op een touchscherm.
-- "Plaats" is grijs zolang er nog geen plek gekozen is.
local function refreshTouchBar()
	if not touchBar then
		return
	end
	touchBar.Visible = selectedId ~= nil and touchOnly()
	hintLabel.Text = if touchOnly()
		then "Tik op de grond en druk op Plaats."
		else "Klik op de grond om te plaatsen. Q = stoppen."
	local ready = currentPosition ~= nil and not busy
	touchPlace.BackgroundColor3 = if ready then UITheme.ButtonColors.Green else UITheme.ButtonColors.Gray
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
		if ghostHighlight then
			ghostHighlight.FillColor = INVALID_COLOR
			ghostHighlight.OutlineColor = INVALID_COLOR
		end
		return
	end

	currentPosition = result.Position
	ghost:PivotTo(CFrame.new(result.Position + Vector3.new(0, ghostPivotHeight, 0)))
	-- Een cilinder ligt standaard op zijn zij; 90 graden draaien maakt hem plat op de grond.
	rangeCircle.CFrame = CFrame.new(result.Position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local valid = looksValid(stats, result)
	rangeCircle.Color = if valid then VALID_COLOR else INVALID_COLOR
	if ghostHighlight then
		ghostHighlight.FillColor = rangeCircle.Color
		ghostHighlight.OutlineColor = rangeCircle.Color
	end
	refreshTouchBar()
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
	ghostHighlight = nil -- zit in de ghost en is daarmee ook weg
	if rangeCircle then
		rangeCircle:Destroy()
		rangeCircle = nil
	end
	refreshButtons()
	refreshTouchBar()
end

local function startPlacing(guardianId: string)
	stopPlacing()

	local stats = GuardianConfig.Guardians[guardianId]
	local template = GuardianModels.GetTemplate(guardianId) -- echt model of placeholder
	if not template then
		showMessage("Deze Guardian bestaat niet.", INVALID_COLOR)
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
	local newHighlight = Instance.new("Highlight")
	newHighlight.FillColor = INVALID_COLOR
	newHighlight.OutlineColor = INVALID_COLOR
	newHighlight.FillTransparency = 0.65
	newHighlight.DepthMode = Enum.HighlightDepthMode.Occluded
	newHighlight.Parent = newGhost
	ghostHighlight = newHighlight
	newGhost.Parent = Workspace
	ghost = newGhost

	local circle = Instance.new("Part")
	circle.Name = "PlacementRange"
	circle.Shape = Enum.PartType.Cylinder
	circle.Size = Vector3.new(0.2, stats.Range * 2, stats.Range * 2)
	circle.Material = Enum.Material.Neon
	circle.Transparency = 0.7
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
	refreshTouchBar()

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
	refreshTouchBar()
	local guardianId = selectedId
	local ok, success, message = pcall(function()
		return placeRemote:InvokeServer(guardianId, currentPosition)
	end)
	busy = false
	refreshTouchBar()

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

-- Maakt de kaarten opnieuw voor de Guardians in je team (ProfileController).
-- Zolang je profiel nog laadt, staan de starters er.
local function rebuildButtons(loadout: { string })
	for _, card in pairs(cards) do
		card.Lift:Destroy()
	end
	table.clear(cards)
	table.clear(cardOrder)
	if selectedId and not table.find(loadout, selectedId) then
		stopPlacing()
	end
	for order, guardianId in ipairs(loadout) do
		local stats = GuardianConfig.Guardians[guardianId]
		if stats then
			local rarity = GuardianConfig.Rarities[stats.Rarity]
			local rarityColor = if rarity then rarity.Color else UITheme.Colors.Muted

			-- Een leeg vak in de lijst; de kaart zelf kan daarin omhoog schuiven.
			local lift = Instance.new("Frame")
			lift.Name = guardianId
			lift.LayoutOrder = order
			lift.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
			lift.BackgroundTransparency = 1
			lift.Parent = guardianBar

			local button = Instance.new("TextButton")
			button.Name = "Card"
			button.Size = UDim2.fromScale(1, 1)
			button.Text = ""
			UITheme.StyleButton(button, Color3.new(1, 1, 1))
			-- Verloop in de rarity-kleur: boven licht, onder donker.
			local gradient = button:FindFirstChildOfClass("UIGradient")
			if gradient then
				gradient.Color = ColorSequence.new(UITheme.Darken(rarityColor, 0.25), UITheme.Darken(rarityColor, 0.8))
			end
			local stroke = button:FindFirstChildOfClass("UIStroke") :: UIStroke
			stroke.Color = rarityColor
			button.Parent = lift

			local view = UITheme.ModelView(button, GuardianModels.GetTemplate(guardianId))
			view.Position = UDim2.fromOffset(4, 6)
			view.Size = UDim2.new(1, -8, 0, 70)

			local name = UITheme.Title(button, stats.DisplayName, 13)
			name.Position = UDim2.fromOffset(2, 74)
			name.Size = UDim2.new(1, -4, 0, 18)
			name.TextScaled = true
			name.TextWrapped = false -- één regel; lange namen worden kleiner
			local nameLimit = Instance.new("UITextSizeConstraint")
			nameLimit.MaxTextSize = 15
			nameLimit.Parent = name

			local costPill, costLabel = UITheme.Pill(button, UITheme.Colors.Essence, CARD_WIDTH - 16, 26)
			costPill.AnchorPoint = Vector2.new(0.5, 1)
			costPill.Position = UDim2.new(0.5, 6, 1, -6)
			costLabel.Text = tostring(stats.Cost)

			local hotkey = UITheme.Title(button, tostring(order), 16, UITheme.Colors.Gold)
			hotkey.Position = UDim2.fromOffset(6, 2)
			hotkey.Size = UDim2.fromOffset(16, 20)
			hotkey.TextXAlignment = Enum.TextXAlignment.Left
			hotkey.Visible = UserInputService.KeyboardEnabled

			-- Guardians die niet aanvallen krijgen een label, zodat je dat meteen ziet.
			if stats.Kind == "Farm" or stats.Kind == "Support" then
				local badge = UITheme.Title(button, if stats.Kind == "Farm" then "FARM" else "SUPPORT", 11, UITheme.Colors.Text)
				badge.Name = "KindBadge"
				badge.AnchorPoint = Vector2.new(0.5, 0)
				badge.Position = UDim2.new(0.5, 0, 0, 58)
				badge.Size = UDim2.fromOffset(if stats.Kind == "Farm" then 44 else 62, 16)
				badge.BackgroundTransparency = 0
				badge.BackgroundColor3 = if stats.Kind == "Farm" then UITheme.Colors.Good else UITheme.ButtonColors.Gold
				badge.ZIndex = 3
				UITheme.Corner(badge, 8)
			end

			local count = UITheme.Title(button, "", 13, UITheme.Colors.Muted)
			count.AnchorPoint = Vector2.new(1, 0)
			count.Position = UDim2.new(1, -6, 0, 3)
			count.Size = UDim2.fromOffset(40, 18)
			count.TextXAlignment = Enum.TextXAlignment.Right

			button.Activated:Connect(function()
				if selectedId == guardianId then
					stopPlacing()
				else
					startPlacing(guardianId)
				end
			end)
			cards[guardianId] = { Button = button, Stroke = stroke, View = view, Cost = costLabel, Count = count, Lift = lift }
			table.insert(cardOrder, guardianId)
		end
	end
	refreshButtons()
end

local function buildGui()
	local screenGui = Instance.new("ScreenGui")
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Name = "Placement"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = player:WaitForChild("PlayerGui")

	-- Eén laag die op een klein scherm (of een klein Studio-venster) samen kleiner wordt.
	local root = UITheme.ScaledRoot(screenGui, "Root", 0)

	local bar = Instance.new("Frame")
	bar.Name = "GuardianBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -14)
	bar.Size = UDim2.fromOffset(0, CARD_HEIGHT)
	bar.AutomaticSize = Enum.AutomaticSize.X
	bar.BackgroundTransparency = 1
	bar.Parent = root
	guardianBar = bar

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Parent = bar

	hintLabel = UITheme.Title(root, "", 16)
	hintLabel.Name = "Hint"
	hintLabel.AnchorPoint = Vector2.new(0.5, 1)
	hintLabel.Position = UDim2.new(0.5, 0, 1, -CARD_HEIGHT - 34)
	hintLabel.Size = UDim2.fromOffset(460, 22)
	hintLabel.Visible = false

	-- Melding van de server, als een pil met een gekleurde rand (groen = gelukt, rood = niet).
	messageLabel = UITheme.Text(root, "", 18, TEXT_COLOR, UITheme.Fonts.Title)
	messageLabel.Name = "Message"
	messageLabel.AnchorPoint = Vector2.new(0.5, 1)
	messageLabel.Position = UDim2.new(0.5, 0, 1, -CARD_HEIGHT - 62)
	messageLabel.Size = UDim2.fromOffset(0, 36)
	messageLabel.AutomaticSize = Enum.AutomaticSize.X
	messageLabel.TextWrapped = false
	messageLabel.BackgroundColor3 = UITheme.Colors.PanelBottom
	messageLabel.BackgroundTransparency = 0.1
	messageLabel.Visible = false
	UITheme.Corner(messageLabel, 18)
	messageStroke = UITheme.Stroke(messageLabel, TEXT_COLOR, 2.5)
	-- Telefoon/tablet: bevestigen of annuleren, net boven de kaarten.
	touchBar = Instance.new("Frame")
	touchBar.Name = "TouchConfirm"
	touchBar.AnchorPoint = Vector2.new(0.5, 1)
	touchBar.Position = UDim2.new(0.5, 0, 1, -CARD_HEIGHT - 108)
	touchBar.Size = UDim2.fromOffset(300, 54)
	touchBar.BackgroundTransparency = 1
	touchBar.Visible = false
	touchBar.Parent = root
	local touchLayout = Instance.new("UIListLayout")
	touchLayout.FillDirection = Enum.FillDirection.Horizontal
	touchLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	touchLayout.Padding = UDim.new(0, 14)
	touchLayout.SortOrder = Enum.SortOrder.LayoutOrder
	touchLayout.Parent = touchBar
	touchPlace = UITheme.Button(touchBar, "Plaats", "Green", 22)
	touchPlace.Name = "Place"
	touchPlace.Size = UDim2.fromOffset(140, 54)
	touchPlace.LayoutOrder = 1
	touchPlace.Activated:Connect(function()
		if currentPosition and not busy then
			requestPlace()
		end
	end)
	local touchCancel = UITheme.Button(touchBar, "Annuleer", "Red", 22)
	touchCancel.Name = "Cancel"
	touchCancel.Size = UDim2.fromOffset(140, 54)
	touchCancel.LayoutOrder = 2
	touchCancel.Activated:Connect(stopPlacing)

	local messagePadding = Instance.new("UIPadding")
	messagePadding.PaddingLeft = UDim.new(0, 16)
	messagePadding.PaddingRight = UDim.new(0, 16)
	messagePadding.Parent = messageLabel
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

	-- Aantal geplaatst (2/6) bijwerken als er een Guardian bij komt of weg gaat.
	task.spawn(function()
		local guardians = Workspace:WaitForChild("ActiveGuardians")
		guardians.ChildAdded:Connect(function()
			task.defer(refreshButtons) -- de server zet de attributen net na het toevoegen
		end)
		guardians.ChildRemoved:Connect(refreshButtons)
		refreshButtons()
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		-- Sneltoetsen 1-5: kaart kiezen (of nog een keer: stoppen).
		local slot = table.find(HOTKEYS, input.KeyCode)
		if slot and guardianBar.Visible then
			local guardianId = cardOrder[slot]
			if guardianId then
				if selectedId == guardianId then
					stopPlacing()
				else
					startPlacing(guardianId)
				end
			end
			return
		end
		if not selectedId then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			stopPlacing()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			requestPlace()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local camera = Workspace.CurrentCamera
			updateFromRay(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
			-- Alleen aanraken: eerst kijken, dan op "Plaats" drukken. Met muis én touch
			-- (laptop met touchscreen) plaatst een tik meteen, zoals een klik.
			if not touchOnly() then
				requestPlace()
			end
		end
	end)
end

return PlacementController
