--[[
	GuardianService
	Plek in Studio: ServerScriptService > Services > GuardianService (ModuleScript)

	Taak: Guardians plaatsen, upgraden en verkopen, en hun doelkeuze instellen (GDD hoofdstuk 4 en 16).

	Hoe plaatsen werkt:
	1. De client vraagt via ReplicatedStorage > Remotes > PlaceGuardian:
	   "ik wil Guardian X op deze plek".
	2. De server controleert alles zelf:
	   - is het verzoek geldig (juiste types, geen NaN, niet te vaak)?
	   - is er een potje bezig, en is de speler in de arena?
	   - bestaat de Guardian en zijn model, en zit hij in het team van de speler (DataService)?
	   - is de plek grond (en ligt hij op een PlacementZone, als die map bestaat)?
	   - ligt de plek niet op het pad en niet te dicht bij een andere Guardian?
	   - is de limiet niet bereikt? (per speler, en per Guardian volgens zijn rarity)
	   - heeft de speler genoeg Essence?
	3. Pas als alles klopt, betaalt de speler en zet de server de Guardian neer.
	   De client krijgt terug: gelukt (true/false) en een bericht.

	Upgraden, verkopen en doelkeuze gaan via ReplicatedStorage > Remotes > GuardianAction
	(actie, Uid van de Guardian, extra). Ook daar controleert de server alles: is het jouw
	Guardian, is er een potje bezig, heb je genoeg Essence, bestaat het pad.

	Guardians staan in Workspace > ActiveGuardians. Ze zijn helemaal anchored en
	botsen nergens mee. Het aanvallen zit in de CombatService.
	Ieder model heeft attributen die de client kan lezen: Uid, GuardianId, OwnerUserId,
	Level (upgrade in het potje), GuardianLevel (blijvend level, geeft +1,2% per level),
	Path, TargetMode, Invested, PlacedWave.

	PlacementZones: maak je later een map Workspace > PlacementZones met Parts, dan mag
	je alleen nog op die Parts plaatsen. Zonder die map mag het overal op de grond.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local GuardianConfig = require(ModulesFolder:WaitForChild("GuardianConfig"))
local GuardianModels = require(ModulesFolder:WaitForChild("GuardianModels"))
local ProfileConfig = require(ModulesFolder:WaitForChild("ProfileConfig"))
local Signal = require(ModulesFolder:WaitForChild("Util"):WaitForChild("Signal"))

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local EnemyService = require(ServicesFolder:WaitForChild("EnemyService"))
local DataService = require(ServicesFolder:WaitForChild("DataService"))
local EssenceService = require(ServicesFolder:WaitForChild("EssenceService"))
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))

local LOG_PREFIX = "[GuardianService]"
local MAX_ID_LENGTH = 50 -- GDD: strings in verzoeken maximaal 50 tekens
local GROUND_RAY_UP = 4 -- studs boven het gekozen punt beginnen met zoeken naar grond
local GROUND_RAY_LENGTH = 12 -- studs naar beneden zoeken
local MAX_GROUND_SNAP = 3 -- de grond mag maximaal zoveel studs van het gekozen punt liggen

local GuardianService = {}

-- Vuurt als een Guardian is geplaatst. Argumenten: player, guardianId, model
GuardianService.GuardianPlaced = Signal.new()

local initialized = false
local guardiansFolder: Folder
local templatesFolder: Instance
local lastRequestTime: { [Player]: number } = {}
local nextUid = 0

-- Alle geplaatste Guardians. Ieder record:
-- { Uid, Model, Owner, OwnerUserId, GuardianId, Level, Path, TargetMode, Invested, PlacedWave,
--   Stats (actuele stats na upgrades), Position (op de grond), Cooldown, Muzzle }
local guardians = {}

-- Per template: hoe hoog het draaipunt (pivot) boven de onderkant van het model zit.
local pivotHeightCache: { [Instance]: number } = {}

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

