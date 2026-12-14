--[[
	Signal
	Plek in Studio: ReplicatedStorage > Modules > Util > Signal (ModuleScript)

	Een eenvoudig signaal: andere scripts kunnen zich aanmelden (Connect) en worden
	aangeroepen als het signaal vuurt (Fire). Zo kunnen services op elkaar reageren
	zonder van elkaars binnenkant af te hangen.

	Gebruik:
		local Signal = require(path.to.Signal)
		local onSomething = Signal.new()
		local connection = onSomething:Connect(function(a, b) print(a, b) end)
		onSomething:Fire(1, 2)
		connection:Disconnect()
]]

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ _listeners = {} }, Signal)
end

function Signal:Connect(callback)
	assert(type(callback) == "function", "Signal:Connect verwacht een functie")
	table.insert(self._listeners, callback)
	local listeners = self._listeners
	return {
		Disconnect = function()
			local index = table.find(listeners, callback)
			if index then
				table.remove(listeners, index)
			end
		end,
	}
end

-- Iedere listener draait in een eigen thread: een fout in één listener
-- stopt de andere listeners niet.
function Signal:Fire(...)
	for _, callback in ipairs(table.clone(self._listeners)) do
		task.spawn(callback, ...)
	end
end

return Signal
