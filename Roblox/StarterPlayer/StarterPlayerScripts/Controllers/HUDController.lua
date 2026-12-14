--[[
	HUDController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > HUDController (ModuleScript)

	Toont linksboven de levens van de basis, de wave en je Essence (GDD hoofdstuk 15).
	Bovenin het midden staat een banner:
	- in de lobby: hoe je een wereld kiest (alleen de eerste seconden na aankomst);
	- op een tegel in de lobby: "Naar Verdant Isles over 3 s";
	- tijdens de voorbereiding: de aftelklok en de knop "Start nu" (Remotes > RequestEarlyStart);
	- na het potje: de uitslag en wanneer je terug naar de lobby gaat.
	Leest alleen wat de server publiceert:
	- Workspace-attributen BaseHealth, BaseMaxHealth, CurrentWave, MatchState,
	  PrepEndsAt, EarlyStartVotes, EarlyStartNeeded en ReturnToLobbyAt
	- de attributen Essence, Coins, LastReward, Location, QueueWorld en QueueEndsAt op je eigen Player
	Rechtsboven staan altijd je Coins (bewaard tussen potjes, voor kisten in de lobby).

	Tijdelijke opmaak. De echte UI komt in Fase 8; dan verhuist de ScreenGui naar StarterGui.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WaveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("WaveConfig"))

local player = Players.LocalPlayer

local STATE_TEXT = {
	Idle = "Wacht op start",
	Starting = "Het potje begint zo",
	Running = "Bezig",
	Intermission = "Pauze",
	Victory = "Gewonnen!",
	Defeat = "Verloren",
	Stopped = "Gestopt",
}

local BANNER_COLOR = Color3.fromRGB(20, 18, 30)
local START_COLOR = Color3.fromRGB(60, 170, 100)
local VOTED_COLOR = Color3.fromRGB(90, 90, 110)
local LOBBY_HINT_SECONDS = 8 -- zo lang blijft de uitleg in beeld na aankomst in de lobby

local HUDController = {}

local function makeLabel(parent: Instance, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, 26)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.5
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = parent
	return label
end

function HUDController.Init()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "HUD"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = player:WaitForChild("PlayerGui")

	local frame = Instance.new("Frame")
	frame.Name = "Stats"
	frame.Position = UDim2.fromOffset(16, 60)
	frame.Size = UDim2.fromOffset(240, 90)
	frame.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
	frame.BackgroundTransparency = 0.35
	frame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 6)
	padding.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local healthLabel = makeLabel(frame, 1)
	local waveLabel = makeLabel(frame, 2)
	local essenceLabel = makeLabel(frame, 3)
	essenceLabel.TextColor3 = Color3.fromRGB(200, 150, 255)

	local function updateHealth()
		local health = Workspace:GetAttribute("BaseHealth") or 0
		local maxHealth = Workspace:GetAttribute("BaseMaxHealth") or 0
		healthLabel.Text = string.format("Basis: %d / %d", health, maxHealth)
	end

	local function updateWave()
		local wave = Workspace:GetAttribute("CurrentWave") or 0
		local state = Workspace:GetAttribute("MatchState") or "Idle"
		local total = (WaveConfig.Match and WaveConfig.Match.TotalWaves) or 0
		waveLabel.Text = string.format("Wave %d / %d  ·  %s", wave, total, STATE_TEXT[state] or state)
	end

	local function updateEssence()
		essenceLabel.Text = string.format("Essence: %d", player:GetAttribute("Essence") or 0)
	end

	Workspace:GetAttributeChangedSignal("BaseHealth"):Connect(updateHealth)
	Workspace:GetAttributeChangedSignal("BaseMaxHealth"):Connect(updateHealth)
	Workspace:GetAttributeChangedSignal("CurrentWave"):Connect(updateWave)
	Workspace:GetAttributeChangedSignal("MatchState"):Connect(updateWave)
	player:GetAttributeChangedSignal("Essence"):Connect(updateEssence)

	updateHealth()
	updateWave()
	updateEssence()

	-- Coins rechtsboven (altijd zichtbaar).
	local coinsLabel = Instance.new("TextLabel")
	coinsLabel.Name = "Coins"
	coinsLabel.AnchorPoint = Vector2.new(1, 0)
	coinsLabel.Position = UDim2.new(1, -16, 0, 60)
	coinsLabel.Size = UDim2.fromOffset(170, 34)
	coinsLabel.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
	coinsLabel.BackgroundTransparency = 0.35
	coinsLabel.Font = Enum.Font.GothamBold
	coinsLabel.TextSize = 18
	coinsLabel.TextColor3 = Color3.fromRGB(255, 215, 90)
	coinsLabel.Parent = screenGui
	local coinsCorner = Instance.new("UICorner")
	coinsCorner.CornerRadius = UDim.new(0, 8)
	coinsCorner.Parent = coinsLabel
	local function updateCoins()
		local coins = player:GetAttribute("Coins")
		coinsLabel.Text = if type(coins) == "number" then string.format("Coins: %d", coins) else "Coins: ..."
	end
	player:GetAttributeChangedSignal("Coins"):Connect(updateCoins)
	updateCoins()

	----------------------------------------------------------------------------
	-- Banner bovenin het midden
	----------------------------------------------------------------------------

	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 60)
	banner.Size = UDim2.fromOffset(460, 0)
	banner.AutomaticSize = Enum.AutomaticSize.Y
	banner.BackgroundColor3 = BANNER_COLOR
	banner.BackgroundTransparency = 0.35
	banner.Visible = false
	banner.Parent = screenGui

	local bannerCorner = Instance.new("UICorner")
	bannerCorner.CornerRadius = UDim.new(0, 8)
	bannerCorner.Parent = banner

	local bannerPadding = Instance.new("UIPadding")
	bannerPadding.PaddingTop = UDim.new(0, 8)
	bannerPadding.PaddingBottom = UDim.new(0, 8)
	bannerPadding.PaddingLeft = UDim.new(0, 10)
	bannerPadding.PaddingRight = UDim.new(0, 10)
	bannerPadding.Parent = banner

	local bannerLayout = Instance.new("UIListLayout")
	bannerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bannerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bannerLayout.Padding = UDim.new(0, 6)
	bannerLayout.Parent = banner

	local titleLabel = makeLabel(banner, 1)
	titleLabel.TextXAlignment = Enum.TextXAlignment.Center
	titleLabel.TextSize = 22
	titleLabel.Size = UDim2.new(1, 0, 0, 28)

	local subLabel = makeLabel(banner, 2)
	subLabel.TextXAlignment = Enum.TextXAlignment.Center
	subLabel.Font = Enum.Font.Gotham
	subLabel.TextSize = 16
	subLabel.TextWrapped = true
	subLabel.Size = UDim2.new(1, 0, 0, 0)
	subLabel.AutomaticSize = Enum.AutomaticSize.Y

	local startButton = Instance.new("TextButton")
	startButton.Name = "StartNow"
	startButton.LayoutOrder = 3
	startButton.Size = UDim2.fromOffset(200, 40)
	startButton.BackgroundColor3 = START_COLOR
	startButton.Font = Enum.Font.GothamBold
	startButton.TextSize = 18
	startButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	startButton.Text = "Start nu"
	startButton.Visible = false
	startButton.Parent = banner

	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 8)
	buttonCorner.Parent = startButton

	-- Of ik al op "Start nu" heb gedrukt. Bij een nieuwe voorbereiding weer uit.
	local voted = false
	local earlyStartRemote: RemoteEvent? = nil
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		earlyStartRemote = remotes:WaitForChild("RequestEarlyStart") :: RemoteEvent
	end)

	startButton.Activated:Connect(function()
		if earlyStartRemote then
			voted = not voted
			earlyStartRemote:FireServer()
		end
	end)
	Workspace:GetAttributeChangedSignal("PrepEndsAt"):Connect(function()
		voted = false
	end)

	local RESULT_TEXT = {
		Victory = "Gewonnen!",
		Defeat = "Verloren...",
		Stopped = "Potje gestopt",
	}

	-- Tot wanneer de uitleg in de lobby zichtbaar is (os.clock). Opnieuw bij iedere aankomst.
	local lobbyHintUntil = os.clock() + LOBBY_HINT_SECONDS
	player:GetAttributeChangedSignal("Location"):Connect(function()
		if player:GetAttribute("Location") == "Lobby" then
			lobbyHintUntil = os.clock() + LOBBY_HINT_SECONDS
		end
	end)

	-- Ververst de banner. Wordt vaak aangeroepen vanwege de aftelklok; het is alleen tekst.
	local function updateBanner()
		local inLobby = player:GetAttribute("Location") == "Lobby"
		frame.Visible = not inLobby
		local now = Workspace:GetServerTimeNow()
		local state = Workspace:GetAttribute("MatchState") or "Idle"

		if inLobby then
			startButton.Visible = false
			local queueWorld = player:GetAttribute("QueueWorld")
			local queueEndsAt = player:GetAttribute("QueueEndsAt")
			if type(queueWorld) == "string" and type(queueEndsAt) == "number" then
				banner.Visible = true
				titleLabel.Text = string.format("Naar %s over %d s", queueWorld, math.max(0, math.ceil(queueEndsAt - now)))
				subLabel.Text = "Stap van de tegel om te stoppen."
			elseif os.clock() < lobbyHintUntil then
				banner.Visible = true
				titleLabel.Text = "Prism Haven"
				if state == "Starting" or state == "Running" or state == "Intermission" then
					subLabel.Text = "Er is een potje bezig. Ga op de groene tegel voor het portaal staan om mee te doen."
				else
					subLabel.Text = "Ga op de groene tegel voor het portaal van Verdant Isles staan om te beginnen. Kisten staan in het oosten, je team kies je bij de Teamzuil of met de knop Team."
				end
			else
				banner.Visible = false
			end
			return
		end

		local prepEndsAt = Workspace:GetAttribute("PrepEndsAt")
		if state == "Starting" and type(prepEndsAt) == "number" then
			local secondsLeft = math.max(0, math.ceil(prepEndsAt - now))
			banner.Visible = true
			titleLabel.Text = string.format("Voorbereiding: %d s", secondsLeft)
			subLabel.Text = "Plaats je Guardians langs het pad. Wave 1 begint als de tijd op is."
			local votes = Workspace:GetAttribute("EarlyStartVotes") or 0
			local needed = Workspace:GetAttribute("EarlyStartNeeded") or 1
			startButton.Visible = true
			startButton.BackgroundColor3 = if voted then VOTED_COLOR else START_COLOR
			if needed <= 1 then
				startButton.Text = "Start nu"
			else
				startButton.Text = string.format("%s (%d/%d)", if voted then "Wacht..." else "Start nu", votes, needed)
			end
			return
		end

		local returnAt = Workspace:GetAttribute("ReturnToLobbyAt")
		if RESULT_TEXT[state] and type(returnAt) == "number" then
			banner.Visible = true
			startButton.Visible = false
			titleLabel.Text = RESULT_TEXT[state]
			local reward = player:GetAttribute("LastReward")
			local rewardText = if type(reward) == "number" and reward > 0 then string.format("+%d Coins. ", reward) else ""
			subLabel.Text = string.format("%sTerug naar Prism Haven over %d s", rewardText, math.max(0, math.ceil(returnAt - now)))
			return
		end

		banner.Visible = false
		startButton.Visible = false
	end

	local elapsed = 0
	RunService.Heartbeat:Connect(function(deltaTime)
		elapsed += deltaTime
		if elapsed >= 0.2 then
			elapsed = 0
			updateBanner()
		end
	end)
	updateBanner()
end

return HUDController
