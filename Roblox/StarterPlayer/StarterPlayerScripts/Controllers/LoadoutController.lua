--[[
	LoadoutController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > LoadoutController (ModuleScript)

	Het scherm "Jouw Guardians" (inventaris en team). Openen: de knop "Team" linksboven
	(alleen in de lobby), E bij de Teamzuil, of E bij de Upgrade-schrijn (OpenAtLevel: dan
	staat meteen een Guardian klaar die een level omhoog kan).

	Indeling (paneel van 920 x 580, wordt op een klein scherm samen kleiner):
	- Kop: titel, teller "Guardians 8 / 14" (in bezit / totaal) en een rode sluitknop.
	- Werkbalk: zoekvak (op naam), knop "Sorteer" (Rarity, Level, Schade, Range, Prijs, Naam),
	  knop "Toon: alles / in bezit", en een rij rarity-filters (Alle, Common ... Mythic).
	- Raster met kaarten: 3D-model, naam, rarity (kleur van kaart en rand), "Lv 3" en "TEAM".
	  Klik op een kaart = kiezen: rechts verschijnt alle informatie.
	- Rechts: groot 3D-model, rarity, rol, stats (met de bonus van zijn level), uitleg,
	  level en XP met "Level up", en de knop "In team" / "Uit team".
	- Onderaan: je team (5 plekken). Klik op een plek om die Guardian eruit te halen.

	Het team wordt meteen opgeslagen (Remotes > ProfileRequest "SetLoadout"), kort na je
	laatste klik. De server controleert alles: of je de Guardian hebt, of je in de lobby bent,
	het maximum van 5 en dubbelen. Weigert de server, dan zie je weer je opgeslagen team.
	Levels: Remotes > ProfileRequest "LevelUp" (GDD hoofdstuk 7).
	Dubbele Guardians uit een kist worden Coins (GDD hoofdstuk 6): je hebt iedere Guardian één keer.

	Er is steeds maar één scherm tegelijk open: dat regelt het lokale speler-attribuut
	OpenPanel ("Loadout" of "Shop"). Alleen op de client, de server ziet het niet.

	Opmaak via UITheme (StarterPlayerScripts > UI).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local GuardianModels = require(ModulesFolder:WaitForChild("GuardianModels"))
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))
local ProfileController = require(script.Parent:WaitForChild("ProfileController"))
local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

local player = Players.LocalPlayer

local PANEL_NAME = "Loadout"
local PANEL_WIDTH = 920
local PANEL_HEIGHT = 580
local LEFT_X = 24
local LEFT_WIDTH = 556
local DETAILS_X = 596
local DETAILS_WIDTH = 300
local SAVE_DELAY = 0.45 -- seconden na je laatste klik wordt het team opgeslagen

local Colors = UITheme.Colors
local TEXT_COLOR = Colors.Text
local MUTED_COLOR = Colors.Muted
local GOOD_COLOR = Colors.Good
local BAD_COLOR = Colors.Bad
local LOCKED_COLOR = Color3.fromRGB(36, 33, 48)
local TEAM_COLOR = Color3.fromRGB(70, 205, 105)
local SELECTED_COLOR = Color3.fromRGB(255, 255, 255)

-- Sorteren: de knop wisselt in deze volgorde.
local SORT_MODES = { "Rarity", "Level", "Schade", "Range", "Prijs", "Naam" }

local LoadoutController = {}

-- Onderdelen van het scherm
local panel: Frame
local panelScale: UIScale
local teamButton: TextButton
local capacityLabel: TextLabel
local searchBox: TextBox
local sortButton: TextButton
local ownedButton: TextButton
local filterButtons: { [string]: TextButton } = {}
local cardsFrame: ScrollingFrame
local emptyLabel: TextLabel
local teamLabel: TextLabel
local slotsFrame: Frame
local messageLabel: TextLabel
local details: Frame
local detailsStroke: UIStroke
local detailsView: Frame
local detailsName: TextLabel
local detailsRarity: TextLabel
local detailsStats: TextLabel
local detailsText: TextLabel
local levelBox: Frame
local levelTitle: TextLabel
local xpBar
local levelButton: TextButton
local equipButton: TextButton

-- Toestand
local cards: { [string]: TextButton } = {}
local templatesFolder: Instance? = nil
local draft: { string } = {}
local selectedId: string? = nil
local searchText = ""
local rarityFilter = "Alle"
local ownedOnly = false
local sortIndex = 1
local levelingUp = false
local saving = false
local saveToken = 0

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

local function title(parent: Instance, text: string, size: number): TextLabel
	return UITheme.Title(parent, text, size, TEXT_COLOR)
end

local function body(parent: Instance, text: string, size: number): TextLabel
	return UITheme.Text(parent, text, size, TEXT_COLOR, UITheme.Fonts.Body)
end

local function rarityOf(guardianId: string)
	local config = GuardianConfig.Guardians[guardianId]
	return config and GuardianConfig.Rarities[config.Rarity]
end

