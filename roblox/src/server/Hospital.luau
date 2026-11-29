local Hospital = {}
Hospital.__index = Hospital

local concrete = Color3.fromRGB(197, 208, 202)
local steel = Color3.fromRGB(66, 85, 93)
local teal = Color3.fromRGB(34, 117, 109)
local amber = Color3.fromRGB(252, 194, 101)

local function stairX(level)
	return if level % 2 == 0 then 8.25 else 14.75
end

local function label(part, text, face)
	local sign = Instance.new("SurfaceGui")
	sign.Face = face
	sign.Parent = part
	local caption = Instance.new("TextLabel")
	caption.Size = UDim2.fromScale(1, 1)
	caption.BackgroundTransparency = 1
	caption.Font = Enum.Font.GothamBold
	caption.TextColor3 = Color3.new(1, 1, 1)
	caption.TextScaled = true
	caption.Text = text
	caption.Parent = sign
end

function Hospital.build(parent, center)
	local self = setmetatable({}, Hospital)
	local model = Instance.new("Model")
	model.Name = "HospitalNeblina"
	model.Parent = parent
	local function part(name, size, offset, color, material, className)
		local item = Instance.new(className or "Part")
		item.Name = name
		item.Size = size
		item.Anchored = true
		item.Color = color
		item.Material = material or Enum.Material.SmoothPlastic
		item.CFrame = CFrame.new(center) * (if typeof(offset) == "CFrame" then offset else CFrame.new(offset))
		item.Parent = model
		return item
	end

	self.origin = part("HospitalOrigin", Vector3.one, Vector3.zero, steel)
	self.origin.Transparency = 1
	self.origin.CanCollide = false
	self.origin.CanTouch = false
	self.origin.CanQuery = false
	model.PrimaryPart = self.origin

	for level = 0, 3 do
		local y = level * 10
		part("Floor" .. level, Vector3.new(23, 0.6, 36), Vector3.new(-6.5, y - 0.3, 0), steel)
		for _, side in ipairs({ -1, 1 }) do
			part("Landing", Vector3.new(13, 0.6, 7.2), Vector3.new(11.5, y - 0.3, 14.4 * side), steel)
			part("LandingStripe", Vector3.new(13, 0.06, 0.55), Vector3.new(11.5, y + 0.03, 13 * side), amber)
		end
		part("StairGuard", Vector3.new(0.45, 2.7, 24), Vector3.new(5.15, y + 1.35, 0), teal)
		if level == 3 then break end

		local z = if level % 2 == 0 then -12 else 12
		local x = stairX(level)
		local low = Vector3.new(x, y, z)
		local high = Vector3.new(x, y + 10, -z)
		local length = (high - low).Magnitude
		local ramp = CFrame.lookAt((low + high) / 2, low)
		part("Stair" .. (level + 1), Vector3.new(6.35, 0.5, length), ramp * CFrame.new(0, -0.25, 0), steel)
		for step = 1, 11 do
			local tread = part("StairStripe", Vector3.new(6.15, 0.05, 0.15),
				ramp * CFrame.new(0, 0.02, (step / 12 - 0.5) * length), amber)
			tread.CanCollide = false
		end

		part("EastWall", Vector3.new(0.6, 10, 36), Vector3.new(18, y + 5, 0), concrete)
		part("WestWall", Vector3.new(0.6, 10, 36), Vector3.new(-18, y + 5, 0), concrete)
		part("NorthWall", Vector3.new(36, 10, 0.6), Vector3.new(0, y + 5, -18), concrete)
		if level > 0 then
			part("SouthWall", Vector3.new(36, 10, 0.6), Vector3.new(0, y + 5, 18), concrete)
		end
		for _, zLight in ipairs({ -8, 8 }) do
			local fixture = part("CeilingLight", Vector3.new(11, 0.1, 0.5), Vector3.new(-2, y + 9.62, zLight),
				Color3.fromRGB(234, 249, 224), Enum.Material.Neon)
			fixture.CanCollide = false
			local light = Instance.new("PointLight")
			light.Range = 22
			light.Brightness = 1.5
			light.Parent = fixture
		end
		local sign = part("FloorSign", Vector3.new(7, 2, 0.15), Vector3.new(0, y + 5, -17.55), teal)
		sign.CanCollide = false
		label(sign, "PISO " .. (level + 1), Enum.NormalId.Back)
	end

	for _, side in ipairs({ -1, 1 }) do
		part("EntranceWall", Vector3.new(13, 9, 0.8), Vector3.new(11.5 * side, 4.5, 18), concrete)
		part("RoofRail", Vector3.new(36, 2.7, 0.7), Vector3.new(0, 31.35, 18 * side), teal)
	end
	part("RoofRail", Vector3.new(0.7, 2.7, 36), Vector3.new(18, 31.35, 0), teal)
	for _, z in ipairs({ -10, 10 }) do
		part("RoofRail", Vector3.new(0.7, 2.7, 16), Vector3.new(-18, 31.35, z), teal)
	end
	part("FireLadder", Vector3.new(2, 32, 4), Vector3.new(-19, 16, 0), amber, Enum.Material.Metal, "TrussPart")
	local sign = part("HospitalSign", Vector3.new(20, 3.2, 0.7), Vector3.new(0, 8.5, 18.45), teal)
	label(sign, "HOSPITAL · URGENCIAS", Enum.NormalId.Back)
	local roofSign = part("RoofSign", Vector3.new(10, 2.3, 0.3), Vector3.new(-7, 32, -17.5), teal)
	label(roofSign, "AZOTEA", Enum.NormalId.Back)
	part("Reception", Vector3.new(9, 3, 2.5), Vector3.new(-8, 1.5, 9), teal)
	for level = 1, 2 do
		for _, z in ipairs({ -7, 7 }) do
			part("Bed", Vector3.new(4.5, 1.5, 7), Vector3.new(-12, level * 10 + 0.75, z), concrete)
		end
	end
	part("RoofVent", Vector3.new(6, 3, 5), Vector3.new(-12, 31.5, 9), steel)
	return self
