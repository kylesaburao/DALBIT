--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_support.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Support.luau kit
-- Sample the actual seat-space solve at different scales and weld heights.
-- The stand-in interpolates pitch alone for the unpaired (sagittal) poses.
local source, kitSource = ...
local Mock = require("../../context/tests/seoul_mock")
local scaleM = Mock.kit(kitSource).DataCentre.MetresPerStud
local Pose = require("../../services/ReplicatedStorage/DalbitShared/Residence93Pose")
local P = require("../../services/ReplicatedStorage/DalbitShared/Residence93Names").Pose
local prelude = [[
CFrame.identity = CFrame.new()
local CF = getmetatable(CFrame.identity)
local get = CF.__index
CF.__index = function(frame, key)
 if key == "Rotation" then return CFrame.new(frame.Position * -1) * frame end
 return get(frame, key)
end
function CF.Lerp(a, b, t)
 local function pitch(frame) return math.atan2(frame.UpVector.Z, frame.UpVector.Y) end
 return CFrame.new(a.Position * (1-t) + b.Position * t)
  * CFrame.Angles(pitch(a) * (1-t) + pitch(b) * t, 0, 0)
end
]]
local Support = Mock.load(prelude .. source, "Residence93Support", { Residence93Pose = Pose })
local engine = Mock.load("return {cf=CFrame.new, angle=CFrame.Angles, size=Vector3.new}", "Axes", {})
local cf, angle, size = engine.cf, engine.angle, engine.size
local TOP = 0.04
local EPS = 1e-5
local function near(a: number, b: number)
	assert(math.abs(a - b) < EPS, `expected {b}, got {a}`)
end

-- Block rig proportions as in DalbitProfile/tests/parts. R6 has a single
-- torso and continuous legs. The R15 root has two non-central mounts.
local function rig(scale: number, segmented: boolean)
	local function link(x: number, y: number, tip: number, w: number, h: number, d: number)
		return {
			base = cf(x * scale, y * scale, 0),
			tip = cf(0, tip * scale, 0),
			size = size(w, h, d) * scale,
		}
	end
	local links: { [string]: any } = {}
	links.Root = if segmented then link(0, -0.98, -0.18, 2, 0.4, 1) else link(0, 0, 0, 2, 2, 1)
	if segmented then
		links.Waist = link(0, 0.2, -0.8, 2, 1.6, 1)
	end
	links.Neck = if segmented then link(0, 0.8, -0.6, 1.2, 1.2, 1.2) else link(0, 1, -0.5, 2, 1, 1)
	for i, side in { "Left", "Right" } do
		local sign = if i == 1 then -1 else 1
		if segmented then
			links[side .. "Hip"] = link(sign / 2, -0.2, 0.6, 1, 1.2, 1)
			links[side .. "Knee"] = link(0, -0.6, 0.45, 1, 0.9, 1)
			links[side .. "Ankle"] = link(0, -0.45, 0.15, 1, 0.3, 1)
			links[side .. "Shoulder"] = link(sign * 1.5, 0.8, 0.6, 1, 1.2, 1)
			links[side .. "Elbow"] = link(0, -0.6, 0.5, 1, 1, 1)
			links[side .. "Wrist"] = link(0, -0.5, 0.15, 1, 0.3, 1)
		else
			links[side .. "Hip"] = link(sign / 2, -1, 1, 1, 2, 1)
			links[side .. "Shoulder"] = link(sign * 1.5, 1, 1, 1, 2, 1)
		end
	end
	return links
end

local function animator(links: { [string]: any })
	local live: { [string]: any } = {}
	for name in links do
		local degrees = if string.find(name, "Hip") then 90 elseif string.find(name, "Knee") then -90 else 0
		live[name] = angle(math.rad(degrees), 0, 0)
	end
	return live
end

local function sample(scale: number, segmented: boolean, kind: string)
	local links = rig(scale, segmented)
	local t = assert(Pose.targets(kind, 0, scale))
	local live = animator(links)
	local relative = cf(0, TOP + 1.6 * scale, 0)
	local goal = Support.target(links, relative, TOP, t)
	local bottom, head, feet = Support.bounds(links, goal, relative, t.flat)
	near(bottom, TOP)
	local function frame(parent: any, name: string)
		local joint = links[name]
		return parent * joint.base * goal[name] * joint.tip:Inverse()
	end
	local pelvis = frame(relative, "Root")
	local neck = frame(if segmented then frame(pelvis, "Waist") else pelvis, "Neck")
	if t.flat then
		near(head, -feet)
		assert(neck.Position.Z > 0 and frame(pelvis, "LeftHip").Position.Z < 0, "head to roll, feet forward")
		if kind == P.Lie then
			assert(head < 3.23, "within twin cushion")
		elseif segmented and scale == 1 then
			assert(neck.Position.Y - links.Neck.size.Y / 2 - TOP >= 0.35, "head above pillow")
		end
	end
	local settled = cf(0, TOP + 1.42 * scale, 0)
	local shifted = Support.target(links, settled, TOP, t)
	near(Support.bounds(links, shifted, settled, t.flat), TOP)
	if t.flat then
		return
	end
	local start = Support.blend(links, relative, TOP, live, goal, 0, 0)
	local half = Support.blend(links, relative, TOP, live, goal, 0.5, 0.5)
	assert(start.Root == live.Root and half.Root ~= live.Root and half.Root ~= goal.Root, "lie down interpolates")
	assert(Support.bounds(links, half, relative, false) >= TOP - EPS, "supported midway")
	local reverse = Support.blend(links, relative, TOP, half, live, 0, 0.5)
	assert(reverse.Root == half.Root, "interrupt from displayed posture")
	local up = Support.blend(links, relative, TOP, goal, live, 0.5, 0.5)
	assert(up.Root ~= goal.Root and up.Root ~= live.Root, "sit up interpolates")
	near(up.Root.Position.Y, half.Root.Position.Y)
	live.Root = cf(0, 0.01, 0)
	local finish = Support.blend(links, relative, TOP, up, live, 1, 0)
	assert(finish.Root == live.Root, "returns to current Animator pose")
