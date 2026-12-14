--[[
	EssenceService
	Plek in Studio: ServerScriptService > Services > EssenceService (ModuleScript)

	Taak: de Essence van iedere speler tijdens een potje bijhouden (GDD hoofdstuk 3 en 14).

	- Iedere speler begint met WaveConfig.Essence.Start (500).
	- Een kill levert de RewardCash van die vijand op. Solo krijg je alles.
	  In co-op wordt het gedeeld door het aantal spelers, maal 1,25, en krijgt iedereen dat deel.
	- Na iedere wave krijgt iedere speler de volledige wave-bonus: 100 + 10 x wavenummer.
	- Alleen de server verandert Essence. De speler ziet het in de spelerslijst
	  (leaderstats > Essence) en als attribuut "Essence" op zijn Player.
	- TrySpend() is er alvast voor het plaatsen van Guardians (stap C).

	Essence wordt niet opgeslagen: na het potje is het weg.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local WaveConfig = require(ModulesFolder:WaitForChild("WaveConfig"))
local Signal = require(ModulesFolder:WaitForChild("Util"):WaitForChild("Signal"))

local LOG_PREFIX = "[EssenceService]"

local DEFAULT_SETTINGS = {
	Start = 500,
	WaveBonusBase = 100,
	WaveBonusPerWave = 10,
	CoopKillMultiplier = 1.25,
}

local EssenceService = {}

-- Vuurt bij iedere verandering. Argumenten: player, nieuwe Essence (number)
EssenceService.Changed = Signal.new()

local initialized = false
local settings = table.clone(DEFAULT_SETTINGS)
local balances: { [Player]: number } = {}

--------------------------------------------------------------------------------
-- Hulpfuncties
--------------------------------------------------------------------------------

local function isValidNumber(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Leest WaveConfig.Essence en vervangt ontbrekende of ongeldige waarden door de standaard.
local function readSettings()
	local source = WaveConfig.Essence
	if type(source) ~= "table" then
		warn(LOG_PREFIX, "WaveConfig.Essence ontbreekt. Standaardinstellingen worden gebruikt.")
		source = {}
	end
	local result = {}
	for key, default in pairs(DEFAULT_SETTINGS) do
		local value = source[key]
		if isValidNumber(value) and value >= 0 then
			result[key] = value
		else
			if value ~= nil then
				warn(LOG_PREFIX, string.format("Ongeldige waarde voor Essence.%s (%s). Standaard %s wordt gebruikt.", key, tostring(value), tostring(default)))
			end
			result[key] = default
		end
	end
	return result
end

-- Zet het getal in de spelerslijst en op het attribuut, en vuurt Changed.
local function publish(player: Player)
	local amount = balances[player]
	if amount == nil then
		return
	end
	player:SetAttribute("Essence", amount)
	local leaderstats = player:FindFirstChild("leaderstats")
	local value = leaderstats and leaderstats:FindFirstChild("Essence")
	if value then
		value.Value = amount
	end
	EssenceService.Changed:Fire(player, amount)
end

local function setupPlayer(player: Player)
	if balances[player] ~= nil then
		return
	end

	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end
	if not leaderstats:FindFirstChild("Essence") then
		local value = Instance.new("IntValue")
		value.Name = "Essence"
		value.Parent = leaderstats
	end

	balances[player] = math.floor(settings.Start)
	publish(player)
end

local function sanitizeAmount(amount, functionName: string): number?
	if not isValidNumber(amount) or amount < 0 then
		warn(LOG_PREFIX, functionName, "met ongeldig bedrag genegeerd:", amount)
		return nil
	end
	return math.floor(amount)
end

--------------------------------------------------------------------------------
-- Publieke functies
--------------------------------------------------------------------------------

-- Eén keer aanroepen bij het opstarten van de server.
function EssenceService.Init()
	if initialized then
		return
	end
	initialized = true

	settings = readSettings()

	Players.PlayerAdded:Connect(setupPlayer)
	Players.PlayerRemoving:Connect(function(player)
		balances[player] = nil
	end)
	-- Spelers die er al waren voordat dit script startte.
	for _, player in ipairs(Players:GetPlayers()) do
		setupPlayer(player)
	end
end

-- Zet iedere speler terug op het startbudget. Aanroepen aan het begin van ieder potje.
function EssenceService.ResetAll()
	settings = readSettings()
	for _, player in ipairs(Players:GetPlayers()) do
		if balances[player] == nil then
			setupPlayer(player)
		else
			balances[player] = math.floor(settings.Start)
			publish(player)
		end
	end
	print(string.format("%s Startbudget: %d Essence per speler", LOG_PREFIX, math.floor(settings.Start)))
end

function EssenceService.Get(player: Player): number
	return balances[player] or 0
end

-- Geeft een speler Essence. reason is alleen voor de log.
function EssenceService.Add(player: Player, amount: number, reason: string?)
	local clean = sanitizeAmount(amount, "Add")
	if clean == nil or balances[player] == nil then
		return
	end
	balances[player] += clean
	publish(player)
end

-- Haalt Essence af als de speler genoeg heeft. Geeft true als het gelukt is.
function EssenceService.TrySpend(player: Player, amount: number, reason: string?): boolean
	local clean = sanitizeAmount(amount, "TrySpend")
	local current = balances[player]
	if clean == nil or current == nil or current < clean then
		return false
	end
	balances[player] = current - clean
	publish(player)
	return true
end

-- Deelt de Essence van een kill uit. Solo: alles. Co-op: gedeeld door het aantal spelers, maal CoopKillMultiplier.
function EssenceService.AwardKill(reward: number, enemyTypeKey: string?)
	local clean = sanitizeAmount(reward, "AwardKill")
	if clean == nil or clean == 0 then
		return
	end
	local players = Players:GetPlayers()
	if #players == 0 then
		return
	end

	local perPlayer = clean
	if #players > 1 then
		perPlayer = math.floor(clean * settings.CoopKillMultiplier / #players + 0.5)
	end

	for _, player in ipairs(players) do
		EssenceService.Add(player, perPlayer, "kill")
	end
	print(string.format("%s Kill %s: +%d Essence voor %d speler(s)", LOG_PREFIX, tostring(enemyTypeKey), perPlayer, #players))
end

-- Geeft iedere speler de volledige wave-bonus.
function EssenceService.AwardWaveBonus(waveNumber: number)
	local bonus = math.floor(settings.WaveBonusBase + settings.WaveBonusPerWave * waveNumber)
	-- Rustwave: extra Essence (WaveConfig.RestWaves).
	local restBonus = WaveConfig.RestWaves and WaveConfig.RestWaves[waveNumber]
	if type(restBonus) == "number" and restBonus > 0 and restBonus == restBonus and restBonus ~= math.huge then
		bonus += math.floor(restBonus)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		EssenceService.Add(player, bonus, "wave-bonus")
	end
	print(string.format("%s Wave-bonus wave %d: +%d Essence per speler", LOG_PREFIX, waveNumber, bonus))
end

return EssenceService
