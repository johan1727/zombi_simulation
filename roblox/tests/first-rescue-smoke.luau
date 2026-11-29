-- Run via Roblox Studio RunScript on a disposable build.
local server = game:GetService("ServerScriptService").Server
local cfg = require(game:GetService("ReplicatedStorage").Shared.Config)
local source = server.Source:gsub("local Progression = require%(script%.Progression%)", "local Progression = {}")
local cutoff = assert(source:find("task.spawn(function()\n\twhile true do\n\t\tlocal startedAt = os.clock()", 1, true))
source = source:sub(1, cutoff - 1) .. [[
__PROBE = {
	tick = simulateTick, start = resetRound, shoot = firePulse, rescue = firstRescue, actors = entities,
	crew = function() roleOwnerCounts.Police = 1 end,
	round = function() return roundNumber end, counts = livingCounts,
}
]]
local run = assert(loadstring(source))
local env = getfenv(run)
env.script = server
run()
local api = assert(env.__PROBE)
local city = workspace.PandemiaWorld.City
local pharm = city.CityMissions.Pharmacy
local shelter = city.CityMissions.Shelter
local shelves = 0
for _, item in ipairs(pharm:GetChildren()) do
	if item.Name == "Shelf" and item:IsA("Model") then shelves += 1 end
end
assert(shelves == 6 and shelter.Radio:IsA("Model"), "Roblox interiors missing")
for _, entity in ipairs({api.rescue.civilian, api.rescue.threat}) do
	local rig = entity.r15
	assert(rig and rig:FindFirstChild("LeftUpperLeg") and rig:FindFirstChild("Head"), "Roblox R15 missing")
	local motors = 0
	for _, joint in ipairs(rig:GetDescendants()) do
		if joint:IsA("Motor6D") and joint.Part0 and joint.Part1 then motors += 1 end
	end
	assert(motors >= 12, "R15 doesn't have animated joints")
end
api.crew()
api.tick()
assert(api.rescue.stage == 0 and api.rescue.civilian.part:GetAttribute("RescueWait"), "No civilian signaling during warmup")
api.start()
assert(api.round() == 1 and api.rescue.stage == 1 and api.rescue.threat.health == "zombie", "First encounter did not start")
local character = Instance.new("Model", workspace)
local root = Instance.new("Part", character)
root.Name = "HumanoidRootPart"
root.Anchored = true
local humanoid = Instance.new("Humanoid", character)
local attributes = { ElectricPassOwned = true, PulseCharges = 0 }
local player = {
	Parent = game:GetService("Players"), Character = character, UserId = -222,
	GetAttribute = function(_, name) return attributes[name] end,
	SetAttribute = function(_, name, value) attributes[name] = value end,
}
root.Position = Vector3.new(48, 4, 3)
local direction = (Vector3.new(38, 4, 2) - root.Position).Unit
assert(api.shoot(player, direction) == "empty", "Buying a cosmetic granted a weapon")
attributes.HasPulse, attributes.PulseCharges = true, 2
assert(api.shoot(player, direction) == "hit", "First pulse missed nearby zombie")
task.wait(cfg.PulseCooldownSeconds + 0.1)
assert(api.shoot(player, direction) == "stopped", "Second pulse failed")
assert(attributes.PulseCharges == 0, "Shots did not consume both charges")
api.tick()
assert(api.rescue.stage == 2 and api.rescue.civilianPrompt.Enabled, "Alma interaction failed to activate")
assert(not api.rescue:interact(player), "Wrong path auto-completed rescue")
root.Position = Vector3.new(32, 3, -12)
assert(api.rescue:interact(player), "Alma cannot be escorted")
local spent = 0
while api.rescue.stage == 3 and spent < 160 do
	api.tick()
	spent += 1
end
assert(api.rescue.stage == 4, ("Alma failed to reach shelter (%d, %.1f %.1f)"):format(api.rescue.stage, api.rescue.civilian.x, api.rescue.civilian.z))
assert(not api.rescue:interact(player), "Far-away user could finish rescue")
root.Position = Vector3.new(-32, 3, -12)
assert(api.rescue:interact(player) and api.rescue.stage == 5, "Could not complete opening rescue")
assert(select(3, api.counts()) == 1, "First rescue not reflected in score")
assert(not api.rescue:interact(player) and select(3, api.counts()) == 1, "Rescue counted twice")
api.start()
assert(api.round() == 2 and api.rescue.stage == 0 and api.rescue.civilian.health ~= "rescued" and select(3, api.counts()) == 0, "Opening rescue polluted next round")
print("PANDEMIA RESCUE PASS", spent * cfg.TickSeconds, "seconds for escort; imported shelves/radio, R15 joints, aim, wrong path rejected, rescue scoring once, next round")
