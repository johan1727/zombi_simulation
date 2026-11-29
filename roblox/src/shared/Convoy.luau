local Convoy = {}

function Convoy.RescueTarget(baseTarget, crewSize)
	local crew = math.clamp(crewSize, 1, 4)
	return math.max(1, math.ceil(baseTarget * (crew + 4) / 8))
end

function Convoy.VotesNeeded(crewSize)
	return math.floor(crewSize / 2) + 1
end

function Convoy.IsOpen(elapsed, duration, evacuationWindow)
	return elapsed >= duration - evacuationWindow
end

function Convoy.CanVote(isOpen, rescued, target, crewSize)
	return isOpen and rescued >= target and crewSize > 0
end

function Convoy.Result(elapsed, duration, alive, rescued, target, votes, crewSize)
	if alive < target then
		return "lost"
	end
	if rescued >= target and (elapsed >= duration or (crewSize > 0 and votes >= Convoy.VotesNeeded(crewSize))) then
		return "departed"
	end
	if elapsed >= duration then
		return "missed"
	end
	return nil
end

return Convoy
