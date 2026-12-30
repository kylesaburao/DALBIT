--!strict
-- Human NARAE observers opt in before replication with their breath phase
-- in radians. Each listener samples the same posture on the path clock.
local Idle = { Attribute = "NaraeBreathPhase", Beat = "NaraeWorkBeat" }
local BREATH_SECONDS = 4.4
local LEAN = math.rad(-3)
local BREATH = math.rad(0.8)
local GAZE = math.rad(-5)
local ARM = math.rad(5)
local LEFT_BEND = math.rad(26) -- the tablet rests along the left forearm
local RIGHT_BEND = math.rad(13)

-- The stationary gait also covers pivots. A work shot takes the whole rig.
function Idle.active(stationary: boolean, shot: boolean): boolean
	return stationary and not shot
end

-- Local X rotations in radians. The neck compensates the waist so the
-- sightline stays fixed as the chest rises. The arms hang near the seams.
function Idle.angles(server: number, phase: number): (number, number, number, number, number)
	local rise = BREATH * math.sin(server * 2 * math.pi / BREATH_SECONDS + phase)
	local waist = LEAN + rise
	return waist, GAZE - waist, ARM - rise, LEFT_BEND + rise, RIGHT_BEND + rise
end

-- A single attribute keeps the epoch and pose atomic on stream-in. Keep
-- the epoch in double precision. Decode on change, never in PreSimulation.
export type Motion = { pitch: number, yaw: number, lean: number, raise: number, bend: number, left: boolean? }
export type Cue = Motion & { start: number, duration: number }
local EDGE = 0.55 -- seconds to settle into a reading or release it
local TURN_SHARE = 0.32 -- the chest follows part of the head turn
local SEP = ","

function Idle.encode(start: number, duration: number, motion: Motion, side: number): string
	return table.concat({
		start,
		duration,
		motion.pitch,
		motion.yaw * side,
		motion.lean,
		motion.raise,
		motion.bend,
		if motion.left then 1 else 0,
	}, SEP)
end

function Idle.decode(text: string): Cue?
	local fields = string.split(text, SEP)
	if #fields ~= 8 then
		return nil
	end
	local n: { number } = {}
	for i, field in fields do
		local value = tonumber(field)
		if value == nil or not (math.abs(value) < math.huge) then
			return nil
		end
		n[i] = value
	end
	if n[2] <= 0 then
		return nil
	end
	return {
		start = n[1],
		duration = n[2],
		pitch = n[3],
		yaw = n[4],
		lean = n[5],
		raise = n[6],
		bend = n[7],
		left = n[8] == 1,
	}
end

-- Deltas in radians. The neck compensates for the additional chest lean
-- and turn. Expired work releases even before the next attribute arrives.
function Idle.offsets(server: number, cue: Cue?): (number, number, number, number, number, number, number, number)
	if cue == nil then
		return 0, 0, 0, 0, 0, 0, 0, 0
	end
	local elapsed = server - cue.start
	local t = math.clamp(math.min(elapsed, cue.duration - elapsed) / math.min(EDGE, cue.duration / 2), 0, 1)
	local scale = math.rad(t * t * (3 - 2 * t))
	local turn = cue.yaw * scale
	local left = if cue.left then scale else scale / 2
	local right = if cue.left then scale / 2 else scale
	return cue.lean * scale,
		turn * TURN_SHARE,
		(cue.pitch - cue.lean) * scale,
		turn * (1 - TURN_SHARE),
		cue.raise * left,
		cue.raise * right,
		cue.bend * left,
		cue.bend * right
end

return table.freeze(Idle)
