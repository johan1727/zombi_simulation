local serverScriptService = game:GetService("ServerScriptService")
local replicatedStorage = game:GetService("ReplicatedStorage")

local serverScript = serverScriptService:FindFirstChild("Server")
assert(serverScript, "Rojo place is missing ServerScriptService.Server")
assert(serverScript and serverScript:IsA("Script"), "Server script is missing")
assert(replicatedStorage:FindFirstChild("Shared"), "Shared module folder is missing")
local progressionModule = serverScript:FindFirstChild("Progression")
assert(progressionModule and progressionModule:IsA("ModuleScript"), "Progression module is missing")
local progressionLoaded, progression = pcall(require, progressionModule)
assert(progressionLoaded, "Progression must load before DataStore is available: " .. tostring(progression))

local source = serverScript.Source
source = source:gsub("local Progression = require%(script%.Progression%)", "local Progression = __PANDEMIA_SMOKE_PROGRESSION")
local runServer, compileError = loadstring(source, "PANDEMIA_SERVER_SMOKE")
assert(runServer, "Server script did not compile in Studio: " .. tostring(compileError))
getfenv(runServer).script = serverScript
-- Local command-line places cannot access DataStore, so isolate persistence from
-- this startup/world smoke test. DataStore behavior still needs a published test.
getfenv(runServer).__PANDEMIA_SMOKE_PROGRESSION = {
	Load = function() end,
	Save = function() end,
	Forget = function() end,
	RecordAbility = function() end,
	BuyOrEquipCosmetic = function() return false end,
	AwardRound = function() return nil end,
}
local started, runError = pcall(runServer)
assert(started, "Server script failed during startup: " .. tostring(runError))

local world = workspace:FindFirstChild("PandemiaWorld")
assert(world, "Server did not create PandemiaWorld")
local people = world:FindFirstChild("People")
assert(people, "Server did not create People folder")
local rootCount = 0
for _, object in ipairs(people:GetChildren()) do
	if object:GetAttribute("EntityId") ~= nil then
		rootCount += 1
	end
end
assert(rootCount == 124, "Expected 120 citizens + 4 roles, got " .. tostring(rootCount))
local totalInfectionBlockades = 0
local visibleInfectionBlockades = 0
for _, object in ipairs(world.City:GetDescendants()) do
	if object:IsA("BasePart") and object:GetAttribute("InfectionBlockade") == true then
		totalInfectionBlockades += 1
		if object.Transparency < 1 then
			visibleInfectionBlockades += 1
		end
	end
