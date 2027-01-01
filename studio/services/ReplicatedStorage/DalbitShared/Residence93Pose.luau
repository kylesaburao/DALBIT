--!strict
-- Resting R15 joint targets in degrees. Local -Z points toward the feet.
-- Neutral hips on a flat mattress keep both legs in line with the trunk.
-- A choice to lean is mirrored across the pair, including the inside arm.
local P = require("./Residence93Names").Pose
local Pose = {}

export type Targets = {
	pitch: number,
	flat: boolean,
	pad: number?,
	animated: boolean,
	forward: number,
	turn: number,
	bend: number,
	head: number,
	hip: number,
	knee: number,
	arm: number,
	rigidArm: number,
	elbow: number,
	offset: number,
	tilt: number,
	inside: number,
	reach: number,
}

-- Extend the forearms beside the body on both flat resting surfaces.
local REST_ARM, REST_ELBOW = 3, 2
local POSTURE = table.freeze({
	[P.Lie] = table.freeze({ pitch = 90, hip = 0, knee = 0, arm = REST_ARM, elbow = REST_ELBOW, bend = 4, head = 0 }),
	[P.Sleep] = table.freeze({ pitch = 79, hip = 19, knee = 6, arm = REST_ARM, elbow = REST_ELBOW, bend = 0, head = 0 }),
	[P.Soak] = table.freeze({ pitch = 16, hip = 77, knee = 72, arm = 32, elbow = 25, bend = 0, head = 12 }),
	[P.Recline] = table.freeze({ pitch = 27, hip = 69, knee = 29, arm = 24, elbow = 31, bend = 5, head = 17 }),
	[P.Sit] = table.freeze({ pitch = 0, hip = 90, knee = 90, arm = 24, elbow = 30, bend = 0, head = 0 }),
} :: { [string]: { [string]: number } })

-- Blend the displayed pose, including a partially completed reversal.
function Pose.blend(elapsed: number, duration: number): number
	local t = math.clamp(elapsed / duration, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The seat retains its authored support while Pose toggles back to Sit.
-- A bed has a folded coverlet below the calves. A recliner may have an
-- extended footrest, a curved leg support, or no support beyond its seat.
function Pose.pad(kind: unknown, incline: unknown): number?
	if kind == P.Sleep then
		local sleep = POSTURE[P.Sleep]
		return sleep.pitch + sleep.hip - 90
	elseif kind == P.Lie then
		return 0
	elseif kind == P.Recline and type(incline) == "number" then
		return incline
	end
	return nil
end

function Pose.targets(kind: string, lean: number, thickness: number, pad: number?, seatKind: unknown?): Targets?
	local pose = POSTURE[kind]
	if pose == nil or (kind == P.Sit and lean == 0 and pad == nil) then
		return nil
	end
	local flat = kind == P.Lie or kind == P.Sleep
	local support = if flat then Pose.pad(kind, nil) else pad
	local propped = support ~= nil and not flat
	local animated = kind == P.Sit and lean == 0
	-- A bed or bench permits arms down beside the thighs. The raised
	-- armrests of a recliner need the forearms level even while upright.
	local relaxed = kind == P.Sit and (seatKind == P.Sleep or seatKind == P.Lie)
	local arm = if relaxed then 10 elseif propped then (if animated then 37 else 42) else pose.arm
	local fraction = math.sin(math.rad(pose.pitch))
	return {
		pitch = pose.pitch,
		flat = flat,
		pad = support,
		animated = animated,
		-- Start the turn over the thighs, leaving room for the head's arc.
		forward = if kind == P.Sit and support == 0
			then thickness / 3
			elseif kind == P.Recline and support == nil then thickness * 0.23
			else 0,
		hip = if support ~= nil then 90 - pose.pitch + support else pose.hip,
		knee = if propped then 0 else pose.knee,
		arm = arm,
		rigidArm = if propped and not relaxed then 55 else arm,
		elbow = if relaxed then 57 elseif propped then 53 else pose.elbow,
		bend = pose.bend,
		head = pose.head,
		offset = lean * thickness * (if propped then 0.23 else 0.34),
		tilt = lean * 10,
		turn = if flat then 0 else lean * 22,
		inside = lean,
		reach = if fraction > 0.9 then 34 else 61,
	}
end

return table.freeze(Pose)
