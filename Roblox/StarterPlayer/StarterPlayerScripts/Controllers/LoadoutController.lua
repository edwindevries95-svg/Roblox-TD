--[[
	LoadoutController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > LoadoutController (ModuleScript)

	Het scherm "Jouw team": kies welke Guardians (maximaal 5) je meeneemt naar het potje.
	Openen: de knop "Team" linksboven (alleen in de lobby) of E bij de Teamzuil.

	- Bovenin: je 5 plekken, met het 3D-model. Klik op een plek om die Guardian eruit te halen.
	- Daaronder: alle Guardians als kaarten met 3D-model. Kleur van de rand = rarity.
	  Groen vinkje = in je team. Donker met slotje-tekst = nog niet in bezit (die vind je in
	  kisten). Klik op een Guardian om hem toe te voegen of weg te halen, en om zijn uitleg
	  te lezen.
	- "Opslaan" stuurt het team naar de server (Remotes > ProfileRequest "SetLoadout").
	  De server controleert of je de Guardians hebt en of je in de lobby bent.
	- Levels (GDD hoofdstuk 7): iedere kaart toont "Lv 3" (goud = klaar voor een level omhoog).
	  Klik je op een Guardian, dan zie je rechtsonder zijn level, XP-balk en de knop
	  "Level up" (Remotes > ProfileRequest "LevelUp"). XP krijg je na ieder potje.

	Er is steeds maar één scherm tegelijk open: dat regelt het lokale speler-attribuut
	OpenPanel ("Loadout" of "Shop"). Alleen op de client, de server ziet het niet.

	Opmaak via UITheme (StarterPlayerScripts > UI).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))
local ProfileController = require(script.Parent:WaitForChild("ProfileController"))
local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

local player = Players.LocalPlayer

local PANEL_NAME = "Loadout"
local PANEL_WIDTH = 700
local PANEL_HEIGHT = 540
local CARD_COLOR = Color3.fromRGB(62, 52, 100)
local CARD_LOCKED_COLOR = Color3.fromRGB(36, 33, 48)
local CARD_IN_TEAM_COLOR = Color3.fromRGB(60, 140, 90)
local SAVE_COLOR = UITheme.ButtonColors.Green
local CLOSE_COLOR = UITheme.ButtonColors.Gray
local TEXT_COLOR = UITheme.Colors.Text
local MUTED_COLOR = UITheme.Colors.Muted
local GOOD_COLOR = UITheme.Colors.Good
local BAD_COLOR = UITheme.Colors.Bad

local LoadoutController = {}

local panel: Frame
local teamButton: TextButton
local slotsFrame: Frame
local cardsFrame: ScrollingFrame
local detailLabel: TextLabel
local messageLabel: TextLabel
local saveButton: TextButton
local levelBox: Frame
local levelTitle: TextLabel
local xpBar
local levelButton: TextButton
local selectedId: string? = nil
local levelingUp = false

local draft: { string } = {}
local cards: { [string]: TextButton } = {}
local templatesFolder: Instance? = nil
local panelScale: UIScale
local saving = false

--------------------------------------------------------------------------------
-- Hulpfuncties voor de opmaak
--------------------------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	UITheme.Corner(parent, radius)
end

local function stroke(parent: Instance, color: Color3, thickness: number?): UIStroke
	return UITheme.Stroke(parent, color, thickness or 2.5)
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

-- Het 3D-model van een Guardian in een kaart of plek.
local function modelView(parent: Instance, guardianId: string): ViewportFrame
	local config = GuardianConfig.Guardians[guardianId]
	local template = if config and templatesFolder then templatesFolder:FindFirstChild(config.ModelName) else nil
	return UITheme.ModelView(parent, template)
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

-- Level en XP van een Guardian uit het profiel (level 1 zonder gegevens).
local function levelInfo(guardianId: string): (number, number)
	local profile = ProfileController.Get()
	local entry = profile and profile.Levels and profile.Levels[guardianId]
	if type(entry) == "table" then
		return entry.Level or 1, entry.XP or 0
	end
	return 1, 0
end

