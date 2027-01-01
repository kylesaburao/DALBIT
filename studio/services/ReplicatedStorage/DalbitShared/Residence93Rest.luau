--!strict
-- A streamed occupied seat publishes the occupant ID and requested posture.
-- Resolve it on each viewer, after Animator. Never move a character root or
-- break its SeatWeld. The engine's jump and seat exits remain authoritative.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Scope = require("./Scope")
local N = require("./Residence93Names")
local Pose = require("./Residence93Pose")
local Kit = require("./Kit")
local A = N.Attr
local CLASS = table.freeze({ Tool = "Tool" })
local R6 = table.freeze({
	RootJoint = "Root",
	["Right Hip"] = "RightHip",
	["Left Hip"] = "LeftHip",
	["Right Shoulder"] = "RightShoulder",
	["Left Shoulder"] = "LeftShoulder",
})
local ROOT = R6.RootJoint
type Joint = Motor6D | AnimationConstraint
type Target = { joint: Joint, original: CFrame, goal: CFrame, hand: boolean }
type Limb = { frame: CFrame, hand: boolean }
local function limb(x: number, y: number, z: number, hand: boolean?): Limb
	return { frame = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z)), hand = hand == true }
end

local function targets(t: Pose.Targets): { [string]: Limb }
	local goals: { [string]: Limb } = {}
	local center = limb(t.pitch, 0, 0)
	center.frame = CFrame.new(t.offset, -t.drop, 0) * center.frame
	goals[ROOT] = center
	goals.Waist = limb(-t.bend, -t.turn / 3, -t.tilt)
	goals.Neck = limb(-t.head, -t.turn, t.tilt / 2)
	for index, name in { "Left", "Right" } do
		local side = if index == 1 then -1 else 1
		goals[name .. "Hip"] = limb(t.hip, 0, 0)
		goals[name .. "Knee"] = limb(-t.knee, 0, 0)
		local spread = if t.inside == side then side * t.reach else 0
		goals[name .. "Shoulder"] = limb(t.arm, 0, spread, true)
		goals[name .. "Elbow"] = limb(t.elbow, 0, 0, true)
	end
	return goals
end

local function write(joint: Joint, frame: CFrame)
	if joint:IsA("Motor6D") then
		joint.Transform = frame
	else
		(joint :: AnimationConstraint).Transform = frame
	end
end

local function rig(scope: Scope.Scope, seat: Seat, body: Model)
	local pose = Scope.new()
	scope:add(function()
		pose:clean()
	end)
	local function rest()
		pose:clean()
		local root, kind = body.PrimaryPart, seat:GetAttribute(A.Pose)
		if root == nil or type(kind) ~= "string" then
			return
		end
		local lean = seat:GetAttribute(A.Lean)
		local height = seat.CFrame:PointToObjectSpace(root.Position).Y - seat.Size.Y / 2
		local t = Pose.targets(kind, if type(lean) == "number" then lean else 0, height, root.Size.Z)
		if t == nil then
			return
		end
		local goals = targets(t)
		local joints: { Target } = {}
		for _, part in body:GetDescendants() do
			if part:IsA("Motor6D") or part:IsA("AnimationConstraint") then
				local joint = part :: Joint
				local goal = goals[R6[part.Name] or part.Name]
				if goal ~= nil then
					local basis = if part:IsA("Motor6D") then part.C0.Rotation else CFrame.identity
					table.insert(joints, {
						joint = joint,
						original = joint.Transform,
						hand = goal.hand,
						goal = basis:Inverse() * goal.frame * basis,
					})
				end
			end
		end
		local start = os.clock()
		pose:add(function()
			for _, info in joints do
				if info.joint.Parent ~= nil then
					write(info.joint, info.original)
				end
			end
		end)
		pose:add(RunService.PreSimulation:Connect(function()
			local fraction = math.min(1, (os.clock() - start) / Kit.Emotes.FadeTime)
			local held = body:FindFirstChildOfClass(CLASS.Tool) ~= nil or body:FindFirstChild(N.Ref.Grip) ~= nil
			for _, info in joints do
				if not info.hand or not held then
					write(info.joint, if fraction < 1 then info.original:Lerp(info.goal, fraction) else info.goal)
				end
			end
		end))
	end
	local function changed(part: Instance)
		if part:IsA("Motor6D") or part:IsA("AnimationConstraint") then
			rest()
		end
	end
	scope:add(body:GetPropertyChangedSignal("PrimaryPart"):Connect(rest))
	scope:add(body.DescendantAdded:Connect(changed))
	scope:add(body.DescendantRemoving:Connect(changed))
	scope:add(seat:GetAttributeChangedSignal(A.Pose):Connect(rest))
	scope:add(seat:GetAttributeChangedSignal(A.Lean):Connect(rest))
	rest()
end

local function bind(scope: Scope.Scope, seat: Seat)
	local owner = Scope.new()
	scope:add(function()
		owner:clean()
	end)
	local function refresh()
		owner:clean()
		local id = seat:GetAttribute(A.Occupant)
		local player = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		if player == nil then
			return
		end
		local avatar = Scope.new()
		owner:add(function()
			avatar:clean()
		end)
		local function attach(body: Model)
			avatar:clean()
			rig(avatar, seat, body)
		end
		owner:add(player.CharacterAdded:Connect(attach))
		owner:add(player.CharacterRemoving:Connect(function()
			avatar:clean()
		end))
		if player.Character ~= nil then
			attach(player.Character)
		end
	end
	scope:add(seat:GetAttributeChangedSignal(A.Occupant):Connect(refresh))
	refresh()
end
return table.freeze({ bind = bind })
