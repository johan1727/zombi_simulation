local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() or game.PlaceId ~= 0 then return end
local channel = ReplicatedStorage:WaitForChild("PlaytestTelemetry", 25)
if not channel then return end
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local cfg = require(ReplicatedStorage.Shared.Config)
local people = workspace:WaitForChild("PandemiaWorld"):WaitForChild("People")
local rng = Random.new(math.abs(player.UserId) + 3301)
local state, destination, votedRound
local cooldownUntil = 0
local nextMove = 0
local announced = false

remotes.MatchState.OnClientEvent:Connect(function(packet)
	state = packet
	channel:FireServer("state", packet)
end)
remotes.OrderAccepted.OnClientEvent:Connect(function(x, z)
	destination = Vector2.new(x, z)
	channel:FireServer("orderAccepted")
end)
remotes.AbilityStatus.OnClientEvent:Connect(function(_, seconds, message)
	cooldownUntil = os.clock() + math.max(seconds, 0.9)
	channel:FireServer(if message then "abilityMissed" else "abilityAcknowledged")
end)

local priorities = {
	Police = { zombie = 1.8, healthy = 0.4 },
	Paramedic = { incubating = 2.0, healthy = 0.35 },
	Megaphone = { healthy = 1.5 },
	Worker = { zombie = 1.25, healthy = 0.7 },
}
local ranges = { Police = 65, Paramedic = 26, Megaphone = 78, Worker = 47 }

local function observe(role)
	local agent
	for _, object in people:GetChildren() do
		if object:GetAttribute("AgentId") == role then
			agent = Vector2.new(object.Position.X, object.Position.Z)
			break
		end
	end
	if not agent then return end
	local best, bestScore = nil, 0
	local ability = false
	for _, object in people:GetChildren() do
		local health = object:GetAttribute("Health")
		local weight = health and priorities[role][health]
		if not weight then continue end
		local target = Vector2.new(object.Position.X, object.Position.Z)
		local distance = (target - agent).Magnitude
		local score = weight * (1 - distance / 180)
		if score > bestScore then
			best, bestScore = target, score
		end
		if distance < ranges[role] and weight >= 1 then
			ability = true
		end
	end
	return agent, best, ability
end

while task.wait(rng:NextNumber(0.65, 1.6)) do
	local role = player:GetAttribute("AgentRole")
	if not state or not role or not priorities[role] then continue end
	if not channel:GetAttribute("Started") then
		if not announced then
			announced = true
			channel:FireServer("connected")
		end
		continue
	end
	if state.ended then continue end
	if state.training then
		remotes.ReadyUp:FireServer()
		continue
	end
	local position, nearby, ability = observe(role)
	if not position then continue end
	local now = os.clock()
	if ability and now >= cooldownUntil and rng:NextNumber() > 0.18 then
		cooldownUntil = now + 1.3
		remotes.UseAbility:FireServer(role)
	end
	if state.canVoteDeparture and votedRound ~= state.roundNumber then
		votedRound = state.roundNumber
		remotes.VoteDeparture:FireServer(votedRound)
	end
	if now < nextMove then continue end
	nextMove = now + rng:NextNumber(3.2, 6.5)
	local target = nearby
	if state.extractionActive and (role ~= "Police" or not nearby) then
		target = Vector2.new(state.extractionX, state.extractionZ)
	end
	if not target or (target - position).Magnitude < 15 then
		local step = Vector2.new(rng:NextInteger(-1, 1) * cfg.CellSize, rng:NextInteger(-1, 1) * cfg.CellSize)
		target = position + step
	end
	local snapped = Vector2.new(math.clamp(math.round(target.X / cfg.CellSize) * cfg.CellSize, -cfg.MapHalfSize, cfg.MapHalfSize),
		math.clamp(math.round(target.Y / cfg.CellSize) * cfg.CellSize, -cfg.MapHalfSize, cfg.MapHalfSize))
	if snapped ~= destination and snapped ~= position then
		remotes.IssueOrder:FireServer(role, snapped.X, snapped.Y)
	end
end
