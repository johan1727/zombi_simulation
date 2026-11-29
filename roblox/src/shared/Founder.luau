local Founder = {
	Gold = Color3.fromRGB(255, 190, 80),
	Fabric = Color3.fromRGB(37, 76, 85),
}

local function panel(parent, name, size, color)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.Parent = parent
	return part
end

function Founder.jacket(torso)
	if torso:FindFirstChild("FounderJacket") then return end
	local model = Instance.new("Model")
	model.Name = "FounderJacket"
	model.Parent = torso
	local size = torso.Size
	local function seam(name, width, height, x, y, back, color)
		local detail = panel(model, name, Vector3.new(size.X * width, size.Y * height, 0.07), color)
		local offset = CFrame.new(size.X * x, size.Y * y, (size.Z / 2 + 0.038) * (if back then 1 else -1))
		detail.CFrame = torso.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = torso
		weld.Part1 = detail
		weld.Parent = detail
	end
	for _, back in ipairs({false, true}) do
		seam("Jacket", 0.82, 0.88, 0, 0, back, Founder.Fabric)
		seam("ReflectorLeft", 0.085, 0.85, -0.28, 0, back, Founder.Gold)
		seam("ReflectorRight", 0.085, 0.85, 0.28, 0, back, Founder.Gold)
	end
end

function Founder.plaque(parent, location)
	local sign = panel(parent, "FounderPlaque", Vector3.new(10, 3, 0.2), Founder.Fabric)
	sign.Anchored = true
	sign.CFrame = location
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 48
	surface.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.86)
	label.Position = UDim2.fromScale(0.04, 0.07)
	label.BackgroundTransparency = 1
	label.TextColor3 = Founder.Gold
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = surface
	return label
end

return Founder
