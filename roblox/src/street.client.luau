local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local config = require(ReplicatedStorage.Shared.Config)
local Founder = require(ReplicatedStorage.Shared.Founder)
local PulseEffects = require(ReplicatedStorage.Shared.PulseEffects)
local RescueGear = require(ReplicatedStorage.Shared.RescueGear)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
if not config.StreetView then return end

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
player.CameraMinZoomDistance = 4
player.CameraMaxZoomDistance = 16

local roleInfo = {
	{ id = "Police", name = "Policía", action = "Aturde", help = "Aturde a un zombi cercano por 2 segundos." },
	{ id = "Paramedic", name = "Paramédico", action = "Cura", help = "Acércate a un civil infectado y cúralo." },
	{ id = "Megaphone", name = "Megáfono", action = "Reúne", help = "Llama a un grupo de civiles cercanos." },
	{ id = "Worker", name = "Trabajador", action = "Bloquea", help = "Coloca una barrera contra los zombis." },
}
local roles = {}
for _, role in ipairs(roleInfo) do roles[role.id] = role end

local night = Color3.fromRGB(19, 33, 38)
local mint = Color3.fromRGB(175, 246, 213)
local light = Color3.fromRGB(243, 248, 245)
local green = Color3.fromRGB(39, 103, 84)
local hud = Instance.new("ScreenGui")
hud.Name = "StreetHUD"
hud.ResetOnSpawn = false
hud.DisplayOrder = 2
hud.Parent = player:WaitForChild("PlayerGui")

local function element(parent, className, name, size, position, text, background)
	local item = Instance.new(className)
	item.Name = name
	item.Size = size
	item.Position = position
	item.BackgroundColor3 = background or night
	item.BackgroundTransparency = 0.06
	item.BorderSizePixel = 0
	item.Font = Enum.Font.GothamBold
	item.Text = text
	item.TextColor3 = light
	item.TextSize = 16
	item.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = item
	return item
end

local goal = element(hud, "TextLabel", "Goal", UDim2.new(0.7, 0, 0, 47), UDim2.new(0.5, 0, 0, 12), "Rescata civiles · Sal en el convoy")
goal.AnchorPoint = Vector2.new(0.5, 0)
goal.TextColor3 = mint
goal.TextWrapped = true
local goalLimit = Instance.new("UISizeConstraint")
goalLimit.MaxSize = Vector2.new(330, 47)
goalLimit.Parent = goal

local action = element(hud, "TextButton", "RoleAbility", UDim2.fromOffset(94, 50), UDim2.new(1, -146, 1, -122), "Habilidad", green)
action.AnchorPoint = Vector2.new(1, 1)
action.Visible = false
local pulse = element(hud, "TextButton", "FirePulse", UDim2.fromOffset(116, 50), UDim2.new(1, -22, 1, -122), "Disparar", Color3.fromRGB(31, 89, 133))
pulse.AnchorPoint = Vector2.new(1, 1)
pulse.Visible = false
local reticle = element(hud, "TextLabel", "Aim", UDim2.fromOffset(28, 28), UDim2.fromScale(0.5, 0.5), "+")
reticle.AnchorPoint = Vector2.new(0.5, 0.5)
reticle.BackgroundTransparency = 1
reticle.TextStrokeColor3 = night
reticle.TextStrokeTransparency = 0.18
reticle.TextSize = 20
reticle.Visible = false
local depart = element(hud, "TextButton", "Depart", UDim2.fromOffset(116, 46), UDim2.new(1, -22, 1, -180), "Salir juntos", green)
depart.AnchorPoint = Vector2.new(1, 1)
depart.Visible = false
local tip = element(hud, "TextLabel", "Tip", UDim2.new(1, -132, 0, 36), UDim2.new(0.5, 0, 0, 68), "")
tip.AnchorPoint = Vector2.new(0.5, 0)
tip.TextSize = 14
tip.TextWrapped = true
local tipLimit = Instance.new("UISizeConstraint")
tipLimit.MaxSize = Vector2.new(360, 36)
tipLimit.Parent = tip
local radar = element(hud, "TextLabel", "MiniMap", UDim2.fromOffset(122, 129), UDim2.fromOffset(12, 68), "")
local radarTitle = element(radar, "TextLabel", "Title", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 1), "RADAR   ·   N ↑")
radarTitle.BackgroundTransparency = 1
radarTitle.TextSize = 11
radarTitle.TextColor3 = mint
local plot = Instance.new("Frame")
plot.Name = "Plot"
plot.BackgroundColor3 = Color3.fromRGB(28, 45, 51)
plot.BorderSizePixel = 0
plot.ClipsDescendants = true
plot.Size = UDim2.fromOffset(102, 102)
plot.Position = UDim2.fromOffset(10, 21)
plot.Parent = radar
local radarRange = 105
local lanes = {}
for index = 0, config.GridCells do
	local lane = { coordinate = -config.MapHalfSize + index * config.CellSize }
	for _, direction in ipairs({ "x", "z" }) do
		local street = Instance.new("Frame")
		street.BorderSizePixel = 0
		street.AnchorPoint = Vector2.new(0.5, 0.5)
		street.BackgroundColor3 = Color3.fromRGB(74, 104, 111)
		local width = config.RoadWidth / (2 * radarRange)
		street.Size = if direction == "x" then UDim2.fromScale(width, 1) else UDim2.fromScale(1, width)
		street.Parent = plot
		lane[direction] = street
	end
	table.insert(lanes, lane)
