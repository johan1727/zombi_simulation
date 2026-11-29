local Weapons = require(game:GetService("ReplicatedStorage").Shared.Weapons)
local DetailArt = require(script.Parent.DetailArt)
local WeaponArt = require(script.Parent.WeaponArt)

local Survival = {}
Survival.__index = Survival

local chargeCap = 12
local startingCharges = 6

local function detail(parent, name, size, pose, color, anchored)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = pose
	part.Color = color
	part.Anchored = anchored
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Parent = parent
	return part
end

local function arm(player)
	local character = player.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if not hand then return end
	local key = player:GetAttribute("PulseWeapon") or "Pulse"
	local held = character:FindFirstChild("HeldPulse")
	if held and held:GetAttribute("WeaponKey") == key then return end
	if held then held:Destroy() end
	WeaponArt.make(key, hand.CFrame * CFrame.new(0.09, -0.4, -0.49), hand).Parent = character
end

function Survival.weapon(player)
	return Weapons.get(player:GetAttribute("PulseWeapon"))
end

function Survival.hasCharge(player)
	return player:GetAttribute("HasPulse") == true
		and (player:GetAttribute("PulseCharges") or 0) >= Survival.weapon(player).cost
end

function Survival.consume(player)
	if not Survival.hasCharge(player) then return false end
	player:SetAttribute("PulseCharges", player:GetAttribute("PulseCharges") - Survival.weapon(player).cost)
	return true
end

function Survival.refresh(player)
	if player:GetAttribute("HasPulse") then arm(player) end
end

function Survival.reset(player)
	player:SetAttribute("HasPulse", false)
	player:SetAttribute("PulseWeapon", nil)
	player:SetAttribute("PulseCharges", 0)
	player:SetAttribute("GeneratorPart", false)
	local model = player.Character and player.Character:FindFirstChild("HeldPulse")
	if model then model:Destroy() end
end

