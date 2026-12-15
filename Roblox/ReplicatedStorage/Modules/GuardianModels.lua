--[[
	GuardianModels
	Plek in Studio: ReplicatedStorage > Modules > GuardianModels (ModuleScript)

	Zoekt het model van een Guardian (Fase A stap 2). Server en client gebruiken allebei deze
	module, dus iedereen ziet hetzelfde.

	Volgorde:
	1. Het model van het gevraagde evolutiestadium in ReplicatedStorage > GuardianTemplates,
	   bijvoorbeeld "Kael_Awakened" (of de ModelName in GuardianConfig > Evolution).
	2. Het basismodel (GuardianConfig > ModelName, standaard het Guardian-ID).
	3. Een placeholder: een kristalfiguur in de kleuren van de rarity en het element. Zo werkt
	   een nieuwe Guardian (plaatsen, schermen) al voordat zijn model klaar is.

	Een nieuw model toevoegen = een Model met de juiste naam in GuardianTemplates zetten.
	Er hoeft geen code te veranderen. Een model heeft nodig:
	- PrimaryPart (de onderkant/het midden van de Guardian)
	- optioneel een Part "Muzzle": daar komen de schoten vandaan
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuardianConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GuardianConfig"))

local GuardianModels = {}

local TEMPLATES_FOLDER = "GuardianTemplates"
local placeholders: { [string]: Model } = {}

local function templatesFolder(): Instance?
	return ReplicatedStorage:FindFirstChild(TEMPLATES_FOLDER)
end

local function findModel(name: string?): Model?
	local folder = templatesFolder()
	if not folder or type(name) ~= "string" then
		return nil
	end
	local found = folder:FindFirstChild(name)
	if found and found:IsA("Model") then
		return found
	end
	return nil
end

local function part(model: Model, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local newPart = Instance.new("Part")
	newPart.Name = name
	newPart.Size = size
	newPart.CFrame = cframe
	newPart.Color = color
	newPart.Material = material
	newPart.Anchored = true
	newPart.CanCollide = false
	newPart.CastShadow = false
	newPart.TopSurface = Enum.SurfaceType.Smooth
	newPart.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		newPart.Shape = shape
	end
	newPart.Parent = model
	return newPart
end

-- Een eenvoudige kristalfiguur (ongeveer 3 x 5,6 x 3 studs, net als de andere modellen).
local function buildPlaceholder(guardianId: string): Model
	local rarity = GuardianConfig.GetRarity(guardianId)
	local elements = GuardianConfig.GetElements(guardianId)
	local bodyColor = if rarity then rarity.Color else Color3.fromRGB(200, 200, 205)
	local coreColor = if elements[1] then elements[1].Color else Color3.fromRGB(150, 230, 255)

	local model = Instance.new("Model")
	model.Name = GuardianConfig.GetModelName(guardianId)
	model:SetAttribute("Placeholder", true)
	model:SetAttribute("GuardianId", guardianId)

	local root = part(model, "Root", Vector3.new(3, 0.4, 3), CFrame.new(0, 0.2, 0), Color3.fromRGB(60, 50, 80), Enum.Material.Slate, Enum.PartType.Cylinder)
	root.CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90))
	root.Size = Vector3.new(0.4, 3, 3)
	part(model, "Body", Vector3.new(1.6, 3.2, 1.6), CFrame.new(0, 2.0, 0) * CFrame.Angles(0, math.rad(45), 0), bodyColor, Enum.Material.Glass)
	part(model, "Core", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 2.4, -0.55) * CFrame.Angles(math.rad(45), 0, math.rad(45)), coreColor, Enum.Material.Neon)
	part(model, "Head", Vector3.new(1.1, 1.1, 1.1), CFrame.new(0, 4.3, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), bodyColor, Enum.Material.Glass)
	part(model, "ShardLeft", Vector3.new(0.5, 1.6, 0.5), CFrame.new(-1.15, 2.6, 0) * CFrame.Angles(0, 0, math.rad(20)), coreColor, Enum.Material.Neon)
	part(model, "ShardRight", Vector3.new(0.5, 1.6, 0.5), CFrame.new(1.15, 2.6, 0) * CFrame.Angles(0, 0, math.rad(-20)), coreColor, Enum.Material.Neon)
	local muzzle = part(model, "Muzzle", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 4.3, -0.9), coreColor, Enum.Material.Neon)
	muzzle.Transparency = 1
	model.PrimaryPart = root
	return model
end

-- Geeft het model (de template, niet kopiëren!) voor een Guardian. Nooit nil voor een
-- bestaande Guardian. stageId = evolutiestadium (nil = basis). variantId wordt in Fase C gebruikt.
function GuardianModels.GetTemplate(guardianId: string, stageId: string?, variantId: string?): Model?
	if not GuardianConfig.Guardians[guardianId] then
		return nil
	end
	if stageId then
		local stage = GuardianConfig.GetStage(guardianId, stageId)
		local staged = stage and stage.Id == stageId and findModel(stage.ModelName)
		if staged then
			return staged
		end
	end
	local base = findModel(GuardianConfig.GetModelName(guardianId))
	if base then
		return base
	end
	local cached = placeholders[guardianId]
	if not cached then
		cached = buildPlaceholder(guardianId)
		placeholders[guardianId] = cached
	end
	return cached
end

-- True als de Guardian (in dit stadium) een echt model heeft, geen placeholder.
function GuardianModels.HasModel(guardianId: string, stageId: string?): boolean
	local template = GuardianModels.GetTemplate(guardianId, stageId)
	return template ~= nil and template:GetAttribute("Placeholder") ~= true
end

-- Overzicht voor de Output: welke Guardians en stadia nog een model missen.
function GuardianModels.ListMissing(): { string }
	local missing = {}
	for _, guardianId in ipairs(GuardianConfig.ButtonOrder) do
		if not findModel(GuardianConfig.GetModelName(guardianId)) then
			table.insert(missing, guardianId)
		end
	end
	return missing
end

return GuardianModels
