local ServerStorage = game:GetService("ServerStorage")

local DetailArt = {}

function DetailArt.clone(name, length)
	local assets = ServerStorage:FindFirstChild("DistrictDetails")
	local source = assets and assets:FindFirstChild(name)
	if not source then return end
	local bounds = source:GetAttribute("Bounds")
	if not bounds then return end
	local scale = length / math.max(bounds.X, bounds.Y, bounds.Z)
	local model = source:Clone()
	model:ScaleTo(scale)
	return model, bounds * scale
end

function DetailArt.place(parent, name, floor, length, angle)
	local model, bounds = DetailArt.clone(name, length)
	if not model then return end
	model:PivotTo(CFrame.new(floor + Vector3.yAxis * bounds.Y / 2) * CFrame.Angles(0, angle or 0, 0))
	model.Parent = parent
	return model
end

return DetailArt
