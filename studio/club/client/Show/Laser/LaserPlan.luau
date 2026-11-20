--!strict
-- LaserPlan: a venue's record and a track's laser engine (brief 51 items 1, 17, 22, 23, 29, 41, 47, 52, 55 to 57, 79
-- and 92; brief 55 items 9, 15, 18 and 19). The engine selects nothing: no cast and no sampling here or anywhere it requires.
-- rig(input) builds a venue's record once, cheaply: its layout (LaserField.layout, each emitter's window its span,
-- which the shapes hold targets to: brief 55 items 30 and 31), its spans (the input's), its beam cap, and every
-- shape's members from the layout: the live lasers in azimuth order (layout.order) at every level, the venue's core
-- (layout.core) for a roof shape (LaserVenueShapes.Roof), less at the venue level each laser that can never light the
-- shape (LaserVenueShapes.canLight: a laser whose halo point opposite stands behind it is left out of the halo, as
-- brief 55 item 32 leaves a laser out of the star, so thinning and turns pick only lasers that light it), each with
-- the most beams one lights (1 for a shape that lights one beam per laser, LaserVenueShapes.OneBeam; else the most fan
-- beams of its members, LaserField.fanBeams).
-- compile builds the track's SectionMap and LaserScore, then turns each score slot into a stretch (LaserDraw.Step) of
-- layers:
--   - a layer's shape is the slot's; a shape with no members (a venue with no live laser) leaves its layer dark, warned;
--   - its members: the shape's, thinned to the beam cap (Tuning.BeamCap over the most beams one lights) by a fixed rule
--     with no random draw: units (a mirrored pair together, else one laser) in azimuth order, the most n of them that
--     fit taken evenly round the venue (LaserFit's thin rule), taking turns (brief 55 item 33, LaserFit's turns): a run
--     of stretches drawing one hero and accent shape keeps one set, and each new run of the same energy step that thins
--     the same lasers to the same count keeps the units kept least so far, spread round the venue; a stretch's
--     fallbacks, a forced shape and the between look keep the even set. REDUCE MOTION's stretches take turns too, each its own run. A roof shape numbers its
--     spokes round its drawers, so it is drawn by its whole core or not at all, one beam per laser as a hero or a
--     hero's fallback (brief 55 item 25: within the cap); a drop with a roof hero gives the accent the other lasers.
--     The energy plan (brief 55 item 18, its steps EnergyStep's) builds in steps: the Calm step (calm sections, intros
--     and rests) lights at most CalmBeams beams (item 9), one per laser (each member's fan's middle beam,
--     Layer.oneBeam: a slow venue-wide sheet or halo, answer 3), so up to CalmBeams lasers spread evenly; the Groove
--     step (a main section) a fan move on every laser at one beam each, up to the cap, while the engine's MainAllLasers
--     holds (brief 76 item 16, LaserPlanLayers.everyLaser), and any other shape one neighbour group's lasers, at most
--     GrooveBeams beams, the group walking round the venue in azimuth order slot by slot; a build's groups join with its steps (item 23: ceil(groups * step / steps) of them
--     from the group after the last groove's), its turn quickening (LaserField.turnBars), its last bar narrowing to one
--     unit's fan sweep and its dark beat before the drop; a drop lights every laser, to the cap. An intro's slow
--     fan is one unit, its ceiling faint (IntroLevel; item 57). A drop's accent (item 29) takes at most AccentShare of
--     the lit lasers and of the beam budget, the hero the rest; the cap holds both together. A layer whose budget fits
--     none of its shape's lasers is empty, so its fallback shows;
--   - a peak drop's first bar (item 41) is the burst: every laser of the star on its first beat, of the sunburst to
--     the bar's end, past the cap;
--   - colours (items 24 and 47): the hero layer the slot's hero colour, the accent its accent colour; white on hits only
--     in drops (LaserFrame);
--   - every layer steps at the end of each hold (LaserFrame): the score's holdBeats (brief 55 item 19);
--   - each layer's fallbacks (brief 55 item 15, LaserFrame): the earlier stretches' layers of the same index (hero or
--     accent; the between look counts as the first hero), each shape once, latest first, other than this layer's own,
--     each refitted to this layer's budget (a hero its phase's pool, lasers and beams, a drop's hero the cap less its
--     accent's beams; an accent its own beams, off the hero's lasers), in this layer's colour and level; those that fit
--     none are left out; a groove's or build's hero's last fallbacks are its own shape in each other neighbour group
--     alone, in turn round from its first group, so a groove stays on one group and a build never lights more groups
--     than its step's (none for a groove hero on every laser); a drop accent's last fallback is its hero's shape on the
--     accent's own lasers within its beams (brief 76 item 4: the hero's shape stands in for its family), none for a
--     whole-core hero or one of the accent's shape;
--   - each stretch's epochs (LaserDraw's contract): consecutive stretches keep one epoch while their hero and accent
--     shapes are the same, and take a new one where either changes; the burst's star beat, its sunburst and a build's
--     sweep bar take their own. Between tracks, each REDUCE MOTION stretch and each forceable shape have epochs apart
--     from the stretches'.
-- REDUCE MOTION's stretches (item 52) take the score's reduced slots, a still ceiling. Between tracks: the score's
-- Between look, faint (BetweenLevel; item 56). Every shape is forceable (ctx.force; items 39 and 53), thinned to the
-- cap (a roof shape one beam per laser, brief 55 item 27); a force naming no shape takes the stretch's own at its
-- level, else its menu's first at that level.
-- Flash onsets (items 55 and 61): every beat where a drawn beam's hit starts or moves to another beam in a stretch
-- with white hits, found by LaserFrame.hitAt on a grid of half a hit; onsets(engine, ...) appends them in the form
-- Show/Lasers.onsets gives the room's flash guard ({ id, time, priority, emitters }, id "<shape>:<beat>", emitters the
-- lasers whose beams the hit whitens, each limited on its own).
--
-- API:
--   LaserPlan.rig(input) -> Outcome<Rig>          a venue's record (LaserDraw.RigInput); Reason.InvalidInput when the
--                                                 venue has no beam cap in Tuning.BeamCap or the spans don't match the
--                                                 emitters; Reason.Infeasible, warned, when it has no live laser
--   LaserPlan.compile(input) -> Outcome<Engine>   Reason.InvalidInput when the section map or the score refuses the
--                                                 track or the analysis has no beat times
--   LaserPlan.forceBars(engine, level, shape, atBeat) -> number?   a STAFF force's length in bars (LaserForce's bars):
--                                                 the venue sweep's sweepBars, else the shape length of the stretch
--                                                 holding atBeat; nil outside the track
--   LaserPlan.onsets(engine, startBeat, endBeat, beatTime, priority, out) -> number
--     appends the onsets in [startBeat, endBeat), in time order, and returns how many
-- Parts, each a strict sibling (callers keep LaserPlan.x): LaserPlanRig the venue's record (rig, re-exported),
-- LaserPlanLayers a stretch's layers and budgets, LaserPlanSteps the stretches, LaserPlanFallbacks their fallbacks,
-- LaserPlanEpochs the REDUCE MOTION stretches, forceable layers and epochs, LaserPlanOnsets the flash onsets (onsets,
-- re-exported). This file holds the types, the engine record and compile, and forceBars.
-- Pure: no Roblox API, no Kit; the score's keyed pick (LaserScore, at compile) is the only keyed choice. Allocation:
-- rig builds the record; compile builds the engine; onsets its onsets. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserPlan. Mirror of studio/club/client/Show/Laser/LaserPlan.luau. Test:
-- studio/club/tests/show/laser_engine.luau.
local BeatMap = require("../BeatMap")
local EnergyStep = require("./EnergyStep")
local LaserDraw = require("./LaserDraw")
local LaserFit = require("./LaserFit")
local LaserNames = require("./LaserNames")
local LaserPlanEpochs = require("./LaserPlanEpochs")
local LaserPlanFallbacks = require("./LaserPlanFallbacks")
local LaserPlanLayers = require("./LaserPlanLayers")
local LaserPlanOnsets = require("./LaserPlanOnsets")
local LaserPlanRig = require("./LaserPlanRig")
local LaserPlanSteps = require("./LaserPlanSteps")
local LaserScore = require("./LaserScore")
local SectionMap = require("./SectionMap")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Rig = LaserDraw.Rig
type Engine = LaserDraw.Engine
type Shape = LaserNames.Shape
type Level = LaserNames.Level
type Turns = LaserFit.Turns
type Step = LaserDraw.Step

