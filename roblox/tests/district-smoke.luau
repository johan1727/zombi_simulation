-- Run with Roblox Studio RunScript on a disposable build.
local config = require(game:GetService("ReplicatedStorage").Shared.Config)
local server = game:GetService("ServerScriptService").Server
local District = require(server.ExpansionDistrict)
local Survival = require(server.Survival)
assert(config.GridCells * config.CellSize == 2 * config.MapHalfSize and config.MapHalfSize == 320)
local folder = Instance.new("Folder", workspace)
local area = District.new(folder, config.MapHalfSize)
local sites = area.area
for _, site in ipairs({ "Estacionamiento", "Supermercado", "Apartamentos", "TallerGasolinera", "ParqueParada", "TunelDeServicio" }) do
	assert(sites:FindFirstChild(site), "Missing " .. site)
end
assert(District.replaces(96, -32) and District.replaces(160, 32) and not District.replaces(32, -32))
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
ray.FilterDescendantsInstances = { sites }
ray.RespectCanCollide = true
local function checkFloor(x, y, z, expected)
	local hit = workspace:Raycast(Vector3.new(x,y,z), Vector3.new(0,-6,0), ray)
	assert(hit and hit.Instance.Name:find(expected, 1, true),
		("Expected %s at %.1f %.1f %.1f; got %s"):format(expected, x, y, z, if hit then hit.Instance.Name else "none"))
end
checkFloor(92.5, 6, -32, "RampOne")
checkFloor(99.5, 14, -32, "RampTwo")
checkFloor(167, 12, 26, "RoofBridge")
checkFloor(167, 5, 40, "InteriorStair")
checkFloor(96, -4, 104, "TunnelFloor")
checkFloor(0, -4, config.MapHalfSize - 55, "TunnelFloor")
checkFloor(86, 4, -36, "CarBody")
for step = 1, 24 do
	local ratio = step / 25
	checkFloor(92.5, 0.24 + ratio * 8 + 1.8, -19.5 - ratio * 25, "RampOne")
	checkFloor(99.5, 8.24 + ratio * 8 + 1.8, -44.5 + ratio * 25, "RampTwo")
end
for x = 0, 96, 4 do checkFloor(x, -4, 104, "TunnelFloor") end
for z = 104, config.MapHalfSize - 55, 4 do checkFloor(0, -4, z, "TunnelFloor") end


local survivor = { health = "healthy" }
area:attach(survivor, function() end)
area:begin(1)
assert(not area.marketFront.CanCollide and area.marketRear.CanCollide and area.loadingPrompt.Enabled)
local survival = Survival.new(folder, Vector3.zero, Vector3.zero, Vector3.zero, function() return true end, area.resources)
assert(sites.Estacionamiento.GarageBattery.ProximityPrompt.Enabled)
assert(not sites.Estacionamiento.RoofBattery.ProximityPrompt.Enabled)
area.neighborWaypoint = 1
area:setNeighbor(2)
for _ = 1, 90 do area:step(0.1) end
assert(area.neighborStage == 3 and area.exitPrompt.Enabled and not area.neighborPrompt.Enabled)
area:setGenerator(true)
assert(sites:GetAttribute("GeneratorOn") and not area.generator.Enabled)
area:begin(2)
survival:begin(2, {})
assert(area.marketFront.CanCollide and not area.marketRear.CanCollide and not area.loadingPrompt.Enabled)
assert(not sites:GetAttribute("GeneratorOn"))
assert(not sites.Estacionamiento.GarageBattery.ProximityPrompt.Enabled)
assert(sites.Estacionamiento.RoofBattery.ProximityPrompt.Enabled)
folder:Destroy()
print("DISTRICT PASS: six sites, both garage ramps, apartment stairs, car cover, tunnel floors and both round layouts")
