--!strict
-- LaserFrame: the laser engine's per-frame evaluation (brief 51 items 1, 16, 22, 23, 39, 41, 47, 52, 53, 55, 56 and 61),
-- over a track's compiled engine (LaserPlan). It looks the beat's stretch up and draws its layers into the venue's
-- layout, then turns each lit beam into its unit world direction (LaserDraw.aim) and its colour role:
--   - between tracks (before the first downbeat's stretch or past the track's end): the slow halo (item 56);
--   - REDUCE MOTION: the stretch's still ceiling, no motion and no flash, its colour fading from the last stretch's
--     (out.colourFrom, out.blend; item 52);
--   - ctx.force (STAFF, item 53; LASER SWEEP is the venue sweep, item 39; LaserForce.read's Force): from its atBeat
--     (a downbeat) to its untilBeat, its shape, or with none the stretch's own shape at its level, drawn on every laser
--     that can draw it in a frame where the stretch's own layer lights nothing (brief 76 item 21);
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
-- (Reason.Fallback); with none, a drop accent whose hero is lit fires its lasers along their own facing
-- (LaserVenueShapes.facing, brief 76 item 4, warned as a fallback); else it stays dark, warned with the shape
-- (Reason.Dark; brief 55 item 15 and its
-- "no dark stretches"; hitAt's onset scan draws the same and warns nothing). A shape dark at the frame by its own rule
-- (LaserSnapShapes.darkByDesign, brief 76 item 14: the shockwave past its opening, the strobe lattice between flashes)
-- stays dark there, with no fallback and no warning, and a drop's accent stays dark with its hero there (in sync). Out.hero,
-- Out.accent and Out.epoch stay the stretch's own. Each frame draws its stretch's own sync mode (Step.sync into
-- Frame.sync; nil, together, between tracks, under REDUCE MOTION and under a force).
-- Firing (brief 76 items 1, 2, 5, 24 and 25): every frame carries the engine's flash floors (Engine.flashOn and
-- flashGap, LaserFire.floors), the least a self-firing shape's flash lasts and the least gap between two. A stretch
-- with a firing record (Step.fire: main, build and drop) lights its drawn beams only in its bursts (LaserFire), after
-- drawing and its fallbacks, and only where the flash gate accepts the burst's onset (LaserPlanOnsets: every burst
-- start is a flash on each laser it lights); a refused burst stays dark. A layer whose shape fires its own beams (the
-- Chase family, the strobe lattice and the shockwave: UNCHOPPED) isn't chopped. A burst that starts and ends between
-- two frames shows on the later one. A frame in a different burst than the earlier frame showed is off, so an off
-- frame lies between any two bursts shown, however slow the client (Engine.lastBeat and lastBurst, cleared by a seek
-- back or a step of a burst gap or more, which is a jump, not a next frame); a slow client still shows each fired pulse.
-- REDUCE MOTION, a force, between tracks and a steady frame
-- (ctx.steady: no room show plays, item 22) stay steady; a steady frame has no white hit and no flare either.
-- Hits (items 7 and 17): every drop downbeat's first HitBeats is one shared hit, a white flash on every lit beam, when
-- the stretch has white hits, REDUCE MOTION is off, no force holds and the flash gate accepts the downbeat's onset; with
-- the stretch's whole-rig hit layer (Step.hit, Kit.LaserEngine.Engine.DownbeatHitWholeRig) it lights the venue sweep
-- on every laser (LaserPlanOnsets), a laser that can't draw it along its own facing (LaserVenueShapes.facing), past
-- the beam cap, as the peak burst does, all together (no sync: none dark, none
-- lagging). A refused hit draws the stretch's own layers and fires as they do. A beam's own hit (a chase's, item 55) is
-- white only where the gate accepts the onset holding the beat. Each
-- lit beam flares (BeamOut.flare, item 9) from 1 at an accepted drop downbeat down to 0 over Flare.Beats; BeamOut.level
-- is the drawn beam's own level (LaserField's Beam.level: a calm fade, the starfield's flicker), 1 when unset. A lit beam LaserDraw.aim refuses (its target outside its aim span) stays dark (item 92), warned with the
-- emitter's id (the caller's warn says each reason and detail once). Each lit beam carries its layer's index
-- (BeamOut.layer) and every frame its shapes' epoch (Out.epoch, the stretch part's, REDUCE MOTION stretch's, force's or between's;
-- LaserDraw's contract; a coordination frame whose looks draw takes their epoch, LaserCoordEpoch's on Engine.coordEpoch, a
-- record made on the first such frame, moving exactly when the looks drawn change).
--
-- The coordination layer (brief 85 items 4 and 7; ctx.coord, LaserDraw.Coord): with no force holding, a frame with
-- ctx.coord draws its looks, REDUCE MOTION's reduced looks included (each a shape on the rig's members for it; a laser
-- with a plan on it, lookOf above 0, draws the look lookOf names when that look's figure holds it, else the first look
-- whose figure holds it, so every figure draws on its own lasers whichever plan's level shows there) or, with none, the
-- stretch's own layers as above (REDUCE MOTION's still ceiling under reduce motion), with no shared hit, no flare and no
-- burst chop: the pattern fires them. A beam a still figure draws (LaserDraw.isStill) rides its ring (BeamOut.ride true;
-- false on every other beam). Each laser then shows its drawn beams only at its coord level above 0 (its BeamOut.level,
-- bright 1, in its coord colour); a laser in a coord fire shows only where the gate accepts its fireTime (the room's
-- flash plan holds the layer's fires: LaserEngine.coordOnsets), as a flash, and never under reduce motion. A look
-- the rig has no members for (an unknown or unready shape) is warned (Reason.CoordLook) and not drawn; with none drawn
-- the stretch's layers are. Each look's draw sees engine.frame.coord as the one engine record (Engine.coordInput) holding
-- ctx.coord.value and the look's beams, nil again after it.
-- API:
--   LaserFrame.evaluate(engine, ctx, gate) -> Out     the frame, in engine.out (the same tables every frame)
--   LaserFrame.hitAt(engine, beat, emitters?) -> boolean   whether any drawn beam that shows (in a burst, or not
--                                                      chopped) is in a hit at a beat, before aims and gates
--                                                      (engine.out.hero names the shape): a source of the flash onsets
--                                                      (LaserPlanOnsets). With emitters, it appends the id of each laser
--                                                      with a lit beam in the hit (emit's test: the beams a flash
--                                                      whitens), once per laser
--   LaserFrame.litAt(engine, beat, chopped, free) -> boolean   whether any drawn beam shows at a beat, before aims
--                                                      and gates; appends the id of each laser with one, once per laser,
--                                                      to free when its layer fires its own beams, else to chopped (the
--                                                      bursts' onsets, LaserPlanOnsets)
--   LaserFrame.isChopped(shape) -> boolean             whether a layer of this shape fires by its stretch's bursts (the
--                                                      header: false for UNCHOPPED)
--   LaserFrame.Reason                                  the warnings' reasons: Fallback (a layer's shape lit nothing and
--                                                      a fallback is drawn), Dark (nor did any fallback: it stays dark)
-- Pure: no Roblox API, no Kit, and no random source anywhere it requires (the engine's suite scans that). Allocation:
-- none but hitAt's and litAt's emitters and, on a coordination look's first draw, its layer record and the engine's one coordInput. State: the engine's buffers, rewritten every frame, and Engine.lastBeat and lastBurst. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserFrame. Mirror of studio/club/client/Show/Laser/LaserFrame.luau. Test:
-- studio/club/tests/show/laser_engine.luau.
local BeatMap = require("../BeatMap")
local LaserCoordEpoch = require("./LaserCoordEpoch")
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")
local LaserFire = require("./LaserFire")
local LaserNames = require("./LaserNames")
local LaserSnapShapes = require("./LaserSnapShapes")
local LaserVenueShapes = require("./LaserVenueShapes")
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
-- a shape with no members on the rig (a coordination look it can't draw)
local NO_MEMBERS: { number } = table.freeze({})
-- the shapes that fire their own beams, so their layers take no chop (the header): the Chase family's (each switches its
-- beams on and off by its own steps), the strobe lattice (its own flashes) and the shockwave (lit only after each
-- downbeat)
local UNCHOPPED: { [string]: boolean } = {}
for shape, family in LaserNames.FamilyOf do
	if family == LaserNames.Family.Chase then
		UNCHOPPED[shape] = true
	end
end
UNCHOPPED[LaserNames.Shape.StrobeLattice] = true
UNCHOPPED[LaserNames.Shape.Shockwave] = true
table.freeze(UNCHOPPED)

local LaserFrame = {}

-- the reasons drawIn warns with when a layer's shape lights no beam in a frame (the header)
LaserFrame.Reason = table.freeze({
	Fallback = "a layer's shape lights no beam in a frame; a previous shape stays lit",
	Dark = "a layer's shape lights no beam in a frame and no earlier shape does; it stays dark",
	CoordLook = "a coordination look has no members on the venue's rig; the stretch's own layers are drawn",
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
	f.flashOn, f.flashGap = engine.flashOn, engine.flashGap
	if stepped then
		f.hold, f.holdBeats = (beat - engine.barStarts[1]) // engine.holdBeats, engine.holdBeats
		f.shift = LaserField.holdShift(rig.layout.tuning, f.hold)
	else
		f.hold, f.holdBeats, f.shift = 0, turnBars * rig.barBeats, 0
	end
	local x, y, z = LaserField.meetPoint(rig.layout.anchors, rig.layout.tuning, engine.hops[k], rig.layout.meetZ)
	f.meet.x, f.meet.y, f.meet.z = x, y, z
end

-- takes a drawn layer's members; whether any of its beams lights: drawn lit with its target inside its laser's aim span
local function lights(engine: Engine, layer: Layer): boolean
	local rig = engine.rig
	local layout = rig.layout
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

-- draws a layer; whether any of its beams lights (lights)
local function drawLayer(engine: Engine, layer: Layer): boolean
	LaserDraw.draw(layer.level, layer.shape, engine.rig.layout, engine.frame, layer.members, layer.oneBeam)
	return lights(engine, layer)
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

-- a stretch's layer at the beat, or its first fallback that lights in a frame where it lights nothing, or with facing
-- (an accent whose hero is lit) its lasers along their facing (the header); loud: warn (evaluate does; hitAt's onset
-- scan doesn't); whether it lit
local function drawIn(
	engine: Engine,
	layer: Layer?,
	fallbacks: { Layer },
	step: Step,
	beat: number,
	loud: boolean,
	facing: boolean
): boolean
	if layer == nil then
		return false
	end
	time(engine, beat, step.shapeBar, step.shapeBars, step.turnBars, true, false)
	if drawLayer(engine, layer) then
		return true
	end
	undraw(engine, layer)
	if LaserSnapShapes.darkByDesign(layer.shape, engine.rig.layout.tuning.Room.Snap, engine.frame) then
		return false
	end
	for _, fallback in fallbacks do
		if drawLayer(engine, fallback) then
			if loud then
				engine.rig.warn(LaserFrame.Reason.Fallback, layer.shape)
			end
			return true
		end
		undraw(engine, fallback)
	end
	if facing then
		LaserVenueShapes.facing(engine.rig.layout, engine.frame, layer.members, false)
		if lights(engine, layer) then
			if loud then
				engine.rig.warn(LaserFrame.Reason.Fallback, layer.shape)
			end
			return true
		end
		undraw(engine, layer)
	end
	if loud then
		engine.rig.warn(LaserFrame.Reason.Dark, layer.shape)
	end
	return false
end

-- the step holding a beat, nil past the track
local function stepAt(engine: Engine, beat: number): Step?
	return engine.steps[indexAt(engine.stepStarts, engine.endBeat, beat)]
end

-- the downbeat of the bar holding a beat, and the beat's share of a beat past it; nil outside the bars
local function downbeatOf(engine: Engine, beat: number): (number?, number)
	local k = indexAt(engine.barStarts, engine.endBeat, beat)
	if k == 0 then
		return nil, 0
	end
	local start = engine.bars[k].startBeat
	return start, beat - start
end

-- whether the gate accepts the onset at exactly this beat (a burst's or a downbeat's start; none there: refused)
local function acceptedAt(engine: Engine, gate: RoomTypes.FlashGate?, beat: number): boolean
	if gate == nil then
		return true
	end
	local k = BeatMap.bisectRight(engine.onsetBeats, beat)
	return k > 0 and engine.onsetBeats[k] == beat and gate(engine.onsetTimes[k])
end

-- whether the beat holds a drop downbeat's shared hit (the header): a white-hit stretch, and the gate accepts the
-- downbeat's onset
local function hitOn(engine: Engine, step: Step?, beat: number, gate: RoomTypes.FlashGate?): boolean
	if step == nil or step.phase ~= PHASE.Drop or not step.whiteHits then
		return false
	end
	local downbeat, into = downbeatOf(engine, beat)
	return downbeat ~= nil and into < engine.hitBeats and acceptedAt(engine, gate, downbeat)
end

-- the flare at a beat (the header): 1 at an accepted white drop downbeat, down to 0 over Flare.Beats
local function flareAt(engine: Engine, step: Step?, beat: number, gate: RoomTypes.FlashGate?): number
	if step == nil or step.phase ~= PHASE.Drop or not step.whiteHits then
		return 0
	end
	local beats = engine.rig.tuning.Flare.Beats
	local downbeat, into = downbeatOf(engine, beat)
	if downbeat == nil or into >= beats or not acceptedAt(engine, gate, downbeat) then
		return 0
	end
	return 1 - into / beats
end

-- whether the stretch's bursts light the frame just drawn (the header), and the burst's start beat when one does: inside
-- the burst holding it, or (latch) a burst that started after the last frame; the gate accepts the burst's onset; and
-- it is the burst the previous frame showed (shown), when that one showed a burst, else the frame is off
local function burstOn(
	engine: Engine,
	step: Step?,
	beat: number,
	gate: RoomTypes.FlashGate?,
	last: number?,
	shown: number?
): (boolean, number?)
	local fire = if step ~= nil then step.fire else nil
	if fire == nil then
		return true, nil
	end
	local f = engine.frame
	local downbeat = downbeatOf(engine, beat)
	if downbeat == nil then
		return true, nil
	end
	local tuning = engine.rig.tuning.Fire
	local start, on = LaserFire.burst(tuning, fire, f)
	local at = downbeat + start
	local inside = f.beat - start < on
	if not inside and not (last ~= nil and at > last) then
		return false, nil
	end
	-- a step of a burst gap or more from the last frame is a jump, not a render frame after it: no burst carries over
	local every = LaserFire.grid(tuning, fire, f.bar)
	if shown ~= nil and last ~= nil and beat - last >= every then
		shown = nil
	end
	if shown ~= nil and shown ~= at then
		return false, nil
	end
	if not acceptedAt(engine, gate, at) then
		return false, nil
	end
	return true, at
end

-- the stretch's whole-rig hit layer at the beat, all together (no sync leaves a laser dark, as kaleidoscope's, or out
-- of step, as wave's); whether it lit
local function drawHit(engine: Engine, step: Step, beat: number): boolean
	local whole = step.hit
	if whole == nil then
		return false
	end
	time(engine, beat, step.shapeBar, step.shapeBars, step.turnBars, true, false)
	engine.frame.sync = nil
	LaserDraw.draw(whole.level, whole.shape, engine.rig.layout, engine.frame, whole.members, whole.oneBeam)
	LaserVenueShapes.facing(engine.rig.layout, engine.frame, whole.members, true)
	local drew = lights(engine, whole)
	engine.frame.sync = step.sync
	if not drew then
		undraw(engine, whole)
	end
	return drew
end

-- the stretch's layers at the beat (the header's order after REDUCE MOTION and force); whether the shared hit shows
local function drawStep(engine: Engine, step: Step, beat: number, loud: boolean, hit: boolean): boolean
	local out = engine.out
	out.phase = step.phase
	engine.frame.sync = step.sync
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
	local burst = star ~= nil and sunburst ~= nil and beat < first.endBeat
	local hero = if inSweep then step.sweep else step.hero
	if burst and star ~= nil and sunburst ~= nil then
		hero = if beat < first.startBeat + 1 then star else sunburst
	end
	out.hero = if hero ~= nil then hero.shape else nil
	out.accent = if not burst and step.accent ~= nil then step.accent.shape else nil
	-- the shared hit's whole-rig layer, the peak burst's downbeat included
	if hit and drawHit(engine, step, beat) then
		return true
	end
	if burst then
		time(engine, beat, step.startBar, step.shapeBars, step.turnBars, true, false)
		if hero ~= nil then
			drawLayer(engine, hero)
		end
		return hit
	end
	local heroLit = drawIn(engine, hero, if inSweep then NONE else step.heroFallbacks, step, beat, loud, false)
	-- a hero dark by its own rule (the lattice between flashes) leaves the accent dark in sync: no fallback, no facing
	-- beam, no warning (brief 76 item 4: "in sync with it, so they read as one picture")
	local heroDark = hero ~= nil
		and not heroLit
		and LaserSnapShapes.darkByDesign(hero.shape, engine.rig.layout.tuning.Room.Snap, engine.frame)
	if not heroDark then
		drawIn(engine, step.accent, step.accentFallbacks, step, beat, loud, heroLit)
	end
	return hit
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
		local step = stepAt(engine, force.atBeat)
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
	if not drawLayer(engine, layer) then
		-- the stretch's own layer (thinned to a pool) lights nothing: the shape on every laser that can draw it
		local whole = engine.forced[LaserDraw.key(layer.level, layer.shape)]
		if whole ~= nil and whole ~= layer then
			undraw(engine, layer)
			drawLayer(engine, whole)
		end
	end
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
	engine.frame.sync = nil
	local out = engine.out
	for i, beams in out.beams do
		engine.owner[i] = nil
		for _, b in beams do
			b.lit, b.flash, b.bright, b.layer, b.flare, b.level, b.ride = false, false, 0, LAYERS.None, 0, 1, false
		end
	end
	out.lit, out.hero, out.accent, out.blend = 0, nil, nil, 1
	out.phase, out.epoch = PHASE.Between, engine.betweenEpoch
end

-- draws the beat's layers; whether the shared hit shows, and the step whose bursts fire them (nil: steady)
local function drawAll(engine: Engine, ctx: LaserDraw.Context, step: Step?, hit: boolean): (boolean, Step?)
	local beat = ctx.beat
	if ctx.reduceMotion then
		drawReduced(engine, beat)
		return false, nil
	end
	if drawForce(engine, ctx) then
		return false, nil
	end
	if step == nil or step.phase == PHASE.Between then
		drawBetween(engine, beat)
		return false, nil
	end
	return drawStep(engine, step, beat, ctx ~= engine.scan, hit), step
end

-- whether the gate accepts the flash onset holding the beat
local function gated(engine: Engine, gate: RoomTypes.FlashGate?, beat: number): boolean
	if gate == nil then
		return true
	end
	local k = BeatMap.bisectRight(engine.onsetBeats, beat)
	return k > 0 and gate(engine.onsetTimes[k])
end

-- whether laser i's drawn beams show this frame: in the shared hit, in a burst, or its layer fires its own beams
local function shows(engine: Engine, i: number, shared: boolean, bursting: boolean): boolean
	local layer = engine.owner[i]
	return shared or bursting or (layer ~= nil and UNCHOPPED[layer.shape] == true)
end

-- one lit beam of the layout into the output
local function emit(engine: Engine, i: number, k: number, shared: boolean, flashOk: boolean, flare: number)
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
	local level = beam.level
	b.flare, b.level = flare, if level ~= nil then level else 1
	if shared or (beam.hit and flashOk) then
		b.flash, b.colour = true, COLOUR.White
	end
	engine.out.lit += 1
end

-- the coordination look's layer record on the engine (made on its first draw, its members rewritten each draw) and the
-- rig's members for the shape; nil when the rig has none for it
local function coordLayer(engine: Engine, look: string): (Layer?, { number })
	local level = LaserDraw.levelOf(look)
	if level == nil then
		return nil, NO_MEMBERS
	end
	local key = LaserDraw.key(level, look)
	local members = engine.rig.members[key]
	if members == nil then
		return nil, NO_MEMBERS
	end
	local layers: { [string]: Layer } = engine.coordLayers or {}
	engine.coordLayers = layers
	local made = layers[key]
	if made == nil then
		made = {
			level = level,
			shape = look,
			members = {},
			colour = COLOUR.Hero,
			bright = 1,
			index = LAYERS.Hero,
			oneBeam = LaserDraw.oneBeam(look),
		}
		layers[key] = made
	end
	return made, members.members
end

-- the look laser i draws (an index into coord.looks; 0: none): with a plan on it (lookOf above 0), the look lookOf names
-- when its figure holds the laser, else the first look whose figure does, else lookOf's (the header)
local function lookFor(engine: Engine, coord: LaserDraw.Coord, i: number): number
	local own = coord.lookOf[i]
	if own == nil or own <= 0 then
		return 0
	end
	local layout = engine.rig.layout
	local looks = coord.looks
	if LaserDraw.inFigure(looks[own].shape, layout, i, looks[own].beams) then
		return own
	end
	for k = 1, coord.lookCount do
		if LaserDraw.inFigure(looks[k].shape, layout, i, looks[k].beams) then
			return k
		end
	end
	return own
end

-- the coordination looks drawn at the beat, each on the rig's members for its shape that draw it (lookFor); whether any
-- drew (the header)
local function drawLooks(engine: Engine, coord: LaserDraw.Coord, step: Step?, beat: number): boolean
	if coord.lookCount <= 0 then
		return false
	end
	if step ~= nil then
		time(engine, beat, step.shapeBar, step.shapeBars, step.turnBars, true, false)
	else
		time(engine, beat, 1, 1, engine.rig.layout.tuning.TurnBars.Calm, true, false)
	end
	local drew = false
	local scratch: LaserDraw.CoordInput = engine.coordInput or { value = coord.value, beams = nil }
	engine.coordInput = scratch
	for k = 1, coord.lookCount do
		local look = coord.looks[k]
		local layer, members = coordLayer(engine, look.shape)
		if layer == nil then
			engine.rig.warn(LaserFrame.Reason.CoordLook, look.shape)
		else
			table.clear(layer.members)
			for _, i in members do
				if lookFor(engine, coord, i) == k then
					table.insert(layer.members, i)
				end
			end
			-- the look's figure reads coord's value and the look's beams here (the figure modules' frame field)
			scratch.value, scratch.beams = coord.value, look.beams
			engine.frame.coord = scratch
			drawLayer(engine, layer)
			engine.frame.coord = nil
			engine.out.hero = look.shape
			drew = true
		end
	end
	return drew
end

-- one lit beam of a coordination frame into the output: level and colour the laser's coord, a flash when fire
local function emitCoord(engine: Engine, i: number, k: number, coord: LaserDraw.Coord, fire: boolean)
	local rig = engine.rig
	local beam = rig.layout.beams[i][k]
	local b = engine.out.beams[i][k]
	local ok, dx, dy, dz = LaserDraw.aim(rig, i, beam)
	if not ok then
		rig.warn("a drawn beam's target is outside its laser's aim span; it stays dark", rig.layout.emitters[i].id)
		return
	end
	b.x, b.y, b.z, b.dx, b.dy, b.dz = beam.x, beam.y, beam.z, dx, dy, dz
	b.lit, b.bright, b.colour, b.layer = true, 1, coord.colour[i], LAYERS.Hero
	b.flare, b.level, b.flash = 0, coord.level[i], fire
	local layer = engine.owner[i]
	b.ride = layer ~= nil and LaserDraw.isStill(layer.shape)
	engine.out.lit += 1
end

-- the frame under ctx.coord (the header)
local function evaluateCoord(
	engine: Engine,
	ctx: LaserDraw.Context,
	coord: LaserDraw.Coord,
	gate: RoomTypes.FlashGate?
): Out
	local beat = ctx.beat
	engine.lastBeat, engine.lastBurst = beat, nil
	local step = stepAt(engine, beat)
	if not drawLooks(engine, coord, step, beat) then
		drawAll(engine, ctx, step, false)
	else
		local epochs: LaserCoordEpoch.State = engine.coordEpoch
			or LaserCoordEpoch.new(engine.betweenEpoch, #engine.rig.layout.emitters)
		engine.coordEpoch = epochs
		engine.out.epoch = LaserCoordEpoch.at(epochs, coord.looks, coord.lookCount, coord.lookOf)
	end
	local layout = engine.rig.layout
	for _, i in layout.order do
		local level = coord.level[i]
		if level ~= nil and level > 0 and engine.owner[i] ~= nil then
			local fire = coord.fire[i] == true and not ctx.reduceMotion
			if not fire or gate == nil or gate(coord.fireTime[i]) then
				for k, beam in layout.beams[i] do
					if beam.lit then
						emitCoord(engine, i, k, coord, fire)
					end
				end
			end
		end
	end
	return engine.out
end

function LaserFrame.evaluate(engine: Engine, ctx: LaserDraw.Context, gate: RoomTypes.FlashGate?): Out
	reset(engine)
	local coord = ctx.coord
	if coord ~= nil and ctx.force == nil then
		return evaluateCoord(engine, ctx, coord, gate)
	end
	local beat = ctx.beat
	local last = engine.lastBeat
	if last ~= nil and beat < last then
		last = nil
		engine.lastBurst = nil
	end
	engine.lastBeat = beat
	local step = stepAt(engine, beat)
	local steady = ctx.steady == true
	local plain = not ctx.reduceMotion and ctx.force == nil and not steady
	local shared, fired = drawAll(engine, ctx, step, plain and hitOn(engine, step, beat, gate))
	local flashOk = plain and step ~= nil and step.whiteHits and gated(engine, gate, beat)
	local bursting, shown = true, nil
	if not steady then
		bursting, shown = burstOn(engine, fired, beat, gate, last, engine.lastBurst)
	end
	engine.lastBurst = shown
	local flare = if plain then flareAt(engine, step, beat, gate) else 0
	local layout = engine.rig.layout
	for _, i in layout.order do
		if shows(engine, i, shared, bursting) then
			for k, beam in layout.beams[i] do
				if beam.lit then
					emit(engine, i, k, shared, flashOk, flare)
				end
			end
		end
	end
	return engine.out
end

-- the scan at a beat (hitAt, litAt): draws it as the onset scan does (no gate, no latch, no warning) and appends each
-- laser that shows a lit beam (in a hit, when hits) once, to free when its layer fires its own beams and free is given,
-- else to emitters; whether any does
local function scan(engine: Engine, beat: number, emitters: { string }?, free: { string }?, hits: boolean): boolean
	reset(engine)
	local ctx = engine.scan
	ctx.beat = beat
	local step = stepAt(engine, beat)
	local shared, fired = drawAll(engine, ctx, step, hitOn(engine, step, beat, nil))
	local bursting = burstOn(engine, fired, beat, nil, nil, nil)
	local layout = engine.rig.layout
	local any = false
	for _, i in layout.order do
		if shows(engine, i, shared, bursting) then
			for _, beam in layout.beams[i] do
				if beam.lit and (not hits or beam.hit or shared) then
					if emitters == nil then
						return true
					end
					any = true
					local layer = engine.owner[i]
					local own = free ~= nil and not shared and layer ~= nil and UNCHOPPED[layer.shape] == true
					table.insert(if own and free ~= nil then free else emitters, layout.emitters[i].id)
					break
				end
			end
		end
	end
	return any
end

function LaserFrame.hitAt(engine: Engine, beat: number, emitters: { string }?): boolean
	return scan(engine, beat, emitters, nil, true)
end

function LaserFrame.litAt(engine: Engine, beat: number, chopped: { string }, free: { string }): boolean
	return scan(engine, beat, chopped, free, false)
end

function LaserFrame.isChopped(shape: string): boolean
	return UNCHOPPED[shape] ~= true
end

return table.freeze(LaserFrame)
