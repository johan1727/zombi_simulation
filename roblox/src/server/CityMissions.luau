local ServerStorage = game:GetService("ServerStorage")
local shared = game:GetService("ReplicatedStorage").Shared
local Founder = require(shared.Founder)
local PulseEffects = require(shared.PulseEffects)

local CityMissions = {}
CityMissions.__index = CityMissions

local mint = Color3.fromRGB(146, 229, 197)
local amber = Color3.fromRGB(251, 198, 115)
local dark = Color3.fromRGB(40, 56, 63)

local function makeBuilding(parent, center, name, signText, accent)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local function part(name, size, offset, color, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Position = center + offset
		p.Anchored = true
		p.CanTouch = false
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Parent = model
		return p
	end
	local wall = Color3.fromRGB(130, 152, 153)
	part("Floor", Vector3.new(34, 0.5, 32), Vector3.new(0, 0, 0), dark)
	part("Roof", Vector3.new(36, 1.2, 34), Vector3.new(0, 10.6, 0), dark)
	for _, side in ipairs({ -1, 1 }) do
		part("SideWall", Vector3.new(1, 10, 32), Vector3.new(17 * side, 5, 0), wall)
		part("FrontWall", Vector3.new(12, 10, 1), Vector3.new(11 * side, 5, 16), wall)
		part("BackWall", Vector3.new(13, 10, 1), Vector3.new(10.5 * side, 5, -16), wall)
		part("SideWindow", Vector3.new(7, 3, 0.15), Vector3.new(11 * side, 5, 16.55), accent, Enum.Material.Glass)
	end
	local sign = part("ExteriorSign", Vector3.new(20, 2.8, 0.55), Vector3.new(0, 8.4, 16.65), dark)
	local entryLamp = part("EntryLamp", Vector3.new(7.6, 0.15, 0.4), Vector3.new(0, 7.08, 18.1), accent, Enum.Material.Neon)
	entryLamp.CanCollide = false
	local entryLight = Instance.new("PointLight")
	entryLight.Color = accent
	entryLight.Brightness = 1.65
	entryLight.Range = 20
	entryLight.Parent = entryLamp
	for _, side in ipairs({ -1, 1 }) do
		local frame = part("DoorFrame", Vector3.new(0.35, 6.9, 0.55), Vector3.new(4.92 * side, 3.6, 16.65), dark, Enum.Material.Metal)
		frame.CanCollide = false
	end
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.Parent = sign
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 1)
	title.BackgroundTransparency = 1
	title.Text = signText
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = accent
	title.TextScaled = true
	title.Parent = surface
	local door = part("EntranceDoor", Vector3.new(9.6, 6.8, 0.6), Vector3.new(0, 3.65, 16.1), accent, Enum.Material.Glass)
	door.Transparency = 0.25
	part("ServiceLintel", Vector3.new(8, 3, 0.9), Vector3.new(0, 8.5, -16), dark)
	local rear = part("ServiceDoor", Vector3.new(7.8, 6.8, 0.65), Vector3.new(0, 3.65, -16.2), dark, Enum.Material.Metal)
	local rearSign = part("ServiceSign", Vector3.new(9, 1.1, 0.25), Vector3.new(0, 7.8, -16.65), accent, Enum.Material.Neon)
	rearSign.CanCollide = false
	local rearSurface = Instance.new("SurfaceGui")
	rearSurface.Face = Enum.NormalId.Front
	rearSurface.Parent = rearSign
	local rearText = title:Clone()
	rearText.Text = if name == "Pharmacy" then "ATAJO · REFUGIO" else "SERVICIO · REFUGIO"
	rearText.TextColor3 = dark
	rearText.Parent = rearSurface
	local lightPanel = part("CeilingLight", Vector3.new(14, 0.2, 2), Vector3.new(0, 9.7, 0), accent, Enum.Material.Neon)
	lightPanel.CanCollide = false
	local light = Instance.new("PointLight")
	light.Brightness = 1.5
	light.Range = 24
	light.Color = accent
	light.Parent = lightPanel
	return part, door, rear
