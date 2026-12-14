--[[
	ClientMain
	Plek in Studio: StarterPlayer > StarterPlayerScripts > ClientMain (LocalScript)

	Start alle controllers op de client (GDD hoofdstuk 16).
	De client toont alleen wat de server zegt en stuurt verzoeken. De server beslist.
]]

local ControllersFolder = script.Parent:WaitForChild("Controllers")

local CONTROLLERS = { "HUDController", "PlacementController", "SelectionController", "VFXController" }

for _, name in ipairs(CONTROLLERS) do
	local ok, err = pcall(function()
		local controller = require(ControllersFolder:WaitForChild(name))
		controller.Init()
	end)
	if not ok then
		warn("[ClientMain] Kon", name, "niet starten:", err)
	end
end
