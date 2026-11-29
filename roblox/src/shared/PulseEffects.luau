local Debris = game:GetService("Debris")

local PulseEffects = {
	Standard = Color3.fromRGB(96, 216, 255),
	Electric = Color3.fromRGB(64, 116, 255),
	ElectricSoundId = "rbxassetid://9114235460",
	StandardSoundId = "rbxassetid://130113322",
}

local function effectPart(parent, name, size, pose, color)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = pose
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function segment(parent, name, start, finish, color, width)
	local mid = start:Lerp(finish, 0.5)
	return effectPart(parent, name, Vector3.new(width, width, (finish - start).Magnitude),
		CFrame.lookAt(mid, finish), color)
end

function PulseEffects.canEquip(player, style)
	return (style == "Electric" and player:GetAttribute("ElectricPassOwned") == true)
		or (style == "Gold" and player:GetAttribute("PaintPassOwned") == true)
end

function PulseEffects.equipped(player)
	local style = player:GetAttribute("EquippedPulse")
	if PulseEffects.canEquip(player, style) then return style end
	if PulseEffects.canEquip(player, "Gold") then return "Gold" end
	if PulseEffects.canEquip(player, "Electric") then return "Electric" end
	return "Standard"
end

function PulseEffects.emit(parent, origin, endpoint, color, electric)
	local delta = endpoint - origin
	if delta.Magnitude <= 0.1 then return end
	local core = segment(parent, "RescuePulse", origin, endpoint, color, 0.22)
	Debris:AddItem(core, 0.13)
	local soundAnchor = effectPart(parent, "PulseSound", Vector3.one * 0.05, CFrame.new(origin), color)
	soundAnchor.Transparency = 1
	local sound = Instance.new("Sound")
	sound.SoundId = if electric then PulseEffects.ElectricSoundId else PulseEffects.StandardSoundId
	sound.Volume = if electric then 0.2 else 0.16
	sound.RollOffMaxDistance = 26
	sound.Parent = soundAnchor
	sound:Play()
	Debris:AddItem(soundAnchor, 2)
	if not electric then return end
	local sparks = Instance.new("Folder")
	sparks.Name = "ElectricPulse"
	sparks.Parent = parent
	local offset = core.CFrame.RightVector * 0.58
	local midA = origin + delta * 0.33 + offset
	local midB = origin + delta * 0.66 - offset
	segment(sparks, "Arc", origin, midA, PulseEffects.Standard, 0.1)
	segment(sparks, "Arc", midA, midB, PulseEffects.Standard, 0.1)
	segment(sparks, "Arc", midB, endpoint, PulseEffects.Standard, 0.1)
	local impact = effectPart(sparks, "Impact", Vector3.one * 0.65, CFrame.new(endpoint), PulseEffects.Standard)
	impact.Shape = Enum.PartType.Ball
	Debris:AddItem(sparks, 0.2)

end

function PulseEffects.station(parent, center, gold)
	local station = Instance.new("Folder")
	station.Name = "PulsePractice"
	station.Parent = parent
	local target = effectPart(station, "Target", Vector3.new(3.2, 3.2, 0.42),
		CFrame.new(center + Vector3.new(0, 3.4, -11)), PulseEffects.Standard)
	target.Material = Enum.Material.Metal
	local core = effectPart(station, "TargetCore", Vector3.new(1, 1, 0.12),
		target.CFrame * CFrame.new(0, 0, 0.24), PulseEffects.Electric)
	core.Shape = Enum.PartType.Block
	for _, demo in ipairs({
		{ name = "Gold", x = -2.4, color = gold, caption = "Probar dorado", key = Enum.KeyCode.E },
		{ name = "Electric", x = 2.4, color = PulseEffects.Electric, caption = "Probar eléctrico", key = Enum.KeyCode.R },
	}) do
		local switch = effectPart(station, demo.name, Vector3.new(1.55, 0.22, 1.4),
			CFrame.new(center + Vector3.new(demo.x, 2.4, -4)), demo.color)
		local stand = effectPart(station, demo.name .. "Stand", Vector3.new(0.5, 2.2, 0.48),
			CFrame.new(center + Vector3.new(demo.x, 1.22, -4)), Color3.fromRGB(58, 76, 88))
		stand.Material = Enum.Material.Metal
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = demo.caption
		prompt.ObjectText = "Prueba gratis"
		prompt.KeyboardKeyCode = demo.key
		prompt.GamepadKeyCode = if demo.name == "Gold" then Enum.KeyCode.ButtonL1 else Enum.KeyCode.ButtonR1
		prompt.MaxActivationDistance = 6
		prompt.RequiresLineOfSight = false
		prompt.Parent = switch
	end
	return station
end

return PulseEffects
