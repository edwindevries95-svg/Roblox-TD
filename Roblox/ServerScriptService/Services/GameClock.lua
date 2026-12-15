--[[
	GameClock
	Plek in Studio: ServerScriptService > Services > GameClock (ModuleScript)

	De ene spelklok van de server (battle-start stap 4, Architectuurvoorstel 8.2 punt 7).

	Op 2x loopt alles in het gevecht twee keer zo snel: vijanden (lopen, branden, genezen,
	slow en stun), aanvallen van Guardians, lava en DoT, bosses en het verloop van de waves
	(spawns, pauzes). De schade per aanval verandert NIET: er gebeurt alleen meer per seconde.

	Hoe: iedere service die met tijd werkt, haalt die door deze klok.
	- Heartbeat-lussen (EnemyService, CombatService, BossService): deltaTime = GameClock.Scale(deltaTime)
	- Wachten in het verloop van een potje (WaveService): GameClock.Wait(seconden)
	Er is dus maar één plek die de snelheid bepaalt. Geen dubbel systeem.

	Niet versneld (echte tijd): de plaatstijd en het aftellen vóór "BATTLE START!", de speltimer
	in de HUD, de terugweg naar de lobby, opslaan, ranglijsten en rate limits.

	Wie de snelheid kiest: de GameSpeedService (alle spelers moeten akkoord zijn).
	Voor de client: Workspace-attribuut GameSpeed (1 of 2).
]]

local Workspace = game:GetService("Workspace")

local GameClock = {}

local MAX_CHUNK = 0.25 -- seconden echte tijd per stap in Wait, zodat een snelheidswissel snel meetelt

local speed = 1

local function isNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- De huidige snelheid (1 = normaal, 2 = dubbel).
function GameClock.GetSpeed(): number
	return speed
end

-- Zet de snelheid. Alleen de GameSpeedService (en tests) roepen dit aan.
-- Ongeldige waarden (geen getal, 0 of negatief, of hoger dan 10) worden genegeerd.
function GameClock.SetSpeed(value: number): boolean
	if not isNumber(value) or value <= 0 or value > 10 then
		return false
	end
	speed = value
	Workspace:SetAttribute("GameSpeed", value)
	return true
end

-- Echte tijd omrekenen naar speltijd (voor Heartbeat-lussen).
function GameClock.Scale(deltaTime: number): number
	return deltaTime * speed
end

-- Wacht een aantal seconden speltijd. Op 2x duurt Wait(1) dus een halve seconde.
-- Verandert de snelheid tijdens het wachten, dan telt de nieuwe snelheid vanaf de volgende stap.
-- Geeft de gewachte speltijd terug.
function GameClock.Wait(seconds: number): number
	local waited = 0
	while waited < seconds do
		local current = speed
		local chunk = math.min((seconds - waited) / current, MAX_CHUNK)
		waited += task.wait(chunk) * current
	end
	return waited
end

Workspace:SetAttribute("GameSpeed", speed)

return GameClock