local function rarityColor(guardianId: string): Color3
	local rarity = rarityOf(guardianId)
	return if rarity then rarity.Color else MUTED_COLOR
end

-- Plaats van de rarity in de lijst (Common = 1, Mythic = 6).
local function rarityRank(guardianId: string): number
	local config = GuardianConfig.Guardians[guardianId]
	return config and table.find(GuardianConfig.RarityOrder, config.Rarity) or 0
end

local function modelView(parent: Instance, guardianId: string): ViewportFrame
	-- Echt model, of een placeholder zolang het model er nog niet is (GuardianModels).
	return UITheme.ModelView(parent, GuardianModels.GetTemplate(guardianId))
end

local function showMessage(text: string, color: Color3?)
	messageLabel.Text = text
	messageLabel.TextColor3 = color or MUTED_COLOR
end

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

-- Stats zoals in het potje (upgrade 0), met de bonus van het blijvende level.
local function statsOf(guardianId: string)
	local level = levelInfo(guardianId)
	return GuardianConfig.GetStats(guardianId, 0, nil, ProfileConfig.GetLevelMultiplier(level))
end

-- Schade per seconde, om op te sorteren (voor Farm en Support: 0).
local function damagePerSecond(guardianId: string): number
	local stats = statsOf(guardianId)
	if not stats or stats.Kind == "Farm" or stats.Kind == "Support" or stats.AttackInterval <= 0 then
		return 0
	end
	return stats.Damage * math.max(stats.Targets, 1) / stats.AttackInterval
end

local function formatNumber(value: number): string
	if value == math.floor(value) then
		return tostring(value)
	end
	return string.format("%.1f", value)
end

-- De regels met stats in het infopaneel.
local function statLines(guardianId: string): string
	local config = GuardianConfig.Guardians[guardianId]
	local stats = statsOf(guardianId)
	if not config or not stats then
		return ""
	end
	local lines = {}
	local function add(name: string, value: string)
		table.insert(lines, string.format("<font color=\"#AFAAC8\">%s</font>  %s", name, value))
	end
	if stats.Kind == "Farm" then
		add("Oogst", string.format("%d Essence per wave", stats.Income))
	elseif stats.Kind == "Support" then
		add("Buff", string.format("+%d%% schade voor Guardians", math.floor(stats.BuffDamage * 100 + 0.5)))
		add("Range", formatNumber(stats.Range) .. " studs")
	else
		if stats.AOEType == "Persistent" then
			-- Geen inslag: de schade zit in het blijvende gebied.
			add("Schade", formatNumber(stats.LavaDps) .. " per seconde in de plas")
		else
			add("Schade", formatNumber(stats.Damage))
		end
		add("Aanval elke", formatNumber(stats.AttackInterval) .. " s")
		add("Range", formatNumber(stats.Range) .. " studs")
		if stats.Targets > 1 then
			add("Doelen", tostring(stats.Targets))
		end
		local area = GuardianConfig.DescribeAOE(stats)
		if area then
			add("Gebied", area)
		end
		if stats.SlowPercent > 0 then
			add("Vertraagt", string.format("%d%%", stats.SlowPercent))
		end
		if stats.CritChance > 0 then
			add("Crit", string.format("%d%% kans, ×%s", math.floor(stats.CritChance * 100 + 0.5), formatNumber(stats.CritMultiplier)))
		end
		if stats.BossDamageMultiplier ~= 1 then
			add("Tegen bosses", string.format("×%s schade", formatNumber(stats.BossDamageMultiplier)))
		end
	end
	add("Prijs", string.format("%d Essence · max %d", config.Cost, GuardianConfig.GetMaxOnField(guardianId)))
	return table.concat(lines, "\n")
end

--------------------------------------------------------------------------------
-- Opslaan (meteen, kort na de laatste klik)
--------------------------------------------------------------------------------

local refresh -- vooruit gedeclareerd

local function saveNow()
	local profile = ProfileController.Get()
	if not profile or #draft == 0 or sameList(draft, profile.Loadout) then
		return
	end
	if saving then
		-- Er loopt al een verzoek: daarna nog een keer.
		saveToken += 1
		local myToken = saveToken
		task.delay(SAVE_DELAY, function()
			if myToken == saveToken then
				saveNow()
			end
		end)
		return
	end
	saving = true
	local sent = table.clone(draft)
	local success, message = ProfileController.Request("SetLoadout", sent)
	saving = false
	if success then
		if sameList(draft, sent) then
			showMessage("Team opgeslagen.", GOOD_COLOR)
		end
	else
		-- Geweigerd: terug naar wat de server heeft.
		local latest = ProfileController.Get()
		draft = table.clone(if latest then latest.Loadout else sent)
		showMessage(tostring(message or "Opslaan lukte niet."), BAD_COLOR)
	end
	if panel.Visible then
		refresh()
	end
end

local function scheduleSave()
	saveToken += 1
	local myToken = saveToken
	task.delay(SAVE_DELAY, function()
		if myToken == saveToken then
			saveNow()
		end
	end)
