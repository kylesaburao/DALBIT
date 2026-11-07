--!strict
-- LaserEngine: the laser engine's one entry for both show venues (brief 51 items 58, 64, 66 and 79; slice 4). A venue is
-- prepared once (which emitters throw each shape on today's rig), then each track compiles on it, then every frame
-- evaluates. The parts:
--   LaserSelect  -- prepare: the venue's layout, its spans opened by item 79's rule and each shape's throwers (every
--                -- beam inside its span on sampled frames, LaserDraw.aim; no ray traced in game, item 87)
--   LaserPlan    -- compile: the track's SectionMap and LaserScore, its stretches' layers (fallbacks along the menu,
--                -- the beam cap, the accent's share, the burst, the build's steps), its REDUCE MOTION stretches, its
--                -- forceable layers and its flash onsets
--   LaserFrame   -- evaluate: the frame's beams, each a target, a unit world direction from its lens, a brightness, a
--                -- colour role and a flash flag, in buffers reused every frame
-- evaluate's require graph holds no random source: the keyed pick of LaserScore runs at compile only. Nothing the engine
-- requires traces a ray: the first-hit rule (studio/club/tests/show/LaserRay.luau) is the engine's suite's proof.
--
-- API:
--   LaserEngine.prepare(input) -> Outcome<Rig>            once per venue (LaserSelect.Input); Infeasible when no live
--                                                         emitter throws a shape (the venue keeps its own looks)
--   LaserEngine.job(input) -> Job                         the same spread over frames: job.step() until an outcome
--   LaserEngine.compile(input) -> Outcome<Engine>         once per track on a prepared venue (LaserPlan.Input)
--   LaserEngine.evaluate(engine, ctx, gate) -> Out         per frame: ctx { beat, songTime, reduceMotion, force? }, gate
--                                                         the lasers' FlashGate (FlashGuard.gate) or nil; allocates nothing
--   LaserEngine.onsets(engine, startBeat, endBeat, beatTime, priority, out) -> number
--     the flash onsets in [startBeat, endBeat), appended in the form Show/Lasers.onsets gives RoomShow and FlashGuard
--   LaserEngine.forceBars(engine, level, shape, atBeat) -> number?   a STAFF force's length (LaserForce's bars)
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserEngine. Mirror of
-- studio/club/client/Show/Laser/LaserEngine.luau. Test: studio/club/tests/show/laser_engine.luau.
local LaserDraw = require("./LaserDraw")
local LaserFrame = require("./LaserFrame")
local LaserPlan = require("./LaserPlan")
local LaserSelect = require("./LaserSelect")

export type Rig = LaserDraw.Rig
export type Engine = LaserDraw.Engine
export type Out = LaserDraw.Out
export type BeamOut = LaserDraw.BeamOut
export type Context = LaserDraw.Context
export type Force = LaserDraw.Force
export type PrepareInput = LaserSelect.Input
export type CompileInput = LaserPlan.Input
export type Job = LaserSelect.Job

local LaserEngine = {}

LaserEngine.prepare = LaserSelect.prepare
LaserEngine.job = LaserSelect.job
LaserEngine.compile = LaserPlan.compile
LaserEngine.evaluate = LaserFrame.evaluate
LaserEngine.onsets = LaserPlan.onsets
LaserEngine.forceBars = LaserPlan.forceBars

return table.freeze(LaserEngine)
