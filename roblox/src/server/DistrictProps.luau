local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local CITY_PROPS_PACK = 6370681139

local DistrictProps = {}

local placements = {
	{ asset = "StreetLamp_Small_Var01", x = 15, z = -13, size = 11 },
	{ asset = "MetalBench_01_A", x = 43, z = -12.5, size = 6 },
	{ asset = "Planter_Rectangle_01_A", x = 21, z = -14, size = 4.5 },
	{ asset = "FireHydrant_01_A", x = 47, z = -12, size = 2.6 },
	{ asset = "Garbage_Bin_01", x = -21, z = -13, size = 3.2 },
	{ asset = "MailBox_01_A", x = -45, z = -13, size = 3.4 },
	{ asset = "StreeBarrel_01_A", x = -48, z = -12, size = 2.4 },
	{ asset = "Planter_Rectangle_01_A", x = -39, z = -14, size = 4.5 },
	{ asset = "MetalBench_01_A", x = 87, z = 110, size = 6 },
	{ asset = "MetalBench_01_A", x = 105, z = 110, size = 6 },
	{ asset = "Planter_Rectangle_01_A", x = 86, z = 113, size = 4.5 },
	{ asset = "StreetLamp_Small_Var01", x = 109, z = 114, size = 11 },
}

function DistrictProps.addBuildings(city)
	local templates = ServerStorage:FindFirstChild("ModernKit")
	if not templates then return end
	local out = Instance.new("Folder")
	out.Name = "ModernCityStreetDetails"
	out:SetAttribute("SourceAssetId", 13168370735)
	out.Parent = city
	local yTurn = CFrame.Angles(0, math.pi / 2, 0)
	for _, x in ipairs({ -32, 32 }) do
		local awning = templates.Awning:Clone()
		awning:ScaleTo(0.85)
		awning:PivotTo(CFrame.new(x, 7.35, -14) * yTurn)
		awning.Parent = out
		local balcony = templates.Balcony:Clone()
		balcony:ScaleTo(0.49)
		balcony:PivotTo(CFrame.new(x, 12, -76.6) * yTurn)
		balcony.Parent = out
	end
end

function DistrictProps.add(city)
	local ok, package = pcall(InsertService.LoadAsset, InsertService, CITY_PROPS_PACK)
	if not ok or not package then
		warn("Pandemia: Roblox City Props Pack unavailable")
		return
	end
	local catalog = package:FindFirstChild("City Props Pack")
	if not catalog then
		package:Destroy()
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "RobloxCityProps"
	folder:SetAttribute("SourceAssetId", CITY_PROPS_PACK)
	folder.Parent = city
	for _, placement in ipairs(placements) do
		local source = catalog:FindFirstChild(placement.asset)
		if not source or not source:IsA("Model") then continue end
		local prop = source:Clone()
		for _, item in ipairs(prop:GetDescendants()) do
			if item:IsA("LuaSourceContainer") or item:IsA("ProximityPrompt") or item:IsA("Sound") then
				item:Destroy()
			elseif item:IsA("BasePart") then
				item.Anchored = true
				item.CanCollide = false
				item.CanTouch = false
				item.CanQuery = false
			end
		end
		local originalSize = prop:GetExtentsSize()
		local largest = math.max(originalSize.X, originalSize.Y, originalSize.Z)
		if largest > 0 then
			prop:ScaleTo(prop:GetScale() * placement.size / largest)
			local bounds, size = prop:GetBoundingBox()
			local center = Vector3.new(placement.x, size.Y / 2 + 0.23, placement.z)
			prop:PivotTo(prop:GetPivot() + (center - bounds.Position))
			prop.Parent = folder
		else
			prop:Destroy()
		end
	end
	package:Destroy()
end

return DistrictProps
