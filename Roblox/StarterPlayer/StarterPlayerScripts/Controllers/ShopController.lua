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
	- Het resultaat verschijnt groot in beeld: welke Guardian, rarity, NIEUW of
	  "al in bezit: +Coins".

	Tijdelijke opmaak. De echte UI komt in Fase 8.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local ShopConfig = require(ModulesFolder:WaitForChild("ShopConfig"))
local ProfileController = require(script.Parent:WaitForChild("ProfileController"))

local player = Players.LocalPlayer

local PANEL_NAME = "Shop"
local PANEL_COLOR = Color3.fromRGB(24, 20, 36)
local COLUMN_COLOR = Color3.fromRGB(36, 30, 52)
local COIN_COLOR = Color3.fromRGB(200, 150, 40)
local FREE_COLOR = Color3.fromRGB(60, 170, 100)
local ROBUX_COLOR = Color3.fromRGB(40, 140, 90)
local DISABLED_COLOR = Color3.fromRGB(70, 70, 85)
local CLOSE_COLOR = Color3.fromRGB(90, 90, 110)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local MUTED_COLOR = Color3.fromRGB(160, 160, 170)
local BAD_COLOR = Color3.fromRGB(240, 100, 100)

local ShopController = {}

local shopRemote: RemoteFunction
local panel: Frame
local messageLabel: TextLabel
local resetLabel: TextLabel
local resultFrame: Frame
local resultName: TextLabel
local resultInfo: TextLabel
local resultStroke: UIStroke
local freeButtons: { [string]: TextButton } = {}
local coinButtons: { [string]: TextButton } = {}
local robuxButtons: { [string]: TextButton } = {}
local busy = false

--------------------------------------------------------------------------------
-- Opmaak-hulpjes
--------------------------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function label(parent: Instance, text: string, size: number, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.GothamBold
	l.TextSize = size
	l.TextColor3 = TEXT_COLOR
	l.TextWrapped = true
	l.Text = text
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextSize = 16
	b.TextColor3 = TEXT_COLOR
	b.TextWrapped = true
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b)
	return b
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
	resultName.Text = config.DisplayName
	resultName.TextColor3 = color
	resultStroke.Color = color
	local extra = if result.IsNew
		then "NIEUW! Hij staat in je collectie. Zet hem in je team bij de Teamzuil."
		else string.format("Al in bezit: +%d Coins", result.RefundCoins or 0)
	resultInfo.Text = string.format("%s  ·  %s\n%s\n\n%s", rarity and rarity.DisplayName or "", config.Role or "", config.Description or "", extra)
	resultFrame.Visible = true
	resultFrame.Size = UDim2.fromOffset(200, 120)
	TweenService:Create(resultFrame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(420, 260) }):Play()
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
	panel.Visible = true
	showMessage(if ProfileController.Get() then "" else "Je gegevens worden nog geladen...")
	refresh()
end

