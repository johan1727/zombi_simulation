local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Config = require(ReplicatedStorage.Shared.Config)
if Config.StreetView then return end
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local orderRemote = remotes:WaitForChild("IssueOrder")
local orderAcceptedRemote = remotes:WaitForChild("OrderAccepted")
local abilityRemote = remotes:WaitForChild("UseAbility")
local stateRemote = remotes:WaitForChild("MatchState")
local roleRemote = remotes:WaitForChild("RoleAssigned")
local summaryRemote = remotes:WaitForChild("RoundSummary")
local abilityStatusRemote = remotes:WaitForChild("AbilityStatus")
local buyCosmeticRemote = remotes:WaitForChild("BuyCosmetic")
local cosmeticStatusRemote = remotes:WaitForChild("CosmeticStatus")
local readyRemote = remotes:WaitForChild("ReadyUp")
local difficultyRemote = remotes:WaitForChild("VoteDifficulty")
local departureRemote = remotes:WaitForChild("VoteDeparture")
local chooseRoleRemote = remotes:WaitForChild("ChooseRole")

local camera = Workspace.CurrentCamera
local cameraHeight = 610
local cameraTarget = Vector3.zero
local viewCityMode = false
local cameraRound = nil
local lobbyFocus = Vector3.new(0, 6, Config.MapHalfSize + Config.BriefingLobbyOffset)

local function updateCamera(targetPosition)
	camera.CameraType = Enum.CameraType.Scriptable
	-- A shallow isometric angle reveals building shape while keeping the whole grid readable.
	local portrait = camera.ViewportSize.X < camera.ViewportSize.Y
	local compact = math.min(camera.ViewportSize.X, camera.ViewportSize.Y) < 600
	local tilt = if portrait then 0.24 else 0.38
	local height = if compact then cameraHeight * 0.44 else cameraHeight
	if targetPosition then
		cameraTarget = targetPosition
	end
	camera.CFrame = CFrame.lookAt(cameraTarget + Vector3.new(height * tilt, height, height * tilt), cameraTarget, Vector3.new(0, 0, -1))
	camera.Focus = CFrame.new(cameraTarget)
	camera.FieldOfView = if portrait then 62 else 48
end
updateCamera()

local screen = Instance.new("ScreenGui")
screen.Name = "PandemiaHUD"
screen.ResetOnSpawn = false
screen.Parent = playerGui
local screenScale = Instance.new("UIScale")
screenScale.Name = "ResponsiveScale"
screenScale.Parent = screen

local function makeLabel(name, text, size, position, textSize)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundColor3 = Color3.fromRGB(17, 27, 34)
	label.BackgroundTransparency = 0.12
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = Color3.fromRGB(239, 244, 237)
	label.TextSize = textSize
	label.TextWrapped = true
	label.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(91, 145, 150)
	stroke.Transparency = 0.56
	stroke.Thickness = 1
	stroke.Parent = label
	return label
end

local function makeButton(name, text, size, position, color)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.Text = text
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextSize = 14
	button.TextWrapped = true
	button.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(205, 226, 211)
	stroke.Transparency = 0.68
	stroke.Thickness = 1
	stroke.Parent = button
	return button
end

local title = makeLabel("Title", "PANDEMIA   /   ÚLTIMO CONVOY", UDim2.fromOffset(380, 46), UDim2.fromOffset(20, 20), 18)
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = Color3.fromRGB(140, 231, 187)

local stats = makeLabel("Stats", "Conectando con la ciudad…", UDim2.fromOffset(380, 132), UDim2.fromOffset(20, 78), 16)
stats.TextXAlignment = Enum.TextXAlignment.Left
stats.TextYAlignment = Enum.TextYAlignment.Top
local progressLabel = makeLabel("Progress", "NIVEL 1 · 0 XP · 0 FICHAS", UDim2.fromOffset(280, 68), UDim2.new(1, -300, 0, 126), 12)
progressLabel.TextXAlignment = Enum.TextXAlignment.Left
progressLabel.TextYAlignment = Enum.TextYAlignment.Center

local selection = makeLabel("Selection", "ESPERANDO TU ROL…", UDim2.fromOffset(430, 82), UDim2.new(0.5, -215, 1, -110), 15)
local abilityButton = makeButton("Ability", "Q  ·  HABILIDAD", UDim2.fromOffset(205, 48), UDim2.new(1, -225, 1, -72), Color3.fromRGB(49, 112, 92))
local shopButton = makeButton("Shop", "PASE FUNDADOR  ·  COSMÉTICO", UDim2.fromOffset(280, 44), UDim2.new(1, -300, 0, 20), Color3.fromRGB(83, 73, 126))
local helpButton = makeButton("HowToPlay", "CÓMO JUGAR  ·  ?", UDim2.fromOffset(200, 42), UDim2.new(1, -220, 0, 74), Color3.fromRGB(45, 83, 102))
local inviteButton = makeButton("InviteFriends", "INVITAR AMIGOS", UDim2.fromOffset(280, 42), UDim2.new(1, -300, 0, 202), Color3.fromRGB(54, 105, 91))
local readyButton = makeButton("ReadyUp", "EMPEZAR PARTIDA", UDim2.fromOffset(210, 42), UDim2.new(1, -225, 1, -132), Color3.fromRGB(44, 132, 103))
readyButton.Visible = false
local isReadyForRound = false
local difficultyButton = makeButton("DifficultyVote", "VOTAR DIFICULTAD", UDim2.fromOffset(230, 40), UDim2.fromOffset(20, 266), Color3.fromRGB(68, 91, 123))
difficultyButton.Visible = false
local cityViewButton = makeButton("BriefingCityView", "VER CIUDAD", UDim2.fromOffset(230, 40), UDim2.fromOffset(20, 312), Color3.fromRGB(45, 105, 94))
cityViewButton.Visible = false

local miniMap = Instance.new("Frame")
miniMap.Name = "TacticalMap"
miniMap.Size = UDim2.fromOffset(156, 174)
miniMap.Position = UDim2.new(1, -168, 0, 252)
miniMap.BackgroundColor3 = Color3.fromRGB(17, 27, 34)
miniMap.BackgroundTransparency = 0.08
miniMap.BorderSizePixel = 0
miniMap.ZIndex = 3
miniMap.Parent = screen
local miniMapCorner = Instance.new("UICorner")
miniMapCorner.CornerRadius = UDim.new(0, 12)
miniMapCorner.Parent = miniMap
local miniMapStroke = Instance.new("UIStroke")
miniMapStroke.Color = Color3.fromRGB(91, 145, 150)
miniMapStroke.Transparency = 0.45
miniMapStroke.Parent = miniMap
local miniMapTitle = Instance.new("TextButton")
miniMapTitle.Name = "TacticalMapTitle"
miniMapTitle.Position = UDim2.fromOffset(8, 4)
miniMapTitle.Size = UDim2.new(1, -16, 0, 20)
miniMapTitle.BackgroundTransparency = 1
miniMapTitle.Font = Enum.Font.GothamBold
miniMapTitle.Text = "ROLES · MAPA"
miniMapTitle.TextColor3 = Color3.fromRGB(203, 222, 216)
miniMapTitle.TextSize = 11
miniMapTitle.TextXAlignment = Enum.TextXAlignment.Left
miniMapTitle.ZIndex = 4
miniMapTitle.Parent = miniMap
local mapCanvas = Instance.new("Frame")
mapCanvas.Name = "MapCanvas"
mapCanvas.Position = UDim2.fromOffset(8, 26)
mapCanvas.Size = UDim2.fromOffset(140, 140)
mapCanvas.BackgroundColor3 = Color3.fromRGB(36, 54, 60)
mapCanvas.BorderSizePixel = 0
mapCanvas.ClipsDescendants = true
mapCanvas.Active = true
mapCanvas.ZIndex = 4
mapCanvas.Parent = miniMap
local mapCanvasCorner = Instance.new("UICorner")
mapCanvasCorner.CornerRadius = UDim.new(0, 8)
mapCanvasCorner.Parent = mapCanvas

mapCanvas.InputEnded:Connect(function(input)
	if not viewCityMode or (input.UserInputType ~= Enum.UserInputType.Touch
		and input.UserInputType ~= Enum.UserInputType.MouseButton1) then
		return
	end
	local point = Vector2.new(input.Position.X, input.Position.Y) - mapCanvas.AbsolutePosition
	local size = mapCanvas.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 or point.X < 0 or point.X > size.X or point.Y < 0 or point.Y > size.Y then
		return
	end
	local half = Config.MapHalfSize
	local x = (point.X / size.X * 2 - 1) * half
	local z = (1 - point.Y / size.Y * 2) * half
	updateCamera(Vector3.new(x, 0, z))
end)