end

--------------------------------------------------------------------------------
-- Team aanpassen
--------------------------------------------------------------------------------

local function addToTeam(guardianId: string)
	if not ProfileController.Owns(guardianId) then
		showMessage("Die Guardian heb je nog niet. Je vindt hem in kisten.", BAD_COLOR)
		return
	end
	if table.find(draft, guardianId) then
		return
	end
	if #draft >= ProfileConfig.LoadoutSize then
		showMessage(string.format("Je team is vol (%d). Haal er eerst een uit.", ProfileConfig.LoadoutSize), BAD_COLOR)
		return
	end
	table.insert(draft, guardianId)
	showMessage("")
	local card = cards[guardianId]
	if card then
		UITheme.Bounce(card, 0.12)
	end
	scheduleSave()
	refresh()
end

local function removeFromTeam(guardianId: string)
	local index = table.find(draft, guardianId)
	if not index then
		return
	end
	if #draft <= 1 then
		showMessage("Je team heeft minstens één Guardian nodig.", BAD_COLOR)
		return
	end
	table.remove(draft, index)
	showMessage("")
	scheduleSave()
	refresh()
end

local function toggleTeam(guardianId: string)
	if table.find(draft, guardianId) then
		removeFromTeam(guardianId)
	else
		addToTeam(guardianId)
	end
end

--------------------------------------------------------------------------------
-- Infopaneel rechts
--------------------------------------------------------------------------------

local function refreshLevelBox(guardianId: string)
	if not ProfileController.Owns(guardianId) then
		levelBox.Visible = false
		return
	end
	levelBox.Visible = true
	local level, xp = levelInfo(guardianId)
	local maxLevel = ProfileConfig.Levels.MaxLevel
	local bonus = math.floor((ProfileConfig.GetLevelMultiplier(level) - 1) * 1000 + 0.5) / 10
	levelTitle.Text = string.format("Level %d / %d  ·  +%s%% schade", level, maxLevel, tostring(bonus))
	if level >= maxLevel then
		xpBar.Set(1, "Maximum", Colors.Gold)
		levelButton.Text = "Awakening komt later"
		levelButton.BackgroundColor3 = UITheme.ButtonColors.Gray
		return
	end
	local needed = ProfileConfig.GetXPToNext(level)
	xpBar.Set(math.clamp(xp / needed, 0, 1), string.format("%d / %d XP", xp, needed), GOOD_COLOR)
	if xp >= needed then
		levelButton.Text = string.format("Level up  ·  %d Coins", ProfileConfig.GetLevelCost(level + 1))
		levelButton.BackgroundColor3 = UITheme.ButtonColors.Gold
	else
		levelButton.Text = string.format("Nog %d XP nodig", needed - xp)
		levelButton.BackgroundColor3 = UITheme.ButtonColors.Gray
	end
end

local function refreshDetails()
	local guardianId = selectedId
	local config = guardianId and GuardianConfig.Guardians[guardianId]
	if not guardianId or not config then
		details.Visible = false
		return
	end
	details.Visible = true
	local rarity = rarityOf(guardianId)
	local color = rarityColor(guardianId)
	local owned = ProfileController.Owns(guardianId)
	detailsStroke.Color = color
	detailsName.Text = config.DisplayName
	local elementNames = {}
	for _, element in ipairs(GuardianConfig.GetElements(guardianId)) do
		table.insert(elementNames, element.DisplayName)
	end
	local elementText = if #elementNames > 0 then "  ·  " .. table.concat(elementNames, "/") else ""
	detailsRarity.Text = string.format("%s  ·  %s%s", string.upper(rarity and rarity.DisplayName or "?"), config.Role or "", elementText)
	detailsRarity.TextColor3 = color
	detailsStats.Text = statLines(guardianId)
	detailsText.Text = (config.Description or "") .. (if owned then "" else "\nNog niet in bezit: te vinden in kisten.")
	refreshLevelBox(guardianId)

	if not owned then
		equipButton.Text = "Niet in bezit"
		equipButton.BackgroundColor3 = UITheme.ButtonColors.Gray
	elseif table.find(draft, guardianId) then
		equipButton.Text = "Uit team"
		equipButton.BackgroundColor3 = UITheme.ButtonColors.Red
	elseif #draft >= ProfileConfig.LoadoutSize then
		equipButton.Text = "Team is vol"
		equipButton.BackgroundColor3 = UITheme.ButtonColors.Gray
	else
		equipButton.Text = "In team"
		equipButton.BackgroundColor3 = UITheme.ButtonColors.Green
	end
end

local function selectGuardian(guardianId: string)
	if selectedId ~= guardianId then
		selectedId = guardianId
		-- Nieuw groot model.
		for _, child in ipairs(detailsView:GetChildren()) do
			if child:IsA("ViewportFrame") then
				child:Destroy()
			end
		end
		local view = modelView(detailsView, guardianId)
		view.Size = UDim2.fromScale(1, 1)
		UITheme.Bounce(details, 0.04)
	end
	refresh()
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

