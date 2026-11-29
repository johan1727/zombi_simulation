-- Run via Studio's RunScript on a disposable copy of the place.
local s = game:GetService("ServerScriptService").Server
local cfg = require(game:GetService("ReplicatedStorage").Shared.Config)
assert(cfg.StreetView)
local source = s.Source:gsub("local Progression = require%(script%.Progression%)", "local Progression = {}")
local cutoff = assert(source:find("task.spawn(function()\n\twhile true do\n\t\tlocal startedAt = os.clock()", 1, true))
source = source:sub(1, cutoff - 1) .. [[
__TEST_ROUND = {
	start = resetRound,
	tick = simulateTick,
	move = moveAxis,
	time = function(seconds) elapsedTicks = math.floor(seconds / Config.TickSeconds) end,
	state = function() return roundDuration, baseEvacuationWindow, extractionActive, roundResult end,
	actors = entities,
	cars = vehicleObstacles,
	extraction = function() return extractionPosition end,
	missions = cityMissions,
}
]]
local run = assert(loadstring(source))
local env = getfenv(run)
env.script = s
run()
local api = assert(env.__TEST_ROUND)
local city = workspace.PandemiaWorld.City
assert(city.CityMissions.Pharmacy.ServiceDoor:FindFirstChildWhichIsA("ProximityPrompt"))
assert(city.CityMissions.Shelter.ServiceDoor:FindFirstChildWhichIsA("ProximityPrompt"))
local car = api.cars[1]
local actor = {
	kind = "citizen",
	health = "healthy",
	x = car.x - car.halfWidth - 0.3,
	z = car.z,
}
api.move(actor, car.x + car.halfWidth + 6, car.z, cfg.CitizenSpeed)
assert(actor.detour and actor.x < car.x - car.halfWidth, "Civilian did not detour around parked car")

api.start()
local duration, window, open = api.state()
assert(duration == 180 and window == 75 and not open, "Wrong first-round timing")
api.time(83)
api.tick()
assert(not select(3, api.state()), "Convoy opened too early")
api.missions:update(4)
api.time(85)
api.tick()
assert(select(3, api.state()), "Radio did not advance the first convoy")
local ramp = city.Convoy.BoardingRamp
local closed = ramp.CFrame
task.wait(0.65)
assert(ramp.CFrame ~= closed, "Ramp didn't lower")

local point = api.extraction()
local passenger = api.actors[2]
passenger.health = "healthy"
passenger.x, passenger.z = point.X, point.Y
api.tick()
assert(passenger.health == "rescued" and passenger.boarding and passenger.part.Transparency == 0, "No visible boarding sequence")
for _ = 1, 19 do api.tick() end
assert(not passenger.boarding and passenger.part.Transparency == 1, "Passenger remained outside the convoy")

for i = 2, 32 do
	local citizen = api.actors[i]
	citizen.health = "rescued"
end
api.time(180)
api.tick()
assert(select(4, api.state()) == "departed", "First evacuation failed at the deadline")
task.wait(0.85)
local gateOpen = false
for _, part in ipairs(workspace.PandemiaWorld.CityPerimeter:GetChildren()) do
	if part.Name == "ConvoyGate" and part.Position.Y > 10 then gateOpen = true end
end
assert(gateOpen, "Convoy exit didn't open")
api.start()
assert(select(1, api.state()) == cfg.RoundSeconds and select(2, api.state()) == cfg.EvacuationWindowSeconds, "Other rounds changed length")
print("PANDEMIA FIRST EVACUATION PASS: routes, car detour, first-round timing, radio, ramp, passenger boarding, gate, next round")
