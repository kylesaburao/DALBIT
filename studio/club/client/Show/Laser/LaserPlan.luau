--!strict
-- LaserPlan: a track's laser engine, compiled once per track on a prepared venue (LaserSelect) from its analysis
-- (brief 51 items 1, 17, 22, 23, 29, 41, 47, 52, 55 to 57 and 79). It builds the track's SectionMap and LaserScore,
-- then turns each score slot into a stretch (LaserDraw.Step) of layers drawn by the emitters that throw them:
--   - a layer's shape is the slot's; when the venue's pick for it is empty, the next shape of the slot's menu in the
--     track's keyed order (LaserScore.order) at the same level that the venue throws, never a random one; with none, the
--     layer stays dark. Each such change is recorded in engine.fallbacks;
--   - its members: the pick's emitters, thinned evenly round the venue (mirror partners kept together) to the beam
--     cap (Tuning.BeamCap: the cap over the most beams one lights). A roof shape (LaserVenueShapes.Roof) numbers its
--     spokes round its drawers, so it is drawn only by its whole pick, the set LaserSelect tried, or not at all; a drop
--     with a roof hero gives the accent the other emitters. An intro's slow fan is one unit (a mirrored pair, or
--     one laser), its ceiling faint (IntroLevel; item 57). A build's lasers rise with its steps (item 23: its share
--     step over steps), its turn quickening (LaserField.turnBars), its last bar narrowing to one unit's fan sweep and
--     its dark beat before the drop. A drop's accent (item 29) takes at most AccentShare of the lit lasers, from the
--     accent's pick, the hero the rest of its own; the cap holds both together;
--   - a peak drop's first bar (item 41) is the burst: every laser of the star's pick on its first beat, of the
--     sunburst's to the bar's end, past the cap;
--   - colours (items 24 and 47): the hero layer the slot's hero colour, the accent its accent colour; white on hits only
--     in drops (LaserFrame);
--   - every layer blanks at the end of each hold (LaserFrame): holdBars the genre's (item 22), a techno track's longer
--     hold only in a drop, while its accent layer moves.
-- REDUCE MOTION's stretches (item 52) take the score's reduced slots, a still ceiling (or the calm menu's next venue
-- shape the venue throws). Between tracks: the score's Between look, faint (BetweenLevel; item 56). Every shape the
-- venue throws is forceable (ctx.force; items 39 and 53), thinned to the cap; a force naming no shape takes the
-- stretch's own at its level, else its menu's first at that level the venue throws.
-- Flash onsets (items 55 and 61): every beat where a drawn beam's hit starts or moves to another beam in a stretch
-- with white hits, found by LaserFrame.hitAt on a grid of half a hit; onsets(engine, ...) appends them in the form
-- Show/Lasers.onsets gives the room's flash guard ({ id, time, priority }, id "<shape>:<beat>").
--
-- API:
--   LaserPlan.compile(input) -> Outcome<Engine>   Reason.InvalidInput when the section map or the score refuses the
--                                                 track or the analysis has no beat times
--   LaserPlan.forceBars(engine, level, shape, atBeat) -> number?   a STAFF force's length in bars (LaserForce's bars):
--                                                 the venue sweep's sweepBars, else the shape length of the stretch
--                                                 holding atBeat; nil outside the track
--   LaserPlan.onsets(engine, startBeat, endBeat, beatTime, priority, out) -> number
--     appends the onsets in [startBeat, endBeat), in time order, and returns how many
-- Pure: no Roblox API, no Kit; the score's keyed pick (LaserScore, at compile) is the only keyed choice. Allocation:
-- compile builds the engine; onsets its onsets. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserPlan. Mirror of studio/club/client/Show/Laser/LaserPlan.luau. Test:
-- studio/club/tests/show/laser_engine.luau.
local BeatMap = require("../BeatMap")
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")
local LaserFrame = require("./LaserFrame")
local LaserNames = require("./LaserNames")
local LaserScore = require("./LaserScore")
local LaserVenueShapes = require("./LaserVenueShapes")
local SectionMap = require("./SectionMap")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Rig = LaserDraw.Rig
type Layer = LaserDraw.Layer
type Step = LaserDraw.Step
type Engine = LaserDraw.Engine
type Shape = LaserNames.Shape
type Level = LaserNames.Level
type Phase = LaserNames.Phase
type Slot = LaserScore.Slot
type Colour = LaserNames.Colour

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
local GENRE = LaserNames.Genre
local ONSET_ID = "%s:%.4f"
local LEVELS: { string } = { LEVEL.Fan, LEVEL.Group, LEVEL.Venue }
-- the onset grid as a share of a hit's length: half, so every hit's start and every chase step lands on it
local GRID_SHARE = 1 / 2

