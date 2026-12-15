--[[
	UITheme
	Plek in Studio: StarterPlayer > StarterPlayerScripts > UI > UITheme (ModuleScript)

	De vaste stijl van alle schermen (GDD hoofdstuk 15, "Stijl van de UI", v1.4):
	- Panelen van donker glas (paars verloop) met een gouden rand.
	- Dikke, ronde knoppen met een verloop, een donkere rand en een kleine "veer" als je
	  erop drukt of met de muis eroverheen gaat.
	- Titels en grote getallen in een krachtig lettertype (Fredoka One) met een donkere
	  rand, gewone tekst in Gotham.
	- Kristal-icoontjes (een gedraaid vierkantje) voor levens, Essence en Coins: past bij
	  "Gebroken glas en licht" en heeft geen plaatje uit de Creator Store nodig.
	- Korte animaties (maximaal 0,3 s) voor openen, tellen en ploppen.

	Alleen opmaak, geen spellogica. Iedere controller kan deze functies gebruiken:
	    local UITheme = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UITheme"))

	Kleuren aanpassen? Doe het hier, dan verandert het overal tegelijk.
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UITheme = {}

-- Wordt aangeroepen als je op een knop in de stijl klikt (voor het klikgeluid).
-- De SoundController vult dit in; leeg = geen geluid.
UITheme.OnClick = nil :: ((button: GuiButton) -> ())?

UITheme.Colors = {
	PanelTop = Color3.fromRGB(58, 44, 104),
	PanelBottom = Color3.fromRGB(22, 18, 42),
	PanelInner = Color3.fromRGB(34, 28, 62),
	Gold = Color3.fromRGB(255, 205, 90),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(175, 170, 200),
	Outline = Color3.fromRGB(20, 12, 34),
	Good = Color3.fromRGB(90, 230, 130),
	Bad = Color3.fromRGB(255, 95, 95),
	Health = Color3.fromRGB(255, 80, 100),
	Essence = Color3.fromRGB(190, 120, 255),
	Coins = Color3.fromRGB(255, 200, 60),
	Shield = Color3.fromRGB(150, 230, 255),
}

-- Knopkleuren. Een knop kan ook een eigen Color3 krijgen.
UITheme.ButtonColors = {
	Green = Color3.fromRGB(70, 205, 105),
	Gold = Color3.fromRGB(245, 180, 45),
	Red = Color3.fromRGB(225, 70, 75),
	Blue = Color3.fromRGB(70, 145, 245),
	Purple = Color3.fromRGB(150, 95, 245),
	Gray = Color3.fromRGB(100, 98, 128),
	Dark = Color3.fromRGB(52, 44, 84),
}

UITheme.Fonts = {
	Title = Enum.Font.FredokaOne,
	Body = Enum.Font.GothamBold,
	Light = Enum.Font.Gotham,
}

local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

--------------------------------------------------------------------------------
-- Basis: hoeken, randen, verloop
--------------------------------------------------------------------------------

function UITheme.Corner(parent: Instance, radius: number?): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 10)
	corner.Parent = parent
	return corner
end

-- Een rand om een vlak (knop, paneel).
function UITheme.Stroke(parent: Instance, color: Color3?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or UITheme.Colors.Outline
	stroke.Thickness = thickness or 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = parent
	return stroke
end

-- Een rand om de letters van een TextLabel (niet voor knoppen: die hebben al een rand).
function UITheme.TextStroke(label: TextLabel, thickness: number?, color: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or UITheme.Colors.Outline
	stroke.Thickness = thickness or 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	return stroke
end

-- Verloop van boven naar beneden. Het verloop vermenigvuldigt met BackgroundColor3,
-- dus een controller kan BackgroundColor3 later gewoon nog veranderen.
function UITheme.Gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number?): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = rotation or 90
	gradient.Parent = parent
	return gradient
end

-- Maakt een kleur donkerder (amount 0..1).
function UITheme.Darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

-- Maakt een kleur lichter (amount 0..1).
function UITheme.Lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

--------------------------------------------------------------------------------
-- Schaal-animaties (ploppen, veren)
--------------------------------------------------------------------------------

-- Geeft de UIScale van een object (maakt er een als die er nog niet is).
function UITheme.GetScale(object: GuiObject): UIScale
	local scale = object:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = object
	end
	return scale
end

-- Laat een object vanuit klein "ploppen" naar zijn normale grootte.
-- target: de normale schaal (standaard 1; een paneel dat op een klein scherm kleiner is, geeft zijn eigen schaal mee).
function UITheme.Pop(object: GuiObject, target: number?)
	local scale = UITheme.GetScale(object)
	local finalScale = target or 1
	scale.Scale = finalScale * 0.7
	TweenService:Create(scale, POP, { Scale = finalScale }):Play()
end

-- Een kort "tikje": even groter en terug. Voor getallen die veranderen.
function UITheme.Bounce(object: GuiObject, amount: number?)
	local scale = UITheme.GetScale(object)
	scale.Scale = 1 + (amount or 0.15)
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

--------------------------------------------------------------------------------
-- Schermschaal: op een klein scherm wordt de hele HUD in verhouding kleiner
--------------------------------------------------------------------------------

-- Het scherm waarop de HUD op ware grootte staat. Kleiner scherm = kleinere HUD.
local REFERENCE_WIDTH = 1100
local REFERENCE_HEIGHT = 700
local MIN_SCREEN_SCALE = 0.5

-- Geeft de schaal voor het huidige scherm (tussen 0,5 en 1).
function UITheme.ScreenScale(): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 1
	end
	local viewport = camera.ViewportSize
	if viewport.X <= 0 or viewport.Y <= 0 then
		return 1
	end
	return math.clamp(math.min(viewport.X / REFERENCE_WIDTH, viewport.Y / REFERENCE_HEIGHT), MIN_SCREEN_SCALE, 1)
end

-- Maakt een onzichtbare laag over het hele scherm. Alles wat erin staat, wordt op een klein
-- scherm samen kleiner (één UIScale), zodat er genoeg van het veld zichtbaar blijft.
-- Zet je kinderen erin alsof het scherm normaal groot is.
-- topInset: aantal pixels bovenin dat vrij blijft (voor de Roblox-knoppen); die ruimte schaalt niet mee.
function UITheme.ScaledRoot(parent: Instance, name: string, topInset: number?): Frame
	local inset = topInset or 0
	local root = Instance.new("Frame")
	root.Name = name
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	local screenScale = Instance.new("UIScale")
	screenScale.Name = "ScreenScale"
	screenScale.Parent = root

	local function fit()
		local scale = UITheme.ScreenScale()
		screenScale.Scale = scale
		-- De laag is 1/scale keer zo groot en wordt daarna met scale verkleind: precies het scherm.
		root.Position = UDim2.fromOffset(0, inset)
		root.Size = UDim2.new(1 / scale, 0, 1 / scale, -inset / scale)
	end
	fit()

	local viewportConnection: RBXScriptConnection? = nil
	local function watchCamera()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
		end
		fit()
	end
	watchCamera()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)

	root.Parent = parent
	return root
end

--------------------------------------------------------------------------------
-- Panelen en knoppen
--------------------------------------------------------------------------------

-- Geeft een bestaand Frame de stijl van een paneel: donker glas, gouden rand.
function UITheme.StylePanel(frame: Frame, borderColor: Color3?)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = 0.04
	frame.BorderSizePixel = 0
	UITheme.Gradient(frame, UITheme.Colors.PanelTop, UITheme.Colors.PanelBottom)
	UITheme.Corner(frame, 16)
	UITheme.Stroke(frame, borderColor or UITheme.Colors.Gold, 3)
end

-- Een vlak binnen een paneel (kaart, kolom).
function UITheme.StyleInner(frame: GuiObject, borderColor: Color3?)
	frame.BackgroundColor3 = UITheme.Colors.PanelInner
	frame.BackgroundTransparency = 0
	frame.BorderSizePixel = 0
	UITheme.Corner(frame, 12)
	if borderColor then
		UITheme.Stroke(frame, borderColor, 2)
	end
end

-- Geeft een bestaande TextButton de knopstijl, met veer-animaties.
-- color: een naam uit UITheme.ButtonColors of een Color3.
function UITheme.StyleButton(button: TextButton, color: (string | Color3)?)
	local resolved = if typeof(color) == "Color3" then color else UITheme.ButtonColors[color or "Dark"] or UITheme.ButtonColors.Dark
	button.BackgroundColor3 = resolved
	button.BackgroundTransparency = 0
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Font = UITheme.Fonts.Title
	button.TextColor3 = UITheme.Colors.Text
	button.TextStrokeColor3 = UITheme.Colors.Outline
	button.TextStrokeTransparency = 0.2
	-- Bovenkant lichter, onderkant donkerder: de knop lijkt bol.
	UITheme.Gradient(button, Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
	UITheme.Corner(button, 12)
	UITheme.Stroke(button, UITheme.Colors.Outline, 2.5)

	local scale = UITheme.GetScale(button)
	local hovering = false
	local function tweenTo(value: number)
		TweenService:Create(scale, QUICK, { Scale = value }):Play()
	end
	button.MouseEnter:Connect(function()
		hovering = true
		tweenTo(1.05)
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		tweenTo(1)
	end)
	button.MouseButton1Down:Connect(function()
		tweenTo(0.92)
	end)
	button.MouseButton1Up:Connect(function()
		tweenTo(if hovering then 1.05 else 1)
	end)
	button.Activated:Connect(function()
		-- Klikgeluid (de SoundController zet UITheme.OnClick). Zonder handler gebeurt er niets.
		local handler = UITheme.OnClick
		if handler then
			pcall(handler, button)
		end
	end)
end

-- Maakt een nieuwe knop in de stijl.
function UITheme.Button(parent: Instance, text: string, color: (string | Color3)?, textSize: number?): TextButton
	local button = Instance.new("TextButton")
	button.Text = text
	button.TextSize = textSize or 18
	button.TextWrapped = true
	UITheme.StyleButton(button, color)
	button.Parent = parent
	return button
end

--------------------------------------------------------------------------------
-- Tekst
--------------------------------------------------------------------------------

-- Een titel of groot getal: krachtig lettertype met een donkere rand.
function UITheme.Title(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = UITheme.Fonts.Title
	label.TextSize = size
	label.TextColor3 = color or UITheme.Colors.Text
	label.TextWrapped = true
	label.Text = text
	UITheme.TextStroke(label, if size >= 28 then 3 else 2)
	label.Parent = parent
	return label
end

-- Gewone tekst (uitleg, stats).
function UITheme.Text(parent: Instance, text: string, size: number, color: Color3?, font: Enum.Font?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = font or UITheme.Fonts.Body
	label.TextSize = size
	label.TextColor3 = color or UITheme.Colors.Text
	label.TextWrapped = true
	label.Text = text
	label.Parent = parent
	return label
end

--------------------------------------------------------------------------------
-- Iconen, pillen en balken
--------------------------------------------------------------------------------

-- Een kristal-icoon: een gedraaid vierkantje met een verloop en een lichte rand.
function UITheme.Crystal(parent: Instance, color: Color3, size: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Crystal"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = parent

	local gem = Instance.new("Frame")
	gem.Name = "Gem"
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Position = UDim2.fromScale(0.5, 0.5)
	gem.Size = UDim2.fromScale(0.7, 0.7)
	gem.Rotation = 45
	gem.BackgroundColor3 = Color3.new(1, 1, 1)
	gem.BorderSizePixel = 0
	gem.Parent = holder
	UITheme.Gradient(gem, UITheme.Lighten(color, 0.45), UITheme.Darken(color, 0.25), 45)
	UITheme.Corner(gem, math.max(2, math.floor(size / 8)))
	UITheme.Stroke(gem, UITheme.Colors.Outline, 2)
	return holder
end

-- Een pil: donker afgerond vlak met een kristal links en een getal ernaast.
-- Geeft het vlak en het label terug.
function UITheme.Pill(parent: Instance, iconColor: Color3, width: number, height: number?): (Frame, TextLabel)
	local h = height or 40
	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromOffset(width, h)
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	pill.BorderSizePixel = 0
	pill.Parent = parent
	UITheme.Gradient(pill, UITheme.Colors.PanelTop, UITheme.Colors.PanelBottom)
	UITheme.Corner(pill, math.floor(h / 2))
	UITheme.Stroke(pill, UITheme.Colors.Outline, 2.5)

	local icon = UITheme.Crystal(pill, iconColor, h + 8)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.new(0, 8, 0.5, 0)

	local label = UITheme.Title(pill, "", math.floor(h * 0.55), UITheme.Colors.Text)
	label.Name = "Value"
	label.Position = UDim2.fromOffset(h - 2, 0)
	label.Size = UDim2.new(1, -h - 8, 1, 0)
	label.TextXAlignment = Enum.TextXAlignment.Left
	return pill, label
end

-- Een voortgangsbalk. Geeft een tabel met Frame, Fill, Label en Set(fractie, tekst, kleur?).
function UITheme.Bar(parent: Instance, color: Color3, width: number, height: number)
	local back = Instance.new("Frame")
	back.Size = UDim2.fromOffset(width, height)
	back.BackgroundColor3 = UITheme.Colors.PanelBottom
	back.BackgroundTransparency = 0.1
	back.BorderSizePixel = 0
	back.ClipsDescendants = false
	back.Parent = parent
	UITheme.Corner(back, math.floor(height / 2))
	UITheme.Stroke(back, UITheme.Colors.Outline, 2.5)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	UITheme.Corner(fill, math.floor(height / 2))
	UITheme.Gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 175))

	local label = UITheme.Title(back, "", math.max(12, math.floor(height * 0.62)))
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = 3

	local bar = { Frame = back, Fill = fill, Label = label }
	function bar.Set(fraction: number, text: string?, newColor: Color3?)
		local clamped = math.clamp(if fraction == fraction then fraction else 0, 0, 1)
		TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(clamped, 1) }):Play()
		fill.Visible = clamped > 0.001
		if newColor then
			fill.BackgroundColor3 = newColor
		end
		if text then
			label.Text = text
		end
	end
	return bar
end

--------------------------------------------------------------------------------
-- Getallen die optellen
--------------------------------------------------------------------------------

-- Laat een getal in een label snel naar de nieuwe waarde lopen (0,4 s).
-- format: bijvoorbeeld "%d" of "+%d Coins" (de eerste keer bepaalt het formaat).
-- instant = true: meteen op de waarde zetten, zonder optellen.
local counters: { [TextLabel]: { Value: NumberValue, Connection: RBXScriptConnection } } = {}
function UITheme.CountTo(label: TextLabel, target: number, format: string?, instant: boolean?)
	local pattern = format or "%d"
	local counter = counters[label]
	if not counter then
		local value = Instance.new("NumberValue")
		value.Value = target
		local entry = { Value = value, Connection = nil :: any }
		entry.Connection = value.Changed:Connect(function(newValue)
			label.Text = string.format(pattern, math.floor(newValue + 0.5))
		end)
		label.Destroying:Connect(function()
			entry.Connection:Disconnect()
			value:Destroy()
			counters[label] = nil
		end)
		counters[label] = entry
		label.Text = string.format(pattern, math.floor(target + 0.5))
		return
	end
	if instant then
		-- Een lopende tween stoppen door een korte tween naar dezelfde waarde.
		TweenService:Create(counter.Value, TweenInfo.new(0), { Value = target }):Play()
		counter.Value.Value = target
		return
	end
	TweenService:Create(counter.Value, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = target }):Play()