end
local function radarMark(name, symbol, color, size, order)
	local marker = element(plot, "TextLabel", name, UDim2.fromOffset(size, size), UDim2.fromScale(0.5, 0.5), symbol, color)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.TextColor3 = night
	marker.TextSize = 11
	marker.ZIndex = order
	marker.Visible = false
	return marker
end
local amber = Color3.fromRGB(255, 207, 117)
local selfMarker = radarMark("You", "▲", light, 15, 6)
local hospitalMarker = radarMark("Hospital", "H", mint, 14, 4)
local missionMarker = radarMark("Mission", "!", amber, 16, 5)
local convoyMarker = radarMark("Convoy", "C", Color3.fromRGB(149, 195, 245), 15, 4)
local districtMarks = {
	{ name = "Estacionamiento", symbol = "E" },
	{ name = "Supermercado", symbol = "M" },
	{ name = "Apartamentos", symbol = "A" },
	{ name = "TallerGasolinera", symbol = "G" },
	{ name = "ParqueParada", symbol = "P" },
	{ name = "TunelDeServicio", symbol = "T" },
}
for _, site in ipairs(districtMarks) do
	site.pin = radarMark(site.name, site.symbol, Color3.fromRGB(135, 196, 180), 11, 2)
	site.pin.TextSize = 8
end
local threatMarkers = {}
for index = 1, 16 do
	threatMarkers[index] = radarMark("Zombie" .. index, "", Color3.fromRGB(250, 102, 100), 7, 3)
end
local function placeMarker(marker, offset, edge)
	local delta = Vector2.new(offset.X, offset.Z) / (2 * radarRange)
	if edge and delta.Magnitude > 0.42 then delta = delta.Unit * 0.42 end
	marker.Position = UDim2.fromScale(0.5 + delta.X, 0.5 + delta.Y)
	marker.Visible = true
end

local targetBillboard = Instance.new("BillboardGui")
targetBillboard.Name = "WorldObjective"
targetBillboard.Size = UDim2.fromOffset(154, 38)
targetBillboard.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
targetBillboard.AlwaysOnTop = true
targetBillboard.Enabled = false
targetBillboard.Parent = hud
local targetLabel = element(targetBillboard, "TextLabel", "Destination", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), "")
targetLabel.TextColor3 = amber
targetLabel.TextSize = 13
targetLabel.TextWrapped = true

local directionHint = element(hud, "TextLabel", "OffscreenObjective", UDim2.fromOffset(156, 34),
	UDim2.new(0.5, 0, 0, 67), "")
directionHint.AnchorPoint = Vector2.new(0.5, 0)
directionHint.TextColor3 = amber
directionHint.TextSize = 13
directionHint.Visible = false

local missionParts, hospitalOrigin, missionTargets, convoyAnchor, rescueSites, rescueCivilian, rescueThreat, loot
local citizens = {}
local function trackCitizen(candidate)
	if candidate:IsA("BasePart") and candidate.Name:match("^citizen_%d+$") then citizens[candidate] = true end
end
task.spawn(function()
	local world = Workspace:WaitForChild("PandemiaWorld")
	local people = world:WaitForChild("People")
	people.ChildAdded:Connect(trackCitizen)
	people.ChildRemoved:Connect(function(candidate) citizens[candidate] = nil end)
	for _, candidate in ipairs(people:GetChildren()) do trackCitizen(candidate) end
	local city = world:WaitForChild("City")
	task.spawn(function()
		local district = city:WaitForChild("DistritoEste")
		for _, site in ipairs(districtMarks) do
			site.anchor = district:WaitForChild(site.name):WaitForChild("MapMarker")
		end
	end)
	missionParts = city:WaitForChild("CityMissions")
	loot = city:WaitForChild("SurvivalLoot")
	rescueSites = city:WaitForChild("FirstRescue")
	rescueCivilian = people:WaitForChild("citizen_2")
	rescueThreat = people:WaitForChild("citizen_3")
	hospitalOrigin = city:WaitForChild("HospitalNeblina"):WaitForChild("HospitalOrigin")
	convoyAnchor = city:WaitForChild("ExtractionBeacon")
	local pharmacy = missionParts:WaitForChild("Pharmacy")
	local shelter = missionParts:WaitForChild("Shelter")
	local pharmacyDoor = pharmacy:WaitForChild("EntranceDoor")
	local shelterDoor = shelter:WaitForChild("EntranceDoor")
	local shelterRear = shelter:WaitForChild("ServiceDoor")
	missionTargets = {
		{ name = "Farmacia", door = pharmacyDoor, item = pharmacy:WaitForChild("SupplyCase") },
		{ name = "Refugio", door = shelterDoor, rear = shelterRear, item = shelter:WaitForChild("SuppliesDesk") },
		{ name = "Radio del refugio", door = shelterDoor, rear = shelterRear, item = shelter:WaitForChild("RadioConsole") },
	}
end)

