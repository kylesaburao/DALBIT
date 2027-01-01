--!strict
-- Forward kinematics in the seat frame. The root motor pivots at its
-- attachments, often well below the root part centre. Solve its complete
-- transform from the desired pelvis frame including BOTH attachment offsets.
local Pose = require("./Residence93Pose")
export type Link = { base: CFrame, tip: CFrame, size: Vector3 }
export type Links = { [string]: Link }
export type Frames = { [string]: CFrame }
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

local function shift(links: Links, frames: Frames, relative: CFrame, y: number, z: number)
	local root = links.Root
	local frame = child(relative, root, frames.Root)
	frames.Root = motor(root, relative, CFrame.new(0, y, z) * frame)
end

function Support.target(links: Links, relative: CFrame, top: number, t: Pose.Targets): Frames
	local frames: Frames = {}
	local function turn(key: string, x: number, y: number, z: number)
		local joint = links[key]
		if joint ~= nil then
			local basis = joint.base.Rotation
			frames[key] = basis:Inverse() * rotation(x, y, z) * basis
		end
	end
	local root = links.Root
	local rest = (root.base * root.tip:Inverse()).Rotation
	local pelvis = CFrame.new(t.offset, top, -t.forward) * rotation(t.pitch, 0, 0) * rest
	frames.Root = motor(root, relative, pelvis)
	turn("Waist", -t.bend, -t.turn / 3, -t.tilt)
	turn("Neck", -t.head, -t.turn, t.tilt / 2)
	for index, name in SIDES do
		local side = if index == 1 then -1 else 1
		turn(name .. "Hip", t.hip, 0, 0)
		turn(name .. "Knee", -t.knee, 0, 0)
		turn(name .. "Ankle", 0, 0, 0)
		turn(name .. "Shoulder", t.arm, 0, if t.inside == side then side * t.reach else 0)
		turn(name .. "Elbow", t.elbow, 0, 0)
		turn(name .. "Wrist", 0, 0, 0)
	end
	local low, rear, front = Support.bounds(links, frames, relative, t.flat)
	shift(links, frames, relative, top - low, if t.flat then -(rear + front) / 2 else 0)
	return frames
end

-- At a half turn the torso's corner can extend below either endpoint.
-- Lift the blended frame by any excess, retaining the Animator exactly at rest.
function Support.blend(
	links: Links,
	relative: CFrame,
	top: number,
	from: Frames,
	target: Frames,
	alpha: number,
	weight: number
): Frames
	local result: Frames = {}
	for name, to in target do
		local start = from[name] or to
		result[name] = if alpha >= 1 then to elseif alpha <= 0 then start else start:Lerp(to, alpha)
	end
	if weight > 0 and alpha > 0 and alpha < 1 and result.Root then
		local bottom = Support.bounds(links, result, relative, false)
		if bottom < top then
			shift(links, result, relative, (top - bottom) * math.min(1, weight * 4), 0)
		end
	end
	return result
end

return table.freeze(Support)