local mapRoleColors = {
	Police = Color3.fromRGB(94, 159, 255),
	Paramedic = Color3.fromRGB(245, 244, 223),
	Megaphone = Color3.fromRGB(245, 151, 69),
	Worker = Color3.fromRGB(209, 176, 255),
}
local mapRoleMarkers = {}
local founderMarkers = {}
local mapRoleIcons = { Police = "P", Paramedic = "+", Megaphone = "V", Worker = "T" }
for role, color in pairs(mapRoleColors) do
	local marker = Instance.new("TextLabel")
	marker.Name = "AgentMarker_" .. role
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Size = UDim2.fromOffset(16, 16)
	marker.BackgroundColor3 = color
	marker.BorderSizePixel = 0
	marker.Font = Enum.Font.GothamBold
	marker.Text = mapRoleIcons[role]
	marker.TextColor3 = Color3.fromRGB(14, 25, 31)
	marker.TextSize = 9
	marker.ZIndex = 6
	marker.Parent = mapCanvas
	local markerCorner = Instance.new("UICorner")
	markerCorner.CornerRadius = UDim.new(1, 0)
	markerCorner.Parent = marker
	mapRoleMarkers[role] = marker
	local founderStroke = Instance.new("UIStroke")
	founderStroke.Name = "FounderEmblem"
	founderStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	founderStroke.Color = Color3.fromRGB(255, 216, 125)
	founderStroke.Thickness = 2.5
	founderStroke.Enabled = false
	founderStroke.Parent = marker
	founderMarkers[role] = founderStroke
end
local mapExtractionMarker = Instance.new("TextLabel")
mapExtractionMarker.Name = "ExtractionMarker"
mapExtractionMarker.AnchorPoint = Vector2.new(0.5, 0.5)
mapExtractionMarker.Size = UDim2.fromOffset(18, 18)
mapExtractionMarker.Text = "E"
mapExtractionMarker.Font = Enum.Font.GothamBold
mapExtractionMarker.TextColor3 = Color3.fromRGB(14, 35, 28)
mapExtractionMarker.TextSize = 11
mapExtractionMarker.BackgroundColor3 = Color3.fromRGB(99, 255, 182)
mapExtractionMarker.BorderSizePixel = 0
mapExtractionMarker.ZIndex = 5
mapExtractionMarker.Parent = mapCanvas
local extractionMarkerCorner = Instance.new("UICorner")
extractionMarkerCorner.CornerRadius = UDim.new(0, 4)
extractionMarkerCorner.Parent = mapExtractionMarker
local mapZombieMarkers = {}
for index = 1, 16 do
	local marker = Instance.new("Frame")
	marker.Name = "InfectedMarker_" .. tostring(index)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Size = UDim2.fromOffset(6, 6)
	marker.BackgroundColor3 = Color3.fromRGB(255, 102, 113)
	marker.BorderSizePixel = 0
	marker.Visible = false
	marker.ZIndex = 5
	marker.Parent = mapCanvas
	local markerCorner = Instance.new("UICorner")
	markerCorner.CornerRadius = UDim.new(1, 0)
	markerCorner.Parent = marker
	mapZombieMarkers[index] = marker
end

local tutorialShade = Instance.new("Frame")
tutorialShade.Name = "TutorialShade"
tutorialShade.Size = UDim2.fromScale(1, 1)
tutorialShade.BackgroundColor3 = Color3.fromRGB(5, 10, 14)
tutorialShade.BackgroundTransparency = 0.32
tutorialShade.BorderSizePixel = 0
tutorialShade.Visible = true
tutorialShade.ZIndex = 20
tutorialShade.Parent = screen

local tutorialCard = Instance.new("Frame")
tutorialCard.Name = "TutorialCard"
tutorialCard.AnchorPoint = Vector2.new(0.5, 0.5)
tutorialCard.Position = UDim2.fromScale(0.5, 0.5)
tutorialCard.Size = UDim2.fromOffset(500, 390)
tutorialCard.BackgroundColor3 = Color3.fromRGB(19, 31, 38)
tutorialCard.BorderSizePixel = 0
tutorialCard.ZIndex = 21
tutorialCard.Parent = tutorialShade
local tutorialCorner = Instance.new("UICorner")
tutorialCorner.CornerRadius = UDim.new(0, 18)
tutorialCorner.Parent = tutorialCard
local tutorialStroke = Instance.new("UIStroke")
tutorialStroke.Color = Color3.fromRGB(111, 197, 165)
tutorialStroke.Transparency = 0.18
tutorialStroke.Thickness = 2
tutorialStroke.Parent = tutorialCard

local tutorialTitle = Instance.new("TextLabel")
tutorialTitle.Name = "TutorialTitle"
tutorialTitle.Position = UDim2.fromOffset(24, 18)
tutorialTitle.Size = UDim2.new(1, -48, 0, 38)
tutorialTitle.BackgroundTransparency = 1
tutorialTitle.Font = Enum.Font.GothamBold
tutorialTitle.Text = "CONTROLA EL BROTE"
tutorialTitle.TextColor3 = Color3.fromRGB(140, 231, 187)
tutorialTitle.TextSize = 24
tutorialTitle.TextXAlignment = Enum.TextXAlignment.Left
tutorialTitle.ZIndex = 22
tutorialTitle.Parent = tutorialCard

local tutorialCopy = Instance.new("TextLabel")
tutorialCopy.Name = "TutorialInstructions"
tutorialCopy.Position = UDim2.fromOffset(24, 68)
tutorialCopy.Size = UDim2.new(1, -48, 1, -140)
tutorialCopy.BackgroundTransparency = 1
tutorialCopy.Font = Enum.Font.Gotham
tutorialCopy.Text = ""
tutorialCopy.TextColor3 = Color3.fromRGB(232, 239, 235)
tutorialCopy.TextSize = 17
tutorialCopy.TextWrapped = true
tutorialCopy.TextXAlignment = Enum.TextXAlignment.Left
tutorialCopy.TextYAlignment = Enum.TextYAlignment.Top
tutorialCopy.ZIndex = 22
tutorialCopy.Parent = tutorialCard

local tutorialBack = makeButton("TutorialBack", "SALTAR GUÍA", UDim2.new(0.48, -4, 0, 46), UDim2.new(0, 24, 1, -62), Color3.fromRGB(56, 72, 79))
tutorialBack.Parent = tutorialCard
tutorialBack.ZIndex = 22
local tutorialClose = makeButton("TutorialClose", "SIGUIENTE · 1/4", UDim2.new(0.48, -4, 0, 46), UDim2.new(0.52, -20, 1, -62), Color3.fromRGB(49, 112, 92))
tutorialClose.Parent = tutorialCard
tutorialClose.ZIndex = 22

local shopShade = Instance.new("Frame")
shopShade.Name = "CosmeticShopShade"
shopShade.Size = UDim2.fromScale(1, 1)
shopShade.BackgroundColor3 = Color3.fromRGB(5, 10, 14)
shopShade.BackgroundTransparency = 0.3
shopShade.BorderSizePixel = 0
shopShade.Visible = false
shopShade.ZIndex = 30
shopShade.Parent = screen

local shopCard = Instance.new("Frame")
shopCard.Name = "CosmeticShopCard"
shopCard.AnchorPoint = Vector2.new(0.5, 0.5)
shopCard.Position = UDim2.fromScale(0.5, 0.5)
shopCard.Size = UDim2.fromOffset(440, 360)
shopCard.BackgroundColor3 = Color3.fromRGB(19, 31, 38)
shopCard.BorderSizePixel = 0
shopCard.ZIndex = 31
shopCard.Parent = shopShade
local shopCardCorner = Instance.new("UICorner")
shopCardCorner.CornerRadius = UDim.new(0, 18)
shopCardCorner.Parent = shopCard
local shopCardStroke = Instance.new("UIStroke")
shopCardStroke.Color = Color3.fromRGB(111, 197, 165)
shopCardStroke.Transparency = 0.18
shopCardStroke.Thickness = 2
shopCardStroke.Parent = shopCard

local shopTitle = makeLabel("CosmeticShopTitle", "TIENDA DE ASPECTOS", UDim2.new(1, -40, 0, 38), UDim2.fromOffset(20, 16), 21)
shopTitle.BackgroundTransparency = 1
shopTitle.TextColor3 = Color3.fromRGB(140, 231, 187)
shopTitle.TextXAlignment = Enum.TextXAlignment.Left
shopTitle.ZIndex = 32
shopTitle.Parent = shopCard
local shopBalance = makeLabel("CosmeticShopBalance", "Tus fichas: 0", UDim2.new(1, -40, 0, 30), UDim2.fromOffset(20, 58), 14)
shopBalance.BackgroundTransparency = 1
shopBalance.TextXAlignment = Enum.TextXAlignment.Left
shopBalance.ZIndex = 32
shopBalance.Parent = shopCard

