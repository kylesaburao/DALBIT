--!strict
-- LaserEngine: the laser engine's one entry for both show venues (brief 51 items 58, 64, 66, 79 and 92). A venue's record
-- is built once, cheaply (no cast, no sampling), then each track compiles on it, then every frame evaluates. The parts:
--   LaserPlan    -- rig: the venue's layout, its spans opened by item 79's rule and every shape's members from the
--                -- layout (item 92: the engine selects nothing); compile: the track's SectionMap and LaserScore, its
--                -- stretches' layers (the members thinned to the beam cap, the accent's share, the burst, the build's
--                -- steps), its REDUCE MOTION stretches, its forceable layers, its shapes' epochs and its flash onsets
--   LaserFrame   -- evaluate: the frame's beams, each a target, a unit world direction from its lens, a brightness, a
--                -- colour role, a flash flag and its layer, and the frame's epoch, in buffers reused every frame
-- The renderer's contract (Out.epoch, BeamOut.layer) is LaserDraw's. evaluate's require graph holds no random source:
-- the keyed pick of LaserScore runs at compile only. Nothing here traces a ray: the renderer's per-beam cast (BeamCast)
-- is the hit test (item 92).
--
-- API:
--   LaserEngine.Layers                                    BeamOut.layer's values (LaserDraw.Layers)
--   LaserEngine.rig(input) -> Outcome<Rig>                once per venue (LaserDraw.RigInput); Infeasible, warned,
--                                                         when the venue has no live laser
--   LaserEngine.compile(input) -> Outcome<Engine>         once per track on a venue's record (LaserPlan.Input)
--   LaserEngine.evaluate(engine, ctx, gate) -> Out         per frame: ctx { beat, songTime, reduceMotion, force?, coord?,
--                                                         steady? }, gate the lasers' FlashGate (FlashGuard.gate) or nil;
--                                                         allocates nothing
--   LaserEngine.onsets(engine, startBeat, endBeat, beatTime, priority, out) -> number
--     the flash onsets in [startBeat, endBeat), appended in the form Show/Lasers.onsets gives RoomShow and FlashGuard
--   LaserEngine.forceBars(engine, level, shape, atBeat) -> number?   a STAFF force's length (LaserForce's bars)
--   LaserEngine.coordOnsets(rig, fires, beatTime, priority, out) -> number
--     brief 85: the coordination layer's laser fires (LaserDraw.CoordFire, CoordResolve.laserFires') appended as flash
--     onsets in onsets' form, id CoordOnset .. ":" .. the beat (%.4f, as LaserPlanOnsets' ids), emitters the fired
--     lasers' ids, so the room's flash plan holds them and the gate accepts the frames' fires (ctx.coord)
--   LaserEngine.CoordOnset                                the coordination layer's onset id prefix
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserEngine. Mirror of
-- studio/club/client/Show/Laser/LaserEngine.luau. Test: studio/club/tests/show/laser_engine.luau.
local LaserDraw = require("./LaserDraw")
local LaserFrame = require("./LaserFrame")
local LaserPlan = require("./LaserPlan")
local ShowTypes = require("../ShowTypes")

export type Rig = LaserDraw.Rig
export type Engine = LaserDraw.Engine
export type Out = LaserDraw.Out
export type BeamOut = LaserDraw.BeamOut
export type Context = LaserDraw.Context
export type Force = LaserDraw.Force
export type Coord = LaserDraw.Coord
export type CoordFire = LaserDraw.CoordFire
export type CoordSpan = LaserDraw.CoordSpan
export type RigInput = LaserDraw.RigInput
export type CompileInput = LaserPlan.Input

local LaserEngine = {}

LaserEngine.CoordOnset = "coord"
-- an onset's id: its source and its beat to four places (LaserPlanOnsets' form)
local ONSET_ID = "%s:%.4f"

LaserEngine.Layers = LaserDraw.Layers
LaserEngine.rig = LaserPlan.rig
LaserEngine.compile = LaserPlan.compile
LaserEngine.evaluate = LaserFrame.evaluate
LaserEngine.onsets = LaserPlan.onsets
LaserEngine.forceBars = LaserPlan.forceBars

function LaserEngine.coordOnsets(
	rig: Rig,
	fires: { LaserDraw.CoordFire },
	beatTime: (beat: number) -> number,
	priority: number,
	out: { ShowTypes.Onset }
): number
	local before = #out
	local emitters = rig.layout.emitters
	for _, fire in fires do
		local ids: { string } = {}
		for _, i in fire.emitters do
			local emitter = emitters[i]
			if emitter ~= nil then
				table.insert(ids, emitter.id)
			end
		end
		if #ids > 0 then
			table.insert(out, {
				id = string.format(ONSET_ID, LaserEngine.CoordOnset, fire.beat),
				time = beatTime(fire.beat),
				priority = priority,
				emitters = ids,
			})
		end
	end
	return #out - before
end

return table.freeze(LaserEngine)
