-- Integration of the real server script with a deterministic test clock and
-- one lightweight fake Player. Roblox services, world construction, Convoy
-- rules, server callbacks, and state transitions remain the production code.
-- Progression effects and role FireClient are stubbed because RunScript cannot
-- create a Roblox Player or persist DataStore state for this isolated place.
local replicatedStorage = game:GetService("ReplicatedStorage")
local serverScript = game:GetService("ServerScriptService"):FindFirstChild("Server")
assert(serverScript and serverScript:IsA("Script"), "Server Script is missing")
local clientScript = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client")
assert(clientScript and clientScript:IsA("LocalScript"), "Client LocalScript is missing")

local Config = require(replicatedStorage.Shared.Config)
assert(Config.PaintPassId == 0, "Integration must not run with an active pass")
Config.StreetView = false
Config.PracticeSeconds = 2
Config.RoundSeconds = 5
Config.EvacuationWindowSeconds = 2
Config.RoundIntermissionSeconds = 2
Config.TickSeconds = 0.1
Config.StateUpdateSeconds = 1
for _, difficulty in ipairs(Config.DifficultyModes) do
	difficulty.rescueTarget = 1
end

local function assertContains(source, needle, message)
	assert(source:find(needle, 1, true), message)
end

-- Check the actual client handlers: the preview callback only sets a local
-- highlight, and the only purchase prompt is guarded by an assigned pass ID.
local clientSource = clientScript.Source
local previewStart = assert(clientSource:find("previewButton.Activated:Connect(function()", 1, true))
local previewEnd = assert(clientSource:find("local function requestCosmetic", previewStart, true))
local previewHandler = clientSource:sub(previewStart, previewEnd - 1)
assertContains(previewHandler, "previewingFounder = true", "Founder preview does not enable its local effect")
assertContains(previewHandler, "refreshCosmeticHighlight()", "Founder preview does not render the local highlight")
assert(not previewHandler:find("MarketplaceService", 1, true), "Founder preview must not access MarketplaceService")
assert(not previewHandler:find("PromptGamePassPurchase", 1, true), "Founder preview must never prompt a purchase")
assert(clientSource:find("MarketplaceService.PromptGamePassPurchase", 1, true), "Purchase handler is missing")
assertContains(clientSource, "elseif passId > 0 and ownsPass == false and passPrice", "Purchase handler is not gated on a real pass ID and price")

local function signalStub()
	return { Connect = function() return { Disconnect = function() end } end }
end

local attrs = {}
local fakePlayer = {
	UserId = 902104,
	Character = nil,
	CharacterAdded = signalStub(),
	SetAttribute = function(self, key, value) attrs[key] = value end,
	GetAttribute = function(self, key) return attrs[key] end,
}
local fakePlayers = {
	NumPlayers = 1,
	PlayerAdded = signalStub(),
	PlayerRemoving = signalStub(),
	GetPlayers = function() return { fakePlayer } end,
	GetPlayerByUserId = function(_, userId) return if userId == fakePlayer.UserId then fakePlayer else nil end,
}
fakePlayer.Parent = fakePlayers

local source = serverScript.Source
local function replaceOnce(text, old, replacement, message)
	local first, last = text:find(old, 1, true)
	assert(first, message)
	assert(not text:find(old, last + 1, true), "Expected a unique instrumentation point: " .. old)
	return text:sub(1, first - 1) .. replacement .. text:sub(last + 1)
end

source = replaceOnce(source,
	"local Players = game:GetService(\"Players\")",
	"local Players = __PANDEMIA_TEST_PLAYERS",
	"Could not inject the test Player service")
source = replaceOnce(source,
	"local Progression = require(script.Progression)",
	"local Progression = __PANDEMIA_TEST_PROGRESSION",
	"Could not inject the progression stub")
source = replaceOnce(source,
	"roleRemote:FireClient(player, selectedRole)",
	"__PANDEMIA_TEST_ROLE_REMOTE_STUBBED = true",
	"Could not isolate the fake Player from the Roblox-only client remote")
source = replaceOnce(source,
	"orderRemote.OnServerEvent:Connect(function(player, agentId, x, z)",
	"__PANDEMIA_TEST_ORDER = function(player, agentId, x, z)",
	"Could not expose the real order callback")