end

-- Measured in the occupied seat frame. The cinema arm pad and gym bar
-- are separate parts with no public offset in the runtime seat contract.
local ARMREST = TOP + 0.211 / scaleM
local BAR = size(0, TOP + 0.938 / scaleM, 0.98 / scaleM)
local BAR_RADIUS = 0.038 / scaleM
local function clearance(links: { [string]: any }, pose: any, relative: any, kind: string)
	local function child(parent: any, key: string)
		local link = links[key]
		return if link == nil then parent else parent * link.base * pose[key] * link.tip:Inverse()
	end
	local chest = child(child(relative, "Root"), "Waist")
	local function obstacle(frame: any, key: string)
		local half = links[key].size / 2
		if kind == P.Lie then
			local d = frame:PointToObjectSpace(BAR)
			local y, z = math.max(0, math.abs(d.Y) - half.Y), math.max(0, math.abs(d.Z) - half.Z)
			assert(y * y + z * z > BAR_RADIUS * BAR_RADIUS, `{key} at press bar`)
		elseif kind == P.Recline then
			local h = math.abs(frame.UpVector.Y) * half.Y + math.abs(frame.LookVector.Y) * half.Z
			assert(frame.Position.Y - h >= ARMREST, `{key} at cinema armrest`)
		end
	end
	if kind == P.Lie then
		obstacle(child(chest, "Neck"), "Neck")
	end
	for _, side in { "Left", "Right" } do
		local upper = child(chest, side .. "Shoulder")
		local forearm = child(upper, side .. "Elbow")
		local hand = child(forearm, side .. "Wrist")
		obstacle(upper, side .. "Shoulder")
		local palm = upper * size(0, -links[side .. "Shoulder"].size.Y / 2, 0)
		if links[side .. "Wrist"] ~= nil then
			obstacle(forearm, side .. "Elbow")
			obstacle(hand, side .. "Wrist")
			palm = hand.Position
		end
		if kind == P.Sleep or kind == P.Lie then
			assert(palm.Y <= TOP + links.Root.size.Z, `{kind} {side} hand raised above the body`)
		end
	end
end

-- The Animator's dangling feet are appropriate only on a short chair.
-- Replay one full turn each way, then reverse each direction partway.
local function sweep(scale: number, segmented: boolean, kind: string, incline: number)
	local links = rig(scale, segmented)
	local live = animator(links)
	local pad = assert(Pose.pad(kind, incline))
	local relative = cf(0, TOP + 1.5 * scale, 0)
	local upright = assert(Pose.targets(P.Sit, 0, scale, pad, kind))
	local sit = Support.target(links, relative, TOP, upright, live)
	local goal = Support.target(links, relative, TOP, assert(Pose.targets(kind, 0, scale, pad, kind)), live)
	assert(sit.LeftHip ~= nil and sit.Root ~= goal.Root, "supported sit and distinct rest")
	local function turn(first: any, last: any)
		local interrupt
		for n = 0, 100 do
			local a = Pose.blend(n, 100)
			local pose = Support.blend(links, relative, TOP, first, last, a, 1, pad)
			if n == 0 or n == 100 then
				for joint, frame in if n == 0 then first else last do
					assert(pose[joint] == frame, `discontinuity at {kind} {joint}`)
				end
			elseif n == 40 then
				interrupt = pose
				assert(pose.Root ~= first.Root and pose.Root ~= last.Root, "mid-turn pose")
			end
			-- Check full hands and feet, then require support at the body
			-- independently. Lifting a seated body by its toes fails here.
			near(Support.bounds(links, pose, relative, true), TOP)
			near(Support.bounds(links, pose, relative, false), TOP)
			clearance(links, pose, relative, kind)
		end
		return assert(interrupt, "sampled interrupted turn")
	end
	local down = turn(sit, goal)
	local up = turn(goal, sit)
	turn(down, sit)
	turn(up, goal)
	live.Root = angle(math.rad(3), 0, 0)
	live.Neck = angle(math.rad(-5), 0, 0)
	local settled = Support.target(links, relative, TOP, upright, live)
	assert(settled.Neck == live.Neck and settled.Root ~= sit.Root, "follows seated Animator")
	near(Support.bounds(links, settled, relative, true), TOP)
end
assert(Pose.pad(P.Recline, nil) == nil and Pose.pad(P.Sit, 0) == nil, "short seats unaffected")
assert(Pose.pad(P.Recline, 0) == 0, "level leg rest")
for _, segmented in { false, true } do
	for _, scale in { 0.85, 1, 1.1 } do
		for _, kind in { P.Lie, P.Sleep, P.Recline, P.Soak } :: { string } do
			sample(scale, segmented, kind)
		end
	end
	for _, scale in { 0.85, 1, 1.1, 1.2 } do
		sweep(scale, segmented, P.Lie, 0)
		sweep(scale, segmented, P.Sleep, 0)
		sweep(scale, segmented, P.Recline, 0)
		sweep(scale, segmented, P.Recline, 20) -- exercise a rising leg support
	end
end
print("PASS residence93 R6 and R15 full-limb contact, seat direction, Animator return and 101-sample reversals")
