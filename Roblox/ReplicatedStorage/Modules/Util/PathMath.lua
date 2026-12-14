--[[
	PathMath
	Plek in Studio: ReplicatedStorage > Modules > Util > PathMath (ModuleScript)

	Rekenhulp voor het pad. Wordt gebruikt door de server (EnemyService, plaatsen
	controleren) en door de client (groen of rood tonen tijdens het plaatsen),
	zodat beide precies hetzelfde rekenen.
]]

local PathMath = {}

-- Kortste afstand van een punt tot het pad, alleen in de breedte (X en Z).
-- Hoogte telt niet mee: een Guardian op een heuvel naast het pad staat nog steeds naast het pad.
-- points: de punten van het pad op volgorde.
function PathMath.HorizontalDistanceToPath(point: Vector3, points: { Vector3 }): number
	if #points == 0 then
		return math.huge
	end
	if #points == 1 then
		local dx, dz = point.X - points[1].X, point.Z - points[1].Z
		return math.sqrt(dx * dx + dz * dz)
	end

	local best = math.huge
	for index = 1, #points - 1 do
		local a = points[index]
		local b = points[index + 1]
		local segmentX, segmentZ = b.X - a.X, b.Z - a.Z
		local toPointX, toPointZ = point.X - a.X, point.Z - a.Z
		local lengthSquared = segmentX * segmentX + segmentZ * segmentZ

		-- Hoe ver langs dit stuk pad ligt het dichtstbijzijnde punt (0 = begin, 1 = eind)?
		local t = 0
		if lengthSquared > 0 then
			t = math.clamp((toPointX * segmentX + toPointZ * segmentZ) / lengthSquared, 0, 1)
		end

		local offsetX = toPointX - segmentX * t
		local offsetZ = toPointZ - segmentZ * t
		local distance = math.sqrt(offsetX * offsetX + offsetZ * offsetZ)
		if distance < best then
			best = distance
		end
	end
	return best
end

-- Leest Workspace > Waypoints en geeft de posities op volgorde (1, 2, 3, ...).
-- Voor de client; de server gebruikt de punten uit de EnemyService.
function PathMath.GetWaypointPositions(waypointsFolder: Instance): { Vector3 }
	local list = {}
	for _, child in ipairs(waypointsFolder:GetChildren()) do
		if child:IsA("BasePart") and tonumber(child.Name) then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return tonumber(a.Name) < tonumber(b.Name)
	end)
	local positions = {}
	for index, part in ipairs(list) do
		positions[index] = part.Position
	end
	return positions
end

return PathMath
