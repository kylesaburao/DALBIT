--!strict
-- MovePlan: how the heads change between two named looks (brief 85 item 5), timed under the head speed and acceleration
-- caps (the fixtures' ShowTypes.Limits, which round 2 item 10 raises 1.5x in Kit) by Motion.planMove, the rest-to-rest
-- move every head path already uses. A change every head makes together by one rule is a lit sweep (or a lit glide over
-- a long window) whose window ends on the bar line it lands on; only a change that can't fit its window lit is made
-- dark, in the time the slowest head needs. It never squeezes a move into a window too short (Motion's I12).
-- API:
--   MovePlan.decide(from, to, limits, kind, windowSeconds, landBeat, period) -> MoveDecision
--     from and to one pose per head (in the heads' order), limits each head's; kind the pattern's asked move
--     (CoordNames.Move); the window's length in seconds and the beat it lands on, and the seconds a beat (period).
--     The decision keeps the asked kind when every head's move fits the window, else Dark; its seconds the longest
--     head's need and its startBeat landBeat less those seconds in beats (a lit sweep starts at the window's start)
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_moveplan.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.MovePlan. Mirror of studio/club/client/Show/Coord/MovePlan.luau.
local CoordNames = require("./CoordNames")
local CoordStub = require("./CoordStub")
local CoordTypes = require("./CoordTypes")
local ShowTypes = require("../ShowTypes")

type RestPose = ShowTypes.RestPose
type Limits = ShowTypes.Limits

local MovePlan = {}

function MovePlan.decide(
	from: { RestPose },
	to: { RestPose },
	limits: { Limits },
	kind: CoordNames.MoveKind,
	windowSeconds: number,
	landBeat: number,
	period: number
): CoordTypes.MoveDecision
	return CoordStub.notBuilt(from, to, limits, kind, windowSeconds, landBeat, period)
end

return table.freeze(MovePlan)