end
assert(totalInfectionBlockades == 6 and visibleInfectionBlockades == 2, "Expected two active infected roadblocks per zone")
assert(world.City:GetAttribute("ActiveRouteNodeCount") >= 60, "Selected map has too few traversable route nodes")
local routeProfile = world.City:GetAttribute("RouteProfile")
assert(routeProfile == "Central" or routeProfile == "Perimeter" or routeProfile == "Evacuation", "Selected map has no route profile")
assert(replicatedStorage.Remotes:FindFirstChild("IssueOrder"), "IssueOrder remote missing")
assert(replicatedStorage.Remotes:FindFirstChild("UseAbility"), "UseAbility remote missing")
assert(replicatedStorage.Remotes:FindFirstChild("AbilityStatus"), "AbilityStatus remote missing")
assert(replicatedStorage.Remotes:FindFirstChild("BuyCosmetic"), "BuyCosmetic remote missing")
assert(replicatedStorage.Remotes:FindFirstChild("CosmeticStatus"), "CosmeticStatus remote missing")
assert(replicatedStorage.Remotes:FindFirstChild("ReadyUp"), "ReadyUp remote missing")
assert(replicatedStorage.Remotes:FindFirstChild("VoteDifficulty"), "VoteDifficulty remote missing")
assert(replicatedStorage.Remotes:FindFirstChild("VoteDeparture"), "Convoy vote remote missing")
assert(world.City:FindFirstChild("Convoy"), "Convoy model missing")
assert(workspace.PandemiaWorld:FindFirstChild("BriefingLobby"), "Separate briefing room is missing")
local clientScripts = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
assert(clientScripts, "StarterPlayerScripts missing")
local clientScript = clientScripts:FindFirstChild("Client")
assert(clientScript and clientScript:IsA("LocalScript"), "Client LocalScript missing")
assert(clientScript.Source:find("playerGui:GetGuiObjectsAtPosition", 1, true), "Client is missing the valid PlayerGui hit-test")
assert(not clientScript.Source:find("GuiService:GetGuiObjectsAtPosition", 1, true), "Client still calls removed GuiService hit-test")
assert(clientScript.Source:find('TutorialTitle', 1, true), "Client is missing the onboarding tutorial")
assert(clientScript.Source:find('TutorialBack', 1, true) and clientScript.Source:find('SIGUIENTE · %d/4', 1, true), "Client is missing the four-step onboarding flow")
assert(clientScript.Source:find('HowToPlay', 1, true), "Client is missing the reopen-tutorial control")
assert(clientScript.Source:find('roleGuides', 1, true), "Client is missing role-specific guidance")
assert(clientScript.Source:find('EVACUAR  %d · %s', 1, true), "Client is missing the survival objective on the HUD")
assert(clientScript.Source:find('CosmeticShopShade', 1, true), "Client is missing the fixed-price cosmetic shop")
assert(clientScript.Source:find('TacticalMap', 1, true), "Client is missing the live minimap")
assert(clientScript.Source:find('PromptGameInvite', 1, true), "Client is missing the Roblox friend invite prompt")
assert(clientScript.Source:find('BriefingCityView', 1, true), "Client is missing the briefing/city view toggle")
assert(clientScript.Source:find('DifficultyVote', 1, true), "Client is missing the difficulty vote control")
assert(clientScript.Source:find('DailyRescues', 1, true), "Client is missing daily mission progress")
assert(clientScript.Source:find('CONVOY ABIERTO ·', 1, true), "Client is missing the extraction event HUD")
assert(clientScript.Source:find('PRÁCTICA SEGURA', 1, true), "Client is missing the safe-practice HUD")
assert(clientScript.Source:find('positionOnMiniMap(state.extractionX, state.extractionZ)', 1, true), "Client minimap is missing dynamic extraction positioning")
assert(clientScript.Source:find('SeasonTier', 1, true), "Client is missing the monthly season track HUD")
assert(clientScript.Source:find('EMPEZAR PARTIDA', 1, true) and clientScript.Source:find('LISTO ✓ · %d/%d', 1, true), "Client is missing the team ready-up control")
assert(source:find('ExtractionPad', 1, true), "Server is missing the extraction location")
assert(source:find('training = not roundHasStarted', 1, true), "Server is missing the safe-practice state")
assert(source:find('Config.PracticeSeconds', 1, true), "Server is missing the practice countdown")
assert(source:find('DISTRITO DE CUARENTENA', 1, true), "Server is missing the rotating city zones")
assert(source:find('extractionX = extractionPosition.X', 1, true), "Server is missing dynamic extraction coordinates")
assert(source:find('AnalyticsService:LogCustomEvent', 1, true), "Server is missing custom analytics events")
assert(source:find('AnalyticsService:LogOnboardingFunnelStepEvent', 1, true), "Server is missing onboarding analytics")
assert(source:find('local loggedFirstRounds = {}', 1, true), "First-round funnel analytics are not deduplicated")
assert(source:find('rotation = -90', 1, true) and source:find('rotation = 90', 1, true), "Server is missing rotated map variants")
assert(source:find('TriageHub', 1, true) and source:find('CheckpointArch', 1, true) and source:find('EvacTent', 1, true), "A map-specific landmark set is missing")
assert(source:find('object:GetAttribute("MapVariant")', 1, true), "Map-specific landmarks are not toggled by zone")
assert(source:find('mapBlockadeLayouts', 1, true) and source:find('activeMapBlockades', 1, true), "Map-specific infected chokepoints are missing")
assert(source:find('InfectionBlockade', 1, true) and source:find('blockade.halfWidth', 1, true), "Infected movement does not respect the selected map layout")
assert(source:find('routeProfile = "Central"', 1, true) and source:find('routeProfile = "Perimeter"', 1, true) and source:find('routeProfile = "Evacuation"', 1, true), "Map-specific civilian/infected routing profiles are missing")
assert(source:find('cityFolder:SetAttribute("RouteProfile"', 1, true) and source:find('activeRouteNodes = {}', 1, true), "Selected map does not apply a distinct route network")
assert(source:find('difficultyRemote.OnServerEvent', 1, true), "Server is missing validated team difficulty voting")
assert(source:find('activeDifficulty.infectionMultiplier', 1, true), "Difficulty does not change infection timing")
assert(source:find('activeDifficulty.zombieSpeedMultiplier', 1, true), "Difficulty does not change zombie speed")
assert(source:find('activeDifficulty.xpMultiplier', 1, true), "Difficulty does not change XP rewards")
print("PANDEMIA ROBLOX SMOKE PASS: server started, 124 people/remotes created, briefing lobby, four-step tutorial, difficulty voting, practice, three routed zones, two active infected roadblocks, and season HUD wired; roots=" .. rootCount)