end

local function prompt(part, object, action)
	local p = Instance.new("ProximityPrompt")
	p.Name = action
	p.ObjectText = object
	p.ActionText = action
	p.MaxActivationDistance = 9
	p.HoldDuration = 0.25
	p.Parent = part
	return p
end

local function liveAvatarNear(player, part, distance)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 and (root.Position - part.Position).Magnitude <= distance then
		return humanoid
	end
	return nil
end

local function connectDoor(door)
	local p = prompt(door, "Entrada", "Abrir puerta")
	p.Triggered:Connect(function(player)
		if not door.CanCollide or not liveAvatarNear(player, door, 12) then return end
		p.Enabled = false
		door.CanCollide = false
		door.CanQuery = false
		door.Transparency = 1
	end)
end

local function decorate(template, target, position, angle, scale)
	if not template then return end
	local item = template:Clone()
	item:ScaleTo(scale)
	local bounds = item:GetBoundingBox()
	local offset = item:GetPivot().Position - bounds.Position
	item:PivotTo(CFrame.new(position) * CFrame.Angles(0, angle, 0) * CFrame.new(offset))
	item.Parent = target
	return item
end

function CityMissions.new(city, pharmacyCenter, shelterCenter)
	local self = setmetatable({}, CityMissions)
	local sites = Instance.new("Folder")
	sites.Name = "CityMissions"
	sites.Parent = city
	self.sites = sites
	local pharmacy, pharmacyDoor, pharmacyRear = makeBuilding(sites, pharmacyCenter, "Pharmacy", "FARMACIA", mint)
	local shelter, shelterDoor, shelterRear = makeBuilding(sites, shelterCenter, "Shelter", "REFUGIO · RADIO", amber)
	pharmacy("CrossVertical", Vector3.new(0.65, 3.5, 0.35), Vector3.new(-13, 8.1, 16.6), mint, Enum.Material.Neon).CanCollide = false
	pharmacy("CrossHorizontal", Vector3.new(3.5, 0.65, 0.35), Vector3.new(-13, 8.1, 16.6), mint, Enum.Material.Neon).CanCollide = false
	shelter("RadioMast", Vector3.new(0.35, 7, 0.35), Vector3.new(10, 14.6, 9), dark, Enum.Material.Metal).CanCollide = false
	shelter("Beacon", Vector3.new(0.5, 0.5, 0.5), Vector3.new(10, 18.3, 9), amber, Enum.Material.Neon).CanCollide = false
	connectDoor(pharmacyDoor)
	connectDoor(shelterDoor)
	connectDoor(pharmacyRear)
	connectDoor(shelterRear)
	local decor = ServerStorage:FindFirstChild("StoreInteriors")
	for _, x in ipairs({ -10, 10 }) do
		if decor then
			for _, z in ipairs({ -6, 1, 8 }) do
				local side = math.sign(x)
				local shelf = decorate(decor.Shelf, pharmacyDoor.Parent,
					pharmacyCenter + Vector3.new(side * 14.3, 2.85, z), -side * math.pi / 2, 1.18)
				for _, panel in ipairs(shelf:GetChildren()) do
					if panel:IsA("BasePart") then
						panel.CanCollide = true
						panel.CanQuery = true
					end
				end
			end
		else
			pharmacy("MedicineShelf", Vector3.new(4, 5, 17), Vector3.new(x * 1.2, 2.75, -2), dark)
		end
		shelter("Bench", Vector3.new(3, 1.4, 12), Vector3.new(x, 0.95, 3), dark)
	end
	pharmacy("Counter", Vector3.new(6, 2.5, 3), Vector3.new(7, 1.5, -8), dark)
	shelter("DispatchDesk", Vector3.new(6, 2.5, 3), Vector3.new(-8, 1.5, -10), dark)
	self.supply = pharmacy("SupplyCase", Vector3.new(3, 1.35, 2), Vector3.new(7, 3.45, -8), Color3.fromRGB(235, 241, 237))
	self.supplyMark = {
		pharmacy("KitCrossWide", Vector3.new(1.4, 0.055, 0.42), Vector3.new(7, 4.14, -8), Color3.fromRGB(210, 73, 76)),
		pharmacy("KitCrossTall", Vector3.new(0.42, 0.06, 1.4), Vector3.new(7, 4.14, -8), Color3.fromRGB(210, 73, 76)),
	}
	for _, mark in ipairs(self.supplyMark) do mark.CanCollide = false end
	self.delivery = shelter("SuppliesDesk", Vector3.new(2, 1, 2), Vector3.new(-9, 3.25, -10), mint)
	self.radio = shelter("RadioConsole", Vector3.new(2, 2.3, 2), Vector3.new(-7, 3.75, -10), amber)
	if decor then
		decorate(decor.SupplyBox, shelterDoor.Parent, shelterCenter + Vector3.new(10.5, 0.97, -9), 0.15, 0.85)
		decorate(decor.SupplyBox, shelterDoor.Parent, shelterCenter + Vector3.new(13.4, 0.84, -9.4), -0.18, 0.7)
		decorate(decor.Radio, shelterDoor.Parent, self.radio.Position - Vector3.new(0, 0.26, 0),
			math.pi / 2, 1.15)
		self.radio.CanCollide = false
		self.radio.CanQuery = false
		self.radio.Transparency = 1
		self.radioLight = shelter("RadioIndicator", Vector3.new(0.23, 0.23, 0.23),
			Vector3.new(-7, 3.7, -8.35), amber, Enum.Material.Neon)
		self.radioLight.CanCollide = false
	end
	PulseEffects.station(shelterDoor.Parent, shelterCenter, Founder.Gold)
	self.pickupPrompt = prompt(self.supply, "Farmacia", "Recoger botiquín")
	self.deliveryPrompt = prompt(self.delivery, "Refugio", "Entregar botiquín")
	self.radioPrompt = prompt(self.radio, "Radio de emergencia", "Contactar convoy")
	self.pickupPrompt.Triggered:Connect(function(player) self:interact(player, "pickup") end)
	self.deliveryPrompt.Triggered:Connect(function(player) self:interact(player, "delivery") end)
	self.radioPrompt.Triggered:Connect(function(player) self:interact(player, "radio") end)
	self:finish()
	return self
