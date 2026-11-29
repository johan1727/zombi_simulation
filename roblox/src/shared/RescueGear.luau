local RescueGear = {}

local yellow = Color3.fromRGB(255, 188, 81)
local navy = Color3.fromRGB(39, 70, 84)

local function piece(model, name, root, size, position, color, shape)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = root.CFrame * CFrame.new(position)
	part.Color = color
	part.Shape = shape or Enum.PartType.Block
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, part
	weld.Parent = part
	return part
end

function RescueGear.backpack(model, torso, color)
	local size = torso.Size
	local back = size.Z / 2
	piece(model, "Mochila", torso, Vector3.new(size.X * 0.72, size.Y * 0.8, 0.53),
		Vector3.new(0, 0.08, back + 0.26), color)
	piece(model, "Bolsillo", torso, Vector3.new(size.X * 0.57, size.Y * 0.3, 0.13),
		Vector3.new(0, -0.13, back + 0.56), color:Lerp(Color3.new(1, 1, 1), 0.22))
end

function RescueGear.outfit(character)
	if character:FindFirstChild("RescueGear") then return end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local head = character:FindFirstChild("Head")
	if not torso or not head then return end
	local model = Instance.new("Model")
	model.Name = "RescueGear"
	model.Parent = character
	RescueGear.backpack(model, torso, navy)
	local front = -torso.Size.Z / 2
	piece(model, "Chaleco", torso, Vector3.new(torso.Size.X * 0.77, torso.Size.Y * 0.68, 0.14), Vector3.new(0, -0.03, front - 0.07), navy)
	piece(model, "Banda reflectante", torso, Vector3.new(torso.Size.X * 0.74, 0.14, 0.05), Vector3.new(0, -0.07, front - 0.16), yellow)
	piece(model, "Casco", head, Vector3.new(head.Size.X * 1.18, head.Size.Y * 0.62, head.Size.Z * 1.2),
		Vector3.new(0, head.Size.Y * 0.39, 0), yellow, Enum.PartType.Ball)
end

return RescueGear
