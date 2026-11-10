--!strict
-- LaserFrame: the laser engine's per-frame evaluation (brief 51 items 1, 16, 22, 23, 39, 41, 47, 52, 53, 55, 56 and 61),
-- over a track's compiled engine (LaserPlan). It looks the beat's stretch up and draws its layers into the venue's
-- layout, then turns each lit beam into its unit world direction (LaserDraw.aim) and its colour role:
--   - between tracks (before the first downbeat's stretch or past the track's end): the slow halo (item 56);
--   - REDUCE MOTION: the stretch's still ceiling, no motion and no flash, its colour fading from the last stretch's
--     (out.colourFrom, out.blend; item 52);
--   - ctx.force (STAFF, item 53; LASER SWEEP is the venue sweep, item 39; LaserForce.read's Force): from its atBeat
--     (a downbeat) to its untilBeat, its shape, or with none the stretch's own shape at its level;
--   - a build's dark beat before a drop (item 23): nothing lit;
--   - a peak drop's first bar (item 41): the star on its first beat, the sunburst to the bar's end, every laser of each;
--   - a build's last bar: its narrowing sweep (item 23);
--   - otherwise the hero layer and, in a drop, the accent layer (items 17 and 29).
-- Every layer steps at the end of each hold of engine.holdBeats beats (brief 55 item 19: a lit beam is still at most that
-- long; item 15: the hold ends with a step, not a blank): the frame's shift (LaserField.holdShift) alternates on one
-- grid counted from the track's first bar, so a beam held still from one stretch into the next still steps in time.
-- A layer whose shape lights no beam in a frame (none drawn, or every drawn beam outside its laser's aim span: a roof
-- shape whose beams thread no gap, a chase between its lasers) draws its first fallback that lights (Step.heroFallbacks,
-- Step.accentFallbacks: the layer's previous shapes, latest first) for that frame, warned with the shape
-- (Reason.Fallback); with none that lights it stays dark, warned with the shape (Reason.Dark; brief 55 item 15 and its
-- "no dark stretches"; hitAt's onset scan draws the same and warns nothing). Out.hero,
-- Out.accent and Out.epoch stay the stretch's own. A drop's first HitBeats of a beat are one shared hit on every lit
-- beam (item 55). A hit is a flash (white, item 47) only where the stretch has white hits, REDUCE MOTION is
-- off and the flash gate (the room's FlashGuard, item 61) accepts the hit's onset; otherwise the beam keeps its layer's
-- colour. A lit beam LaserDraw.aim refuses (its target outside its aim span) stays dark (item 92), warned with the
-- emitter's id (the caller's warn says each reason and detail once). Each lit beam carries its layer's index
-- (BeamOut.layer) and every frame its shapes' epoch (Out.epoch, the stretch part's, REDUCE MOTION stretch's, force's or between's;
-- LaserDraw's contract).
--
-- API:
--   LaserFrame.evaluate(engine, ctx, gate) -> Out     the frame, in engine.out (the same tables every frame)
--   LaserFrame.hitAt(engine, beat, emitters?) -> boolean   whether any drawn beam is in a hit at a beat, before aims
--                                                      and gates (engine.out.hero names the shape): the source of the
--                                                      flash onsets (LaserPlan). With emitters, it appends the id of
--                                                      each laser with a lit beam in the hit (emit's test: the beams a
--                                                      flash whitens), once per laser
--   LaserFrame.Reason                                  the warnings' reasons: Fallback (a layer's shape lit nothing and
--                                                      a fallback is drawn), Dark (nor did any fallback: it stays dark)
-- Pure: no Roblox API, no Kit, and no random source anywhere it requires (the engine's suite scans that). Allocation:
-- none but hitAt's emitters. State: the engine's buffers, rewritten every frame. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserFrame. Mirror of studio/club/client/Show/Laser/LaserFrame.luau. Test:
-- studio/club/tests/show/laser_engine.luau.
local BeatMap = require("../BeatMap")
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")
local LaserNames = require("./LaserNames")
local RoomTypes = require("../RoomTypes")

type Engine = LaserDraw.Engine
type Layer = LaserDraw.Layer
type Step = LaserDraw.Step
type Out = LaserDraw.Out

local PHASE = LaserNames.Phase
local COLOUR = LaserNames.Colour
local LAYERS = LaserDraw.Layers
-- no fallbacks (the build's narrowing sweep)
local NONE: { Layer } = table.freeze({})

local LaserFrame = {}

-- the reasons drawIn warns with when a layer's shape lights no beam in a frame (the header)
LaserFrame.Reason = table.freeze({
	Fallback = "a layer's shape lights no beam in a frame; a previous shape stays lit",
	Dark = "a layer's shape lights no beam in a frame and no earlier shape does; it stays dark",
})

-- the index of the item holding beat in a list with these starts, ending at endBeat; 0 when none
local function indexAt(starts: { number }, endBeat: number, beat: number): number
	if not BeatMap.isFinite(beat) or beat >= endBeat then
		return 0
	end
	return BeatMap.bisectRight(starts, beat)
end

-- the frame's timing at a beat, for a shape counted from bar shapeBar over shapeBars bars, stepping on the engine's
-- holds unless still (between tracks and under REDUCE MOTION: no step)
local function time(
	engine: Engine,
	beat: number,
	shapeBar: number,
	shapeBars: number,
	turnBars: number,
	stepped: boolean,
	still: boolean
)
	local f = engine.frame
	local k = indexAt(engine.barStarts, engine.endBeat, beat)
	local rig = engine.rig
	if k == 0 then
		-- between tracks: bars counted from the track's start
		f.bar, f.beat, f.energy = (beat - engine.barStarts[1]) / rig.barBeats, beat % rig.barBeats, 0
		k = 1
	else
		local bar = engine.bars[k]
		local into = beat - bar.startBeat
		f.bar = k - shapeBar + into / (bar.endBeat - bar.startBeat)
		f.beat, f.energy = into, bar.energy
	end
	if still then
		f.bar = 0
	end
	f.length, f.turnBars, f.barBeats, f.chaseStep = shapeBars, turnBars, rig.barBeats, engine.chaseStep
	if stepped then
		f.hold, f.holdBeats = (beat - engine.barStarts[1]) // engine.holdBeats, engine.holdBeats
		f.shift = LaserField.holdShift(rig.layout.tuning, f.hold)
	else
		f.hold, f.holdBeats, f.shift = 0, turnBars * rig.barBeats, 0
	end
	local x, y, z = LaserField.meetPoint(rig.layout.anchors, rig.layout.tuning, engine.hops[k], rig.layout.meetZ)
	f.meet.x, f.meet.y, f.meet.z = x, y, z
end

-- draws a layer; whether any of its beams lights: drawn lit with its target inside its laser's aim span
local function drawLayer(engine: Engine, layer: Layer): boolean
	local rig = engine.rig
	local layout = rig.layout
	LaserDraw.draw(layer.level, layer.shape, layout, engine.frame, layer.members, layer.oneBeam)
	for _, i in layer.members do
		engine.owner[i] = layer
	end
	for _, i in layer.members do
		for _, beam in layout.beams[i] do
			if beam.lit and LaserDraw.aim(rig, i, beam) then
				return true
			end
		end
	end
	return false
end

-- clears a drawn layer that lit nothing: its members' beams dark and unowned
local function undraw(engine: Engine, layer: Layer)
	local layout = engine.rig.layout
	for _, i in layer.members do
		engine.owner[i] = nil
		for _, beam in layout.beams[i] do
			beam.lit, beam.hit = false, false
		end
	end
end

-- a stretch's layer at the beat, or its first fallback that lights in a frame where it lights nothing (the header);
-- loud: warn (evaluate does; hitAt's onset scan doesn't)
local function drawIn(engine: Engine, layer: Layer?, fallbacks: { Layer }, step: Step, beat: number, loud: boolean)
	if layer == nil then
		return
	end
	time(engine, beat, step.shapeBar, step.shapeBars, step.turnBars, true, false)
	if drawLayer(engine, layer) then
		return
	end
	undraw(engine, layer)
	for _, fallback in fallbacks do
		if drawLayer(engine, fallback) then
			if loud then
				engine.rig.warn(LaserFrame.Reason.Fallback, layer.shape)
			end
			return
		end
		undraw(engine, fallback)
	end
	if loud then
		engine.rig.warn(LaserFrame.Reason.Dark, layer.shape)
	end
end

-- the stretch's layers at the beat (the header's order after REDUCE MOTION and force); the drop's shared hit flag
local function drawStep(engine: Engine, step: Step, beat: number, loud: boolean): boolean
	local out = engine.out
	out.phase = step.phase
	local first = engine.bars[step.startBar]
	local inSweep = step.sweep ~= nil and beat >= engine.bars[step.endBar].startBeat
	local starEpoch, sunburstEpoch, sweepEpoch = step.starEpoch, step.sunburstEpoch, step.sweepEpoch
	if starEpoch ~= nil and sunburstEpoch ~= nil and beat < first.endBeat then
		out.epoch = if beat < first.startBeat + 1 then starEpoch else sunburstEpoch
	elseif inSweep and sweepEpoch ~= nil then
		out.epoch = sweepEpoch
	else
		out.epoch = step.epoch
	end
	local darkBeat = step.darkBeat
	if darkBeat ~= nil and beat >= darkBeat and beat < darkBeat + 1 then
		return false
	end
	local star, sunburst = step.star, step.sunburst
	if star ~= nil and sunburst ~= nil and beat < first.endBeat then
		local layer = if beat < first.startBeat + 1 then star else sunburst
		out.hero = layer.shape
		time(engine, beat, step.startBar, step.shapeBars, step.turnBars, true, false)
		drawLayer(engine, layer)
		return beat - first.startBeat < engine.hitBeats
	end
	local hero = if inSweep then step.sweep else step.hero
	drawIn(engine, hero, if inSweep then NONE else step.heroFallbacks, step, beat, loud)
	drawIn(engine, step.accent, step.accentFallbacks, step, beat, loud)
	out.hero = if hero ~= nil then hero.shape else nil
	out.accent = if step.accent ~= nil then step.accent.shape else nil
	return step.dropStart and beat - first.startBeat < engine.hitBeats
end

-- the forced layer at the beat, when a force holds it; whether one drew
local function drawForce(engine: Engine, ctx: LaserDraw.Context): boolean
	local force = ctx.force
	if force == nil or ctx.beat < force.atBeat or ctx.beat >= force.untilBeat then
		return false
	end
	local shape = force.shape
	local layer: Layer? = nil
	if shape ~= nil then
		layer = engine.forced[LaserDraw.key(force.level, shape)]
	else
		local step = engine.steps[indexAt(engine.stepStarts, engine.endBeat, force.atBeat)]
		layer = if step ~= nil then step.atLevel[force.level] else nil
	end
	if layer == nil then
		return false
	end
	engine.out.hero = layer.shape
	local epoch = engine.forcedEpoch[LaserDraw.key(layer.level, layer.shape)]
	engine.out.epoch = if epoch ~= nil then epoch else engine.betweenEpoch
	local k = math.max(1, indexAt(engine.barStarts, engine.endBeat, force.atBeat))
	local bars = (force.untilBeat - force.atBeat) / engine.rig.barBeats
	time(engine, ctx.beat, k, bars, engine.rig.layout.tuning.TurnBars.Drop, true, false)
	drawLayer(engine, layer)
	engine.out.hero = layer.shape
	return true
end

local function drawReduced(engine: Engine, beat: number)
	local out = engine.out
	local k = indexAt(engine.reducedStarts, engine.endBeat, beat)
	local stretch = engine.reduced[k]
	local layer = if stretch ~= nil then stretch.layer else engine.between
	out.epoch = if stretch ~= nil then stretch.epoch else engine.betweenEpoch
	if layer == nil then
		return
	end
	time(engine, beat, 1, 1, engine.rig.layout.tuning.TurnBars.Calm, false, true)
	drawLayer(engine, layer)
	out.hero = layer.shape
	if stretch ~= nil then
		out.colourFrom = stretch.from
		out.blend = math.clamp((beat - stretch.startBeat) / engine.rig.tuning.ReduceFadeBeats, 0, 1)
	end
end

local function drawBetween(engine: Engine, beat: number)
	local layer = engine.between
	engine.out.phase = PHASE.Between
	engine.out.epoch = engine.betweenEpoch
	if layer ~= nil then
		time(engine, beat, 1, 1, engine.rig.layout.tuning.TurnBars.Calm, false, false)
		drawLayer(engine, layer)
		engine.out.hero = layer.shape
	end
end

local function reset(engine: Engine)
	LaserField.clear(engine.rig.layout)
	local out = engine.out
	for i, beams in out.beams do
		engine.owner[i] = nil
		for _, b in beams do
			b.lit, b.flash, b.bright, b.layer = false, false, 0, LAYERS.None
		end
	end
	out.lit, out.hero, out.accent, out.blend = 0, nil, nil, 1
	out.phase, out.epoch = PHASE.Between, engine.betweenEpoch
end

-- draws the beat's layers; whether the drop's shared hit is on
local function drawAll(engine: Engine, ctx: LaserDraw.Context): boolean
	local beat = ctx.beat
	if ctx.reduceMotion then
		drawReduced(engine, beat)
		return false
	end
	if drawForce(engine, ctx) then
		return false
	end
	local step = engine.steps[indexAt(engine.stepStarts, engine.endBeat, beat)]
	if step == nil or step.phase == PHASE.Between then
		drawBetween(engine, beat)
		return false
	end
	return drawStep(engine, step, beat, ctx ~= engine.scan)
end

-- whether the gate accepts the flash onset holding the beat
local function gated(engine: Engine, gate: RoomTypes.FlashGate?, beat: number): boolean
	if gate == nil then
		return true
	end
	local k = BeatMap.bisectRight(engine.onsetBeats, beat)
	return k > 0 and gate(engine.onsetTimes[k])
end

-- one lit beam of the layout into the output
local function emit(engine: Engine, i: number, k: number, shared: boolean, flashOk: boolean)
	local rig = engine.rig
	local beam = rig.layout.beams[i][k]
	local b = engine.out.beams[i][k]
	local layer = engine.owner[i]
	local ok, dx, dy, dz = LaserDraw.aim(rig, i, beam)
	if not ok or layer == nil then
		rig.warn("a drawn beam's target is outside its laser's aim span; it stays dark", rig.layout.emitters[i].id)
		return
	end
	b.x, b.y, b.z, b.dx, b.dy, b.dz = beam.x, beam.y, beam.z, dx, dy, dz
	b.lit, b.bright, b.colour, b.layer = true, layer.bright, layer.colour, layer.index
	if (beam.hit or shared) and flashOk then
		b.flash, b.colour = true, COLOUR.White
	end
	engine.out.lit += 1
end

function LaserFrame.evaluate(engine: Engine, ctx: LaserDraw.Context, gate: RoomTypes.FlashGate?): Out
	reset(engine)
	local shared = drawAll(engine, ctx)
	local step = engine.steps[indexAt(engine.stepStarts, engine.endBeat, ctx.beat)]
	local white = not ctx.reduceMotion and step ~= nil and step.whiteHits and ctx.force == nil
	local flashOk = white and gated(engine, gate, ctx.beat)
	local layout = engine.rig.layout
	for _, i in layout.order do
		for k, beam in layout.beams[i] do
			if beam.lit then
				emit(engine, i, k, shared, flashOk)
			end
		end
	end
	return engine.out
end

function LaserFrame.hitAt(engine: Engine, beat: number, emitters: { string }?): boolean
	reset(engine)
	local ctx = engine.scan
	ctx.beat = beat
	local shared = drawAll(engine, ctx)
	local layout = engine.rig.layout
	local any = false
	for _, i in layout.order do
		for _, beam in layout.beams[i] do
			if beam.lit and (beam.hit or shared) then
				if emitters == nil then
					return true
				end
				any = true
				table.insert(emitters, layout.emitters[i].id)
				break
			end
		end
	end
	return any
end

return table.freeze(LaserFrame)
