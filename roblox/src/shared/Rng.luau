-- Small deterministic Park-Miller generator. Keep simulation randomness seeded.
local Rng = {}
Rng.__index = Rng

function Rng.new(seed)
	local state = 0
	local text = tostring(seed)
	for index = 1, #text do
		state = (state * 131 + string.byte(text, index)) % 2147483647
	end
	if state == 0 then
		state = 1
	end
	return setmetatable({ state = state }, Rng)
end

function Rng:nextNumber()
	self.state = (self.state * 48271) % 2147483647
	return self.state / 2147483647
end

function Rng:integer(minimum, maximum)
	return minimum + math.floor(self:nextNumber() * (maximum - minimum + 1))
end

return Rng
