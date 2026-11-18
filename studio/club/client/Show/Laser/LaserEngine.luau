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
--   LaserEngine.evaluate(engine, ctx, gate) -> Out         per frame: ctx { beat, songTime, reduceMotion, force?,
--                                                         steady? }, gate the lasers' FlashGate (FlashGuard.gate) or nil;
--                                                         allocates nothing
--   LaserEngine.onsets(engine, startBeat, endBeat, beatTime, priority, out) -> number
--     the flash onsets in [startBeat, endBeat), appended in the form Show/Lasers.onsets gives RoomShow and FlashGuard
--   LaserEngine.forceBars(engine, level, shape, atBeat) -> number?   a STAFF force's length (LaserForce's bars)
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserEngine. Mirror of
-- studio/club/client/Show/Laser/LaserEngine.luau. Test: studio/club/tests/show/laser_engine.luau.
local LaserDraw = require("./LaserDraw")
local LaserFrame = require("./LaserFrame")
local LaserPlan = require("./LaserPlan")

export type Rig = LaserDraw.Rig
export type Engine = LaserDraw.Engine
export type Out = LaserDraw.Out
export type BeamOut = LaserDraw.BeamOut
export type Context = LaserDraw.Context
export type Force = LaserDraw.Force
export type RigInput = LaserDraw.RigInput
export type CompileInput = LaserPlan.Input

local LaserEngine = {}

LaserEngine.Layers = LaserDraw.Layers
LaserEngine.rig = LaserPlan.rig
LaserEngine.compile = LaserPlan.compile
LaserEngine.evaluate = LaserFrame.evaluate
LaserEngine.onsets = LaserPlan.onsets
LaserEngine.forceBars = LaserPlan.forceBars

return table.freeze(LaserEngine)
