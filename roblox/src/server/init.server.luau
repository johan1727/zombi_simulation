-- PANDEMIA Roblox prototype: shared outbreak, server-owned orders, four co-op roles.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local AnalyticsService = game:GetService("AnalyticsService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rng = require(ReplicatedStorage.Shared.Rng)
local Convoy = require(ReplicatedStorage.Shared.Convoy)
local Progression = require(script.Progression)
local Hospital = require(script.Hospital)
local CityMissions = require(script.CityMissions)
local DistrictProps = require(script.DistrictProps)
local FirstRescue = require(script.FirstRescue)
local StreetNavigation = require(script.StreetNavigation)
local Founder = require(ReplicatedStorage.Shared.Founder)
local PulseEffects = require(ReplicatedStorage.Shared.PulseEffects)
local Survival = require(script.Survival)
local RescueGear = require(ReplicatedStorage.Shared.RescueGear)
local rng = Rng.new(Config.Seed)

local function logCustomEvent(player, eventName, value)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, eventName, value or 1)
	end)
end

local function logOnboardingStep(player, step, stepName)
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
end

local loggedSessions = {}
local function logPlayerJoined(player)
	if loggedSessions[player.UserId] then
		return
	end
	loggedSessions[player.UserId] = true
	logCustomEvent(player, "SessionJoined")
	logOnboardingStep(player, 1, "PlayerJoined")
end

local loggedFirstRounds = {}
local function logFirstRoundStarted(player)
	if loggedFirstRounds[player.UserId] then
		return
	end
	loggedFirstRounds[player.UserId] = true
	logOnboardingStep(player, 3, "FirstRoundStarted")
end

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local function makeRemote(name)
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local orderRemote = makeRemote("IssueOrder")
local orderAcceptedRemote = makeRemote("OrderAccepted")
local firstOrderLogged = {}
local abilityRemote = makeRemote("UseAbility")
local abilityStatusRemote = makeRemote("AbilityStatus")
local stateRemote = makeRemote("MatchState")
local roleRemote = makeRemote("RoleAssigned")
local summaryRemote = makeRemote("RoundSummary")
local buyCosmeticRemote = makeRemote("BuyCosmetic")
local cosmeticStatusRemote = makeRemote("CosmeticStatus")
local readyRemote = makeRemote("ReadyUp")
local difficultyRemote = makeRemote("VoteDifficulty")
local departureRemote = makeRemote("VoteDeparture")
local chooseRoleRemote = makeRemote("ChooseRole")
local pulseRemote = makeRemote("FirePulse")
makeRemote("EquipPulse").OnServerEvent:Connect(function(player, style)
	if PulseEffects.canEquip(player, style) then player:SetAttribute("EquippedPulse", style) end
end)
do
	local lastGesture = {}
	makeRemote("ConvoyGesture").OnServerEvent:Connect(function(player, index)
		if player:GetAttribute("ConvoyGesturesOwned") ~= true or typeof(index) ~= "number" then return end
		local gesture = Config.ConvoyGestures[index]
		if not gesture then return end
		local now = os.clock()
		if now < (lastGesture[player] or 0) then return end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local head = character and character:FindFirstChild("Head")
		if not head or not humanoid or humanoid.Health <= 0 then return end
		lastGesture[player] = now + 4
		local marker = Instance.new("BillboardGui")
		marker.Name = "ConvoyGesture"
		marker.StudsOffset = Vector3.new(0, 2.4, 0)
		marker.Size = UDim2.fromOffset(118, 30)
		marker.MaxDistance = 48
		marker.Parent = head
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.Text = gesture.message
		label.Font = Enum.Font.GothamBold
		label.TextSize = 15
		label.TextColor3 = Color3.fromRGB(180, 229, 255)
		label.BackgroundColor3 = Color3.fromRGB(22, 41, 52)
		label.Parent = marker
		game:GetService("Debris"):AddItem(marker, 2.5)
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator and humanoid.RigType == Enum.HumanoidRigType.R15 then
			local animation = Instance.new("Animation")
			animation.AnimationId = gesture.animation
			local ok, track = pcall(animator.LoadAnimation, animator, animation)
			if ok then
				track.Priority = Enum.AnimationPriority.Action
				track:Play()
				task.delay(3, function() track:Destroy() end)
			end
			animation:Destroy()
		end
	end)
	Players.PlayerRemoving:Connect(function(player) lastGesture[player] = nil end)
end
local pulseReady = {}

local priorWorld = Workspace:FindFirstChild("PandemiaWorld")
if priorWorld then
	priorWorld:Destroy()
end

local world = Instance.new("Folder")
world.Name = "PandemiaWorld"
world.Parent = Workspace

local cityFolder = Instance.new("Folder")
cityFolder.Name = "City"
cityFolder.Parent = world

local peopleFolder = Instance.new("Folder")
peopleFolder.Name = "People"
peopleFolder.Parent = world

local effectsFolder = Instance.new("Folder")
effectsFolder.Name = "Effects"
effectsFolder.Parent = world

local lobbyFolder = Instance.new("Folder")
lobbyFolder.Name = "BriefingLobby"
lobbyFolder.Parent = world

