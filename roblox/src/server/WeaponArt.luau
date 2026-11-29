local Weapons = require(game:GetService("ReplicatedStorage").Shared.Weapons)

local WeaponArt = {}

local function piece(model, name, size, offset, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(offset)
	part.Color = color
	part.Material = material
	part.Parent = model
	return part
end

function WeaponArt.make(key, pose, hand)
	local weapon = Weapons.get(key)
	local model = Instance.new("Model")
	model.Name = "HeldPulse"
	model:SetAttribute("WeaponKey", key)
	local steel = Color3.fromRGB(47, 57, 66)
	local dark = Color3.fromRGB(26, 32, 38)
	local length = if key == "Arc" then 2.3 elseif key == "Shock" then 0.85 else 1.35
	local housing = piece(model, "Housing", Vector3.new(0.48, 0.39, length), Vector3.new(0, 0.2, -length * 0.19), steel, Enum.Material.Metal)
	piece(model, "Grip", Vector3.new(0.3, 0.53, 0.34), Vector3.new(0, -0.12, 0.16), dark, Enum.Material.Rubber)
	piece(model, "ChargeCell", Vector3.new(0.22, 0.15, length * 0.53), Vector3.new(0, 0.42, -length * 0.15), weapon.color, Enum.Material.Neon)
	if key == "Arc" then
		for _, side in {-1, 1} do
			piece(model, "PulseRail", Vector3.new(0.18, 0.21, 1.28), Vector3.new(side * 0.39, 0.23, -0.94), steel, Enum.Material.Metal)
		end
		piece(model, "Brace", Vector3.new(0.42, 0.24, 0.6), Vector3.new(0, 0.14, 0.91), dark, Enum.Material.Rubber)
	elseif key == "Shock" then
		for _, side in {-1, 1} do
			piece(model, "ShockProng", Vector3.new(0.16, 0.28, 0.41), Vector3.new(side * 0.24, 0.19, -0.67), weapon.color, Enum.Material.Neon)
		end
	end
	local mesh = Instance.new("SpecialMesh")
	mesh.Name = "HyperlaserShell"
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = "rbxassetid://130099641"
	mesh.TextureId = "rbxassetid://130093033"
	mesh.Scale = if key == "Arc" then Vector3.new(0.55, 0.49, 0.92)
		elseif key == "Shock" then Vector3.new(0.52, 0.5, 0.33) else Vector3.one * 0.57
	mesh.VertexColor = if key == "Arc" then Vector3.new(1, 0.78, 0.54)
		elseif key == "Shock" then Vector3.new(0.76, 0.72, 1) else Vector3.one
	mesh.Parent = housing
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0, -length * 0.53 - 0.05)
	muzzle.Parent = housing
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.CFrame = pose * part.CFrame
		part.Anchored = hand == nil
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		if hand then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = hand, part
			weld.Parent = part
		end
	end
	return model
end

return WeaponArt