local circuitButton = makeButton("CosmeticCircuit", "CIRCUITO · 40 FICHAS", UDim2.new(1, -40, 0, 46), UDim2.fromOffset(20, 100), Color3.fromRGB(48, 104, 114))
circuitButton.Parent = shopCard
circuitButton.ZIndex = 32
local neonButton = makeButton("CosmeticNeon", "NEÓN · 80 FICHAS", UDim2.new(1, -40, 0, 46), UDim2.fromOffset(20, 154), Color3.fromRGB(92, 69, 124))
neonButton.Parent = shopCard
neonButton.ZIndex = 32
local premiumButton = makeButton("CosmeticPremium", "PASE FUNDADOR", UDim2.new(0.61, -24, 0, 44), UDim2.fromOffset(20, 208), Color3.fromRGB(111, 84, 59))
premiumButton.Parent = shopCard
premiumButton.ZIndex = 32
local previewButton = makeButton("PreviewFounder", "VER BRILLO", UDim2.new(0.39, -24, 0, 44), UDim2.new(0.61, 4, 0, 208), Color3.fromRGB(66, 91, 96))
previewButton.Parent = shopCard
previewButton.ZIndex = 32
local founderDescription = "Fundador: brillo personal y marco dorado del rol visible en el mapa táctico."
local shopMessage = makeLabel("CosmeticShopMessage", founderDescription, UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 258), 13)
shopMessage.BackgroundTransparency = 1
shopMessage.TextXAlignment = Enum.TextXAlignment.Left
shopMessage.ZIndex = 32
shopMessage.Parent = shopCard
local shopClose = makeButton("CosmeticShopClose", "CERRAR", UDim2.new(1, -40, 0, 42), UDim2.fromOffset(20, 310), Color3.fromRGB(56, 72, 79))
shopClose.Parent = shopCard
shopClose.ZIndex = 32
shopClose.Activated:Connect(function()
	shopShade.Visible = false
end)

local updateTutorialPage
local tutorialPageIndex = 1
local function closeTutorial()
	tutorialShade.Visible = false
end
helpButton.Activated:Connect(function()
	if updateTutorialPage then
		updateTutorialPage()
	end
	tutorialShade.Visible = true
end)

local function updateShopButtonLabel()
	local compact = camera.ViewportSize.X < camera.ViewportSize.Y
	if Config.PaintPassId <= 0 then
		shopButton.Text = if compact then "TIENDA COSMÉTICA" else "TIENDA DE ASPECTOS"
	elseif player:GetAttribute("PaintPassOwned") then
		shopButton.Text = if compact then "PASE ADQUIRIDO" else "PASE FUNDADOR  ·  ADQUIRIDO"
	else
		shopButton.Text = if compact then "PASE COSMÉTICO" else "PASE FUNDADOR  ·  COSMÉTICO"
	end
end

local function updateResponsiveLayout()
	local viewport = camera.ViewportSize
	if viewport.X < 100 or viewport.Y < 100 then
		return
	end
	local shortSide = math.min(viewport.X, viewport.Y)
	screenScale.Scale = math.clamp(shortSide / 640, 0.72, 1)
	local compact = screenScale.Scale < 1
	local portrait = viewport.X < viewport.Y
	local fontScale = 1 / screenScale.Scale
	title.TextSize = math.round(18 * fontScale)
	title.Size = if compact and not portrait then UDim2.new(0.64, -32, 0, 46) else UDim2.fromOffset(380, 46)
	stats.Size = if compact and not portrait then UDim2.new(0.41, -24, 0, 132) else UDim2.fromOffset(380, 132)
	stats.TextSize = math.round((if compact and not portrait then 14 else 16) * fontScale)
	shopButton.TextSize = math.round(13 * fontScale)
	helpButton.TextSize = math.round(13 * fontScale)
	inviteButton.TextSize = math.round(13 * fontScale)
	readyButton.TextSize = math.round(13 * fontScale)
	progressLabel.TextSize = math.round(12 * fontScale)
	tutorialTitle.TextSize = math.round(24 * fontScale)
	tutorialCopy.TextSize = math.round(17 * fontScale)
	tutorialCard.Size = UDim2.fromOffset(
		math.min(500, viewport.X / screenScale.Scale - 32),
		math.min(390, viewport.Y / screenScale.Scale - 32)
	)
	-- Keep the last button inside the card on short landscape displays.
	local shopHeight = math.min(360, viewport.Y / screenScale.Scale - 48)
	local shopSpacing = shopHeight / 360
	shopCard.Size = UDim2.fromOffset(
		math.min(440, viewport.X / screenScale.Scale - 32),
		shopHeight
	)
	shopTitle.Position = UDim2.fromOffset(20, 16 * shopSpacing)
	shopTitle.Size = UDim2.new(1, -40, 0, 38 * shopSpacing)
	shopBalance.Position = UDim2.fromOffset(20, 58 * shopSpacing)
	shopBalance.Size = UDim2.new(1, -40, 0, 30 * shopSpacing)
	circuitButton.Position = UDim2.fromOffset(20, 100 * shopSpacing)
	circuitButton.Size = UDim2.new(1, -40, 0, 46 * shopSpacing)
	neonButton.Position = UDim2.fromOffset(20, 154 * shopSpacing)
	neonButton.Size = UDim2.new(1, -40, 0, 46 * shopSpacing)
	premiumButton.Position = UDim2.fromOffset(20, 208 * shopSpacing)
	premiumButton.Size = UDim2.new(0.61, -24, 0, 44 * shopSpacing)
	previewButton.Position = UDim2.new(0.61, 4, 0, 208 * shopSpacing)
	previewButton.Size = UDim2.new(0.39, -24, 0, 44 * shopSpacing)
	shopMessage.Position = UDim2.fromOffset(20, 258 * shopSpacing)
	shopMessage.Size = UDim2.new(1, -40, 0, 44 * shopSpacing)
	shopClose.Position = UDim2.fromOffset(20, 310 * shopSpacing)
	shopClose.Size = UDim2.new(1, -40, 0, 42 * shopSpacing)
	shopTitle.TextSize = math.round(21 * fontScale)
	shopBalance.TextSize = math.round(14 * fontScale)
	shopMessage.TextSize = math.round(13 * fontScale)
	miniMapTitle.TextSize = math.round(11 * fontScale)
	for _, button in ipairs({ circuitButton, neonButton, premiumButton, previewButton, shopClose }) do
		button.TextSize = math.round(13 * fontScale)
	end
	if compact then
		shopButton.Size = UDim2.fromOffset(280, 48)
		abilityButton.TextSize = math.round(14 * fontScale)
		helpButton.Size = UDim2.fromOffset(280, 48)
		helpButton.Position = UDim2.new(1, -300, 0, 74)
	else
		shopButton.Size = UDim2.fromOffset(280, 48)
		abilityButton.TextSize = 14
		helpButton.Size = UDim2.fromOffset(200, 42)
		helpButton.Position = UDim2.new(1, -220, 0, 74)
	end
	if portrait then
		-- Two columns leave the minimap clear of the briefing controls and progress.
		title.Text = "PANDEMIA · ÚLTIMO CONVOY"
		shopButton.Position = UDim2.fromOffset(20, 218)
		shopButton.Size = UDim2.new(0.5, -26, 0, 48)
		helpButton.Position = UDim2.new(0.5, 6, 0, 218)
		helpButton.Size = UDim2.new(0.5, -26, 0, 48)
		inviteButton.Position = UDim2.fromOffset(20, 282)
		inviteButton.Size = UDim2.new(1, -170, 0, 42)
		difficultyButton.Position = UDim2.fromOffset(20, 332)
		difficultyButton.Size = UDim2.new(1, -170, 0, 40)
		cityViewButton.Position = UDim2.fromOffset(20, 380)
		cityViewButton.Size = UDim2.new(1, -170, 0, 40)
		readyButton.Size = UDim2.new(0.44, -24, 0, 42)
		readyButton.Position = UDim2.new(0.56, 12, 1, -132)
		miniMap.Size = UDim2.fromOffset(128, 146)
		miniMap.Position = UDim2.new(1, -148, 0, 282)
		mapCanvas.Position = UDim2.fromOffset(8, 26)
		mapCanvas.Size = UDim2.fromOffset(112, 112)
		progressLabel.Size = UDim2.new(1, -40, 0, 88)
		progressLabel.Position = UDim2.fromOffset(20, 436)
		selection.Size = UDim2.new(0.56, -12, 0, 82)
		selection.Position = UDim2.new(0, 12, 1, -112)
		selection.TextSize = math.round(13 * fontScale)
		abilityButton.Size = UDim2.new(0.44, -24, 0, if compact then 68 else 48)
		abilityButton.Position = UDim2.new(0.56, 12, 1, if compact then -82 else -72)
	elseif compact then
		local mapSize = math.min(128, viewport.X / screenScale.Scale * 0.24 - 20)
		title.Text = "PANDEMIA · ÚLTIMO CONVOY"
		shopButton.Size = UDim2.new(0.35, -24, 0, 48)
		shopButton.Position = UDim2.new(0.65, 4, 0, 20)
		helpButton.Size = shopButton.Size
		helpButton.Position = UDim2.new(0.65, 4, 0, 74)
		inviteButton.Position = UDim2.fromOffset(20, 218)
		inviteButton.Size = UDim2.new(0.34, -24, 0, 42)
		difficultyButton.Position = UDim2.fromOffset(20, 266)
		difficultyButton.Size = UDim2.new(0.34, -24, 0, 40)
		cityViewButton.Position = UDim2.fromOffset(20, 312)
		cityViewButton.Size = difficultyButton.Size
		readyButton.Size = UDim2.new(0.35, -24, 0, 42)
		readyButton.Position = UDim2.new(0.65, 4, 1, -132)
		miniMap.Size = UDim2.fromOffset(mapSize, mapSize + 18)
		miniMap.Position = UDim2.new(0.41, 4, 0, 78)
		mapCanvas.Position = UDim2.fromOffset(8, 26)
		mapCanvas.Size = UDim2.fromOffset(mapSize - 16, mapSize - 16)
		progressLabel.Size = UDim2.new(0.35, -24, 0, 88)
		progressLabel.Position = UDim2.new(0.65, 4, 0, 128)
		selection.Size = UDim2.new(0.31, -16, 0, 82)
		selection.Position = UDim2.new(0.34, 8, 1, -110)
		selection.TextSize = math.round(13 * fontScale)
		abilityButton.Size = UDim2.new(0.35, -24, 0, 68)
		abilityButton.Position = UDim2.new(0.65, 4, 1, -82)
	else
		title.Text = "PANDEMIA   /   ÚLTIMO CONVOY"
		shopButton.Position = UDim2.new(1, -300, 0, 20)
		helpButton.Position = UDim2.new(1, -220, 0, 74)
		inviteButton.Position = UDim2.fromOffset(20, 218)
		inviteButton.Size = UDim2.fromOffset(250, 42)
		difficultyButton.Position = UDim2.fromOffset(20, 266)
		difficultyButton.Size = UDim2.fromOffset(250, 40)
		cityViewButton.Position = UDim2.fromOffset(20, 312)
		cityViewButton.Size = UDim2.fromOffset(250, 40)
		readyButton.Size = UDim2.fromOffset(210, 42)
		readyButton.Position = UDim2.new(1, -225, 1, -132)
		miniMap.Size = UDim2.fromOffset(156, 174)
		miniMap.Position = UDim2.new(1, -168, 0, 202)
		mapCanvas.Position = UDim2.fromOffset(8, 26)
		mapCanvas.Size = UDim2.fromOffset(140, 140)
		progressLabel.Size = UDim2.fromOffset(280, 76)
		progressLabel.Position = UDim2.new(1, -300, 0, 126)
		selection.Size = UDim2.fromOffset(430, 82)
		selection.Position = UDim2.new(0.5, -215, 1, -110)
		selection.TextSize = math.round(15 * fontScale)
		abilityButton.Size = UDim2.fromOffset(205, 48)
		abilityButton.Position = UDim2.new(1, -225, 1, -72)
	end
	updateShopButtonLabel()
