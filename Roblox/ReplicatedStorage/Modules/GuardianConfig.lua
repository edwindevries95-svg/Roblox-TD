--[[
	GuardianConfig
	Plek in Studio: ReplicatedStorage > Modules > GuardianConfig (ModuleScript)

	Alle getallen voor Guardians in het potje. Pas deze getallen aan in plaats van de code.
	De server gebruikt ze om te controleren en te rekenen, de client om knoppen en de
	range-cirkel te tonen. De server beslist altijd.

	Startwaarden uit het GDD (hoofdstuk 4 en 5). De Boogschutter heeft de waarden van een
	Common DPS-Guardian (gelijk aan Thornling).
]]

local GuardianConfig = {}

-- Per Guardian:
--   DisplayName     naam op de knop
--   ModelName       naam van het model in ReplicatedStorage > GuardianTemplates
--   Cost            plaatsingskosten in Essence
--   Damage          schade per aanval
--   AttackInterval  seconden tussen twee aanvallen
--   Range           bereik in studs (gemeten vanaf het midden van de Guardian, in de breedte)
--   MaxOnField      hoeveel van deze Guardian één speler tegelijk mag hebben (GDD: Common 6)
GuardianConfig.Guardians = {
	Boogschutter = {
		DisplayName = "Boogschutter",
		ModelName = "Boogschutter",
		Cost = 200,
		Damage = 12,
		AttackInterval = 1.0,
		Range = 14,
		MaxOnField = 6,
	},
}

-- Volgorde van de knoppen onderin het scherm.
GuardianConfig.ButtonOrder = { "Boogschutter" }

-- Regels voor plaatsen (GDD hoofdstuk 3 en 16).
GuardianConfig.Placement = {
	MaxPerPlayerSolo = 20, -- maximaal aantal Guardians als je alleen speelt
	MaxPerPlayerCoop = 12, -- maximaal aantal per speler in co-op
	MinDistanceFromPath = 4, -- studs vanaf het midden van het pad
	MinDistanceBetween = 3.5, -- studs tussen twee Guardians
	MaxGroundSlope = 30, -- graden; steilere grond telt niet als plaatsbaar
	RequestCooldown = 0.1, -- seconden tussen twee plaatsverzoeken van één speler (GDD: max 10 per seconde)
}

return GuardianConfig