local LaserPlan = {}

-- the members as units round the venue: a mirrored pair together, else one laser
local function units(rig: Rig, members: { number }): { { number } }
	local layout = rig.layout
	local inSet: { [number]: boolean } = {}
	for _, i in members do
		inSet[i] = true
	end
	local out: { { number } } = {}
	for _, i in members do
		local j = layout.partner[i]
		if j ~= nil and inSet[j] then
			if layout.primary[i] then
				table.insert(out, { i, j })
			end
		else
			table.insert(out, { i })
		end
	end
	return out
end

-- at most count members, as units spread evenly round the venue
local function thin(rig: Rig, members: { number }, count: number): { number }
	if #members <= count then
		return members
	end
	local all = units(rig, members)
	for n = #all, 1, -1 do
		local out: { number } = {}
		for u = 1, n do
			for _, i in all[math.floor((u - 1) * #all / n) + 1] do
				table.insert(out, i)
			end
		end
		if #out <= count then
			return out
		end
	end
	return {}
end

-- whether a shape is drawn only by its whole pick: a roof shape numbers its spokes round its drawers
-- (LaserVenueShapes.Roof), so only the set its pick was tried on (LaserSelect) aims where it was tried
local function whole(level: string, shape: string): boolean
	return level == LEVEL.Venue and LaserVenueShapes.Roof[shape :: Shape] == true
end

-- at most count of a pick's members: a whole-pick shape's all or none, any other's thinned evenly
local function fit(rig: Rig, level: string, shape: string, members: { number }, count: number): { number }
	if whole(level, shape) then
		return if #members <= count then members else {}
	end
	return thin(rig, members, count)
end

local function pickOf(rig: Rig, level: string, shape: string): LaserDraw.Pick?
	return rig.picks[LaserDraw.key(level, shape)]
end

local function throws(rig: Rig, level: string, shape: string): boolean
	local pick = pickOf(rig, level, shape)
	return pick ~= nil and #pick.members > 0
end

-- the shape the venue throws for a wanted one, walking the menu's order at its level; recorded when it changes
local function resolve(
	engine: Engine,
	order: { Shape }?,
	shape: string,
	startBar: number,
	phase: Phase
): LaserDraw.Pick?
	local rig, level = engine.rig, LaserDraw.levelOf(shape)
	if level == nil then
		return nil
	elseif throws(rig, level, shape) then
		return pickOf(rig, level, shape)
	end
	local found: string? = nil
	if order ~= nil then
		local at = 0
		for k, other in order do
			if other == shape then
				at = k
			end
		end
		for k = 1, #order do
			local other: string = order[(at + k - 1) % #order + 1]
			if found == nil and LaserDraw.levelOf(other) == level and throws(rig, level, other) then
				found = other
			end
		end
	end
	table.insert(engine.fallbacks, { startBar = startBar, phase = phase, from = shape, to = found })
	return if found ~= nil then pickOf(rig, level, found) else nil
end

local function newLayer(level: string, shape: string, members: { number }, colour: Colour, bright: number): Layer
	local layer: Layer = {
		level = level,
		shape = shape,
		members = table.freeze(members),
		colour = colour,
		bright = bright,
	}
	return table.freeze(layer)
end

-- a layer of a shape at its level, its members capped to count lasers and the beam cap left
local function layerOf(
	rig: Rig,
	level: string,
	shape: string,
	count: number,
	beams: number,
	colour: Colour,
	bright: number
): Layer?
	local pick = pickOf(rig, level, shape)
	if pick == nil or #pick.members == 0 then
		return nil
	end
	local most = math.max(1, pick.perEmitter)
	local members = fit(rig, level, shape, pick.members, math.min(count, beams // most))
	return newLayer(level, shape, table.clone(members), colour, bright)
end

-- a slot's hero colour role (the score sets it on every lit slot)
local function heroColour(slot: Slot): Colour
	local colour = slot.heroColour
	return if colour ~= nil then colour :: Colour else COLOUR.Hero
end

-- the forceable layer of the first shape of a menu at a level the venue throws
local function firstAt(engine: Engine, order: { Shape }?, level: string): Layer?
	if order == nil then
		return nil
	end
	for _, shape in order do
		if LaserDraw.levelOf(shape) == level then
			local layer = engine.forced[LaserDraw.key(level, shape)]
			if layer ~= nil then
				return layer
			end
		end
	end
	return nil
end

-- the turning speed's phase for LaserField.turnBars: calm for every quiet phase
local function turnPhase(phase: Phase): Phase
	if phase == PHASE.Drop or phase == PHASE.Main or phase == PHASE.Build then
		return phase
	end
	return PHASE.Calm
end

-- a slot's hero layer by its phase (the header)
local function heroLayer(engine: Engine, score: LaserScore.Score, slot: Slot, input: Input): Layer?
	local hero = slot.hero
	if hero == nil then
		return nil
	end
	local rig = engine.rig
	local pick = resolve(engine, LaserScore.order(score, slot.phase, false), hero, slot.startBar, slot.phase)
	if pick == nil then
		return nil
	end
	local level, shape, all = pick.level, pick.shape, pick.members
	local colour: Colour = heroColour(slot)
	if slot.sparse then
		local bright = if level == LEVEL.Fan then 1 else rig.tuning.IntroLevel
		local count = if level == LEVEL.Fan then #units(rig, all)[1] else #all
		return layerOf(rig, level, shape, count, rig.cap, colour, bright)
	end
	local count = #all
	local step = slot.buildStep
	if slot.phase == PHASE.Build and step ~= nil then
		local steps = math.ceil(slot.shapeBars / input.sections.BuildStepBars)
		count = math.ceil(count * math.min(step, steps) / steps)
	end
	return layerOf(rig, level, shape, count, rig.cap, colour, 1)
end

-- a drop's accent and its hero, the accent at most AccentShare of the lit lasers and both within the cap
local function dropLayers(engine: Engine, score: LaserScore.Score, slot: Slot, hero: Layer?): (Layer?, Layer?)
	local accent = slot.accent
	if accent == nil or hero == nil then
		return hero, nil
	end
	local rig = engine.rig
	local pick = resolve(engine, LaserScore.order(score, slot.phase, true), accent, slot.startBar, slot.phase)
	if pick == nil then
		return hero, nil
	end
	local level, shape = pick.level, pick.shape
	local heroPick = pickOf(rig, hero.level, hero.shape) :: LaserDraw.Pick
	local heroWhole = whole(hero.level, hero.shape)
	local taken: { [number]: boolean } = {}
	local count = math.floor(rig.tuning.AccentShare * (#hero.members + #pick.members))
	local beamsLeft = rig.cap
	local from = pick.members
	if heroWhole then
		-- a whole-pick hero keeps every drawer; the accent takes from the rest (a whole-pick accent only untouched)
		for _, i in hero.members do
			taken[i] = true
		end
		beamsLeft -= #hero.members * heroPick.perEmitter
		from = {}
		for _, i in pick.members do
			if not taken[i] then
				table.insert(from, i)
			end
		end
		if whole(level, shape) and #from < #pick.members then
			from = {}
		end
	end
	local accentMembers =
		fit(rig, level, shape, from, math.min(count, math.max(0, beamsLeft) // math.max(1, pick.perEmitter)))
	for _, i in accentMembers do
		taken[i] = true
	end
	beamsLeft -= #accentMembers * pick.perEmitter
	local heroMembers = hero.members
	if not heroWhole then
		local rest: { number } = {}
		for _, i in heroPick.members do
			if not taken[i] then
				table.insert(rest, i)
			end
		end
		heroMembers = thin(rig, rest, beamsLeft // math.max(1, heroPick.perEmitter))
	end
	local colour: Colour = COLOUR.Accent
	local accentColour = slot.accentColour
	if accentColour ~= nil then
		colour = accentColour :: Colour
	end
	local newHero = newLayer(hero.level, hero.shape, table.clone(heroMembers), hero.colour, hero.bright)
	if #accentMembers == 0 then
		return newHero, nil
	end
	return newHero, newLayer(level, shape, table.clone(accentMembers), colour, 1)
end

-- the burst's two layers: every laser of each pick
local function burstLayers(rig: Rig, slot: Slot): (Layer?, Layer?)
	local burst = LaserScore.Burst
	local colour: Colour = heroColour(slot)
	local star = layerOf(rig, LEVEL.Venue, burst[1], math.huge, math.huge, colour, 1)
	local sunburst = layerOf(rig, LEVEL.Venue, burst[2], math.huge, math.huge, colour, 1)
	if star == nil or sunburst == nil then
		rig.warn("a peak drop's burst isn't thrown on this venue; the drop opens on its hero", slot.phase)
		return nil, nil
	end
	return star, sunburst
end

local function stepOf(engine: Engine, score: LaserScore.Score, slot: Slot, input: Input): Step
	local rig, map = engine.rig, input.sections
	local isBuild = slot.phase == PHASE.Build
	local steps = if isBuild then math.ceil(slot.shapeBars / map.BuildStepBars) else nil
	local hero = heroLayer(engine, score, slot, input)
	local accent: Layer? = nil
	if slot.phase == PHASE.Drop then
		hero, accent = dropLayers(engine, score, slot, hero)
	end
	local star, sunburst = nil, nil
	if slot.burst then
		star, sunburst = burstLayers(rig, slot)
	end
	local sweep: Layer? = nil
	if isBuild and slot.lastBuildBar then
		sweep = layerOf(rig, LEVEL.Fan, SHAPE.Sweep, 1, rig.cap, COLOUR.Hero, 1)
		local pick = pickOf(rig, LEVEL.Fan, SHAPE.Sweep)
		if pick ~= nil and #pick.members > 0 then
			local unit = units(rig, pick.members)[1]
			sweep = newLayer(LEVEL.Fan, SHAPE.Sweep, table.clone(unit), COLOUR.Hero, 1)
		end
	end
	local atLevel: { [string]: Layer } = {}
	for _, layer in { hero, accent } :: { Layer? } do
		if layer ~= nil then
			atLevel[layer.level] = layer
		end
	end
	for _, wanted in LEVELS do
		if atLevel[wanted] == nil then
			local order = LaserScore.order(score, slot.phase, false)
			local found = firstAt(engine, order, wanted)
			if found ~= nil then
				atLevel[wanted] = found
			end
		end
	end
	local techno = engine.genre == GENRE.Techno and accent ~= nil
	local holds = input.score.HoldBars
	local bars = engine.bars
	local step: Step = {
		phase = slot.phase,
		startBeat = slot.startBeat,
		endBeat = slot.endBeat,
		startBar = slot.startBar,
		endBar = slot.startBar + slot.bars - 1,
		shapeBar = if isBuild then slot.segmentBar else slot.startBar,
		shapeBars = if isBuild then slot.shapeBars else slot.bars,
		turnBars = LaserField.turnBars(rig.layout.tuning, turnPhase(slot.phase), slot.buildStep, steps),
		holdBars = if techno then holds.Techno else holds.Edm,
		hero = hero,
		accent = accent,
		star = star,
		sunburst = sunburst,
		sweep = sweep,
		darkBeat = slot.darkBeat,
		dropStart = slot.phase == PHASE.Drop and bars[slot.startBar].dropStart,
		whiteHits = slot.whiteHits,
		atLevel = table.freeze(atLevel),
	}
	return table.freeze(step)
end

local function reducedOf(engine: Engine, score: LaserScore.Score): { LaserDraw.Reduced }
	local rig = engine.rig
	local out: { LaserDraw.Reduced } = {}
	local from: LaserNames.Colour = COLOUR.Hero
	for _, r in score.reduced do
		local order = LaserScore.order(score, PHASE.Calm, false)
		local pick = resolve(engine, order, r.shape, r.startBar, PHASE.Calm)
		local layer: Layer? = nil
		if pick ~= nil then
			layer = layerOf(rig, pick.level, pick.shape, math.huge, rig.cap, r.colour, 1)
		end
		table.insert(out, table.freeze({ startBeat = r.startBeat, endBeat = r.endBeat, layer = layer, from = from }))
		from = r.colour
	end
	return out
end

local function forcedOf(rig: Rig): { [string]: Layer }
	local out: { [string]: Layer } = {}
	for key, pick in rig.picks do
		local layer = layerOf(rig, pick.level, pick.shape, math.huge, rig.cap, COLOUR.Hero, 1)
		if layer ~= nil then
			out[key] = layer
		end
	end
	return out
end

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
	return { beams = beams, lit = 0, phase = PHASE.Between, colourFrom = COLOUR.Hero, blend = 1 }
end

-- the hit signature at a beat (0: no hit): which beam's hit leads, so a chase moving to another beam is a new onset
local function signature(engine: Engine, beat: number): number
	if not LaserFrame.hitAt(engine, beat) then
		return 0
	end
	local layout = engine.rig.layout
	for _, i in layout.order do
		for k, beam in layout.beams[i] do
			if beam.lit and beam.hit then
				return i * #layout.beams[i] + k + 1
			end
		end
	end
	return 1
end

local function findOnsets(engine: Engine, map: BeatMap.BeatMap)
	local grid = engine.hitBeats * GRID_SHARE
	for _, step in engine.steps do
		if step.whiteHits then
			local last = 0
			for beat = step.startBeat, step.endBeat - grid / 2, grid do
				local sig = signature(engine, beat)
				local t = BeatMap.timeAt(map, beat)
				if sig ~= 0 and sig ~= last and t ~= nil then
					table.insert(engine.onsetBeats, beat)
					table.insert(engine.onsetTimes, t)
					table.insert(engine.onsetShapes, engine.out.hero or SHAPE.Star)
				end
				last = sig
			end
		end
	end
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
		forced = forcedOf(rig),
		sweepBars = input.sweepBars,
		forceHold = input.score.HoldBars.Edm,
		hops = hopsOf(map),
		chaseStep = score.chaseStep,
		hitBeats = rig.layout.tuning.HitBeats,
		onsetBeats = {},
		onsetTimes = {},
		onsetShapes = {},
		fallbacks = {},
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
		},
		owner = {},
		scan = { beat = 0, songTime = 0, reduceMotion = false, force = nil },
	}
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
	for _, slot in score.slots do
		local step = stepOf(engine, score, slot, input)
		table.insert(engine.steps, step)
		table.insert(engine.stepStarts, step.startBeat)
	end
	engine.reduced = reducedOf(engine, score)
	for _, r in engine.reduced do
		table.insert(engine.reducedStarts, r.startBeat)
	end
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

function LaserPlan.onsets(
	engine: Engine,
	startBeat: number,
	endBeat: number,
	beatTime: (beat: number) -> number,
	priority: number,
	out: { ShowTypes.Onset }
): number
	local before = #out
	for k, beat in engine.onsetBeats do
		if beat >= startBeat and beat < endBeat then
			local id = string.format(ONSET_ID, engine.onsetShapes[k], beat)
			table.insert(out, { id = id, time = beatTime(beat), priority = priority })
		end
	end
	return #out - before
end

return table.freeze(LaserPlan)
