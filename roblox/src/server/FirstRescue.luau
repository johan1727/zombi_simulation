local ServerStorage = game:GetService("ServerStorage")
local RescueGear = require(game:GetService("ReplicatedStorage").Shared.RescueGear)

local FirstRescue = {}
FirstRescue.__index = FirstRescue

local pharmacy = Vector2.new(32, -12)
local shelter = Vector2.new(-32, -12)
local route = { Vector2.new(43, -12), Vector2.new(43, 2), Vector2.new(-32, 2), shelter }
local threatPosition = Vector2.new(38, 2)

local function place(entity, point)
	entity.x, entity.z = point.X, point.Y
	local position = Vector3.new(point.X, entity.rootHeight, point.Y)
	entity.part.CFrame = CFrame.lookAt(position, position + Vector3.zAxis)
end

local function near(player, x, z, radius)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then return false end
	return (root.Position - Vector3.new(x, 2.5, z)).Magnitude <= radius
end

local function interactAt(parent, name, position, object, action)
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Size = Vector3.one
	anchor.Position = position
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Parent = parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = object
	prompt.ActionText = action
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 9
	prompt.HoldDuration = 0.2
	prompt.Parent = anchor
	return prompt
end

function FirstRescue.attachRig(entity)
	local template = ServerStorage:FindFirstChild("RescueRig")
	if not template then return end
	local rig = template:Clone()
	for _, item in ipairs(rig:GetDescendants()) do
		if item:IsA("AnimationConstraint") then
			local parentArmature, limbArmature = item.Attachment0, item.Attachment1
			if parentArmature and limbArmature then
				local joint = Instance.new("Motor6D")
				joint.Name = item.Name
				joint.Part0 = parentArmature.Parent
				joint.Part1 = limbArmature.Parent
				joint.C0, joint.C1 = parentArmature.CFrame, limbArmature.CFrame
				joint.Parent = item.Parent
			end
			item:Destroy()
		elseif item:IsA("WrapTarget") or item:IsA("WrapLayer") or item:IsA("BallSocketConstraint") or item:IsA("NoCollisionConstraint") then
			item:Destroy()
		end
	end
	local pivot = rig:GetPivot()
	local bounds, size = rig:GetBoundingBox()
	entity.r15 = rig
	entity.r15Height = pivot.Position.Y - bounds.Position.Y + size.Y / 2 + 0.32
	local torso = rig:FindFirstChild("UpperTorso")
	if torso and entity.id % 3 == 0 then
		local bag = Instance.new("Model")
		bag.Name = "CivilianBackpack"
		bag.Parent = rig
		RescueGear.backpack(bag, torso, Color3.fromRGB(96, 78, 61))
		entity.backpack = bag
	end
	rig.Parent = entity.part
end

function FirstRescue.renderRig(entity, hidden, shirt, skin)
	local rig = entity.r15
	rig:PivotTo(entity.part.CFrame * CFrame.new(0, entity.r15Height - entity.rootHeight, 0))
	local show = not hidden
	if entity.part:GetAttribute("R15Visible") == show and entity.r15Health == entity.health and entity.r15Variant == entity.zombieType then return end
	entity.part:SetAttribute("R15Visible", show)
	entity.r15Health = entity.health
	entity.r15Variant = entity.zombieType
	local infected = entity.health == "zombie"
	if entity.backpack then
		for _, part in ipairs(entity.backpack:GetChildren()) do part.Transparency = if show and not infected then 0 else 1 end
	end
	for _, item in ipairs(rig:GetChildren()) do
		if not item:IsA("BasePart") or item.Name == "HumanoidRootPart" then continue end
		item.Transparency = if show then 0 else 1
		if item.Name:find("Torso") or item.Name:find("UpperArm") then
			item.Color = if infected then (if entity.zombieType == "runner" then Color3.fromRGB(137, 60, 73) else Color3.fromRGB(90, 60, 83)) else shirt
		elseif item.Name:find("Leg") or item.Name:find("Foot") then
			item.Color = Color3.fromRGB(32, 45, 58)
		else
			item.Color = if infected then Color3.fromRGB(123, 161, 104) else skin
		end
	end
end

function FirstRescue.new(city, civilian, threat, render)
	local self = setmetatable({}, FirstRescue)
	self.civilian = civilian
	self.threat = threat
	self.render = render
	FirstRescue.attachRig(civilian)
	FirstRescue.attachRig(threat)
	local sites = Instance.new("Folder")
	sites.Name = "FirstRescue"
	sites.Parent = city
	self.sites = sites
	self.civilianPrompt = interactAt(sites, "PharmacyRescue", Vector3.new(pharmacy.X, 2.3, pharmacy.Y), "Alma", "Acompañar al refugio")
	self.shelterPrompt = interactAt(sites, "ShelterRescue", Vector3.new(shelter.X, 2.3, shelter.Y), "Alma", "Poner a salvo")
	self.civilianPrompt.Triggered:Connect(function(player) self:interact(player) end)
	self.shelterPrompt.Triggered:Connect(function(player) self:interact(player) end)
	self:setStage(0)
	place(civilian, pharmacy)
	civilian.part:SetAttribute("RescueWait", true)
	render(civilian)
	return self
end

function FirstRescue:setStage(stage)
	self.stage = stage
	self.sites:SetAttribute("Stage", stage)
	self.civilianPrompt.Enabled = stage == 2
	self.shelterPrompt.Enabled = stage == 4
	self.civilian.part:SetAttribute("RescueWait", stage == 1 or stage == 2)
end

function FirstRescue:start()
	self.waypoint = 1
	place(self.civilian, pharmacy)
	place(self.threat, threatPosition)
	self.threat.health, self.threat.zombieType = "zombie", "slow"
	self.render(self.civilian)
	self.render(self.threat)
	self:setStage(1)
end

function FirstRescue:interact(player)
	if self.stage == 2 and near(player, pharmacy.X, pharmacy.Y, 12) then
		self:setStage(3)
		return true
	elseif self.stage == 4 and near(player, shelter.X, shelter.Y, 12) then
		self.civilian.health = "rescued"
		self.render(self.civilian)
		self:setStage(5)
		return true
	end
	return false
end

function FirstRescue:step(elapsed, move, avatars, agents)
	if self.stage == 1 and self.threat.health == "eliminated" then
		self:setStage(2)
	elseif self.stage == 1 and os.clock() >= (self.threat.staggerUntil or 0) then
		local best = 17
		local target, victim
		for role, humanoid in pairs(avatars) do
			local agent = agents[role]
			local distance = (Vector2.new(agent.x - self.threat.x, agent.z - self.threat.z)).Magnitude
			if distance < best and agent.elevation <= 6 then
				target, victim, best = agent, humanoid, distance
			end
		end
		if target and best < 4 then
			if elapsed >= (self.threat.nextAttack or 0) then
				self.threat.nextAttack = elapsed + 1.5
				victim:TakeDamage(16)
			end
		elseif target then
			move(self.threat, math.clamp(target.x, 34, 46), math.clamp(target.z, 0, 4), 5)
			self.render(self.threat)
		end
	elseif self.stage == 3 then
		local point = route[self.waypoint]
		move(self.civilian, point.X, point.Y, 13)
		self.render(self.civilian)
		if (Vector2.new(self.civilian.x, self.civilian.z) - point).Magnitude < 1.25 then
			self.waypoint += 1
			if self.waypoint > #route then self:setStage(4) end
		end
	end
end

function FirstRescue:reserves(entity)
	return entity == self.civilian or entity == self.threat
end

return FirstRescue