end
updateResponsiveLayout()

local assignedRole = player:GetAttribute("AgentRole")
local inPractice = false
local selectedAgent = nil
local refreshCosmeticHighlight
local roleNames = {
	Police = "POLICÍA",
	Paramedic = "PARAMÉDICO",
	Megaphone = "MEGÁFONO",
	Worker = "TRABAJADOR",
}
local roleOptions = { "Police", "Paramedic", "Megaphone", "Worker" }
local menuMode = nil
local choiceShade = Instance.new("Frame")
choiceShade.Name = "ChoiceShade"
choiceShade.Size = UDim2.fromScale(1, 1)
choiceShade.BackgroundColor3 = Color3.fromRGB(5, 10, 14)
choiceShade.BackgroundTransparency = 0.25
choiceShade.Visible = false
choiceShade.ZIndex = 40
choiceShade.Parent = screen
local choiceCard = Instance.new("Frame")
choiceCard.Size = UDim2.new(0.92, 0, 0, 294)
choiceCard.AnchorPoint = Vector2.new(0.5, 0.5)
choiceCard.Position = UDim2.fromScale(0.5, 0.5)
choiceCard.BackgroundColor3 = Color3.fromRGB(19, 31, 38)
choiceCard.ZIndex = 41
choiceCard.Parent = choiceShade
local cardConstraint = Instance.new("UISizeConstraint")
cardConstraint.MaxSize = Vector2.new(400, 294)
cardConstraint.Parent = choiceCard
Instance.new("UICorner", choiceCard).CornerRadius = UDim.new(0, 18)
local choiceTitle = makeLabel("ChoiceTitle", "", UDim2.new(1, -28, 0, 36), UDim2.fromOffset(14, 10), 17)
choiceTitle.BackgroundTransparency = 1
choiceTitle.ZIndex = 42
choiceTitle.Parent = choiceCard
local choices = {}
local availableColor = Color3.fromRGB(48, 104, 95)
local occupiedColor = Color3.fromRGB(48, 63, 69)
for index = 1, #roleOptions do
	local button = makeButton("Choice" .. index, "", UDim2.new(1, -28, 0, 38), UDim2.fromOffset(14, 49 + 45 * (index - 1)), availableColor)
	button.ZIndex = 42
	button.Parent = choiceCard
	choices[index] = button
end
local closeChoiceButton = makeButton("CloseChoice", "CERRAR", UDim2.new(1, -28, 0, 38), UDim2.new(0, 14, 1, -50), occupiedColor)
closeChoiceButton.ZIndex = 42
closeChoiceButton.Parent = choiceCard

local function closeChoices()
	menuMode = nil
	choiceShade.Visible = false
end
closeChoiceButton.Activated:Connect(closeChoices)

local function updateChoices()
	if not menuMode then
		return
	end
	local occupants = {}
	for _, teammate in ipairs(Players:GetPlayers()) do
		local role = teammate:GetAttribute("AgentRole")
		if typeof(role) == "string" then
			occupants[role] = teammate
		end
	end
	for index, button in ipairs(choices) do
		local difficulty = Config.DifficultyModes[index]
		if menuMode == "Difficulty" then
			button.Visible = difficulty ~= nil
			button.Active = difficulty ~= nil
			button.AutoButtonColor = button.Active
			button.BackgroundColor3 = availableColor
			if difficulty then
				local selected = player:GetAttribute("DifficultyVote") == difficulty.id
				button.Text = difficulty.name .. (if selected then " · TU VOTO" else "")
			end
		else
			local role = roleOptions[index]
			local occupant = occupants[role]
			button.Visible = true
			button.Active = occupant == nil
			button.AutoButtonColor = button.Active
			button.BackgroundColor3 = if occupant then occupiedColor else availableColor
			button.Text = roleNames[role] .. (if occupant == player then " · TU ROL" elseif occupant then " · OCUPADO" else " · LIBRE")
		end
	end
end

local function openChoices(mode)
	menuMode = mode
	choiceTitle.Text = if mode == "Difficulty" then "ELIGE TU VOTO" else "ELIGE UN ROL LIBRE"
	updateChoices()
	choiceShade.Visible = true
end

for index, button in ipairs(choices) do
	button.Activated:Connect(function()
		if not button.Active then
			return
		end
		if menuMode == "Difficulty" then
			local difficulty = Config.DifficultyModes[index]
			if difficulty then
				difficultyRemote:FireServer(difficulty.id)
				closeChoices()
			end
		elseif menuMode == "Roles" then
			chooseRoleRemote:FireServer(roleOptions[index])
		end
	end)
