local Config = require(script.Parent.Config)

local Weapons = {}

local weapons = {
	Pulse = {
		name = "Lanzapulsos",
		label = "Pulso",
		range = Config.PulseRange,
		cooldown = Config.PulseCooldownSeconds,
		cost = 1,
		damage = 1,
		alignment = 0.7,
		color = Color3.fromRGB(99, 216, 235),
	},
	Arc = {
		name = "Arco de pulsos",
		label = "Arco",
		range = 62,
		cooldown = 1.25,
		cost = 2,
		damage = 2,
		alignment = 0.92,
		color = Color3.fromRGB(237, 173, 96),
	},
	Shock = {
		name = "Emisor de choque",
		label = "Choque",
		range = 16,
		cooldown = 1.1,
		cost = 1,
		damage = 0,
		stun = 3,
		alignment = 0.62,
		color = Color3.fromRGB(180, 148, 247),
	},
}

function Weapons.get(key)
	return weapons[key] or weapons.Pulse
end

return Weapons
