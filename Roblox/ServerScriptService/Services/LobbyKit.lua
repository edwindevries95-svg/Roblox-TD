--[[
	LobbyKit
	Plek in Studio: ServerScriptService > Services > LobbyKit (ModuleScript)

	Herbruikbare bouwstenen voor Prism Haven (de lobby). Alleen de MapService gebruikt dit:
	MapService.BuildLobby zet de stukken op hun plek. Zo zien alle gebouwen er hetzelfde uit
	(zelfde steen, goud, kristal en licht) en staat de bouwcode niet verspreid door het project.

	Stijl (GDD hoofdstuk 15, "Gebroken glas en licht"): wit steen met gouden randen,
	kristallen in paars, cyaan en blauw, en zacht licht.

	Alles is Anchored. Versiering die je niet hoeft te raken heeft CanCollide en CanQuery uit
	(goedkoper en je blijft er niet achter haken).

	Bewegen (draaien, zweven, rondcirkelen) gebeurt NIET op de server: een onderdeel krijgt
	attributen (FX, FXSpin, FXBob, ...) en de LobbyController op de client laat het bewegen.
	Dat scheelt netwerkverkeer en is vloeiender.

	Bouwstenen:
	- Part, Disc, Light, Particles, Animate      basis
	- Crystal, CrystalCluster                     kristallen
	- Pillar, Lamp                                zuilen en kristallantaarns
	- GlowPath, RuneCircle                        paden en cirkels op de grond
	- Sign, Board                                 borden met tekst (SurfaceGui)
	- Arch                                        poort of portaal
	- Tower, Hall                                 gebouwen
	- FloatingPlatform                            zwevend eilandje
	- Statue                                      beeld van een Guardian op een sokkel
]]

local LobbyKit = {}

LobbyKit.Colors = {
	Stone = Color3.fromRGB(238, 234, 226),
	StoneDark = Color3.fromRGB(196, 190, 210),
	Gold = Color3.fromRGB(255, 205, 90),
	Cyan = Color3.fromRGB(120, 225, 255),
	Violet = Color3.fromRGB(170, 110, 255),
	Blue = Color3.fromRGB(90, 140, 255),
	White = Color3.fromRGB(240, 245, 255),
	Jade = Color3.fromRGB(80, 220, 150),
	Night = Color3.fromRGB(40, 32, 72),
	Roof = Color3.fromRGB(78, 60, 140),
	Rock = Color3.fromRGB(110, 100, 112),
	Grass = Color3.fromRGB(96, 168, 98),
}
local C = LobbyKit.Colors

local UP = CFrame.Angles(0, 0, math.rad(90)) -- draait de lengte van een cilinder (X) naar boven

--------------------------------------------------------------------------------
-- Basis
--------------------------------------------------------------------------------

-- Een vast onderdeel. collide = false: niet botsen, niet klikken (versiering).
function LobbyKit.Part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if collide == false then
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	end
	part.Parent = parent
	return part
end

