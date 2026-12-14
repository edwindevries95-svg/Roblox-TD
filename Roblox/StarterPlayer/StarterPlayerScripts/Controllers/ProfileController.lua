--[[
	ProfileController
	Plek in Studio: StarterPlayer > StarterPlayerScripts > Controllers > ProfileController (ModuleScript)

	Houdt op de client bij wat de server over jouw profiel zegt: Coins, welke Guardians je
	hebt, je team (loadout) en je gratis kisten. De server stuurt dit via
	Remotes > ProfileChanged; bij het opstarten vraagt deze controller het één keer op
	via Remotes > ProfileRequest ("Get").

	Andere controllers (Placement, Loadout, Shop, HUD) gebruiken:
	  ProfileController.Get()            het laatste overzicht (of nil als het nog laadt)
	  ProfileController.Changed          signaal, vuurt met het nieuwe overzicht
	  ProfileController.Request(...)     verzoek naar de server, bijvoorbeeld "SetLoadout"

	Deze controller beslist niets: de server controleert alles.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Util"):WaitForChild("Signal"))

local ProfileController = {}

ProfileController.Changed = Signal.new()

local snapshot = nil
local requestRemote: RemoteFunction

local function setSnapshot(newSnapshot)
	if type(newSnapshot) ~= "table" then
		return
	end
	snapshot = newSnapshot
	ProfileController.Changed:Fire(snapshot)
end

function ProfileController.Get()
	return snapshot
end

-- Verzoek naar de server. Geeft (gelukt, antwoord).
function ProfileController.Request(action: string, payload: any)
	local ok, success, result = pcall(function()
		return requestRemote:InvokeServer(action, payload)
	end)
	if not ok then
		return false, "Geen antwoord van de server."
	end
	return success, result
end

function ProfileController.Owns(guardianId: string): boolean
	return snapshot ~= nil and table.find(snapshot.Owned, guardianId) ~= nil
end

function ProfileController.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	requestRemote = remotes:WaitForChild("ProfileRequest")
	remotes:WaitForChild("ProfileChanged").OnClientEvent:Connect(setSnapshot)
	task.spawn(function()
		local success, result = ProfileController.Request("Get")
		if success and snapshot == nil then
			setSnapshot(result)
		end
	end)
end

return ProfileController