end

function CityMissions:update(stage)
	self.stage = stage
	self.sites:SetAttribute("Stage", stage)
	self.sites:SetAttribute("Carrier", if self.carrier then self.carrier.UserId else nil)
	self.pickupPrompt.Enabled = stage == 1
	self.deliveryPrompt.Enabled = stage == 2
	self.radioPrompt.Enabled = stage == 3
	self.supply.Transparency = if stage == 1 then 0 else 1
	self.supply.CanCollide = false
	for _, mark in ipairs(self.supplyMark) do mark.Transparency = self.supply.Transparency end
	self.delivery.Transparency = if stage >= 3 then 0 else 0.65
	self.radio.Material = if stage == 4 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if self.radioLight then self.radioLight.Color = if stage == 4 then mint else amber end
end

function CityMissions:interact(player, action)
	if self.stage == 1 and action == "pickup" and liveAvatarNear(player, self.supply, 12) then
		self.carrier = player
		self:update(2)
	elseif self.stage == 2 and action == "delivery" and self.carrier == player then
		local humanoid = liveAvatarNear(player, self.delivery, 12)
		if not humanoid then return end
		humanoid.Health = humanoid.MaxHealth
		self.carrier = nil
		self:update(3)
	elseif self.stage == 3 and action == "radio" and liveAvatarNear(player, self.radio, 12) then
		self:update(4)
	end
end

function CityMissions:drop(player)
	if self.carrier ~= player then return end
	self.carrier = nil
	self:update(1)
end

function CityMissions:start()
	self.carrier = nil
	self:update(1)
end

function CityMissions:finish()
	self.carrier = nil
	self:update(0)
end

return CityMissions