local function rescueStage()
	return if rescueSites then rescueSites:GetAttribute("Stage") or 0 else 0
end

local function nextDestination(position, state)
	if not state or state.ended then return nil end
	if state.extractionActive and convoyAnchor then return convoyAnchor, "Convoy" end
	if loot and not player:GetAttribute("HasPulse") then
		local crate = loot:FindFirstChild("Weapon")
		if crate and missionTargets then
			local door = missionTargets[1].door
			local relative = door.CFrame:PointToObjectSpace(position)
			if math.abs(relative.X) >= 17 or relative.Z > -1 or relative.Z < -33 then return door, "Farmacia · Lanzapulsos" end
		end
		if crate then return crate, "Lanzapulsos" end
	elseif loot and (player:GetAttribute("PulseCharges") or 0) == 0 and state.roundNumber == 1 and rescueStage() == 1 then
		return loot:FindFirstChild("AmbulanceBattery"), "Baterías"
	end
	if not missionTargets or player:GetAttribute("HospitalEscort") then return nil end
	local opening = rescueStage()
	if state.training or opening == 2 then return rescueCivilian, "Alma · Farmacia" end
	if opening == 1 then return rescueThreat, "Zombi" end
	if opening == 3 or opening == 4 then return rescueSites:FindFirstChild("ShelterRescue"), "Refugio" end
	local stage = if state.training then 1 else missionParts:GetAttribute("Stage")
	local destination = stage and missionTargets[stage]
	if not destination then return nil end
	local inside = destination.door.CFrame:PointToObjectSpace(position)
	if math.abs(inside.X) < 17 and inside.Z < -1 and inside.Z > -33 and math.abs(inside.Y) < 6 then
		return destination.item, destination.name
	end
	if destination.rear and inside.Z < -25 then
		return destination.rear, destination.name .. " · servicio"
	end
	return destination.door, destination.name
end
local menu = element(hud, "TextButton", "Menu", UDim2.fromOffset(50, 46), UDim2.new(1, -12, 0, 69), "Rol")
menu.AnchorPoint = Vector2.new(1, 0)

local panel = Instance.new("Frame")
panel.Name = "RolesPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Size = UDim2.new(0.88, 0, 0, 207)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.BackgroundColor3 = night
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = hud
local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 16)
panelCorner.Parent = panel
local panelLimit = Instance.new("UISizeConstraint")
panelLimit.MaxSize = Vector2.new(350, 207)
panelLimit.Parent = panel
local title = element(panel, "TextLabel", "Heading", UDim2.new(1, -28, 0, 34), UDim2.fromOffset(14, 8), "Elige un rol libre")
title.TextColor3 = mint
local options = {}
for index, role in ipairs(roleInfo) do
	local button = element(panel, "TextButton", role.id, UDim2.new(0.5, -18, 0, 46), UDim2.new((index - 1) % 2 * 0.5, if index % 2 == 1 then 14 else 4, 0, 46 + math.floor((index - 1) / 2) * 54), role.name, green)
	options[role.id] = button
	button.Activated:Connect(function()
		if not button.Active then return end
		if player:GetAttribute("AgentRole") == role.id then
			panel.Visible = false
			return
		end
		remotes.ChooseRole:FireServer(role.id)
	end)
end
local close = element(panel, "TextButton", "Close", UDim2.new(0.5, -18, 0, 44), UDim2.fromOffset(14, 151), "Cerrar", Color3.fromRGB(54, 73, 78))
close.Activated:Connect(function() panel.Visible = false end)
local musicButton = element(panel, "TextButton", "Music", UDim2.new(0.5, -18, 0, 44), UDim2.new(0.5, 4, 0, 151), "Música: sí", Color3.fromRGB(54, 73, 78))
local music = Instance.new("Sound")
music.Name = "PandemiaSoundtrack"
music.SoundId = "rbxassetid://9039978890"
music.Looped = true
music.Volume = 0.11
music.Parent = SoundService
music:Play()
local musicMuted = false
local musicVolume = 0.11
local musicFade
local function setMusicLevel()
	if musicFade then musicFade:Cancel() end
	musicFade = TweenService:Create(music, TweenInfo.new(0.65), { Volume = if musicMuted then 0 else musicVolume })
	musicFade:Play()
end
musicButton.Activated:Connect(function()
	musicMuted = not musicMuted
	musicButton.Text = if musicMuted then "Música: no" else "Música: sí"
	setMusicLevel()
end)

local function refreshOptions()
	local owners = {}
	for _, other in ipairs(Players:GetPlayers()) do
		local role = other:GetAttribute("AgentRole")
		if role then owners[role] = other end
	end
	for id, button in pairs(options) do
		button.Active = owners[id] == nil or owners[id] == player
		button.TextSize = 13
		button.TextWrapped = true
		button.AutoButtonColor = button.Active
		button.Text = roles[id].name .. (if owners[id] == player then " · Tú" elseif owners[id] then " · Ocupado" else " · Libre")
	end
end

menu.Activated:Connect(function()
	title.Text = "Elige un rol"
	refreshOptions()
	panel.Visible = not panel.Visible
end)
remotes.ChooseRole.OnClientEvent:Connect(function()
	if not panel.Visible then return end
	title.Text = "Rol ocupado · elige otro"
	refreshOptions()
end)

