local DetailArt = require(script.Parent.DetailArt)
local ServerStorage = game:GetService("ServerStorage")

local District = {}
District.__index = District

local navy = Color3.fromRGB(38, 57, 68)
local concrete = Color3.fromRGB(117, 136, 137)
local mint = Color3.fromRGB(126, 233, 186)
local amber = Color3.fromRGB(250, 193, 107)
local pavement = Enum.Material.Concrete

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function part(parent, name, size, position, color, material, visible, solid)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = if typeof(position) == "CFrame" then position else CFrame.new(position)
	p.Color = color
	p.Material = material or pavement
	p.Anchored = true
	p.CanCollide = solid ~= false
	p.CanTouch = false
	p.CanQuery = p.CanCollide
	p.Transparency = if visible == false then 1 else 0
	p.Parent = parent
	return p
end

local function label(parent, position, text, accent)
	local plaque = part(parent, "Sign", Vector3.new(19, 2.8, 0.3), position, navy, Enum.Material.Metal, true, false)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.Parent = plaque
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.Text = text
	textLabel.TextColor3 = accent
	textLabel.TextScaled = true
	textLabel.Font = Enum.Font.GothamBold
	textLabel.Parent = surface
	return plaque
end

local function lamp(parent, position, color, range)
	local glow = part(parent, "Lamp", Vector3.new(1.7, 0.2, 1.7), position, color, Enum.Material.Neon, true, false)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, range or 15, 1.45
	light.Parent = glow
	return light
end

local function template(parent, folder, name, pose, scale)
	local source = ServerStorage:FindFirstChild(folder)
	source = source and source:FindFirstChild(name)
	if not source then return end
	local prop = source:Clone()
	prop:ScaleTo(scale or 1)
	prop:PivotTo(pose)
	prop.Parent = parent
	return prop
end

local function shell(parent, center, width, depth, height, color, openRoof)
	part(parent, "Floor", Vector3.new(width, 0.5, depth), center + Vector3.new(0, 0.2, 0), navy)
	if not openRoof then part(parent, "Roof", Vector3.new(width, 0.55, depth), center + Vector3.new(0, height, 0), navy) end
	for _, side in ipairs({-1, 1}) do
		part(parent, "SideWall", Vector3.new(0.8, height, depth), center + Vector3.new(side * width / 2, height / 2, 0), color)
		for _, face in ipairs({-1, 1}) do
			local span = (width - 10) / 2
			part(parent, "Facade", Vector3.new(span, height, 0.7),
				center + Vector3.new(side * (5 + span / 2), height / 2, face * depth / 2), color)
		end
	end
end

local function linkedRamp(parent, name, from, to, width)
	local rise = to - from
	local axis = rise.Unit
	local cross = Vector3.yAxis:Cross(axis).Unit
	local up = axis:Cross(cross)
	local slope = CFrame.fromMatrix(from:Lerp(to, 0.5) - up * 0.2, cross, up, axis)
	return part(parent, name, Vector3.new(width, 0.4, rise.Magnitude + 0.5), slope, concrete)
end

local function stair(parent, name, start, direction, rise, count, width)
	for i = 1, count do
		local position = start + direction * (i - 0.5) + Vector3.yAxis * (rise * i / count / 2)
		local pose = CFrame.lookAlong(position, direction)
		part(parent, name, Vector3.new(width, rise * i / count, 1.02), pose, concrete)
	end
end

