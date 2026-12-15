--[[
	HUDController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > HUDController (ModuleScript)

	Het scherm tijdens het spel (GDD hoofdstuk 15), in de stijl van UITheme:
	- Linksboven (alleen in het potje): een levensbalk voor de basis en je Essence.
	  Verliest de basis levens, dan flitst de rand van het scherm rood.
	- Boven in het midden (alleen in het potje): "WAVE 6 / 15", een voortgangsbalk en
	  hoeveel vijanden er nog lopen.
	- Rechtsboven (altijd): je Coins. Getallen lopen op als ze veranderen.
	- Daaronder een banner:
	    in de lobby: hoe je een wereld kiest (alleen de eerste seconden na aankomst);
	    op een tegel in de lobby: "Naar Verdant Isles over 3 s";
	- Tijdens de voorbereiding geen groot paneel: de aftelklok staat in de wave-kaart en
	  eronder staat een klein knopje "Start nu" (Remotes > RequestEarlyStart).
	- Op een klein scherm wordt alles samen kleiner (UITheme.ScaledRoot).
	- Bij een nieuwe wave: groot in beeld "WAVE 6", met wat er bijzonder is (nieuwe vijand,
	  elite, rustwave, laatste wave). Verdwijnt na 2,5 s.
	- Na het potje: een groot scherm "OVERWINNING!" of "VERLOREN" met de beloning en
	  wanneer je terug naar de lobby gaat (eigen ScreenGui "MatchResult", boven alles).

	Leest alleen wat de server publiceert:
	- Workspace-attributen BaseHealth, BaseMaxHealth, CurrentWave, MatchState,
	  PrepEndsAt, EarlyStartVotes, EarlyStartNeeded en ReturnToLobbyAt
	- de attributen Essence, Coins, LastReward, LastXP, Location, QueueWorld en QueueEndsAt op je eigen Player
	- het aantal kinderen van Workspace > ActiveEnemies
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local WaveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("WaveConfig"))
local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

local player = Players.LocalPlayer
local Colors = UITheme.Colors

local STATE_TEXT = {
	Idle = "Wacht op start",
	Starting = "Voorbereiding",
	Running = "Vijanden onderweg",
	Intermission = "Pauze",
	Victory = "Gewonnen!",
	Defeat = "Verloren",
	Stopped = "Gestopt",
}

local LOBBY_HINT_SECONDS = 8 -- zo lang blijft de uitleg in beeld na aankomst in de lobby
local ANNOUNCE_SECONDS = 2.5 -- zo lang staat "WAVE 6" groot in beeld
local TOP = 58 -- ruimte voor de Roblox-balk bovenin

local HUDController = {}

--------------------------------------------------------------------------------
-- Wat is er bijzonder aan een wave? (voor de grote aankondiging)
--------------------------------------------------------------------------------

-- Per vijandtype de eerste wave waarin hij voorkomt.
local firstWaveOf: { [string]: number } = {}
for waveNumber = 1, #WaveConfig.Waves do
	for _, group in ipairs(WaveConfig.Waves[waveNumber]) do
		if firstWaveOf[group.Type] == nil then
			firstWaveOf[group.Type] = waveNumber
		end
	end
end

local function isElite(typeKey: string): boolean
	local stats = WaveConfig.EnemyTypes[typeKey]
	return stats ~= nil and (stats.Slam ~= nil or stats.SpeedAura ~= nil)
end

local function isBoss(typeKey: string?): boolean
	local stats = typeKey and WaveConfig.EnemyTypes[typeKey]
	return stats ~= nil and type(stats.Boss) == "table"
end

-- Geeft de ondertitel en kleur voor de aankondiging van een wave.
local function describeWave(waveNumber: number, totalWaves: number): (string, Color3)
	local groups = WaveConfig.Waves[waveNumber] or {}
	for _, group in ipairs(groups) do
		if isBoss(group.Type) then
			local stats = WaveConfig.EnemyTypes[group.Type]
			return string.format("BOSS: %s!", stats.DisplayName or group.Type), Color3.fromRGB(200, 110, 255)
		end
	end
	if waveNumber == totalWaves then
		return "LAATSTE WAVE!", Colors.Bad
	end
	for _, group in ipairs(groups) do
		if isElite(group.Type) then
			local stats = WaveConfig.EnemyTypes[group.Type]
			return string.format("ELITE: %s!", stats and stats.DisplayName or group.Type), Color3.fromRGB(255, 120, 200)
		end
	end
	for _, group in ipairs(groups) do
		if firstWaveOf[group.Type] == waveNumber and waveNumber > 1 then
			local stats = WaveConfig.EnemyTypes[group.Type]
			return string.format("Nieuwe vijand: %s", stats and stats.DisplayName or group.Type), Colors.Shield
		end
	end
	if WaveConfig.RestWaves and WaveConfig.RestWaves[waveNumber] then
		return string.format("Rustwave: +%d Essence extra na deze wave", WaveConfig.RestWaves[waveNumber]), Colors.Good
	end
	return "Houd ze tegen!", Colors.Muted
end

--------------------------------------------------------------------------------
-- Opbouw
--------------------------------------------------------------------------------

function HUDController.Init()
	local screenGui = Instance.new("ScreenGui")
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Name = "HUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = player:WaitForChild("PlayerGui")

	-- Rode rand als de basis schade krijgt.
	local damageFlash = Instance.new("Frame")
	damageFlash.Name = "DamageFlash"
	damageFlash.Size = UDim2.fromScale(1, 1)
	damageFlash.BackgroundColor3 = Color3.fromRGB(255, 30, 50)
	damageFlash.BackgroundTransparency = 1
	damageFlash.BorderSizePixel = 0
	damageFlash.ZIndex = 0
	damageFlash.Parent = screenGui
	local flashGradient = Instance.new("UIGradient")
	-- Midden doorzichtig, randen rood.
	flashGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.85),
		NumberSequenceKeypoint.new(0.75, 0.85),
		NumberSequenceKeypoint.new(1, 0),
	})
	flashGradient.Parent = damageFlash

	-- Alles hieronder staat in één laag die op een klein scherm samen kleiner wordt.
	-- Posities zijn vanaf de onderkant van de Roblox-balk (TOP).
	local root = UITheme.ScaledRoot(screenGui, "Root", TOP)

	----------------------------------------------------------------------------
	-- Linksboven: levens en Essence
	----------------------------------------------------------------------------

	local stats = Instance.new("Frame")
	stats.Name = "Stats"
	stats.Position = UDim2.fromOffset(16, 8)
	stats.Size = UDim2.fromOffset(250, 96)
	stats.BackgroundTransparency = 1
	stats.Parent = root

	local healthIcon = UITheme.Crystal(stats, Colors.Health, 46)
	healthIcon.Position = UDim2.fromOffset(-6, -4)
	healthIcon.ZIndex = 4
	healthIcon:FindFirstChild("Gem").ZIndex = 4
	local healthBar = UITheme.Bar(stats, Colors.Health, 220, 30)
	healthBar.Frame.Position = UDim2.fromOffset(22, 4)
	healthBar.Label.TextXAlignment = Enum.TextXAlignment.Center

	local essencePill, essenceLabel = UITheme.Pill(stats, Colors.Essence, 170, 40)
	essencePill.Position = UDim2.fromOffset(4, 48)

	local lastHealth: number? = nil
	local function updateHealth()
		local health = Workspace:GetAttribute("BaseHealth") or 0
		local maxHealth = Workspace:GetAttribute("BaseMaxHealth") or 0
		local fraction = if maxHealth > 0 then health / maxHealth else 0
		local color = if fraction > 0.5 then Colors.Good elseif fraction > 0.25 then Colors.Coins else Colors.Health
		healthBar.Set(fraction, string.format("%d / %d", health, maxHealth), color)
		if lastHealth and health < lastHealth then
			damageFlash.BackgroundTransparency = 0.35
			TweenService:Create(damageFlash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
			UITheme.Bounce(healthBar.Frame, 0.08)
		end
		lastHealth = health
	end

	local lastEssence: number? = nil
	local function updateEssence()
		local essence = player:GetAttribute("Essence") or 0
		UITheme.CountTo(essenceLabel, essence, "%d")
		if lastEssence and essence > lastEssence then
			UITheme.Bounce(essencePill, 0.08)
		end
		lastEssence = essence
	end

	----------------------------------------------------------------------------
	-- Boven midden: wave
	----------------------------------------------------------------------------

	local waveCard = Instance.new("Frame")
	waveCard.Name = "Wave"
	waveCard.AnchorPoint = Vector2.new(0.5, 0)
	waveCard.Position = UDim2.new(0.5, 0, 0, 6)
	waveCard.Size = UDim2.fromOffset(240, 74)
	waveCard.Parent = root
	UITheme.StylePanel(waveCard)

	local waveTitle = UITheme.Title(waveCard, "", 28, Colors.Gold)
	waveTitle.Position = UDim2.fromOffset(0, 4)
	waveTitle.Size = UDim2.new(1, 0, 0, 32)

	local waveBar = UITheme.Bar(waveCard, Colors.Gold, 200, 10)
	waveBar.Frame.Position = UDim2.new(0.5, -100, 0, 38)
	waveBar.Label.Visible = false

	local waveState = UITheme.Text(waveCard, "", 14, Colors.Muted)
	waveState.Position = UDim2.fromOffset(0, 50)
	waveState.Size = UDim2.new(1, 0, 0, 18)

	local enemiesFolder: Instance? = nil
	local function updateWave()
		local wave = Workspace:GetAttribute("CurrentWave") or 0
		local state = Workspace:GetAttribute("MatchState") or "Idle"
		local total = (WaveConfig.Match and WaveConfig.Match.TotalWaves) or 0
		-- Tijdens de voorbereiding is wave 1 de volgende.
		waveTitle.Text = string.format("WAVE %d / %d", math.max(wave, 1), total)
		waveBar.Set(if total > 0 then wave / total else 0)
		local enemies = if enemiesFolder then #enemiesFolder:GetChildren() else 0
		local prepEndsAt = Workspace:GetAttribute("PrepEndsAt")
		if state == "Starting" and type(prepEndsAt) == "number" then
			local secondsLeft = math.max(0, math.ceil(prepEndsAt - Workspace:GetServerTimeNow()))
			waveState.Text = string.format("Voorbereiding: %d s", secondsLeft)
		elseif state == "Running" and enemies > 0 then
			waveState.Text = string.format("%d %s onderweg", enemies, if enemies == 1 then "vijand" else "vijanden")
		else
			waveState.Text = STATE_TEXT[state] or state
		end
	end

	task.spawn(function()
		local folder = Workspace:WaitForChild("ActiveEnemies")
		enemiesFolder = folder
		folder.ChildAdded:Connect(updateWave)
		folder.ChildRemoved:Connect(updateWave)
		updateWave()
	end)

	----------------------------------------------------------------------------
	-- Rechtsboven: Coins
	----------------------------------------------------------------------------

	local coinsPill, coinsLabel = UITheme.Pill(root, Colors.Coins, 170, 40)
	coinsPill.Name = "Coins"
	coinsPill.AnchorPoint = Vector2.new(1, 0)
	coinsPill.Position = UDim2.new(1, -16, 0, 8)
	local lastCoins: number? = nil
	local function updateCoins()
		local coins = player:GetAttribute("Coins")
		if type(coins) ~= "number" then
			coinsLabel.Text = "..."
			return
		end
		UITheme.CountTo(coinsLabel, coins, "%d")
		if lastCoins and coins ~= lastCoins then
			UITheme.Bounce(coinsPill, 0.1)
		end
		lastCoins = coins
	end

	----------------------------------------------------------------------------
	-- Banner (lobby, tegel, voorbereiding)
	----------------------------------------------------------------------------

	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 90)
	banner.Size = UDim2.fromOffset(460, 0)
	banner.AutomaticSize = Enum.AutomaticSize.Y
	banner.Visible = false
	banner.Parent = root
	UITheme.StylePanel(banner)

	local bannerPadding = Instance.new("UIPadding")
	bannerPadding.PaddingTop = UDim.new(0, 10)
	bannerPadding.PaddingBottom = UDim.new(0, 12)
	bannerPadding.PaddingLeft = UDim.new(0, 14)
	bannerPadding.PaddingRight = UDim.new(0, 14)
	bannerPadding.Parent = banner

	local bannerLayout = Instance.new("UIListLayout")
	bannerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bannerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bannerLayout.Padding = UDim.new(0, 6)
	bannerLayout.Parent = banner

	local titleLabel = UITheme.Title(banner, "", 26, Colors.Gold)
	titleLabel.LayoutOrder = 1
	titleLabel.Size = UDim2.new(1, 0, 0, 30)

	local subLabel = UITheme.Text(banner, "", 16, Colors.Text, UITheme.Fonts.Light)
	subLabel.LayoutOrder = 2
	subLabel.Size = UDim2.new(1, 0, 0, 0)
	subLabel.AutomaticSize = Enum.AutomaticSize.Y

	-- Tijdens de voorbereiding: alleen een klein knopje onder de wave-kaart (geen groot paneel),
	-- zodat je het veld goed ziet en makkelijk kunt plaatsen.
	local startButton = UITheme.Button(root, "Start nu", "Green", 18)
	startButton.Name = "StartNow"
	startButton.AnchorPoint = Vector2.new(0.5, 0)
	startButton.Position = UDim2.new(0.5, 0, 0, 88)
	startButton.Size = UDim2.fromOffset(170, 38)
	startButton.Visible = false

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

	----------------------------------------------------------------------------
	-- Grote aankondiging van een wave
	----------------------------------------------------------------------------

	local announce = Instance.new("Frame")
	announce.Name = "Announce"
	announce.AnchorPoint = Vector2.new(0.5, 0.5)
	announce.Position = UDim2.fromScale(0.5, 0.36)
	announce.Size = UDim2.fromOffset(780, 120)
	announce.BackgroundTransparency = 1
	announce.Visible = false
	announce.Parent = root

	local announceTitle = UITheme.Title(announce, "", 64, Colors.Gold)
	announceTitle.Size = UDim2.new(1, 0, 0, 70)
	UITheme.Gradient(announceTitle, Color3.fromRGB(255, 245, 190), Color3.fromRGB(255, 170, 40))

	local announceSub = UITheme.Title(announce, "", 26, Colors.Text)
	announceSub.Position = UDim2.fromOffset(0, 74)
	announceSub.Size = UDim2.new(1, 0, 0, 32)

	local announceToken = 0
	local function showAnnouncement(titleText: string, subText: string, subColor: Color3)
		announceToken += 1
		local myToken = announceToken
		announceTitle.Text = titleText
		announceSub.Text = subText
		announceSub.TextColor3 = subColor
		announceTitle.TextTransparency = 0
		announceSub.TextTransparency = 0
		for _, label in ipairs({ announceTitle, announceSub }) do
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Transparency = 0
			end
		end
		announce.Visible = true
		UITheme.Pop(announce)
		task.delay(ANNOUNCE_SECONDS, function()
			if announceToken ~= myToken then
				return
			end
			local fade = TweenInfo.new(0.3)
			for _, label in ipairs({ announceTitle, announceSub }) do
				TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
				local stroke = label:FindFirstChildOfClass("UIStroke")
				if stroke then
					TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
				end
			end
			task.delay(0.3, function()
				if announceToken == myToken then
					announce.Visible = false
				end
			end)
		end)
	end

	local function announceWave(waveNumber: number)
		local total = (WaveConfig.Match and WaveConfig.Match.TotalWaves) or 0
		local subText, subColor = describeWave(waveNumber, total)
		showAnnouncement(string.format("WAVE %d", waveNumber), subText, subColor)
	end

	----------------------------------------------------------------------------
	-- Boss: grote levensbalk onder de wave-kaart, met de fase
	----------------------------------------------------------------------------

	local BOSS_COLOR = Color3.fromRGB(200, 110, 255)
	local bossFrame = Instance.new("Frame")
	bossFrame.Name = "BossBar"
	bossFrame.AnchorPoint = Vector2.new(0.5, 0)
	bossFrame.Position = UDim2.new(0.5, 0, 0, 88)
	bossFrame.Size = UDim2.fromOffset(460, 84)
	bossFrame.Visible = false
	bossFrame.Parent = root
	UITheme.StylePanel(bossFrame, BOSS_COLOR)

	local bossTitle = UITheme.Title(bossFrame, "", 22, BOSS_COLOR)
	bossTitle.Name = "BossName"
	bossTitle.Position = UDim2.fromOffset(0, 5)
	bossTitle.Size = UDim2.new(1, 0, 0, 24)

	local bossBar = UITheme.Bar(bossFrame, Colors.Bad, 430, 22)
	bossBar.Frame.Position = UDim2.new(0.5, -215, 0, 33)
	bossBar.Label.TextXAlignment = Enum.TextXAlignment.Center

	-- Streepjes op de balk waar een nieuwe fase begint.
	local markerHolder = Instance.new("Frame")
	markerHolder.Name = "PhaseMarkers"
	markerHolder.BackgroundTransparency = 1
	markerHolder.Size = UDim2.fromScale(1, 1)
	markerHolder.ZIndex = 5
	markerHolder.Parent = bossBar.Frame

	local bossPhase = UITheme.Text(bossFrame, "", 14, Colors.Text, UITheme.Fonts.Body)
	bossPhase.Name = "Phase"
	bossPhase.Position = UDim2.fromOffset(0, 59)
	bossPhase.Size = UDim2.new(1, 0, 0, 18)

	local currentBoss: Model? = nil
	local bossConnections: { RBXScriptConnection } = {}

	local function clearBoss()
		for _, connection in ipairs(bossConnections) do
			connection:Disconnect()
		end
		table.clear(bossConnections)
		currentBoss = nil
		bossFrame.Visible = false
	end

	local function updateBossBar()
		local model = currentBoss
		if not model then
			return
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.MaxHealth <= 0 then
			return
		end
		local fraction = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		bossBar.Set(fraction, string.format("%d / %d", math.ceil(humanoid.Health), humanoid.MaxHealth), Colors.Bad)
		local stats = WaveConfig.EnemyTypes[model:GetAttribute("EnemyType") or ""]
		local phases = stats and stats.Boss and stats.Boss.Phases or {}
		local phase = model:GetAttribute("BossPhase") or 1
		local info = phases[phase]
		bossPhase.Text = string.format("Fase %d / %d  ·  %s", phase, #phases, if info then info.Name else "")
	end

	local function watchBoss(model: Instance)
		if not model:IsA("Model") or not isBoss(model:GetAttribute("EnemyType")) then
			return
		end
		clearBoss()
		currentBoss = model
		local typeKey = model:GetAttribute("EnemyType")
		local stats = WaveConfig.EnemyTypes[typeKey]
		bossTitle.Text = string.upper(stats.Boss.Title or stats.DisplayName or typeKey)
		markerHolder:ClearAllChildren()
		for index, info in ipairs(stats.Boss.Phases) do
			if index > 1 and type(info.AtHealth) == "number" then
				local marker = Instance.new("Frame")
				marker.Name = "Marker" .. index
				marker.AnchorPoint = Vector2.new(0.5, 0)
				marker.Position = UDim2.fromScale(info.AtHealth, 0)
				marker.Size = UDim2.new(0, 3, 1, 0)
				marker.BackgroundColor3 = Colors.Text
				marker.BackgroundTransparency = 0.25
				marker.BorderSizePixel = 0
				marker.ZIndex = 5
				marker.Parent = markerHolder
			end
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 5)
		if humanoid and humanoid:IsA("Humanoid") then
			table.insert(bossConnections, humanoid.HealthChanged:Connect(updateBossBar))
		end
		table.insert(bossConnections, model:GetAttributeChangedSignal("BossPhase"):Connect(updateBossBar))
		table.insert(bossConnections, model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(Workspace) then
				clearBoss()
			end
		end))
		bossFrame.Visible = true
		UITheme.Pop(bossFrame)
		updateBossBar()
	end

	task.spawn(function()
		local folder = Workspace:WaitForChild("ActiveEnemies")
		folder.ChildAdded:Connect(function(child)
			-- Het attribuut EnemyType kan een fractie later binnenkomen dan het model.
			if child:GetAttribute("EnemyType") == nil then
				child:GetAttributeChangedSignal("EnemyType"):Wait()
			end
			watchBoss(child)
		end)
		for _, child in ipairs(folder:GetChildren()) do
			watchBoss(child)
		end
	end)

	-- Nieuwe fase: grote aankondiging.
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		remotes:WaitForChild("BossEvent").OnClientEvent:Connect(function(kind, phase, name, hint)
			if kind == "Phase" and type(phase) == "number" then
				local text = if type(name) == "string" then name else ""
				if type(hint) == "string" and hint ~= "" then
					text = text .. ": " .. hint
				end
				showAnnouncement(string.format("FASE %d", phase), text, BOSS_COLOR)
				UITheme.Bounce(bossFrame, 0.12)
			end
		end)
	end)

	----------------------------------------------------------------------------
	-- Uitslag na het potje
	----------------------------------------------------------------------------

	-- Een eigen ScreenGui met een hoge DisplayOrder: de uitslag ligt over alle andere schermen.
	local resultGui = Instance.new("ScreenGui")
	resultGui.Name = "MatchResult"
	resultGui.ResetOnSpawn = false
	resultGui.IgnoreGuiInset = true
	resultGui.DisplayOrder = 10
	resultGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	resultGui.Parent = player:WaitForChild("PlayerGui")

	local resultOverlay = Instance.new("Frame")
	resultOverlay.Name = "Result"
	resultOverlay.Size = UDim2.fromScale(1, 1)
	resultOverlay.BackgroundColor3 = Color3.fromRGB(8, 6, 16)
	resultOverlay.BackgroundTransparency = 0.45
	resultOverlay.BorderSizePixel = 0
	resultOverlay.Visible = false
	resultOverlay.Parent = resultGui

	local resultCard = Instance.new("Frame")
	resultCard.AnchorPoint = Vector2.new(0.5, 0.5)
	resultCard.Position = UDim2.fromScale(0.5, 0.5)
	resultCard.Size = UDim2.fromOffset(460, 296)
	resultCard.Parent = resultOverlay
	UITheme.StylePanel(resultCard)

	local resultTitle = UITheme.Title(resultCard, "", 54, Colors.Gold)
	resultTitle.Position = UDim2.fromOffset(0, 18)
	resultTitle.Size = UDim2.new(1, 0, 0, 62)
	local resultGradient = UITheme.Gradient(resultTitle, Color3.new(1, 1, 1), Color3.new(1, 1, 1))

	local resultWave = UITheme.Text(resultCard, "", 18, Colors.Muted)
	resultWave.Position = UDim2.fromOffset(0, 84)
	resultWave.Size = UDim2.new(1, 0, 0, 24)

	local rewardPill, rewardLabel = UITheme.Pill(resultCard, Colors.Coins, 200, 48)
	rewardPill.AnchorPoint = Vector2.new(0.5, 0)
	rewardPill.Position = UDim2.new(0.5, 0, 0, 126)

	-- XP voor de Guardians in je team (geplaatste Guardians krijgen 50% extra).
	local resultXP = UITheme.Title(resultCard, "", 18, Colors.Good)
	resultXP.Name = "XP"
	resultXP.Position = UDim2.fromOffset(0, 182)
	resultXP.Size = UDim2.new(1, 0, 0, 22)
	local function updateResultXP()
		local xp = player:GetAttribute("LastXP")
		resultXP.Text = if type(xp) == "number" and xp > 0 then string.format("+%d XP voor je team", xp) else ""
	end

	local resultTimer = UITheme.Text(resultCard, "", 16, Colors.Text, UITheme.Fonts.Light)
	resultTimer.Position = UDim2.fromOffset(0, 224)
	resultTimer.Size = UDim2.new(1, 0, 0, 40)

	local RESULT_STYLE = {
		Victory = { Text = "OVERWINNING!", Top = Color3.fromRGB(255, 250, 200), Bottom = Color3.fromRGB(255, 175, 40), Border = Colors.Gold },
		Defeat = { Text = "VERLOREN", Top = Color3.fromRGB(255, 170, 170), Bottom = Color3.fromRGB(200, 40, 60), Border = Colors.Bad },
		Stopped = { Text = "POTJE GESTOPT", Top = Color3.new(1, 1, 1), Bottom = Colors.Muted, Border = Colors.Muted },
	}
	local shownResult: string? = nil

	local function showResult(state: string, returnAt: number, now: number)
		local style = RESULT_STYLE[state]
		if shownResult ~= state then
			shownResult = state
			resultTitle.Text = style.Text
			resultGradient.Color = ColorSequence.new(style.Top, style.Bottom)
			local cardStroke = resultCard:FindFirstChildOfClass("UIStroke")
			if cardStroke then
				cardStroke.Color = style.Border
			end
			local wave = Workspace:GetAttribute("CurrentWave") or 0
			local total = (WaveConfig.Match and WaveConfig.Match.TotalWaves) or 0
			resultWave.Text = if state == "Victory"
				then string.format("Alle %d waves tegengehouden", total)
				else string.format("Gehaald tot wave %d van %d", wave, total)
			resultOverlay.Visible = true
			UITheme.Pop(resultCard)
			updateResultXP()
			-- De beloning telt op vanaf 0.
			local reward = player:GetAttribute("LastReward")
			UITheme.CountTo(rewardLabel, 0, "+%d Coins", true)
			task.delay(0.3, function()
				UITheme.CountTo(rewardLabel, if type(reward) == "number" then reward else 0, "+%d Coins")
			end)
		end
		resultTimer.Text = string.format("Terug naar Prism Haven over %d s", math.max(0, math.ceil(returnAt - now)))
	end

	local function hideResult()
		if shownResult then
			shownResult = nil
			resultOverlay.Visible = false
		end
	end

	player:GetAttributeChangedSignal("LastXP"):Connect(updateResultXP)

	-- LastReward komt soms net na de uitslag binnen: dan opnieuw laten optellen.
	player:GetAttributeChangedSignal("LastReward"):Connect(function()
		if shownResult then
			local reward = player:GetAttribute("LastReward")
			UITheme.CountTo(rewardLabel, if type(reward) == "number" then reward else 0, "+%d Coins")
		end
	end)

	----------------------------------------------------------------------------
	-- Bijwerken
	----------------------------------------------------------------------------

	-- Tot wanneer de uitleg in de lobby zichtbaar is (os.clock). Opnieuw bij iedere aankomst.
	local lobbyHintUntil = os.clock() + LOBBY_HINT_SECONDS
	player:GetAttributeChangedSignal("Location"):Connect(function()
		if player:GetAttribute("Location") == "Lobby" then
			lobbyHintUntil = os.clock() + LOBBY_HINT_SECONDS
		end
	end)

	local bannerWasVisible = false
	local function setBanner(visible: boolean)
		banner.Visible = visible
		if visible and not bannerWasVisible then
			UITheme.Pop(banner)
		end
		bannerWasVisible = visible
	end

	-- Ververst de banner en de uitslag. Wordt vaak aangeroepen vanwege de aftelklok; het is alleen tekst.
	local function updateBanner()
		local inLobby = player:GetAttribute("Location") == "Lobby"
		stats.Visible = not inLobby
		waveCard.Visible = not inLobby
		local now = Workspace:GetServerTimeNow()
		local state = Workspace:GetAttribute("MatchState") or "Idle"

		if inLobby then
			hideResult()
			startButton.Visible = false
			local queueWorld = player:GetAttribute("QueueWorld")
			local queueEndsAt = player:GetAttribute("QueueEndsAt")
			if type(queueWorld) == "string" and type(queueEndsAt) == "number" then
				setBanner(true)
				titleLabel.Text = string.format("Naar %s over %d s", queueWorld, math.max(0, math.ceil(queueEndsAt - now)))
				subLabel.Text = "Stap van de tegel om te stoppen."
			elseif os.clock() < lobbyHintUntil then
				setBanner(true)
				titleLabel.Text = "Prism Haven"
				if state == "Starting" or state == "Running" or state == "Intermission" then
					subLabel.Text = "Er is een potje bezig. Ga op de groene tegel voor het portaal staan om mee te doen."
				else
					subLabel.Text = "Ga op de groene tegel voor het portaal van Verdant Isles staan om te beginnen. Kisten staan in het oosten, je team kies je bij de Teamzuil of met de knop Team."
				end
			else
				setBanner(false)
			end
			return
		end

		local returnAt = Workspace:GetAttribute("ReturnToLobbyAt")
		if RESULT_STYLE[state] and type(returnAt) == "number" then
			setBanner(false)
			startButton.Visible = false
			showResult(state, returnAt, now)
			return
		end
		hideResult()

		local prepEndsAt = Workspace:GetAttribute("PrepEndsAt")
		if state == "Starting" and type(prepEndsAt) == "number" then
			-- Geen paneel in beeld: de aftelling staat in de wave-kaart.
			setBanner(false)
			updateWave()
			if not startButton.Visible then
				UITheme.Pop(startButton)
			end
			local votes = Workspace:GetAttribute("EarlyStartVotes") or 0
			local needed = Workspace:GetAttribute("EarlyStartNeeded") or 1
			startButton.Visible = true
			startButton.BackgroundColor3 = if voted then UITheme.ButtonColors.Gray else UITheme.ButtonColors.Green
			if needed <= 1 then
				startButton.Text = "Start nu"
			else
				startButton.Text = string.format("%s (%d/%d)", if voted then "Wacht..." else "Start nu", votes, needed)
			end
			return
		end

		setBanner(false)
		startButton.Visible = false
	end

	-- Nieuwe wave: grote aankondiging (alleen in het potje, niet bij het opstarten).
	local lastAnnounced = Workspace:GetAttribute("CurrentWave") or 0
	Workspace:GetAttributeChangedSignal("CurrentWave"):Connect(function()
		local wave = Workspace:GetAttribute("CurrentWave") or 0
		if wave > 0 and wave ~= lastAnnounced and player:GetAttribute("Location") ~= "Lobby" then
			announceWave(wave)
		end
		lastAnnounced = wave
	end)

	Workspace:GetAttributeChangedSignal("BaseHealth"):Connect(updateHealth)
	Workspace:GetAttributeChangedSignal("BaseMaxHealth"):Connect(updateHealth)
	Workspace:GetAttributeChangedSignal("CurrentWave"):Connect(updateWave)
	Workspace:GetAttributeChangedSignal("MatchState"):Connect(updateWave)
	player:GetAttributeChangedSignal("Essence"):Connect(updateEssence)
	player:GetAttributeChangedSignal("Coins"):Connect(updateCoins)

	updateHealth()
	updateWave()
	updateEssence()
	updateCoins()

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