local state, votedRound
local lastMissionStage
local cooldownUntil, messageUntil = 0, 0
local nextPulse, pulseFeedback = 0, ""
local moved = false
local lastPosition
local function showMessage(text)
	tip.Text = text
	tip.Visible = true
	messageUntil = os.clock() + 3
end
local function roleChanged()
	panel.Visible = false
	cooldownUntil = 0
	local role = roles[player:GetAttribute("AgentRole")]
	if state and role then showMessage(role.help) end
end
player:GetAttributeChangedSignal("PulseWeapon"):Connect(function()
	local key = player:GetAttribute("PulseWeapon")
	if not key then return end
	local weapon = Weapons.get(key)
	if weapon.stun then
		showMessage("Emisor equipado · aturde de cerca")
	elseif weapon.cost == 2 then
		showMessage("Arco equipado · 2 cargas por disparo")
	else
		showMessage("Lanzapulsos equipado")
	end
end)
player:GetAttributeChangedSignal("AgentRole"):Connect(roleChanged)
player.CharacterAdded:Connect(function() lastPosition = nil end)

local function useAbility()
	local role = player:GetAttribute("AgentRole")
	if not panel.Visible and action.Active and action.Visible and roles[role] then
		remotes.UseAbility:FireServer(role)
	end
end
action.Activated:Connect(useAbility)
local function shootPulse()
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	if now < nextPulse or not pulse.Active or not pulse.Visible or panel.Visible or not camera then return end
	nextPulse = now + Weapons.get(player:GetAttribute("PulseWeapon")).cooldown
	pulseFeedback = "Pulso…"
	remotes.FirePulse:FireServer(camera.CFrame.LookVector)
end
pulse.Activated:Connect(shootPulse)
remotes.FirePulse.OnClientEvent:Connect(function(result)
	pulseFeedback = if result == "stopped" then "¡Detenido!" elseif result == "hit" then "Impacto" elseif result == "stunned" then "Aturdido" elseif result == "empty" then "Sin cargas" else "Pulso…"
end)
depart.Activated:Connect(function()
	if state and state.canVoteDeparture and votedRound ~= state.roundNumber then
		votedRound = state.roundNumber
		remotes.VoteDeparture:FireServer(votedRound)
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and (input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonX) then useAbility() end
	if not processed and (input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR2) then shootPulse() end
end)
remotes.AbilityStatus.OnClientEvent:Connect(function(roleId, seconds, message)
	if roleId ~= player:GetAttribute("AgentRole") then return end
	cooldownUntil = os.clock() + math.max(0, seconds)
	if message then showMessage("Acércate a un civil infectado.") end
end)

local founderButton = element(hud, "TextButton", "FounderShop", UDim2.fromOffset(124, 42),
	UDim2.new(0.5, -66, 1, -73), "Pase Fundador", Color3.fromRGB(122, 87, 39))
founderButton.AnchorPoint = Vector2.new(0.5, 1)
founderButton.Visible = false
local electricButton = element(hud, "TextButton", "ElectricShop", UDim2.fromOffset(124, 42),
	UDim2.new(0.5, 66, 1, -73), "Pulso eléctrico", Color3.fromRGB(33, 78, 148))
electricButton.AnchorPoint = Vector2.new(0.5, 1)
electricButton.Visible = false
local gearButton = element(hud, "TextButton", "RescueGearShop", UDim2.fromOffset(86, 42),
	UDim2.new(0.5, -91, 1, -24), "Equipo", Color3.fromRGB(40, 79, 92))
gearButton.AnchorPoint = Vector2.new(0.5, 1)
gearButton.Visible = false
local cardButton = element(hud, "TextButton", "RescueCardShop", UDim2.fromOffset(86, 42),
	UDim2.new(0.5, 0, 1, -24), "Tarjeta", Color3.fromRGB(40, 79, 92))
cardButton.AnchorPoint = Vector2.new(0.5, 1)
cardButton.Visible = false
local gestureShop = element(hud, "TextButton", "ConvoyGestureShop", UDim2.fromOffset(86, 42),
	UDim2.new(0.5, 91, 1, -24), "Gestos", Color3.fromRGB(40, 79, 92))
gestureShop.AnchorPoint = Vector2.new(0.5, 1)
gestureShop.Visible = false
do
	local open = element(hud, "TextButton", "Gestures", UDim2.fromOffset(58, 40), UDim2.new(1, -12, 0, 118), "Gestos")
	open.AnchorPoint = Vector2.new(1, 0)
	open.TextSize = 12
	local tray = Instance.new("Frame")
	tray.Name = "GesturesMenu"
	tray.Size = UDim2.fromOffset(112, 125)
	tray.Position = UDim2.new(1, -12, 0, 161)
	tray.AnchorPoint = Vector2.new(1, 0)
	tray.BackgroundTransparency = 1
	tray.Visible = false
	tray.Parent = hud
	for index, gesture in ipairs(config.ConvoyGestures) do
		local choice = element(tray, "TextButton", gesture.name, UDim2.new(1, 0, 0, 37),
			UDim2.fromOffset(0, (index - 1) * 41), gesture.name)
		choice.TextSize = 13
		choice.Activated:Connect(function()
			tray.Visible = false
			remotes.ConvoyGesture:FireServer(index)
		end)
	end
	local function refreshGestures()
		open.Visible = player:GetAttribute("ConvoyGesturesOwned") == true
		if not open.Visible then tray.Visible = false end
	end
	open.Activated:Connect(function() tray.Visible = not tray.Visible end)
	player:GetAttributeChangedSignal("ConvoyGesturesOwned"):Connect(refreshGestures)
	refreshGestures()