source = replaceOnce(source,
	"orderAcceptedRemote:FireClient(player, agent.goalX, agent.goalZ)",
	"__PANDEMIA_TEST_ORDER_REPLY(player, agent.goalX, agent.goalZ)",
	"Could not capture the order reply")
source = replaceOnce(source,
	"end)\n\nreadyRemote.OnServerEvent:Connect",
	"end\n\nreadyRemote.OnServerEvent:Connect",
	"Could not close the test order callback")
source = replaceOnce(source,
	"departureRemote.OnServerEvent:Connect(function(player, votedRound)",
	"__PANDEMIA_TEST_VOTE_DEPARTURE = function(player, votedRound)",
	"Could not expose the real departure-vote callback")
source = replaceOnce(source,
	"end)\n\nlocal lastDifficultyVoteAt = {}",
	"end\n\nlocal lastDifficultyVoteAt = {}",
	"Could not close the test departure-vote callback")
source = replaceOnce(source,
	"chooseRoleRemote.OnServerEvent:Connect(function(player, role)",
	"__PANDEMIA_TEST_CHOOSE_ROLE = function(player, role)",
	"Could not expose the actual role selection callback")
source = replaceOnce(source,
	"end)\n\nPlayers.PlayerAdded:Connect",
	"end\n\nPlayers.PlayerAdded:Connect",
	"Could not close the role selection callback")

local tickLoop = [[task.spawn(function()
	while true do
		local startedAt = os.clock()
		simulateTick()
		task.wait(math.max(0, Config.TickSeconds - (os.clock() - startedAt)))
	end
end)]]
local exposedApi = [[__PANDEMIA_TEST_API = {
	simulateTick = simulateTick,
	entities = entities,
	getState = function() return roundNumber, roundOver, roundHasStarted, extractionActive, roundResult, roundResetAt end,
	setRoundAwarded = function(value) roundAwarded = value end,
	order = __PANDEMIA_TEST_ORDER,
	chooseRole = __PANDEMIA_TEST_CHOOSE_ROLE,
	assignRole = assignRole,
	releaseRole = releaseRole,
	crewCount = crewCount,
	activeMapBlockades = function() return activeMapBlockades end,
	moveAxis = moveAxis,
	findTreatableCitizen = findTreatableCitizen,
	voteDeparture = __PANDEMIA_TEST_VOTE_DEPARTURE,
}]]
source = replaceOnce(source, tickLoop, exposedApi, "Could not replace the real-time loop with deterministic ticks")

local progressionStub = {
	Load = function() end,
	Save = function() end,
	Forget = function() end,
	RecordAbility = function() end,
	BuyOrEquipCosmetic = function() return false end,
	AwardRound = function() return nil end,
}
local testClock = 100
local runServer, compileError = loadstring(source, "PANDEMIA_FOUNDER_INTEGRATION")
assert(runServer, "Server failed to compile: " .. tostring(compileError))
local environment = getfenv(runServer)
environment.script = serverScript
environment.__PANDEMIA_TEST_PLAYERS = fakePlayers
environment.__PANDEMIA_TEST_PROGRESSION = progressionStub
local orderReply = nil
environment.__PANDEMIA_TEST_ORDER_REPLY = function(player, x, z)
	orderReply = { player = player, x = x, z = z }
end
environment.os = { clock = function() return testClock end, time = os.time }

local started, runError = pcall(runServer)
assert(started, "Server failed during integration setup: " .. tostring(runError))
local api = environment.__PANDEMIA_TEST_API
assert(api, "Integration hooks were not installed")
local function state()
	local round, ended, startedRound, extraction, result, resetAt = api.getState()
	return { round = round, ended = ended, started = startedRound, extraction = extraction, result = result, resetAt = resetAt }
end

api.simulateTick()
assert(state().ended and not state().started, "Server did not remain in safe practice during its countdown")
local assignedRole = attrs.AgentRole
local otherRole = if assignedRole == "Police" then "Paramedic" else "Police"
api.order(fakePlayer, otherRole, 57, -74)
assert(orderReply == nil, "An order for a teammate was acknowledged")
api.order(fakePlayer, assignedRole, 57, -74)
assert(orderReply and orderReply.player == fakePlayer and orderReply.x == 64 and orderReply.z == -64,
	"The reply must confirm the exact snapped destination to the sender")
