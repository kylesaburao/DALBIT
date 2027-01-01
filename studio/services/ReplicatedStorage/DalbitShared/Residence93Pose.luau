--!strict
-- Resting R15 joint targets in degrees. Local -Z points toward the feet.
-- Neutral hips on a flat mattress keep both legs in line with the trunk.
-- A choice to lean is mirrored across the pair, including the inside arm.
local P = require("./Residence93Names").Pose
local Pose = {}

export type Targets = {
	pitch: number,
	flat: boolean,
	forward: number,
	turn: number,
	bend: number,
	head: number,
	hip: number,
	knee: number,
	arm: number,
	elbow: number,
	offset: number,
	tilt: number,
	inside: number,
	reach: number,
}

local POSTURE = table.freeze({
	[P.Lie] = table.freeze({ pitch = 90, hip = 0, knee = 0, arm = 8, elbow = 10, bend = 0, head = 4 }),
	[P.Sleep] = table.freeze({ pitch = 80, hip = 19, knee = 14, arm = 16, elbow = 50, bend = 0, head = 8 }),
	[P.Soak] = table.freeze({ pitch = 16, hip = 77, knee = 72, arm = 32, elbow = 25, bend = 0, head = 12 }),
	[P.Recline] = table.freeze({ pitch = 27, hip = 69, knee = 29, arm = 24, elbow = 31, bend = 5, head = 17 }),
	[P.Sit] = table.freeze({ pitch = 0, hip = 90, knee = 90, arm = 24, elbow = 30, bend = 0, head = 0 }),
} :: { [string]: { [string]: number } })

-- Blend the displayed pose, including a partially completed reversal.
function Pose.blend(elapsed: number, duration: number): number
	local t = math.clamp(elapsed / duration, 0, 1)
	return t * t * (3 - 2 * t)
end

function Pose.targets(kind: string, lean: number, thickness: number): Targets?
	local pose = POSTURE[kind]
	if pose == nil or (kind == P.Sit and lean == 0) then
		return nil
	end
	local fraction = math.sin(math.rad(pose.pitch))
	return {
		pitch = pose.pitch,
		flat = kind == P.Lie or kind == P.Sleep,
		forward = if kind == P.Recline then thickness * 0.23 else 0,
		hip = pose.hip,
		knee = pose.knee,
		arm = pose.arm,
		elbow = pose.elbow,
		bend = pose.bend,
		head = pose.head,
		offset = lean * thickness * 0.34,
		tilt = lean * 10,
		turn = lean * 22,
		inside = lean,
		reach = if fraction > 0.9 then 34 else 61,
	}
end

return table.freeze(Pose)