-- Een platte schijf (cilinder op zijn kant) met het midden op `center`.
function LobbyKit.Disc(parent: Instance, name: string, center: Vector3, radius: number, thickness: number, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local part = LobbyKit.Part(parent, name, Vector3.new(thickness, radius * 2, radius * 2), CFrame.new(center) * UP, color, material, collide)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Een staande cilinder (zuil, toren) met de onderkant op `base`.
function LobbyKit.Column(parent: Instance, name: string, base: Vector3, radius: number, height: number, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local part = LobbyKit.Part(parent, name, Vector3.new(height, radius * 2, radius * 2), CFrame.new(base + Vector3.new(0, height / 2, 0)) * UP, color, material, collide)
	part.Shape = Enum.PartType.Cylinder
	return part
end

function LobbyKit.Light(part: BasePart, color: Color3, range: number, brightness: number?): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness or 1.5
	light.Shadows = false
	light.Parent = part
	return light
end

-- Zwevende lichtjes. rate = aantal per seconde (houd dit laag: veel deeltjes kosten veel).
function LobbyKit.Particles(part: BasePart, color: Color3, rate: number, speed: number?, size: number?): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Sparkles"
	emitter.Color = ColorSequence.new(color, C.White)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(2.5, 4.5)
	emitter.Speed = NumberRange.new((speed or 1) * 0.5, speed or 1)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(size or 0.3, 0)
	emitter.Transparency = NumberSequence.new(0.1, 1)
	emitter.Parent = part
	return emitter
end

-- Laat een onderdeel bewegen op de client (LobbyController). Mogelijke instellingen:
-- Spin (graden per seconde om de eigen as), Bob (hoe hoog op en neer, in studs),
-- BobSpeed (keer per seconde), Orbit (straal van een rondje om OrbitCenter),
-- OrbitSpeed (graden per seconde), Phase (startpunt, 0-1).
function LobbyKit.Animate(part: BasePart, settings: { [string]: any })
	for key, value in pairs(settings) do
		part:SetAttribute("FX" .. key, value)
	end
	part:SetAttribute("FX", true)
end

--------------------------------------------------------------------------------
-- Kristallen
--------------------------------------------------------------------------------

-- Eén kristal: een staaf met een punt. base = onderkant, tilt = schuin (graden),
-- yaw = draaiing (graden). glow = true: met een lichtgevende kern en een lampje.
function LobbyKit.Crystal(parent: Instance, base: Vector3, height: number, width: number, color: Color3, tilt: number?, yaw: number?, glow: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "Crystal"
	model.Parent = parent
	local root = CFrame.new(base) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(math.rad(tilt or 0), 0, 0)
	local body = LobbyKit.Part(model, "Body", Vector3.new(width, height, width), root * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, math.rad(45), 0), color, Enum.Material.Glass, false)
	body.Transparency = 0.25
	body.Reflectance = 0.15
	local tipSize = width * 0.71
	local tip = LobbyKit.Part(model, "Tip", Vector3.new(tipSize, tipSize, tipSize), root * CFrame.new(0, height, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), color, Enum.Material.Glass, false)
	tip.Transparency = 0.25
	tip.Reflectance = 0.15
	if glow then
		local core = LobbyKit.Part(model, "Core", Vector3.new(width * 0.45, height * 0.8, width * 0.45), root * CFrame.new(0, height * 0.48, 0) * CFrame.Angles(0, math.rad(45), 0), color, Enum.Material.Neon, false)
		LobbyKit.Light(core, color, math.clamp(height * 2, 8, 24), 1.2)
	end
	model.PrimaryPart = body
	return model
end

-- Een groepje kristallen rond een punt (versiering). random = Random-object (vaste seed).
function LobbyKit.CrystalCluster(parent: Instance, center: Vector3, scale: number, colors: { Color3 }, random: Random): Model
	local model = Instance.new("Model")
	model.Name = "CrystalCluster"
	model.Parent = parent
	LobbyKit.Part(model, "Rock", Vector3.new(2.4 * scale, 0.8 * scale, 2 * scale), CFrame.new(center + Vector3.new(0, 0.3 * scale, 0)) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0), C.Rock, Enum.Material.Slate, false)
	local count = random:NextInteger(3, 4)
	for index = 1, count do
		local angle = (index / count) * math.pi * 2 + random:NextNumber(-0.4, 0.4)
		local offset = if index == 1 then Vector3.new() else Vector3.new(math.cos(angle), 0, math.sin(angle)) * 0.7 * scale
		local height = (if index == 1 then 3.4 else random:NextNumber(1.6, 2.6)) * scale
		local tilt = if index == 1 then random:NextNumber(-6, 6) else random:NextNumber(18, 32)
		LobbyKit.Crystal(model, center + offset, height, 0.8 * scale, colors[(index - 1) % #colors + 1], tilt, math.deg(angle) + 90, index == 1)
	end
	return model
end

--------------------------------------------------------------------------------
-- Zuilen en lantaarns
--------------------------------------------------------------------------------

-- Een zuil van wit steen met gouden band en (optioneel) een zwevend kristal erop.
function LobbyKit.Pillar(parent: Instance, base: Vector3, height: number, accent: Color3, crystal: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "Pillar"
	model.Parent = parent
	LobbyKit.Part(model, "Plinth", Vector3.new(2.8, 1, 2.8), CFrame.new(base + Vector3.new(0, 0.5, 0)), C.Stone, Enum.Material.Marble)
	LobbyKit.Column(model, "Shaft", base + Vector3.new(0, 1, 0), 0.8, height - 2, C.Stone, Enum.Material.Marble)
	LobbyKit.Column(model, "Band", base + Vector3.new(0, height * 0.55, 0), 0.9, 0.35, C.Gold, Enum.Material.Metal, false)
	LobbyKit.Part(model, "Capital", Vector3.new(2.6, 1, 2.6), CFrame.new(base + Vector3.new(0, height - 0.5, 0)), C.Stone, Enum.Material.Marble)
	LobbyKit.Part(model, "CapitalTrim", Vector3.new(2.8, 0.25, 2.8), CFrame.new(base + Vector3.new(0, height - 1.05, 0)), C.Gold, Enum.Material.Metal, false)
	if crystal then
		local gem = LobbyKit.Part(model, "Gem", Vector3.new(0.9, 1.8, 0.9), CFrame.new(base + Vector3.new(0, height + 1.6, 0)) * CFrame.Angles(0, math.rad(45), 0), accent, Enum.Material.Neon, false)
		LobbyKit.Light(gem, accent, 10, 1.2)
		LobbyKit.Animate(gem, { Spin = 40, Bob = 0.25, BobSpeed = 0.5 })
	end
	return model
end

-- Een lantaarn: dunne paal met een zwevend kristal dat licht geeft.
function LobbyKit.Lamp(parent: Instance, base: Vector3, color: Color3): Model
	local model = Instance.new("Model")
	model.Name = "CrystalLamp"
	model.Parent = parent
	LobbyKit.Part(model, "Foot", Vector3.new(1.2, 0.4, 1.2), CFrame.new(base + Vector3.new(0, 0.2, 0)), C.Stone, Enum.Material.Marble)
	LobbyKit.Column(model, "Post", base + Vector3.new(0, 0.4, 0), 0.18, 4.6, C.Gold, Enum.Material.Metal, false)
	LobbyKit.Part(model, "Cradle", Vector3.new(1, 0.2, 1), CFrame.new(base + Vector3.new(0, 5, 0)) * CFrame.Angles(0, math.rad(45), 0), C.Gold, Enum.Material.Metal, false)
	local gem = LobbyKit.Part(model, "Gem", Vector3.new(0.7, 1.3, 0.7), CFrame.new(base + Vector3.new(0, 5.9, 0)) * CFrame.Angles(0, math.rad(45), 0), color, Enum.Material.Neon, false)
	LobbyKit.Light(gem, color, 12, 1.4)
	LobbyKit.Animate(gem, { Spin = 30, Bob = 0.15, BobSpeed = 0.4, Phase = (base.X + base.Z) % 1 })
	return model
end

--------------------------------------------------------------------------------
-- Op de grond
--------------------------------------------------------------------------------

-- Een pad van wit steen met twee gloeiende randen, van `from` naar `to` (op hoogte y).
function LobbyKit.GlowPath(parent: Instance, from: Vector3, to: Vector3, width: number, y: number, glow: Color3): Model?
	local a = Vector3.new(from.X, y, from.Z)
	local b = Vector3.new(to.X, y, to.Z)
	local length = (b - a).Magnitude
	if length < 0.1 then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "GlowPath"
	model.Parent = parent
	local frame = CFrame.lookAt((a + b) / 2, b)
	LobbyKit.Part(model, "Path", Vector3.new(width, 0.2, length), frame, C.Stone, Enum.Material.Marble)
	for _, side in ipairs({ -1, 1 }) do
		LobbyKit.Part(model, "Edge", Vector3.new(0.3, 0.22, length), frame * CFrame.new(side * (width / 2 + 0.1), 0.01, 0), glow, Enum.Material.Neon, false)
	end
	return model
end

-- Gloeiende cirkels op de grond (twee ringen met een klein verschil).
function LobbyKit.RuneCircle(parent: Instance, center: Vector3, radius: number, color: Color3): Model
	local model = Instance.new("Model")
	model.Name = "RuneCircle"
	model.Parent = parent
	LobbyKit.Disc(model, "Outer", center + Vector3.new(0, 0.12, 0), radius, 0.06, color, Enum.Material.Neon, false)
	LobbyKit.Disc(model, "Gap", center + Vector3.new(0, 0.14, 0), radius - 0.35, 0.06, C.Night, Enum.Material.Slate, false)
	LobbyKit.Disc(model, "Inner", center + Vector3.new(0, 0.16, 0), radius - 0.9, 0.06, color, Enum.Material.Neon, false)
	LobbyKit.Disc(model, "Inside", center + Vector3.new(0, 0.18, 0), radius - 1.2, 0.06, C.Stone, Enum.Material.Marble, false)
	return model
end

--------------------------------------------------------------------------------
-- Borden
--------------------------------------------------------------------------------

-- Tekst op de voorkant van een onderdeel (de kant waar CFrame naar kijkt).
local function surfaceText(part: BasePart, title: string, subtitle: string?, color: Color3): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Text"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui.Parent = part
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.BackgroundTransparency = 1
	titleLabel.Size = UDim2.fromScale(1, if subtitle then 0.62 else 1)
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.TextScaled = true
	titleLabel.TextColor3 = color
	titleLabel.TextStrokeColor3 = Color3.fromRGB(20, 12, 34)
	titleLabel.TextStrokeTransparency = 0
	titleLabel.Text = title
	titleLabel.Parent = gui
	if subtitle then
		local sub = Instance.new("TextLabel")
		sub.Name = "Subtitle"
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromScale(0.05, 0.62)
		sub.Size = UDim2.fromScale(0.9, 0.32)
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.TextColor3 = C.White
		sub.Text = subtitle
		sub.Parent = gui
	end
	return gui
end

-- Een bord met een gouden lijst. cframe = midden van het bord, voorkant naar de lezer.
function LobbyKit.Sign(parent: Instance, cframe: CFrame, width: number, height: number, title: string, subtitle: string?, color: Color3?): Model
	local model = Instance.new("Model")
	model.Name = "Sign"
	model.Parent = parent
	LobbyKit.Part(model, "Frame", Vector3.new(width + 0.5, height + 0.5, 0.4), cframe * CFrame.new(0, 0, 0.12), C.Gold, Enum.Material.Metal)
	local board = LobbyKit.Part(model, "Board", Vector3.new(width, height, 0.3), cframe * CFrame.new(0, 0, -0.05), C.Night, Enum.Material.SmoothPlastic)
	surfaceText(board, title, subtitle, color or C.Gold)
	model.PrimaryPart = board
	return model
end

-- Een wegwijzer: paal met bordjes. entries = { { Text, Yaw (graden), Color } }.
function LobbyKit.Signpost(parent: Instance, base: Vector3, entries: { { any } }): Model
	local model = Instance.new("Model")
	model.Name = "Signpost"
	model.Parent = parent
	LobbyKit.Part(model, "Foot", Vector3.new(1.6, 0.5, 1.6), CFrame.new(base + Vector3.new(0, 0.25, 0)), C.Stone, Enum.Material.Marble)
	LobbyKit.Column(model, "Post", base + Vector3.new(0, 0.5, 0), 0.25, 6.2, C.Gold, Enum.Material.Metal)
	for index, entry in ipairs(entries) do
		local text, yaw, color = entry[1], entry[2], entry[3]
		local y = 6.2 - (index - 1) * 1.15
		-- Het bordje steekt uit in de richting `yaw` en is van beide kanten te lezen.
		local frame = CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(1.9, 0, 0)
		local arrow = LobbyKit.Part(model, "Arrow", Vector3.new(3.4, 0.9, 0.25), frame, C.Night, Enum.Material.SmoothPlastic)
		LobbyKit.Part(model, "ArrowTip", Vector3.new(0.65, 0.65, 0.26), frame * CFrame.new(1.7, 0, 0) * CFrame.Angles(0, 0, math.rad(45)), color, Enum.Material.Neon, false)
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			gui.LightInfluence = 0
			gui.Parent = arrow
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextColor3 = color
			label.Text = text
			label.Parent = gui
		end
	end
	return model
end

-- Een ranglijstbord. Geeft het model en de tekstvakken terug: Title en Rows (1..rows).
function LobbyKit.Board(parent: Instance, cframe: CFrame, title: string, color: Color3, rows: number): (Model, TextLabel, { TextLabel })
	local model = Instance.new("Model")
	model.Name = "Leaderboard"
	model.Parent = parent
	local width, height = 9, 11
	-- Twee poten en een kristal erboven.
	for _, side in ipairs({ -1, 1 }) do
		LobbyKit.Part(model, "Leg", Vector3.new(0.8, height + 2, 0.8), cframe * CFrame.new(side * (width / 2 + 0.2), -1, 0.2), C.Stone, Enum.Material.Marble)
	end
	-- Achterkant van wit steen, voorkant donker met een gloeiende rand.
	LobbyKit.Part(model, "Back", Vector3.new(width + 0.8, height + 0.8, 0.5), cframe * CFrame.new(0, 0, 0.3), C.Stone, Enum.Material.Marble)
	local board = LobbyKit.Part(model, "Board", Vector3.new(width, height, 0.3), cframe * CFrame.new(0, 0, -0.05), C.Night, Enum.Material.SmoothPlastic)
	for _, edge in ipairs({ { 0, height / 2 + 0.15, width + 0.6, 0.3 }, { 0, -height / 2 - 0.15, width + 0.6, 0.3 }, { width / 2 + 0.15, 0, 0.3, height }, { -width / 2 - 0.15, 0, 0.3, height } }) do
		LobbyKit.Part(model, "Edge", Vector3.new(edge[3], edge[4], 0.35), cframe * CFrame.new(edge[1], edge[2], -0.05), color, Enum.Material.Neon, false)
	end
	local gem = LobbyKit.Part(model, "Gem", Vector3.new(1, 1.8, 1), cframe * CFrame.new(0, height / 2 + 1.8, 0.1) * CFrame.Angles(0, math.rad(45), 0), color, Enum.Material.Neon, false)
	LobbyKit.Light(gem, color, 12, 1.2)
	LobbyKit.Animate(gem, { Spin = 50, Bob = 0.2, BobSpeed = 0.5 })

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Board"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = board
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.BackgroundTransparency = 1
	titleLabel.Position = UDim2.fromScale(0.05, 0.02)
	titleLabel.Size = UDim2.fromScale(0.9, 0.12)
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.TextScaled = true
	titleLabel.TextColor3 = color
	titleLabel.TextStrokeTransparency = 0
	titleLabel.TextStrokeColor3 = Color3.fromRGB(20, 12, 34)
	titleLabel.Text = title
	titleLabel.Parent = gui
	local list = {}
	for index = 1, rows do
		local row = Instance.new("TextLabel")
		row.Name = "Row" .. index
		row.BackgroundColor3 = if index % 2 == 0 then Color3.fromRGB(58, 46, 100) else Color3.fromRGB(48, 38, 86)
		row.BorderSizePixel = 0
		row.Position = UDim2.fromScale(0.05, 0.16 + (index - 1) * 0.082)
		row.Size = UDim2.fromScale(0.9, 0.075)
		row.Font = Enum.Font.GothamBold
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if index == 1 then C.Gold elseif index <= 3 then C.White else Color3.fromRGB(205, 200, 225)
		row.Text = ""
		row.Parent = gui
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0.03, 0)
		padding.PaddingRight = UDim.new(0.03, 0)
		padding.PaddingTop = UDim.new(0.12, 0)
		padding.PaddingBottom = UDim.new(0.12, 0)
		padding.Parent = row
		table.insert(list, row)
	end
	model.PrimaryPart = board
	return model, titleLabel, list
end

--------------------------------------------------------------------------------
-- Poort / portaal
--------------------------------------------------------------------------------

-- Een poort van twee kristalzuilen met een boog van steen en goud.
-- cframe = midden onderaan, voorkant naar de lezer. Geeft het model en het "Veld" terug
-- (het gloeiende vlak in de poort; nil als glowColor nil is).
function LobbyKit.Arch(parent: Instance, cframe: CFrame, width: number, height: number, glowColor: Color3?, accent: Color3): (Model, Part?)
	local model = Instance.new("Model")
	model.Name = "Arch"
	model.Parent = parent
	local half = width / 2
	for _, side in ipairs({ -1, 1 }) do
		local foot = cframe * CFrame.new(side * (half + 0.9), 0, 0)
		LobbyKit.Part(model, "Base", Vector3.new(2.8, 1.2, 2.8), foot * CFrame.new(0, 0.6, 0), C.Stone, Enum.Material.Marble)
		LobbyKit.Part(model, "Column", Vector3.new(1.8, height - 1.2, 1.8), foot * CFrame.new(0, 1.2 + (height - 1.2) / 2, 0), C.Stone, Enum.Material.Marble)
		LobbyKit.Part(model, "Inlay", Vector3.new(0.4, height - 3, 1.9), foot * CFrame.new(-side * 0.72, 1.2 + (height - 1.2) / 2, 0), accent, Enum.Material.Neon, false)
		-- Een kristal dat schuin tegen de zuil groeit.
		local crystalBase = (foot * CFrame.new(side * 1.6, 0, 0.6)).Position
		LobbyKit.Crystal(model, crystalBase, height * 0.45, 0.9, accent, 18, if side < 0 then 90 else -90, false)
	end
	-- De boog: stukjes steen langs een halve cirkel.
	local segments = 7
	local radius = half + 0.9
	for index = 0, segments do
		local angle = math.pi * index / segments
		local x = math.cos(angle) * radius
		local y = height + math.sin(angle) * radius * 0.55
		local piece = cframe * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, angle - math.pi / 2)
		LobbyKit.Part(model, "ArchStone", Vector3.new(radius * math.pi / segments + 0.4, 1.6, 2), piece, C.Stone, Enum.Material.Marble)
		LobbyKit.Part(model, "ArchTrim", Vector3.new(radius * math.pi / segments + 0.45, 0.3, 2.1), piece * CFrame.new(0, -0.85, 0), C.Gold, Enum.Material.Metal, false)
	end
	-- Sluitsteen: een kristal bovenop.
	local keystone = LobbyKit.Part(model, "Keystone", Vector3.new(1.4, 2.4, 1.4), cframe * CFrame.new(0, height + radius * 0.55 + 1.6, 0) * CFrame.Angles(0, math.rad(45), 0), accent, Enum.Material.Neon, false)
	LobbyKit.Light(keystone, accent, 14, 1.4)
	LobbyKit.Animate(keystone, { Spin = 35, Bob = 0.3, BobSpeed = 0.4 })

	local field = nil
	if glowColor then
		field = LobbyKit.Part(model, "Field", Vector3.new(width, height + radius * 0.4, 0.25), cframe * CFrame.new(0, (height + radius * 0.4) / 2, 0), glowColor, Enum.Material.Neon, false)
		field.Transparency = 0.35
	end
	return model, field
end

--------------------------------------------------------------------------------
-- Gebouwen
--------------------------------------------------------------------------------

-- Een ronde toren met verdiepingen, ramen die gloeien en een kristalspits.
-- base = midden onderaan. doorYaw = richting van de deur (graden, 0 = naar -Z).
function LobbyKit.Tower(parent: Instance, base: Vector3, radius: number, height: number, accent: Color3, doorYaw: number): Model
	local model = Instance.new("Model")
	model.Name = "Tower"
	model.Parent = parent
	LobbyKit.Column(model, "Foundation", base, radius + 1.2, 1.2, C.StoneDark, Enum.Material.Marble)
	LobbyKit.Column(model, "Body", base + Vector3.new(0, 1.2, 0), radius, height - 1.2, C.Stone, Enum.Material.Marble)
	-- Gouden banden tussen de verdiepingen.
	local floors = 3
	for floor = 1, floors do
		local y = 1.2 + (height - 1.2) * floor / (floors + 0.3)
		LobbyKit.Column(model, "Band", base + Vector3.new(0, y, 0), radius + 0.25, 0.5, C.Gold, Enum.Material.Metal, false)
	end
	-- Ramen: per verdieping een ring van gloeiende vensters.
	local windows = 8
	for floor = 0, floors - 1 do
		local y = 1.2 + (height - 1.2) * (floor + 0.55) / (floors + 0.3)
		for index = 1, windows do
			local angle = index * 360 / windows + floor * (180 / windows)
			if not (floor == 0 and math.abs(((angle - doorYaw + 180) % 360) - 180) < 30) then
				local frame = CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, math.rad(angle), 0) * CFrame.new(0, 0, -radius + 0.15)
				LobbyKit.Part(model, "Window", Vector3.new(1.3, 2.4, 0.4), frame, accent, Enum.Material.Neon, false)
				LobbyKit.Part(model, "WindowArch", Vector3.new(1.7, 0.35, 0.5), frame * CFrame.new(0, 1.3, 0), C.Gold, Enum.Material.Metal, false)
			end
		end
	end
	-- Deur.
	local door = CFrame.new(base) * CFrame.Angles(0, math.rad(doorYaw), 0) * CFrame.new(0, 0, -radius + 0.1)
	LobbyKit.Part(model, "Door", Vector3.new(3, 5, 0.4), door * CFrame.new(0, 3.7, 0), C.Night, Enum.Material.SmoothPlastic, false)
	LobbyKit.Part(model, "DoorGlow", Vector3.new(2.4, 4.4, 0.42), door * CFrame.new(0, 3.5, -0.02), accent, Enum.Material.Neon, false).Transparency = 0.55
	LobbyKit.Part(model, "DoorArch", Vector3.new(3.8, 0.6, 0.7), door * CFrame.new(0, 6.4, 0), C.Gold, Enum.Material.Metal, false)
	-- Dak: drie ringen die smaller worden, dan een spits van kristal.
	local roofY = height
	for step = 0, 2 do
		local r = radius + 0.8 - step * (radius * 0.33)
		LobbyKit.Column(model, "Roof", base + Vector3.new(0, roofY + step * 1.6, 0), math.max(r, 1), 1.6, C.Roof, Enum.Material.SmoothPlastic)
		LobbyKit.Column(model, "RoofTrim", base + Vector3.new(0, roofY + step * 1.6, 0), math.max(r, 1) + 0.15, 0.3, C.Gold, Enum.Material.Metal, false)
	end
	local spireBase = base + Vector3.new(0, roofY + 4.8, 0)
	LobbyKit.Crystal(model, spireBase, radius * 1.1, radius * 0.38, accent, 0, 0, true)
	local floater = LobbyKit.Part(model, "Floater", Vector3.new(1.2, 2.2, 1.2), CFrame.new(spireBase + Vector3.new(0, radius * 1.1 + 3.5, 0)) * CFrame.Angles(0, math.rad(45), 0), accent, Enum.Material.Neon, false)
	LobbyKit.Animate(floater, { Spin = 45, Bob = 0.6, BobSpeed = 0.35 })
	LobbyKit.Particles(floater, accent, 4, 1.2, 0.35)
	return model
end

-- Een open hal: achterwand, zijwanden, zuilen aan de voorkant, dak met een glazen lichtstrook.
-- cframe = midden onderaan, voorkant (de open kant) naar de lezer.
function LobbyKit.Hall(parent: Instance, cframe: CFrame, width: number, depth: number, height: number, accent: Color3): Model
	local model = Instance.new("Model")
	model.Name = "Hall"
	model.Parent = parent
	LobbyKit.Part(model, "Floor", Vector3.new(width + 2, 0.6, depth + 2), cframe * CFrame.new(0, 0.3, 0), C.StoneDark, Enum.Material.Marble)
	LobbyKit.Part(model, "Back", Vector3.new(width, height, 1), cframe * CFrame.new(0, height / 2 + 0.6, depth / 2), C.Stone, Enum.Material.Marble)
	for _, side in ipairs({ -1, 1 }) do
		LobbyKit.Part(model, "Side", Vector3.new(1, height, depth), cframe * CFrame.new(side * width / 2, height / 2 + 0.6, 0), C.Stone, Enum.Material.Marble)
	end
	-- Zuilen aan de open voorkant.
	local columns = 4
	for index = 0, columns - 1 do
		local x = -width / 2 + width * index / (columns - 1)
		local foot = (cframe * CFrame.new(x, 0.6, -depth / 2)).Position
		LobbyKit.Column(model, "FrontColumn", foot, 0.7, height, C.Stone, Enum.Material.Marble)
		LobbyKit.Column(model, "ColumnBand", foot + Vector3.new(0, height * 0.6, 0), 0.8, 0.3, C.Gold, Enum.Material.Metal, false)
	end
	-- Lichtstrook in de achterwand.
	LobbyKit.Part(model, "BackGlow", Vector3.new(width - 3, 0.5, 0.2), cframe * CFrame.new(0, height * 0.75, depth / 2 - 0.55), accent, Enum.Material.Neon, false)
	-- Dak met overstek, gouden rand en een glazen strook in het midden.
	local roof = cframe * CFrame.new(0, height + 0.6, 0)
	LobbyKit.Part(model, "Roof", Vector3.new(width + 3, 1, depth + 3), roof * CFrame.new(0, 0.5, 0), C.Roof, Enum.Material.SmoothPlastic)
	LobbyKit.Part(model, "RoofTrim", Vector3.new(width + 3.3, 0.35, depth + 3.3), roof * CFrame.new(0, 0, 0), C.Gold, Enum.Material.Metal, false)
	local skylight = LobbyKit.Part(model, "Skylight", Vector3.new(width - 4, 0.3, depth - 3), roof * CFrame.new(0, 1.1, 0), accent, Enum.Material.Glass, false)
	skylight.Transparency = 0.3
	-- Kristallen op het dak.
	for _, x in ipairs({ -width / 2 + 1, width / 2 - 1 }) do
		local p = (roof * CFrame.new(x, 1, depth / 2)).Position
		LobbyKit.Crystal(model, p, 4.5, 1.1, accent, 0, 0, true)
	end
	return model
end

-- Een zwevend eilandje: schijf gras op een rotspunt, met hangende kristallen.
function LobbyKit.FloatingPlatform(parent: Instance, center: Vector3, radius: number, accent: Color3, random: Random): Model
	local model = Instance.new("Model")
	model.Name = "FloatingPlatform"
	model.Parent = parent
	LobbyKit.Disc(model, "Top", center, radius, 0.8, C.Grass, Enum.Material.Grass, false)
	local rock = LobbyKit.Part(model, "Rock", Vector3.new(radius * 1.7, radius * 1.3, radius * 1.7), CFrame.new(center - Vector3.new(0, radius * 0.5, 0)), C.Rock, Enum.Material.Rock, false)
	rock.Shape = Enum.PartType.Ball
	for index = 1, 3 do
		local angle = random:NextNumber(0, math.pi * 2)
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * 0.45
		local length = random:NextNumber(1.5, 3) * radius * 0.5
		LobbyKit.Part(model, "HangingCrystal", Vector3.new(0.8, length, 0.8), CFrame.new(center + offset - Vector3.new(0, radius * 0.9 + length / 2, 0)) * CFrame.Angles(0, angle, 0), accent, Enum.Material.Neon, false)
	end
	LobbyKit.Crystal(model, center + Vector3.new(0, 0.4, 0), radius * 0.9, radius * 0.25, accent, random:NextNumber(-8, 8), random:NextNumber(0, 90), false)
	return model
end

-- Een beeld van een Guardian op een sokkel. template = model uit
-- ReplicatedStorage > GuardianTemplates (nil = alleen de sokkel met een kristal).
function LobbyKit.Statue(parent: Instance, base: Vector3, facing: Vector3, template: Instance?, accent: Color3): Model
	local model = Instance.new("Model")
	model.Name = "Statue"
	model.Parent = parent
	local look = CFrame.lookAt(base, Vector3.new(facing.X, base.Y, facing.Z))
	LobbyKit.Part(model, "Pedestal", Vector3.new(3.2, 1.6, 3.2), look * CFrame.new(0, 0.8, 0), C.Stone, Enum.Material.Marble)
	LobbyKit.Part(model, "PedestalTrim", Vector3.new(3.4, 0.3, 3.4), look * CFrame.new(0, 1.6, 0), C.Gold, Enum.Material.Metal, false)
	LobbyKit.Part(model, "Glow", Vector3.new(3.42, 0.15, 3.42), look * CFrame.new(0, 0.2, 0), accent, Enum.Material.Neon, false)
	if template and template:IsA("Model") then
		local figure = template:Clone()
		for _, descendant in ipairs(figure:GetDescendants()) do
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = false
				descendant.CanQuery = false
				descendant.CanTouch = false
			elseif descendant:IsA("Script") or descendant:IsA("LocalScript") then
				descendant:Destroy()
			end
		end
		-- Onderkant van het model precies op de sokkel; de voorkant (LookVector) naar `facing`.
		local box, size = figure:GetBoundingBox()
		local pivotAboveBottom = figure:GetPivot().Position.Y - (box.Position.Y - size.Y / 2)
		figure:PivotTo(look * CFrame.new(0, 1.75 + pivotAboveBottom, 0))
		figure.Name = "Figure"
		figure.Parent = model
	else
		LobbyKit.Crystal(model, (look * CFrame.new(0, 1.7, 0)).Position, 3, 1, accent, 0, 0, true)
	end
	return model
end

return LobbyKit