end
local rescueCard = element(hud, "TextLabel", "RescueCard", UDim2.fromOffset(216, 38),
	UDim2.new(0.5, 0, 0, 63), "", Color3.fromRGB(36, 70, 84))
rescueCard.AnchorPoint = Vector2.new(0.5, 0)
rescueCard.TextColor3 = amber
rescueCard.TextSize = 13
rescueCard.Visible = false
local cardBorder = Instance.new("UIStroke", rescueCard)
cardBorder.Color = amber
cardBorder.Thickness = 1
local offer = element(hud, "TextLabel", "FounderOffer", UDim2.new(0.88, 0, 0, 194),
	UDim2.fromScale(0.5, 0.5), "")
offer.AnchorPoint = Vector2.new(0.5, 0.5)
offer.Visible = false
offer.ZIndex = 5
local offerLimit = Instance.new("UISizeConstraint", offer)
offerLimit.MaxSize = Vector2.new(340, 194)
local heading = element(offer, "TextLabel", "Heading", UDim2.new(1, -20, 0, 35), UDim2.fromOffset(10, 6), "Pase Fundador")
heading.TextColor3 = amber
heading.ZIndex = 6
local details = element(offer, "TextLabel", "Items", UDim2.new(1, -108, 0, 83), UDim2.fromOffset(96, 47),
	"Chaqueta de rescatista\nPulso dorado\nTu nombre en la placa del refugio", Color3.fromRGB(42, 61, 67))
details.TextSize = 14
details.TextWrapped = true
details.ZIndex = 6
local display = Instance.new("ViewportFrame")
display.Name = "JacketPreview"
display.Size = UDim2.fromOffset(76, 83)
display.Position = UDim2.fromOffset(12, 47)
display.BackgroundColor3 = Color3.fromRGB(42, 61, 67)
display.BorderSizePixel = 0
display.ZIndex = 6
display.Parent = offer
local displayCorner = Instance.new("UICorner", display)
displayCorner.CornerRadius = UDim.new(0, 10)
local previewCamera = Instance.new("Camera", display)
previewCamera.CFrame = CFrame.lookAt(Vector3.new(3.8, 1.15, -7), Vector3.new(0, -0.08, 0))
display.CurrentCamera = previewCamera
local previewTorso = Instance.new("Part")
previewTorso.Size = Vector3.new(2, 2, 1)
previewTorso.Color = Color3.fromRGB(28, 50, 57)
previewTorso.Anchored = true
previewTorso.Parent = display
Founder.jacket(previewTorso)
local previewPulse = Instance.new("Part")
previewPulse.Size = Vector3.new(1.6, 0.11, 0.12)
previewPulse.CFrame = CFrame.new(0, -1.35, -0.6)
previewPulse.Color = Founder.Gold
previewPulse.Material = Enum.Material.Neon
previewPulse.Anchored = true
previewPulse.Parent = display
local previewGear = Instance.new("Model")
local gearTorso = Instance.new("Part")
gearTorso.Name = "UpperTorso"
gearTorso.Size = Vector3.new(1.9, 1.65, 0.9)
gearTorso.Anchored = true
gearTorso.Color = Color3.fromRGB(55, 73, 87)
gearTorso.Parent = previewGear
local gearHead = Instance.new("Part")
gearHead.Name = "Head"
gearHead.Position = Vector3.new(0, 1.26, 0)
gearHead.Size = Vector3.one
gearHead.Shape = Enum.PartType.Ball
gearHead.Anchored = true
gearHead.Color = Color3.fromRGB(198, 158, 124)
gearHead.Parent = previewGear
RescueGear.outfit(previewGear)
local cardPreview = element(display, "TextLabel", "CardPreview", UDim2.fromScale(0.84, 0.66),
	UDim2.fromScale(0.08, 0.17), "R", Color3.fromRGB(33, 70, 90))
cardPreview.TextColor3 = amber
cardPreview.TextSize = 30
cardPreview.Visible = false
cardPreview.ZIndex = 7
local buy = element(offer, "TextButton", "Buy", UDim2.new(0.58, -12, 0, 44),
	UDim2.new(0.42, 0, 1, -53), "Cargando…", green)
buy.ZIndex = 6
local closeOffer = element(offer, "TextButton", "Close", UDim2.new(0.42, -18, 0, 44),
	UDim2.new(0, 12, 1, -53), "Cerrar")
