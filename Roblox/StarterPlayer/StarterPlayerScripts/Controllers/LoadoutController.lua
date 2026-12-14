--[[
	LoadoutController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > LoadoutController (ModuleScript)

	Het scherm "Jouw team": kies welke Guardians (maximaal 5) je meeneemt naar het potje.
	Openen: de knop "Team" linksboven (alleen in de lobby) of E bij de Teamzuil.

	- Bovenin: je 5 plekken. Klik op een plek om die Guardian eruit te halen.
	- Daaronder: alle Guardians. Kleur van de rand = rarity. Grijs = nog niet in bezit
	  (die vind je in kisten). Klik op een Guardian om hem toe te voegen of weg te halen,
	  en om zijn uitleg te lezen.
	- "Opslaan" stuurt het team naar de server (Remotes > ProfileRequest "SetLoadout").
	  De server controleert of je de Guardians hebt en of je in de lobby bent.

	Er is steeds maar één scherm tegelijk open: dat regelt het lokale speler-attribuut
	OpenPanel ("Loadout" of "Shop"). Alleen op de client, de server ziet het niet.

	Tijdelijke opmaak. De echte UI komt in Fase 8.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))
local ProfileController = require(script.Parent:WaitForChild("ProfileController"))

local player = Players.LocalPlayer

local PANEL_NAME = "Loadout"
local PANEL_COLOR = Color3.fromRGB(24, 20, 36)
local CARD_COLOR = Color3.fromRGB(40, 32, 60)
local CARD_LOCKED_COLOR = Color3.fromRGB(32, 30, 38)
local CARD_IN_TEAM_COLOR = Color3.fromRGB(70, 110, 80)
local SAVE_COLOR = Color3.fromRGB(60, 170, 100)
local CLOSE_COLOR = Color3.fromRGB(90, 90, 110)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local MUTED_COLOR = Color3.fromRGB(150, 150, 160)
local GOOD_COLOR = Color3.fromRGB(110, 230, 140)
local BAD_COLOR = Color3.fromRGB(240, 100, 100)

local LoadoutController = {}

local panel: Frame
local teamButton: TextButton
local slotsFrame: Frame
local cardsFrame: ScrollingFrame
local detailLabel: TextLabel
local messageLabel: TextLabel
local saveButton: TextButton

local draft: { string } = {}
local cards: { [string]: TextButton } = {}
local saving = false

--------------------------------------------------------------------------------
-- Hulpfuncties voor de opmaak
--------------------------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number?)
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

local function rarityColor(guardianId: string): Color3
	local config = GuardianConfig.Guardians[guardianId]
	local rarity = config and GuardianConfig.Rarities[config.Rarity]
	return if rarity then rarity.Color else MUTED_COLOR
end

local function showMessage(text: string, color: Color3?)
	messageLabel.Text = text
	messageLabel.TextColor3 = color or TEXT_COLOR
end

--------------------------------------------------------------------------------
-- Inhoud verversen
--------------------------------------------------------------------------------

