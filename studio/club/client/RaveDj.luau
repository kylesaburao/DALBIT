--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the DJ front light and the level it follows.
--   RaveDj.dj(s, P), RaveDj.cone(s, P, across)
--                               -- the DJ front light (its level and accent) and the level it follows
-- ClubRave re-exports both. Pure: plain numbers and tables.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveDj. Mirror of studio/club/client/RaveDj.luau in the project folder.
local N = require("./RaveNames")
local RaveParams = require("./RaveParams")
local RaveFrame = require("./RaveFrame")

type Params = RaveParams.Params
type State = RaveFrame.State

local RaveDj = {}

-- The level the DJ front light follows (0..1 of its full) in state s at `across` (0 at the rig's middle line, 1 at its
-- sides, the same both sides): its level's fill with a kick on each beat falling over PulseBeats; through a drop, the
-- chase's band (ChaseSteps bands from the middle out, stepping a beat each, outward on even phrases) kicking ChaseKick;
-- a build ramping to full; black for the last GapBeats before a mapped drop, full for SlamBeats from it. Nil at Normal.
function RaveDj.cone(s: State, P: Params, across: number): number?
	local C = P.cones
	local L = C.levels[s.level]
	if L == nil then
		return nil
	end
	if s.beatsToDrop > 0 and s.beatsToDrop <= C.GapBeats then
		return 0
	elseif s.dropAge < C.SlamBeats then
		return 1
	elseif s.section == N.BUILD then
		return L.Fill + (1 - L.Fill) * s.buildProgress ^ C.RampCurve
	end
	local b = s.b
	local beat = math.floor(b)
	local env = math.exp(-(b - beat) / L.PulseBeats)
	local kick = L.Kick * env
	if s.section == N.DROP then
		local band = math.min(math.floor(math.clamp(across, 0, 1) * C.ChaseSteps), C.ChaseSteps - 1)
		local step = beat % C.ChaseSteps
		if (if s.dir > 0 then step else C.ChaseSteps - 1 - step) == band then
			kick = math.max(kick, L.ChaseKick * env)
		end
	end
	return L.Fill + (1 - L.Fill) * kick
end

-- The DJ front light in state s: its level (RaveDj.cone's at the rig's middle, never under the level's DjFloor) and
-- whether it takes the accent (DjAccentBeats from a drop), else white. Nil at Normal.
function RaveDj.dj(s: State, P: Params): (number?, boolean?)
	local L = P.cones.levels[s.level]
	if L == nil then
		return nil, nil
	end
	local level = RaveDj.cone(s, P, 0)
	assert(level ~= nil, "RaveDj.dj: the cone's level is nil at a level with cone values")
	return math.max(level, L.DjFloor), s.dropAge < P.cones.DjAccentBeats
end

return table.freeze(RaveDj)