closeOffer.ZIndex = 6
local whichOffer
local function updatePass()
	local current = whichOffer
	if not current then return end
	buy.Active = false
	buy.AutoButtonColor = false
	local function equipLabel()
		if not current.style then
			buy.Text = "Ya lo tienes"
			return
		end
		local equipped = PulseEffects.equipped(player) == current.style
		buy.Text = if equipped then "Equipado" else "Equipar pulso"
		buy.Active = not equipped
		buy.AutoButtonColor = buy.Active
	end
	if player:GetAttribute(current.attribute) == true then
		equipLabel()
		return
	end
	buy.Text = "Cargando…"
	local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, current.id, Enum.InfoType.GamePass)
	if whichOffer ~= current or not offer.Visible then return end
	if player:GetAttribute(current.attribute) == true then
		equipLabel()
	elseif ok and info.IsForSale and typeof(info.PriceInRobux) == "number" then
		buy.Text = ("%d Robux"):format(info.PriceInRobux)
		buy.Active = true
		buy.AutoButtonColor = true
	else
		buy.Text = "No disponible"
	end
end

local founderOffer = { id = config.PaintPassId, style = "Gold", attribute = "PaintPassOwned",
	name = "Pase Fundador", description = "Chaqueta de rescatista\nPulso dorado\nPlaca del refugio" }
local electricOffer = { id = config.ElectricPassId, style = "Electric", attribute = "ElectricPassOwned",
	name = "Lanzapulsos Eléctrico", description = "Destello, impacto y sonido eléctrico\nPrueba gratis en el refugio" }
local gearOffer = { id = config.RescueGearPassId, attribute = "RescueGearOwned", name = "Equipo de Rescate",
	description = "Casco, chaleco y mochila cosméticos dentro de Pandemia" }
local cardOffer = { id = config.RescueCardPassId, attribute = "RescueCardOwned", name = "Tarjeta de Rescatista",
	description = "Placa con tu nombre y marco dorado en tus resultados" }
local gestureOffer = { id = config.ConvoyGesturesPassId, attribute = "ConvoyGesturesOwned", name = "Gestos del Convoy",
	description = "Saluda, llama a tu equipo y celebra al evacuar" }
local function openOffer(selected)
	panel.Visible = false
	whichOffer = selected
	local electric = selected == electricOffer
	heading.Text = selected.name
	heading.TextColor3 = if electric then PulseEffects.Standard else amber
	details.Text = selected.description
	previewTorso.Parent = if selected == founderOffer then display else nil
	previewGear.Parent = if selected == gearOffer then display else nil
	cardPreview.Visible = selected == cardOffer or selected == gestureOffer
	cardPreview.Text = if selected == gestureOffer then "¡Ey!" else "R"
	previewPulse.Transparency = if selected.style then 0 else 1
	previewPulse.Color = if electric then PulseEffects.Electric else Founder.Gold
	previewPulse.Position = Vector3.new(0, if electric then 0 else -1.35, -0.6)
	offer.Visible = true
	updatePass()
end
founderButton.Activated:Connect(function() openOffer(founderOffer) end)
electricButton.Activated:Connect(function() openOffer(electricOffer) end)
gearButton.Activated:Connect(function() openOffer(gearOffer) end)
cardButton.Activated:Connect(function() openOffer(cardOffer) end)
gestureShop.Activated:Connect(function() openOffer(gestureOffer) end)
closeOffer.Activated:Connect(function() offer.Visible = false end)
buy.Activated:Connect(function()
	local current = whichOffer
	if not buy.Active or not offer.Visible or not current or current.id <= 0 then return end
	if player:GetAttribute(current.attribute) == true then
		if current.style then remotes.EquipPulse:FireServer(current.style) end
	else
		pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, current.id)
	end
end)
for _, attribute in ipairs({ "PaintPassOwned", "ElectricPassOwned", "EquippedPulse", "RescueGearOwned", "RescueCardOwned", "ConvoyGesturesOwned" }) do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if offer.Visible then updatePass() end
	end)
end

task.spawn(function()
	local city = Workspace:WaitForChild("PandemiaWorld"):WaitForChild("City")
	local shelter = city:WaitForChild("CityMissions"):WaitForChild("Shelter")
	local station = shelter:WaitForChild("PulsePractice")
	local target = station:WaitForChild("Target")
	local nextDemo = 0
	for _, name in ipairs({ "Gold", "Electric" }) do
		local control = station:WaitForChild(name)
		control:WaitForChild("ProximityPrompt").Triggered:Connect(function(who)
			local now = os.clock()
			if who ~= player or now < nextDemo then return end
			nextDemo = now + 0.8
			local electric = name == "Electric"
			PulseEffects.emit(station, control.Position + Vector3.yAxis, target.Position,
				if electric then PulseEffects.Electric else Founder.Gold, electric)
		end)
	end
end)