end

local function avatarPosition(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then return root.Position end
	return nil
end

function Hospital:attach(civilian, updateVisual)
	self.civilian = civilian
	self.updateVisual = updateVisual
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EscortHospitalSurvivor"
	prompt.ActionText = "Escoltar"
	prompt.ObjectText = "Superviviente del hospital"
	prompt.MaxActivationDistance = 10
	prompt.HoldDuration = 0.25
	prompt.Enabled = false
	prompt.Parent = civilian.part
	self.prompt = prompt
	prompt.Triggered:Connect(function(player) self:startEscort(player) end)
end

function Hospital:startEscort(player)
	local position = avatarPosition(player)
	if not self.prompt.Enabled or not position or (position - self.civilian.part.Position).Magnitude > 12 then
		return false
	end
	self.leader = player
	player:SetAttribute("HospitalEscort", true)
	self.prompt.Enabled = false
	return true
end

function Hospital:finish()
	if self.leader then self.leader:SetAttribute("HospitalEscort", nil) end
	self.leader = nil
	self.prompt.Enabled = false
end

function Hospital:place()
	local position = self.origin.CFrame:PointToWorldSpace(self.position)
	local civilian = self.civilian
	civilian.x, civilian.z = position.X, position.Z
	civilian.elevation = position.Y
	self.updateVisual(civilian)
end

function Hospital:reset(roundNumber, extraction)
	self:finish()
	local level = if roundNumber % 2 == 1 then 1 else 3
	self.position = Vector3.new(3, level * 10, 15)
	local route = {}
	for current = level, 1, -1 do
		local side = if current % 2 == 1 then 1 else -1
		local x = stairX(current - 1)
		table.insert(route, Vector3.new(x, current * 10, 15 * side))
		table.insert(route, Vector3.new(x, current * 10, 12 * side))
		table.insert(route, Vector3.new(x, (current - 1) * 10, -12 * side))
		table.insert(route, Vector3.new(x, (current - 1) * 10, -15 * side))
	end
	local convoy = self.origin.CFrame:PointToObjectSpace(Vector3.new(extraction.X, 0, extraction.Y))
	table.insert(route, Vector3.new(3, 0, -15))
	table.insert(route, Vector3.new(0, 0, 32))
	table.insert(route, Vector3.new(convoy.X, 0, 32))
	table.insert(route, Vector3.new(convoy.X, 0, convoy.Z - 5))
	self.route, self.waypoint = route, 1
	self.civilian.health = "healthy"
	self.prompt.Enabled = true
	self:place()
end

function Hospital:step(dt, evacuationOpen)
	local leader = self.leader
	if not leader then return end
	local avatar = avatarPosition(leader)
	if not avatar or not leader.Parent then
		self:finish()
		self.prompt.Enabled = true
		return
	end
	local destination = self.route[self.waypoint]
	if not destination then
		if evacuationOpen then
			self.civilian.health = "rescued"
			self:place()
			self:finish()
		end
		return
	end
	local localAvatar = self.origin.CFrame:PointToObjectSpace(avatar)
	if (localAvatar - self.position).Magnitude > 25 or math.abs(localAvatar.Y - self.position.Y) > 12 then return end
	local gap = destination - self.position
	local step = dt * 13
	if gap.Magnitude <= step then
		self.position = destination
		self.waypoint += 1
	else
		self.position += gap.Unit * step
	end
	self:place()
end

return Hospital