export type Input = {
	rig: Rig,
	analysis: ShowTypes.TrackAnalysis,
	-- the track's tempo (BeatMap.meanBpm) and its major drops' beats (the venue's peak source)
	bpm: number,
	peakBeats: { number },
	tracks: LaserScore.Tracks,
	sections: SectionMap.Params,
	score: LaserScore.Tuning,
	-- the venue sweep's length in bars when STAFF forces it (ClubLightsConfig.SweepBars)
	sweepBars: number,
}

local SHAPE = LaserNames.Shape
local LEVEL = LaserNames.Level
local PHASE = LaserNames.Phase
local COLOUR = LaserNames.Colour
local LAYERS = LaserDraw.Layers
local EPOCH_KEY = LaserPlanEpochs.EpochKey
-- an energy step's accent turns record's key (compile's turns): the accent thins apart from its hero
local ACCENT_TURNS = "%s:accent"
local BETWEEN_EPOCH = LaserPlanEpochs.BetweenEpoch

local LaserPlan = {}

LaserPlan.rig = LaserPlanRig.rig

-- the parts
local layerOf = LaserPlanLayers.layerOf
local poolsOf, stepOf = LaserPlanSteps.poolsOf, LaserPlanSteps.stepOf
local fallbacksOf = LaserPlanFallbacks.fallbacksOf
local reducedOf, forcedOf, epochsOf = LaserPlanEpochs.reducedOf, LaserPlanEpochs.forcedOf, LaserPlanEpochs.epochsOf
local findOnsets = LaserPlanOnsets.findOnsets

-- each bar's meeting point hop: the phrase lines passed (item 35)
local function hopsOf(map: SectionMap.Map): { number }
	local out: { number } = table.create(#map.bars)
	local hop = 0
	for i, bar in map.bars do
		if bar.phraseLine and i > 1 then
			hop += 1
		end
		out[i] = hop
	end
	return out
end

local function newOut(rig: Rig): LaserDraw.Out
	local beams: { { LaserDraw.BeamOut } } = {}
	for i, list in rig.layout.beams do
		beams[i] = {}
		for k = 1, #list do
			beams[i][k] = {
				lit = false,
				layer = LAYERS.None,
				bright = 0,
				colour = COLOUR.Hero,
				flash = false,
				x = 0,
				y = 0,
				z = 0,
				dx = 0,
				dy = 0,
				dz = 0,
			}
		end
	end
	return {
		beams = beams,
		lit = 0,
		epoch = BETWEEN_EPOCH,
		phase = PHASE.Between,
		colourFrom = COLOUR.Hero,
		blend = 1,
	}
end

local function newEngine(input: Input, map: SectionMap.Map, score: LaserScore.Score): Engine
	local rig = input.rig
	return {
		rig = rig,
		trackKey = map.trackKey,
		genre = score.genre,
		colourPair = score.colourPair,
		bars = map.bars,
		barStarts = map.starts,
		endBeat = map.endBeat,
		steps = {},
		stepStarts = {},
		reduced = {},
		reducedStarts = {},
		between = nil,
		betweenEpoch = BETWEEN_EPOCH,
		forced = forcedOf(rig),
		forcedEpoch = {},
		sweepBars = input.sweepBars,
		holdBeats = score.holdBeats,
		hops = hopsOf(map),
		chaseStep = score.chaseStep,
		hitBeats = rig.layout.tuning.HitBeats,
		flashOn = 0,
		flashGap = 0,
		onsetBeats = {},
		onsetTimes = {},
		onsetShapes = {},
		onsetEmitters = {},
		out = newOut(rig),
		frame = {
			bar = 0,
			length = 1,
			beat = 0,
			barBeats = rig.barBeats,
			turnBars = 1,
			chaseStep = score.chaseStep,
			meet = { x = 0, y = 0, z = 0 },
			energy = 0,
			hold = 0,
			holdBeats = 1,
			shift = 0,
		},
		owner = {},
		scan = { beat = 0, songTime = 0, reduceMotion = false, force = nil },
	}
end

-- the hero and accent shapes a stretch draws (its turns' run, compile)
local function drawnKey(step: Step): string
	local hero, accent = step.hero, step.accent
	return string.format(EPOCH_KEY, if hero ~= nil then hero.shape else "", if accent ~= nil then accent.shape else "")
end

function LaserPlan.compile(input: Input): ShowTypes.Outcome<Engine>
	local invalid: ShowTypes.Outcome<Engine> = { ok = false, reason = ShowNames.Reason.InvalidInput }
	local mapOutcome = SectionMap.compile(input.analysis, input.sections)
	local beatMap = BeatMap.fromAnalysis(input.analysis)
	if not mapOutcome.ok or not beatMap.ok then
		return invalid
	end
	local map = mapOutcome.value
	local scoreOutcome = LaserScore.compile({
		map = map,
		tracks = input.tracks,
		tuning = input.score,
		bpm = input.bpm,
		peakBeats = input.peakBeats,
	})
	if not scoreOutcome.ok then
		return invalid
	end
	local score = scoreOutcome.value
	local engine = newEngine(input, map, score)
	local between = LaserScore.Between
	engine.between = layerOf(
		input.rig,
		between.level,
		between.hero,
		math.huge,
		input.rig.cap,
		between.colour,
		input.rig.tuning.BetweenLevel
	)
	local pools, places = poolsOf(engine, score, input.sections)
	-- thinned lasers take turns (the header): each energy step its own turns, and a drop's accent its own, a new run
	-- where the hero or accent shape a stretch draws changes (an accent its budget leaves empty draws none): each slot is
	-- built in the run so far, and built again in a new run from the turns as they stood when its drawn shapes differ
	-- from the last stretch's
	local turns: { [string]: Turns } = {}
	local run: string? = nil
	for k, slot in score.slots do
		local energy = EnergyStep.ofPhase(slot.phase)
		local accentKey = string.format(ACCENT_TURNS, energy)
		for _, key in { energy, accentKey } do
			if turns[key] == nil then
				turns[key] = LaserFit.turns()
			end
		end
		local before: { [string]: Turns } = {}
		for e, t in turns do
			before[e] = LaserFit.copy(t)
		end
		local step = stepOf(engine, score, slot, input.sections, pools[k], turns[energy], turns[accentKey])
		local drawn = drawnKey(step)
		if drawn ~= run then
			for e, t in before do
				LaserFit.newRun(t)
				turns[e] = t
			end
			step = stepOf(engine, score, slot, input.sections, pools[k], turns[energy], turns[accentKey])
			run = drawn
		end
		table.insert(engine.steps, step)
		table.insert(engine.stepStarts, step.startBeat)
	end
	fallbacksOf(engine, score, pools, places)
	engine.reduced = reducedOf(engine, score)
	for _, r in engine.reduced do
		table.insert(engine.reducedStarts, r.startBeat)
	end
	epochsOf(engine)
	findOnsets(engine, beatMap.value)
	return { ok = true, value = engine }
end

function LaserPlan.forceBars(engine: Engine, level: Level, shape: Shape?, atBeat: number): number?
	if level == LEVEL.Venue and shape == SHAPE.Sweep then
		return engine.sweepBars
	end
	local k = if atBeat < engine.endBeat then BeatMap.bisectRight(engine.stepStarts, atBeat) else 0
	local step = engine.steps[k]
	return if step ~= nil then step.shapeBars else nil
end

LaserPlan.onsets = LaserPlanOnsets.onsets

return table.freeze(LaserPlan)