local lastRescueStage = 0
remotes.MatchState.OnClientEvent:Connect(function(packet)
	local outbreakStarted = state and state.training and not packet.training
	state = packet
	founderButton.Visible = config.PaintPassId > 0 and state.ended == true
	electricButton.Visible = config.ElectricPassId > 0 and state.ended == true
	gearButton.Visible = config.RescueGearPassId > 0 and state.ended == true
	cardButton.Visible = config.RescueCardPassId > 0 and state.ended == true
	gestureShop.Visible = config.ConvoyGesturesPassId > 0 and state.ended == true
	rescueCard.Visible = state.ended == true and player:GetAttribute("RescueCardOwned") == true
	if rescueCard.Visible then rescueCard.Text = ("@%s · %d rescatados"):format(player.Name, state.rescued) end
	if not state.ended then offer.Visible = false end
	local volume = if state.ended then 0.06 elseif state.training then 0.11 elseif state.extractionActive then 0.22 else 0.17
	if volume ~= musicVolume then
		musicVolume = volume
		setMusicLevel()
	end
	local role = roles[player:GetAttribute("AgentRole")]
	local stage = if missionParts then missionParts:GetAttribute("Stage") else nil
	if stage == 2 and lastMissionStage == 1 then showMessage("Avenida al frente · atajo por servicio") end
	if stage == 3 and lastMissionStage == 2 then showMessage("Botiquín entregado") end
	if stage == 4 and lastMissionStage == 3 then showMessage("Radio lista · el convoy abre antes") end
	lastMissionStage = stage
	local opening = rescueStage()
	if opening == 5 and lastRescueStage == 4 then
		showMessage("Alma está a salvo · +1 civil rescatado")
	elseif outbreakStarted then
		showMessage("¡Llegó el brote!")
	end
	lastRescueStage = opening
	if state.training then
		goal.Text = ("Brote en %d s · Ve a la farmacia"):format(state.nextRoundIn)
	elseif state.ended then
		goal.Text = ("%s  ·  %d rescatados"):format(state.outcome or "Ronda terminada", state.rescued)
	elseif player:GetAttribute("HospitalEscort") then
		goal.Text = if state.extractionActive then "Escolta al civil hasta el convoy" else "Acompaña al civil hacia el convoy"
	elseif state.extractionActive then
		goal.Text = ("Guía civiles al convoy  ·  %d/%d"):format(state.rescued, state.rescueTarget)
	elseif not player:GetAttribute("HasPulse") then
		goal.Text = "Busca un lanzapulsos dentro de la farmacia"
	elseif opening == 1 then
		if (player:GetAttribute("PulseCharges") or 0) < Weapons.get(player:GetAttribute("PulseWeapon")).cost then
			goal.Text = "Busca baterías junto al hospital"
		else
			goal.Text = if UserInputService.TouchEnabled then "Apunta al zombi y toca el botón de tu arma" else "Apunta al zombi y pulsa F"
		end
	elseif opening == 2 then
		goal.Text = "Acércate a Alma y elige Acompañar"
	elseif opening == 3 then
		goal.Text = "Cruza la calle con Alma · Refugio"
	elseif opening == 4 then
		goal.Text = "Llega al refugio y pon a Alma a salvo"
	elseif stage == 1 then
		goal.Text = "Misión · Recoge el botiquín en la farmacia"
	elseif stage == 2 then
		goal.Text = if missionParts:GetAttribute("Carrier") == player.UserId
			then "Misión · Lleva el botiquín al refugio" else "Misión · Reúnete con el equipo en el refugio"
	elseif stage == 3 then
		goal.Text = "Misión · Contacta al convoy desde el refugio"
	else
		goal.Text = ("Protege a los civiles  ·  Convoy en %d s"):format(state.extractionOpensIn)
	end
	action.Visible = role ~= nil and not (state.training or state.ended)
	pulse.Visible = player:GetAttribute("HasPulse") == true and not (state.training or state.ended)
	depart.Active = votedRound ~= state.roundNumber
	depart.Text = if depart.Active then "Salir juntos" else "Voto enviado"
	if panel.Visible then refreshOptions() end
end)

