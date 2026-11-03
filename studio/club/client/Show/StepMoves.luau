--!strict
-- The show core's discrete pose steps (brief 41 item 15): one fixture's held poses, each entered by a rest-to-rest
-- move that lands on its step's first beat, as Hammer.aim reads them (Hammer.HammerHold), so a stepping family plans
-- its holds here and aims by Hammer.aim. Per step k with target targets[k] (nil: no target) and first-beat time
-- times[k] in song seconds:
--   - the pose is Aim.aimAt's nearest the previous step's pose (the first nearest rest); an unreachable or missing
--     target gives pan and tilt nil with its reason (Unreachable for a missing one), never a clamped pose (I12), and
--     the step after one is entered without a planned move;
--   - the first step has no planned move (the cue's entry is followed at the renderer's caps);
--   - every later step is reached by Motion.planMove from the previous step's pose under the limits, landing exactly
--     on times[k] and starting as late as it can, inside [times[k - 1], times[k]). A move that can't fit is
--     downgraded: the fixture holds the previous pose through the step, reason Downgraded, and is never squeezed.
--
-- API:
--   StepMoves.scaled(limits, s) -> Limits     the caps at motion scale s: velocity times s, acceleration times s^2,
--                                             jerk times s^3, so a move takes 1/s as long; the ranges unchanged
--   StepMoves.plan(fixture, rest, targets, times, limits) -> { HammerHold }   compile time, frozen
-- Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames, Aim, Hammer and Motion. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.StepMoves. Mirror of studio/club/client/Show/StepMoves.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Aim = require("./Aim")
local Hammer = require("./Hammer")
local Motion = require("./Motion")

type Fixture = ShowTypes.Fixture
type RestPose = ShowTypes.RestPose
type Limits = ShowTypes.Limits
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type HammerHold = Hammer.HammerHold

local REASON = ShowNames.Reason

local StepMoves = {}

function StepMoves.scaled(l: Limits, s: number): Limits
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

-- a step with no planned move
local function still(pan: number?, tilt: number?, reason: Reason?, rest: RestPose): HammerHold
	local from = if pan ~= nil and tilt ~= nil then { pan = pan, tilt = tilt } else rest
	return table.freeze({
		pan = pan,
		tilt = tilt,
		reason = reason,
		fromPan = from.pan,
		fromTilt = from.tilt,
		moveStart = 0,
		moveDuration = 0,
	})
end

-- the step entered from the previous reachable pose, or held at it when the move can't fit
local function moved(
	previous: RestPose,
	pose: RestPose,
	limits: Limits,
	windowStart: number,
	arrive: number
): HammerHold
	local plan = Motion.planMove(previous, pose, limits, arrive - windowStart)
	if not plan.ok then
		local reason: Reason = if plan.reason == REASON.Infeasible then REASON.Downgraded else plan.reason
		return still(previous.pan, previous.tilt, reason, previous)
	end
	return table.freeze({
		pan = pose.pan,
		tilt = pose.tilt,
		reason = nil,
		fromPan = previous.pan,
		fromTilt = previous.tilt,
		moveStart = arrive - plan.value.duration,
		moveDuration = plan.value.duration,
	})
end

-- one step's hold from its target and the previous step's pose
local function stepOf(
	fixture: Fixture,
	rest: RestPose,
	point: Vec3?,
	previous: RestPose?,
	limits: Limits,
	windowStart: number?,
	arrive: number
): HammerHold
	if point == nil then
		return still(nil, nil, REASON.Unreachable, rest)
	end
	local pose = Aim.aimAt(fixture, point, if previous ~= nil then previous else rest)
	if not pose.ok then
		return still(nil, nil, pose.reason, rest)
	end
	if previous == nil or windowStart == nil then
		return still(pose.value.pan, pose.value.tilt, nil, rest)
	end
	return moved(previous, pose.value, limits, windowStart, arrive)
end

function StepMoves.plan(
	fixture: Fixture,
	rest: RestPose,
	targets: { Vec3? },
	times: { number },
	limits: Limits
): { HammerHold }
	local holds: { HammerHold } = table.create(#times)
	local previous: RestPose? = nil
	for k, arrive in times do
		local windowStart = if k > 1 then times[k - 1] else nil
		local hold = stepOf(fixture, rest, targets[k], previous, limits, windowStart, arrive)
		holds[k] = hold
		local pan, tilt = hold.pan, hold.tilt
		previous = if pan ~= nil and tilt ~= nil then { pan = pan, tilt = tilt } else nil
	end
	return table.freeze(holds)
end

return table.freeze(StepMoves)
