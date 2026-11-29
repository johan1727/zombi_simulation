local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Test = game:GetService("StudioTestService")

if not RunService:IsStudio() or game.PlaceId ~= 0 or Test:GetTestArgs() ~= "PandemiaBehaviorPlaytest" then return end

local channel = Instance.new("RemoteEvent")
channel.Name = "PlaytestTelemetry"
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local cfg = require(ReplicatedStorage.Shared.Config)
local clock = os.clock()
local seen = {}
local actions = { orderRequests = 0, orderAccepted = 0, abilityRequests = 0, abilityAcknowledged = 0, abilityMissed = 0 }
local agentsMoving = {}
local agentOrders = {}
local summaries = {}
channel.OnServerEvent:Connect(function(player, event, packet)
	if event == "connected" then
		seen[player] = true
	elseif event == "state" and seen[player] and type(packet) == "table" then
		summaries[player] = packet
	elseif event == "orderAccepted" or event == "abilityAcknowledged" or event == "abilityMissed" then
		actions[event] += 1
		if event == "orderAccepted" then
			agentOrders[player] = true
		end
	end
end)
channel.Parent = ReplicatedStorage
remotes.IssueOrder.OnServerEvent:Connect(function()
	actions.orderRequests += 1
end)
remotes.UseAbility.OnServerEvent:Connect(function()
	actions.abilityRequests += 1
end)


local function report(status, outcome, state)
	local orders, moving = 0, 0
	for _ in pairs(agentOrders) do orders += 1 end
	for _ in pairs(agentsMoving) do moving += 1 end
	local result = string.format("%s | %s | clientes=%d roles_con_orden=%d agentes_en_movimiento=%d solicitudes=%d órdenes_confirmadas=%d habilidades=%d reconocidas=%d sin_objetivo=%d rescates=%d cuota=%d zombis=%d segundos_juego=%.1f",
		status, outcome, Players.NumPlayers, orders, moving, actions.orderRequests, actions.orderAccepted,
		actions.abilityRequests, actions.abilityAcknowledged, actions.abilityMissed,
		state.rescued or 0, state.rescueTarget or 0, state.zombies or 0, state.elapsed or 0)
	print("PANDEMIA PLAYTEST " .. result)
	Test:EndTest(result)
end

local people = workspace:WaitForChild("PandemiaWorld"):WaitForChild("People")
local previous = {}
local lastSnapshot = -10
local latest = {}
local addedFourth = false
while task.wait(0.5) do
	local count = 0
	for _, player in Players:GetPlayers() do
		if seen[player] then count += 1 end
		local packet = summaries[player]
		if packet and (packet.elapsed or 0) >= (latest.elapsed or 0) then latest = packet end
	end
	if count == 3 and not addedFourth then
		addedFourth = true
		print("PANDEMIA PLAYTEST three clients connected; launching fourth")
		Test:AddPlayers(1)
	elseif count == 4 then
		channel:SetAttribute("Started", true)
	end
	if (latest.elapsed or 0) > 0 then
		local scene = {}
		for _, root in people:GetChildren() do
			local role = root:GetAttribute("AgentId")
			if not role then continue end
			if previous[role] and (previous[role] - root.Position).Magnitude > 0.1 then
				agentsMoving[role] = true
			end
			previous[role] = root.Position
			table.insert(scene, string.format("%s:%d,%d", role, root.Position.X, root.Position.Z))
		end
		if latest.elapsed - lastSnapshot >= 10 then
			lastSnapshot = latest.elapsed
			print(string.format("PANDEMIA PLAYTEST SNAPSHOT %.0f rescued=%d zombies=%d %s",
				latest.elapsed, latest.rescued, latest.zombies, table.concat(scene, " ")))
		end
	end
	if latest.ended and (latest.elapsed or 0) > 0 then
		local validates = count == 4
		for _, player in Players:GetPlayers() do validates = validates and agentOrders[player] == true end
		report(if validates then "PASS" else "FAIL", latest.outcome or "sin resultado", latest)
		break
	end
	if os.clock() - clock > cfg.PracticeSeconds + cfg.RoundSeconds + 95 then
		report("FAIL", "tiempo máximo de prueba", latest)
		break
	end
end