end
difficultyButton.Activated:Connect(function()
	openChoices("Difficulty")
end)
miniMapTitle.Activated:Connect(function()
	openChoices("Roles")
end)
cityViewButton.Activated:Connect(function()
	if not inPractice then
		openChoices("Roles")
		return
	end
	viewCityMode = not viewCityMode
	cityViewButton.Text = if viewCityMode then "VOLVER AL LOBBY" else "VER CIUDAD"
	updateCamera(if viewCityMode then Vector3.zero else lobbyFocus)
end)
local abilityText = {
	Police = "Q  ·  ELIMINA ZOMBI",
	Paramedic = "Q  ·  CURA INFECTADO",
	Megaphone = "Q  ·  GUÍA CIVILES",
	Worker = "Q  ·  BARRICADA",
}
local roleGuides = {
	Police = "Protege al equipo eliminando zombis cercanos.",
	Paramedic = "Cura a un civil infectado antes de que empeore.",
	Megaphone = "Guía a civiles sanos hacia tu agente.",
	Worker = "Construye una barricada temporal cerca de tu agente.",
}
local rescueTarget = nil
local departureRound = nil
local lastDepartureVote = nil
local roundDurationLabel = ("%02d:%02d"):format(math.floor(Config.RoundSeconds / 60), Config.RoundSeconds % 60)
local currentAbilityLabel = "Q  ·  HABILIDAD"
local abilityCooldownActive = false
local abilityCooldownGeneration = 0

updateTutorialPage = function()
	local roleName = roleNames[assignedRole] or "tu equipo"
	local roleGuide = roleGuides[assignedRole] or "Coordina los cuatro agentes y mantén al equipo unido."
	local rescueAmount = if rescueTarget then "al menos " .. tostring(rescueTarget) .. " civiles" else "la cantidad de civiles indicada en el marcador"
	local pages = {
		{
			title = "01 · OBJETIVO",
			text = "TU ROL: " .. roleName .. "\n" .. roleGuide .. "\n\nEvacúa " .. rescueAmount .. " antes de que se agoten los " .. roundDurationLabel .. " de la ronda. Todos los jugadores comparten el convoy.",
		},
		{
			title = "02 · MOVERSE",
			text = "Toca una calle en el mapa para ordenar el movimiento de tu agente. En computadora, haz clic. Con mando, pulsa A para ordenar al centro.\n\nToca el minimapa para mirar otra zona. La E marca la evacuación. En práctica, VER CIUDAD abre el mapa.",
		},
		{
			title = "03 · HABILIDADES",
			text = "Activa la habilidad con el botón de pantalla, Q en computadora o X con mando. Cada rol aporta algo distinto:\n\n" .. roleGuide .. "",
		},
		{
			title = "04 · EXTRACCIÓN Y PROGRESO",
			text = "Cuando abra el convoy, los civiles correrán hacia la zona verde. Al alcanzar la cuota, vota para salir o espera y rescata a más. Si se acaba el tiempo, el convoy solo sale si cumpliste la cuota.\n\nCompleta rondas y misiones para ganar XP y fichas. Los aspectos son cosméticos. Pulsa EMPEZAR PARTIDA cuando el equipo esté listo.",
		},
	}
	local page = pages[tutorialPageIndex]
	tutorialTitle.Text = page.title
	tutorialCopy.Text = page.text
	tutorialBack.Text = if tutorialPageIndex > 1 then "ANTERIOR" else "SALTAR GUÍA"
	tutorialClose.Text = if tutorialPageIndex < #pages then ("SIGUIENTE · %d/4"):format(tutorialPageIndex) else "¡COMENZAR!"
end

tutorialBack.Activated:Connect(function()
	if tutorialPageIndex > 1 then
		tutorialPageIndex -= 1
		updateTutorialPage()
	else
		closeTutorial()
	end
end)
tutorialClose.Activated:Connect(function()
	if tutorialPageIndex < 4 then
		tutorialPageIndex += 1
		updateTutorialPage()
	else
		closeTutorial()
	end
end)

local function setSelected(agentId)
	selectedAgent = agentId
	if agentId then
		selection.Text = (roleNames[agentId] or agentId:upper()) .. " · TU EQUIPO\nToca una calle para moverlo. " .. (roleGuides[agentId] or "Usa la habilidad del rol.")
		currentAbilityLabel = abilityText[agentId] or "Q  ·  HABILIDAD"
		abilityButton.Text = currentAbilityLabel
	else
		selection.Text = "TU EQUIPO: " .. (roleNames[assignedRole] or tostring(assignedRole or "ESPERANDO")) .. "\nToca una calle para mover a tu agente."
		currentAbilityLabel = "Q  ·  HABILIDAD"
		abilityButton.Text = currentAbilityLabel
	end
	updateTutorialPage()
end

local function acceptRole(role)
	if role ~= assignedRole then
		abilityCooldownActive = false
		abilityCooldownGeneration += 1
		if menuMode == "Roles" then
			closeChoices()
		end
	end
	assignedRole = role
	if role == "Spectator" then
		setSelected(nil)
		selection.Text = "ESPECTADOR\nAbre ROLES para ocupar una vacante."
		updateTutorialPage()
		return
	end
	setSelected(role)
	if refreshCosmeticHighlight then
		task.defer(refreshCosmeticHighlight)
	end
end

updateTutorialPage()

roleRemote.OnClientEvent:Connect(acceptRole)
player:GetAttributeChangedSignal("AgentRole"):Connect(function()
	acceptRole(player:GetAttribute("AgentRole"))
end)
if typeof(assignedRole) == "string" then
	acceptRole(assignedRole)
end

local passId = Config.PaintPassId
local passPrice = nil
local loadingPassPrice = false
local previewingFounder = false
local previewGeneration = 0
local founderEnabled = true
local showingRoundEnd = false
local wasTraining = false
local lastRoundSummary = nil
local lastRoundState = nil
refreshCosmeticHighlight = function()
	local cameraParent = Workspace.CurrentCamera
	if not cameraParent then
		return
	end
	local oldHighlight = cameraParent:FindFirstChild("OwnedCosmeticHighlight")
	if oldHighlight then
		oldHighlight:Destroy()
	end
	local showFounder = previewingFounder or (founderEnabled and player:GetAttribute("PaintPassOwned") == true)
	local freeCosmetic = player:GetAttribute("FreeCosmetic")
	if (not showFounder and (freeCosmetic == nil or freeCosmetic == "BASE")) or typeof(assignedRole) ~= "string" then
		return
	end
	local world = Workspace:FindFirstChild("PandemiaWorld")
	local people = world and world:FindFirstChild("People")
	if not people then
		return
	end
	for _, object in ipairs(people:GetChildren()) do
		if object:GetAttribute("AgentId") == assignedRole then
			local highlight = Instance.new("Highlight")
			highlight.Name = "OwnedCosmeticHighlight"
			highlight.Adornee = object
			local color = if showFounder then Color3.fromRGB(255, 216, 125)
				elseif freeCosmetic == "AURORA" then Color3.fromRGB(125, 255, 220)
				elseif freeCosmetic == "NEON" then Color3.fromRGB(207, 139, 255)
				elseif freeCosmetic == "CIRCUITO" then Color3.fromRGB(124, 238, 255)
				else Color3.fromRGB(145, 206, 255)
			highlight.FillColor = color
			highlight.FillTransparency = 0.56
			highlight.OutlineColor = color:Lerp(Color3.new(1, 1, 1), 0.42)
			highlight.OutlineTransparency = 0
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.Parent = cameraParent
			return
		end
	end
end
task.defer(refreshCosmeticHighlight)
player:GetAttributeChangedSignal("PaintPassOwned"):Connect(refreshCosmeticHighlight)
player:GetAttributeChangedSignal("FreeCosmetic"):Connect(refreshCosmeticHighlight)

local function updateCosmeticStore()
	local tokens = tonumber(player:GetAttribute("Tokens")) or 0
	local equipped = player:GetAttribute("FreeCosmetic")
	local circuitOwned = player:GetAttribute("CosmeticCircuitoOwned") == true
	local neonOwned = player:GetAttribute("CosmeticNeonOwned") == true
	shopBalance.Text = "Tus fichas: " .. tostring(tokens) .. " · Aspecto equipado: " .. tostring(equipped or "BASE")
	circuitButton.Text = if circuitOwned then (if equipped == "CIRCUITO" then "CIRCUITO · EQUIPADO" else "CIRCUITO · EQUIPAR") else "CIRCUITO · 40 FICHAS"
	neonButton.Text = if neonOwned then (if equipped == "NEON" then "NEÓN · EQUIPADO" else "NEÓN · EQUIPAR") else "NEÓN · 80 FICHAS"
	local ownsPass = player:GetAttribute("PaintPassOwned")
	local canBuy = passId > 0 and ownsPass == false and passPrice ~= nil and not loadingPassPrice
	if ownsPass then
		premiumButton.Text = if founderEnabled then "FUNDADOR · DESEQUIPAR" else "FUNDADOR · EQUIPAR"
	elseif canBuy then
		premiumButton.Text = "FUNDADOR · " .. tostring(passPrice) .. " ROBUX"
	elseif loadingPassPrice then
		premiumButton.Text = "FUNDADOR · CONSULTANDO"
	else
		premiumButton.Text = "FUNDADOR · NO DISPONIBLE"
	end
	premiumButton.Active = ownsPass == true or canBuy
	premiumButton.AutoButtonColor = premiumButton.Active