local function canLevelUp(guardianId: string): boolean
	local level, xp = levelInfo(guardianId)
	return ProfileController.Owns(guardianId) and level < ProfileConfig.Levels.MaxLevel and xp >= ProfileConfig.GetXPToNext(level)
end

-- Het vak rechtsonder: level, XP-balk en de knop.
local function refreshLevelBox()
	local guardianId = selectedId
	if not guardianId or not ProfileController.Owns(guardianId) then
		levelBox.Visible = false
		return
	end
	levelBox.Visible = true
	local level, xp = levelInfo(guardianId)
	local maxLevel = ProfileConfig.Levels.MaxLevel
	local bonus = math.floor((ProfileConfig.GetLevelMultiplier(level) - 1) * 1000 + 0.5) / 10
	levelTitle.Text = string.format("Level %d / %d  ·  +%s%% schade", level, maxLevel, tostring(bonus))
	if level >= maxLevel then
		xpBar.Set(1, "Maximum", UITheme.Colors.Gold)
		levelButton.Text = "Awakening komt later"
		levelButton.BackgroundColor3 = CLOSE_COLOR
		return
	end
	local needed = ProfileConfig.GetXPToNext(level)
	xpBar.Set(math.clamp(xp / needed, 0, 1), string.format("%d / %d XP", xp, needed), GOOD_COLOR)
	local cost = ProfileConfig.GetLevelCost(level + 1)
	if xp >= needed then
		levelButton.Text = string.format("Level up  ·  %d Coins", cost)
		levelButton.BackgroundColor3 = UITheme.ButtonColors.Gold
	else
		levelButton.Text = string.format("Nog %d XP nodig", needed - xp)
		levelButton.BackgroundColor3 = CLOSE_COLOR
	end
end

local function levelUp()
	local guardianId = selectedId
	if levelingUp or not guardianId or not canLevelUp(guardianId) then
		return
	end
	levelingUp = true
	levelButton.Text = "Bezig..."
	local success, message = ProfileController.Request("LevelUp", guardianId)
	levelingUp = false
	showMessage(tostring(message or ""), if success then GOOD_COLOR else BAD_COLOR)
	if success then
		UITheme.Bounce(levelBox, 0.1)
		local card = cards[guardianId]
		if card then
			UITheme.Bounce(card, 0.15)
		end
	end
	refresh()
