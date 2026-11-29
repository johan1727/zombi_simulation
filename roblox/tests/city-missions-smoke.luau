local server = game:GetService("ServerScriptService").Server
local CityMissions = require(server.CityMissions)
local perimeter = workspace.PandemiaWorld:FindFirstChild("CityPerimeter")
assert(perimeter and #perimeter:GetChildren() == 16, "Missing city boundaries")
for _, barrier in ipairs(perimeter:GetChildren()) do
	if barrier.Name ~= "ConvoyGate" then
		assert(barrier.Anchored and barrier.CanCollide, "Perimeter doesn't block avatars")
	end
end
local city = workspace.PandemiaWorld.City
assert(city.CityMissions.Pharmacy.EntranceDoor.CanCollide)
assert(city.CityMissions.Shelter.EntranceDoor:FindFirstChildWhichIsA("ProximityPrompt"))
local citizen = workspace.PandemiaWorld.People.citizen_1
assert(citizen:FindFirstChildWhichIsA("Motor6D"), "Missing articulated civilian")
local players = game:GetService("StarterPlayer").StarterPlayerScripts
assert(players.StreetPeople:IsA("LocalScript") and players.StreetClient.Source:find('"MiniMap"', 1, true))

local fixture = Instance.new("Folder")
fixture.Parent = workspace
local missions = CityMissions.new(fixture, Vector3.zero, Vector3.new(60, 0, 0))
local avatar = Instance.new("Model")
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Parent = avatar
local humanoid = Instance.new("Humanoid")
humanoid.Parent = avatar
local player = { UserId = 22, Character = avatar }
local other = { UserId = 23, Character = avatar }
missions:start()
root.Position = Vector3.new(400, 3, 400)
missions:interact(player, "pickup")
assert(missions.stage == 1, "Remote pickup should fail")
root.Position = missions.supply.Position
missions:interact(player, "pickup")
assert(missions.stage == 2 and missions.sites:GetAttribute("Carrier") == player.UserId)
missions:drop(player)
assert(missions.stage == 1 and missions.pickupPrompt.Enabled, "Carrier leaving should release the supplies")
missions:interact(player, "pickup")
root.Position = missions.delivery.Position
missions:interact(other, "delivery")
assert(missions.stage == 2, "Another player cannot turn in carried supplies")
humanoid.Health = 50
missions:interact(player, "delivery")
assert(missions.stage == 3 and humanoid.Health == humanoid.MaxHealth, "Delivery failed or did not heal")
root.Position = missions.radio.Position
missions:interact(player, "radio")
assert(missions.stage == 4 and not missions.radioPrompt.Enabled, "Radio must count exactly once")
missions:finish()
assert(missions.stage == 0 and not missions.pickupPrompt.Enabled, "Mission prompts should close at round end")
avatar:Destroy()
fixture:Destroy()
print("PANDEMIA CITY PASS: perimeter, interiors, articulated civilians, minimap, solo mission, disconnect recovery")