local function sameList(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for index, id in ipairs(a) do
		if b[index] ~= id then
			return false
		end
	end
	return true
end

local refresh -- vooruit gedeclareerd

local function showDetails(guardianId: string)
	local config = GuardianConfig.Guardians[guardianId]
	if not config then
		return
	end
	local rarity = GuardianConfig.Rarities[config.Rarity]
	local owned = ProfileController.Owns(guardianId)
	detailLabel.Text = string.format("%s  ·  %s  ·  %s  ·  %d Essence\n%s%s",
		config.DisplayName, rarity and rarity.DisplayName or "?", config.Role or "", config.Cost,
		config.Description or "", if owned then "" else "\nNog niet in bezit: te vinden in kisten.")
	detailLabel.TextColor3 = if owned then TEXT_COLOR else MUTED_COLOR
end

local function toggle(guardianId: string)
	showDetails(guardianId)
	if not ProfileController.Owns(guardianId) then
		return
	end
	local index = table.find(draft, guardianId)
	if index then
		if #draft <= 1 then
			showMessage("Je team heeft minstens één Guardian nodig.", BAD_COLOR)
			return
		end
		table.remove(draft, index)
	elseif #draft >= ProfileConfig.LoadoutSize then
		showMessage(string.format("Je team is vol (%d). Haal er eerst een uit.", ProfileConfig.LoadoutSize), BAD_COLOR)
		return
	else
		table.insert(draft, guardianId)
	end
	showMessage("")
	refresh()
end

function refresh()
	local profile = ProfileController.Get()
	-- De plekken bovenin.
	for _, child in ipairs(slotsFrame:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for slot = 1, ProfileConfig.LoadoutSize do
		local guardianId = draft[slot]
		local config = guardianId and GuardianConfig.Guardians[guardianId]
		local slotButton = button(slotsFrame, if config then config.DisplayName else "leeg", if config then CARD_IN_TEAM_COLOR else CARD_LOCKED_COLOR)
		slotButton.LayoutOrder = slot
		slotButton.Size = UDim2.fromOffset(112, 48)
		slotButton.TextSize = 14
		if config then
			stroke(slotButton, rarityColor(guardianId))
			slotButton.Activated:Connect(function()
				toggle(guardianId)
			end)
		else
			slotButton.TextColor3 = MUTED_COLOR
		end
	end
	-- De kaarten.
	for guardianId, card in pairs(cards) do
		local owned = ProfileController.Owns(guardianId)
		local inTeam = table.find(draft, guardianId) ~= nil
		card.BackgroundColor3 = if inTeam then CARD_IN_TEAM_COLOR elseif owned then CARD_COLOR else CARD_LOCKED_COLOR
		card.TextColor3 = if owned then TEXT_COLOR else MUTED_COLOR
	end
	local changed = profile ~= nil and not sameList(draft, profile.Loadout)
	saveButton.Text = if changed then "Opslaan" else "Opgeslagen"
	saveButton.BackgroundColor3 = if changed then SAVE_COLOR else CLOSE_COLOR
end

--------------------------------------------------------------------------------
-- Openen en sluiten
--------------------------------------------------------------------------------

function LoadoutController.Open()
	if player:GetAttribute("Location") == "Arena" then
		return
	end
	local profile = ProfileController.Get()
	draft = table.clone(if profile then profile.Loadout else ProfileConfig.StarterGuardians)
	showMessage(if profile then "Klik op een Guardian om hem toe te voegen of weg te halen." else "Je gegevens worden nog geladen...")
	detailLabel.Text = ""
	player:SetAttribute("OpenPanel", PANEL_NAME)
	panel.Visible = true
	refresh()
end

function LoadoutController.Close()
	panel.Visible = false
	if player:GetAttribute("OpenPanel") == PANEL_NAME then
		player:SetAttribute("OpenPanel", nil)
	end
end

local function save()
	if saving then
		return
	end
	saving = true
	saveButton.Text = "Bezig..."
	local success, message = ProfileController.Request("SetLoadout", draft)
	saving = false
	showMessage(tostring(message or ""), if success then GOOD_COLOR else BAD_COLOR)
	refresh()
end

--------------------------------------------------------------------------------
-- Scherm opbouwen
--------------------------------------------------------------------------------

local function buildGui()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Loadout"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 5
	screenGui.Parent = player:WaitForChild("PlayerGui")

	teamButton = button(screenGui, "Team", Color3.fromRGB(60, 120, 90))
	teamButton.Name = "TeamButton"
	teamButton.Position = UDim2.fromOffset(16, 60)
	teamButton.Size = UDim2.fromOffset(110, 40)
	teamButton.TextSize = 18
	teamButton.Activated:Connect(function()
		if panel.Visible then
			LoadoutController.Close()
		else
			LoadoutController.Open()
		end
	end)

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(660, 470)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	panel.Parent = screenGui
	corner(panel, 12)
	stroke(panel, Color3.fromRGB(80, 220, 150))
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(660, 470)
	sizeLimit.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function fitScreen()
		local camera = workspace.CurrentCamera
		if camera then
			local viewport = camera.ViewportSize
			scale.Scale = math.min(1, (viewport.X - 20) / 660, (viewport.Y - 20) / 470)
		end
	end
	fitScreen()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
	end

	local title = label(panel, "Jouw team", 24)
	title.Position = UDim2.fromOffset(0, 10)
	title.Size = UDim2.new(1, 0, 0, 30)

	slotsFrame = Instance.new("Frame")
	slotsFrame.BackgroundTransparency = 1
	slotsFrame.Position = UDim2.fromOffset(20, 48)
	slotsFrame.Size = UDim2.new(1, -40, 0, 52)
	slotsFrame.Parent = panel
	local slotsLayout = Instance.new("UIListLayout")
	slotsLayout.FillDirection = Enum.FillDirection.Horizontal
	slotsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	slotsLayout.Padding = UDim.new(0, 8)
	slotsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotsLayout.Parent = slotsFrame

	cardsFrame = Instance.new("ScrollingFrame")
	cardsFrame.BackgroundTransparency = 1
	cardsFrame.Position = UDim2.fromOffset(20, 110)
	cardsFrame.Size = UDim2.new(1, -40, 0, 210)
	cardsFrame.ScrollBarThickness = 6
	cardsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	cardsFrame.CanvasSize = UDim2.new()
	cardsFrame.Parent = panel
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(116, 62)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = cardsFrame

	for order, guardianId in ipairs(GuardianConfig.ButtonOrder) do
		local config = GuardianConfig.Guardians[guardianId]
		if config then
			local rarity = GuardianConfig.Rarities[config.Rarity]
			local card = button(cardsFrame, string.format("%s\n%s", config.DisplayName, rarity and rarity.DisplayName or ""), CARD_COLOR)
			card.Name = guardianId
			card.LayoutOrder = order
			card.TextSize = 14
			stroke(card, rarityColor(guardianId))
			card.Activated:Connect(function()
				toggle(guardianId)
			end)
			cards[guardianId] = card
		end
	end

	detailLabel = label(panel, "", 15, Enum.Font.Gotham)
	detailLabel.Position = UDim2.fromOffset(20, 328)
	detailLabel.Size = UDim2.new(1, -40, 0, 64)
	detailLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailLabel.TextYAlignment = Enum.TextYAlignment.Top

	messageLabel = label(panel, "", 15)
	messageLabel.Position = UDim2.fromOffset(20, 394)
	messageLabel.Size = UDim2.new(1, -40, 0, 22)

	saveButton = button(panel, "Opslaan", SAVE_COLOR)
	saveButton.Position = UDim2.new(0.5, -170, 1, -50)
	saveButton.Size = UDim2.fromOffset(160, 38)
	saveButton.Activated:Connect(save)

	local closeButton = button(panel, "Sluiten", CLOSE_COLOR)
	closeButton.Position = UDim2.new(0.5, 10, 1, -50)
	closeButton.Size = UDim2.fromOffset(160, 38)
	closeButton.Activated:Connect(LoadoutController.Close)
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

function LoadoutController.Init()
	buildGui()

	local function refreshLocation()
		local inLobby = player:GetAttribute("Location") ~= "Arena"
		teamButton.Visible = inLobby
		if not inLobby then
			LoadoutController.Close()
		end
	end
	player:GetAttributeChangedSignal("Location"):Connect(refreshLocation)
	refreshLocation()

	-- Een ander scherm gaat open: dit scherm dicht.
	player:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if panel.Visible and player:GetAttribute("OpenPanel") ~= PANEL_NAME then
			panel.Visible = false
		end
	end)

	ProfileController.Changed:Connect(function(snapshot)
		if not panel.Visible then
			return
		end
		-- Nieuwe Guardian uit een kist of opgeslagen: plekken en kaarten bijwerken.
		if not saving and sameList(draft, snapshot.Loadout) == false and #draft == 0 then
			draft = table.clone(snapshot.Loadout)
		end
		refresh()
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:GetAttribute("Kiosk") == "Team" then
			LoadoutController.Open()
		end
	end)
end

return LoadoutController