local function car(parent, position, color, variant)
	local visual = DetailArt.place(parent, variant or "Sedan", position, 8.5, math.pi / 2)
	if visual then
		local wide = variant == "Van"
		part(parent, "CarBody", Vector3.new(8.15, 1.55, if wide then 3.95 else 3.4),
			position + Vector3.new(0, 1.15, 0), color, Enum.Material.Metal, false, true)
		part(parent, "CarCabin", Vector3.new(if wide then 6.2 else 4.4, if wide then 1.66 else 0.95, 3.16),
			position + Vector3.new(-0.3, if wide then 2.55 else 2.0, 0), color, Enum.Material.Metal, false, true)
		return
	end
	part(parent, "CarBody", Vector3.new(7.5, 2.4, 4), position + Vector3.new(0, 1.55, 0), color, Enum.Material.Metal)
	part(parent, "CarCabin", Vector3.new(4.3, 1.65, 3.65), position + Vector3.new(-0.3, 3.15, 0),
		Color3.fromRGB(69, 110, 128), Enum.Material.Glass)
	for _, x in ipairs({-2.4, 2.4}) do
		for _, z in ipairs({-2, 2}) do
			local wheel = part(parent, "Wheel", Vector3.new(0.52, 1.8, 1.8), CFrame.new(position + Vector3.new(x, 0.94, z))
				* CFrame.Angles(0, math.pi / 2, 0), navy, Enum.Material.Rubber, true, false)
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
end

local function marker(parent, name, position)
	return part(parent, name, Vector3.one, position, navy, nil, false, false)
end

local function prompt(anchor, title, action, callback)
	local p = Instance.new("ProximityPrompt")
	p.ObjectText = title
	p.ActionText = action
	p.HoldDuration = 0.35
	p.MaxActivationDistance = 8
	p.RequiresLineOfSight = false
	p.Parent = anchor
	p.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and (root.Position - anchor.Position).Magnitude <= 10 then
			callback(player, root)
		end
	end)
	return p
end

local function cart(parent, origin)
	part(parent, "CartBasket", Vector3.new(2.25, 0.9, 2.65), origin + Vector3.new(0, 1.38, 0), concrete, Enum.Material.Metal)
	part(parent, "CartHandle", Vector3.new(2.35, 0.12, 0.14), origin + Vector3.new(0, 2.05, 1.5), mint, Enum.Material.Metal)
	for _, x in ipairs({-0.8, 0.8}) do
		for _, z in ipairs({-1, 1}) do
			local wheel = part(parent, "CartWheel", Vector3.one * 0.37, origin + Vector3.new(x, 0.42, z),
				navy, Enum.Material.Rubber, true, false)
			wheel.Shape = Enum.PartType.Ball
		end
	end
end

