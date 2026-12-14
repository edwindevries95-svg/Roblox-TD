--[[
	BaseService
	Plek in Studio: ServerScriptService > Services > BaseService (ModuleScript)

	Taak: de levens van de basis (de Rift Anchor uit het GDD) bijhouden.

	- De basis begint met MaxHealth levens (GDD: 100).
	- Een vijand die het einde van het pad haalt, doet zijn BaseDamage als schade. (BUG-003)
	- Bij 0 levens vuurt het signaal Destroyed: het potje is verloren.
	- Alleen de server verandert de levens. Clients kunnen ze lezen via de attributen
	  BaseHealth en BaseMaxHealth op Workspace (voor de HUD later, en om te testen).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Signal = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Util"):WaitForChild("Signal"))

local LOG_PREFIX = "[BaseService]"
local DEFAULT_MAX_HEALTH = 100

local BaseService = {}

-- Vuurt bij iedere verandering. Argumenten: health (number), maxHealth (number)
BaseService.HealthChanged = Signal.new()

-- Vuurt één keer als de levens op 0 komen. Geen argumenten.
BaseService.Destroyed = Signal.new()

local maxHealth = DEFAULT_MAX_HEALTH
local health = DEFAULT_MAX_HEALTH
local destroyed = false

local function isValidNumber(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function publish()
	Workspace:SetAttribute("BaseHealth", health)
	Workspace:SetAttribute("BaseMaxHealth", maxHealth)
	BaseService.HealthChanged:Fire(health, maxHealth)
end

-- Zet de basis terug op volle levens. Aanroepen aan het begin van ieder potje.
function BaseService.Reset(newMaxHealth: number?)
	if newMaxHealth ~= nil then
		if isValidNumber(newMaxHealth) and newMaxHealth > 0 then
			maxHealth = newMaxHealth
		else
			warn(LOG_PREFIX, "Ongeldige MaxHealth, gebruik", DEFAULT_MAX_HEALTH, "in plaats van:", newMaxHealth)
			maxHealth = DEFAULT_MAX_HEALTH
		end
	end
	health = maxHealth
	destroyed = false
	publish()
end

-- Doet schade aan de basis. Geeft de nieuwe levens terug.
-- source is alleen voor de log, bijvoorbeeld het enemy-type.
function BaseService.ApplyDamage(amount: number, source: string?): number
	if destroyed then
		return health
	end
	if not isValidNumber(amount) or amount <= 0 then
		warn(LOG_PREFIX, "Ongeldige schade genegeerd:", amount, "van", source)
		return health
	end

	health = math.max(health - amount, 0)
	print(string.format("%s %s deed %s schade. Levens: %s/%s", LOG_PREFIX, tostring(source or "?"), tostring(amount), tostring(health), tostring(maxHealth)))
	publish()

	if health <= 0 then
		destroyed = true
		print(LOG_PREFIX, "De basis is vernietigd.")
		BaseService.Destroyed:Fire()
	end
	return health
end

function BaseService.GetHealth(): number
	return health
end

function BaseService.GetMaxHealth(): number
	return maxHealth
end

function BaseService.IsDestroyed(): boolean
	return destroyed
end

return BaseService