assert(assignedRole == "Police")
api.chooseRole(fakePlayer, "Paramedic")
assert(attrs.AgentRole == "Paramedic" and api.crewCount() == 1, "Swapping must free the previous role")
local extraPlayers = {}
for offset, expected in ipairs({ "Police", "Megaphone", "Worker", "Spectator" }) do
	local attributes = {}
	local extra = {
		Parent = fakePlayers,
		UserId = fakePlayer.UserId + offset,
		SetAttribute = function(_, key, value) attributes[key] = value end,
		GetAttribute = function(_, key) return attributes[key] end,
	}
	api.assignRole(extra)
	assert(attributes.AgentRole == expected, "Unexpected role for client " .. tostring(offset + 1))
	table.insert(extraPlayers, extra)
end
assert(api.crewCount() == 4, "A fifth client must not share an agent")
api.chooseRole(fakePlayer, "Police")
assert(attrs.AgentRole == "Paramedic", "A player must not take an occupied role")
for _, extra in ipairs(extraPlayers) do
	api.releaseRole(extra)
end
api.chooseRole(fakePlayer, "Police")
assert(attrs.AgentRole == "Police" and api.crewCount() == 1, "A vacant role must be claimable again")

local nearlyTurned = { kind = "citizen", health = "incubating", x = 2, z = 0, infectionTicks = 45 }
local treatable = { kind = "citizen", health = "incubating", x = 8, z = 0, infectionTicks = 90 }
table.insert(api.entities, nearlyTurned)
table.insert(api.entities, treatable)
assert(api.findTreatableCitizen({ x = 0, z = 0 }) == treatable, "An incurable nearby citizen must not hide a treatable one")
table.remove(api.entities)
assert(api.findTreatableCitizen({ x = 0, z = 0 }) == nil, "Incurable targets are ineligible")
table.remove(api.entities)

local blockades = api.activeMapBlockades()
table.insert(blockades, { x = 5, z = 0, halfWidth = 1, halfDepth = 3 })
local zombie = { kind = "citizen", health = "zombie", x = 0, z = 0 }
for _ = 1, 50 do
	api.moveAxis(zombie, 10, 10, 22)
	assert(not (math.abs(zombie.x - 5) < 1 and math.abs(zombie.z) < 3), "Zombie crossed the barricade")
end
assert(math.abs(zombie.x - 10) <= 1 and math.abs(zombie.z - 10) <= 1, "Zombie did not reach the destination via a detour")
table.remove(blockades)
print("GAMEPLAY FIX PASS: exclusive roles, vacancies, eligible medic target, and barricade detour")
testClock += Config.PracticeSeconds
api.simulateTick()
assert(state().started and not state().ended and state().round == 1, "Practice did not advance into round one")

local rescuedOne = false
for _, entity in ipairs(api.entities) do
	if entity.kind == "citizen" and not rescuedOne then
		entity.health = "rescued"
		rescuedOne = true
	end
end
assert(rescuedOne, "No civilian available to seed the evacuation integration case")
for _ = 1, math.floor((Config.RoundSeconds - Config.EvacuationWindowSeconds) / Config.TickSeconds) do
	api.simulateTick()
end
assert(state().extraction, "Convoy did not open at the configured boarding window")
api.voteDeparture(fakePlayer, state().round)
api.setRoundAwarded(true) -- Mute only persistence/reward side effects on a fake Player.
api.simulateTick()
assert(state().ended and state().result == "departed", "A valid majority vote did not finish the round as a win")

testClock = state().resetAt
api.simulateTick()
assert(state().started and state().round == 2, "Victory intermission did not start the next round")

for _, entity in ipairs(api.entities) do
	if entity.kind == "citizen" then
		entity.health = "zombie"
	end
end
api.setRoundAwarded(true)
api.simulateTick()
assert(state().ended and state().result == "lost", "Zero surviving civilians did not produce a defeat")

testClock = state().resetAt
api.simulateTick()
assert(state().started and state().round == 3, "Defeat intermission did not start the following round")

print("FOUNDER INTEGRATION PASS: practice → boarding → valid vote → victory → round 2 → defeat → round 3; preview is visual-only and purchase requires PaintPassId > 0")