end

shopButton.Activated:Connect(function()
	shopShade.Visible = true
	shopMessage.Text = founderDescription
	if passId > 0 and not loadingPassPrice and player:GetAttribute("PaintPassOwned") ~= true then
		passPrice = nil
		loadingPassPrice = true
		task.spawn(function()
			local success, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, passId, Enum.InfoType.GamePass)
			if success and typeof(info) == "table" and info.IsForSale == true and typeof(info.PriceInRobux) == "number" and info.PriceInRobux > 0 then
				passPrice = info.PriceInRobux
			end
			loadingPassPrice = false
			updateCosmeticStore()
		end)
	end
	updateCosmeticStore()
end)

previewButton.Activated:Connect(function()
	if typeof(assignedRole) ~= "string" or assignedRole == "Spectator" then
		shopMessage.Text = "Entra al equipo para ver el brillo en tu agente."
		return
	end
	previewGeneration += 1
	local generation = previewGeneration
	previewingFounder = true
	shopShade.Visible = false
	refreshCosmeticHighlight()
	task.delay(8, function()
		if generation == previewGeneration then
			previewingFounder = false
			refreshCosmeticHighlight()
		end
	end)
end)

local function requestCosmetic(cosmeticId, owned, cost)
	if owned or (tonumber(player:GetAttribute("Tokens")) or 0) >= cost then
		buyCosmeticRemote:FireServer(cosmeticId)
	else
		shopMessage.Text = "Te faltan " .. tostring(cost - (tonumber(player:GetAttribute("Tokens")) or 0)) .. " fichas. Completa rondas y misiones diarias."
	end
end

circuitButton.Activated:Connect(function()
	requestCosmetic("Circuito", player:GetAttribute("CosmeticCircuitoOwned") == true, 40)
end)
neonButton.Activated:Connect(function()
	requestCosmetic("Neon", player:GetAttribute("CosmeticNeonOwned") == true, 80)
end)
premiumButton.Activated:Connect(function()
	local ownsPass = player:GetAttribute("PaintPassOwned")
	if ownsPass == true then
		founderEnabled = not founderEnabled
		refreshCosmeticHighlight()
		updateCosmeticStore()
	elseif passId > 0 and ownsPass == false and passPrice and not loadingPassPrice then
		local success = pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, passId)
		if not success then
			shopMessage.Text = "Roblox no pudo abrir la compra. Vuelve a abrir la tienda para consultar el precio."
		end
	end
end)

cosmeticStatusRemote.OnClientEvent:Connect(function(success, cosmeticId)
	if success then
		shopMessage.Text = tostring(cosmeticId) .. " comprado/equipado. El efecto es visual y personal."
	else
		shopMessage.Text = "No se pudo comprar: revisa tus fichas o vuelve a intentarlo."
	end
	updateCosmeticStore()
end)

for _, attributeName in ipairs({ "Tokens", "FreeCosmetic", "CosmeticCircuitoOwned", "CosmeticNeonOwned", "PaintPassOwned" }) do
	player:GetAttributeChangedSignal(attributeName):Connect(updateCosmeticStore)
end
player:GetAttributeChangedSignal("PaintPassOwned"):Connect(function()
	updateShopButtonLabel()
end)
updateCosmeticStore()

if passId <= 0 then
	shopButton.Active = true
	shopButton.AutoButtonColor = true
end

inviteButton.Activated:Connect(function()
	task.spawn(function()
		local success, canInvite = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if success and canInvite then
			local promptSuccess = pcall(function()
				SocialService:PromptGameInvite(player)
			end)
			selection.Text = if promptSuccess then "INVITACIÓN\nElige qué amistades quieres invitar." else "INVITACIÓN\nRoblox no pudo abrir el panel ahora."
		else
			selection.Text = "INVITACIÓN NO DISPONIBLE\nLa plataforma no permite enviar invitaciones en esta sesión."
		end
	end)
end)

local function useAbility()
	if selectedAgent and selectedAgent == assignedRole and not abilityCooldownActive then
		abilityRemote:FireServer(selectedAgent)
		abilityCooldownActive = true
		abilityCooldownGeneration += 1
		local generation = abilityCooldownGeneration
		local endsAt = os.clock() + Config.AbilityCooldownSeconds
		task.spawn(function()
			while generation == abilityCooldownGeneration and os.clock() < endsAt do
				abilityButton.Text = currentAbilityLabel .. "  ·  " .. tostring(math.ceil(endsAt - os.clock())) .. "s"
				task.wait(0.2)
			end
			if generation == abilityCooldownGeneration then
				abilityButton.Text = currentAbilityLabel
				abilityCooldownActive = false
			end
		end)
	end
end
abilityButton.Activated:Connect(useAbility)
readyButton.Activated:Connect(function()
	if departureRound then
		lastDepartureVote = departureRound
		readyButton.Active = false
		readyButton.Text = "VOTO ENVIADO"
		departureRemote:FireServer(departureRound)
		return
	end
	if not readyButton.Visible or isReadyForRound then
		return
	end
	isReadyForRound = true
	readyButton.Text = "LISTO ✓"
	readyRemote:FireServer()
end)
abilityStatusRemote.OnClientEvent:Connect(function(role, remaining, message)
	if role ~= assignedRole or typeof(remaining) ~= "number" then
		return
	end
	if remaining <= 0 and typeof(message) == "string" then
		abilityCooldownGeneration += 1
		abilityCooldownActive = false
		abilityButton.Text = currentAbilityLabel
		selection.Text = message
		return
	end
	abilityCooldownActive = true
	abilityCooldownGeneration += 1
	local generation = abilityCooldownGeneration
	local endsAt = os.clock() + math.max(0, remaining)
	task.spawn(function()
		while generation == abilityCooldownGeneration and os.clock() < endsAt do
			abilityButton.Text = currentAbilityLabel .. "  ·  " .. tostring(math.ceil(endsAt - os.clock())) .. "s"
			task.wait(0.2)
		end
		if generation == abilityCooldownGeneration then
			abilityButton.Text = currentAbilityLabel
			abilityCooldownActive = false
		end
	end)
end)

local function screenToMapPoint(screenPosition)
	local ray = camera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	if math.abs(ray.Direction.Y) < 0.001 then
		return nil
	end
	local distance = -ray.Origin.Y / ray.Direction.Y
	if distance < 0 then
		return nil
	end
	local point = ray.Origin + ray.Direction * distance
	if math.abs(point.X) > Config.MapHalfSize or math.abs(point.Z) > Config.MapHalfSize then
		return nil
	end
	return point
end

local function clickedOnUi(position)
	return #playerGui:GetGuiObjectsAtPosition(position.X, position.Y) > 0
end

local function handleWorldClick(position)
	if not viewCityMode then
		return
	end
	if clickedOnUi(position) then
		return
	end
	local point = screenToMapPoint(position)
	if not point then
		selection.Text = "TOCA UNA CALLE DENTRO DE LA CIUDAD"
		return
	end
	local peopleFolder = Workspace:FindFirstChild("PandemiaWorld") and Workspace.PandemiaWorld:FindFirstChild("People")
	if peopleFolder then
		local closestAgent = nil
		local closestDistance = 11 * 11
		for _, part in ipairs(peopleFolder:GetChildren()) do
			local agentId = part:GetAttribute("AgentId")
			if typeof(agentId) == "string" then
				local dx = part.Position.X - point.X
				local dz = part.Position.Z - point.Z
				local distance = dx * dx + dz * dz
				if distance < closestDistance then
					closestAgent = agentId
					closestDistance = distance
				end
			end
		end
		if closestAgent then
			if closestAgent == assignedRole then
				setSelected(closestAgent)
			else
				selection.Text = "ABRE ROLES PARA VER LAS VACANTES"
			end
			return
		end
	end
	if selectedAgent and selectedAgent == assignedRole then
		orderRemote:FireServer(selectedAgent, point.X, point.Z)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Q then
		useAbility()
	elseif input.KeyCode == Enum.KeyCode.ButtonX then
		useAbility()
	elseif input.KeyCode == Enum.KeyCode.ButtonA then
		handleWorldClick(camera.ViewportSize / 2)
	elseif input.KeyCode == Enum.KeyCode.Escape then
		setSelected(nil)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		handleWorldClick(input.Position)
	end