local function destination(root, target)
	local avatar = root.Parent
	avatar:PivotTo(target.CFrame + Vector3.new(0, 2.7, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

function District.replaces(x, z)
	return (x == 96 and (z == -32 or z == 32 or z == 96))
		or (x == 160 and (z == -32 or z == 32))
end

function District.new(city, half)
	local self = setmetatable({ resources = {} }, District)
	local area = Instance.new("Folder")
	area.Name = "DistritoEste"
	area.Parent = city
	self.area = area
	local function supply(parent, name, site, action, point, kind, amount, parity, weapon)
		table.insert(self.resources, {
			name = name, site = site, verb = action, p = point, kind = kind, amount = amount, parity = parity, weapon = weapon,
			parent = parent, hue = if kind == "heal" then Color3.fromRGB(234, 112, 90) else amber,
		})
	end

	label(area, Vector3.new(66, 5.4, 6), "DISTRITO ESTE  →", mint)
	local garage = model(area, "Estacionamiento")
	local g = Vector3.new(96, 0, -32)
	for level = 0, 2 do
		local y = level * 8
		if level == 0 then
			part(garage, "Deck", Vector3.new(38, 0.45, 38), g + Vector3.new(0, y, 0), concrete)
		else
			-- The central opening lets the ramp pass through the deck.
			for _, side in ipairs({-1, 1}) do
				part(garage, "Deck", Vector3.new(12, 0.45, 38), g + Vector3.new(side * 13, y, 0), concrete)
			end
			for _, side in ipairs({-1, 1}) do
				part(garage, "Landing", Vector3.new(14, 0.45, 7), g + Vector3.new(0, y, side * 15.5), concrete)
			end
		end
		for _, x in ipairs({-17.5, 17.5}) do
			part(garage, "Rail", Vector3.new(0.6, 2.65, 37), g + Vector3.new(x, y + 1.55, 0), navy, Enum.Material.Metal)
		end
		for _, z in ipairs({-18.3, 18.3}) do
			if level > 0 then
				part(garage, "Rail", Vector3.new(36, 2.65, 0.55), g + Vector3.new(0, y + 1.55, z), navy, Enum.Material.Metal)
			end
		end
		for _, x in ipairs({-13, 13}) do
			car(garage, g + Vector3.new(x, y + 0.25, -4), if level % 2 == 0 then Color3.fromRGB(135, 82, 65) else Color3.fromRGB(68, 98, 128), if x > 0 and level ~= 1 then "Van" else "Sedan")
			lamp(garage, g + Vector3.new(x, y + 6.7, 10), amber, 12)
		end
	end
	linkedRamp(garage, "RampOne", g + Vector3.new(-3.5, 0.24, 12.5), g + Vector3.new(-3.5, 8.24, -12.5), 6)
	linkedRamp(garage, "RampTwo", g + Vector3.new(3.5, 8.24, -12.5), g + Vector3.new(3.5, 16.24, 12.5), 6)
	label(garage, g + Vector3.new(0, 5.7, 19.25), "ESTACIONAMIENTO", amber)
	label(garage, g + Vector3.new(0, 20, -11.6), "MIRADOR", mint)
	template(garage, "ModernKit", "Awning", CFrame.new(g + Vector3.new(-11, 6.3, 19)), 0.7)
	supply(garage, "GarageBattery", "Estacionamiento PB", "Buscar baterías", g + Vector3.new(-12, 2.35, 11), "battery", 5, 1)
	supply(garage, "RoofBattery", "Estacionamiento azotea", "Buscar baterías", g + Vector3.new(12, 18.35, 11), "battery", 5, 0)

	supply(garage, "ArcWeapon", "Azotea del estacionamiento", "Equipar arco de pulsos",
		g + Vector3.new(-12, 18.35, 10), "weapon", nil, nil, "Arc")
	DetailArt.place(garage, "Warning", g + Vector3.new(-17, 1.6, 11), 3, math.pi / 2)

	marker(garage, "MapMarker", g)
	local market = model(area, "Supermercado")
	local m = Vector3.new(96, 0, 32)
	shell(market, m, 37, 33, 9, Color3.fromRGB(113, 151, 142))
	label(market, m + Vector3.new(0, 7.3, 17), "MERCADO", mint)
	template(market, "ModernKit", "Awning", CFrame.new(m + Vector3.new(0, 6.05, 17.8)), 0.78)
	for _, x in ipairs({-12, 12}) do
		for _, z in ipairs({-6, 0, 6}) do
			template(market, "StoreInteriors", "Shelf", CFrame.new(m + Vector3.new(x, 2.48, z)) * CFrame.Angles(0, math.pi / 2, 0), 1.04)
		end
	end
	for _, x in ipairs({-12.5, -9.5, 10.5}) do
		cart(market, m + Vector3.new(x, 0.25, 12))
	end
	local fridge = DetailArt.place(market, "Fridge", m + Vector3.new(12.5, 0.45, -13.6), 5.6)
	part(market, "Freezer", Vector3.new(4.45, 5.6, 2.9), m + Vector3.new(12.5, 3.25, -13.6), navy, Enum.Material.Metal, fridge == nil)
	DetailArt.place(market, "Checkout", m + Vector3.new(-7, 0.45, 12), 4.8)
	DetailArt.place(market, "Display", m + Vector3.new(13.5, 0.45, 10.5), 4.1)
	for i = 0, 2 do
		DetailArt.place(market, "Package", m + Vector3.new(-10.5 - i * 2, 0.45, -13.6 + i % 2), 1.8 + i * 0.2, i * 0.4)
	end
	lamp(market, m + Vector3.new(0, 8.25, 2), mint, 25)
	self.marketFront = part(market, "FrontShutter", Vector3.new(9.8, 7.2, 0.8), m + Vector3.new(0, 3.8, 16.6), navy, Enum.Material.Metal)
	self.marketRear = part(market, "LoadingShutter", Vector3.new(9.8, 7.2, 0.8), m + Vector3.new(0, 3.8, -16.6), navy, Enum.Material.Metal)
	self.loadingPrompt = prompt(self.marketRear, "Muelle de carga", "Forzar la cortina", function()
		self:setShutter(self.marketRear, false)
	end)
	self.loadingPrompt.HoldDuration = 1.4
	template(market, "StoreInteriors", "SupplyBox", CFrame.new(m + Vector3.new(7, 0.9, -17.5)), 1.13)
	supply(market, "MarketBandages", "Mercado", "Usar vendas", m + Vector3.new(8, 2.4, -6), "heal")

	marker(market, "MapMarker", m)
	local apartment = model(area, "Apartamentos")
	local a = Vector3.new(160, 0, 32)
	shell(apartment, a, 36, 34, 9, Color3.fromRGB(129, 118, 106), true)
	part(apartment, "RoofDeckWest", Vector3.new(22, 0.45, 34), a + Vector3.new(-7, 9.3, 0), concrete)
	part(apartment, "RoofDeckEast", Vector3.new(8, 0.45, 34), a + Vector3.new(14, 9.3, 0), concrete)
	part(apartment, "RoofBridge", Vector3.new(7, 0.45, 13), a + Vector3.new(7, 9.3, -10.5), concrete)
	for _, x in ipairs({3.75, 10.25}) do
		part(apartment, "StairGuard", Vector3.new(0.42, 2.55, 17), a + Vector3.new(x, 10.8, 5), navy, Enum.Material.Metal)
	end
	stair(apartment, "InteriorStair", a + Vector3.new(7, 0.4, 12), -Vector3.zAxis, 9.12, 17, 5.5)
	stair(apartment, "ServiceStair", a + Vector3.new(-22, 0, 14), -Vector3.zAxis, 9.5, 16, 6)
	part(apartment, "RoofLanding", Vector3.new(12, 0.55, 5), a + Vector3.new(-19.5, 9.25, -4.5), concrete)
	for _, x in ipairs({-11, 11}) do
		label(apartment, a + Vector3.new(x, 3.4, 17.45), if x < 0 then "101" else "102", amber)
		template(apartment, "ModernKit", "Balcony", CFrame.new(a + Vector3.new(x, 8, 17.4)), 0.52)
	end
	label(apartment, a + Vector3.new(0, 7.4, 17.55), "APARTAMENTOS", amber)
	label(apartment, a + Vector3.new(-12, 13, -5), "SALIDA POR ESCALERA", mint)
	for _, edge in ipairs({-16, 16}) do
		part(apartment, "RoofRail", Vector3.new(34, 2.4, 0.48), a + Vector3.new(0, 10.7, edge), navy, Enum.Material.Metal)
	end
	if DetailArt.place(apartment, "Sofa", a + Vector3.new(-12.6, 0.45, -7.5), 6.6, math.pi / 2) then
		part(apartment, "SofaCollider", Vector3.new(3.8, 1.8, 6), a + Vector3.new(-12.6, 1.35, -7.5), navy, nil, false)
	end
	DetailArt.place(apartment, "Fridge", a + Vector3.new(-13.8, 0.45, 5.8), 5.5, math.pi / 2)
	DetailArt.place(apartment, "Package", a + Vector3.new(14, 9.53, 12), 2.4, 0.5)
	lamp(apartment, a + Vector3.new(-10, 7.45, -5), amber, 15)
	self.neighborStart = marker(apartment, "NeighborStart", a + Vector3.new(13, 9.6, 2))
	self.neighborEnd = marker(apartment, "NeighborExit", a + Vector3.new(-15, 9.6, -4.5))
	self.neighborWaypoints = {
		marker(apartment, "NeighborEastBridge", a + Vector3.new(13, 9.6, -9)),
		marker(apartment, "NeighborWestBridge", a + Vector3.new(-15, 9.6, -9)),
		self.neighborEnd,
	}
	self.neighborPrompt = prompt(self.neighborStart, "Vecino en la azotea", "Guiar a la escalera", function()
		if self.neighborStage == 1 then
			self.neighborWaypoint = 1
			self:setNeighbor(2)
		end
	end)
	self.exitPrompt = prompt(self.neighborEnd, "Salida de servicio", "Poner a salvo", function()
		if self.neighborStage ~= 3 then return end
		self.neighbor.health = "rescued"
		self.render(self.neighbor)
		self:setNeighbor(4)
	end)
	self:setNeighbor(0)

	marker(apartment, "MapMarker", a)
	local workshop = model(area, "TallerGasolinera")
	local w = Vector3.new(160, 0, -32)
	shell(workshop, w, 34, 28, 8, Color3.fromRGB(130, 112, 91))
	label(workshop, w + Vector3.new(0, 6.9, 14.5), "TALLER · ESTACIÓN", amber)
	car(workshop, w + Vector3.new(-11, 0.3, -4), Color3.fromRGB(78, 116, 139), "Van")
	local pump = part(workshop, "FuelPump", Vector3.new(2.2, 4.5, 1.35), w + Vector3.new(8, 2.35, 16.9), navy, Enum.Material.Metal)
	local pumpShell = DetailArt.place(workshop, "PowerBox", w + Vector3.new(8, 0.32, 16.9), 4.35)
	if pumpShell then
		pump.Transparency = 1
		pump.Size = Vector3.new(4.18, 4.26, 1.7)
	end
	local pumpFace = w + Vector3.new(8, 0, 17.9)
	part(workshop, "PumpDisplay", Vector3.new(2.1, 0.65, 0.18), pumpFace + Vector3.new(0, 3.7, 0),
		Color3.fromRGB(69, 190, 162), Enum.Material.Neon, true, false)
	local hose = {
		pumpFace + Vector3.new(1.5, 3.1, 0),
		pumpFace + Vector3.new(1.95, 2.5, 0.3),
		pumpFace + Vector3.new(1.98, 0.85, 0.3),
		pumpFace + Vector3.new(1.35, 0.75, 0.4),
		pumpFace + Vector3.new(0.96, 1.75, 0.43),
	}
	for i = 1, #hose - 1 do
		local from, to = hose[i], hose[i + 1]
		part(workshop, "FuelHose", Vector3.new(0.15, 0.15, (to - from).Magnitude + 0.12),
			CFrame.lookAt(from:Lerp(to, 0.5), to), navy, Enum.Material.Rubber, true, false)
	end
	part(workshop, "Nozzle", Vector3.new(0.35, 0.75, 0.3), hose[#hose] + Vector3.yAxis * 0.28,
		Color3.fromRGB(182, 75, 54), Enum.Material.Metal, true, false)
	part(workshop, "ConcreteIsland", Vector3.new(5, 0.28, 3), w + Vector3.new(8, 0.3, 16.9), concrete)
	label(workshop, w + Vector3.new(8, 5.8, 18.1), "COMBUSTIBLE", amber)
	lamp(workshop, pump.Position + Vector3.new(0, 2.3, 0), amber)
	part(workshop, "PumpCanopy", Vector3.new(15, 0.48, 8), w + Vector3.new(8, 7.1, 19.1), navy)
	for _, side in ipairs({-1, 1}) do
		part(workshop, "CanopyPost", Vector3.new(0.65, 7.1, 0.65), w + Vector3.new(8 + side * 6, 3.55, 19.6), concrete)
	end
	template(workshop, "StoreInteriors", "SupplyBox", CFrame.new(w + Vector3.new(10, 0.9, -7)), 1.08)
	supply(workshop, "GeneratorPart", "Taller", "Recoger pieza del generador", w + Vector3.new(8, 2.4, -6), "generator")
	supply(workshop, "WorkshopBattery", "Taller", "Buscar baterías", w + Vector3.new(-6, 2.45, 6), "battery", 4)
	supply(workshop, "ShockWeapon", "Taller", "Equipar emisor de choque",
		w + Vector3.new(-10, 2.4, -9.5), "weapon", nil, nil, "Shock")

	local generator = part(area, "Generator", Vector3.new(3.1, 2.1, 1.85), Vector3.new(-21, 1.25, -12), navy, Enum.Material.Metal)
	self.generatorLight = lamp(area, generator.Position + Vector3.new(0, 1.16, 0), amber)
	self.generator = prompt(generator, "Generador del refugio", "Instalar pieza", function(player)
		if not self.active or self.area:GetAttribute("GeneratorOn") or player:GetAttribute("GeneratorPart") ~= true then return end
		player:SetAttribute("GeneratorPart", false)
		self:setGenerator(true)
	end)
	self:setGenerator(false)

	marker(workshop, "MapMarker", w)
	local park = model(area, "ParqueParada")
	local p = Vector3.new(96, 0, 96)
	part(park, "Lawn", Vector3.new(39, 0.45, 38), p + Vector3.new(0, 0.18, 0), Color3.fromRGB(84, 117, 89), Enum.Material.Grass)
	part(park, "Path", Vector3.new(5, 0.18, 38), p + Vector3.new(0, 0.5, 0), concrete)
	for _, x in ipairs({-13, 13}) do
		for _, z in ipairs({-12, 4}) do
			local position = p + Vector3.new(x, 0.42, z)
			local tree = DetailArt.place(park, "Tree", position, 11, (x + z) * 0.053)
			part(park, "Trunk", Vector3.new(1.2, 6, 1.2), position + Vector3.yAxis * 3, Color3.fromRGB(102, 78, 59), Enum.Material.Wood, tree == nil)
			if not tree then
				local leaves = part(park, "Canopy", Vector3.new(6, 6, 6), position + Vector3.yAxis * 7, Color3.fromRGB(91, 143, 107), Enum.Material.Grass, true, false)
				leaves.Shape = Enum.PartType.Ball
			end
		end
	end
	local stop = p + Vector3.new(0, 0, 18)
	part(park, "ShelterRoof", Vector3.new(12, 0.45, 5), stop + Vector3.new(0, 5.2, 0), navy, Enum.Material.Metal)
	for _, x in ipairs({-5.6, 5.6}) do
		part(park, "Post", Vector3.new(0.42, 5.3, 0.42), stop + Vector3.new(x, 2.6, -1.9), navy, Enum.Material.Metal)
	end
	label(park, stop + Vector3.new(0, 6.55, 0.7), "PARADA · PUNTO DE REUNIÓN", mint)
	for _, x in ipairs({-8.5, 8.5}) do
		DetailArt.place(park, "Bench", stop + Vector3.new(x, 0.42, -4), 5.8)
		DetailArt.place(park, "Bin", stop + Vector3.new(x * 1.55, 0.42, -4), 2.65)
	end
	local rally = marker(park, "Rally", stop + Vector3.new(0, 2.7, 0))
	self.rallyPrompt = prompt(rally, "Parada de autobús", "Reunir civiles", function(player)
		if self.active and self.rally then self.rally(player, rally.Position) end
	end)

	marker(park, "MapMarker", p)
	local tunnel = model(area, "TunelDeServicio")
	local start = Vector3.new(96, -8.5, 104)
	local bend = Vector3.new(0, -8.5, 104)
	local finish = Vector3.new(0, -8.5, half - 55)
	for _, run in ipairs({{start, bend, true}, {bend, finish, false}}) do
		local from, to, horizontal = run[1], run[2], run[3]
		local midpoint = from:Lerp(to, 0.5)
		local length = (to - from).Magnitude + 7
		part(tunnel, "TunnelFloor", if horizontal then Vector3.new(length, 0.55, 8) else Vector3.new(8, 0.55, length), midpoint, concrete)
		-- Leave the inside corner open between the two corridors.
		for _, side in ipairs({-1, 1}) do
			local span = (to - from).Magnitude - 5
			local offset = if horizontal then Vector3.new(2.5, 3, side * 4.25) else Vector3.new(side * 4.25, 3, 2.5)
			part(tunnel, "TunnelWall", if horizontal then Vector3.new(span, 6, 0.5) else Vector3.new(0.5, 6, span), midpoint + offset, navy)
		end
		for i = 0, math.floor((to - from).Magnitude / 20) do
			local loc = from:Lerp(to, math.min(1, (i * 20 + 5) / (to - from).Magnitude)) + Vector3.yAxis * 5
			lamp(tunnel, loc, amber, 18)
		end
	end
	DetailArt.place(tunnel, "Warning", start + Vector3.new(-4, 2.45, -3.85), 2.4)
	DetailArt.place(tunnel, "PowerBox", bend + Vector3.new(2.7, 0.27, -7), 2.2, math.pi / 2)
	DetailArt.place(tunnel, "Package", finish + Vector3.new(-2.5, 0.27, 4), 1.45)
	local topStart = part(tunnel, "ParkHatch", Vector3.new(3.4, 0.48, 3.4), Vector3.new(100, 0.48, 105), navy, Enum.Material.Metal)
	local topFinish = part(tunnel, "ConvoyHatch", Vector3.new(3.4, 0.48, 3.4), Vector3.new(0, 0.48, half - 55), navy, Enum.Material.Metal)
	marker(tunnel, "MapMarker", topStart.Position)
	label(tunnel, topStart.Position + Vector3.new(0, 3.1, -1.5), "TÚNEL AL CONVOY", amber)
	local lowStart = marker(tunnel, "ParkLadder", start + Vector3.new(0, 0.55, 0))
	local lowFinish = marker(tunnel, "ConvoyLadder", finish + Vector3.new(0, 0.55, 0))
	prompt(topStart, "Túnel de servicio", "Bajar", function(_, root) destination(root, lowStart) end)
	prompt(topFinish, "Túnel de servicio", "Bajar", function(_, root) destination(root, lowFinish) end)
	prompt(lowStart, "Salida al parque", "Subir", function(_, root) destination(root, topStart) end)
	prompt(lowFinish, "Salida al convoy", "Subir", function(_, root) destination(root, topFinish) end)

	self:begin(1)
	self:finish()
	return self
end

function District:setGenerator(on)
	self.area:SetAttribute("GeneratorOn", on)
	self.generator.Enabled = not on
	self.generatorLight.Color = if on then mint else amber
end

function District:setNeighbor(stage)
	self.neighborStage = stage
	self.neighborPrompt.Enabled = stage == 1
	self.exitPrompt.Enabled = stage == 3
end

local function placeNeighbor(self, point)
	local actor = self.neighbor
	actor.x, actor.z, actor.elevation = point.X, point.Z, point.Y
	self.render(actor)
end

function District:attach(actor, render)
	self.neighbor, self.render = actor, render
	placeNeighbor(self, self.neighborStart.Position)
end

function District:setShutter(door, closed)
	door.CanCollide = closed
	door.CanQuery = closed
	door.Transparency = if closed then 0 else 1
	if door == self.marketRear then self.loadingPrompt.Enabled = closed end
end

function District:begin(round)
	self.active = true
	self.rallyPrompt.Enabled = true
	self:setGenerator(false)
	for index, door in ipairs({self.marketFront, self.marketRear}) do
		self:setShutter(door, index == round % 2 + 1)
	end
	if self.neighbor then
		self.neighbor.health = "healthy"
		placeNeighbor(self, self.neighborStart.Position)
		self:setNeighbor(1)
	end
end

function District:step(dt)
	if self.neighborStage ~= 2 then return end
	local actor = self.neighbor
	local position = Vector3.new(actor.x, actor.elevation, actor.z)
	local delta = self.neighborWaypoints[self.neighborWaypoint].Position - position
	if delta.Magnitude < 0.7 then
		self.neighborWaypoint += 1
		if self.neighborWaypoint > #self.neighborWaypoints then self:setNeighbor(3) end
	else
		placeNeighbor(self, position + delta.Unit * math.min(delta.Magnitude, dt * 9))
	end
end

function District:finish()
	self.active = false
	self.rallyPrompt.Enabled = false
	self.generator.Enabled = false
	self:setNeighbor(0)
end

return District