end

--------------------------------------------------------------------------------
-- 3D-model in een kaart
--------------------------------------------------------------------------------

-- Het kader om alleen de zichtbare onderdelen van een model. Onzichtbare hulponderdelen
-- (Root, Muzzle) tellen niet mee: staat zo'n onderdeel ver weg, dan wordt het model anders
-- een stipje. Geeft nil als er niets zichtbaars is.
local function visibleBounds(model: Model): (Vector3?, Vector3?)
	local minimum, maximum
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant.Transparency < 0.99 then
			local half = descendant.Size / 2
			for _, x in ipairs({ -1, 1 }) do
				for _, y in ipairs({ -1, 1 }) do
					for _, z in ipairs({ -1, 1 }) do
						local corner = descendant.CFrame:PointToWorldSpace(Vector3.new(half.X * x, half.Y * y, half.Z * z))
						minimum = if minimum then minimum:Min(corner) else corner
						maximum = if maximum then maximum:Max(corner) else corner
					end
				end
			end
		end
	end
	if not minimum then
		return nil, nil
	end
	return (minimum + maximum) / 2, maximum - minimum
end

-- Toont een kopie van een model (bijvoorbeeld uit GuardianTemplates) in een ViewportFrame,
-- schuin van voren. Geeft het ViewportFrame terug. Zonder model blijft het leeg.
function UITheme.ModelView(parent: Instance, template: Instance?): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "ModelView"
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(190, 185, 210)
	viewport.LightColor = Color3.fromRGB(255, 245, 225)
	viewport.LightDirection = Vector3.new(-0.6, -1, -0.8)
	viewport.Parent = parent

	if not template or not template:IsA("Model") then
		return viewport
	end
	local model = template:Clone()
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BaseScript") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
		end
	end
	model.Parent = viewport

	local center, boxSize = visibleBounds(model)
	if not center or not boxSize then
		local boxCFrame, size = model:GetBoundingBox()
		center, boxSize = boxCFrame.Position, size
	end
	local pivot = model:GetPivot()
	local direction = (pivot.LookVector * 0.85 + pivot.RightVector * 0.45 + Vector3.new(0, 0.35, 0)).Unit
	local biggest = math.max(boxSize.X, boxSize.Y, boxSize.Z)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(center + direction * biggest * 1.55, center)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport
end

return UITheme