function ShopController.Close()
	panel.Visible = false
	resultFrame.Visible = false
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
	column.Size = UDim2.fromOffset(300, 330)
	column.BackgroundColor3 = COLUMN_COLOR
	column.Parent = parent
	corner(column, 10)
	stroke(column, box.Color)

	local title = label(column, box.DisplayName, 22)
	title.TextColor3 = box.Color
	title.Position = UDim2.fromOffset(0, 8)
	title.Size = UDim2.new(1, 0, 0, 28)

	local oddsTitle = label(column, "Kansen", 15, Enum.Font.Gotham)
	oddsTitle.TextColor3 = MUTED_COLOR
	oddsTitle.Position = UDim2.fromOffset(0, 38)
	oddsTitle.Size = UDim2.new(1, 0, 0, 18)

	local y = 58
	for _, rarityId in ipairs(GuardianConfig.RarityOrder) do
		local chance = box.Odds[rarityId]
		if chance and chance > 0 then
			local rarity = GuardianConfig.Rarities[rarityId]
			local row = label(column, string.format("%s   %s%%", rarity.DisplayName, tostring(chance)), 16)
			row.TextColor3 = rarity.Color
			row.Position = UDim2.fromOffset(0, y)
			row.Size = UDim2.new(1, 0, 0, 20)
			y += 21
		end
	end

	local buttonY = 330 - 52
	if box.ProductId then
		local robuxButton = button(column, "", ROBUX_COLOR)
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
	screenGui.Name = "Shop"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 6
	screenGui.Parent = player:WaitForChild("PlayerGui")

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(680, 480)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	panel.Parent = screenGui
	corner(panel, 12)
	stroke(panel, Color3.fromRGB(255, 205, 90))
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function fitScreen()
		local camera = workspace.CurrentCamera
		if camera then
			local viewport = camera.ViewportSize
			scale.Scale = math.min(1, (viewport.X - 20) / 680, (viewport.Y - 20) / 480)
		end
	end
	fitScreen()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
	end

	local title = label(panel, "Kistenhoek", 24)
	title.Position = UDim2.fromOffset(0, 10)
	title.Size = UDim2.new(1, 0, 0, 30)

	local columns = Instance.new("Frame")
	columns.BackgroundTransparency = 1
	columns.Position = UDim2.fromOffset(20, 48)
	columns.Size = UDim2.new(1, -40, 0, 330)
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
	resetLabel.Position = UDim2.fromOffset(20, 382)
	resetLabel.Size = UDim2.new(1, -40, 0, 18)

	messageLabel = label(panel, "", 15)
	messageLabel.Position = UDim2.fromOffset(20, 402)
	messageLabel.Size = UDim2.new(1, -40, 0, 22)

	local closeButton = button(panel, "Sluiten", CLOSE_COLOR)
	closeButton.Position = UDim2.new(0.5, -80, 1, -48)
	closeButton.Size = UDim2.fromOffset(160, 38)
	closeButton.Activated:Connect(ShopController.Close)

	-- Het resultaat van een kist, groot in het midden.
	resultFrame = Instance.new("Frame")
	resultFrame.Name = "Result"
	resultFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	resultFrame.Position = UDim2.fromScale(0.5, 0.5)
	resultFrame.Size = UDim2.fromOffset(420, 260)
	resultFrame.BackgroundColor3 = Color3.fromRGB(16, 14, 24)
	resultFrame.Visible = false
	resultFrame.ZIndex = 10
	resultFrame.Parent = screenGui
	corner(resultFrame, 14)
	resultStroke = stroke(resultFrame, TEXT_COLOR, 4)

	local youGot = label(resultFrame, "Je kreeg", 16, Enum.Font.Gotham)
	youGot.TextColor3 = MUTED_COLOR
	youGot.Position = UDim2.fromOffset(0, 12)
	youGot.Size = UDim2.new(1, 0, 0, 20)
	youGot.ZIndex = 11
	resultName = label(resultFrame, "", 30)
	resultName.Position = UDim2.fromOffset(0, 34)
	resultName.Size = UDim2.new(1, 0, 0, 36)
	resultName.ZIndex = 11
	resultInfo = label(resultFrame, "", 15, Enum.Font.Gotham)
	resultInfo.Position = UDim2.new(0, 16, 0, 74)
	resultInfo.Size = UDim2.new(1, -32, 1, -130)
	resultInfo.TextYAlignment = Enum.TextYAlignment.Top
	resultInfo.ZIndex = 11
	local okButton = button(resultFrame, "Ok", FREE_COLOR)
	okButton.AnchorPoint = Vector2.new(0.5, 1)
	okButton.Position = UDim2.new(0.5, 0, 1, -12)
	okButton.Size = UDim2.fromOffset(140, 36)
	okButton.ZIndex = 11
	okButton.Activated:Connect(function()
		resultFrame.Visible = false
	end)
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
