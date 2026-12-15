--[[
	ProfileMigrations
	Plek in Studio: ServerScriptService > Services > ProfileMigrations (ModuleScript)

	Zet een opgeslagen profiel om naar de nieuwste versie (ProfileConfig.Version).
	De DataService roept dit aan bij het laden, NA het maken van een backup van het oude profiel.

	Regels voor een omzetstap:
	- Nooit iets weggooien wat de speler heeft verdiend. Alleen velden toevoegen of verplaatsen.
	- Een stap mag twee keer draaien zonder schade (bijvoorbeeld als een oude server het
	  versienummer terugzette).
	- Bestaande ID's (Guardians, kisten, valuta's) nooit veranderen.

	Een nieuwe versie toevoegen:
	1. Zet ProfileConfig.Version één hoger.
	2. Voeg hieronder Steps[<oude versie>] toe: een functie die het profiel van die versie
	   naar de volgende omzet.
]]

local ProfileMigrations = {}

-- Steps[n] zet versie n om naar versie n + 1.
ProfileMigrations.Steps = {
	-- Versie 1 -> 2 (Fase A stap 1): valuta's en logboek. Coins, Guardians, levels, team,
	-- kisten, aankopen en statistieken blijven precies zoals ze waren.
	[1] = function(data)
		if type(data.Currencies) ~= "table" then
			data.Currencies = {}
		end
		if type(data.Ledger) ~= "table" then
			data.Ledger = {}
		end
	end,
}

-- Welke versie heeft dit profiel? Profielen van voor het versienummer tellen als versie 1.
function ProfileMigrations.GetVersion(data): number
	local version = if type(data) == "table" then tonumber(data.Version) else nil
	if not version or version ~= version or version < 1 then
		return 1
	end
	return math.floor(version)
end

-- Zet `data` om naar `targetVersion`. Verandert de tabel zelf.
-- Geeft terug: ok, fromVersion, bericht
--   ok = false als het profiel nieuwer is dan deze code (dan niet opslaan!) of als een stap mislukte.
function ProfileMigrations.Run(data, targetVersion: number): (boolean, number, string?)
	local fromVersion = ProfileMigrations.GetVersion(data)
	if type(data) ~= "table" then
		return true, fromVersion, nil
	end
	if fromVersion > targetVersion then
		return false, fromVersion, string.format("profiel is versie %d, deze server kent maar tot versie %d", fromVersion, targetVersion)
	end
	for version = fromVersion, targetVersion - 1 do
		local step = ProfileMigrations.Steps[version]
		if not step then
			return false, fromVersion, string.format("geen omzetstap van versie %d naar %d", version, version + 1)
		end
		local ok, err = pcall(step, data)
		if not ok then
			return false, fromVersion, string.format("omzetstap %d naar %d mislukt: %s", version, version + 1, tostring(err))
		end
		data.Version = version + 1
	end
	data.Version = targetVersion
	return true, fromVersion, nil
end

return ProfileMigrations
