--!strict
-- Human NARAE observers opt in before replication with their breath phase
-- in radians. Each listener samples the same posture on the path clock.
local Gait = require("./NpcGait")
local Idle = { Attribute = "NaraeBreathPhase" }
local BREATH_SECONDS = 4.4
local LEAN = math.rad(-3)
local BREATH = math.rad(0.8)
local GAZE = math.rad(-5)
local ARM = math.rad(5)
local LEFT_BEND = math.rad(26) -- the tablet rests along the left forearm
local RIGHT_BEND = math.rad(13)

-- The stationary gait also covers pivots. A work shot takes the whole rig.
function Idle.active(base: string?, shot: boolean): boolean
	return base == Gait.Track.Idle and not shot
end

-- Local X rotations in radians. The neck compensates the waist so the
-- sightline stays fixed as the chest rises. The arms hang near the seams.
function Idle.angles(server: number, phase: number): (number, number, number, number, number)
	local rise = BREATH * math.sin(server * 2 * math.pi / BREATH_SECONDS + phase)
	local waist = LEAN + rise
	return waist, GAZE - waist, ARM - rise, LEFT_BEND + rise, RIGHT_BEND + rise
end

return table.freeze(Idle)
