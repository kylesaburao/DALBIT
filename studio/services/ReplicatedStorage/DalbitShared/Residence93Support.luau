--!strict
-- Forward kinematics in the seat frame. The root motor pivots at its
-- attachments, often well below the root part centre. Solve its complete
-- transform from the desired pelvis frame including BOTH attachment offsets.
local Pose = require("./Residence93Pose")
export type Link = { base: CFrame, tip: CFrame, size: Vector3 }
export type Links = { [string]: Link }
export type Frames = { [string]: CFrame }
export type Plane = { axis: Vector3, half: number, basis: CFrame }
local Support = {}
local ROOT = "Root"
local SIDES = table.freeze({ "Left", "Right" })
local function child(parent: CFrame, link: Link, transform: CFrame): CFrame
	return parent * link.base * transform * link.tip:Inverse()
end

local function motor(link: Link, parent: CFrame, part: CFrame): CFrame
	return link.base:Inverse() * parent:ToObjectSpace(part) * link.tip
end

local function rotation(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Project the actual oriented body-part box onto the cushion normal and
-- the head-to-foot axis. Use the connected joints of either R15 or R6.
function Support.bounds(links: Links, frames: Frames, relative: CFrame, flat: boolean): (number, number, number)
	local low, rear, front = math.huge, -math.huge, math.huge
	local function extend(parent: CFrame, key: string): CFrame
		local link = links[key]
		if link == nil then
			return parent
		end
		local frame = child(parent, link, frames[key] or CFrame.identity)
		local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
		local half, center = link.size / 2, frame.Position
		local height = math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z
		local depth = math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
		low = math.min(low, center.Y - height)
		rear = math.max(rear, center.Z + depth)
		front = math.min(front, center.Z - depth)
		return frame
	end
	local pelvis = extend(relative, ROOT)
	local chest = extend(pelvis, "Waist")
	extend(chest, "Neck")
	for _, side in SIDES do
		local thigh = extend(pelvis, side .. "Hip")
		if flat then
			local shin = extend(thigh, side .. "Knee")
			extend(shin, side .. "Ankle")
			local arm = extend(chest, side .. "Shoulder")
			local forearm = extend(arm, side .. "Elbow")
			extend(forearm, side .. "Wrist")
		end
	end
	return low, rear, front
end

local function shift(links: Links, frames: Frames, relative: CFrame, y: number, z: number, x: number?)
	local root = links.Root
	local frame = child(relative, root, frames.Root)
	frames.Root = motor(root, relative, CFrame.new(x or 0, y, z) * frame)
end

-- Both occupants see the same dividing plane, including on a curved bench.
-- Project onto its normal as local +Z so the normal seat bounds apply.
function Support.plane(offset: Vector3): Plane
	local flat = Vector3.new(offset.X, 0, offset.Z)
	return { axis = flat.Unit, half = flat.Magnitude / 2, basis = CFrame.Angles(0, -math.atan2(flat.X, flat.Z), 0) }
end

function Support.overlap(links: Links, relative: CFrame, frames: Frames, plane: Plane): number
	local _, edge = Support.bounds(links, frames, plane.basis * relative, true)
	return math.max(0, edge - plane.half)
end

-- Correct only the excess left after limiting the gesture at the shoulder.
-- Include the head, hands and feet during the turn as well as at rest.
function Support.separate(links: Links, relative: CFrame, frames: Frames, plane: Plane, allowance: number?)
	local extra = Support.overlap(links, relative, frames, plane) - (allowance or 0)
	if extra > 0 then
		shift(links, frames, relative, 0, -plane.axis.Z * extra, -plane.axis.X * extra)
	end
end

-- Reserve the inner shoulder first. On a close pair the head can still
-- turn and tip toward the other person without pushing both bodies apart.
local function gesture(links: Links, t: Pose.Targets, plane: Plane?): (number, number)
	if plane == nil or t.inside == 0 then
		return 1, t.reach
	end
	local side = if t.inside < 0 then SIDES[1] else SIDES[2]
	local upper = links[side .. "Shoulder"]
	if upper == nil then
		return 1, 0
	end
	local lower, hand = links[side .. "Elbow"], links[side .. "Wrist"]
	local length = upper.size.Y + (if lower ~= nil then lower.size.Y else 0) + (if hand ~= nil then hand.size.Y else 0)
	local chest = links.Waist or links.Root
	local room = math.max(0, plane.half - chest.size.X / 2 - upper.size.X)
	local lean = math.abs(t.offset) + chest.size.Y * math.sin(math.rad(math.abs(t.tilt)))
	local reach = math.deg(math.asin(math.clamp((room - lean) / length, 0, 1)))
	return math.min(1, room / lean), math.min(t.reach, reach)
end

function Support.target(
	links: Links,
	relative: CFrame,
	top: number,
	t: Pose.Targets,
	live: Frames?,
	output: Frames?,
	plane: Plane?
): Frames
	local frames: Frames = output or {}
	table.clear(frames)
	local function turn(key: string, x: number, y: number, z: number, counter: CFrame?)
		local joint = links[key]
		if joint ~= nil then
			local basis = joint.base.Rotation
			frames[key] = basis:Inverse() * (counter or CFrame.identity) * rotation(x, y, z) * basis
		end
	end
	local root = links.Root
	local lean, reach = gesture(links, t, plane)
	local rest = (root.base * root.tip:Inverse()).Rotation
	local orientation = rotation(t.pitch, 0, 0) * rest
	local counter: CFrame? = nil
	local tilt = if links.Waist == nil then 0 else t.tilt * lean
	if t.animated and live ~= nil then
		-- Let the Animator carry the upper body. Cancel its pelvis rotation
		-- at the hips so neither knee follows the torso through the cushion.
		orientation = child(relative, root, live.Root).Rotation
		counter = orientation:Inverse() * rest
		frames.Waist = live.Waist
		frames.Neck = live.Neck
	else
		turn("Waist", -t.bend, -t.turn * lean / 3, -tilt)
		turn("Neck", -t.head, -t.turn, tilt - t.tilt / 2)
	end
	local pelvis = CFrame.new(t.offset * lean, top, -t.forward) * orientation
	frames.Root = motor(root, relative, pelvis)
	for index, name in SIDES do
		local side = if index == 1 then -1 else 1
		turn(name .. "Hip", t.hip, 0, 0, counter)
		turn(name .. "Knee", -t.knee, 0, 0)
		turn(name .. "Ankle", 0, 0, 0)
		-- A one-piece arm has to clear the arms of the chair at its shoulder.
		local arm = if links[name .. "Elbow"] == nil then t.rigidArm else t.arm
		-- The inside shoulder drops as an upright torso tips sideways.
		if t.inside == side then
			arm += math.abs(tilt) * math.cos(math.rad(t.pitch))
		end
		turn(name .. "Shoulder", arm, 0, if t.inside == side then side * reach else 0)
		turn(name .. "Elbow", t.elbow, 0, 0)
		turn(name .. "Wrist", 0, 0, 0)
	end
	local low, rear, front = Support.bounds(links, frames, relative, t.pad ~= nil)
	local z = if t.flat then -(rear + front) / 2 else 0
	if not t.flat and t.pad ~= nil and t.pad > 0 then
		-- Plant the underside of the thigh at the start of the incline.
		-- Its depth and the hip mount both move this point as the back turns.
		local leg = links.LeftHip or links.RightHip
		local hip = frames.LeftHip or frames.RightHip
		if leg ~= nil then
			local thigh = child(pelvis, leg, hip)
			z = -thigh.Position.Z - thigh.UpVector.Z * leg.size.Y / 2 + thigh.LookVector.Z * leg.size.Z / 2
		end
	end
	shift(links, frames, relative, top - low, z)
	return frames
end

-- A long cushion supports the entire chain throughout the turn. Short
-- seats leave the legs hanging and fade all the way to the live Animator.
function Support.blend(
	links: Links,
	relative: CFrame,
	top: number,
	from: Frames,
	target: Frames,
	alpha: number,
	weight: number,
	pad: number?,
	output: Frames?
): Frames
	local result: Frames = output or {}
	table.clear(result)
	for name, to in target do
		local start = from[name] or to
		result[name] = if alpha >= 1 then to elseif alpha <= 0 then start else start:Lerp(to, alpha)
	end
	if weight > 0 and alpha > 0 and alpha < 1 and result.Root then
		local bottom = Support.bounds(links, result, relative, pad ~= nil)
		if pad ~= nil then
			shift(links, result, relative, top - bottom, 0)
		elseif bottom < top then
			shift(links, result, relative, (top - bottom) * math.min(1, weight * 4), 0)
		end
	end
	return result
end

return table.freeze(Support)