local function isFiniteNumber(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isValidVector3(value): boolean
	return typeof(value) == "Vector3" and isFiniteNumber(value.X) and isFiniteNumber(value.Y) and isFiniteNumber(value.Z)
end

local function getPivotHeight(template: Model): number
	local cached = pivotHeightCache[template]
	if cached then
		return cached
	end
	local boxCFrame, boxSize = template:GetBoundingBox()
	local bottomY = boxCFrame.Position.Y - boxSize.Y / 2
	local height = template:GetPivot().Position.Y - bottomY
	pivotHeightCache[template] = height
	return height
end

local function countGuardians(player: Player, guardianId: string?): number
	local count = 0
	for _, record in ipairs(guardians) do
		if record.Owner == player and (guardianId == nil or record.GuardianId == guardianId) then
			count += 1
		end
	end
	return count
end

-- Zoekt de grond onder de gekozen plek. Geeft de positie op de grond terug, of nil en een reden.
local function findGround(position: Vector3): (Vector3?, string?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = { guardiansFolder, EnemyService.GetEnemiesFolder() }
	local waypoints = Workspace:FindFirstChild("Waypoints")
	if waypoints then
		table.insert(exclude, waypoints)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude

	local origin = position + Vector3.new(0, GROUND_RAY_UP, 0)
	local result = Workspace:Raycast(origin, Vector3.new(0, -GROUND_RAY_LENGTH, 0), params)
	if not result then
		return nil, "Daar is geen grond."
	end
	if math.abs(result.Position.Y - position.Y) > MAX_GROUND_SNAP then
		return nil, "Daar is geen grond."
	end

	local maxSlope = GuardianConfig.Placement.MaxGroundSlope
	if result.Normal.Y < math.cos(math.rad(maxSlope)) then
		return nil, "De grond is daar te steil."
	end

	if result.Material == Enum.Material.Water then
		return nil, "Je kunt niet in het water plaatsen."
	end
	local lobby = Workspace:FindFirstChild("Lobby")
	if lobby and result.Instance:IsDescendantOf(lobby) then
		return nil, "Je kunt hier niet plaatsen."
	end
	-- Bomen, lantaarns, de Rift en de Rift Anchor van de map: daar past geen Guardian.
	local map = Workspace:FindFirstChild("Map")
	if map and result.Instance:IsDescendantOf(map) then
		return nil, "Daar staat iets in de weg."
	end

	local zones = Workspace:FindFirstChild("PlacementZones")
	if zones and not result.Instance:IsDescendantOf(zones) then
		return nil, "Je kunt hier niet plaatsen."
	end

	return result.Position, nil
end

local function isTooCloseToOtherGuardian(position: Vector3): boolean
	local minDistance = GuardianConfig.Placement.MinDistanceBetween
	for _, record in ipairs(guardians) do
		local dx = record.Position.X - position.X
		local dz = record.Position.Z - position.Z
		if dx * dx + dz * dz < minDistance * minDistance then
			return true
		end
	end
	return false
end

local function spawnModel(template: Model, groundPosition: Vector3): Model
	local model = template:Clone()
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
		end
	end
	model:PivotTo(CFrame.new(groundPosition + Vector3.new(0, getPivotHeight(template), 0)))
	model.Parent = guardiansFolder
	return model
end

local function findOwnedRecord(player: Player, uid: any)
	if type(uid) ~= "number" or uid ~= uid then
		return nil, "Ongeldig verzoek."
	end
	for _, record in ipairs(guardians) do
		if record.Uid == uid then
			if record.Owner ~= player then
				return nil, "Dit is niet jouw Guardian."
			end
			return record, nil
		end
	end
	return nil, "Deze Guardian bestaat niet meer."
end

-- Zet de stats opnieuw na een upgrade en schrijft de attributen voor de client.
local function refreshRecord(record)
	record.Stats = GuardianConfig.GetStats(record.GuardianId, record.Level, record.Path, ProfileConfig.GetLevelMultiplier(record.GuardianLevel))
	local model = record.Model
	-- De cirkel van een aura-Guardian groeit mee met zijn range.
	local ring = model:FindFirstChild("AuraRing")
	if ring then
		ring.Size = Vector3.new(0.15, record.Stats.Range * 2, record.Stats.Range * 2)
	end
	model:SetAttribute("Level", record.Level)
	model:SetAttribute("GuardianLevel", record.GuardianLevel)
	model:SetAttribute("Path", record.Path or "")
	model:SetAttribute("TargetMode", record.TargetMode)
	model:SetAttribute("Invested", record.Invested)
	model:SetAttribute("PlacedWave", record.PlacedWave)
end

local function removeRecord(record)
	local index = table.find(guardians, record)
	if index then
		table.remove(guardians, index)
	end
	if record.Model then
		record.Model:Destroy()
	end
end

--------------------------------------------------------------------------------
-- Plaatsen
--------------------------------------------------------------------------------

-- Probeert een Guardian te plaatsen. Geeft (true, bericht) of (false, reden) terug.
-- Wordt aangeroepen vanuit het RemoteFunction-verzoek van de client, maar is ook
-- vanaf de server te gebruiken.
function GuardianService.TryPlace(player: Player, guardianId: any, position: any): (boolean, string)
	-- 1. Is het verzoek geldig?
	if type(guardianId) ~= "string" or #guardianId == 0 or #guardianId > MAX_ID_LENGTH then
		return false, "Ongeldig verzoek."
	end
	if not isValidVector3(position) then
		return false, "Ongeldig verzoek."
	end

	-- 2. Is er een potje bezig, en is de speler in de arena?
	if not WaveService.IsMatchActive() then
		return false, "Er is geen potje bezig."
	end
	if player:GetAttribute("Location") == "Lobby" then
		return false, "Je bent in de lobby. Kies eerst een wereld."
	end

	-- 3. Bestaat de Guardian?
	local stats = GuardianConfig.Guardians[guardianId]
	if not stats then
		return false, "Deze Guardian bestaat niet."
	end
	if not DataService.IsInLoadout(player, guardianId) then
		return false, "Deze Guardian zit niet in je team."
	end
	-- Echt model, of een placeholder zolang het model er nog niet is (GuardianModels).
	local template = GuardianModels.GetTemplate(guardianId)
	if not template then
		return false, "Deze Guardian bestaat niet."
	end

	-- 4. Is de plek geschikt?
	local groundPosition, groundError = findGround(position)
	if not groundPosition then
		return false, groundError :: string
	end
	if EnemyService.GetDistanceToPath(groundPosition) < GuardianConfig.Placement.MinDistanceFromPath then
		return false, "Te dicht bij het pad."
	end
	if isTooCloseToOtherGuardian(groundPosition) then
		return false, "Te dicht bij een andere Guardian."
	end

	-- 5. Limieten (GDD: solo 20, co-op 12 per speler; per Guardian volgens rarity).
	local placement = GuardianConfig.Placement
	local maxTotal = if #Players:GetPlayers() > 1 then placement.MaxPerPlayerCoop else placement.MaxPerPlayerSolo
	if countGuardians(player, nil) >= maxTotal then
		return false, string.format("Je hebt al %d Guardians op het veld.", maxTotal)
	end
	local maxOnField = GuardianConfig.GetMaxOnField(guardianId)
	if countGuardians(player, guardianId) >= maxOnField then
		return false, string.format("Je hebt al %d %s op het veld.", maxOnField, stats.DisplayName)
	end

	-- 6. Betalen. Pas als alles klopt.
	if not EssenceService.TrySpend(player, stats.Cost, "plaatsen " .. guardianId) then
		return false, string.format("Te weinig Essence (%d nodig).", stats.Cost)
	end

	-- 7. Neerzetten.
	local model = spawnModel(template, groundPosition)
	nextUid += 1
	model:SetAttribute("Uid", nextUid)
	model:SetAttribute("GuardianId", guardianId)
	model:SetAttribute("OwnerUserId", player.UserId)

	-- Aura-Guardians (Seraphine, Sylvaran, Kael) krijgen een zichtbare cirkel op de grond.
	if stats.ShowAura then
		local ring = Instance.new("Part")
		ring.Name = "AuraRing"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.15, stats.Range * 2, stats.Range * 2)
		ring.CFrame = CFrame.new(groundPosition + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Color = stats.EffectColor or Color3.fromRGB(255, 255, 255)
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.85
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Parent = model
	end

	local muzzle = model:FindFirstChild("Muzzle", true)
	local record = {
		Uid = nextUid,
		Model = model,
		Owner = player,
		OwnerUserId = player.UserId,
		GuardianId = guardianId,
		Level = 0,
		GuardianLevel = DataService.GetGuardianLevel(player, guardianId), -- blijvend level (bonus op schade)
		Path = nil,
		TargetMode = stats.DefaultTargetMode or GuardianConfig.TargetModes[1],
		Invested = stats.Cost,
		PlacedWave = WaveService.GetCurrentWave(),
		Stats = nil,
		Position = groundPosition,
		Cooldown = 0,
		Muzzle = if muzzle and muzzle:IsA("BasePart") then muzzle else nil,
	}
	refreshRecord(record)
	table.insert(guardians, record)

	print(string.format("%s %s plaatste %s voor %d Essence", LOG_PREFIX, player.Name, stats.DisplayName, stats.Cost))
	GuardianService.GuardianPlaced:Fire(player, guardianId, model)
	return true, stats.DisplayName .. " geplaatst."
end

--------------------------------------------------------------------------------
-- Upgraden, verkopen, doelkeuze
--------------------------------------------------------------------------------

-- Upgrade een Guardian één niveau. Bij upgrade 3 moet path "A" of "B" zijn.
function GuardianService.TryUpgrade(player: Player, uid: any, path: any): (boolean, string)
	if not WaveService.IsMatchActive() then
		return false, "Er is geen potje bezig."
	end
	local record, problem = findOwnedRecord(player, uid)
	if not record then
		return false, problem :: string
	end

	local base = GuardianConfig.Guardians[record.GuardianId]
	local nextLevel = record.Level + 1
	if nextLevel > GuardianConfig.MaxUpgrade then
		return false, "Deze Guardian is al maximaal geüpgraded."
	end

	local chosenPath = record.Path
	if nextLevel == GuardianConfig.PathChoiceLevel then
		if type(path) ~= "string" or not (base.Paths and base.Paths[path]) then
			return false, "Kies eerst pad A of B."
		end
		chosenPath = path
	end

	local cost = GuardianConfig.GetUpgradeCost(record.GuardianId, nextLevel) :: number
	if not EssenceService.TrySpend(player, cost, "upgrade " .. record.GuardianId) then
		return false, string.format("Te weinig Essence (%d nodig).", cost)
	end

	record.Level = nextLevel
	record.Path = chosenPath
	record.Invested += cost
	refreshRecord(record)

	print(string.format("%s %s upgradede %s naar %d%s voor %d Essence", LOG_PREFIX, player.Name, base.DisplayName, nextLevel, if chosenPath then " (pad " .. chosenPath .. ")" else "", cost))
	return true, string.format("%s: upgrade %d.", base.DisplayName, nextLevel)
end

-- Verkoopt een Guardian. 70% terug, 100% in dezelfde wave waarin hij geplaatst is.
function GuardianService.TrySell(player: Player, uid: any): (boolean, string)
	if not WaveService.IsMatchActive() then
		return false, "Er is geen potje bezig."
	end
	local record, problem = findOwnedRecord(player, uid)
	if not record then
		return false, problem :: string
	end

	local sameWave = record.PlacedWave == WaveService.GetCurrentWave()
	local refund = GuardianConfig.GetSellValue(record.Invested, sameWave)
	local name = GuardianConfig.Guardians[record.GuardianId].DisplayName
	removeRecord(record)
	EssenceService.Add(player, refund, "verkopen " .. record.GuardianId)

	print(string.format("%s %s verkocht %s voor %d Essence", LOG_PREFIX, player.Name, name, refund))
	return true, string.format("%s verkocht: +%d Essence.", name, refund)
end

-- Zet de doelkeuze: "First", "Last", "Strongest", "Weakest" of "Closest".
function GuardianService.TrySetTargetMode(player: Player, uid: any, mode: any): (boolean, string)
	local record, problem = findOwnedRecord(player, uid)
	if not record then
		return false, problem :: string
	end
	if type(mode) ~= "string" or not table.find(GuardianConfig.TargetModes, mode) then
		return false, "Ongeldig verzoek."
	end
	record.TargetMode = mode
	refreshRecord(record)
	return true, "Doel: " .. (GuardianConfig.TargetModeNames[mode] or mode)
end

local ACTIONS = {
	Upgrade = GuardianService.TryUpgrade,
	Sell = GuardianService.TrySell,
	SetTargetMode = GuardianService.TrySetTargetMode,
}

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Eén keer aanroepen bij het opstarten van de server, ná WaveService.Init().
function GuardianService.Init()
	if initialized then
		return
	end
	initialized = true

	local existing = Workspace:FindFirstChild("ActiveGuardians")
	if existing and existing:IsA("Folder") then
		guardiansFolder = existing
	else
		guardiansFolder = Instance.new("Folder")
		guardiansFolder.Name = "ActiveGuardians"
		guardiansFolder.Parent = Workspace
	end

	templatesFolder = ReplicatedStorage:WaitForChild("GuardianTemplates")

	-- Controle van de Guardian-database (Fase A stap 2): fouten als waarschuwing, geen crash.
	local problems = GuardianConfig.Validate()
	for _, problem in ipairs(problems) do
		warn(LOG_PREFIX, "GuardianConfig:", problem)
	end
	local missing = GuardianModels.ListMissing()
	if #missing > 0 then
		print(LOG_PREFIX, "Nog zonder eigen model (placeholder wordt gebruikt):", table.concat(missing, ", "))
	end
	local count = 0
	for _ in pairs(GuardianConfig.Guardians) do
		count += 1
	end
	print(string.format("%s Guardian-database: %d Guardians, %d problemen", LOG_PREFIX, count, #problems))

	-- De server maakt de Remotes (GDD hoofdstuk 16).
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local placeRemote = remotes:FindFirstChild("PlaceGuardian")
	if not placeRemote then
		placeRemote = Instance.new("RemoteFunction")
		placeRemote.Name = "PlaceGuardian"
		placeRemote.Parent = remotes
	end

	local actionRemote = remotes:FindFirstChild("GuardianAction")
	if not actionRemote then
		actionRemote = Instance.new("RemoteFunction")
		actionRemote.Name = "GuardianAction"
		actionRemote.Parent = remotes
	end

	-- Rate limit per speler (GDD: maximaal 10 verzoeken per seconde). Geeft true als het mag.
	local function allowRequest(player: Player): boolean
		local now = os.clock()
		local last = lastRequestTime[player]
		if last and now - last < GuardianConfig.Placement.RequestCooldown then
			return false
		end
		lastRequestTime[player] = now
		return true
	end

	placeRemote.OnServerInvoke = function(player: Player, guardianId, position)
		if not allowRequest(player) then
			return false, "Even wachten."
		end
		local ok, success, message = pcall(GuardianService.TryPlace, player, guardianId, position)
		if not ok then
			warn(LOG_PREFIX, "Fout bij plaatsen:", success)
			return false, "Er ging iets mis."
		end
		return success, message
	end

	actionRemote.OnServerInvoke = function(player: Player, action, uid, extra)
		if not allowRequest(player) then
			return false, "Even wachten."
		end
		local handler = if type(action) == "string" then ACTIONS[action] else nil
		if not handler then
			return false, "Ongeldig verzoek."
		end
		local ok, success, message = pcall(handler, player, uid, extra)
		if not ok then
			warn(LOG_PREFIX, "Fout bij", action, ":", success)
			return false, "Er ging iets mis."
		end
		return success, message
	end

	-- Een nieuw potje begint met een leeg veld.
	WaveService.MatchStarted:Connect(function()
		GuardianService.ClearAll()
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastRequestTime[player] = nil
		-- GDD: Guardians van een vertrokken speler blijven 60 s staan en worden dan verkocht.
		-- Verkopen bestaat nog niet; voor nu blijven ze staan tot het potje eindigt.
	end)
end

-- Alle geplaatste Guardians. Alleen lezen: pas deze lijst niet aan.
function GuardianService.GetGuardians()
	return guardians
end

function GuardianService.GetGuardiansFolder(): Folder
	return guardiansFolder
end

-- Verwijdert alle Guardians, zonder terugbetaling. Gebruikt aan het begin van een potje.
function GuardianService.ClearAll()
	for index = #guardians, 1, -1 do
		removeRecord(guardians[index])
	end
	if guardiansFolder then
		for _, child in ipairs(guardiansFolder:GetChildren()) do
			child:Destroy()
		end
	end
end

return GuardianService
