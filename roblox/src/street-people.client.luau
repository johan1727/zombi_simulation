local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

if not require(ReplicatedStorage.Shared.Config).StreetView then return end

local people = Workspace:WaitForChild("PandemiaWorld"):WaitForChild("People")
local rigs = {}
local function add(root)
	if not root:IsA("BasePart") or not string.match(root.Name, "^citizen_%d+$") then return end
	rigs[root] = { last = root.Position, cycle = tonumber(string.match(root.Name, "%d+$")) * 0.7, joints = {}, effort = 0 }
end
people.ChildAdded:Connect(add)
people.ChildRemoved:Connect(function(root) rigs[root] = nil end)
for _, root in ipairs(people:GetChildren()) do add(root) end

local function rigJoints(model)
	local joints = {}
	for _, motor in ipairs(model:GetDescendants()) do
		if not motor:IsA("Motor6D") or not motor.Part1 then continue end
		local name = motor.Part1.Name
		if not (name:find("Arm") or name:find("Leg")) then continue end
		table.insert(joints, {
			motor = motor,
			side = if name:find("Left") then 1 else -1,
			arm = name:find("Arm") ~= nil,
			lower = name:find("Lower") ~= nil,
		})
	end
	return joints
end

local elapsed = 0
RunService.PreSimulation:Connect(function(dt)
	elapsed += dt
	if elapsed < 1 / 30 then return end
	local step = math.min(elapsed, 0.15)
	elapsed = 0
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local now = os.clock()
	for root, rig in pairs(rigs) do
		local position = root.Position
		local distance = (position - rig.last).Magnitude
		rig.last = position
		if distance > 0.07 and distance < 8 then rig.movingUntil = now + 0.23 end
		local custom = root:FindFirstChild("RescueRig")
		local visible = if custom then root:GetAttribute("R15Visible") else root.Transparency < 1
		if not visible or (position - camera.CFrame.Position).Magnitude > 145 then continue end
		if custom then
			if not rig.r15Joints or #rig.r15Joints < 8 then rig.r15Joints = rigJoints(custom) end
		elseif #rig.joints < 4 then
			table.clear(rig.joints)
			for _, joint in ipairs(root:GetChildren()) do
				local side = joint:GetAttribute("WalkPhase")
				if joint:IsA("Motor6D") and side and side ~= 0 then
					table.insert(rig.joints, { motor = joint, side = side, arm = joint:GetAttribute("WalkArm") })
				end
			end
		end
		local moving = now < (rig.movingUntil or 0)
		rig.effort += ((if moving then 1 else 0) - rig.effort) * math.min(step * 12, 1)
		local infected = root:GetAttribute("Health") == "zombie"
		local behavior = root:GetAttribute("Behavior")
		local runner = infected and root:GetAttribute("ZombieType") == "runner"
		local hurried = behavior == "flee" or behavior == "evacuate"
		rig.cycle += step * (if runner then 14 elseif infected then 8 elseif hurried then 15 else 11)
		local swing = math.sin(rig.cycle) * rig.effort
		local asking = root:GetAttribute("RescueWait") and not moving
		for _, joint in ipairs(if custom then rig.r15Joints else rig.joints) do
			if joint.lower then
				local bend = math.max(0, swing * joint.side) * 0.6
				joint.motor.Transform = CFrame.Angles(if joint.arm then -bend else bend, 0, 0)
				continue
			end
			if asking and joint.arm and joint.side == -1 then
				joint.motor.Transform = CFrame.Angles(-1.2, 0, 0.35 + math.sin(now * 5) * 0.22)
				continue
			end
			local reach = if infected and joint.arm then -1.03 else 0
			local stride = if joint.arm then (if infected then 0.19 else 0.66) else (if runner or hurried then 0.92 else 0.74)
			local phase = if custom and not joint.arm then -joint.side else joint.side
			local idle = if not moving and joint.arm then math.sin(now * 2.5 + rig.cycle * 0.07 + joint.side) * 0.075 else 0
			local balance = if joint.arm and not infected and hurried then joint.side * 0.15 else 0
			local recoil = if infected and behavior == "stagger" then 0.19 * math.sin(now * 14) else 0
			joint.motor.Transform = CFrame.Angles(reach + swing * stride * phase + idle + recoil, 0, balance)
		end
	end
end)
