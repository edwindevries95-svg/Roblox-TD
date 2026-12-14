--[[
	WaveManager
	Plek in Studio: ServerScriptService > WaveManager (Script)

	Opstartscript: zet de WaveService klaar en start het potje als
	WaveConfig.Match.AutoStart aan staat.

	Het verloop van een potje staat in ServerScriptService > Services > WaveService.
	De instellingen (aantal waves, pauzes, levens) staan in
	ReplicatedStorage > Modules > WaveConfig, onder WaveConfig.Match.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local ServicesFolder = ServerScriptService:WaitForChild("Services")
local WaveService = require(ServicesFolder:WaitForChild("WaveService"))

if not WaveService.Init() then
	warn("[WaveManager] Geen geldig pad gevonden. Het potje wordt niet gestart.")
	return
end

if WaveService.ShouldAutoStart() then
	WaveService.Start()
else
	print("[WaveManager] AutoStart staat uit (WaveConfig.Match.AutoStart). Het potje wacht op WaveService.Start().")
end