end)

UserInputService.InputChanged:Connect(function(input, processed)
	if processed or input.UserInputType ~= Enum.UserInputType.MouseWheel then
		return
	end
	cameraHeight = math.clamp(cameraHeight - input.Position.Z * 24, 320, 900)
	updateCamera()
end)

local function formatTime(seconds)
	local rounded = math.floor(seconds)
	return ("%02d:%02d"):format(math.floor(rounded / 60), rounded % 60)
end

local function updateProgressHud()
	local xp = tonumber(player:GetAttribute("XP")) or 0
	local level = tonumber(player:GetAttribute("Level")) or 1
	local tokens = tonumber(player:GetAttribute("Tokens")) or 0
	local dailyRounds = tonumber(player:GetAttribute("DailyRounds")) or 0
	local dailyRescues = tonumber(player:GetAttribute("DailyRescues")) or 0
	local dailyAbilities = tonumber(player:GetAttribute("DailyAbilities")) or 0
	local weeklyWins = tonumber(player:GetAttribute("WeeklyWins")) or 0
	local achievementCount = tonumber(player:GetAttribute("AchievementCount")) or 0
	local seasonTier = tonumber(player:GetAttribute("SeasonTier")) or 0
	local seasonXp = tonumber(player:GetAttribute("SeasonXP")) or 0
	local seasonProgress = if seasonTier >= Config.SeasonTierCap then Config.SeasonTierXp else seasonXp % Config.SeasonTierXp
	local progressionLoaded = player:GetAttribute("ProgressionLoaded")
	local storageNote = if progressionLoaded == false then "\nDatos sin guardar en esta prueba" else ""
	if camera.ViewportSize.X < camera.ViewportSize.Y or screenScale.Scale < 1 then
		progressLabel.Text = ("NIVEL %d · %d XP · %d FICHAS\nDIARIAS  R:%d/1 · S:%d/1 · H:%d/3\nSEM %d/%d · LOGROS %d\nTEMPORADA %d/%d · %d/%d XP%s")
			:format(level, xp, tokens, math.min(dailyRounds, 1), math.min(dailyRescues, 1), math.min(dailyAbilities, 3), math.min(weeklyWins, Config.WeeklyWinTarget), Config.WeeklyWinTarget, achievementCount, seasonTier, Config.SeasonTierCap, seasonProgress, Config.SeasonTierXp, storageNote)
	else
		progressLabel.Text = ("NIVEL %d · %d XP · %d FICHAS\nDIARIAS  Ronda %d/1 · Extraer %d+ %d/1 · Habilidad %d/3\nSEMANAL %d/%d victorias · LOGROS %d\nTEMPORADA %d/%d · %d/%d XP%s")
			:format(level, xp, tokens, math.min(dailyRounds, 1), Config.DailyRescueTarget, math.min(dailyRescues, 1), math.min(dailyAbilities, 3), math.min(weeklyWins, Config.WeeklyWinTarget), Config.WeeklyWinTarget, achievementCount, seasonTier, Config.SeasonTierCap, seasonProgress, Config.SeasonTierXp, storageNote)
	end
end

for _, attributeName in ipairs({ "XP", "Level", "Tokens", "DailyRounds", "DailyRescues", "DailyAbilities", "WeeklyWins", "AchievementCount", "SeasonTier", "SeasonXP", "ProgressionLoaded" }) do
	player:GetAttributeChangedSignal(attributeName):Connect(updateProgressHud)
end
updateProgressHud()

local function refreshCameraLayout()
	updateCamera()
	updateResponsiveLayout()
	updateProgressHud()
end

local viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshCameraLayout)
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if not Workspace.CurrentCamera or Workspace.CurrentCamera == camera then
		return
	end
	viewportConnection:Disconnect()
	camera = Workspace.CurrentCamera
	viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshCameraLayout)
	refreshCameraLayout()
end)

local function positionOnMiniMap(x, z)
	local xScale = math.clamp(0.5 + x / (2 * Config.MapHalfSize), 0.04, 0.96)
	local yScale = math.clamp(0.5 - z / (2 * Config.MapHalfSize), 0.04, 0.96)
	return UDim2.fromScale(xScale, yScale)
end

local ownAgentLabel = Instance.new("BillboardGui")
ownAgentLabel.Name = "OwnAgentLabel"
ownAgentLabel.Size = UDim2.fromOffset(146, 24)
ownAgentLabel.StudsOffsetWorldSpace = Vector3.new(0, 11, 0)
ownAgentLabel.AlwaysOnTop = true
ownAgentLabel.Enabled = false
ownAgentLabel.ResetOnSpawn = false
ownAgentLabel.Parent = playerGui

local ownAgentText = Instance.new("TextLabel")
ownAgentText.Size = UDim2.fromScale(1, 1)
ownAgentText.BackgroundTransparency = 1
ownAgentText.TextColor3 = Color3.fromRGB(255, 237, 166)
ownAgentText.TextStrokeTransparency = 0.2
ownAgentText.Font = Enum.Font.GothamBold
ownAgentText.TextSize = 14
ownAgentText.Parent = ownAgentLabel

local orderMarker = Instance.new("Part")
orderMarker.Name = "LocalOrderMarker"
orderMarker.Shape = Enum.PartType.Cylinder
orderMarker.Size = Vector3.new(0.25, 9, 9)
orderMarker.Color = Color3.fromRGB(255, 223, 133)
orderMarker.Material = Enum.Material.Neon
orderMarker.Transparency = 0.25
orderMarker.Anchored = true
orderMarker.CanCollide = false
orderMarker.CanQuery = false
orderMarker.CanTouch = false
orderMarker.CastShadow = false

local orderMarkerUntil = 0
orderAcceptedRemote.OnClientEvent:Connect(function(x, z)
	if not viewCityMode then
		return
	end
	orderMarker.CFrame = CFrame.new(x, 0.8, z) * CFrame.Angles(0, 0, math.pi / 2)
	orderMarker.Parent = Workspace.CurrentCamera
	orderMarkerUntil = os.clock() + 2
end)

local function renderRoundEnd(state)
	local remaining = math.ceil(tonumber(state.nextRoundIn) or 0)
	local summaryText = ""
	if lastRoundSummary and lastRoundSummary.roundNumber == state.roundNumber then
		summaryText = "\n+" .. tostring(lastRoundSummary.xp or 0) .. " XP · saldo: " .. tostring(player:GetAttribute("Tokens") or 0) .. " fichas\nEquipo: " .. tostring(lastRoundSummary.teamScore or 0) .. " · evacuados: " .. tostring(lastRoundSummary.rescued or 0)
		for _, bonus in ipairs(lastRoundSummary.bonuses or {}) do
			summaryText ..= "\n" .. bonus
		end
		for _, achievement in ipairs(lastRoundSummary.achievements or {}) do
			summaryText ..= "\nLOGRO: " .. achievement
		end
	end
	selection.Text = (state.outcome or "PARTIDA TERMINADA") .. "\nÍndice: " .. tostring(state.cityIndex) .. " · Nueva ronda en " .. tostring(remaining) .. " s" .. summaryText
end

