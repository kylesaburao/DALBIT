--!strict
-- MovePlan: how the heads change between two named looks (brief 85 item 5), timed under the head speed and acceleration
-- caps (the fixtures' ShowTypes.Limits, which round 2 item 10 raises 1.5x in Kit) by Motion.planMove, the rest-to-rest
-- move every head path already uses. A change every head makes together by one rule is a lit sweep (or a lit glide over
-- a long window) whose window ends on the bar line it lands on; only a change that can't fit its window lit is made
-- dark, in the time the slowest head needs. It never squeezes a move into a window too short (Motion's I12).
-- API:
--   MovePlan.decide(from, to, limits, kind, windowBeats, landBeat, period) -> MoveDecision
--     from and to one pose per head (in the heads' order; HeadLooks.ends gives both ends the short way round), limits
--     each head's; kind the pattern's asked move (CoordNames.Move); the window's length in beats (the pattern's data,
--     per venue) and the beat it lands on (a bar line), and the seconds a beat (period). seconds is the slowest head's
--     need at its caps (Motion's bound, or the duration an Infeasible move requires):
--       Snap          no travel: seconds 0, startBeat landBeat
--       Sweep, Glide  every head's move fits the window: the asked kind, startBeat the window's start (landBeat less
--                     windowBeats)
--       Dark, or a Sweep or Glide some head can't make inside the window (Motion's Infeasible): Dark, startBeat
--                     landBeat less seconds in beats. An Infeasible lit move so shows as Dark with seconds over
--                     the window's and startBeat before the window's start: surfaced, never squeezed
--     Errors (a caller's mistake): lists of different lengths, a period that isn't positive and finite, a window that
--     isn't finite and non-negative, a landBeat that isn't finite, or limits Motion rejects (InvalidInput)
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_heads.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.MovePlan. Mirror of studio/club/client/Show/Coord/MovePlan.luau.
local CoordNames = require("./CoordNames")
local CoordTypes = require("./CoordTypes")
local Motion = require("../Motion")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type RestPose = ShowTypes.RestPose
type Limits = ShowTypes.Limits

local MODULE = "MovePlan"
local MOVE = CoordNames.Move
local INFEASIBLE = ShowNames.Reason.Infeasible

local MovePlan = {}

local function finite(x: number): boolean
	return x == x and math.abs(x) < math.huge
end

-- the slowest head's need in seconds, and whether every head fits windowSeconds
local function need(from: { RestPose }, to: { RestPose }, limits: { Limits }, windowSeconds: number): (number, boolean)
	local slowest, fits = 0, true
	for i, a in from do
		local move = Motion.planMove(a, to[i], limits[i], windowSeconds)
		if move.ok then
			slowest = math.max(slowest, move.value.duration)
		elseif move.reason == INFEASIBLE and move.required ~= nil then
			slowest, fits = math.max(slowest, move.required), false
		else
			error(string.format("%s: head %d's move is %s", MODULE, i, move.reason))
		end
	end
	return slowest, fits
end

function MovePlan.decide(
	from: { RestPose },
	to: { RestPose },
	limits: { Limits },
	kind: CoordNames.MoveKind,
	windowBeats: number,
	landBeat: number,
	period: number
): CoordTypes.MoveDecision
	if #from ~= #to or #from ~= #limits then
		error(string.format("%s: %d from poses, %d to poses, %d limits", MODULE, #from, #to, #limits))
	end
	if not (finite(period) and period > 0 and finite(windowBeats) and windowBeats >= 0 and finite(landBeat)) then
		error(string.format("%s: window %s beats, land beat %s, period %s s", MODULE, windowBeats, landBeat, period))
	end
	if kind == MOVE.Snap then
		return { kind = MOVE.Snap, seconds = 0, startBeat = landBeat }
	end
	local seconds, fits = need(from, to, limits, windowBeats * period)
	if kind == MOVE.Dark or not fits then
		return { kind = MOVE.Dark, seconds = seconds, startBeat = landBeat - seconds / period }
	end
	return { kind = kind, seconds = seconds, startBeat = landBeat - windowBeats }
end

return table.freeze(MovePlan)
