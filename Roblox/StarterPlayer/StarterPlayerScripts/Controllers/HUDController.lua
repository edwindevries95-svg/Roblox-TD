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
	- Tijdens het plaatsen geen groot paneel: de klok staat in de wave-kaart en eronder staat
	  de knop "Klaar" (Remotes > SetReady). Met meer spelers staat eronder wie al klaar is.
	  Is iedereen klaar, dan telt het scherm groot af: 3, 2, 1 en daarna "BATTLE START!".
	- Op een klein scherm wordt alles samen kleiner (UITheme.ScaledRoot).
	- Bij een nieuwe wave: groot in beeld "WAVE 6", met wat er bijzonder is (nieuwe vijand,
	  elite, rustwave, laatste wave). Verdwijnt na 2,5 s.
	- In de wave-kaart rechtsboven de speltimer (mm:ss vanaf "BATTLE START").
	- Na het potje: een groot scherm "OVERWINNING!" of "VERLOREN" met de beloning en
	  wanneer je terug naar de lobby gaat (eigen ScreenGui "MatchResult", boven alles).
	  Ernaast de statistieken (Remotes > MatchSummary): per Guardian van jou en per speler
	  de schade, AOE-schade, bossschade en kills.

	Leest alleen wat de server publiceert:
	- Workspace-attributen BaseHealth, BaseMaxHealth, CurrentWave, MatchState,
	  MatchPhase, PhaseEndsAt, MinDeployEndsAt, ReadyCount, ReadyNeeded, BattleStartedAt
	  en ReturnToLobbyAt; het attribuut Ready op iedere speler
	- de attributen Essence, Coins, LastReward, LastXP, Location, QueueWorld en QueueEndsAt op je eigen Player
	- het aantal kinderen van Workspace > ActiveEnemies
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local WaveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("WaveConfig"))
local GuardianConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GuardianConfig"))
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

	-- Speltimer: hoe lang het gevecht al duurt (stopt aan het einde van het potje).
	-- Een klein label rechts naast de wave-kaart, zodat het de titel niet raakt.
	local timeLabel = UITheme.Text(waveCard, "", 15, Colors.Text, UITheme.Fonts.Title)
	timeLabel.Name = "Time"
	timeLabel.Position = UDim2.new(1, 8, 0, 6)
	timeLabel.Size = UDim2.fromOffset(74, 26)
	timeLabel.BackgroundColor3 = Colors.PanelBottom
	timeLabel.BackgroundTransparency = 0.15
	timeLabel.Visible = false
	UITheme.Corner(timeLabel, 13)
	UITheme.Stroke(timeLabel, Colors.Outline, 2)
	local function formatTime(seconds: number): string
		seconds = math.max(0, math.floor(seconds))
		return string.format("%02d:%02d", seconds // 60, seconds % 60)
	end
	local function updateTimer()
		local startedAt = Workspace:GetAttribute("BattleStartedAt")
		if type(startedAt) ~= "number" then
			timeLabel.Text = ""
			timeLabel.Visible = false
			return
		end
		local endedAt = Workspace:GetAttribute("BattleEndedAt")
		local until_ = if type(endedAt) == "number" then endedAt else Workspace:GetServerTimeNow()
		timeLabel.Text = "⏱ " .. formatTime(until_ - startedAt)
		timeLabel.Visible = true
	end

	-- Snelheid 1x/2x (battle-start stap 4): knop onder de timer. De server beslist; met meer
	-- spelers moet iedereen akkoord zijn (Remotes > GameSpeed, GameSpeedService).
	local speedRemote: RemoteEvent? = nil
	task.spawn(function()
		speedRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GameSpeed") :: RemoteEvent
	end)
	local speedButton = UITheme.Button(waveCard, "1x", "Dark", 15)
	speedButton.Name = "Speed"
	speedButton.Position = UDim2.new(1, 8, 0, 38)
	speedButton.Size = UDim2.fromOffset(74, 30)
	speedButton.Visible = false

	-- Stemming: "Sanne wil 2x" met Ja/Nee, of "Wachten op de anderen". Daarna kort de uitslag.
	local votePanel = Instance.new("Frame")
	votePanel.Name = "SpeedVote"
	votePanel.Position = UDim2.new(1, 8, 0, 76)
	votePanel.Size = UDim2.fromOffset(200, 68)
	votePanel.Visible = false
	votePanel.Parent = waveCard
	UITheme.StylePanel(votePanel)
	local voteLabel = UITheme.Text(votePanel, "", 13, Colors.Text, UITheme.Fonts.Title)
	voteLabel.Name = "Label"
	voteLabel.Position = UDim2.fromOffset(8, 4)
	voteLabel.Size = UDim2.new(1, -16, 0, 22)
	local voteYes = UITheme.Button(votePanel, "Ja", "Green", 15)
	voteYes.Name = "Yes"
	voteYes.Position = UDim2.new(0, 8, 1, -36)
	voteYes.Size = UDim2.new(0.5, -12, 0, 30)
	local voteNo = UITheme.Button(votePanel, "Nee", "Red", 15)
	voteNo.Name = "No"
	voteNo.AnchorPoint = Vector2.new(1, 0)
	voteNo.Position = UDim2.new(1, -8, 1, -36)
	voteNo.Size = UDim2.new(0.5, -12, 0, 30)
	local voteResultUntil = 0
	local voteResultText = ""

	local function speedOptions(): { number }
		local options = WaveConfig.Speed and WaveConfig.Speed.Options
		return if type(options) == "table" and #options > 0 then options else { 1, 2 }
	end

	local function updateSpeed()
		local inBattle = player:GetAttribute("Location") ~= "Lobby"
			and type(Workspace:GetAttribute("BattleStartedAt")) == "number"
			and Workspace:GetAttribute("BattleEndedAt") == nil
		local speed = Workspace:GetAttribute("GameSpeed") or 1
		speedButton.Visible = inBattle
		speedButton.Text = string.format("%s %dx", if speed > 1 then "▶▶" else "▶", speed)
		speedButton.BackgroundColor3 = if speed > 1 then UITheme.ButtonColors.Purple else UITheme.ButtonColors.Dark

		local target = Workspace:GetAttribute("SpeedVoteTarget")
		if inBattle and type(target) == "number" then
			local count = Workspace:GetAttribute("SpeedVoteCount") or 0
			local needed = Workspace:GetAttribute("SpeedVoteNeeded") or 0
			local endsAt = Workspace:GetAttribute("SpeedVoteEndsAt")
			local secondsLeft = if type(endsAt) == "number" then math.max(0, math.ceil(endsAt - Workspace:GetServerTimeNow())) else 0
			local voted = player:GetAttribute("SpeedVote") == true
			if voted then
				voteLabel.Text = string.format("%dx: wachten op de anderen (%d/%d) · %d s", target, count, needed, secondsLeft)
			else
				voteLabel.Text = string.format("%s wil %dx (%d/%d) · %d s", tostring(Workspace:GetAttribute("SpeedVoteBy") or "Iemand"), target, count, needed, secondsLeft)
			end
			voteYes.Visible = not voted
			voteNo.Visible = not voted
			votePanel.Size = UDim2.fromOffset(200, if voted then 32 else 68)
			if not votePanel.Visible then
				UITheme.Pop(votePanel)
			end
			votePanel.Visible = true
		elseif inBattle and os.clock() < voteResultUntil then
			voteLabel.Text = voteResultText
			voteYes.Visible = false
			voteNo.Visible = false
			votePanel.Size = UDim2.fromOffset(200, 32)
			votePanel.Visible = true
		else
			votePanel.Visible = false
		end
	end

	speedButton.Activated:Connect(function()
		if not speedRemote or Workspace:GetAttribute("SpeedVoteTarget") ~= nil then
			return
		end
		local options = speedOptions()
		local current = table.find(options, Workspace:GetAttribute("GameSpeed") or 1) or 0
		local nextSpeed = options[current % #options + 1]
		speedRemote:FireServer("Propose", nextSpeed)
	end)
	voteYes.Activated:Connect(function()
		if speedRemote then
			speedRemote:FireServer("Vote", true)
		end
	end)
	voteNo.Activated:Connect(function()
		if speedRemote then
			speedRemote:FireServer("Vote", false)
		end
	end)
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GameSpeed") :: RemoteEvent
		remote.OnClientEvent:Connect(function(kind, result, target, name)
			if kind ~= "Result" or type(target) ~= "number" then
				return
			end
			local speed = Workspace:GetAttribute("GameSpeed") or 1
			if result == "Accepted" then
				voteResultText = string.format("Snelheid: %dx", target)
			elseif result == "Rejected" then
				voteResultText = string.format("%s zegt nee: blijft %dx", tostring(name or "Iemand"), speed)
			else
				voteResultText = string.format("Geen antwoord: blijft %dx", speed)
			end
			voteResultUntil = os.clock() + 3
			updateSpeed()
		end)
	end)
	for _, name in ipairs({ "GameSpeed", "SpeedVoteTarget", "SpeedVoteCount", "SpeedVoteNeeded", "BattleStartedAt", "BattleEndedAt" }) do
		Workspace:GetAttributeChangedSignal(name):Connect(updateSpeed)
	end
	player:GetAttributeChangedSignal("SpeedVote"):Connect(updateSpeed)

	local enemiesFolder: Instance? = nil
	local function updateWave()
		local wave = Workspace:GetAttribute("CurrentWave") or 0
		local state = Workspace:GetAttribute("MatchState") or "Idle"
		local total = (WaveConfig.Match and WaveConfig.Match.TotalWaves) or 0
		-- Tijdens de voorbereiding is wave 1 de volgende.
		waveTitle.Text = string.format("WAVE %d / %d", math.max(wave, 1), total)
		waveBar.Set(if total > 0 then wave / total else 0)
		local enemies = if enemiesFolder then #enemiesFolder:GetChildren() else 0
		local phaseEndsAt = Workspace:GetAttribute("PhaseEndsAt")
		if state == "Starting" and type(phaseEndsAt) == "number" then
			local now = Workspace:GetServerTimeNow()
			local secondsLeft = math.max(0, math.ceil(phaseEndsAt - now))
			local minEndsAt = Workspace:GetAttribute("MinDeployEndsAt")
			local readyCount = Workspace:GetAttribute("ReadyCount") or 0
			local readyNeeded = Workspace:GetAttribute("ReadyNeeded") or 0
			if Workspace:GetAttribute("MatchPhase") == "Countdown" then
				waveState.Text = string.format("Start over %d", secondsLeft)
			elseif readyNeeded > 0 and readyCount >= readyNeeded and type(minEndsAt) == "number" and minEndsAt > now then
				waveState.Text = string.format("Iedereen klaar · start over %d s", math.ceil(minEndsAt - now))
			else
				waveState.Text = string.format("Plaatsen: %d s", secondsLeft)
			end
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

	-- Tijdens het plaatsen: de knop "Klaar" onder de wave-kaart (geen groot paneel), zodat je
	-- het veld goed ziet. De server beslist; de knop toont wat de server zegt (attribuut Ready).
	local readyButton = UITheme.Button(root, "Klaar", "Green", 18)
	readyButton.Name = "Ready"
	readyButton.AnchorPoint = Vector2.new(0.5, 0)
	readyButton.Position = UDim2.new(0.5, 0, 0, 88)
	readyButton.Size = UDim2.fromOffset(200, 38)
	readyButton.Visible = false

	local setReadyRemote: RemoteEvent? = nil
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		setReadyRemote = remotes:WaitForChild("SetReady") :: RemoteEvent
	end)
	readyButton.Activated:Connect(function()
		if setReadyRemote then
			setReadyRemote:FireServer(player:GetAttribute("Ready") ~= true)
		end
	end)

	-- Overzicht: wie is er klaar? Alleen met twee of meer spelers in de arena.
	local readyList = Instance.new("Frame")
	readyList.Name = "ReadyList"
	readyList.AnchorPoint = Vector2.new(0.5, 0)
	readyList.Position = UDim2.new(0.5, 0, 0, 132)
	readyList.Size = UDim2.fromOffset(220, 0)
	readyList.AutomaticSize = Enum.AutomaticSize.Y
	readyList.Visible = false
	readyList.Parent = root
	UITheme.StylePanel(readyList)
	local readyPadding = Instance.new("UIPadding")
	readyPadding.PaddingTop = UDim.new(0, 6)
	readyPadding.PaddingBottom = UDim.new(0, 6)
	readyPadding.PaddingLeft = UDim.new(0, 10)
	readyPadding.PaddingRight = UDim.new(0, 10)
	readyPadding.Parent = readyList
	local readyLayout = Instance.new("UIListLayout")
	readyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	readyLayout.Padding = UDim.new(0, 2)
	readyLayout.Parent = readyList

	local readyRows: { [Player]: TextLabel } = {}
	local function updateReadyList(show: boolean)
		local seen = {}
		local count = 0
		if show then
			for index, other in ipairs(Players:GetPlayers()) do
				local ready = other:GetAttribute("Ready")
				if other:GetAttribute("Location") ~= "Lobby" and ready ~= nil then
					count += 1
					seen[other] = true
					local row = readyRows[other]
					if not row then
						row = UITheme.Text(readyList, "", 15, Colors.Text)
						row.Name = "Row"
						row.Size = UDim2.new(1, 0, 0, 18)
						row.TextXAlignment = Enum.TextXAlignment.Left
						readyRows[other] = row
					end
					row.LayoutOrder = index
					row.Text = string.format("%s  %s", if ready then "✓" else "…", other.DisplayName)
					row.TextColor3 = if ready then Colors.Good else Colors.Muted
				end
			end
		end
		for other, row in pairs(readyRows) do
			if not seen[other] then
				row:Destroy()
				readyRows[other] = nil
			end
		end
		readyList.Visible = show and count >= 2
	end

	-- De grote 3, 2, 1 midden in beeld.
	local countdownLabel = UITheme.Title(root, "", 140, Colors.Gold)
	countdownLabel.Name = "Countdown"
	countdownLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	countdownLabel.Position = UDim2.fromScale(0.5, 0.4)
	countdownLabel.Size = UDim2.fromOffset(300, 160)
	countdownLabel.Visible = false
	UITheme.Gradient(countdownLabel, Color3.fromRGB(255, 245, 190), Color3.fromRGB(255, 170, 40))
	local lastCountdown = 0
	local function updateCountdown()
		local phaseEndsAt = Workspace:GetAttribute("PhaseEndsAt")
		if Workspace:GetAttribute("MatchPhase") ~= "Countdown" or type(phaseEndsAt) ~= "number"
			or player:GetAttribute("Location") == "Lobby" then
			countdownLabel.Visible = false
			lastCountdown = 0
			return
		end
		local number = math.ceil(phaseEndsAt - Workspace:GetServerTimeNow())
		if number < 1 then
			countdownLabel.Visible = false
			return
		end
		countdownLabel.Text = tostring(number)
		countdownLabel.Visible = true
		if number ~= lastCountdown then
			lastCountdown = number
			UITheme.Pop(countdownLabel)
		end
	end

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
		local battleStartedAt = Workspace:GetAttribute("BattleStartedAt")
		if waveNumber == 1 and type(battleStartedAt) == "number" and Workspace:GetServerTimeNow() - battleStartedAt < 3 then
			-- Het begin van het gevecht, na het aftellen.
			showAnnouncement("BATTLE START!", string.format("Wave 1 / %d · %s", total, subText), subColor)
			return
		end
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

	-- Statistieken naast de uitslag (alleen als de server een samenvatting stuurde).
	local STAT_COLUMNS = { { "", 0.34 }, { "Schade", 0.18 }, { "AOE", 0.16 }, { "Boss", 0.16 }, { "Kills", 0.16 } }
	local statsPanel = Instance.new("Frame")
	statsPanel.Name = "Stats"
	statsPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	statsPanel.Position = UDim2.new(0.5, 240, 0.5, 0)
	statsPanel.Size = UDim2.fromOffset(460, 296)
	statsPanel.Visible = false
	statsPanel.Parent = resultOverlay
	UITheme.StylePanel(statsPanel)
	local statsTitle = UITheme.Title(statsPanel, "Statistieken", 24, Colors.Gold)
	statsTitle.Position = UDim2.fromOffset(0, 8)
	statsTitle.Size = UDim2.new(1, 0, 0, 28)
	local statsList = Instance.new("ScrollingFrame")
	statsList.Name = "List"
	statsList.BackgroundTransparency = 1
	statsList.BorderSizePixel = 0
	statsList.Position = UDim2.fromOffset(14, 42)
	statsList.Size = UDim2.new(1, -28, 1, -54)
	statsList.CanvasSize = UDim2.new()
	statsList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	statsList.ScrollBarThickness = 5
	statsList.Parent = statsPanel
	local statsLayout = Instance.new("UIListLayout")
	statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	statsLayout.Padding = UDim.new(0, 2)
	statsLayout.Parent = statsList

	local function statsRow(order: number, cells: { string }, color: Color3, bold: boolean?)
		local row = Instance.new("Frame")
		row.Name = "Row"
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 20)
		row.LayoutOrder = order
		row.Parent = statsList
		local x = 0
		for index, column in ipairs(STAT_COLUMNS) do
			local cell = UITheme.Text(row, cells[index] or "", 14, color, if bold then nil else UITheme.Fonts.Light)
			cell.Name = "Cell" .. index
			cell.Position = UDim2.fromScale(x, 0)
			cell.Size = UDim2.fromScale(column[2], 1)
			cell.TextXAlignment = if index == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
			cell.TextTruncate = Enum.TextTruncate.AtEnd
			x += column[2]
		end
		return row
	end

	local function numbers(entry): { string }
		return {
			tostring(entry.Damage or 0),
			tostring(entry.AOEDamage or 0),
			tostring(entry.BossDamage or 0),
			tostring(entry.Kills or 0),
		}
	end

	-- Met statistieken staat de uitslag links en de statistieken rechts; anders in het midden.
	local function placeResult()
		resultCard.Position = if statsPanel.Visible then UDim2.new(0.5, -240, 0.5, 0) else UDim2.fromScale(0.5, 0.5)
	end

	-- Bouwt de lijst op uit de samenvatting van de server.
	local function fillStats(summary)
		for _, child in ipairs(statsList:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		if type(summary) ~= "table" or type(summary.Players) ~= "table" or #summary.Players == 0 then
			statsPanel.Visible = false
			placeResult()
			return
		end
		local order = 0
		local function add(cells, color, bold)
			order += 1
			return statsRow(order, cells, color, bold)
		end
		local mine = nil
		for _, entry in ipairs(summary.Players) do
			if entry.UserId == player.UserId then
				mine = entry
			end
		end
		local header = { "", "Schade", "AOE", "Boss", "Kills" }
		if mine and type(mine.Guardians) == "table" then
			header[1] = "Jouw Guardians"
			add(header, Colors.Gold, true)
			for _, guardian in ipairs(mine.Guardians) do
				local config = GuardianConfig.Guardians[guardian.Id]
				local cells = numbers(guardian)
				table.insert(cells, 1, if config then config.DisplayName else tostring(guardian.Id))
				add(cells, Colors.Text)
			end
		end
		if #summary.Players > 1 then
			header = { "Spelers", "Schade", "AOE", "Boss", "Kills" }
			add({ "" }, Colors.Text)
			add(header, Colors.Gold, true)
			for _, entry in ipairs(summary.Players) do
				local cells = numbers(entry)
				table.insert(cells, 1, tostring(entry.Name))
				add(cells, if entry.UserId == player.UserId then Colors.Good else Colors.Text)
			end
		end
		if type(summary.Duration) == "number" and summary.Duration > 0 then
			add({ "" }, Colors.Text)
			add({ "Speeltijd " .. formatTime(summary.Duration) }, Colors.Muted)
		end
		statsPanel.Visible = true
		placeResult()
	end

	local lastSummary = nil
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		local remote = remotes:WaitForChild("MatchSummary") :: RemoteEvent
		remote.OnClientEvent:Connect(function(summary)
			lastSummary = summary
			fillStats(summary)
		end)
	end)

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
			fillStats(lastSummary)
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
			lastSummary = nil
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

		updateCountdown()
		if inLobby then
			hideResult()
			readyButton.Visible = false
			updateReadyList(false)
			local queueWorld = player:GetAttribute("QueueWorld")
			local queueEndsAt = player:GetAttribute("QueueEndsAt")
			local notice = player:GetAttribute("LobbyNotice")
			if type(notice) == "string" and notice ~= "" then
				setBanner(true)
				titleLabel.Text = "Nog even wachten"
				subLabel.Text = notice
			elseif type(queueWorld) == "string" and type(queueEndsAt) == "number" then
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
			readyButton.Visible = false
			updateReadyList(false)
			showResult(state, returnAt, now)
			return
		end
		hideResult()

		local phaseEndsAt = Workspace:GetAttribute("PhaseEndsAt")
		if state == "Starting" and type(phaseEndsAt) == "number" then
			-- Geen paneel in beeld: de klok staat in de wave-kaart.
			setBanner(false)
			updateWave()
			if not readyButton.Visible then
				UITheme.Pop(readyButton)
			end
			local isReady = player:GetAttribute("Ready") == true
			local readyCount = Workspace:GetAttribute("ReadyCount") or 0
			local readyNeeded = Workspace:GetAttribute("ReadyNeeded") or 1
			readyButton.Visible = true
			readyButton.BackgroundColor3 = if isReady then UITheme.ButtonColors.Gray else UITheme.ButtonColors.Green
			local label = if isReady then "Klaar ✓" else "Klaar"
			if readyNeeded > 1 then
				label = string.format("%s (%d/%d)", label, readyCount, readyNeeded)
			end
			readyButton.Text = label
			updateReadyList(true)
			return
		end

		setBanner(false)
		readyButton.Visible = false
		updateReadyList(false)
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
			updateTimer()
			updateSpeed()
		elseif countdownLabel.Visible or Workspace:GetAttribute("MatchPhase") == "Countdown" then
			updateCountdown() -- de 3-2-1 precies op tijd
		end
	end)
	updateBanner()
end

return HUDController
