--!strict
-- The show core's head motion (brief 41 item 4): the rest-to-rest quintic, its exact duration bounds and the
-- two-axis move plan, a port of the archive's reference/psc/motion.py (docs/07-moving-head-solvers.md "Rest-to-rest
-- quintic solver" and "Periodic bounds and singularities").
--
-- The quintic s(u) = 10u^3 - 15u^4 + 6u^5 starts and ends at rest; its derivative maxima on [0, 1] are 15/8, 10/sqrt 3
-- and 60, so a move of distance d fits in T >= max(15 d / (8 vmax), sqrt(10 d / (sqrt 3 amax)), cbrt(60 d / jmax))
-- (the jerk term only when jerk is constrained). The bound is sufficient for this profile, not minimum-time.
--
-- API:
--   Motion.smooth5(u) -> number                                  s(u) with u clamped to [0, 1]
--   Motion.minimumDuration(distance, vmax, amax, jmax?) -> Outcome<number>
--   Motion.sinusoidPeriod(amplitude, vmax, amax, jmax?) -> Outcome<number>
--       the shortest period of q0 + A sin(2 pi t / T): max(2 pi A / vmax, 2 pi sqrt(A / amax), 2 pi cbrt(A / jmax))
--   Motion.transition(start, finish, startTime, duration) -> Outcome<Transition>
--       InvalidInput for a non-finite value, a negative duration or travel in zero time
--   Motion.sample(transition, time) -> Outcome<MotionSample>
--       position, velocity, acceleration and jerk; before the start the start at rest, after the end the finish at
--       rest; at exactly the start and end times the jerk is the one-sided value, not 0
--   Motion.scaledLimits(limits, s) -> Limits
--       the caps at motion scale s (the comfort calm share, in (0, 1]): velocity times s, acceleration times s^2, jerk
--       times s^3, so a move takes 1/s as long; the ranges unchanged
--   Motion.planMove(from, to, limits, available) -> MoveOutcome
--       the common duration both axes need (the longest axis' bound under its own caps and the shared jerk), so they
--       finish together. A move needing more than available seconds (beyond FIT_SLACK) is Infeasible with the
--       duration it needs, so the caller starts it earlier or downgrades it: it is never squeezed into the window (I12).
-- Every failure is InvalidInput for non-finite or non-positive limits, except planMove's Infeasible.
-- Each call allocates only its result record. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames and Vec.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Motion. Mirror of studio/club/client/Show/Motion.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Vec = require("./Vec")

type RestPose = ShowTypes.RestPose
type Limits = ShowTypes.Limits
type Outcome<T> = ShowTypes.Outcome<T>
type Reason = ShowTypes.Reason

-- one axis' rest-to-rest move from start to finish over [startTime, startTime + duration]
export type Transition = { start: number, finish: number, startTime: number, duration: number }

-- one sample of a transition: position, velocity, acceleration and jerk in the axis' units per second powers
export type MotionSample = { position: number, velocity: number, acceleration: number, jerk: number }

-- a two-axis move's common duration and each axis' own bound, in seconds
export type MovePlan = { duration: number, panDuration: number, tiltDuration: number }

-- planMove's result: the plan, or the reason it can't run; an Infeasible move carries the duration it needs
export type MoveOutcome = { ok: true, value: MovePlan } | { ok: false, reason: Reason, required: number? }

local REASON = ShowNames.Reason

local Motion = {}

-- the seconds a move may overrun its window and still fit: the reference beat and time tolerance
-- (docs/18-validation-and-acceptance.md "Numeric tolerances")
Motion.FIT_SLACK = 1e-9

-- the quintic's derivative maxima on [0, 1]
local VELOCITY_PEAK = 15 / 8
local ACCELERATION_PEAK = 10 / math.sqrt(3)
local JERK_PEAK = 60

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

function Motion.smooth5(u: number): number
	local v = math.clamp(u, 0, 1)
	return 10 * v ^ 3 - 15 * v ^ 4 + 6 * v ^ 5
end

function Motion.minimumDuration(distance: number, vmax: number, amax: number, jmax: number?): Outcome<number>
	if not Vec.finite(distance) or not positive(vmax) or not positive(amax) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	local d = math.abs(distance)
	local result = math.max(VELOCITY_PEAK * d / vmax, math.sqrt(ACCELERATION_PEAK * d / amax))
	if jmax ~= nil then
		if not positive(jmax) then
			return { ok = false, reason = REASON.InvalidInput }
		end
		result = math.max(result, (JERK_PEAK * d / jmax) ^ (1 / 3))
	end
	return { ok = true, value = result }
end

function Motion.sinusoidPeriod(amplitude: number, vmax: number, amax: number, jmax: number?): Outcome<number>
	if not Vec.finite(amplitude) or not positive(vmax) or not positive(amax) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	local a = math.abs(amplitude)
	local result = math.max(2 * math.pi * a / vmax, 2 * math.pi * math.sqrt(a / amax))
	if jmax ~= nil then
		if not positive(jmax) then
			return { ok = false, reason = REASON.InvalidInput }
		end
		result = math.max(result, 2 * math.pi * (a / jmax) ^ (1 / 3))
	end
	return { ok = true, value = result }
end

function Motion.transition(start: number, finish: number, startTime: number, duration: number): Outcome<Transition>
	local finite = Vec.finite(start) and Vec.finite(finish) and Vec.finite(startTime) and Vec.finite(duration)
	if not finite or duration < 0 or (duration == 0 and start ~= finish) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	return { ok = true, value = { start = start, finish = finish, startTime = startTime, duration = duration } }
end

function Motion.sample(tr: Transition, time: number): Outcome<MotionSample>
	if not Vec.finite(time) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	if tr.duration == 0 or time < tr.startTime then
		return { ok = true, value = { position = tr.start, velocity = 0, acceleration = 0, jerk = 0 } }
	end
	if time > tr.startTime + tr.duration then
		return { ok = true, value = { position = tr.finish, velocity = 0, acceleration = 0, jerk = 0 } }
	end
	local u = math.clamp((time - tr.startTime) / tr.duration, 0, 1)
	local d, t = tr.finish - tr.start, tr.duration
	return {
		ok = true,
		value = {
			position = tr.start + d * Motion.smooth5(u),
			velocity = d * (30 * u ^ 2 - 60 * u ^ 3 + 30 * u ^ 4) / t,
			acceleration = d * (60 * u - 180 * u ^ 2 + 120 * u ^ 3) / t ^ 2,
			jerk = d * (60 - 360 * u + 360 * u ^ 2) / t ^ 3,
		},
	}
end

function Motion.scaledLimits(l: Limits, s: number): Limits
	return {
		panMin = l.panMin,
		panMax = l.panMax,
		tiltMin = l.tiltMin,
		tiltMax = l.tiltMax,
		panVelocity = l.panVelocity * s,
		tiltVelocity = l.tiltVelocity * s,
		panAcceleration = l.panAcceleration * s * s,
		tiltAcceleration = l.tiltAcceleration * s * s,
		jerk = if l.jerk ~= nil then l.jerk * s * s * s else nil,
	}
end

function Motion.planMove(from: RestPose, to: RestPose, limits: Limits, available: number): MoveOutcome
	if not Vec.finite(available) or available < 0 then
		return { ok = false, reason = REASON.InvalidInput }
	end
	local pan = Motion.minimumDuration(to.pan - from.pan, limits.panVelocity, limits.panAcceleration, limits.jerk)
	local tilt = Motion.minimumDuration(to.tilt - from.tilt, limits.tiltVelocity, limits.tiltAcceleration, limits.jerk)
	if not pan.ok then
		return { ok = false, reason = pan.reason }
	end
	if not tilt.ok then
		return { ok = false, reason = tilt.reason }
	end
	local duration = math.max(pan.value, tilt.value)
	if duration > available + Motion.FIT_SLACK then
		return { ok = false, reason = REASON.Infeasible, required = duration }
	end
	return { ok = true, value = { duration = duration, panDuration = pan.value, tiltDuration = tilt.value } }
end

return table.freeze(Motion)