--------------------------------------------------------------------------------
-- Raster: zoeken, filteren en sorteren
--------------------------------------------------------------------------------

local function sortValue(guardianId: string): number
	local mode = SORT_MODES[sortIndex]
	local config = GuardianConfig.Guardians[guardianId]
	if mode == "Rarity" then
		return rarityRank(guardianId)
	elseif mode == "Level" then
		return (levelInfo(guardianId))
	elseif mode == "Schade" then
		return damagePerSecond(guardianId)
	elseif mode == "Range" then
		local stats = statsOf(guardianId)
		return stats and stats.Range or 0
	elseif mode == "Prijs" then
		return config and config.Cost or 0
	end
	return 0 -- Naam: alleen op naam
end

local function matches(guardianId: string): boolean
	local config = GuardianConfig.Guardians[guardianId]
	if not config then
		return false
	end
	if ownedOnly and not ProfileController.Owns(guardianId) then
		return false
	end
	if rarityFilter ~= "Alle" and config.Rarity ~= rarityFilter then
		return false
	end
	if searchText ~= "" then
		local name = string.lower(config.DisplayName)
		if not string.find(name, searchText, 1, true) then
			return false
		end
	end
	return true
end

-- Zet de kaarten in de goede volgorde en verbergt wat niet past bij zoeken en filters.
local function arrangeCards()
	local list = {}
	for _, guardianId in ipairs(GuardianConfig.ButtonOrder) do
		if cards[guardianId] then
			table.insert(list, guardianId)
		end
	end
	local byName = SORT_MODES[sortIndex] == "Naam"
	local values = {}
	for _, guardianId in ipairs(list) do
		values[guardianId] = sortValue(guardianId)
	end
	table.sort(list, function(a, b)
		-- Eerst wat je hebt, dan wat je nog niet hebt.
		local ownedA, ownedB = ProfileController.Owns(a), ProfileController.Owns(b)
		if ownedA ~= ownedB then
			return ownedA
		end
		if not byName and values[a] ~= values[b] then
			return values[a] > values[b]
		end
		local nameA = GuardianConfig.Guardians[a].DisplayName
		local nameB = GuardianConfig.Guardians[b].DisplayName
		return nameA < nameB
	end)
	local shown = 0
	for order, guardianId in ipairs(list) do
		local card = cards[guardianId]
		card.LayoutOrder = order
		card.Visible = matches(guardianId)
		if card.Visible then
			shown += 1
		end
	end
	emptyLabel.Visible = shown == 0
	sortButton.Text = "Sorteer: " .. SORT_MODES[sortIndex]
	ownedButton.Text = if ownedOnly then "Toon: in bezit" else "Toon: alles"
	ownedButton.BackgroundColor3 = if ownedOnly then UITheme.ButtonColors.Purple else UITheme.ButtonColors.Dark
	for key, filterButton in pairs(filterButtons) do
		local active = key == rarityFilter
		local rarity = GuardianConfig.Rarities[key]
		local color = if rarity then rarity.Color else Colors.Gold
		filterButton.BackgroundColor3 = if active then UITheme.Darken(color, 0.15) else UITheme.ButtonColors.Dark
		filterButton.TextColor3 = if active then TEXT_COLOR else UITheme.Lighten(color, 0.1)
	end
end

local function refreshCards()
	for guardianId, card in pairs(cards) do
		local owned = ProfileController.Owns(guardianId)
		local inTeam = table.find(draft, guardianId) ~= nil
		local color = rarityColor(guardianId)
		card.BackgroundColor3 = if owned then UITheme.Darken(color, 0.45) else LOCKED_COLOR
		local cardStroke = card:FindFirstChild("Border") :: UIStroke?
		if cardStroke then
			local selected = guardianId == selectedId
			cardStroke.Color = if selected then SELECTED_COLOR else color
			cardStroke.Thickness = if selected then 4 else 2.5
		end
		local view = card:FindFirstChild("ModelView") :: ViewportFrame?
		if view then
			view.ImageColor3 = if owned then Color3.new(1, 1, 1) else Color3.fromRGB(40, 40, 50)
		end
		local team = card:FindFirstChild("InTeam") :: Frame?
		if team then
			team.Visible = inTeam
		end
		local locked = card:FindFirstChild("Locked") :: TextLabel?
		if locked then
			locked.Visible = not owned
		end
		local levelLabel = card:FindFirstChild("Level") :: TextLabel?
		if levelLabel then
			levelLabel.Visible = owned
			levelLabel.Text = string.format("Lv %d", (levelInfo(guardianId)))
			levelLabel.TextColor3 = if canLevelUp(guardianId) then Colors.Gold else TEXT_COLOR
		end
	end
end