local function makePart(name, size, position, color, material, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makeDecoration(name, size, position, color, material, parent)
	local part = makePart(name, size, position, color, material, parent)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

-- A cool, hazy dusk palette helps the outbreak read clearly without hiding the map.
Lighting.ClockTime = 16.8
Lighting.Brightness = 2.35
Lighting.Ambient = Color3.fromRGB(104, 116, 126)
Lighting.OutdoorAmbient = Color3.fromRGB(137, 152, 160)
Lighting.EnvironmentDiffuseScale = 0.45
Lighting.EnvironmentSpecularScale = 0.35
Lighting.FogColor = Color3.fromRGB(116, 139, 145)
Lighting.FogStart = 520
Lighting.FogEnd = 1450

local atmosphere = Lighting:FindFirstChild("PandemiaAtmosphere") or Instance.new("Atmosphere")
atmosphere.Name = "PandemiaAtmosphere"
atmosphere.Color = Color3.fromRGB(178, 205, 202)
atmosphere.Decay = Color3.fromRGB(82, 113, 130)
atmosphere.Density = 0.16
atmosphere.Haze = 0.65
atmosphere.Glare = 0.08
atmosphere.Parent = Lighting

local colorGrade = Lighting:FindFirstChild("PandemiaColorGrade") or Instance.new("ColorCorrectionEffect")
colorGrade.Name = "PandemiaColorGrade"
colorGrade.Brightness = 0.025
colorGrade.Contrast = 0.06
colorGrade.Saturation = -0.04
colorGrade.TintColor = Color3.fromRGB(232, 244, 240)
colorGrade.Parent = Lighting

local bloom = Lighting:FindFirstChild("PandemiaBloom") or Instance.new("BloomEffect")
bloom.Name = "PandemiaBloom"
bloom.Intensity = 0.18
bloom.Size = 18
bloom.Threshold = 1.35
bloom.Parent = Lighting

local half = Config.MapHalfSize
local cell = Config.CellSize
local roadWidth = Config.RoadWidth

-- A real, separate briefing room gives new players a calm landing point before
-- they enter the city. It sits beyond the arena and has no effect on simulation.
local lobbyOrigin = Vector3.new(0, 0, half + Config.BriefingLobbyOffset)
makePart("BriefingFloor", Vector3.new(132, 2, 104), lobbyOrigin + Vector3.new(0, -1, 0), Color3.fromRGB(28, 48, 54), Enum.Material.Slate, lobbyFolder)
makeDecoration("BriefingAccent", Vector3.new(124, 0.35, 5), lobbyOrigin + Vector3.new(0, 0.2, -47), Color3.fromRGB(85, 220, 178), Enum.Material.Neon, lobbyFolder)
makePart("BriefingBackWall", Vector3.new(132, 22, 3), lobbyOrigin + Vector3.new(0, 11, -50), Color3.fromRGB(35, 57, 64), Enum.Material.Metal, lobbyFolder)
makePart("BriefingLeftWall", Vector3.new(3, 18, 104), lobbyOrigin + Vector3.new(-64.5, 9, 0), Color3.fromRGB(35, 57, 64), Enum.Material.Metal, lobbyFolder)
makePart("BriefingRightWall", Vector3.new(3, 18, 104), lobbyOrigin + Vector3.new(64.5, 9, 0), Color3.fromRGB(35, 57, 64), Enum.Material.Metal, lobbyFolder)
for _, xOffset in ipairs({ -47, -24, 0, 24, 47 }) do
	makeDecoration("BriefingLight", Vector3.new(1.2, 0.4, 2), lobbyOrigin + Vector3.new(xOffset, 14, 44), Color3.fromRGB(255, 209, 133), Enum.Material.Neon, lobbyFolder)
end
local briefingBoard = makePart("BriefingBoard", Vector3.new(48, 20, 1.2), lobbyOrigin + Vector3.new(0, 11, -48), Color3.fromRGB(16, 31, 37), Enum.Material.Metal, lobbyFolder)
local briefingBillboard = Instance.new("BillboardGui")
briefingBillboard.Name = "BriefingTitle"
briefingBillboard.Size = UDim2.fromOffset(520, 140)
briefingBillboard.StudsOffset = Vector3.new(0, 0, -2)
briefingBillboard.AlwaysOnTop = true
briefingBillboard.Enabled = not Config.StreetView
briefingBillboard.Adornee = briefingBoard
briefingBillboard.Parent = lobbyFolder
local briefingText = Instance.new("TextLabel")
briefingText.Size = UDim2.fromScale(1, 1)
briefingText.BackgroundTransparency = 1
briefingText.Font = Enum.Font.GothamBlack
briefingText.Text = "PANDEMIA\nCENTRO DE MANDO"
briefingText.TextColor3 = Color3.fromRGB(140, 231, 187)
briefingText.TextScaled = true
briefingText.TextWrapped = true
briefingText.Parent = briefingBillboard

makePart("CityGround", Vector3.new(half * 2 + 8, 2, half * 2 + 8), Vector3.new(0, -1, 0), Color3.fromRGB(70, 91, 83), Enum.Material.Grass, cityFolder)

local boundary = half + 3
local perimeterGates = {}
if Config.StreetView then
	local perimeter = Instance.new("Folder")
	perimeter.Name = "CityPerimeter"
	perimeter.Parent = world
	for _, sign in ipairs({ -1, 1 }) do
		for _, alongX in ipairs({ true, false }) do
			local length = (boundary + 1) * 2
			local wallSize = if alongX then Vector3.new(length, 7, 2) else Vector3.new(2, 7, length)
			local wallPosition = if alongX then Vector3.new(0, 3.5, sign * boundary) else Vector3.new(sign * boundary, 3.5, 0)
			local wallColor = Color3.fromRGB(83, 103, 111)
			local span = (length - 17) / 2
			local onAxis = if alongX then Vector3.xAxis else Vector3.zAxis
			local segmentSize = if alongX then Vector3.new(span, 7, 2) else Vector3.new(2, 7, span)
			for _, side in ipairs({ -1, 1 }) do
				makePart("PerimeterWall", segmentSize, wallPosition + onAxis * side * (span / 2 + 8.5),
					wallColor, Enum.Material.Concrete, perimeter)
			end
			local gateSize = if alongX then Vector3.new(17, 7, 1) else Vector3.new(1, 7, 17)
			local gate = makeDecoration("ConvoyGate", gateSize, wallPosition, Color3.fromRGB(156, 111, 55), Enum.Material.Metal, perimeter)
			table.insert(perimeterGates, { part = gate, closed = gate.CFrame })
			local guard = makePart("PerimeterGuard", Vector3.new(wallSize.X, 90, wallSize.Z),
				wallPosition + Vector3.new(0, 45, 0), Color3.new(), nil, perimeter)
			guard.Transparency = 1
			guard.CanTouch = false
			guard.CanQuery = false
		end
	end
end

local streetNodes = {}
for index = 0, Config.GridCells do
	local lane = -half + index * cell
	makeDecoration("RoadX", Vector3.new(half * 2, 0.2, roadWidth), Vector3.new(0, 0.2, lane), Color3.fromRGB(45, 58, 66), Enum.Material.Asphalt, cityFolder)
	makeDecoration("RoadZ", Vector3.new(roadWidth, 0.2, half * 2), Vector3.new(lane, 0.21, 0), Color3.fromRGB(45, 58, 66), Enum.Material.Asphalt, cityFolder)
	-- Raised sidewalks frame each block and make the street grid readable at a glance.
	local curbOffset = roadWidth / 2 + 3.5
	for _, side in ipairs({ -1, 1 }) do
		makeDecoration("SidewalkX", Vector3.new(half * 2, 0.55, 5), Vector3.new(0, 0.48, lane + side * curbOffset), Color3.fromRGB(139, 150, 148), Enum.Material.Concrete, cityFolder)
		makeDecoration("SidewalkZ", Vector3.new(5, 0.55, half * 2), Vector3.new(lane + side * curbOffset, 0.49, 0), Color3.fromRGB(139, 150, 148), Enum.Material.Concrete, cityFolder)
	end
	-- Short broken lane markings stay legible without filling the road with parts.
	for dashIndex = 0, math.floor((half * 2 - 28) / 56) do
		local along = -half + 28 + dashIndex * 56
		makeDecoration("LaneDashX", Vector3.new(15, 0.08, 0.55), Vector3.new(along, 0.36, lane), Color3.fromRGB(224, 211, 166), Enum.Material.SmoothPlastic, cityFolder)
		makeDecoration("LaneDashZ", Vector3.new(0.55, 0.08, 15), Vector3.new(lane, 0.37, along), Color3.fromRGB(224, 211, 166), Enum.Material.SmoothPlastic, cityFolder)
	end
	for other = 0, Config.GridCells do
		table.insert(streetNodes, Vector2.new(lane, -half + other * cell))
	end
end
local activeRouteNodes = streetNodes

-- A few zebra crossings landmark the main intersections rather than cluttering every block.
for _, nodeIndex in ipairs({ Config.GridCells / 2 - 2, Config.GridCells / 2, Config.GridCells / 2 + 2 }) do
	local lane = -half + nodeIndex * cell
	for _, crossIndex in ipairs({ Config.GridCells / 2 - 2, Config.GridCells / 2, Config.GridCells / 2 + 2 }) do
		local crossLane = -half + crossIndex * cell
		for stripe = -2, 2 do
			local offset = stripe * 2.4
			makeDecoration("CrosswalkX", Vector3.new(0.75, 0.09, roadWidth - 2), Vector3.new(lane + offset, 0.38, crossLane), Color3.fromRGB(211, 215, 204), Enum.Material.SmoothPlastic, cityFolder)
			makeDecoration("CrosswalkZ", Vector3.new(roadWidth - 2, 0.09, 0.75), Vector3.new(lane, 0.39, crossLane + offset), Color3.fromRGB(211, 215, 204), Enum.Material.SmoothPlastic, cityFolder)
		end
	end
end

local buildingColors = {
	Color3.fromRGB(69, 91, 105),
	Color3.fromRGB(111, 101, 91),
	Color3.fromRGB(78, 105, 101),
	Color3.fromRGB(100, 103, 119),
	Color3.fromRGB(117, 107, 91),
}
local windowColors = {
	Color3.fromRGB(60, 118, 139),
	Color3.fromRGB(72, 131, 145),
	Color3.fromRGB(255, 184, 102),
}
local hospital
local cityMissions = if Config.StreetView then CityMissions.new(cityFolder,
	Vector3.new(cell / 2, 0, -cell / 2), Vector3.new(-cell / 2, 0, -cell / 2)) else nil
local expandedDistrict = if cityMissions then require(script.ExpansionDistrict).new(cityFolder, half) else nil
if cityMissions then
	DistrictProps.addBuildings(cityFolder)
	task.spawn(DistrictProps.add, cityFolder)
end
for xIndex = 0, Config.GridCells - 1 do
	for zIndex = 0, Config.GridCells - 1 do
		local x = -half + cell * (xIndex + 0.5)
		local z = -half + cell * (zIndex + 0.5)
		local height = rng:integer(28, 78)
		local color = buildingColors[rng:integer(1, #buildingColors)]
		if Config.StreetView and xIndex == Config.GridCells / 2 and zIndex == xIndex then
			hospital = Hospital.build(cityFolder, Vector3.new(x, 0, z))
			continue
		end
		if cityMissions and zIndex == Config.GridCells / 2 - 1
			and (xIndex == zIndex or xIndex == zIndex + 1) then continue end
		if expandedDistrict and expandedDistrict.replaces(x, z) then continue end
		local width = cell - roadWidth - 6
		local depth = cell - roadWidth - 6
		local building = makePart(
			("Block_%02d_%02d"):format(xIndex + 1, zIndex + 1),
			Vector3.new(width, height, depth),
			Vector3.new(x, height / 2, z),
			color,
			Enum.Material.Concrete,
			cityFolder
		)
		building:SetAttribute("Building", true)

		-- Rooftop parapet, plant equipment, and occasional setbacks break up the box silhouettes.
		makeDecoration("RoofCap", Vector3.new(width + 2, 1.2, depth + 2), Vector3.new(x, height + 0.45, z), color:Lerp(Color3.fromRGB(35, 48, 58), 0.55), Enum.Material.Concrete, cityFolder)
		local rooftopY = height + 1.5
		local roofShift = ((xIndex + zIndex) % 2 == 0) and -7 or 7
		makeDecoration("RoofUnit", Vector3.new(10, 4, 8), Vector3.new(x + roofShift, rooftopY + 2, z - 6), Color3.fromRGB(59, 72, 78), Enum.Material.Metal, cityFolder)
		makeDecoration("RoofVent", Vector3.new(5, 2.2, 5), Vector3.new(x - roofShift, rooftopY + 1.1, z + 7), Color3.fromRGB(81, 92, 93), Enum.Material.Metal, cityFolder)
		if (xIndex * 3 + zIndex) % 4 == 0 then
			makeDecoration("RoofPenthouse", Vector3.new(width * 0.48, 7, depth * 0.46), Vector3.new(x - 5, height + 4.8, z + 4), color:Lerp(Color3.fromRGB(37, 52, 61), 0.35), Enum.Material.Concrete, cityFolder)
		end

		-- Two visible elevations use inset panes with a sparse warm light pattern.
		local rows = math.clamp(math.floor((height - 5) / 14), 2, 4)
		for row = 1, rows do
			local windowY = 6 + (row - 1) * 13
			for column = 1, 3 do
				local warmWindow = (xIndex * 7 + zIndex * 11 + row * 3 + column) % 8 == 0
				local paneColor = if warmWindow then windowColors[3] else windowColors[1 + ((row + column) % 2)]
				local paneMaterial = if warmWindow then Enum.Material.Neon else Enum.Material.Glass
				local xOffset = (column - 2) * 10
				local zOffset = (column - 2) * 10
				local frontPane = makeDecoration("Window", Vector3.new(6, 5, 0.22), Vector3.new(x + xOffset, windowY, z + depth / 2 + 0.16), paneColor, paneMaterial, cityFolder)
				local sidePane = makeDecoration("Window", Vector3.new(0.22, 5, 6), Vector3.new(x + width / 2 + 0.16, windowY, z + zOffset), paneColor, paneMaterial, cityFolder)
				frontPane.Transparency = if warmWindow then 0.04 else 0.12
				sidePane.Transparency = if warmWindow then 0.04 else 0.12
			end
		end
	end
end

-- Small park islands and warm street lamps add human scale to the otherwise dense grid.
for block = 0, 15 do
	local xLane = -half + ((block * 3 + 2) % (Config.GridCells + 1)) * cell
	local zLane = -half + ((block * 5 + 3) % (Config.GridCells + 1)) * cell
	local side = if block % 2 == 0 then 1 else -1
	local treeX = xLane + side * (roadWidth / 2 + 3.5)
	local treeZ = zLane + side * (roadWidth / 2 + 3.5)
	makeDecoration("Planter", Vector3.new(8, 1, 8), Vector3.new(treeX, 0.82, treeZ), Color3.fromRGB(78, 91, 78), Enum.Material.Slate, cityFolder)
	local trunk = makeDecoration("TreeTrunk", Vector3.new(1.3, 7, 1.3), Vector3.new(treeX, 4.8, treeZ), Color3.fromRGB(106, 78, 59), Enum.Material.Wood, cityFolder)
	trunk.Shape = Enum.PartType.Cylinder
	trunk.CFrame = CFrame.new(treeX, 4.8, treeZ) * CFrame.Angles(0, 0, math.rad(90))
	local canopy = makeDecoration("TreeCanopy", Vector3.new(10, 10, 10), Vector3.new(treeX, 10, treeZ), Color3.fromRGB(65, 112, 89), Enum.Material.Grass, cityFolder)
	canopy.Shape = Enum.PartType.Ball
end

for lamp = 0, 11 do
	local lane = -half + ((lamp * 5 + 1) % (Config.GridCells + 1)) * cell
	local along = -half + ((lamp * 3 + 2) % Config.GridCells) * cell + cell / 2
	local side = if lamp % 2 == 0 then 1 else -1
	local lampX = lane + side * (roadWidth / 2 + 3.5)
	local lampZ = along
	makeDecoration("LampPost", Vector3.new(0.8, 14, 0.8), Vector3.new(lampX, 7.5, lampZ), Color3.fromRGB(68, 79, 82), Enum.Material.Metal, cityFolder)
	makeDecoration("LampArm", Vector3.new(4, 0.6, 0.6), Vector3.new(lampX + 1.6, 14, lampZ), Color3.fromRGB(68, 79, 82), Enum.Material.Metal, cityFolder)
	local bulb = makeDecoration("StreetLamp", Vector3.new(2, 0.8, 1.5), Vector3.new(lampX + 3, 13.5, lampZ), Color3.fromRGB(255, 200, 123), Enum.Material.Neon, cityFolder)
	local light = Instance.new("PointLight")
	light.Color = bulb.Color
	light.Brightness = 0.7
	light.Range = 24
	light.Shadows = false
	light.Parent = bulb
end

-- Parked street vehicles block avatars through their body and cabin.
local vehiclePaint = {
	Color3.fromRGB(171, 83, 69),
	Color3.fromRGB(194, 165, 105),
	Color3.fromRGB(75, 118, 139),
	Color3.fromRGB(133, 145, 140),
}
local vehicleShells = {}
local vehicleObstacles = {}
local function makeCar(index, x, z, alongX)
	local yaw = if alongX then 0 else math.rad(90)
	local carFrame = CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0)
	local paint = vehiclePaint[(index - 1) % #vehiclePaint + 1]
	local function carPart(name, size, localPosition, color, material)
		local part = makeDecoration(name, size, carFrame:PointToWorldSpace(localPosition), color, material, cityFolder)
		part.CFrame = carFrame * CFrame.new(localPosition)
		part:SetAttribute("DecorativeVehicle", true)
		return part
	end
	local prefix = ("Car_%02d_"):format(index)
	if Config.StreetView then
		local van = index % 3 == 0
		local art = require(script.DetailArt).place(cityFolder, if van then "Van" else "Sedan",
			Vector3.new(x, 0.37, z), 13.8, yaw + math.pi / 2)
		if art then
			art.Name = prefix .. "Model"
			local body = carPart(prefix .. "Body", Vector3.new(13.2, 2.1, if van then 6.4 else 5.4),
				Vector3.new(0, 1.8, 0), paint, Enum.Material.Metal)
			local cabin = carPart(prefix .. "Cabin", Vector3.new(if van then 9.8 else 6.5, if van then 2.6 else 1.6, if van then 5.8 else 4.5),
				Vector3.new(-0.55, if van then 4.3 else 3.58, 0), paint, Enum.Material.Metal)
			for _, collider in { body, cabin } do
				collider.Transparency = 1
				collider.CanCollide = true
				collider.CanQuery = true
			end
			table.insert(vehicleShells, body)
			return
		end
	end
	local body = carPart(prefix .. "Body", Vector3.new(14, 3.2, 7), Vector3.new(0, 2.1, 0), paint, Enum.Material.Metal)
	local cabin = carPart(prefix .. "Cabin", Vector3.new(8, 2.5, 5.4), Vector3.new(-0.8, 4.85, 0), paint:Lerp(Color3.fromRGB(31, 45, 54), 0.18), Enum.Material.Metal)
	if Config.StreetView then
		table.insert(vehicleShells, body)
		for _, shell in ipairs({ body, cabin }) do
			shell.CanCollide = true
			shell.CanQuery = true
			shell.CastShadow = true
		end
	end
	carPart(prefix .. "Windshield", Vector3.new(0.2, 1.4, 4.4), Vector3.new(3.1, 4.85, 0), Color3.fromRGB(74, 122, 137), Enum.Material.Glass)
	for _, side in ipairs({ -1, 1 }) do
		carPart(prefix .. "SideGlass", Vector3.new(4.8, 1.2, 0.16), Vector3.new(-0.8, 5, side * 2.78), Color3.fromRGB(75, 125, 139), Enum.Material.Glass)
		for _, axle in ipairs({ -1, 1 }) do
			local wheel = carPart(prefix .. "Wheel", Vector3.new(2.6, 2.6, 2.6), Vector3.new(axle * 4.3, 1.45, side * 3.25), Color3.fromRGB(31, 39, 42), Enum.Material.Rubber)
			wheel.Shape = Enum.PartType.Ball
		end
		carPart(prefix .. "Headlight", Vector3.new(0.35, 0.65, 0.85), Vector3.new(7.12, 2.5, side * 2), Color3.fromRGB(255, 220, 160), Enum.Material.Neon)
		carPart(prefix .. "TailLight", Vector3.new(0.35, 0.65, 0.85), Vector3.new(-7.12, 2.5, side * 2), Color3.fromRGB(207, 77, 72), Enum.Material.Neon)
	end
	if index % 4 == 0 then
		carPart(prefix .. "SirenRed", Vector3.new(1.2, 0.45, 0.8), Vector3.new(-0.8, 6.35, -0.6), Color3.fromRGB(244, 77, 76), Enum.Material.Neon)
		carPart(prefix .. "SirenBlue", Vector3.new(1.2, 0.45, 0.8), Vector3.new(-0.8, 6.35, 0.6), Color3.fromRGB(88, 165, 255), Enum.Material.Neon)
	end
end

for carIndex = 1, 12 do
	local roadIndex = (carIndex * 3 + 1) % (Config.GridCells + 1)
	local segmentIndex = (carIndex * 5 + 2) % Config.GridCells
	local lane = -half + roadIndex * cell
	local along = -half + segmentIndex * cell + cell / 2
	local side = if carIndex % 2 == 0 then -1 else 1
	if carIndex % 2 == 0 then
		makeCar(carIndex, along, lane + side * (roadWidth / 2 - 4), true)
	else
		makeCar(carIndex, lane + side * (roadWidth / 2 - 4), along, false)
	end
end

local extractionPosition = Vector2.new(0, half - 30)
local extractionPad = makeDecoration("ExtractionPad", Vector3.new(0.8, 34, 34), Vector3.new(extractionPosition.X, 0.55, extractionPosition.Y), Color3.fromRGB(99, 226, 183), Enum.Material.Neon, cityFolder)
extractionPad.Shape = Enum.PartType.Cylinder
extractionPad.CFrame = CFrame.new(extractionPosition.X, 0.55, extractionPosition.Y) * CFrame.Angles(0, 0, math.rad(90))
extractionPad.Transparency = 0.23
local extractionBorder = makeDecoration("ExtractionBorder", Vector3.new(0.26, 37, 37),
	Vector3.new(extractionPosition.X, 0.21, extractionPosition.Y), Color3.fromRGB(24, 67, 63), Enum.Material.Slate, cityFolder)
extractionBorder.Shape = Enum.PartType.Cylinder
extractionBorder.CFrame = CFrame.new(extractionBorder.Position) * CFrame.Angles(0, 0, math.rad(90))
for _, side in ipairs({ -1, 1 }) do
	local position = Vector3.new(extractionPosition.X + side * 3, 0.58, extractionPosition.Y - 20)
	local guide = makeDecoration("ExtractionGuide", Vector3.new(2.4, 0.22, 9), position,
		Color3.fromRGB(249, 225, 143), Enum.Material.Neon, cityFolder)
	guide.CFrame = CFrame.new(position) * CFrame.Angles(0, -side * math.rad(35), 0)
end
local extractionBeacon = makeDecoration("ExtractionBeacon", Vector3.new(5, 18, 5), Vector3.new(extractionPosition.X, 9, extractionPosition.Y), Color3.fromRGB(130, 245, 197), Enum.Material.Neon, cityFolder)
local extractionLight = Instance.new("PointLight")
extractionLight.Color = extractionBeacon.Color
extractionLight.Brightness = 2
extractionLight.Range = 48
extractionLight.Shadows = false
extractionLight.Parent = extractionBeacon
local extractionBillboard = Instance.new("BillboardGui")
extractionBillboard.Name = "ExtractionLabel"
extractionBillboard.Size = UDim2.fromOffset(220, 38)
extractionBillboard.StudsOffset = Vector3.new(0, 12, 0)
extractionBillboard.AlwaysOnTop = true
extractionBillboard.Enabled = not Config.StreetView
extractionBillboard.Adornee = extractionBeacon
extractionBillboard.Parent = cityFolder
local extractionText = Instance.new("TextLabel")
extractionText.Size = UDim2.fromScale(1, 1)
extractionText.BackgroundColor3 = Color3.fromRGB(20, 47, 43)
extractionText.BackgroundTransparency = 0.14
extractionText.BorderSizePixel = 0
extractionText.Font = Enum.Font.GothamBold
extractionText.Text = "CONVOY · EN ESPERA"
extractionText.TextColor3 = Color3.fromRGB(183, 255, 218)
extractionText.TextSize = 14
extractionText.Parent = extractionBillboard
local truck = Instance.new("Model")
truck.Name = "Convoy"
truck.Parent = cityFolder
local truckPosition = Vector3.new(extractionPosition.X, 0, extractionPosition.Y + 17)
local truckParts = {}
local function truckPart(name, size, offset, color, material)
	local part = makeDecoration(name, size, truckPosition + offset, color, material, truck)
	table.insert(truckParts, part)
	return part
end
truckPart("Chassis", Vector3.new(9, 2, 19), Vector3.new(0, 2, 0), Color3.fromRGB(36, 49, 55), Enum.Material.Metal)
local passengerPaint = Color3.fromRGB(69, 125, 110)
local boardingRamp
local rampRotation = CFrame.Angles(math.rad(-117), 0, 0)
if Config.StreetView then
	truckPart("PassengerRoof", Vector3.new(9, 0.44, 12), Vector3.new(0, 8.8, -2.5), passengerPaint, Enum.Material.Metal)
	for _, x in ipairs({ -4.26, 4.26 }) do
		truckPart("PassengerWall", Vector3.new(0.44, 6, 12), Vector3.new(x, 6, -2.5), passengerPaint, Enum.Material.Metal)
		truckPart("BoardingLamp", Vector3.new(0.38, 0.5, 0.45), Vector3.new(x, 7.9, -8.57), Color3.fromRGB(246, 189, 86), Enum.Material.Neon)
	end
	boardingRamp = truckPart("BoardingRamp", Vector3.new(7.7, 5.9, 0.32), Vector3.new(0, 5.6, -8.7), passengerPaint, Enum.Material.DiamondPlate)
	boardingRamp.CanCollide = true
	boardingRamp.CanQuery = true
else
	truckPart("PassengerCabin", Vector3.new(9, 6, 12), Vector3.new(0, 6, -2.5), passengerPaint, Enum.Material.Metal)
end
truckPart("RoofRescueStripe", Vector3.new(7.6, 0.24, 2.4), Vector3.new(0, 9.15, -2.5), Color3.fromRGB(247, 230, 151), Enum.Material.SmoothPlastic)
truckPart("RoofRescueStripe", Vector3.new(2.4, 0.24, 7.6), Vector3.new(0, 9.15, -2.5), Color3.fromRGB(247, 230, 151), Enum.Material.SmoothPlastic)
truckPart("DriverCabin", Vector3.new(8, 5, 6), Vector3.new(0, 5, 6.5), Color3.fromRGB(96, 153, 135), Enum.Material.Metal)
truckPart("Windshield", Vector3.new(6.5, 1.75, 0.2), Vector3.new(0, 6, 9.55), Color3.fromRGB(154, 211, 219), Enum.Material.Glass)
for _, x in ipairs({ -3, 3 }) do
	truckPart("Headlight", Vector3.new(1.1, 0.8, 0.2), Vector3.new(x, 3.4, 9.6), Color3.fromRGB(245, 226, 158), Enum.Material.Neon)
end
for _, x in ipairs({ -4.6, 4.6 }) do
	for _, z in ipairs({ -6, 6 }) do
		truckPart("Wheel", Vector3.new(1.8, 3.2, 3.2), Vector3.new(x, 1.7, z), Color3.fromRGB(24, 28, 33), Enum.Material.SmoothPlastic)
		local wheel = truckParts[#truckParts]
		wheel.Shape = Enum.PartType.Cylinder
	end
end

local extractionCorner = Instance.new("UICorner")
extractionCorner.CornerRadius = UDim.new(0, 8)
extractionCorner.Parent = extractionText

-- Each rotating zone gets its own landmark geometry so it reads as a distinct
-- destination even though the underlying street grid is shared.
local function makeMapProp(variant, name, size, position, color, material)
	local part = makeDecoration(name, size, position, color, material, cityFolder)
	part:SetAttribute("MapVariant", variant)
	part.Transparency = if variant == 1 then 0 else 1
	return part
end

-- Centro Neblina: a field triage hub around the central intersection.
local triagePad = makeMapProp(1, "TriageHub", Vector3.new(1, 26, 26), Vector3.new(0, 0.42, 0), Color3.fromRGB(54, 147, 129), Enum.Material.Neon)
triagePad.Shape = Enum.PartType.Cylinder
triagePad.CFrame = CFrame.new(0, 0.42, 0) * CFrame.Angles(0, 0, math.rad(90))
makeMapProp(1, "TriageCanopy", Vector3.new(22, 1.2, 18), Vector3.new(0, 9, 0), Color3.fromRGB(60, 126, 111), Enum.Material.Fabric)
for _, offset in ipairs({ Vector2.new(-10, -8), Vector2.new(-10, 8), Vector2.new(10, -8), Vector2.new(10, 8) }) do
	makeMapProp(1, "TriagePost", Vector3.new(0.9, 16, 0.9), Vector3.new(offset.X, 8, offset.Y), Color3.fromRGB(204, 235, 220), Enum.Material.Metal)
end
makeMapProp(1, "TriageBeacon", Vector3.new(2.6, 13, 2.6), Vector3.new(0, 16, 0), Color3.fromRGB(126, 255, 207), Enum.Material.Neon)

-- Distrito de Cuarentena: an unmistakable checkpoint blocks the main avenue.
for _, x in ipairs({ -19, 0, 19 }) do
	makeMapProp(2, "QuarantineBarrier", Vector3.new(11, 3, 3.2), Vector3.new(x, 1.8, 128), Color3.fromRGB(51, 62, 64), Enum.Material.Metal)
	makeMapProp(2, "BarrierStripe", Vector3.new(8, 0.5, 0.25), Vector3.new(x, 2.1, 126.3), Color3.fromRGB(245, 190, 79), Enum.Material.Neon)
end
for _, x in ipairs({ -22, 22 }) do
	makeMapProp(2, "CheckpointPost", Vector3.new(2.2, 18, 2.2), Vector3.new(x, 9, 128), Color3.fromRGB(63, 83, 77), Enum.Material.Metal)
end
makeMapProp(2, "CheckpointArch", Vector3.new(48, 2.2, 2.2), Vector3.new(0, 18, 128), Color3.fromRGB(93, 137, 115), Enum.Material.Metal)
makeMapProp(2, "CheckpointSign", Vector3.new(20, 5.5, 0.7), Vector3.new(0, 14, 126.5), Color3.fromRGB(43, 76, 62), Enum.Material.Metal)

-- Zona de Evacuación: triage tents and floodlights frame the extraction route.
for _, x in ipairs({ -48, 48 }) do
	local tent = makeMapProp(3, "EvacTent", Vector3.new(18, 1.2, 14), Vector3.new(x, 5.5, half - 54), Color3.fromRGB(224, 221, 195), Enum.Material.Fabric)
	makeMapProp(3, "EvacTentFrame", Vector3.new(1, 9, 1), Vector3.new(x, 4.5, half - 54), Color3.fromRGB(61, 91, 87), Enum.Material.Metal)
	makeMapProp(3, "EvacTentCross", Vector3.new(4, 4, 0.25), Vector3.new(x, 6.5, half - 46.7), Color3.fromRGB(197, 74, 74), Enum.Material.Neon)
	local lightPole = makeMapProp(3, "EvacFloodlight", Vector3.new(0.8, 17, 0.8), Vector3.new(x * 1.18, 8.5, half - 36), Color3.fromRGB(75, 88, 89), Enum.Material.Metal)
	local flood = makeMapProp(3, "EvacFloodlightHead", Vector3.new(4.5, 0.9, 2.5), lightPole.Position + Vector3.new(0, 8.7, 0), Color3.fromRGB(255, 224, 164), Enum.Material.Neon)
	local floodLight = Instance.new("PointLight")
	floodLight.Color = flood.Color
	floodLight.Brightness = 1.5
	floodLight.Range = 42
	floodLight.Shadows = false
	floodLight.Parent = flood
	-- Keep the variant set explicit even if the prop shape changes in a later pass.
	tent:SetAttribute("MapVariant", 3)
end

-- Rotating infected-only chokepoints make the three districts play differently.
-- Civilian/agent movement remains open so these never trap the player's team.
local mapBlockadeLayouts = {
	{ { x = -128, z = 64, width = 30, depth = 3 }, { x = 128, z = -128, width = 3, depth = 30 } },
	{ { x = 128, z = -64, width = 30, depth = 3 }, { x = -64, z = 128, width = 3, depth = 30 } },
	{ { x = -64, z = 128, width = 30, depth = 3 }, { x = 64, z = -192, width = 3, depth = 30 } },
}
for variant, layout in ipairs(mapBlockadeLayouts) do
	for _, blockade in ipairs(layout) do
		local x, z = blockade.x, blockade.z
		local body = makeMapProp(
			variant,
			"InfectionRoadblock",
			Vector3.new(blockade.width, 3.6, blockade.depth),
			Vector3.new(x, 2, z),
			Color3.fromRGB(47, 58, 59),
			Enum.Material.Metal
		)
		body:SetAttribute("InfectionBlockade", true)
		local stripeSize = if blockade.width > blockade.depth
			then Vector3.new(blockade.width * 0.72, 0.45, 0.2)
			else Vector3.new(0.2, 0.45, blockade.depth * 0.72)
		local stripePosition = if blockade.width > blockade.depth
			then Vector3.new(x, 2.2, z - blockade.depth / 2 - 0.12)
			else Vector3.new(x - blockade.width / 2 - 0.12, 2.2, z)
		makeMapProp(variant, "RoadblockStripe", stripeSize, stripePosition, Color3.fromRGB(245, 185, 73), Enum.Material.Neon)
	end
end

local COLORS = {
	healthy = Color3.fromRGB(109, 210, 161),
	incubating = Color3.fromRGB(255, 194, 84),
	zombie = Color3.fromRGB(239, 102, 120),
	zombieSlow = Color3.fromRGB(211, 117, 93),
	zombieRunner = Color3.fromRGB(231, 79, 133),
	Police = Color3.fromRGB(94, 159, 255),
	Paramedic = Color3.fromRGB(240, 244, 244),
	Megaphone = Color3.fromRGB(245, 151, 69),
	Worker = Color3.fromRGB(209, 176, 255),
}

local ROLE_LABELS = {
	Police = "POLICÍA",
	Paramedic = "PARAMÉDICO",
	Megaphone = "MEGÁFONO",
	Worker = "TRABAJADOR",
}

local SKIN_COLOR = Color3.fromRGB(231, 190, 151)
local civilianSkin = { SKIN_COLOR, Color3.fromRGB(149, 99, 72), Color3.fromRGB(205, 150, 113), Color3.fromRGB(244, 209, 179) }
local civilianClothes = { Color3.fromRGB(58, 117, 125), Color3.fromRGB(155, 89, 77), Color3.fromRGB(135, 112, 70), Color3.fromRGB(88, 100, 146), Color3.fromRGB(90, 123, 92) }
local ROLE_GEAR = {
	Police = Color3.fromRGB(46, 78, 128),
	Paramedic = Color3.fromRGB(239, 241, 232),
	Megaphone = Color3.fromRGB(153, 81, 43),
	Worker = Color3.fromRGB(244, 194, 68),
}

local function makePersonPart(name, size, color, parent)
	local part = makePart(name, size, Vector3.zero, color, Enum.Material.SmoothPlastic, parent)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

local function makeJointedBodyPart(name, size, color, parent)
	local part = makePart(name, size, Vector3.zero, color, Enum.Material.SmoothPlastic, parent)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

local entities = {}
local agents = {}
local roleOrder = { "Police", "Paramedic", "Megaphone", "Worker" }
local roleOwners = { Police = {}, Paramedic = {}, Megaphone = {}, Worker = {} }
local roleOwnerCounts = { Police = 0, Paramedic = 0, Megaphone = 0, Worker = 0 }
local lastRoleByUserId = {}
local function crewCount()
	return roleOwnerCounts.Police + roleOwnerCounts.Paramedic + roleOwnerCounts.Megaphone + roleOwnerCounts.Worker
end

local function playerCanControlRole(player, role)
	return typeof(role) == "string"
		and roleOwners[role] ~= nil
		and roleOwners[role][player.UserId] == true
end
local readyPlayers = {}
local barriers = {}
local lastOrderAt = {}
local lastAbilityRequestAt = {}
local lastRoleAbilityAt = {}
local lastCosmeticRequestAt = {}
local nextEntityId = 0
local elapsedTicks = 0
local roundOver = true
local roundHasStarted = false
local roundAwarded = false
local roundResetAt = 0
local lastIntermissionStateAt = 0
local roundModifiers = {
	{ name = "CALMA TEMPORAL", zombieSpeed = 0.9, citizenSpeed = 1 },
	{ name = "OLEADA", zombieSpeed = 1.12, citizenSpeed = 1 },
	{ name = "PÁNICO", zombieSpeed = 1, citizenSpeed = 1.12 },
}
local roundNumber = 0
local roundDuration = Config.RoundSeconds
local baseEvacuationWindow = Config.EvacuationWindowSeconds
local roundModifier = roundModifiers[1]
local extractionActive = false
local departureVotes = {}
local roundResult = nil

local function countDepartureVotes()
	local votes = 0
	for _, player in ipairs(Players:GetPlayers()) do
		if departureVotes[player.UserId] then
			votes += 1
		end
	end
	return votes
end

local function convoyOutcome()
	if roundResult == "departed" then
		return "CONVOY A SALVO"
	elseif roundResult == "lost" then
		return "CIUDAD CAÍDA"
	elseif roundResult == "missed" then
		return "EVACUACIÓN INCOMPLETA"
	end
	return "PRÁCTICA SEGURA"
end
local difficultyVotes = {}
local activeDifficultyIndex = 2
local activeDifficulty = Config.DifficultyModes[activeDifficultyIndex]
local roundRescueTarget = activeDifficulty.rescueTarget

local function getWinningDifficulty()
	local counts = table.create(#Config.DifficultyModes, 0)
	for _, difficultyId in pairs(difficultyVotes) do
		for index, difficulty in ipairs(Config.DifficultyModes) do
			if difficulty.id == difficultyId then
				counts[index] += 1
				break
			end
		end
	end
	local highest = 0
	for _, count in ipairs(counts) do
		highest = math.max(highest, count)
	end
	if highest == 0 then
		return activeDifficultyIndex, 0, 0
	end
	if counts[activeDifficultyIndex] == highest then
		local total = 0
		for _, count in ipairs(counts) do total += count end
		return activeDifficultyIndex, highest, total
	end
	if counts[2] == highest then
		local total = 0
		for _, count in ipairs(counts) do total += count end
		return 2, highest, total
	end
	local selected = 1
	for index, count in ipairs(counts) do
		if count == highest then
			selected = index
			break
		end
	end
	local total = 0
	for _, count in ipairs(counts) do total += count end
	return selected, highest, total
end

local function selectedDifficultyForVote()
	local index = getWinningDifficulty()
	return Config.DifficultyModes[index]
end

local function randomNode()
	return activeRouteNodes[rng:integer(1, #activeRouteNodes)]
end

local function makeEntity(kind, role, position)
	nextEntityId += 1
	local streetCitizen = Config.StreetView and kind == "citizen"
	local bodySize = if kind == "agent" then Vector3.new(3.2, 4.2, 2.1) elseif streetCitizen then Vector3.new(2.05, 2.35, 1.45) else Vector3.new(2.5, 3.3, 1.8)
	local legLength = if kind == "agent" then 3.2 elseif streetCitizen then 1.85 else 2.35
	local rootHeight = bodySize.Y / 2 + legLength - 0.3
	local part = makePart(
		kind .. "_" .. tostring(nextEntityId),
		bodySize,
		Vector3.new(position.X, rootHeight, position.Y),
		COLORS[role or "healthy"],
		Enum.Material.SmoothPlastic,
		peopleFolder
	)
	part.Shape = Enum.PartType.Block
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part:SetAttribute("EntityId", nextEntityId)
	local joints = {}
	local function addJointedPart(name, size, color, offset0, offset1, phase)
		local limb = makeJointedBodyPart(name, size, color, peopleFolder)
		local joint = Instance.new("Motor6D")
		joint.Name = name .. "Joint"
		joint.Part0 = part
		joint.Part1 = limb
		joint.C0 = offset0
		joint.C1 = offset1
		joint:SetAttribute("WalkPhase", phase)
		joint:SetAttribute("WalkArm", string.find(name, "Arm", 1, true) ~= nil)
		joint.Parent = part
		limb.CFrame = part.CFrame * offset0 * offset1:Inverse()
		table.insert(joints, { part = limb, shirt = string.find(name, "Arm") ~= nil })
		return limb
	end
	local headSize = if kind == "agent" then 2.05 elseif streetCitizen then 1.44 else 1.75
	local head = addJointedPart(
		"PersonHead_" .. tostring(nextEntityId),
		Vector3.new(headSize, headSize, headSize),
		SKIN_COLOR,
		CFrame.new(0, bodySize.Y / 2, 0),
		CFrame.new(0, -headSize / 2 + 0.1, 0),
		0
	)
	head.Shape = Enum.PartType.Ball
	local armLength = if kind == "agent" then 3.1 elseif streetCitizen then 1.75 else 2.35
	local armWidth = if kind == "agent" then 0.88 else 0.7
	local legWidth = if kind == "agent" then 1.0 else 0.82
	local pantsColor = Color3.fromRGB(43, 54, 68)
	for _, side in ipairs({ -1, 1 }) do
		local sideName = if side < 0 then "Left" else "Right"
		addJointedPart(
			sideName .. "Arm_" .. tostring(nextEntityId),
			Vector3.new(armWidth, armLength, 0.92),
			COLORS[role or "healthy"],
			CFrame.new(side * (bodySize.X / 2 + 0.04), bodySize.Y / 2 - 0.3, 0),
			CFrame.new(0, armLength / 2 - 0.12, 0),
			side
		)
		addJointedPart(
			sideName .. "Leg_" .. tostring(nextEntityId),
			Vector3.new(legWidth, legLength, 1.05),
			pantsColor,
			CFrame.new(side * (bodySize.X * 0.22), -bodySize.Y / 2 + 0.18, 0),
			CFrame.new(0, legLength / 2 - 0.12, 0),
			-side
		)
	end
	local accessories = {}
	local details = {}
	local skin, outfit
	if streetCitizen then
		skin = civilianSkin[(nextEntityId - 1) % #civilianSkin + 1]
		outfit = civilianClothes[(nextEntityId - 1) % #civilianClothes + 1]
		local function attach(name, to, size, offset, color)
			local detail = makeJointedBodyPart(name, size, color, peopleFolder)
			detail.CFrame = to.CFrame * CFrame.new(offset)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = to
			weld.Part1 = detail
			weld.Parent = detail
			table.insert(details, detail)
		end
		local hair = if nextEntityId % 3 == 0 then Color3.fromRGB(120, 80, 46) else Color3.fromRGB(51, 39, 37)
		attach("Hair", head, Vector3.new(1.36, 0.38, 1.26), Vector3.new(0, 0.56, 0.05), hair)
		for _, eye in ipairs({ -1, 1 }) do
			attach("Eye", head, Vector3.new(0.11, 0.16, 0.10), Vector3.new(0.24 * eye, 0.03, -0.68), Color3.fromRGB(33, 33, 39))
		end
		local trim = outfit:Lerp(Color3.new(1, 1, 1), 0.32)
		attach("JacketZip", part, Vector3.new(0.13, 1.95, 0.09), Vector3.new(0, 0, -0.74), trim)
		if nextEntityId % 4 == 0 then
			attach("Backpack", part, Vector3.new(1.25, 1.6, 0.48), Vector3.new(0, -0.04, 0.89), Color3.fromRGB(53, 67, 73))
		end
	end
	local marker = nil
	local roleBillboard = nil
	if kind == "agent" then
		part:SetAttribute("AgentId", role)
		-- Each specialist has a small silhouette detail, so their team color is not the only cue.
		if role == "Police" or role == "Worker" then
			local hat = makePersonPart("RoleHat_" .. role, Vector3.new(2.4, 0.7, 2.2), ROLE_GEAR[role], peopleFolder)
			table.insert(accessories, { part = hat, offset = Vector3.new(0, 4.05, 0) })
		elseif role == "Paramedic" then
			local crossVertical = makePersonPart("MedicCrossVertical", Vector3.new(0.42, 1.15, 0.18), Color3.fromRGB(206, 69, 72), peopleFolder)
			local crossHorizontal = makePersonPart("MedicCrossHorizontal", Vector3.new(1.15, 0.42, 0.18), Color3.fromRGB(206, 69, 72), peopleFolder)
			table.insert(accessories, { part = crossVertical, offset = Vector3.new(0, 0.1, 1.2) })
			table.insert(accessories, { part = crossHorizontal, offset = Vector3.new(0, 0.1, 1.2) })
		elseif role == "Megaphone" then
			local megaphone = makePersonPart("MegaphoneProp", Vector3.new(0.85, 1.4, 0.85), Color3.fromRGB(231, 229, 210), peopleFolder)
			megaphone.Shape = Enum.PartType.Cylinder
			megaphone.CFrame = CFrame.new(position.X + 1.15, bodySize.Y / 2 + 0.75, position.Y + 0.35) * CFrame.Angles(0, 0, math.rad(90))
			table.insert(accessories, { part = megaphone, offset = Vector3.new(1.15, 0.75, 0.35) })
		end
		marker = makeDecoration("RoleMarker_" .. role, Vector3.new(0.28, 9, 9), Vector3.new(position.X, 0.55, position.Y), COLORS[role], Enum.Material.Neon, peopleFolder)
		marker.Shape = Enum.PartType.Cylinder
		marker.CFrame = CFrame.new(position.X, 0.55, position.Y) * CFrame.Angles(0, 0, math.rad(90))
		local roleHighlight = Instance.new("Highlight")
		roleHighlight.Name = "RoleHighlight_" .. role
		roleHighlight.Adornee = part
		roleHighlight.FillColor = COLORS[role]
		roleHighlight.FillTransparency = 0.78
		roleHighlight.OutlineColor = Color3.fromRGB(247, 246, 226)
		roleHighlight.OutlineTransparency = 0.08
		roleHighlight.DepthMode = Enum.HighlightDepthMode.Occluded
		roleHighlight.Parent = peopleFolder
		roleBillboard = Instance.new("BillboardGui")
		roleBillboard.Name = "RoleLabel_" .. role
		roleBillboard.Size = UDim2.fromOffset(132, 32)
		roleBillboard.StudsOffset = Vector3.new(0, 5, 0)
		roleBillboard.AlwaysOnTop = true
		roleBillboard.Adornee = part
		roleBillboard.Parent = peopleFolder
		local roleText = Instance.new("TextLabel")
		roleText.Size = UDim2.fromScale(1, 1)
		roleText.BackgroundColor3 = Color3.fromRGB(22, 35, 42)
		roleText.BackgroundTransparency = 0.12
		roleText.BorderSizePixel = 0
		roleText.Font = Enum.Font.GothamBold
		roleText.Text = ROLE_LABELS[role]
		roleText.TextColor3 = Color3.fromRGB(250, 248, 235)
		roleText.TextSize = 13
		roleText.Parent = roleBillboard
		local roleCorner = Instance.new("UICorner")
		roleCorner.CornerRadius = UDim.new(0, 8)
		roleCorner.Parent = roleText
	end
	local entity = {
		id = nextEntityId,
		kind = kind,
		role = role,
		health = if kind == "agent" then "agent" else "healthy",
		rootHeight = rootHeight,
		x = position.X,
		z = position.Y,
		goalX = position.X,
		goalZ = position.Y,
		part = part,
		head = head,
		limbJoints = joints,
		accessories = accessories,
		details = details,
		skin = skin,
		outfit = outfit,
		marker = marker,
		roleBillboard = roleBillboard,
		infectionTicks = 0,
		zombieType = nil,
		wanderTicks = rng:integer(10, 50),
		guidedTicks = 0,
	}
	table.insert(entities, entity)
	if kind == "agent" then
		agents[role] = entity
	end
	return entity
end

for _ = 1, Config.CitizenCount do
	makeEntity("citizen", nil, randomNode())
end
makeEntity("agent", "Police", Vector2.new(-cell, 0))
makeEntity("agent", "Paramedic", Vector2.new(cell, 0))
makeEntity("agent", "Megaphone", Vector2.new(0, -cell))
makeEntity("agent", "Worker", Vector2.new(0, cell))

local patientZero = entities[rng:integer(1, Config.CitizenCount)]
if not Config.StreetView then
	patientZero.health = "incubating"
	patientZero.infectionTicks = rng:integer(Config.InfectionMinTicks, Config.InfectionMaxTicks)
	patientZero.part.Color = COLORS.incubating
	patientZero.part:SetAttribute("Health", patientZero.health)
end

local function currentColor(entity)
	if entity.kind == "agent" then
		return COLORS[entity.role]
	elseif entity.health == "zombie" then
		return if entity.zombieType == "runner" then COLORS.zombieRunner else COLORS.zombieSlow
	end
	if entity.health == "healthy" and entity.outfit then return entity.outfit end
	return COLORS[entity.health] or COLORS.healthy
end

local function currentHeadColor(entity)
	if entity.kind == "agent" then
		return SKIN_COLOR
	elseif entity.health == "zombie" then
		return if entity.zombieType == "runner" then Color3.fromRGB(190, 63, 108) else Color3.fromRGB(158, 91, 82)
	elseif entity.health == "incubating" then
		return Color3.fromRGB(224, 181, 132)
	end
	return entity.skin or SKIN_COLOR
end

local function updateVisual(entity)
	if entity.part.Parent then
		local bodyPosition = Vector3.new(entity.x, entity.rootHeight + (entity.elevation or 0), entity.z)
		if entity.outfit then
			local direction = bodyPosition - entity.part.Position
			local flat = Vector3.new(direction.X, 0, direction.Z)
			local facing = if flat.Magnitude > 0.08 and flat.Magnitude < 7 then flat.Unit else entity.part.CFrame.LookVector
			entity.part.CFrame = CFrame.lookAt(bodyPosition, bodyPosition + facing)
		else
			entity.part.Position = bodyPosition
		end
		entity.part.Color = currentColor(entity)
		entity.part.Material = if entity.health == "zombie" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		local hidden = (Config.StreetView and entity.kind == "agent")
			or entity.health == "eliminated" or (entity.health == "rescued" and not entity.boarding)
		if entity.roleBillboard then
			entity.roleBillboard.Enabled = not hidden
		end
		if entity.r15 then FirstRescue.renderRig(entity, hidden, currentColor(entity), currentHeadColor(entity)) end
		hidden = hidden or entity.r15 ~= nil
		entity.part.Transparency = if hidden then 1 else 0
		entity.part:SetAttribute("Health", entity.health)
		entity.part:SetAttribute("Behavior", entity.behavior)
		entity.part:SetAttribute("ZombieType", entity.zombieType)
		if entity.head and entity.head.Parent then
			if not entity.outfit then
				entity.head.Position = Vector3.new(entity.x, bodyPosition.Y + entity.part.Size.Y / 2 + entity.head.Size.Y / 2 - 0.15, entity.z)
			end
			entity.head.Color = currentHeadColor(entity)
			entity.head.Material = if entity.health == "zombie" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			entity.head.Transparency = if hidden then 1 else 0
		end
		for _, limb in ipairs(entity.limbJoints) do
			if limb.shirt then
				limb.part.Color = currentColor(entity)
				limb.part.Material = if entity.health == "zombie" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
			limb.part.Transparency = if hidden then 1 else 0
		end
		for _, detail in ipairs(entity.details) do detail.Transparency = if hidden then 1 else 0 end
		for _, accessory in ipairs(entity.accessories) do
			if accessory.part and accessory.part.Parent then
				accessory.part.Position = bodyPosition + accessory.offset
				accessory.part.Transparency = if hidden then 1 else 0
			end
		end
		if entity.marker and entity.marker.Parent then
			entity.marker.Transparency = if hidden then 1 else 0
			entity.marker.Position = Vector3.new(entity.x, 0.55, entity.z)
		end
	end
end

local hospitalCivilian = if hospital then entities[1] else nil
if hospital then hospital:attach(hospitalCivilian, updateVisual) end
local firstRescue = if cityMissions then FirstRescue.new(cityFolder, entities[2], entities[3], updateVisual) else nil
if firstRescue then
	for index = 4, 25 do
		local entity = entities[index]
		FirstRescue.attachRig(entity)
		updateVisual(entity)
	end
end

if expandedDistrict then
	local neighbor = entities[26]
	FirstRescue.attachRig(neighbor)
	expandedDistrict:attach(neighbor, updateVisual)
end
if Config.StreetView then
	for _, agent in pairs(agents) do updateVisual(agent) end
end

local agentStartPositions = {
	Police = Vector2.new(-cell, 0),
	Paramedic = Vector2.new(cell, 0),
	Megaphone = Vector2.new(0, -cell),
	Worker = Vector2.new(0, cell),
}

local spawnRandom = Random.new()
local spawns = {
	Vector2.new(-128, -128), Vector2.new(0, -128), Vector2.new(128, -128),
	Vector2.new(-128, 0), Vector2.new(128, 0),
	Vector2.new(-128, 128), Vector2.new(0, 128), Vector2.new(128, 128),
}
local openingSpawns = { Vector2.new(8, 1), Vector2.new(22, 3), Vector2.new(48, 3), Vector2.new(58, 1) }
local spawnLocations = {}
if Config.StreetView then
	for _, point in ipairs(openingSpawns) do table.insert(spawns, point) end
	for index, point in ipairs(spawns) do
		local location = Instance.new("SpawnLocation")
		location.Name = "StreetSpawn" .. index
		location.Size = Vector3.new(2, 1, 2)
		location.Position = Vector3.new(point.X, 1, point.Y)
		if index > #spawns - #openingSpawns then
			location.CFrame = CFrame.lookAt(location.Position, Vector3.new(cell / 2, 1, -cell / 4))
		end
		location.Anchored = true
		location.CanCollide = false
		location.CanTouch = false
		location.Transparency = 1
		location.Duration = 0
		location.Parent = workspace
		spawnLocations[point] = location
	end
end

local function chooseStreetSpawn(player)
	local opening = firstRescue.stage > 0 and firstRescue.stage < 5
	local pool = if not roundHasStarted or opening then openingSpawns else spawns
	local start = spawnRandom:NextInteger(1, #pool)
	local best, clearance = pool[start], -1
	for offset = 0, #pool - 1 do
		local candidate = pool[(start + offset - 1) % #pool + 1]
		local distance = 40
		for _, other in ipairs(Players:GetPlayers()) do
			local otherRoot = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			if otherRoot then
				distance = math.min(distance, (candidate - Vector2.new(otherRoot.Position.X, otherRoot.Position.Z)).Magnitude)
			end
		end
		for _, entity in ipairs(entities) do
			if entity.health == "zombie" then
				distance = math.min(distance, (candidate - Vector2.new(entity.x, entity.z)).Magnitude)
			end
		end
		if distance > clearance then best, clearance = candidate, distance end
		if clearance >= 40 then break end
	end
	player.RespawnLocation = spawnLocations[best]
end

local safeStreetPositions = {}
local function syncAvatarPositions()
	local avatarRoles = {}
	if not Config.StreetView then return avatarRoles end
	for _, player in ipairs(Players:GetPlayers()) do
		local role = player:GetAttribute("AgentRole")
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not humanoid or humanoid.Health <= 0 then continue end
		local position = root.Position
		if math.abs(position.X) > boundary + 1 or math.abs(position.Z) > boundary + 1 or position.Y < -10 then
			local safe = safeStreetPositions[player]
			if not safe and player.RespawnLocation then safe = player.RespawnLocation.CFrame + Vector3.new(0, 5, 0) end
			character:PivotTo(safe or CFrame.new(0, 5, 0))
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		elseif position.Y > 1 and humanoid.FloorMaterial ~= Enum.Material.Air then
			safeStreetPositions[player] = root.CFrame + Vector3.new(0, 0.2, 0)
		end
		if not playerCanControlRole(player, role) then continue end
		local agent = agents[role]
		agent.x = math.clamp(root.Position.X, -half, half)
		agent.z = math.clamp(root.Position.Z, -half, half)
		agent.elevation = root.Position.Y
		avatarRoles[role] = humanoid
	end
	return avatarRoles
end

local mapThemes = {
	{
		name = "CENTRO NEBLINA",
		rotation = 0,
		clockTime = 16.8,
		fog = Color3.fromRGB(116, 139, 145),
		ground = Color3.fromRGB(70, 91, 83),
		road = Color3.fromRGB(72, 87, 94),
		sidewalk = Color3.fromRGB(139, 150, 148),
		buildings = { Color3.fromRGB(69, 91, 105), Color3.fromRGB(111, 101, 91), Color3.fromRGB(78, 105, 101), Color3.fromRGB(100, 103, 119) },
		roof = Color3.fromRGB(48, 63, 71),
		windows = Color3.fromRGB(72, 131, 145),
		blockades = mapBlockadeLayouts[1],
		routeProfile = "Central",
	},
	{
		name = "DISTRITO DE CUARENTENA",
		rotation = -90,
		clockTime = 17.65,
		fog = Color3.fromRGB(93, 119, 110),
		ground = Color3.fromRGB(56, 78, 65),
		road = Color3.fromRGB(61, 76, 72),
		sidewalk = Color3.fromRGB(117, 136, 124),
		buildings = { Color3.fromRGB(69, 87, 78), Color3.fromRGB(91, 102, 81), Color3.fromRGB(66, 98, 91), Color3.fromRGB(91, 91, 83) },
		roof = Color3.fromRGB(45, 61, 53),
		windows = Color3.fromRGB(104, 151, 131),
		blockades = mapBlockadeLayouts[2],
		routeProfile = "Perimeter",
	},
	{
		name = "ZONA DE EVACUACIÓN",
		rotation = 90,
		clockTime = 16.1,
		fog = Color3.fromRGB(134, 116, 102),
		ground = Color3.fromRGB(83, 78, 70),
		road = Color3.fromRGB(83, 77, 73),
		sidewalk = Color3.fromRGB(158, 146, 125),
		buildings = { Color3.fromRGB(112, 91, 78), Color3.fromRGB(125, 104, 83), Color3.fromRGB(91, 101, 94), Color3.fromRGB(113, 96, 103) },
		roof = Color3.fromRGB(65, 58, 55),
		windows = Color3.fromRGB(231, 163, 101),
		blockades = mapBlockadeLayouts[3],
		routeProfile = "Evacuation",
	},
}

local originalMapCFrames = {}
local activeMapBlockades = {}
local lastMapRotation = CFrame.identity
local function applyMapTheme(themeIndex)
	local theme = mapThemes[(themeIndex - 1) % #mapThemes + 1]
	local rotation = CFrame.Angles(0, math.rad(theme.rotation), 0)
	activeRouteNodes = {}
	for _, node in ipairs(streetNodes) do
		local include = theme.routeProfile == "Central"
			or (theme.routeProfile == "Perimeter" and not (math.abs(node.X) < cell * 1.1 and math.abs(node.Y) < cell * 1.1))
			or (theme.routeProfile == "Evacuation" and (node.Y >= -cell * 2 or math.abs(node.X) >= cell * 2))
		if include then
			table.insert(activeRouteNodes, node)
		end
	end
	if #activeRouteNodes == 0 then
		activeRouteNodes = streetNodes
	end
	cityFolder:SetAttribute("ActiveRouteNodeCount", #activeRouteNodes)
	cityFolder:SetAttribute("RouteProfile", theme.routeProfile)
	Lighting.ClockTime = theme.clockTime
	Lighting.FogColor = theme.fog
	table.clear(activeMapBlockades)
	local rotatedOnSide = math.abs(math.sin(math.rad(theme.rotation))) > 0.5
	for _, blockade in ipairs(theme.blockades) do
		local rotated = rotation * Vector3.new(blockade.x, 0, blockade.z)
		table.insert(activeMapBlockades, {
			x = rotated.X,
			z = rotated.Z,
			halfWidth = (if rotatedOnSide then blockade.depth else blockade.width) / 2 + 1.5,
			halfDepth = (if rotatedOnSide then blockade.width else blockade.depth) / 2 + 1.5,
		})
	end
	if atmosphere then
		atmosphere.Color = theme.fog:Lerp(Color3.new(1, 1, 1), 0.38)
	end
	for _, object in ipairs(cityFolder:GetDescendants()) do
		if object:IsA("BasePart") then
			local originalCFrame = originalMapCFrames[object]
			if not originalCFrame then
				originalCFrame = object.CFrame
				originalMapCFrames[object] = originalCFrame
			end
			object.CFrame = rotation * originalCFrame
			local mapVariant = object:GetAttribute("MapVariant")
			if mapVariant then
				local isActiveVariant = mapVariant == (themeIndex - 1) % #mapThemes + 1
				object.Transparency = if isActiveVariant then 0 else 1
				local variantLight = object:FindFirstChildWhichIsA("PointLight")
				if variantLight then
					variantLight.Enabled = isActiveVariant
				end
			end
			if object.Name == "CityGround" then
				object.Color = theme.ground
			elseif object.Name == "RoadX" or object.Name == "RoadZ" then
				object.Color = theme.road
			elseif object.Name == "SidewalkX" or object.Name == "SidewalkZ" then
				object.Color = theme.sidewalk
			elseif object:GetAttribute("Building") == true then
				local xIndex, zIndex = object.Name:match("Block_(%d+)_(%d+)")
				local paletteIndex = ((tonumber(xIndex) or 1) + (tonumber(zIndex) or 1) - 1) % #theme.buildings + 1
				object.Color = theme.buildings[paletteIndex]
			elseif object.Name == "RoofCap" or object.Name == "RoofPenthouse" then
				object.Color = theme.roof
			elseif object.Name == "Window" and object.Material ~= Enum.Material.Neon then
				object.Color = theme.windows
			end
		end
	end
	extractionPosition = Vector2.new(extractionPad.Position.X, extractionPad.Position.Z)
	table.clear(vehicleObstacles)
	for _, shell in ipairs(vehicleShells) do
		local extent = shell.Size / 2
		local turned = math.abs(shell.CFrame.RightVector.Z) > 0.5
		table.insert(vehicleObstacles, {
			x = shell.Position.X, z = shell.Position.Z,
			halfWidth = (if turned then extent.Z else extent.X) + 0.4,
			halfDepth = (if turned then extent.X else extent.Z) + 0.4,
		})
	end
	if Config.StreetView and rotation ~= lastMapRotation then
		table.clear(safeStreetPositions)
		local delta = rotation * lastMapRotation:Inverse()
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			if character then character:PivotTo(delta * character:GetPivot()) end
		end
	end
	lastMapRotation = rotation
	return theme
end

local activeMapTheme = applyMapTheme(1)

local function setRamp(open)
	if not boardingRamp then return end
	local closed = lastMapRotation * originalMapCFrames[boardingRamp]
	local halfHeight = boardingRamp.Size.Y / 2
	local hinged = closed * CFrame.new(0, -halfHeight, 0)
	local target = if open then hinged * rampRotation * CFrame.new(0, halfHeight, 0) else closed
	TweenService:Create(boardingRamp, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { CFrame = target }):Play()
end

local survival = if cityMissions then Survival.new(cityFolder, Vector3.new(cell / 2, 0, -cell / 2),
	Vector3.new(-cell / 2, 0, -cell / 2), Vector3.new(cell / 2, 0, cell / 2),
	function() return not roundHasStarted or not roundOver end, expandedDistrict.resources) else nil
local lastPulseNoise

local function resetRound()
	activeDifficultyIndex = getWinningDifficulty()
	activeDifficulty = Config.DifficultyModes[activeDifficultyIndex]
	roundRescueTarget = Convoy.RescueTarget(activeDifficulty.rescueTarget, crewCount())
	table.clear(difficultyVotes)
	for _, player in ipairs(Players:GetPlayers()) do
		player:SetAttribute("DifficultyVote", nil)
	end
	rng = Rng.new(Config.Seed)
	for _, barrier in ipairs(barriers) do
		if barrier.part and barrier.part.Parent then
			barrier.part:Destroy()
		end
	end
	table.clear(barriers)
	table.clear(lastOrderAt)
	table.clear(lastAbilityRequestAt)
	table.clear(pulseReady)
	table.clear(lastRoleAbilityAt)
	table.clear(readyPlayers)
	for _, gate in ipairs(perimeterGates) do gate.part.CFrame = gate.closed end
	roundNumber += 1
	local firstStreetRound = Config.StreetView and roundNumber == 1
	lastPulseNoise = nil
	if survival and roundNumber > 1 then
		survival:begin(roundNumber, Players:GetPlayers())
	end
	roundDuration = if firstStreetRound then Config.FirstStreetRoundSeconds else Config.RoundSeconds
	baseEvacuationWindow = if firstStreetRound then Config.FirstStreetEvacuationWindow else Config.EvacuationWindowSeconds
	roundModifier = roundModifiers[(roundNumber - 1) % #roundModifiers + 1]
	activeMapTheme = applyMapTheme(roundNumber)

	for _, entity in ipairs(entities) do
		entity.infectionTicks = 0
		entity.zombieType = nil
		entity.detour = nil
		entity.streetRoute, entity.lastSeen, entity.fearUntil, entity.behavior = nil, nil, nil, nil
		entity.nextAttack = nil
		entity.staggerUntil = nil
		entity.escorted = nil
		entity.pulseHits = nil
		entity.guidedTicks = 0
		entity.boarding = nil
		entity.elevation = nil
		if entity.kind == "agent" then
			local spawn = agentStartPositions[entity.role]
			entity.x = spawn.X
			entity.z = spawn.Y
			entity.health = "agent"
		elseif not firstStreetRound then
			local node = randomNode()
			entity.x = node.X
			entity.z = node.Y
			entity.health = "healthy"
		end
		entity.goalX = entity.x
		entity.goalZ = entity.z
		entity.wanderTicks = rng:integer(10, 50)
		updateVisual(entity)
	end
	if Config.StreetView then
		hospital:reset(roundNumber, extractionPosition)
		cityMissions:start()
		expandedDistrict:begin(roundNumber)
		if firstStreetRound then firstRescue:start() else firstRescue:setStage(0) end
		syncAvatarPositions()
		local remaining = if firstStreetRound then 2 else 3
		for _, entity in ipairs(entities) do
			if entity.kind ~= "citizen" or entity == hospitalCivilian or (expandedDistrict and entity == expandedDistrict.neighbor)
				or (firstStreetRound and firstRescue:reserves(entity)) then continue end
			local distant = true
			for _, agent in pairs(agents) do
				if (Vector2.new(entity.x - agent.x, entity.z - agent.z)).Magnitude < 50 then
					distant = false
					break
				end
			end
			if distant then
				if firstStreetRound then
					local staging = if remaining == 2 then Vector2.new(-64, -64) else Vector2.new(64, -64)
					local clear = true
					for _, agent in pairs(agents) do
						if (staging - Vector2.new(agent.x, agent.z)).Magnitude < 30 then clear = false break end
					end
					if clear then entity.x, entity.z = staging.X, staging.Y end
				end
				entity.health = "zombie"
				entity.zombieType = "slow"
				updateVisual(entity)
				remaining -= 1
				if remaining == 0 then break end
			end
		end
	else
		patientZero = entities[rng:integer(1, Config.CitizenCount)]
		patientZero.health = "incubating"
		patientZero.infectionTicks = math.floor(rng:integer(Config.InfectionMinTicks, Config.InfectionMaxTicks) * activeDifficulty.infectionMultiplier)
		updateVisual(patientZero)
	end
	elapsedTicks = 0
	roundOver = false
	roundHasStarted = true
	roundAwarded = false
	roundResetAt = 0
	lastIntermissionStateAt = 0
	extractionActive = false
	table.clear(departureVotes)
	roundResult = nil
	extractionText.Text = "CONVOY · EN ESPERA"
	extractionPad.Color = Color3.fromRGB(99, 226, 183)
	extractionPad.Transparency = 0.23
	extractionBillboard.Enabled = not Config.StreetView
	for _, player in ipairs(Players:GetPlayers()) do
		logCustomEvent(player, "RoundStarted")
		logFirstRoundStarted(player)
	end
end

local function chooseGoal(entity)
	local node = randomNode()
	entity.goalX = node.X
	entity.goalZ = node.Y
	entity.wanderTicks = rng:integer(18, 70)
end

local function blocksSegment(blockade, x, z, targetX, targetZ)
	return math.min(x, targetX) < blockade.x + blockade.halfWidth
		and math.max(x, targetX) > blockade.x - blockade.halfWidth
		and math.min(z, targetZ) < blockade.z + blockade.halfDepth
		and math.max(z, targetZ) > blockade.z - blockade.halfDepth
end

local function findBlockade(x, z, targetX, targetZ, infected)
	for _, obstacle in ipairs(vehicleObstacles) do
		if blocksSegment(obstacle, x, z, targetX, targetZ) then return obstacle end
	end
	if not infected then return nil end
	for _, blockade in ipairs(activeMapBlockades) do
		if blocksSegment(blockade, x, z, targetX, targetZ) then
			return blockade
		end
	end
	for _, blockade in ipairs(barriers) do
		if blocksSegment(blockade, x, z, targetX, targetZ) then
			return blockade
		end
	end
	return nil
end

local function getDetour(entity, blockade, moveX, direction, targetX, targetZ)
	local bestRoute, bestDistance = nil, math.huge
	local infected = entity.health == "zombie"
	for _, side in ipairs({ -1, 1 }) do
		local first, second
		if moveX then
			local sideZ = blockade.z + side * (blockade.halfDepth + 2)
			first = Vector2.new(entity.x, sideZ)
			second = Vector2.new(blockade.x + direction * (blockade.halfWidth + 2), sideZ)
		else
			local sideX = blockade.x + side * (blockade.halfWidth + 2)
			first = Vector2.new(sideX, entity.z)
			second = Vector2.new(sideX, blockade.z + direction * (blockade.halfDepth + 2))
		end
		if math.abs(second.X) <= half and math.abs(second.Y) <= half
			and not findBlockade(entity.x, entity.z, first.X, first.Y, infected)
			and not findBlockade(first.X, first.Y, second.X, second.Y, infected) then
			local distance = math.abs(first.X - entity.x) + math.abs(first.Y - entity.z)
				+ math.abs(targetX - second.X) + math.abs(targetZ - second.Y)
			if distance < bestDistance then
				bestRoute, bestDistance = { first, second }, distance
			end
		end
	end
	return bestRoute
end

local function moveAxis(entity, targetX, targetZ, speed)
	local step = speed * Config.TickSeconds
	local nextX = entity.x
	local nextZ = entity.z
	local goalX, goalZ = targetX, targetZ
	if entity.detour then
		local waypoint = entity.detour[1]
		if math.abs(waypoint.X - entity.x) <= 0.01 and math.abs(waypoint.Y - entity.z) <= 0.01 then
			table.remove(entity.detour, 1)
			waypoint = entity.detour[1]
			if not waypoint then
				entity.detour = nil
			end
		end
		if waypoint then
			goalX, goalZ = waypoint.X, waypoint.Y
		end
	end
	local dx = goalX - entity.x
	local moveX = math.abs(dx) > (if entity.detour then 0.01 else 1)
	if moveX then
		nextX += math.clamp(dx, -step, step)
	else
		local dz = goalZ - entity.z
		nextZ += math.clamp(dz, -step, step)
	end
	if entity.kind == "citizen" then
		local blockade = findBlockade(nextX, nextZ, nextX, nextZ, entity.health == "zombie")
		if blockade then
			local direction = math.sign(if moveX then nextX - entity.x else nextZ - entity.z)
			entity.detour = getDetour(entity, blockade, moveX, direction, targetX, targetZ)
			return
		end
	end
	entity.x = nextX
	entity.z = nextZ
	entity.x = math.clamp(entity.x, -half, half)
	entity.z = math.clamp(entity.z, -half, half)
end

local streetCover = RaycastParams.new()
streetCover.FilterType = Enum.RaycastFilterType.Include
streetCover.FilterDescendantsInstances = { cityFolder }
streetCover.RespectCanCollide = true

local function clearStreet(x, z, targetX, targetZ)
	local origin = Vector3.new(x, 2.7, z)
	local delta = Vector3.new(targetX - x, 0, targetZ - z)
	return delta.Magnitude < 0.1 or not workspace:Raycast(origin, delta, streetCover)
end

if expandedDistrict then
	expandedDistrict.rally = function(_, position)
		for _, entity in ipairs(entities) do
			if entity.kind ~= "citizen" or entity.health ~= "healthy" or entity == expandedDistrict.neighbor
				or entity == hospitalCivilian or (firstRescue.stage > 0 and firstRescue:reserves(entity)) then continue end
			if (Vector2.new(entity.x - position.X, entity.z - position.Z)).Magnitude <= 88
				and clearStreet(entity.x, entity.z, position.X, position.Z) then
				entity.goalX, entity.goalZ = position.X, position.Z
				entity.guidedTicks = 100
				entity.escorted = true
			end
		end
	end
end

local function moveThroughStreets(entity, targetX, targetZ, speed)
	if not Config.StreetView then
		moveAxis(entity, targetX, targetZ, speed)
		return
	end
	local goal = Vector2.new(targetX, targetZ)
	local path = entity.streetRoute
	local sameGoal = path and (path.goal - goal).Magnitude <= 10
	if not sameGoal or (path.index > #path.points and (path.goal - goal).Magnitude > 1) then
		if not entity.detour then
			path = { points = StreetNavigation.route(entity.x, entity.z, targetX, targetZ, cell), goal = goal, index = 1 }
			entity.streetRoute = path
		end
	end
	if entity.detour then
		local point = path and path.points[path.index] or goal
		moveAxis(entity, point.X, point.Y, speed)
		return
	end
	while path.index <= #path.points do
		local point = path.points[path.index]
		if (Vector2.new(entity.x, entity.z) - point).Magnitude >= 1.25 then
			moveAxis(entity, point.X, point.Y, speed)
			return
		end
		path.index += 1
	end
	-- Go the last few steps to a target on the sidewalk, but stop at a solid wall.
	if (Vector2.new(entity.x, entity.z) - goal).Magnitude <= 14 and clearStreet(entity.x, entity.z, targetX, targetZ) then
		moveAxis(entity, targetX, targetZ, speed)
	end
end

local function nearestZombie(source)
	local best = nil
	local bestDistanceSquared = if Config.StreetView then 55 * 55 else math.huge
	for _, entity in ipairs(entities) do
		if entity.kind == "citizen" and entity.health == "zombie" then
			local dx = entity.x - source.x
			local dz = entity.z - source.z
			local distanceSquared = dx * dx + dz * dz
			if distanceSquared < bestDistanceSquared
				and (not Config.StreetView or clearStreet(source.x, source.z, entity.x, entity.z)) then
				best = entity
				bestDistanceSquared = distanceSquared
			end
		end
	end
	return best, math.sqrt(bestDistanceSquared)
end

local function nearestHuman(source)
	local best = nil
	local bestDistanceSquared = if Config.StreetView then 70 * 70 else math.huge
	for _, entity in ipairs(entities) do
		if entity.kind == "citizen" and entity ~= hospitalCivilian
			and (not expandedDistrict or entity ~= expandedDistrict.neighbor)
			and not (firstRescue and firstRescue.stage > 0 and entity == firstRescue.civilian) and (entity.health == "healthy" or entity.health == "incubating") then
			local dx = entity.x - source.x
			local dz = entity.z - source.z
			local distanceSquared = dx * dx + dz * dz
			if distanceSquared < bestDistanceSquared
				and (not Config.StreetView or clearStreet(source.x, source.z, entity.x, entity.z)) then
				best = entity
				bestDistanceSquared = distanceSquared
			end
		end
	end
	return best, math.sqrt(bestDistanceSquared)
end

local function infect(entity)
	if entity.health ~= "healthy" then
		return
	end
	entity.health = "incubating"
	entity.zombieType = nil
	entity.infectionTicks = math.floor(rng:integer(Config.InfectionMinTicks, Config.InfectionMaxTicks) * activeDifficulty.infectionMultiplier)
	updateVisual(entity)
end

local function livingCounts()
	local alive = 0
	local zombies = 0
	local rescued = 0
	for _, entity in ipairs(entities) do
		if entity.kind == "citizen" then
			if entity.health == "zombie" then
				zombies += 1
			elseif entity.health ~= "eliminated" then
				alive += 1
				if entity.health == "rescued" then
					rescued += 1
				end
			end
		end
	end
	return alive, zombies, rescued
end

local function firePulse(player, look)
	if not Config.StreetView or roundOver or player.Parent ~= Players or typeof(look) ~= "Vector3" then return end
	local wide = Vector3.new(look.X, 0, look.Z)
	local length = wide.Magnitude
	if not (length >= 0.01 and length <= 1.01) then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then return end
	local now = os.clock()
	if now < (pulseReady[player.UserId] or 0) then return end
	if not Survival.consume(player) then return "empty" end
	local weapon = Survival.weapon(player)
	pulseReady[player.UserId] = now + weapon.cooldown
	local origin = root.Position
	lastPulseNoise = { x = origin.X, z = origin.Z, expires = os.clock() + 3 }
	local direction = wide / length
	local enemy, endpoint
	local best = -math.huge
	for _, entity in ipairs(entities) do
		if entity.health ~= "zombie" then continue end
		local target = entity.part.Position
		local delta = target - origin
		local distance = delta.Magnitude
		local flat = Vector3.new(delta.X, 0, delta.Z)
		if distance > weapon.range or flat.Magnitude < 0.1 or math.abs(delta.Y) > 6 then continue end
		local alignment = direction:Dot(flat.Unit)
		local score = alignment * 2 - distance / weapon.range
		if alignment >= weapon.alignment and score > best and not workspace:Raycast(origin, delta, streetCover) then
			enemy, endpoint, best = entity, target, score
		end
	end
	if not endpoint then
		local beam = direction * weapon.range
		local block = workspace:Raycast(origin, beam, streetCover)
		endpoint = if block then block.Position else origin + beam
	end
	local style = PulseEffects.equipped(player)
	local color = if style == "Electric" then PulseEffects.Electric elseif style == "Gold" then Founder.Gold else weapon.color
	local held = character:FindFirstChild("HeldPulse")
	local muzzle = held and held:FindFirstChild("Muzzle", true)
	PulseEffects.emit(effectsFolder, if muzzle then muzzle.WorldPosition else origin, endpoint, color, style == "Electric")
	if not enemy then return "miss" end
	if weapon.stun then
		enemy.staggerUntil = math.max(enemy.staggerUntil or 0, now + weapon.stun)
		enemy.behavior = "stagger"
		updateVisual(enemy)
		return "stunned"
	end
	enemy.pulseHits = (enemy.pulseHits or 0) + weapon.damage
	if enemy.pulseHits < Survival.hitsToStop(enemy.zombieType, firstRescue and enemy == firstRescue.threat and firstRescue.stage > 0) then return "hit" end
	enemy.health = "eliminated"
	updateVisual(enemy)
	return "stopped"
end

pulseRemote.OnServerEvent:Connect(function(player, look)
	local result = firePulse(player, look)
	if result then pulseRemote:FireClient(player, result) end
end)

local function rescue(entity)
	entity.health = "rescued"
	if boardingRamp then
		entity.boarding = Vector3.new(entity.x, entity.elevation or 0, entity.z)
		entity.boardingTick = elapsedTicks
	end
end

local function animateBoarding(entity)
	local elapsed = (elapsedTicks - entity.boardingTick) * Config.TickSeconds
	if elapsed >= 1.7 then
		entity.boarding = nil
	else
		local cabin = lastMapRotation * (truckPosition + Vector3.new(0, 3, -5))
		local position = entity.boarding:Lerp(cabin, elapsed / 1.7)
		entity.x, entity.z, entity.elevation = position.X, position.Z, position.Y
	end
	updateVisual(entity)
end

local function simulateTick()
	local avatarRoles = syncAvatarPositions()
	local crewSize = crewCount()
	if roundOver then
		local now = os.clock()
		if not roundHasStarted then
			if crewSize == 0 then
				roundResetAt = 0
				return
			end
			if roundResetAt == 0 then
				roundResetAt = now + (if Config.StreetView then Config.StreetPracticeSeconds else Config.PracticeSeconds)
			end
		end
		if now >= roundResetAt then
			resetRound()
			return
		end
		if not roundHasStarted then
			if Config.StreetView then
				for _, entity in ipairs(entities) do
					if entity.kind == "citizen" and entity ~= hospitalCivilian and entity ~= firstRescue.civilian
						and (not expandedDistrict or entity ~= expandedDistrict.neighbor) then
						if math.abs(entity.x - entity.goalX) < 1 and math.abs(entity.z - entity.goalZ) < 1 then chooseGoal(entity) end
						moveThroughStreets(entity, entity.goalX, entity.goalZ, Config.CitizenSpeed * 0.48)
						updateVisual(entity)
					end
				end
			end
			for _, agent in pairs(agents) do
				if not Config.StreetView then moveAxis(agent, agent.goalX, agent.goalZ, 22) end
				updateVisual(agent)
			end
		end
		if now - lastIntermissionStateAt >= Config.StateUpdateSeconds then
			lastIntermissionStateAt = now
			local alive, zombies, rescued = livingCounts()
			stateRemote:FireAllClients({
				alive = alive,
				zombies = zombies,
				rescued = rescued,
				elapsed = math.min(elapsedTicks * Config.TickSeconds, roundDuration),
				cityIndex = math.floor((alive / Config.CitizenCount) * 100 + 0.5),
				seed = Config.Seed,
				ended = roundHasStarted,
				training = not roundHasStarted,
				outcome = convoyOutcome(),
				nextRoundIn = math.max(0, math.ceil(roundResetAt - now)),
				difficultyAssist = crewSize < 4,
				modifier = roundModifier.name,
				difficultyId = selectedDifficultyForVote().id,
				difficultyName = selectedDifficultyForVote().name,
				difficultyDescription = selectedDifficultyForVote().description,
				rescueTarget = if roundHasStarted then roundRescueTarget else Convoy.RescueTarget(selectedDifficultyForVote().rescueTarget, crewSize),
				difficultyCanVote = true,
				difficultyVoteCount = select(2, getWinningDifficulty()),
				difficultyVoteTotal = select(3, getWinningDifficulty()),
				mapName = activeMapTheme.name,
				extractionX = extractionPosition.X,
				extractionZ = extractionPosition.Y,
				readyCount = (function()
					local count = 0
					for _, player in ipairs(Players:GetPlayers()) do
						if readyPlayers[player.UserId] then count += 1 end
					end
					return count
				end)(),
				playerCount = crewSize,
				roundNumber = roundNumber,
			})
		end
		return
	end
	if crewSize > 0 then
		roundRescueTarget = math.min(roundRescueTarget, Convoy.RescueTarget(activeDifficulty.rescueTarget, crewSize))
	end
	elapsedTicks += 1
	local elapsed = elapsedTicks * Config.TickSeconds
	local radioBonus = if cityMissions and cityMissions.stage == 4 then 20 else 0
	local generatorBonus = if expandedDistrict and expandedDistrict.area:GetAttribute("GeneratorOn") then 14 else 0
	local evacuationWindow = baseEvacuationWindow + radioBonus + generatorBonus
	local isOpen = Convoy.IsOpen(elapsed, roundDuration, evacuationWindow)
	if isOpen and not extractionActive then
		extractionText.Text = "CONVOY · ABORDAJE"
		extractionBillboard.Enabled = true
		extractionPad.Color = Color3.fromRGB(129, 255, 183)
		extractionPad.Transparency = 0.1
		setRamp(true)
	end
	extractionActive = isOpen
	local rescueActive = firstRescue and firstRescue.stage > 0
	if rescueActive then firstRescue:step(elapsed, moveAxis, avatarRoles, agents) end
	if expandedDistrict then expandedDistrict:step(Config.TickSeconds) end
	for _, entity in ipairs(entities) do
		if entity.boarding then
			animateBoarding(entity)
		elseif (rescueActive and firstRescue:reserves(entity)) or (expandedDistrict and entity == expandedDistrict.neighbor) then
			continue
		elseif entity == hospitalCivilian then
			local wasRescued = entity.health == "rescued"
			hospital:step(Config.TickSeconds, extractionActive)
			if not wasRescued and entity.health == "rescued" then rescue(entity) end
		elseif entity.kind == "agent" then
			if not Config.StreetView then moveAxis(entity, entity.goalX, entity.goalZ, 22) end
			updateVisual(entity)
		elseif entity.health == "incubating" then
			if extractionActive and not Config.StreetView then
				entity.behavior = "evacuate"
				local dx = extractionPosition.X - entity.x
				local dz = extractionPosition.Y - entity.z
				if dx * dx + dz * dz <= 14 * 14 then
					rescue(entity)
				else
					moveThroughStreets(entity, extractionPosition.X, extractionPosition.Y, Config.CitizenSpeed * roundModifier.citizenSpeed)
				end
			end
		if entity.health == "incubating" then
			entity.infectionTicks -= 1
			if entity.infectionTicks <= 0 then
				entity.health = "zombie"
				entity.zombieType = if rng:nextNumber() < Config.RunnerZombieChance then "runner" else "slow"
				chooseGoal(entity)
			end
		end
			updateVisual(entity)
		elseif entity.health == "zombie" and os.clock() < (entity.staggerUntil or 0) then
			entity.behavior = "stagger"
			updateVisual(entity)
		elseif entity.health == "zombie" then
			local target, distance = nearestHuman(entity)
			local avatar
			for role, humanoid in pairs(avatarRoles) do
				local agent = agents[role]
				local gap = (Vector2.new(agent.x - entity.x, agent.z - entity.z)).Magnitude
				if agent.elevation <= 7 and gap <= 40 and (not target or gap < distance)
				and clearStreet(entity.x, entity.z, agent.x, agent.z) then
					target, distance, avatar = agent, gap, humanoid
				end
			end
			if target then
				entity.behavior = "chase"
				entity.lastSeen = { x = target.x, z = target.z, expires = elapsed + 4 }
				if avatar and distance <= 6 then
					local start = Vector3.new(entity.x, 2.7, entity.z)
					local finish = Vector3.new(target.x, target.elevation, target.z)
					local blocked = workspace:Raycast(start, finish - start, streetCover)
					if not blocked and os.clock() >= (entity.nextAttack or 0) then
						entity.nextAttack = os.clock() + 1.2
						avatar:TakeDamage(if Config.StreetView then 20 else 12)
					end
				elseif not avatar and distance <= 7 then
					if not Config.StreetView or clearStreet(entity.x, entity.z, target.x, target.z) then infect(target) end
				else
					local playerCoverage = crewSize / 4
					local soloAssist = 0.88 + playerCoverage * 0.12
					local variantSpeed = if entity.zombieType == "runner" then Config.RunnerZombieMultiplier else Config.SlowZombieMultiplier
					moveThroughStreets(entity, target.x, target.z, Config.ZombieSpeed * variantSpeed * soloAssist * roundModifier.zombieSpeed * activeDifficulty.zombieSpeedMultiplier)
				end
			elseif Config.StreetView then
				local lastSeen = entity.lastSeen
				if lastPulseNoise and os.clock() < lastPulseNoise.expires
					and (Vector2.new(entity.x - lastPulseNoise.x, entity.z - lastPulseNoise.z)).Magnitude < 58
					and (not lastSeen or elapsed >= lastSeen.expires) then
					entity.lastSeen = { x = lastPulseNoise.x, z = lastPulseNoise.z, expires = elapsed + 3 }
					lastSeen = entity.lastSeen
				end
				if lastSeen and elapsed < lastSeen.expires then
					entity.behavior = "search"
					moveThroughStreets(entity, lastSeen.x, lastSeen.z, Config.ZombieSpeed * 0.64)
				else
					entity.behavior = "wander"
					entity.wanderTicks -= 1
					if entity.wanderTicks <= 0 then chooseGoal(entity) end
					moveThroughStreets(entity, entity.goalX, entity.goalZ, Config.ZombieSpeed * 0.38)
				end
			end
			updateVisual(entity)
		elseif entity.health == "healthy" then
			if Config.StreetView and not entity.escorted then
				for role in pairs(avatarRoles) do
					local escort = agents[role]
					if escort.elevation <= 7 and (Vector2.new(entity.x - escort.x, entity.z - escort.z)).Magnitude <= 21
						and clearStreet(entity.x, entity.z, escort.x, escort.z) then
						entity.escorted = true
						break
					end
				end
			end
			if extractionActive and (not Config.StreetView or entity.escorted or entity.guidedTicks > 0) then
				entity.behavior = "evacuate"
				local dx = extractionPosition.X - entity.x
				local dz = extractionPosition.Y - entity.z
				if dx * dx + dz * dz <= 14 * 14 then
					rescue(entity)
				else
					moveThroughStreets(entity, extractionPosition.X, extractionPosition.Y, Config.CitizenSpeed * 1.2 * roundModifier.citizenSpeed)
				end
			elseif Config.StreetView then
				local zombie = nearestZombie(entity)
				if zombie and elapsed >= (entity.fearUntil or 0) then
					entity.fearUntil = elapsed + 2
					entity.detour, entity.streetRoute = nil, nil
					entity.goalX, entity.goalZ = StreetNavigation.flee(entity.x, entity.z, zombie.x, zombie.z, cell, half)
				end
				local fleeing = elapsed < (entity.fearUntil or 0)
				if not fleeing then
					entity.wanderTicks -= 1
					if entity.guidedTicks > 0 then entity.guidedTicks -= 1
					elseif entity.wanderTicks <= 0 then chooseGoal(entity) end
				end
				entity.behavior = if fleeing then "flee" else "wander"
				moveThroughStreets(entity, entity.goalX, entity.goalZ,
					Config.CitizenSpeed * (if fleeing then 1.5 else 1) * roundModifier.citizenSpeed)
			else
				entity.wanderTicks -= 1
				if entity.guidedTicks > 0 then
					entity.guidedTicks -= 1
				elseif entity.wanderTicks <= 0 then
					chooseGoal(entity)
				end
				local zombie, distance = nearestZombie(entity)
				if zombie and distance < 55 then
					local awayX = entity.x - zombie.x
					local awayZ = entity.z - zombie.z
					local node = randomNode()
					if math.abs(awayX) > math.abs(awayZ) then
						entity.goalX = math.clamp(entity.x + (if awayX >= 0 then cell else -cell), -half, half)
						entity.goalZ = node.Y
					else
						entity.goalZ = math.clamp(entity.z + (if awayZ >= 0 then cell else -cell), -half, half)
						entity.goalX = node.X
					end
					moveAxis(entity, entity.goalX, entity.goalZ, Config.CitizenSpeed * 1.5 * roundModifier.citizenSpeed)
				else
					moveAxis(entity, entity.goalX, entity.goalZ, Config.CitizenSpeed * roundModifier.citizenSpeed)
				end
			end
			updateVisual(entity)
		end
	end

	local alive, zombies, rescued = livingCounts()
	local departureVoteCount = countDepartureVotes()
	roundResult = Convoy.Result(elapsed, roundDuration, alive, rescued, roundRescueTarget, departureVoteCount, crewSize)
	if roundResult then
		roundOver = true
		if hospital then hospital:finish() end
		if cityMissions then cityMissions:finish() end
		if expandedDistrict then expandedDistrict:finish() end
		if firstRescue then firstRescue:setStage(0) end
		extractionActive = false
		extractionText.Text = convoyOutcome()
		for _, entity in ipairs(entities) do
			if entity.boarding then
				entity.boarding = nil
				updateVisual(entity)
			end
		end
		setRamp(false)
		if roundResult == "departed" then
			local direction = Vector3.new(extractionPosition.X, 0, extractionPosition.Y).Unit
			for _, gate in ipairs(perimeterGates) do
				if gate.part.Position:Dot(direction) > boundary - 1 then
					TweenService:Create(gate.part, TweenInfo.new(0.55), { CFrame = gate.closed + Vector3.new(0, 12, 0) }):Play()
					break
				end
			end
			task.delay(if boardingRamp then 0.6 else 0, function()
				for _, part in ipairs(truckParts) do
					TweenService:Create(part, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						CFrame = part.CFrame + direction * 80,
					}):Play()
				end
			end)
		end
		roundResetAt = os.clock() + Config.RoundIntermissionSeconds
		lastIntermissionStateAt = 0
		if not roundAwarded then
			roundAwarded = true
			local won = roundResult == "departed"
			for _, player in ipairs(Players:GetPlayers()) do
				if not playerCanControlRole(player, player:GetAttribute("AgentRole")) then
					continue
				end
				local summary = Progression.AwardRound(player, alive, won, rescued, activeDifficulty.xpMultiplier)
				logCustomEvent(player, "RoundFinished", if summary then summary.teamScore else alive)
				if won then
					logCustomEvent(player, "RoundWon")
				end
				if summary then
					summary.roundNumber = roundNumber
					summaryRemote:FireClient(player, summary)
					task.defer(Progression.Save, player)
				end
			end
		end
	end
	local stateInterval = math.max(1, math.floor(Config.StateUpdateSeconds / Config.TickSeconds))
	if roundOver or elapsedTicks % stateInterval == 0 then
		stateRemote:FireAllClients({
			alive = alive,
			zombies = zombies,
			rescued = rescued,
			extractionActive = extractionActive,
			extractionSecondsLeft = math.max(0, math.ceil(roundDuration - elapsed)),
			extractionOpensIn = math.max(0, math.ceil(roundDuration - evacuationWindow - elapsed)),
			canVoteDeparture = not roundOver and Convoy.CanVote(extractionActive, rescued, roundRescueTarget, crewSize),
			departureVoteCount = departureVoteCount,
			departureVotesNeeded = Convoy.VotesNeeded(crewSize),
			elapsed = elapsed,
			cityIndex = math.floor((alive / Config.CitizenCount) * 100 + 0.5),
			seed = Config.Seed,
			ended = roundOver,
			outcome = if roundResult then convoyOutcome() else nil,
			nextRoundIn = if roundOver then Config.RoundIntermissionSeconds else 0,
			difficultyAssist = crewSize < 4,
			modifier = roundModifier.name,
			difficultyId = activeDifficulty.id,
			difficultyName = activeDifficulty.name,
			difficultyDescription = activeDifficulty.description,
			rescueTarget = roundRescueTarget,
			difficultyCanVote = roundOver,
			difficultyVoteCount = select(2, getWinningDifficulty()),
			difficultyVoteTotal = select(3, getWinningDifficulty()),
			mapName = activeMapTheme.name,
			extractionX = extractionPosition.X,
			extractionZ = extractionPosition.Y,
			roundNumber = roundNumber,
		})
	end
end

local function finiteNumber(value)
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

local function nearestStreetCoordinate(value)
	local gridIndex = math.floor((value + half) / cell + 0.5)
	return math.clamp(-half + gridIndex * cell, -half, half)
end

orderRemote.OnServerEvent:Connect(function(player, agentId, x, z)
	if Config.StreetView then return end
	if (roundOver and roundHasStarted) or not playerCanControlRole(player, agentId) then
		return
	end
	if not finiteNumber(x) or not finiteNumber(z) then
		return
	end
	local now = os.clock()
	if now - (lastOrderAt[player.UserId] or 0) < 0.2 then
		return
	end
	lastOrderAt[player.UserId] = now
	local agent = agents[agentId]
	agent.goalX = nearestStreetCoordinate(x)
	agent.goalZ = nearestStreetCoordinate(z)
	orderAcceptedRemote:FireClient(player, agent.goalX, agent.goalZ)
	if not firstOrderLogged[player] then
		firstOrderLogged[player] = true
		logCustomEvent(player, "FirstOrderAccepted")
	end
end)

readyRemote.OnServerEvent:Connect(function(player)
	if Config.StreetView or not roundOver or roundHasStarted or not playerCanControlRole(player, player:GetAttribute("AgentRole")) then
		return
	end
	readyPlayers[player.UserId] = true
	local playerCount = crewCount()
	local readyCount = 0
	for _, currentPlayer in ipairs(Players:GetPlayers()) do
		if readyPlayers[currentPlayer.UserId] then
			readyCount += 1
		end
	end
	if playerCount > 0 and readyCount >= playerCount then
		roundResetAt = math.min(roundResetAt, os.clock() + 3)
	end
end)

departureRemote.OnServerEvent:Connect(function(player, votedRound)
	if roundOver or votedRound ~= roundNumber or player.Parent ~= Players or departureVotes[player.UserId] then
		return
	end
	if not playerCanControlRole(player, player:GetAttribute("AgentRole")) or not extractionActive then
		return
	end
	if Config.StreetView then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or (Vector2.new(root.Position.X, root.Position.Z) - extractionPosition).Magnitude > 26 then return end
	end
	local _, _, rescued = livingCounts()
	if Convoy.CanVote(extractionActive, rescued, roundRescueTarget, crewCount()) then
		departureVotes[player.UserId] = true
	end
end)

local lastDifficultyVoteAt = {}
difficultyRemote.OnServerEvent:Connect(function(player, difficultyId)
	if not roundOver or not playerCanControlRole(player, player:GetAttribute("AgentRole")) or typeof(difficultyId) ~= "string" then
		return
	end
	local now = os.clock()
	if now - (lastDifficultyVoteAt[player.UserId] or 0) < 0.35 then
		return
	end
	local validDifficulty = false
	for _, difficulty in ipairs(Config.DifficultyModes) do
		if difficulty.id == difficultyId then
			validDifficulty = true
			break
		end
	end
	if not validDifficulty then
		return
	end
	lastDifficultyVoteAt[player.UserId] = now
	difficultyVotes[player.UserId] = difficultyId
	player:SetAttribute("DifficultyVote", difficultyId)
end)

local function findTreatableCitizen(agent)
	local target, bestDistance = nil, 28 * 28
	for _, entity in ipairs(entities) do
		if entity.kind == "citizen" and entity.health == "incubating"
			and entity.infectionTicks > Config.InfectionMinTicks / 2 then
			local dx, dz = entity.x - agent.x, entity.z - agent.z
			local distance = dx * dx + dz * dz
			if distance < bestDistance then
				target, bestDistance = entity, distance
			end
		end
	end
	return target
end

abilityRemote.OnServerEvent:Connect(function(player, agentId)
	if Config.StreetView then
		if roundOver or not syncAvatarPositions()[agentId] then return end
	end
	if (roundOver and roundHasStarted) or not playerCanControlRole(player, agentId) then
		return
	end
	local now = os.clock()
	if now - (lastAbilityRequestAt[player.UserId] or 0) < 0.25 then
		return
	end
	local remaining = Config.AbilityCooldownSeconds - (now - (lastRoleAbilityAt[agentId] or 0))
	if remaining > 0 then
		abilityStatusRemote:FireClient(player, agentId, remaining)
		return
	end
	lastAbilityRequestAt[player.UserId] = now
	local agent = agents[agentId]
	local patient = nil
	if agentId == "Paramedic" then
		patient = findTreatableCitizen(agent)
		if not patient then
			abilityStatusRemote:FireClient(player, agentId, 0, "NO HAY CIVILES CURABLES CERCA")
			return
		end
	end
	lastRoleAbilityAt[agentId] = now
	for userId in pairs(roleOwners[agentId]) do
		local teammate = Players:GetPlayerByUserId(userId)
		if teammate then
			abilityStatusRemote:FireClient(teammate, agentId, Config.AbilityCooldownSeconds)
		end
	end
	if roundHasStarted then
		Progression.RecordAbility(player)
	end
	if agentId == "Police" then
		local target = nil
		local bestDistance = if Config.StreetView then 17 * 17 else 65 * 65
		for _, entity in ipairs(entities) do
			if entity.kind == "citizen" and entity.health == "zombie" then
				local dx = entity.x - agent.x
				local dz = entity.z - agent.z
				local distance = dx * dx + dz * dz
				if distance < bestDistance and (not Config.StreetView or clearStreet(agent.x, agent.z, entity.x, entity.z)) then
					target = entity
					bestDistance = distance
				end
			end
		end
		if target then
			if Config.StreetView then
				target.staggerUntil = os.clock() + 2
				target.behavior = "stagger"
			else
				target.health = "eliminated"
			end
			updateVisual(target)
		end
	elseif patient then
		patient.health = "healthy"
		patient.infectionTicks = 0
		updateVisual(patient)
	elseif agentId == "Megaphone" then
		for _, entity in ipairs(entities) do
			if entity.kind == "citizen" and entity.health == "healthy" then
				local dx = entity.x - agent.x
				local dz = entity.z - agent.z
				if dx * dx + dz * dz < 80 * 80 then
					entity.goalX = agent.x
					entity.goalZ = agent.z
					entity.guidedTicks = 60
				end
			end
		end
	elseif agentId == "Worker" then
		local barrierX = agent.x
		local barrierZ = math.clamp(agent.z + 14, -half, half)
		local barricade = makePart("Barricade", Vector3.new(18, 8, 4), Vector3.new(barrierX, 4, barrierZ), Color3.fromRGB(194, 145, 93), Enum.Material.WoodPlanks, effectsFolder)
		local barrierData = { x = barrierX, z = barrierZ, halfWidth = 12, halfDepth = 5, part = barricade }
		table.insert(barriers, barrierData)
		task.delay(30, function()
			if barricade.Parent then
				barricade:Destroy()
			end
			local index = table.find(barriers, barrierData)
			if index then
				table.remove(barriers, index)
			end
		end)
	end
end)

buyCosmeticRemote.OnServerEvent:Connect(function(player, cosmeticId)
	if typeof(cosmeticId) ~= "string" then
		return
	end
	local now = os.clock()
	if now - (lastCosmeticRequestAt[player.UserId] or 0) < 1 then
		return
	end
	lastCosmeticRequestAt[player.UserId] = now
	local success = Progression.BuyOrEquipCosmetic(player, cosmeticId)
	cosmeticStatusRemote:FireClient(player, success, cosmeticId, player:GetAttribute("Tokens") or 0)
end)

local function freezeAvatar(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	if root then
		root.CFrame = CFrame.new(lobbyOrigin + Vector3.new(0, 6, 0))
		root.Anchored = true
		root.Transparency = 1
	end
	for _, descendant in ipairs(character:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant ~= root then
			descendant.Transparency = 1
			descendant.CanCollide = false
		elseif descendant:IsA("Decal") then
			descendant.Transparency = 1
		end
	end
end

local founderPlaque = if cityMissions and Config.PaintPassId > 0 then Founder.plaque(cityMissions.sites.Shelter,
	CFrame.new(cityMissions.radio.Position + Vector3.new(4, 2.4, -5.3))) else nil

local function refreshFounders(exiting)
	if not founderPlaque then return end
	local names = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= exiting and player:GetAttribute("PaintPassOwned") == true then
			table.insert(names, "@" .. player.Name)
			local character = player.Character
			local torso = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"))
			if torso then Founder.jacket(torso) end
		end
	end
	table.sort(names)
	founderPlaque.Text = if #names > 0 then "FUNDADORES DEL CONVOY\n" .. table.concat(names, "  ·  ") else "FUNDADORES DEL CONVOY"
end

if founderPlaque then refreshFounders() end

local function connectCharacter(player)
	if survival and player:GetAttribute("HasPulse") == nil then survival:restore(player) end
	player:GetAttributeChangedSignal("PaintPassOwned"):Connect(function() refreshFounders() end)
	local function applyRescueGear()
		if player.Character and player:GetAttribute("RescueGearOwned") == true then RescueGear.outfit(player.Character) end
	end
	player:GetAttributeChangedSignal("RescueGearOwned"):Connect(applyRescueGear)
	player.CharacterAppearanceLoaded:Connect(function(character)
		if player.Character == character then applyRescueGear() end
	end)
	local function setup(character)
		if Config.StreetView then
			local humanoid = character:WaitForChild("Humanoid", 8)
			local root = character:WaitForChild("HumanoidRootPart", 8)
			if not humanoid or not root or player.Character ~= character or character:GetAttribute("StreetSpawned") then return end
			character:SetAttribute("StreetSpawned", true)
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			safeStreetPositions[player] = nil
			local spawn = player.RespawnLocation
			if spawn and (Vector2.new(root.Position.X, root.Position.Z) - Vector2.new(spawn.Position.X, spawn.Position.Z)).Magnitude > 5 then
				-- The first avatar can finish spawning before PlayerAdded chooses RespawnLocation.
				local lift = humanoid.HipHeight + root.Size.Y / 2 + 1
				character:PivotTo(spawn.CFrame + Vector3.new(0, lift, 0))
				root.AssemblyLinearVelocity = Vector3.zero
			end
			local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
			if torso and player:GetAttribute("PaintPassOwned") == true then Founder.jacket(torso) end
			Survival.refresh(player)
			applyRescueGear()
			humanoid.Died:Once(function()
				cityMissions:drop(player)
				chooseStreetSpawn(player)
			end)
		else
			freezeAvatar(character)
		end
	end
	if Config.StreetView then chooseStreetSpawn(player) end
	player.CharacterAdded:Connect(setup)
	if player.Character then task.spawn(setup, player.Character) end
end

local function setPassOwnership(player, passId, attribute)
	if passId <= 0 then
		player:SetAttribute(attribute, false)
		return
	end
	local success, result = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
	if player.Parent == Players and success and player:GetAttribute(attribute) ~= true then
		player:SetAttribute(attribute, result == true)
	end
end

local function checkCosmeticPasses(player)
	task.spawn(setPassOwnership, player, Config.PaintPassId, "PaintPassOwned")
	task.spawn(setPassOwnership, player, Config.ElectricPassId, "ElectricPassOwned")
	task.spawn(setPassOwnership, player, Config.RescueGearPassId, "RescueGearOwned")
	task.spawn(setPassOwnership, player, Config.RescueCardPassId, "RescueCardOwned")
	task.spawn(setPassOwnership, player, Config.ConvoyGesturesPassId, "ConvoyGesturesOwned")
end

local function releaseRole(player)
	local currentRole = player:GetAttribute("AgentRole")
	if playerCanControlRole(player, currentRole) then
		roleOwners[currentRole][player.UserId] = nil
		roleOwnerCounts[currentRole] -= 1
	end
end

local function setOwnedRole(player, selectedRole)
	releaseRole(player)
	roleOwners[selectedRole][player.UserId] = true
	roleOwnerCounts[selectedRole] += 1
	lastRoleByUserId[player.UserId] = selectedRole
	player:SetAttribute("AgentRole", selectedRole)
	roleRemote:FireClient(player, selectedRole)
end

local function assignRole(player)
	-- PlayerAdded and the existing-player bootstrap can overlap during startup.
	-- Keep assignment idempotent so a join race cannot count a player twice.
	local currentRole = player:GetAttribute("AgentRole")
	if roleOwners[currentRole] and roleOwners[currentRole][player.UserId] then
		roleRemote:FireClient(player, currentRole)
		return
	end
	local selectedRole = lastRoleByUserId[player.UserId]
	if roleOwnerCounts[selectedRole] ~= 0 then
		selectedRole = nil
		for _, role in ipairs(roleOrder) do
			if roleOwnerCounts[role] == 0 then
				selectedRole = role
				break
			end
		end
	end
	if not selectedRole then
		player:SetAttribute("AgentRole", "Spectator")
		return
	end
	setOwnedRole(player, selectedRole)
	logOnboardingStep(player, 2, "RoleAssigned")
end

chooseRoleRemote.OnServerEvent:Connect(function(player, role)
	if typeof(role) ~= "string" or roleOwnerCounts[role] == nil or player.Parent ~= Players then
		return
	end
	if roleOwnerCounts[role] ~= 0 then
		if Config.StreetView and not playerCanControlRole(player, role) then
			chooseRoleRemote:FireClient(player)
		end
		return
	end
	setOwnedRole(player, role)
end)

Players.PlayerAdded:Connect(function(player)
	logPlayerJoined(player)
	readyPlayers[player.UserId] = nil
	if roundOver and not roundHasStarted and roundResetAt > 0 then
		roundResetAt = math.max(roundResetAt, os.clock() + 3)
	end
	connectCharacter(player)
	task.spawn(Progression.Load, player)
	assignRole(player)
	checkCosmeticPasses(player)
	if roundHasStarted then
		logFirstRoundStarted(player)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	if survival then survival:remember(player) end
	refreshFounders(player)
	pulseReady[player.UserId] = nil
	if cityMissions then cityMissions:drop(player) end
	safeStreetPositions[player] = nil
	releaseRole(player)
	lastOrderAt[player.UserId] = nil
	firstOrderLogged[player] = nil
	lastAbilityRequestAt[player.UserId] = nil
	lastCosmeticRequestAt[player.UserId] = nil
	lastDifficultyVoteAt[player.UserId] = nil
	difficultyVotes[player.UserId] = nil
	departureVotes[player.UserId] = nil
	readyPlayers[player.UserId] = nil
	loggedSessions[player.UserId] = nil
	if roundOver and not roundHasStarted and roundResetAt > 0 then
		local remainingCount = 0
		local readyCount = 0
		for _, currentPlayer in ipairs(Players:GetPlayers()) do
			if currentPlayer ~= player and playerCanControlRole(currentPlayer, currentPlayer:GetAttribute("AgentRole")) then
				remainingCount += 1
				if readyPlayers[currentPlayer.UserId] then
					readyCount += 1
				end
			end
		end
		if remainingCount == 0 then
			roundResetAt = 0
		elseif readyCount == remainingCount then
			roundResetAt = math.min(roundResetAt, os.clock() + 3)
		end
	end
	Progression.Save(player)
	Progression.Forget(player)
end)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased or player.Parent ~= Players then return end
	if Config.PaintPassId > 0 and passId == Config.PaintPassId then
		player:SetAttribute("PaintPassOwned", true)
	elseif Config.ElectricPassId > 0 and passId == Config.ElectricPassId then
		player:SetAttribute("ElectricPassOwned", true)
		player:SetAttribute("EquippedPulse", "Electric")
	elseif passId == Config.RescueGearPassId then
		player:SetAttribute("RescueGearOwned", true)
	elseif passId == Config.RescueCardPassId then
		player:SetAttribute("RescueCardOwned", true)
	elseif passId == Config.ConvoyGesturesPassId then
		player:SetAttribute("ConvoyGesturesOwned", true)
	end
end)

-- Handles Studio's test players that may already exist when the script starts.
for _, player in ipairs(Players:GetPlayers()) do
	logPlayerJoined(player)
	task.spawn(function()
		connectCharacter(player)
		assignRole(player)
		Progression.Load(player)
		checkCosmeticPasses(player)
	end)
end

game:BindToClose(function()
	local pending = 0
	for _, player in ipairs(Players:GetPlayers()) do
		pending += 1
		task.spawn(function()
			Progression.Save(player)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 8
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		local startedAt = os.clock()
		simulateTick()
		task.wait(math.max(0, Config.TickSeconds - (os.clock() - startedAt)))
	end
end)
