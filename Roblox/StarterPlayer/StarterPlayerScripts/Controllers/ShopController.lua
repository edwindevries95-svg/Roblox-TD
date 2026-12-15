--[[
	ShopController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > ShopController (ModuleScript)

	Het kistenscherm. Openen: E bij een kist in de Kistenhoek (oostkant van de lobby).

	- Per kist: naam, de kansen per rarity (precies de getallen uit ShopConfig, waarmee
	  de server ook trekt) en de knoppen:
	    Kristalkist: "Gratis openen (x over)" en "Open voor 300 Coins"
	    Prismakist:  "Koop voor 99 Robux"
	- De client vraagt alleen; de server betaalt, trekt en geeft (Remotes > ShopRequest).
	- Robux: eerst vraagt de client de server of het mag (product ingesteld, en niet
	  verboden in jouw land). Dan opent Roblox het betaalvenster. Na betalen stuurt de
	  server het resultaat via Remotes > BoxOpened.
	- Het resultaat verschijnt groot in beeld: eerst schudt een kristal in de kleur van de
	  kist, dan een flits en de Guardian (3D-model) met lichtstralen in de kleur van zijn
	  rarity, NIEUW of "al in bezit: +Coins". Klik op Ok (of nog een keer) om te sluiten.

	Opmaak via UITheme (StarterPlayerScripts > UI).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local ShopConfig = require(ModulesFolder:WaitForChild("ShopConfig"))
local ProfileController = require(script.Parent:WaitForChild("ProfileController"))
local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

local player = Players.LocalPlayer

local PANEL_NAME = "Shop"
local PANEL_WIDTH = 680
local PANEL_HEIGHT = 520
local COLUMN_HEIGHT = 370
local COIN_COLOR = UITheme.ButtonColors.Gold
local FREE_COLOR = UITheme.ButtonColors.Green
local ROBUX_COLOR = Color3.fromRGB(40, 170, 110)
local DISABLED_COLOR = UITheme.ButtonColors.Gray
local CLOSE_COLOR = UITheme.ButtonColors.Gray
local TEXT_COLOR = UITheme.Colors.Text
local MUTED_COLOR = UITheme.Colors.Muted
local BAD_COLOR = UITheme.Colors.Bad
local SHAKE_TIME = 0.9 -- zo lang schudt het kristal voordat de Guardian verschijnt

local ShopController = {}

local shopRemote: RemoteFunction
local panel: Frame
local messageLabel: TextLabel
local resetLabel: TextLabel
local panelScale: UIScale
local resultFrame: TextButton -- donkere laag over het hele scherm (klik = sluiten)
local resultCard: Frame
local resultName: TextLabel
local resultRarity: TextLabel
local resultInfo: TextLabel
local resultStroke: UIStroke
local resultView: Frame -- hier komt het 3D-model
local rays: Frame
local shakeCrystal: Frame
local raysConnection: RBXScriptConnection? = nil
local revealToken = 0
local freeButtons: { [string]: TextButton } = {}
local coinButtons: { [string]: TextButton } = {}
local robuxButtons: { [string]: TextButton } = {}
local busy = false

--------------------------------------------------------------------------------
-- Opmaak-hulpjes
--------------------------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	UITheme.Corner(parent, radius)
end

local function stroke(parent: Instance, color: Color3, thickness: number?): UIStroke
	return UITheme.Stroke(parent, color, thickness)
end

-- Zonder lettertype: een titel (krachtig lettertype met rand). Met lettertype: gewone tekst.
local function label(parent: Instance, text: string, size: number, font: Enum.Font?): TextLabel
	if font then
		return UITheme.Text(parent, text, size, TEXT_COLOR, font)
	end
	return UITheme.Title(parent, text, size, TEXT_COLOR)
end

local function button(parent: Instance, text: string, color: Color3): TextButton
	return UITheme.Button(parent, text, color, 17)
end

local function showMessage(text: string, color: Color3?)
	messageLabel.Text = text
	messageLabel.TextColor3 = color or TEXT_COLOR
end

--------------------------------------------------------------------------------
-- Knoppen bijwerken
--------------------------------------------------------------------------------

local function refresh()
	local profile = ProfileController.Get()
	local coins = player:GetAttribute("Coins") or 0
	for boxId, freeButton in pairs(freeButtons) do
		local box = ShopConfig.Boxes[boxId]
		local used = if profile and profile.FreeUsed then profile.FreeUsed[boxId] or 0 else 0
		local left = math.max(0, box.FreePerDay - used)
		freeButton.Text = string.format("Gratis openen (%d/%d)", left, box.FreePerDay)
		freeButton.BackgroundColor3 = if left > 0 then FREE_COLOR else DISABLED_COLOR
	end
	for boxId, coinButton in pairs(coinButtons) do
		local box = ShopConfig.Boxes[boxId]
		coinButton.Text = string.format("Open voor %d Coins", box.CoinPrice)
		coinButton.BackgroundColor3 = if coins >= box.CoinPrice then COIN_COLOR else DISABLED_COLOR
	end
	local paidAllowed = player:GetAttribute("PaidBoxesAllowed") == true
	for boxId, robuxButton in pairs(robuxButtons) do
		local box = ShopConfig.Boxes[boxId]
		-- Roblox-regel: waar betaalde kisten niet mogen, laten we de knop niet eens zien.
		robuxButton.Visible = paidAllowed
		robuxButton.Text = if box.ProductId == 0 then "Binnenkort te koop" else string.format("Koop voor %d Robux", box.RobuxPrice or 0)
		robuxButton.BackgroundColor3 = if box.ProductId == 0 then DISABLED_COLOR else ROBUX_COLOR
	end
	if profile and profile.NextFreeReset then
		local seconds = math.max(0, profile.NextFreeReset - os.time())
		resetLabel.Text = string.format("Nieuwe gratis kisten over %d uur en %d min.", seconds // 3600, (seconds % 3600) // 60)
	else
		resetLabel.Text = ""
	end
end

--------------------------------------------------------------------------------
-- Resultaat
--------------------------------------------------------------------------------

local function hideResult()
	revealToken += 1
	resultFrame.Visible = false
	if raysConnection then
		raysConnection:Disconnect()
		raysConnection = nil
	end
end

local function showResult(result)
	if type(result) ~= "table" then
		return
	end
	local config = GuardianConfig.Guardians[result.GuardianId]
	if not config then
		return
	end
	local rarity = GuardianConfig.Rarities[result.Rarity]
	local color = if rarity then rarity.Color else TEXT_COLOR
	local box = ShopConfig.Boxes[result.BoxId]
	local boxColor = if box and box.Color then box.Color else UITheme.Colors.Gold

	hideResult()
	revealToken += 1
	local myToken = revealToken
	resultFrame.Visible = true
	resultCard.Visible = false
	rays.Visible = false

	-- 1. Het kristal schudt steeds harder.
	shakeCrystal.Visible = true
	local gem = shakeCrystal:FindFirstChild("Gem") :: Frame
	local gemGradient = gem and gem:FindFirstChildOfClass("UIGradient")
	if gemGradient then
		gemGradient.Color = ColorSequence.new(UITheme.Lighten(boxColor, 0.5), UITheme.Darken(boxColor, 0.2))
	end
	local crystalScale = UITheme.GetScale(shakeCrystal)
	crystalScale.Scale = 0.8
	TweenService:Create(crystalScale, TweenInfo.new(SHAKE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1.25 }):Play()
	local started = os.clock()
	task.spawn(function()
		while revealToken == myToken and os.clock() - started < SHAKE_TIME do
			local strength = (os.clock() - started) / SHAKE_TIME
			shakeCrystal.Rotation = math.random(-10, 10) * (0.3 + strength)
			task.wait(0.04)
		end
		if revealToken ~= myToken then
			return
		end

		-- 2. Flits en de Guardian.
		shakeCrystal.Visible = false
		shakeCrystal.Rotation = 0
		resultName.Text = config.DisplayName
		resultName.TextColor3 = color
		resultStroke.Color = color
		resultRarity.Text = string.upper(if rarity then rarity.DisplayName else "")
		resultRarity.TextColor3 = color
		local extra = if result.IsNew
			then "NIEUW! Zet hem in je team bij de Teamzuil."
			else string.format("Al in bezit: +%d Coins", result.RefundCoins or 0)
		resultInfo.Text = string.format("%s\n%s\n\n%s", config.Role or "", config.Description or "", extra)

		for _, child in ipairs(resultView:GetChildren()) do
			child:Destroy()
		end
		local templates = ReplicatedStorage:FindFirstChild("GuardianTemplates")
		local view = UITheme.ModelView(resultView, templates and templates:FindFirstChild(config.ModelName))
		view.Size = UDim2.fromScale(1, 1)

		for _, ray in ipairs(rays:GetChildren()) do
			if ray:IsA("Frame") then
				ray.BackgroundColor3 = color
			end
		end
		rays.Visible = true
		rays.Rotation = 0
		raysConnection = RunService.RenderStepped:Connect(function(deltaTime)
			rays.Rotation = (rays.Rotation + deltaTime * 25) % 360
		end)
		resultCard.Visible = true
		UITheme.Pop(resultCard)
		UITheme.Pop(rays)
	end)
end

--------------------------------------------------------------------------------
-- Verzoeken
--------------------------------------------------------------------------------

local function request(action: string, boxId: string)
	if busy then
		return
	end
	busy = true
	showMessage("Bezig...", MUTED_COLOR)
	local ok, success, result = pcall(function()
		return shopRemote:InvokeServer(action, boxId)
	end)
	busy = false
	if not ok then
		showMessage("Geen antwoord van de server.", BAD_COLOR)
		return
	end
	if not success then
		showMessage(tostring(result), BAD_COLOR)
		return
	end
	showMessage("")
	if action == "CanBuyRobux" then
		MarketplaceService:PromptProductPurchase(player, result)
		showMessage("Rond de aankoop af in het venster van Roblox.", MUTED_COLOR)
	end
	-- Bij Coins en gratis komt het resultaat via BoxOpened (showResult).
	refresh()
end

--------------------------------------------------------------------------------
-- Openen en sluiten
--------------------------------------------------------------------------------

function ShopController.Open()
	if player:GetAttribute("Location") == "Arena" then
		return
	end
	player:SetAttribute("OpenPanel", PANEL_NAME)
	local wasVisible = panel.Visible
	panel.Visible = true
	if not wasVisible then
		UITheme.Pop(panel, panelScale.Scale)
	end
	showMessage(if ProfileController.Get() then "" else "Je gegevens worden nog geladen...")
	refresh()
end

function ShopController.Close()
	panel.Visible = false
	hideResult()
	if player:GetAttribute("OpenPanel") == PANEL_NAME then
		player:SetAttribute("OpenPanel", nil)
	end
end

--------------------------------------------------------------------------------
-- Scherm opbouwen
--------------------------------------------------------------------------------

local function buildColumn(parent: Instance, boxId: string, order: number)
	local box = ShopConfig.Boxes[boxId]
	local column = Instance.new("Frame")
	column.Name = boxId
	column.LayoutOrder = order
	column.Size = UDim2.fromOffset(300, COLUMN_HEIGHT)
	column.Parent = parent
	UITheme.StyleInner(column, box.Color)
	UITheme.Gradient(column, Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 165))

	-- Een groot kristal in de kleur van de kist.
	local crystal = UITheme.Crystal(column, box.Color, 54)
	crystal.AnchorPoint = Vector2.new(0.5, 0)
	crystal.Position = UDim2.new(0.5, 0, 0, 6)

	local title = label(column, box.DisplayName, 24)
	title.TextColor3 = box.Color
	title.Position = UDim2.fromOffset(0, 60)
	title.Size = UDim2.new(1, 0, 0, 28)

	local oddsTitle = label(column, "Kansen", 14, UITheme.Fonts.Light)
	oddsTitle.TextColor3 = MUTED_COLOR
	oddsTitle.Position = UDim2.fromOffset(0, 88)
	oddsTitle.Size = UDim2.new(1, 0, 0, 16)

	local y = 106
	for _, rarityId in ipairs(GuardianConfig.RarityOrder) do
		local chance = box.Odds[rarityId]
		if chance and chance > 0 then
			local rarity = GuardianConfig.Rarities[rarityId]
			local row = label(column, string.format("%s   %s%%", rarity.DisplayName, tostring(chance)), 16, UITheme.Fonts.Body)
			row.TextColor3 = rarity.Color
			row.Position = UDim2.fromOffset(0, y)
			row.Size = UDim2.new(1, 0, 0, 20)
			y += 21
		end
	end

	local buttonY = COLUMN_HEIGHT - 52
	if box.ProductId then
		local robuxButton = button(column, "", ROBUX_COLOR)
		robuxButton.ZIndex = 2
		robuxButton.Position = UDim2.new(0, 20, 0, buttonY)
		robuxButton.Size = UDim2.new(1, -40, 0, 40)
		robuxButton.Activated:Connect(function()
			request("CanBuyRobux", boxId)
		end)
		robuxButtons[boxId] = robuxButton
		local note = label(column, "Alleen Rare of beter!", 14, Enum.Font.Gotham)
		note.TextColor3 = MUTED_COLOR
		note.Position = UDim2.new(0, 0, 0, buttonY - 24)
		note.Size = UDim2.new(1, 0, 0, 18)
	end
	if box.CoinPrice then
		local coinButton = button(column, "", COIN_COLOR)
		coinButton.Position = UDim2.new(0, 20, 0, buttonY)
		coinButton.Size = UDim2.new(1, -40, 0, 40)
		coinButton.Activated:Connect(function()
			request("OpenCoins", boxId)
		end)
		coinButtons[boxId] = coinButton
		buttonY -= 48
	end
	if box.FreePerDay then
		local freeButton = button(column, "", FREE_COLOR)
		freeButton.Position = UDim2.new(0, 20, 0, buttonY)
		freeButton.Size = UDim2.new(1, -40, 0, 40)
		freeButton.Activated:Connect(function()
			request("OpenFree", boxId)
		end)
		freeButtons[boxId] = freeButton
	end
end

local function buildGui()
	local screenGui = Instance.new("ScreenGui")
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Name = "Shop"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true -- de donkere laag van een kist bedekt ook de bovenrand
	screenGui.DisplayOrder = 6
	screenGui.Parent = player:WaitForChild("PlayerGui")

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT)
	panel.Visible = false
	panel.Parent = screenGui
	UITheme.StylePanel(panel)
	local scale = UITheme.GetScale(panel)
	panelScale = scale
	local function fitScreen()
		local camera = workspace.CurrentCamera
		if camera then
			local viewport = camera.ViewportSize
			scale.Scale = math.min(1, (viewport.X - 20) / PANEL_WIDTH, (viewport.Y - 20) / PANEL_HEIGHT)
		end
	end
	fitScreen()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
	end

	local title = label(panel, "Kistenhoek", 32)
	title.TextColor3 = UITheme.Colors.Gold
	title.Position = UDim2.fromOffset(0, 8)
	title.Size = UDim2.new(1, 0, 0, 36)

	local columns = Instance.new("Frame")
	columns.BackgroundTransparency = 1
	columns.Position = UDim2.fromOffset(20, 48)
	columns.Size = UDim2.new(1, -40, 0, COLUMN_HEIGHT)
	columns.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 20)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = columns
	for order, boxId in ipairs(ShopConfig.BoxOrder) do
		buildColumn(columns, boxId, order)
	end

	resetLabel = label(panel, "", 14, Enum.Font.Gotham)
	resetLabel.TextColor3 = MUTED_COLOR
	resetLabel.Position = UDim2.fromOffset(20, 48 + COLUMN_HEIGHT + 4)
	resetLabel.Size = UDim2.new(1, -40, 0, 18)

	messageLabel = label(panel, "", 15, UITheme.Fonts.Body)
	messageLabel.Position = UDim2.fromOffset(20, 48 + COLUMN_HEIGHT + 24)
	messageLabel.Size = UDim2.new(1, -40, 0, 22)

	local closeButton = button(panel, "Sluiten", CLOSE_COLOR)
	closeButton.Position = UDim2.new(0.5, -80, 1, -50)
	closeButton.Size = UDim2.fromOffset(160, 40)
	closeButton.Activated:Connect(ShopController.Close)

	-- Het resultaat van een kist, groot in het midden, over het hele scherm.
	resultFrame = Instance.new("TextButton")
	resultFrame.Name = "Result"
	resultFrame.Text = ""
	resultFrame.AutoButtonColor = false
	resultFrame.Size = UDim2.fromScale(1, 1)
	resultFrame.BackgroundColor3 = Color3.fromRGB(8, 6, 16)
	resultFrame.BackgroundTransparency = 0.35
	resultFrame.BorderSizePixel = 0
	resultFrame.Visible = false
	resultFrame.ZIndex = 10
	resultFrame.Parent = screenGui
	-- Klik ergens (behalve tijdens het schudden): sluiten.
	resultFrame.Activated:Connect(function()
		if resultCard.Visible then
			hideResult()
		end
	end)

	-- Lichtstralen achter de kaart: 8 smalle balken die langzaam draaien.
	rays = Instance.new("Frame")
	rays.Name = "Rays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromOffset(760, 760)
	rays.BackgroundTransparency = 1
	rays.ZIndex = 11
	rays.Parent = resultFrame
	for index = 0, 7 do
		local ray = Instance.new("Frame")
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.new(0, 46, 1, 0)
		ray.Rotation = index * 22.5
		ray.BackgroundColor3 = UITheme.Colors.Gold
		ray.BorderSizePixel = 0
		ray.ZIndex = 11
		ray.Parent = rays
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = ray
	end

	shakeCrystal = UITheme.Crystal(resultFrame, UITheme.Colors.Gold, 150)
	shakeCrystal.AnchorPoint = Vector2.new(0.5, 0.5)
	shakeCrystal.Position = UDim2.fromScale(0.5, 0.5)
	shakeCrystal.ZIndex = 12
	shakeCrystal.Visible = false

	resultCard = Instance.new("Frame")
	resultCard.Name = "Card"
	resultCard.AnchorPoint = Vector2.new(0.5, 0.5)
	resultCard.Position = UDim2.fromScale(0.5, 0.5)
	resultCard.Size = UDim2.fromOffset(440, 400)
	resultCard.ZIndex = 12
	resultCard.Parent = resultFrame
	UITheme.StylePanel(resultCard)
	resultStroke = resultCard:FindFirstChildOfClass("UIStroke") :: UIStroke
	resultStroke.Thickness = 4

	local youGot = label(resultCard, "Je kreeg", 16, UITheme.Fonts.Light)
	youGot.TextColor3 = MUTED_COLOR
	youGot.Position = UDim2.fromOffset(0, 10)
	youGot.Size = UDim2.new(1, 0, 0, 20)

	resultView = Instance.new("Frame")
	resultView.BackgroundTransparency = 1
	resultView.AnchorPoint = Vector2.new(0.5, 0)
	resultView.Position = UDim2.new(0.5, 0, 0, 28)
	resultView.Size = UDim2.fromOffset(160, 140)
	resultView.Parent = resultCard

	resultName = label(resultCard, "", 34)
	resultName.Position = UDim2.fromOffset(0, 168)
	resultName.Size = UDim2.new(1, 0, 0, 38)
	resultRarity = label(resultCard, "", 18)
	resultRarity.Position = UDim2.fromOffset(0, 204)
	resultRarity.Size = UDim2.new(1, 0, 0, 22)
	resultInfo = label(resultCard, "", 15, UITheme.Fonts.Light)
	resultInfo.Position = UDim2.new(0, 20, 0, 232)
	resultInfo.Size = UDim2.new(1, -40, 0, 110)
	resultInfo.TextYAlignment = Enum.TextYAlignment.Top
	local okButton = button(resultCard, "Ok", FREE_COLOR)
	okButton.AnchorPoint = Vector2.new(0.5, 1)
	okButton.Position = UDim2.new(0.5, 0, 1, -14)
	okButton.Size = UDim2.fromOffset(150, 42)
	okButton.Activated:Connect(hideResult)
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

function ShopController.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	shopRemote = remotes:WaitForChild("ShopRequest")
	buildGui()

	remotes:WaitForChild("BoxOpened").OnClientEvent:Connect(function(result)
		showResult(result)
		refresh()
	end)
	ProfileController.Changed:Connect(refresh)
	player:GetAttributeChangedSignal("Coins"):Connect(refresh)
	player:GetAttributeChangedSignal("PaidBoxesAllowed"):Connect(refresh)

	player:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if panel.Visible and player:GetAttribute("OpenPanel") ~= PANEL_NAME then
			panel.Visible = false
		end
	end)
	player:GetAttributeChangedSignal("Location"):Connect(function()
		if player:GetAttribute("Location") == "Arena" then
			ShopController.Close()
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:GetAttribute("BoxId") then
			ShopController.Open()
		end
	end)
end

return ShopController