local function refreshTeam()
	for _, child in ipairs(slotsFrame:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for slot = 1, ProfileConfig.LoadoutSize do
		local guardianId = draft[slot]
		local config = guardianId and GuardianConfig.Guardians[guardianId]
		local slotButton = UITheme.Button(slotsFrame, "", if config then UITheme.Darken(rarityColor(guardianId), 0.45) else LOCKED_COLOR, 14)
		slotButton.Name = "Slot" .. slot
		slotButton.LayoutOrder = slot
		slotButton.Size = UDim2.fromOffset(80, 80)
		if config then
			local slotStroke = slotButton:FindFirstChildOfClass("UIStroke")
			if slotStroke then
				slotStroke.Color = rarityColor(guardianId)
			end
			local view = modelView(slotButton, guardianId)
			view.Position = UDim2.fromOffset(3, 2)
			view.Size = UDim2.new(1, -6, 0, 58)
			local name = title(slotButton, config.DisplayName, 12)
			name.Position = UDim2.new(0, 2, 1, -20)
			name.Size = UDim2.new(1, -4, 0, 16)
			name.TextScaled = true
			name.TextWrapped = false
			slotButton.Activated:Connect(function()
				removeFromTeam(guardianId)
			end)
		else
			slotButton.Text = "leeg"
			slotButton.TextColor3 = MUTED_COLOR
		end
	end
	teamLabel.Text = string.format("Team  %d / %d   ·   klik op een plek om hem eruit te halen", #draft, ProfileConfig.LoadoutSize)
end

function refresh()
	local ownedCount, total = 0, 0
	for guardianId in pairs(cards) do
		total += 1
		if ProfileController.Owns(guardianId) then
			ownedCount += 1
		end
	end
	capacityLabel.Text = string.format("Guardians %d / %d", ownedCount, total)
	refreshCards()
	arrangeCards()
	refreshTeam()
	refreshDetails()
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
	showMessage(if profile then "Klik op een Guardian voor zijn informatie." else "Je gegevens worden nog geladen...")
	player:SetAttribute("OpenPanel", PANEL_NAME)
	local wasVisible = panel.Visible
	panel.Visible = true
	if not wasVisible then
		UITheme.Pop(panel, panelScale.Scale)
	end
	-- Begin met de eerste Guardian uit je team.
	local first = draft[1] or GuardianConfig.ButtonOrder[1]
	selectedId = nil
	if first then
		selectGuardian(first)
	else
		refresh()
	end
end

-- Openen vanaf de Upgrade-schrijn: kies meteen een Guardian die een level omhoog kan
-- (eerst uit je team) en laat het level-vak opvallen. Zelfde level-up als altijd.
function LoadoutController.OpenAtLevel()
	LoadoutController.Open()
	if not panel.Visible then
		return
	end
	local target = nil
	for _, guardianId in ipairs(draft) do
		if canLevelUp(guardianId) then
			target = guardianId
			break
		end
	end
	if not target then
		for _, guardianId in ipairs(GuardianConfig.ButtonOrder) do
			if canLevelUp(guardianId) then
				target = guardianId
				break
			end
		end
	end
	if target then
		selectGuardian(target)
		showMessage("Upgrade-schrijn: klik op \"Level up\" om deze Guardian sterker te maken.", Colors.Gold)
	else
		showMessage("Upgrade-schrijn: nog geen Guardian met een volle XP-balk. Speel een potje voor XP.", MUTED_COLOR)
	end
	UITheme.Bounce(levelBox, 0.12)
end

function LoadoutController.Close()
	panel.Visible = false
	if player:GetAttribute("OpenPanel") == PANEL_NAME then
		player:SetAttribute("OpenPanel", nil)
	end
	-- Nog niet opgeslagen? Dan nu.
	task.spawn(saveNow)
end

--------------------------------------------------------------------------------
-- Scherm opbouwen
--------------------------------------------------------------------------------

local function buildCard(guardianId: string)
	local config = GuardianConfig.Guardians[guardianId]
	local rarity = rarityOf(guardianId)
	local color = rarityColor(guardianId)
	local card = UITheme.Button(cardsFrame, "", UITheme.Darken(color, 0.45), 14)
	card.Name = guardianId
	local cardStroke = card:FindFirstChildOfClass("UIStroke")
	if cardStroke then
		cardStroke.Name = "Border"
		cardStroke.Color = color
	end

	-- Een zachte gloed in de rarity-kleur achter het model.
	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.new(0.5, 0, 0, 44)
	glow.Size = UDim2.fromOffset(74, 74)
	glow.BackgroundColor3 = color
	glow.BackgroundTransparency = 0.55
	glow.BorderSizePixel = 0
	glow.Parent = card
	UITheme.Corner(glow, 37)

	local view = modelView(card, guardianId)
	view.Position = UDim2.fromOffset(4, 6)
	view.Size = UDim2.new(1, -8, 0, 76)

	local name = title(card, config.DisplayName, 14)
	name.Name = "DisplayName"
	name.Position = UDim2.new(0, 3, 0, 84)
	name.Size = UDim2.new(1, -6, 0, 18)
	name.TextScaled = true
	name.TextWrapped = false

	local rarityLabel = title(card, rarity and string.upper(rarity.DisplayName) or "", 11)
	rarityLabel.Name = "Rarity"
	rarityLabel.TextColor3 = UITheme.Lighten(color, 0.15)
	rarityLabel.Position = UDim2.new(0, 2, 0, 103)
	rarityLabel.Size = UDim2.new(1, -4, 0, 14)

	local levelLabel = title(card, "Lv 1", 13)
	levelLabel.Name = "Level"
	levelLabel.AnchorPoint = Vector2.new(1, 0)
	levelLabel.Position = UDim2.new(1, -6, 0, 4)
	levelLabel.Size = UDim2.fromOffset(40, 16)
	levelLabel.TextXAlignment = Enum.TextXAlignment.Right
	levelLabel.Visible = false

	local team = Instance.new("Frame")
	team.Name = "InTeam"
	team.Position = UDim2.fromOffset(5, 5)
	team.Size = UDim2.fromOffset(42, 16)
	team.BackgroundColor3 = TEAM_COLOR
	team.BorderSizePixel = 0
	team.Visible = false
	team.Parent = card
	UITheme.Corner(team, 8)
	UITheme.Stroke(team, Colors.Outline, 1.5)
	local teamText = title(team, "TEAM", 11)
	teamText.Size = UDim2.fromScale(1, 1)

	local locked = title(card, "In kisten", 13)
	locked.Name = "Locked"
	locked.TextColor3 = MUTED_COLOR
	locked.Position = UDim2.fromOffset(4, 34)
	locked.Size = UDim2.new(1, -8, 0, 18)
	locked.Visible = false

	card.Activated:Connect(function()
		selectGuardian(guardianId)
	end)
	cards[guardianId] = card
end

local function buildToolbar()
	searchBox = Instance.new("TextBox")
	searchBox.Name = "Search"
	searchBox.Position = UDim2.fromOffset(LEFT_X, 62)
	searchBox.Size = UDim2.fromOffset(250, 36)
	searchBox.BackgroundColor3 = Colors.PanelInner
	searchBox.BorderSizePixel = 0
	searchBox.ClearTextOnFocus = false
	searchBox.PlaceholderText = "Zoek een Guardian..."
	searchBox.PlaceholderColor3 = MUTED_COLOR
	searchBox.Text = ""
	searchBox.TextColor3 = TEXT_COLOR
	searchBox.Font = UITheme.Fonts.Body
	searchBox.TextSize = 16
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.Parent = panel
	UITheme.Corner(searchBox, 10)
	UITheme.Stroke(searchBox, Colors.Outline, 2)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = searchBox
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		-- Maximaal 30 tekens; zoeken zonder hoofdletters.
		if #searchBox.Text > 30 then
			searchBox.Text = string.sub(searchBox.Text, 1, 30)
			return
		end
		searchText = string.lower(searchBox.Text)
		arrangeCards()
	end)

	sortButton = UITheme.Button(panel, "Sorteer: Rarity", "Dark", 15)
	sortButton.Name = "Sort"
	sortButton.Position = UDim2.fromOffset(LEFT_X + 258, 62)
	sortButton.Size = UDim2.fromOffset(160, 36)
	sortButton.Activated:Connect(function()
		sortIndex = sortIndex % #SORT_MODES + 1
		arrangeCards()
	end)

	ownedButton = UITheme.Button(panel, "Toon: alles", "Dark", 15)
	ownedButton.Name = "OwnedOnly"
	ownedButton.Position = UDim2.fromOffset(LEFT_X + 426, 62)
	ownedButton.Size = UDim2.fromOffset(130, 36)
	ownedButton.Activated:Connect(function()
		ownedOnly = not ownedOnly
		arrangeCards()
	end)

	local filters = Instance.new("Frame")
	filters.Name = "Filters"
	filters.BackgroundTransparency = 1
	filters.Position = UDim2.fromOffset(LEFT_X, 106)
	filters.Size = UDim2.fromOffset(LEFT_WIDTH, 30)
	filters.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = filters
	-- Alleen rarities waar Guardians van bestaan (er zijn er 9; zo blijven de knoppen leesbaar).
	local keys = { "Alle" }
	for _, key in ipairs(GuardianConfig.GetRaritiesInUse()) do
		table.insert(keys, key)
	end
	local width = math.floor((LEFT_WIDTH - 6 * (#keys - 1)) / #keys)
	for order, key in ipairs(keys) do
		local rarity = GuardianConfig.Rarities[key]
		local filterButton = UITheme.Button(filters, if rarity then rarity.DisplayName else "Alle", "Dark", 13)
		filterButton.Name = key
		filterButton.LayoutOrder = order
		filterButton.Size = UDim2.fromOffset(width, 30)
		filterButton.Activated:Connect(function()
			rarityFilter = key
			arrangeCards()
		end)
		filterButtons[key] = filterButton
	end
end

local function buildDetails()
	details = Instance.new("Frame")
	details.Name = "Details"
	details.Position = UDim2.fromOffset(DETAILS_X, 62)
	details.Size = UDim2.fromOffset(DETAILS_WIDTH, PANEL_HEIGHT - 62 - 18)
	details.Parent = panel
	UITheme.StyleInner(details, Colors.Gold)
	detailsStroke = details:FindFirstChildOfClass("UIStroke") :: UIStroke
	detailsStroke.Thickness = 3

	detailsView = Instance.new("Frame")
	detailsView.Name = "View"
	detailsView.BackgroundTransparency = 1
	detailsView.Position = UDim2.fromOffset(10, 8)
	detailsView.Size = UDim2.new(1, -20, 0, 160)
	detailsView.Parent = details

	detailsName = title(details, "", 26)
	detailsName.Name = "GuardianName"
	detailsName.Position = UDim2.fromOffset(10, 168)
	detailsName.Size = UDim2.new(1, -20, 0, 30)
	detailsName.TextScaled = true
	detailsName.TextWrapped = false

	detailsRarity = title(details, "", 14)
	detailsRarity.Name = "RarityRole"
	detailsRarity.Position = UDim2.fromOffset(10, 198)
	detailsRarity.Size = UDim2.new(1, -20, 0, 18)

	detailsStats = body(details, "", 15)
	detailsStats.Name = "Stats"
	detailsStats.RichText = true
	detailsStats.Position = UDim2.fromOffset(16, 222)
	detailsStats.Size = UDim2.new(1, -32, 0, 104)
	detailsStats.TextXAlignment = Enum.TextXAlignment.Left
	detailsStats.TextYAlignment = Enum.TextYAlignment.Top
	detailsStats.LineHeight = 1.05
	-- Past het niet (lange gebiedsinfo), dan wordt de tekst kleiner in plaats van over de uitleg heen.
	detailsStats.TextScaled = true
	detailsStats.TextWrapped = true
	local statsSize = Instance.new("UITextSizeConstraint")
	statsSize.MaxTextSize = 15
	statsSize.MinTextSize = 10
	statsSize.Parent = detailsStats

	detailsText = body(details, "", 13)
	detailsText.Name = "Description"
	detailsText.TextColor3 = MUTED_COLOR
	detailsText.Position = UDim2.fromOffset(16, 328)
	detailsText.Size = UDim2.new(1, -32, 0, 42)
	detailsText.TextXAlignment = Enum.TextXAlignment.Left
	detailsText.TextYAlignment = Enum.TextYAlignment.Top

	-- Level, XP en de knop "Level up" (alleen voor een Guardian die je hebt).
	levelBox = Instance.new("Frame")
	levelBox.Name = "LevelBox"
	levelBox.BackgroundTransparency = 1
	levelBox.Position = UDim2.fromOffset(16, 374)
	levelBox.Size = UDim2.new(1, -32, 0, 66)
	levelBox.Visible = false
	levelBox.Parent = details
	levelTitle = title(levelBox, "", 14)
	levelTitle.Name = "LevelTitle"
	levelTitle.Size = UDim2.new(1, 0, 0, 18)
	levelTitle.TextXAlignment = Enum.TextXAlignment.Left
	xpBar = UITheme.Bar(levelBox, GOOD_COLOR, DETAILS_WIDTH - 32, 16)
	xpBar.Frame.Name = "XPBar"
	xpBar.Frame.Position = UDim2.fromOffset(0, 20)
	xpBar.Label.TextXAlignment = Enum.TextXAlignment.Center
	levelButton = UITheme.Button(levelBox, "Level up", "Gold", 15)
	levelButton.Name = "LevelUp"
	levelButton.Position = UDim2.fromOffset(0, 40)
	levelButton.Size = UDim2.new(1, 0, 0, 26)
	levelButton.Activated:Connect(levelUp)

	equipButton = UITheme.Button(details, "In team", "Green", 20)
	equipButton.Name = "Equip"
	equipButton.Position = UDim2.new(0, 16, 1, -48)
	equipButton.Size = UDim2.new(1, -32, 0, 38)
	equipButton.Activated:Connect(function()
		if selectedId then
			toggleTeam(selectedId)
		end
	end)
end

local function buildGui()
	local screenGui = Instance.new("ScreenGui")
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Name = "Loadout"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 5
	screenGui.Parent = player:WaitForChild("PlayerGui")

	teamButton = UITheme.Button(screenGui, "Team", "Green", 22)
	teamButton.Name = "TeamButton"
	teamButton.Position = UDim2.fromOffset(16, 12)
	teamButton.Size = UDim2.fromOffset(120, 46)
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
	UITheme.StylePanel(panel, Colors.Gold)
	panelScale = UITheme.GetScale(panel)
	-- Kleiner scherm: het hele paneel wordt kleiner, zodat alles past.
	local function fitScreen()
		local camera = workspace.CurrentCamera
		if camera then
			local viewport = camera.ViewportSize
			-- Bovenin houdt Roblox ruimte vrij voor zijn eigen knoppen (ongeveer 58 pixels).
			panelScale.Scale = math.clamp(math.min((viewport.X - 20) / PANEL_WIDTH, (viewport.Y - 78) / PANEL_HEIGHT), 0.35, 1)
		end
	end
	fitScreen()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
	end

	-- Kop
	local heading = title(panel, "Jouw Guardians", 32)
	heading.Name = "Heading"
	heading.TextColor3 = Colors.Gold
	heading.Position = UDim2.fromOffset(LEFT_X, 12)
	heading.Size = UDim2.fromOffset(280, 40)
	heading.TextXAlignment = Enum.TextXAlignment.Left

	local capacity, capacityValue = UITheme.Pill(panel, Colors.Essence, 200, 34)
	capacity.Name = "Capacity"
	capacity.Position = UDim2.fromOffset(LEFT_X + 300, 15)
	capacityLabel = capacityValue
	capacityLabel.TextSize = 17

	local closeButton = UITheme.Button(panel, "X", "Red", 24)
	closeButton.Name = "Close"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -14, 0, 12)
	closeButton.Size = UDim2.fromOffset(42, 42)
	closeButton.Activated:Connect(LoadoutController.Close)

	buildToolbar()

	-- Raster met kaarten
	cardsFrame = Instance.new("ScrollingFrame")
	cardsFrame.Name = "Cards"
	cardsFrame.BackgroundColor3 = Color3.new(0, 0, 0)
	cardsFrame.BackgroundTransparency = 0.82
	cardsFrame.BorderSizePixel = 0
	cardsFrame.Position = UDim2.fromOffset(LEFT_X, 144)
	cardsFrame.Size = UDim2.fromOffset(LEFT_WIDTH, 284)
	cardsFrame.ScrollBarImageColor3 = Colors.Gold
	cardsFrame.ScrollBarThickness = 6
	cardsFrame.ScrollingDirection = Enum.ScrollingDirection.Y
	cardsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	cardsFrame.CanvasSize = UDim2.new()
	cardsFrame.Parent = panel
	UITheme.Corner(cardsFrame, 12)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(100, 122)
	grid.CellPadding = UDim2.fromOffset(9, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = cardsFrame
	-- Ruimte zodat de veer-animatie en de randen niet afgeknipt worden.
	local gridPadding = Instance.new("UIPadding")
	gridPadding.PaddingTop = UDim.new(0, 8)
	gridPadding.PaddingLeft = UDim.new(0, 8)
	gridPadding.PaddingBottom = UDim.new(0, 8)
	gridPadding.Parent = cardsFrame

	for _, guardianId in ipairs(GuardianConfig.ButtonOrder) do
		if GuardianConfig.Guardians[guardianId] then
			buildCard(guardianId)
		end
	end

	emptyLabel = title(panel, "Geen Guardians gevonden.", 18)
	emptyLabel.Name = "Empty"
	emptyLabel.TextColor3 = MUTED_COLOR
	emptyLabel.Position = UDim2.fromOffset(LEFT_X, 260)
	emptyLabel.Size = UDim2.fromOffset(LEFT_WIDTH, 30)
	emptyLabel.Visible = false

	messageLabel = body(panel, "", 14)
	messageLabel.Name = "Message"
	messageLabel.Position = UDim2.fromOffset(LEFT_X, 432)
	messageLabel.Size = UDim2.fromOffset(LEFT_WIDTH, 20)

	-- Team onderaan
	teamLabel = title(panel, "", 14)
	teamLabel.Name = "TeamLabel"
	teamLabel.Position = UDim2.fromOffset(LEFT_X, 456)
	teamLabel.Size = UDim2.fromOffset(LEFT_WIDTH, 18)
	teamLabel.TextXAlignment = Enum.TextXAlignment.Left

	slotsFrame = Instance.new("Frame")
	slotsFrame.Name = "Slots"
	slotsFrame.BackgroundTransparency = 1
	slotsFrame.Position = UDim2.fromOffset(LEFT_X, 478)
	slotsFrame.Size = UDim2.fromOffset(LEFT_WIDTH, 84)
	slotsFrame.Parent = panel
	local slotsLayout = Instance.new("UIListLayout")
	slotsLayout.FillDirection = Enum.FillDirection.Horizontal
	slotsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	slotsLayout.Padding = UDim.new(0, 12)
	slotsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotsLayout.Parent = slotsFrame

	buildDetails()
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
			LoadoutController.Close()
		end
	end)

	ProfileController.Changed:Connect(function(snapshot)
		if not panel.Visible then
			return
		end
		-- Profiel net geladen: neem het team over.
		if #draft == 0 and type(snapshot) == "table" and type(snapshot.Loadout) == "table" then
			draft = table.clone(snapshot.Loadout)
		end
		-- Nieuwe Guardian uit een kist, level-up of opgeslagen: alles bijwerken.
		refresh()
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local kiosk = prompt:GetAttribute("Kiosk")
		if kiosk == "Team" then
			LoadoutController.Open()
		elseif kiosk == "Upgrade" then
			LoadoutController.OpenAtLevel()
		end
	end)
end

return LoadoutController