end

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
	selectedId = guardianId
	refreshLevelBox()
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
		local slotButton = button(slotsFrame, "", if config then CARD_COLOR else CARD_LOCKED_COLOR)
		slotButton.LayoutOrder = slot
		slotButton.Size = UDim2.fromOffset(112, 96)
		if config then
			local slotStroke = slotButton:FindFirstChildOfClass("UIStroke")
			if slotStroke then
				slotStroke.Color = rarityColor(guardianId)
			end
			local view = modelView(slotButton, guardianId)
			view.Position = UDim2.fromOffset(4, 2)
			view.Size = UDim2.new(1, -8, 0, 70)
			local name = label(slotButton, config.DisplayName, 13)
			name.Position = UDim2.new(0, 2, 1, -24)
			name.Size = UDim2.new(1, -4, 0, 20)
			name.TextScaled = true
			name.TextWrapped = false
			slotButton.Activated:Connect(function()
				toggle(guardianId)
			end)
		else
			slotButton.Text = string.format("Plek %d\nleeg", slot)
			slotButton.TextSize = 15
			slotButton.TextColor3 = MUTED_COLOR
		end
	end
	-- De kaarten.
	for guardianId, card in pairs(cards) do
		local owned = ProfileController.Owns(guardianId)
		local inTeam = table.find(draft, guardianId) ~= nil
		card.BackgroundColor3 = if inTeam then CARD_IN_TEAM_COLOR elseif owned then CARD_COLOR else CARD_LOCKED_COLOR
		local view = card:FindFirstChild("ModelView") :: ViewportFrame?
		if view then
			view.ImageColor3 = if owned then Color3.new(1, 1, 1) else Color3.fromRGB(40, 40, 50)
		end
		local check = card:FindFirstChild("InTeam") :: TextLabel?
		if check then
			check.Visible = inTeam
		end
		local locked = card:FindFirstChild("Locked") :: TextLabel?
		if locked then
			locked.Visible = not owned
		end
		local levelLabel = card:FindFirstChild("Level") :: TextLabel?
		if levelLabel then
			local level = levelInfo(guardianId)
			levelLabel.Visible = owned
			levelLabel.Text = string.format("Lv %d", level)
			levelLabel.TextColor3 = if canLevelUp(guardianId) then UITheme.Colors.Gold else TEXT_COLOR
		end
	end
	refreshLevelBox()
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
	selectedId = nil
	player:SetAttribute("OpenPanel", PANEL_NAME)
	local wasVisible = panel.Visible
	panel.Visible = true
	if not wasVisible then
		UITheme.Pop(panel, panelScale.Scale)
	end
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
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Name = "Loadout"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 5
	screenGui.Parent = player:WaitForChild("PlayerGui")

	teamButton = button(screenGui, "Team", UITheme.ButtonColors.Green)
	teamButton.Name = "TeamButton"
	teamButton.Position = UDim2.fromOffset(16, 12)
	teamButton.Size = UDim2.fromOffset(120, 46)
	teamButton.TextSize = 22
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
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT)
	panel.Visible = false
	panel.Parent = screenGui
	UITheme.StylePanel(panel, Color3.fromRGB(80, 220, 150))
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

	local title = label(panel, "Jouw team", 32)
	title.TextColor3 = Color3.fromRGB(120, 240, 170)
	title.Position = UDim2.fromOffset(0, 8)
	title.Size = UDim2.new(1, 0, 0, 36)

	slotsFrame = Instance.new("Frame")
	slotsFrame.BackgroundTransparency = 1
	slotsFrame.Position = UDim2.fromOffset(20, 50)
	slotsFrame.Size = UDim2.new(1, -40, 0, 100)
	slotsFrame.Parent = panel
	local slotsLayout = Instance.new("UIListLayout")
	slotsLayout.FillDirection = Enum.FillDirection.Horizontal
	slotsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	slotsLayout.Padding = UDim.new(0, 8)
	slotsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotsLayout.Parent = slotsFrame

	cardsFrame = Instance.new("ScrollingFrame")
	cardsFrame.BackgroundTransparency = 1
	cardsFrame.Position = UDim2.fromOffset(20, 162)
	cardsFrame.Size = UDim2.new(1, -40, 0, 230)
	cardsFrame.ScrollBarImageColor3 = UITheme.Colors.Gold
	cardsFrame.ScrollBarThickness = 6
	cardsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	cardsFrame.CanvasSize = UDim2.new()
	cardsFrame.Parent = panel
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(98, 108)
	grid.CellPadding = UDim2.fromOffset(10, 10)
	-- Ruimte zodat de veer-animatie en de randen niet afgeknipt worden.
	local gridPadding = Instance.new("UIPadding")
	gridPadding.PaddingTop = UDim.new(0, 6)
	gridPadding.PaddingLeft = UDim.new(0, 6)
	gridPadding.PaddingBottom = UDim.new(0, 6)
	gridPadding.Parent = cardsFrame
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = cardsFrame

	for order, guardianId in ipairs(GuardianConfig.ButtonOrder) do
		local config = GuardianConfig.Guardians[guardianId]
		if config then
			local rarity = GuardianConfig.Rarities[config.Rarity]
			local card = button(cardsFrame, "", CARD_COLOR)
			card.Name = guardianId
			card.LayoutOrder = order
			local cardStroke = card:FindFirstChildOfClass("UIStroke")
			if cardStroke then
				cardStroke.Color = rarityColor(guardianId)
			end
			local view = modelView(card, guardianId)
			view.Position = UDim2.fromOffset(4, 4)
			view.Size = UDim2.new(1, -8, 0, 62)
			local name = label(card, config.DisplayName, 13)
			name.Position = UDim2.new(0, 2, 0, 66)
			name.Size = UDim2.new(1, -4, 0, 18)
			name.TextScaled = true
			name.TextWrapped = false
			local rarityLabel = label(card, rarity and rarity.DisplayName or "", 12, UITheme.Fonts.Body)
			rarityLabel.TextColor3 = rarityColor(guardianId)
			rarityLabel.Position = UDim2.new(0, 2, 0, 84)
			rarityLabel.Size = UDim2.new(1, -4, 0, 16)
			local check = label(card, "IN TEAM", 12)
			check.Name = "InTeam"
			check.TextColor3 = Color3.fromRGB(140, 255, 170)
			check.Position = UDim2.fromOffset(4, 2)
			check.Size = UDim2.new(1, -8, 0, 16)
			check.TextXAlignment = Enum.TextXAlignment.Left
			check.Visible = false
			local levelLabel = label(card, "Lv 1", 12)
			levelLabel.Name = "Level"
			levelLabel.AnchorPoint = Vector2.new(1, 0)
			levelLabel.Position = UDim2.new(1, -4, 0, 2)
			levelLabel.Size = UDim2.fromOffset(40, 16)
			levelLabel.TextXAlignment = Enum.TextXAlignment.Right
			levelLabel.Visible = false
			local locked = label(card, "In kisten", 13)
			locked.Name = "Locked"
			locked.TextColor3 = MUTED_COLOR
			locked.Position = UDim2.fromOffset(4, 26)
			locked.Size = UDim2.new(1, -8, 0, 18)
			locked.Visible = false
			card.Activated:Connect(function()
				toggle(guardianId)
			end)
			cards[guardianId] = card
		end
	end

	detailLabel = label(panel, "", 15, Enum.Font.Gotham)
	detailLabel.Position = UDim2.fromOffset(20, 400)
	detailLabel.Size = UDim2.new(1, -290, 0, 64)

	-- Level, XP en de knop "Level up" (rechtsonder, alleen voor een Guardian die je hebt).
	levelBox = Instance.new("Frame")
	levelBox.Name = "LevelBox"
	levelBox.BackgroundTransparency = 1
	levelBox.AnchorPoint = Vector2.new(1, 0)
	levelBox.Position = UDim2.new(1, -20, 0, 398)
	levelBox.Size = UDim2.fromOffset(250, 64)
	levelBox.Visible = false
	levelBox.Parent = panel
	levelTitle = label(levelBox, "", 14)
	levelTitle.Name = "LevelTitle"
	levelTitle.Size = UDim2.new(1, 0, 0, 18)
	levelTitle.TextXAlignment = Enum.TextXAlignment.Left
	xpBar = UITheme.Bar(levelBox, GOOD_COLOR, 250, 16)
	xpBar.Frame.Name = "XPBar"
	xpBar.Frame.Position = UDim2.fromOffset(0, 20)
	xpBar.Label.TextXAlignment = Enum.TextXAlignment.Center
	levelButton = UITheme.Button(levelBox, "Level up", UITheme.ButtonColors.Gold, 15)
	levelButton.Name = "LevelUp"
	levelButton.Position = UDim2.fromOffset(0, 38)
	levelButton.Size = UDim2.new(1, 0, 0, 26)
	levelButton.Activated:Connect(levelUp)
	detailLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailLabel.TextYAlignment = Enum.TextYAlignment.Top

	messageLabel = label(panel, "", 15, UITheme.Fonts.Body)
	messageLabel.Position = UDim2.fromOffset(20, 462)
	messageLabel.Size = UDim2.new(1, -40, 0, 22)

	saveButton = button(panel, "Opslaan", SAVE_COLOR)
	saveButton.Position = UDim2.new(0.5, -170, 1, -52)
	saveButton.Size = UDim2.fromOffset(160, 42)
	saveButton.Activated:Connect(save)

	local closeButton = button(panel, "Sluiten", CLOSE_COLOR)
	closeButton.Position = UDim2.new(0.5, 10, 1, -52)
	closeButton.Size = UDim2.fromOffset(160, 42)
	closeButton.Activated:Connect(LoadoutController.Close)
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

function LoadoutController.Init()
	templatesFolder = ReplicatedStorage:WaitForChild("GuardianTemplates", 10)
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
