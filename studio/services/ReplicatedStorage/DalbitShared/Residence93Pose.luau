--!strict
-- Resting R15 joint targets in degrees. Local -Z points toward the feet.
-- Neutral hips on a flat mattress keep both legs in line with the trunk.
-- A choice to lean is mirrored across the pair, including the inside arm.
local P = require("./Residence93Names").Pose
local Pose = {}

export type Targets = {
	pitch: number,
	drop: number,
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
	[P.Sleep] = table.freeze({ pitch = 86, hip = 6, knee = 10, arm = 16, elbow = 50, bend = 0, head = 8 }),
	[P.Soak] = table.freeze({ pitch = 16, hip = 77, knee = 72, arm = 32, elbow = 25, bend = 0, head = 12 }),
	[P.Recline] = table.freeze({ pitch = 37, hip = 64, knee = 29, arm = 24, elbow = 31, bend = 5, head = 17 }),
	[P.Sit] = table.freeze({ pitch = 0, hip = 90, knee = 90, arm = 24, elbow = 30, bend = 0, head = 0 }),
} :: { [string]: { [string]: number } })

-- Height and thickness in studs are measured from the seated body, so a
-- recline lowers the pelvis as it rolls, including on a scaled rig.
function Pose.targets(kind: string, lean: number, height: number, thickness: number): Targets?
	local pose = POSTURE[kind]
	if pose == nil or (kind == P.Sit and lean == 0) then
		return nil
	end
	local fraction = math.sin(math.rad(pose.pitch))
	return {
		pitch = pose.pitch,
		drop = fraction * (height - thickness / 2),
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
