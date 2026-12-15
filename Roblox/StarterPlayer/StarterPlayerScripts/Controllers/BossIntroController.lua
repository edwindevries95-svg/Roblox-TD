--[[
	BossIntroController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > BossIntroController (ModuleScript)

	Boss-intro (battle-start stap 3, Architectuurvoorstel 8.2 punt 8).

	Zodra een boss verschijnt, stuurt de BossService iedereen ("Intro", model, vijandtype)
	via Remotes > BossEvent. Dan:
	1. Een grote naamkaart midden in beeld, bijvoorbeeld "THORNMAW" met daaronder
	   "de Overwoekering", met een knop "Overslaan".
	2. Een korte camerashot op de boss (standaard 2 s). Daarna gaat de camera terug.
	   Geen camerashot als je op dat moment een Guardian aan het plaatsen bent.
	3. Het effect op de grond rond de boss tekent de VFXController; de bossmuziek en het
	   gebrul komen al van de SoundController.

	Het spel pauzeert niet: de server wacht nergens op en de boss loopt gewoon door.
	Alles is in te stellen in WaveConfig.BossIntro, en per boss in EnemyTypes[...].Boss.Intro.
	In de lobby (speler-attribuut Location = "Lobby") komt er geen intro.

	De camera blijft altijd 3D: de shot kijkt schuin van boven naar de boss.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local WaveConfig = require(ModulesFolder:WaitForChild("WaveConfig"))
local PlacementController = require(script.Parent:WaitForChild("PlacementController"))
local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

local player = Players.LocalPlayer
local Colors = UITheme.Colors

local DEFAULTS = {
	Enabled = true,
	CardSeconds = 3.5,
	CameraSeconds = 2,
	CameraDistance = 26,
	CameraHeight = 12,
	Color = Color3.fromRGB(200, 110, 255),
}
local CAMERA_IN = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CAMERA_OUT = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local CARD_FADE = TweenInfo.new(0.3)

local BossIntroController = {}

local introGui: ScreenGui
local band: Frame
local nameLabel: TextLabel
local subLabel: TextLabel
local introToken = 0

-- Camerashot die nu loopt (of nil).
type Shot = { Camera: Camera, OldType: Enum.CameraType, OldCFrame: CFrame, Follow: RBXScriptConnection? }
local currentShot: Shot? = nil

--------------------------------------------------------------------------------
-- Instellingen
--------------------------------------------------------------------------------

local function isNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Leest één instelling: eerst de boss zelf, dan WaveConfig.BossIntro, dan de standaard.
-- Een ongeldige waarde (verkeerd type of negatief getal) wordt overgeslagen.
local function setting(bossIntro: any, key: string): any
	local fallback = DEFAULTS[key]
	for _, source in ipairs({ bossIntro, WaveConfig.BossIntro }) do
		if type(source) == "table" then
			local value = source[key]
			if typeof(value) == typeof(fallback) and (not isNumber(fallback) or (isNumber(value) and value >= 0)) then
				return value
			end
		end
	end
	return fallback
end

-- Naam en ondertitel: uit Boss.Intro, anders de Title gesplitst bij de eerste komma.
local function introTexts(stats, bossConfig, bossIntro): (string, string)
	local name = if type(bossIntro) == "table" then bossIntro.Name else nil
	local subtitle = if type(bossIntro) == "table" then bossIntro.Subtitle else nil
	local title = bossConfig.Title or stats.DisplayName or "Boss"
	local before, after = string.match(title, "^(.-),%s*(.+)$")
	if type(name) ~= "string" or name == "" then
		name = before or title
	end
	if type(subtitle) ~= "string" then
		subtitle = after or ""
	end
	return string.upper(name), subtitle
end

--------------------------------------------------------------------------------
-- Camera
--------------------------------------------------------------------------------

local function bossPosition(model: Model): Vector3?
	if not model.Parent then
		return nil
	end
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

-- Waar de camera staat: aan dezelfde kant als nu, schuin boven de boss.
local function shotCFrame(camera: Camera, target: Vector3, distance: number, height: number): CFrame
	local away = camera.CFrame.Position - target
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.01 then
		away = Vector3.new(0, 0, 1)
	end
	local position = target + away.Unit * distance + Vector3.new(0, height, 0)
	return CFrame.lookAt(position, target + Vector3.new(0, 2, 0))
end

-- Zet de camera terug zoals hij was. instant = meteen (Overslaan), anders kort terugglijden.
local function endShot(instant: boolean)
	local shot = currentShot
	if not shot then
		return
	end
	currentShot = nil
	if shot.Follow then
		shot.Follow:Disconnect()
	end
	local camera = shot.Camera
	local function restore()
		-- Alleen terugzetten als niemand anders de camera intussen heeft overgenomen.
		if camera.CameraType == Enum.CameraType.Scriptable then
			camera.CameraType = shot.OldType
		end
	end
	if instant then
		camera.CFrame = shot.OldCFrame
		restore()
		return
	end
	local tween = TweenService:Create(camera, CAMERA_OUT, { CFrame = shot.OldCFrame })
	tween:Play()
	task.delay(CAMERA_OUT.Time, function()
		if currentShot == nil then
			restore()
		end
	end)
end

local function startShot(model: Model, seconds: number, distance: number, height: number, myToken: number)
	local camera = Workspace.CurrentCamera
	local target = bossPosition(model)
	if not camera or not target or seconds <= 0 or PlacementController.IsPlacing() then
		return
	end
	endShot(true)
	local shot: Shot = { Camera = camera, OldType = camera.CameraType, OldCFrame = camera.CFrame, Follow = nil }
	currentShot = shot
	camera.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(camera, CAMERA_IN, { CFrame = shotCFrame(camera, target, distance, height) }):Play()

	-- Na het inzoomen volgt de camera de boss, want die loopt door.
	task.delay(CAMERA_IN.Time, function()
		if currentShot ~= shot then
			return
		end
		shot.Follow = RunService.RenderStepped:Connect(function()
			local position = bossPosition(model)
			if not position then
				endShot(false)
				return
			end
			camera.CFrame = CFrame.lookAt(camera.CFrame.Position:Lerp(shotCFrame(camera, position, distance, height).Position, 0.1), position + Vector3.new(0, 2, 0))
		end)
	end)
	task.delay(seconds, function()
		if currentShot == shot and introToken == myToken then
			endShot(false)
		end
	end)
end

--------------------------------------------------------------------------------
-- Naamkaart
--------------------------------------------------------------------------------

local function hideCard(instant: boolean)
	if instant then
		band.Visible = false
		return
	end
	local myToken = introToken
	for _, label in ipairs({ nameLabel, subLabel }) do
		TweenService:Create(label, CARD_FADE, { TextTransparency = 1 }):Play()
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			TweenService:Create(stroke, CARD_FADE, { Transparency = 1 }):Play()
		end
	end
	TweenService:Create(band, CARD_FADE, { BackgroundTransparency = 1 }):Play()
	task.delay(CARD_FADE.Time, function()
		if introToken == myToken then
			band.Visible = false
		end
	end)
end

local function showCard(name: string, subtitle: string, color: Color3)
	nameLabel.Text = name
	subLabel.Text = subtitle
	subLabel.TextColor3 = color
	subLabel.Visible = subtitle ~= ""
	for _, label in ipairs({ nameLabel, subLabel }) do
		label.TextTransparency = 0
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = 0
		end
	end
	band.BackgroundTransparency = 0.25
	band.Visible = true
	UITheme.Pop(band)
end

-- Overslaan: kaart weg en de camera meteen terug.
function BossIntroController.Skip()
	introToken += 1
	endShot(true)
	hideCard(true)
end

-- True zolang de intro (kaart of camerashot) loopt. Voor tests.
function BossIntroController.IsPlaying(): boolean
	return band.Visible or currentShot ~= nil
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

local function play(model: Model, typeKey: string)
	local stats = WaveConfig.EnemyTypes[typeKey]
	local bossConfig = stats and stats.Boss
	if type(bossConfig) ~= "table" then
		return
	end
	local bossIntro = bossConfig.Intro
	if not setting(bossIntro, "Enabled") or player:GetAttribute("Location") == "Lobby" then
		return
	end
	introToken += 1
	local myToken = introToken
	local name, subtitle = introTexts(stats, bossConfig, bossIntro)
	showCard(name, subtitle, setting(bossIntro, "Color"))
	startShot(model, setting(bossIntro, "CameraSeconds"), setting(bossIntro, "CameraDistance"), setting(bossIntro, "CameraHeight"), myToken)
	task.delay(setting(bossIntro, "CardSeconds"), function()
		if introToken == myToken then
			hideCard(false)
		end
	end)
end

local function onBossEvent(kind, model, typeKey)
	if kind ~= "Intro" or type(typeKey) ~= "string" then
		return
	end
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		-- Het model kan heel soms nog niet bij de client zijn: zoek de boss op.
		local folder = Workspace:FindFirstChild("ActiveEnemies")
		model = nil
		for _ = 1, 10 do
			for _, child in ipairs(if folder then folder:GetChildren() else {}) do
				if child:IsA("Model") and child:GetAttribute("EnemyType") == typeKey then
					model = child
				end
			end
			if model then
				break
			end
			task.wait(0.1)
		end
		if not model then
			return
		end
	end
	play(model, typeKey)
end

local function buildGui()
	introGui = Instance.new("ScreenGui")
	introGui.Name = "BossIntro"
	introGui.ResetOnSpawn = false
	introGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	introGui.DisplayOrder = 5
	introGui.Parent = player:WaitForChild("PlayerGui")

	local root = UITheme.ScaledRoot(introGui, "Root", 0)

	-- Een donkere band over de hele breedte, onder het midden (de grote aankondiging staat erboven).
	band = Instance.new("Frame")
	band.Name = "Card"
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.63) -- onder het midden: de boss zelf blijft in beeld
	band.Size = UDim2.new(1, 0, 0, 150)
	band.BackgroundColor3 = Colors.PanelBottom
	band.BackgroundTransparency = 0.25
	band.BorderSizePixel = 0
	band.Visible = false
	band.Parent = root
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0),
		NumberSequenceKeypoint.new(0.8, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = band

	nameLabel = UITheme.Title(band, "", 64, Colors.Text)
	nameLabel.Name = "BossName"
	nameLabel.AnchorPoint = Vector2.new(0.5, 0)
	nameLabel.Position = UDim2.new(0.5, 0, 0, 16)
	nameLabel.Size = UDim2.new(1, -40, 0, 70)

	subLabel = UITheme.Title(band, "", 26, DEFAULTS.Color)
	subLabel.Name = "Subtitle"
	subLabel.AnchorPoint = Vector2.new(0.5, 0)
	subLabel.Position = UDim2.new(0.5, 0, 0, 90)
	subLabel.Size = UDim2.new(1, -40, 0, 32)

	local skip = UITheme.Button(band, "Overslaan", "Dark", 16)
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(0.8, 0, 1, -10)
	skip.Size = UDim2.fromOffset(120, 34)
	skip.Activated:Connect(BossIntroController.Skip)
end

function BossIntroController.Init()
	buildGui()
	-- Terug naar de lobby: intro meteen weg.
	player:GetAttributeChangedSignal("Location"):Connect(function()
		if player:GetAttribute("Location") == "Lobby" then
			BossIntroController.Skip()
		end
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		remotes:WaitForChild("BossEvent").OnClientEvent:Connect(onBossEvent)
	end)
end

return BossIntroController