local survivorCall = Instance.new("BillboardGui")
survivorCall.Name = "SurvivorDialogue"
survivorCall.Size = UDim2.fromOffset(194, 30)
survivorCall.StudsOffsetWorldSpace = Vector3.new(0, 2.35, 0)
survivorCall.MaxDistance = 22
survivorCall.Enabled = false
survivorCall.Parent = hud
local survivorText = element(survivorCall, "TextLabel", "Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), "")
survivorText.TextSize = 13
survivorText.TextWrapped = true
local nextCall = 0

local function updateDialogue(root, now)
	if now < nextCall then return end
	nextCall = now + 0.35
	local speaker, text
	local nearest = 18
	if root and state and not state.ended then
		for civilian in pairs(citizens) do
			if civilian:GetAttribute("Health") ~= "healthy" then continue end
			local distance = (root.Position - civilian.Position).Magnitude
			if distance >= nearest then continue end
			local behavior = civilian:GetAttribute("Behavior")
			local line = if civilian == rescueCivilian and rescueStage() == 1 then "¡Hay uno en la calle!"
				elseif civilian == rescueCivilian and rescueStage() == 2 then "¿Me llevas al refugio?"
				elseif behavior == "flee" then "¡Corre! ¡Nos vieron!"
				elseif behavior == "evacuate" then "¡Voy al convoy!"
				elseif state.extractionActive then "¿Por dónde salimos?" else nil
			if line then speaker, text, nearest = civilian, line, distance end
		end
	end
	survivorCall.Enabled = speaker ~= nil
	survivorCall.Adornee = speaker
	survivorText.Text = text or ""
end

local lastUiUpdate = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - lastUiUpdate < 0.1 then return end
	lastUiUpdate = now
	local role = roles[player:GetAttribute("AgentRole")]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	updateDialogue(root, now)
	depart.Visible = role ~= nil and root ~= nil and state ~= nil and state.canVoteDeparture == true
		and (Vector2.new(root.Position.X - state.extractionX, root.Position.Z - state.extractionZ)).Magnitude <= 26
	if camera then
		local narrow = camera.ViewportSize.X < 460
		radar.Position = UDim2.fromOffset(12, if narrow then 112 else 68)
		tip.Size = if narrow then UDim2.new(1, -132, 0, 36) else UDim2.new(0.48, 0, 0, 36)
	end
	local target, destinationName
	if root and camera then
		local position = root.Position
		for _, lane in ipairs(lanes) do
			lane.x.Position = UDim2.fromScale(0.5 + (lane.coordinate - position.X) / (2 * radarRange), 0.5)
			lane.z.Position = UDim2.fromScale(0.5, 0.5 + (lane.coordinate - position.Z) / (2 * radarRange))
		end
		placeMarker(selfMarker, Vector3.zero, false)
		local facing = root.CFrame.LookVector
		selfMarker.Rotation = math.deg(math.atan2(facing.X, -facing.Z))
		if hospitalOrigin then
			local delta = hospitalOrigin.Position - position
			hospitalMarker.Visible = math.abs(delta.X) < 88 and math.abs(delta.Z) < 88
			if hospitalMarker.Visible then placeMarker(hospitalMarker, delta, false) end
		end
		for _, site in ipairs(districtMarks) do
			site.pin.Visible = false
			if site.anchor then
				local offset = site.anchor.Position - position
				if math.abs(offset.X) < 91 and math.abs(offset.Z) < 91 then placeMarker(site.pin, offset, false) end
			end
		end
		target, destinationName = nextDestination(position, state)
		missionMarker.Visible = false
		convoyMarker.Visible = false
		if target then
			local delta = target.Position - position
			local marker = if target == convoyAnchor then convoyMarker else missionMarker
			placeMarker(marker, delta, true)
			local range = math.max(1, math.floor(Vector2.new(delta.X, delta.Z).Magnitude * 0.28 + 0.5))
			local label = ("%s · %d m"):format(destinationName, range)
			targetBillboard.Adornee = target
			targetLabel.Text = label
			local view, visible = camera:WorldToViewportPoint(target.Position + targetBillboard.StudsOffsetWorldSpace)
			local framed = visible and view.Y > 90 and view.X > 70 and view.X < camera.ViewportSize.X - 70
			targetBillboard.Enabled = framed
			directionHint.Visible = not framed and now >= messageUntil
			if directionHint.Visible then
				local relative = camera.CFrame:PointToObjectSpace(target.Position)
				directionHint.Text = if relative.X < 0 then "‹  " .. label else label .. "  ›"
			end
		end
		local threats = {}
		for candidate in pairs(citizens) do
			if candidate:GetAttribute("Health") == "zombie" then
				local delta = candidate.Position - position
				local distance = Vector2.new(delta.X, delta.Z).Magnitude
				if distance <= 92 and math.abs(delta.Y) <= 15 then
					table.insert(threats, { offset = delta, distance = distance })
				end
			end
		end
		table.sort(threats, function(a, b) return a.distance < b.distance end)
		for index, marker in ipairs(threatMarkers) do
			local threat = threats[index]
			if threat then placeMarker(marker, threat.offset, false) else marker.Visible = false end
		end
	else
		selfMarker.Visible = false
		for _, site in ipairs(districtMarks) do site.pin.Visible = false end
	end
	if not target then
		targetBillboard.Enabled = false
		directionHint.Visible = false
	end
	local seconds = math.ceil(cooldownUntil - now)
	action.Active = action.Visible and seconds <= 0
	action.AutoButtonColor = action.Active
	if role then action.Text = if seconds > 0 then ("%s · %ds"):format(role.action, seconds) else role.action end
	local armed = player:GetAttribute("HasPulse") == true
	local charges = player:GetAttribute("PulseCharges") or 0
	local weapon = Weapons.get(player:GetAttribute("PulseWeapon"))
	pulse.Visible = armed and state ~= nil and not (state.ended or state.training)
	pulse.Text = if charges < weapon.cost then "Sin cargas" elseif now < nextPulse then pulseFeedback else ("%s · %d"):format(weapon.label, math.floor(charges / weapon.cost))
	pulse.Active = armed and charges >= weapon.cost and now >= nextPulse
	pulse.AutoButtonColor = pulse.Active
	reticle.Visible = pulse.Visible and not panel.Visible
	if now < messageUntil then return end
	if root and state and state.training and not moved then
		lastPosition = lastPosition or root.Position
		moved = (root.Position - lastPosition).Magnitude > 5
	end
	if state and state.training and not moved then
		tip.Text = if UserInputService.TouchEnabled then "Mueve el joystick para caminar" else "Mueve a tu personaje para explorar"
		tip.Visible = true
	else
		tip.Visible = false
	end
end)
