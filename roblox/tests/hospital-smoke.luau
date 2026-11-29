-- Studio RunScript smoke for the hospital geometry and server escort.
local Hospital = require(game:GetService("ServerScriptService").Server.Hospital)
local center = Vector3.new(32, 0, 32)
local fixture = Instance.new("Folder")
fixture.Name = "HospitalSmoke"
fixture.Parent = workspace
local hospital = Hospital.build(fixture, center)

local body = Instance.new("Part")
body.Anchored = true
body.CanQuery = false
body.Parent = fixture
local civilian = { part = body }
hospital:attach(civilian, function(entity)
	body.Position = Vector3.new(entity.x, entity.elevation + 3, entity.z)
end)

local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Anchored = true
root.CanQuery = false
local avatar = Instance.new("Model")
root.Parent = avatar
local humanoid = Instance.new("Humanoid")
humanoid.Parent = avatar
local player = { Character = avatar, Parent = true, SetAttribute = function() end }

local surface = RaycastParams.new()
surface.FilterType = Enum.RaycastFilterType.Include
surface.FilterDescendantsInstances = { fixture.HospitalNeblina }
surface.RespectCanCollide = true
for _, rotation in ipairs({ 0, math.pi / 2, -math.pi / 2 }) do
	local angle = CFrame.Angles(0, rotation, 0)
	fixture.HospitalNeblina:PivotTo(angle * CFrame.new(center))
	-- The production map rotates the geometry around world zero, including its origin.
	local origin = hospital.origin.CFrame
	local worldConvoy = origin:PointToWorldSpace(Vector3.new(-32, 0, 194))
	for round = 1, 2 do
		hospital:reset(round, Vector2.new(worldConvoy.X, worldConvoy.Z))
		assert(civilian.elevation == (if round == 1 then 10 else 30), "Wrong survivor floor")
		root.Position = body.Position + Vector3.new(0, 0, 25)
		assert(not hospital:startEscort(player), "Distant player could claim the rescue")
		root.Position = body.Position
		assert(hospital:startEscort(player), "Nearby player could not claim the rescue")
		assert(not hospital:startEscort(player), "Rescue was claimed twice")
		local start = hospital.position
		root.Position += Vector3.new(0, 50, 0)
		hospital:step(1, false)
		assert(hospital.position == start, "Rescue moved without its escort")
		for _ = 1, 500 do
			root.Position = body.Position
			hospital:step(0.1, false)
			local p = hospital.position
			if p.Y > 0.8 and math.abs(p.Z) <= 17 then
				local floorPosition = hospital.origin.CFrame:PointToWorldSpace(p)
				local hit = workspace:Raycast(floorPosition + Vector3.new(0, 0.6, 0), Vector3.new(0, -1.5, 0), surface)
				assert(hit, "Unsupported stair or landing at " .. tostring(p))
			end
			if not hospital.route[hospital.waypoint] then break end
		end
		assert(not hospital.route[hospital.waypoint], "Rescue did not reach the convoy")
		assert(civilian.health == "healthy", "Rescue counted before evacuation opened")
		hospital:step(0.1, true)
		assert(civilian.health == "rescued" and not hospital.prompt.Enabled and not hospital.leader, "Rescue did not finish")
	end
end
fixture:Destroy()
print("PANDEMIA HOSPITAL PASS: both rescue floors, stair support, escort range, rotated routes, convoy timing")
