local Convoy = require("../src/shared/Convoy")
local Config = require("../src/shared/Config")
local target = Config.DefaultRescueTarget
local duration = Config.RoundSeconds
local opening = duration - Config.EvacuationWindowSeconds

assert(not Convoy.IsOpen(opening - Config.TickSeconds, duration, Config.EvacuationWindowSeconds))
assert(Convoy.IsOpen(opening, duration, Config.EvacuationWindowSeconds))
assert(not Convoy.CanVote(false, target, target, 4))
assert(not Convoy.CanVote(true, target - 1, target, 4))
assert(not Convoy.CanVote(true, target, target, 0))
assert(Convoy.CanVote(true, target, target, 1))
assert(Convoy.VotesNeeded(1) == 1 and Convoy.VotesNeeded(2) == 2)
assert(Convoy.VotesNeeded(3) == 2 and Convoy.VotesNeeded(4) == 3)
assert(Convoy.RescueTarget(18, 1) == 12)
assert(Convoy.RescueTarget(18, 2) == 14)
assert(Convoy.RescueTarget(18, 3) == 16)
assert(Convoy.RescueTarget(18, 4) == 18)
assert(Convoy.RescueTarget(18, 5) == 18)
assert(Convoy.RescueTarget(1, 1) == 1)
assert(Convoy.Result(opening, duration, target + 10, target, target, 0, 0) == nil)
assert(Convoy.Result(opening, duration, target + 10, target - 1, target, 4, 4) == nil)
assert(Convoy.Result(opening, duration, target + 10, target, target, 2, 4) == nil)
assert(Convoy.Result(opening, duration, target + 10, target, target, 3, 4) == "departed")
assert(Convoy.Result(opening, duration, target + 10, target, target, 1, 1) == "departed")
assert(Convoy.Result(duration, duration, target + 10, target, target, 0, 4) == "departed")
assert(Convoy.Result(duration, duration, target + 10, target - 1, target, 0, 4) == "missed")
assert(Convoy.Result(opening, duration, target - 1, 2, target, 0, 4) == "lost")
for _, mode in ipairs(Config.DifficultyModes) do
	assert(mode.rescueTarget > 0 and mode.rescueTarget <= Config.CitizenCount)
end
print("CONVOY PASS: apertura, cuota, mayorías, salida, cierre y derrota")