stateRemote.OnClientEvent:Connect(function(state)
	local phase = if state.training then "PRÁCTICA SEGURA" elseif state.ended then (state.outcome or "PARTIDA TERMINADA") else "BROTE ACTIVO"
	local assist = if state.difficultyAssist then " · APOYO" else ""
	local mapName = tostring(state.mapName or "CENTRO NEBLINA")
	local difficultyName = tostring(state.difficultyName or "SUPERVIVENCIA")
	local nextRescueTarget = tonumber(state.rescueTarget) or rescueTarget or Config.DefaultRescueTarget
	if nextRescueTarget ~= rescueTarget then
		rescueTarget = nextRescueTarget
		updateTutorialPage()
	end
	inPractice = state.training == true
	if state.training then
		cityViewButton.Visible = true
		cityViewButton.Text = if viewCityMode then "VOLVER AL LOBBY" else "VER CIUDAD"
		updateCamera(if not viewCityMode then lobbyFocus else nil)
	else
		cityViewButton.Visible = true
		cityViewButton.Text = "CAMBIAR ROL"
		local newView = not viewCityMode or cameraRound ~= state.roundNumber
		updateCamera(if newView then Vector3.zero else nil)
		viewCityMode = true
	end
	cameraRound = state.roundNumber
	difficultyButton.Visible = assignedRole ~= "Spectator" and (state.training == true or state.ended == true)
	if not difficultyButton.Visible and menuMode == "Difficulty" then
		closeChoices()
	end
	updateChoices()
	if difficultyButton.Visible then
		local votes = tonumber(state.difficultyVoteCount) or 0
		local totalVotes = tonumber(state.difficultyVoteTotal) or 0
		difficultyButton.Text = (state.difficultyCanVote and "VOTAR · " or "SIGUIENTE · ") .. difficultyName .. (if totalVotes > 0 then (" · %d/%d"):format(votes, totalVotes) else "")
	end
	if typeof(state.extractionX) == "number" and typeof(state.extractionZ) == "number" then
		mapExtractionMarker.Position = positionOnMiniMap(state.extractionX, state.extractionZ)
	end
	local rescued = state.rescued or 0
	local rescueGoal = ("EVACUAR  %d · %s"):format(rescueTarget, roundDurationLabel)
	if state.extractionActive and not state.ended then
		local remaining = math.max(0, rescueTarget - rescued)
		if remaining == 0 then
			rescueGoal = "CUOTA CUMPLIDA"
		elseif remaining == 1 then
			rescueGoal = "FALTA 1 CIVIL"
		else
			rescueGoal = ("FALTAN %d CIVILES"):format(remaining)
		end
	end
	local finale = if state.training
		then "ZONA " .. mapName .. " · PRUEBA HABILIDADES · " .. tostring(math.ceil(tonumber(state.nextRoundIn) or 0)) .. " s"
		elseif state.ended then "ZONA " .. mapName
		elseif state.extractionActive
		then "CONVOY ABIERTO · CIERRA EN " .. formatTime(state.extractionSecondsLeft or 0)
		else "CONVOY EN " .. formatTime(state.extractionOpensIn or 0) .. " · " .. mapName .. assist
	mapExtractionMarker.BackgroundColor3 = if state.extractionActive then Color3.fromRGB(99, 255, 182) else Color3.fromRGB(242, 202, 122)
	stats.Text = ("%s\nDIFICULTAD  %s\nTIEMPO  %s     ÍNDICE  %d\nVIVOS  %d     ZOMBIS  %d\nRESCATADOS  %d\n%s\n%s")
		:format(phase, difficultyName, formatTime(state.elapsed), state.cityIndex, state.alive, state.zombies, rescued, rescueGoal, finale)
	departureRound = if state.canVoteDeparture == true and assignedRole ~= "Spectator" then state.roundNumber else nil
	if not state.training then
		isReadyForRound = false
		readyButton.Visible = departureRound ~= nil
		if departureRound then
			readyButton.Active = lastDepartureVote ~= departureRound
			local tally = (" · %d/%d"):format(state.departureVoteCount or 0, state.departureVotesNeeded or 1)
			readyButton.Text = (if readyButton.Active then "VOTAR SALIDA" else "VOTADO") .. tally
		end
	end
	if state.training then
		readyButton.Visible = assignedRole ~= "Spectator"
		readyButton.Active = not isReadyForRound
		local readyCount = tonumber(state.readyCount) or 0
		local playerCount = tonumber(state.playerCount) or 1
		readyButton.Text = if isReadyForRound then ("LISTO ✓ · %d/%d"):format(readyCount, playerCount) elseif playerCount > 1 then ("LISTO · %d/%d"):format(readyCount, playerCount) else "EMPEZAR PARTIDA"
		showingRoundEnd = false
		lastRoundSummary = nil
		lastRoundState = nil
		selection.Text = if viewCityMode
			then "PRÁCTICA SEGURA\nPrueba órdenes y habilidades. El brote empieza en " .. tostring(math.ceil(tonumber(state.nextRoundIn) or 0)) .. " s."
			else "CENTRO DE MANDO\nElige la dificultad y pulsa VER CIUDAD para practicar antes del brote."
	elseif state.ended then
		showingRoundEnd = true
		lastRoundState = state
		renderRoundEnd(state)
	elseif showingRoundEnd or wasTraining then
		showingRoundEnd = false
		lastRoundSummary = nil
		lastRoundState = nil
		setSelected(assignedRole)
	end
	wasTraining = state.training == true
end)

summaryRemote.OnClientEvent:Connect(function(summary)
	if lastRoundSummary and summary.roundNumber < lastRoundSummary.roundNumber then
		return
	end
	lastRoundSummary = summary
	if showingRoundEnd and lastRoundState then
		renderRoundEnd(lastRoundState)
	end
end)

player:GetAttributeChangedSignal("LatestAchievement"):Connect(function()
	local titleText = player:GetAttribute("LatestAchievement")
	if typeof(titleText) ~= "string" or titleText == "" then
		return
	end
	selection.Text = "¡LOGRO DESBLOQUEADO!\n" .. titleText
	task.delay(4, function()
		if not showingRoundEnd and screen.Parent then
			setSelected(assignedRole)
		end
	end)
end)

mapExtractionMarker.Position = positionOnMiniMap(0, Config.MapHalfSize - 30)
local founderRoles = {}
task.spawn(function()
	while screen.Parent do
		table.clear(founderRoles)
		for _, teammate in ipairs(Players:GetPlayers()) do
			local role = teammate:GetAttribute("AgentRole")
			if typeof(role) == "string" and founderMarkers[role] and teammate:GetAttribute("PaintPassOwned") == true then
				founderRoles[role] = true
			end
		end
		for role, emblem in pairs(founderMarkers) do
			emblem.Enabled = founderRoles[role] == true
		end
		local world = Workspace:FindFirstChild("PandemiaWorld")
		local people = world and world:FindFirstChild("People")
		local zombieCount = 0
		local ownAgent = nil
		if people then
			for _, object in ipairs(people:GetChildren()) do
				if object:IsA("BasePart") then
					local agentId = object:GetAttribute("AgentId")
					if typeof(agentId) == "string" and mapRoleMarkers[agentId] then
						mapRoleMarkers[agentId].Position = positionOnMiniMap(object.Position.X, object.Position.Z)
						if agentId == assignedRole then
							ownAgent = object
						end
					elseif object:GetAttribute("Health") == "zombie" and zombieCount < #mapZombieMarkers then
						zombieCount += 1
						mapZombieMarkers[zombieCount].Position = positionOnMiniMap(object.Position.X, object.Position.Z)
						mapZombieMarkers[zombieCount].Visible = true
					end
				end
			end
		end
		ownAgentLabel.Adornee = ownAgent
		ownAgentLabel.Enabled = viewCityMode and ownAgent ~= nil
		if ownAgent then
			ownAgentText.Text = "▼ TÚ · " .. (roleNames[assignedRole] or assignedRole)
		end
		if orderMarker.Parent and (not viewCityMode or os.clock() >= orderMarkerUntil) then
			orderMarker.Parent = nil
		end
		for index = zombieCount + 1, #mapZombieMarkers do
			mapZombieMarkers[index].Visible = false
		end
		task.wait(0.25)
	end
end)

-- Animate the articulated low-poly people locally so their limbs do not add server replication traffic.
task.spawn(function()
	local lastPositions = {}
	local movingUntil = {}
	while screen.Parent do
		local world = Workspace:FindFirstChild("PandemiaWorld")
		local people = world and world:FindFirstChild("People")
		local now = os.clock()
		if people then
			for _, root in ipairs(people:GetChildren()) do
				local entityId = root:GetAttribute("EntityId")
				if root:IsA("BasePart") and typeof(entityId) == "number" then
					local previous = lastPositions[entityId]
					if previous and (root.Position - previous).Magnitude > 0.04 then
						movingUntil[entityId] = now + 0.28
					end
					lastPositions[entityId] = root.Position
					local moving = now < (movingUntil[entityId] or 0) and root:GetAttribute("Health") ~= "eliminated"
					local walkPhase = now * 8 + entityId * 0.37
					for _, joint in ipairs(root:GetChildren()) do
						if joint:IsA("Motor6D") then
							local phase = joint:GetAttribute("WalkPhase")
							if typeof(phase) == "number" and phase ~= 0 then
								local swing = if moving then math.sin(walkPhase) * 0.34 * phase else 0
								joint.Transform = CFrame.Angles(swing, 0, 0)
							end
						end
					end
				end
			end
		end
		task.wait(1 / 15)
	end
end)