function Survival.new(parent, pharmacy, shelter, hospital, canLoot, additions)
	local self = setmetatable({ round = 1, disconnected = {}, alternating = {} }, Survival)
	local folder = Instance.new("Folder")
	folder.Name = "SurvivalLoot"
	folder.Parent = parent
	local resources = {
		{ name = "Weapon", site = "Farmacia", verb = "Recoger lanzapulsos", p = pharmacy + Vector3.new(0, 2.4, 4), hue = Color3.fromRGB(84, 188, 213), kind = "weapon" },
		{ name = "BackupWeapon", site = "Refugio", verb = "Recoger lanzapulsos", p = shelter + Vector3.new(4, 2.4, 6), hue = Color3.fromRGB(84, 188, 213), kind = "weapon" },
		{ name = "Battery", site = "Refugio", verb = "Buscar baterías", p = shelter + Vector3.new(-3, 2.4, -10), hue = Color3.fromRGB(249, 185, 85), amount = 5, kind = "battery" },
		{ name = "MedicalBox", site = "Entrada del hospital", verb = "Usar vendas", p = hospital + Vector3.new(0, 2.4, -22), hue = Color3.fromRGB(233, 117, 112), kind = "heal" },
		{ name = "AmbulanceBattery", site = "Junto al hospital", verb = "Buscar baterías", p = Vector3.new(53, 2.4, -2), hue = Color3.fromRGB(249, 185, 85), amount = 4, kind = "battery" },
	}
	for _, item in ipairs(additions or {}) do table.insert(resources, item) end
	for _, resource in ipairs(resources) do
		local parent = resource.parent or folder
		local crate = detail(parent, resource.name, Vector3.new(2.1, 1.1, 1.45), CFrame.new(resource.p), resource.hue, true)
		detail(parent, resource.name .. "Stand", Vector3.new(1.8, 1.77, 1.28), crate.CFrame * CFrame.new(0, -1.45, 0), Color3.fromRGB(52, 67, 75), true)
		local display
		if resource.kind == "weapon" then
			display = WeaponArt.make(resource.weapon or "Pulse", crate.CFrame * CFrame.new(0, 0.16, 0) * CFrame.Angles(0, math.pi / 4, 0))
			display.Name = resource.name .. "Model"
			display.Parent = parent
		else
			display = DetailArt.place(parent, if resource.kind == "generator" then "PowerBox" else "SupplyCrate",
				crate.Position - Vector3.yAxis * 0.52, 2.25)
			if display then
				display.Name = resource.name .. "Model"
				local mesh = display:FindFirstChildWhichIsA("MeshPart")
				if mesh then mesh.Color = resource.hue end
			end
		end
		if display then crate.Transparency = 1 end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = resource.verb
		prompt.ObjectText = resource.site
		prompt.HoldDuration = 0.55
		prompt.MaxActivationDistance = 7
		prompt.Parent = crate
		if resource.parity ~= nil then
			self.alternating[crate] = { stand = parent:FindFirstChild(resource.name .. "Stand"), prompt = prompt, parity = resource.parity, display = display }
		end
		local lastUse = {}
		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not canLoot() or not prompt.Enabled or not root or not humanoid or humanoid.Health <= 0 or (root.Position - crate.Position).Magnitude > 9 then return end
			if resource.kind ~= "weapon" and lastUse[player.UserId] == self.round then return end
			if resource.kind == "weapon" then
				local key = resource.weapon or "Pulse"
				if player:GetAttribute("HasPulse") then
					if (player:GetAttribute("PulseWeapon") or "Pulse") == key then return end
				else
					player:SetAttribute("PulseCharges", math.max(player:GetAttribute("PulseCharges") or 0, startingCharges))
				end
				player:SetAttribute("PulseWeapon", key)
				player:SetAttribute("HasPulse", true)
				arm(player)
			elseif resource.kind == "battery" then
				local charges = player:GetAttribute("PulseCharges") or 0
				if charges >= chargeCap then return end
				player:SetAttribute("PulseCharges", math.min(charges + resource.amount, chargeCap))
			elseif resource.kind == "generator" then
				if player:GetAttribute("GeneratorPart") then return end
				player:SetAttribute("GeneratorPart", true)
			elseif humanoid.Health < humanoid.MaxHealth then
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + 40)
			else
				return
			end
			lastUse[player.UserId] = self.round
		end)
	end
	self:updateCrates()
	return self
end

function Survival:updateCrates()
	for crate, resource in pairs(self.alternating) do
		local available = self.round % 2 == resource.parity
		crate.Transparency = if available and not resource.display then 0 else 1
		resource.stand.Transparency = if available then 0 else 1
		if resource.display then
			for _, piece in resource.display:GetDescendants() do
				if piece:IsA("BasePart") then piece.Transparency = if available then 0 else 1 end
			end
		end
		resource.prompt.Enabled = available
	end
end

function Survival:begin(round, players)
	self.round = round
	self:updateCrates()
	table.clear(self.disconnected)
	for _, player in ipairs(players) do Survival.reset(player) end
end

function Survival:remember(player)
	self.disconnected[player.UserId] = {
		armed = player:GetAttribute("HasPulse") == true,
		weapon = player:GetAttribute("PulseWeapon"),
		charges = player:GetAttribute("PulseCharges") or 0,
		part = player:GetAttribute("GeneratorPart") == true,
	}
end

function Survival:restore(player)
	local stock = self.disconnected[player.UserId]
	if not stock then
		Survival.reset(player)
		return
	end
	self.disconnected[player.UserId] = nil
	player:SetAttribute("PulseWeapon", stock.weapon)
	player:SetAttribute("HasPulse", stock.armed)
	player:SetAttribute("PulseCharges", stock.charges)
	player:SetAttribute("GeneratorPart", stock.part)
end

function Survival.hitsToStop(zombieType, opening)
	return if opening or zombieType == "runner" then 2 else 3
end

return Survival
