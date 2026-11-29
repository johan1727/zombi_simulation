local StreetNavigation = {}

local function nearestLane(value, cell)
	return math.round(value / cell) * cell
end

local function street(x, z, cell)
	local laneX, laneZ = nearestLane(x, cell), nearestLane(z, cell)
	return math.abs(x - laneX) < math.abs(z - laneZ), laneX, laneZ
end

function StreetNavigation.route(x, z, targetX, targetZ, cell)
	local alongZ, laneX, laneZ = street(x, z, cell)
	local targetAlongZ, targetLaneX, targetLaneZ = street(targetX, targetZ, cell)
	if alongZ and targetAlongZ and laneX == targetLaneX then
		return { Vector2.new(laneX, z), Vector2.new(laneX, targetZ) }
	elseif not alongZ and not targetAlongZ and laneZ == targetLaneZ then
		return { Vector2.new(x, laneZ), Vector2.new(targetX, laneZ) }
	end
	if alongZ then
		return {
			Vector2.new(laneX, z),
			Vector2.new(laneX, targetLaneZ),
			Vector2.new(if targetAlongZ then targetLaneX else targetX, targetLaneZ),
			Vector2.new(if targetAlongZ then targetLaneX else targetX, if targetAlongZ then targetZ else targetLaneZ),
		}
	end
	return {
		Vector2.new(x, laneZ),
		Vector2.new(targetLaneX, laneZ),
		Vector2.new(targetLaneX, if targetAlongZ then targetZ else targetLaneZ),
		Vector2.new(if targetAlongZ then targetLaneX else targetX, if targetAlongZ then targetZ else targetLaneZ),
	}
end

function StreetNavigation.flee(x, z, dangerX, dangerZ, cell, half)
	local alongZ, laneX, laneZ = street(x, z, cell)
	if alongZ then
		local direction = if z >= dangerZ then 1 else -1
		local destination = z + direction * 32
		if math.abs(destination) > half then destination = z - direction * 32 end
		return laneX, destination
	end
	local direction = if x >= dangerX then 1 else -1
	local destination = x + direction * 32
	if math.abs(destination) > half then destination = x - direction * 32 end
	return destination, laneZ
end

return StreetNavigation
