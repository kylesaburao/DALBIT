--!strict
-- LaserPlan: a venue's record and a track's laser engine (brief 51 items 1, 17, 22, 23, 29, 41, 47, 52, 55 to 57, 79
-- and 92). The engine selects nothing: no cast and no sampling here or anywhere it requires.
-- rig(input) builds a venue's record once, cheaply: its layout (LaserField.layout), its spans opened by item 79's rule
-- (LaserDraw.openSpans), its beam cap, and every shape's members from the layout: the live lasers in azimuth order
-- (layout.order) at every level, the venue's core (layout.core) for a roof shape (LaserVenueShapes.Roof), each with the
-- most beams one lights (1 for a shape that lights one beam per laser, LaserVenueShapes.OneBeam; else the most fan beams
-- of its members, LaserField.fanBeams).
-- compile builds the track's SectionMap and LaserScore, then turns each score slot into a stretch (LaserDraw.Step) of
-- layers:
--   - a layer's shape is the slot's; a shape with no members (a venue with no live laser) leaves its layer dark, warned;
--   - its members: the shape's, thinned to the beam cap (Tuning.BeamCap over the most beams one lights) by a fixed rule
--     with no random draw: units (a mirrored pair together, else one laser) in azimuth order, the most n of them that
--     fit taken evenly round the venue (unit floor((u - 1) * total / n) + 1 for u = 1 .. n). A roof shape numbers its
--     spokes round its drawers, so it is drawn by its whole core or not at all; a drop with a roof hero gives the
--     accent the other lasers. An intro's slow fan is one unit, its ceiling faint (IntroLevel; item 57). A build's
--     lasers rise with its steps (item 23: its share step over steps), its turn quickening (LaserField.turnBars), its
--     last bar narrowing to one unit's fan sweep and its dark beat before the drop. A drop's accent (item 29) takes at
--     most AccentShare of the lit lasers, the hero the rest; the cap holds both together;
--   - a peak drop's first bar (item 41) is the burst: every laser of the star on its first beat, of the sunburst to
--     the bar's end, past the cap;
--   - colours (items 24 and 47): the hero layer the slot's hero colour, the accent its accent colour; white on hits only
--     in drops (LaserFrame);
--   - every layer blanks at the end of each hold (LaserFrame): holdBars the genre's (item 22), a techno track's longer
--     hold only in a drop, while its accent layer moves;
--   - each stretch's epochs (LaserDraw's contract): consecutive stretches keep one epoch while their hero and accent
--     shapes are the same, and take a new one where either changes; the burst's star beat, its sunburst and a build's
--     sweep bar take their own. Between tracks, each REDUCE MOTION stretch and each forceable shape have epochs apart from the stretches'.
-- REDUCE MOTION's stretches (item 52) take the score's reduced slots, a still ceiling. Between tracks: the score's
-- Between look, faint (BetweenLevel; item 56). Every shape is forceable (ctx.force; items 39 and 53), thinned to the
-- cap; a force naming no shape takes the stretch's own at its level, else its menu's first at that level.
-- Flash onsets (items 55 and 61): every beat where a drawn beam's hit starts or moves to another beam in a stretch
-- with white hits, found by LaserFrame.hitAt on a grid of half a hit; onsets(engine, ...) appends them in the form
-- Show/Lasers.onsets gives the room's flash guard ({ id, time, priority }, id "<shape>:<beat>").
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
-- Pure: no Roblox API, no Kit; the score's keyed pick (LaserScore, at compile) is the only keyed choice. Allocation:
-- rig builds the record; compile builds the engine; onsets its onsets. State: none. ModuleScript at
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
local LAYERS = LaserDraw.Layers
local ONSET_ID = "%s:%.4f"
local LEVELS: { string } = { LEVEL.Fan, LEVEL.Group, LEVEL.Venue }
-- the onset grid as a share of a hit's length: half, so every hit's start and every chase step lands on it
local GRID_SHARE = 1 / 2
-- a stretch part's shapes as one key (shapesKey): its hero's key and its accent's
local EPOCH_KEY = "%s|%s"
-- between tracks' epoch; every other epoch counts up from it
local BETWEEN_EPOCH = 0

local LaserPlan = {}

-- every shape at its level, and the venue sweep (item 39), in key order: the shapes a venue's record holds
local SHAPES: { { level: Level, shape: Shape } } = {}
for shape: Shape, level: Level in LaserNames.LevelOf do
	table.insert(SHAPES, table.freeze({ level = level, shape = shape }))
end
table.insert(SHAPES, table.freeze({ level = LEVEL.Venue, shape = SHAPE.Sweep }))
table.sort(SHAPES, function(a, b): boolean
	return LaserDraw.key(a.level, a.shape) < LaserDraw.key(b.level, b.shape)
end)
table.freeze(SHAPES)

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

-- at most count members, as units spread evenly round the venue (the header's rule)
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

-- whether a shape is drawn only by its whole core: a roof shape numbers its spokes round its drawers
-- (LaserVenueShapes.Roof), so a thinned core would aim its spokes elsewhere
local function whole(level: string, shape: string): boolean
	return level == LEVEL.Venue and LaserVenueShapes.Roof[shape :: Shape] == true
end

-- at most count of a shape's members: a whole-core shape's all or none, any other's thinned evenly
local function fit(rig: Rig, level: string, shape: string, members: { number }, count: number): { number }
	if whole(level, shape) then
		return if #members <= count then members else {}
	end
	return thin(rig, members, count)
end

-- a shape's members from the layout (the header)
local function membersOf(layout: LaserField.Layout, level: string, shape: string): LaserDraw.Members
	local members: { number } = if whole(level, shape) then layout.core else layout.order
	local most = 0
	for _, i in members do
		local _, n = LaserField.fanBeams(layout, i)
		most = math.max(most, n)
	end
	if level == LEVEL.Venue and LaserVenueShapes.OneBeam[shape :: Shape] == true then
		most = math.min(most, 1)
	end
	local out: LaserDraw.Members =
		{ level = level, shape = shape, members = table.freeze(table.clone(members)), perEmitter = most }
	return table.freeze(out)
end

function LaserPlan.rig(input: LaserDraw.RigInput): ShowTypes.Outcome<Rig>
	local cap = input.tuning.BeamCap[input.venue]
	if cap == nil or #input.spans > #input.emitters then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	local layout = LaserField.layout(input.emitters, input.anchors, input.rig, input.names, input.shapes, input.warn)
	if #layout.order == 0 then
		input.warn("the venue has no live laser; the engine declines it, which keeps its own looks", input.venue)
		return { ok = false, reason = ShowNames.Reason.Infeasible }
	end
	local members: { [string]: LaserDraw.Members } = {}
	for _, c in SHAPES do
		members[LaserDraw.key(c.level, c.shape)] = membersOf(layout, c.level, c.shape)
	end
	local rig: Rig = {
		venue = input.venue,
		layout = layout,
		spans = LaserDraw.openSpans(input.emitters, input.spans, input.rig),
		cap = cap,
		members = table.freeze(members),
		tuning = input.tuning,
		barBeats = input.barBeats,
		warn = input.warn,
	}
	return { ok = true, value = rig }
end

-- a wanted shape's members on the venue; nil, warned, for a shape with none or that isn't at a level
local function shapeOf(rig: Rig, shape: string): LaserDraw.Members?
	local level = LaserDraw.levelOf(shape)
	local found = if level ~= nil then rig.members[LaserDraw.key(level, shape)] else nil
	if found == nil or #found.members == 0 then
		rig.warn("a shape has no lasers on this venue; its layer stays dark", shape)
		return nil
	end
	return found
end

local function newLayer(
	level: string,
	shape: string,
	members: { number },
	colour: Colour,
	bright: number,
	index: number
): Layer
	local layer: Layer = {
		level = level,
		shape = shape,
		members = table.freeze(members),
		colour = colour,
		bright = bright,
		index = index,
	}
	return table.freeze(layer)
end

-- a hero layer of a shape at its level, its members capped to count lasers and the beam cap left
local function layerOf(
	rig: Rig,
	level: string,
	shape: string,
	count: number,
	beams: number,
	colour: Colour,
	bright: number
): Layer?
	local found = rig.members[LaserDraw.key(level, shape)]
	if found == nil or #found.members == 0 then
		return nil
	end
	local most = math.max(1, found.perEmitter)
	local members = fit(rig, level, shape, found.members, math.min(count, beams // most))
	return newLayer(level, shape, table.clone(members), colour, bright, LAYERS.Hero)
end

-- a slot's hero colour role (the score sets it on every lit slot)
local function heroColour(slot: Slot): Colour
	local colour = slot.heroColour
	return if colour ~= nil then colour :: Colour else COLOUR.Hero
end

-- the forceable layer of the first shape of a menu at a level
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
local function heroLayer(engine: Engine, slot: Slot, input: Input): Layer?
	local hero = slot.hero
	if hero == nil then
		return nil
	end
	local rig = engine.rig
	local found = shapeOf(rig, hero)
	if found == nil then
		return nil
	end
	local level, shape, all = found.level, found.shape, found.members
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
local function dropLayers(rig: Rig, slot: Slot, hero: Layer?): (Layer?, Layer?)
	local accent = slot.accent
	if accent == nil or hero == nil then
		return hero, nil
	end
	local pick = shapeOf(rig, accent)
	if pick == nil then
		return hero, nil
	end
	local level, shape = pick.level, pick.shape
	local heroPick = rig.members[LaserDraw.key(hero.level, hero.shape)]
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
	local newHero = newLayer(hero.level, hero.shape, table.clone(heroMembers), hero.colour, hero.bright, LAYERS.Hero)
	if #accentMembers == 0 then
		return newHero, nil
	end
	return newHero, newLayer(level, shape, table.clone(accentMembers), colour, 1, LAYERS.Accent)
end

-- the burst's two layers: every laser of each shape
local function burstLayers(rig: Rig, slot: Slot): (Layer?, Layer?)
	local burst = LaserScore.Burst
	local colour: Colour = heroColour(slot)
	local star = layerOf(rig, LEVEL.Venue, burst[1], math.huge, math.huge, colour, 1)
	local sunburst = layerOf(rig, LEVEL.Venue, burst[2], math.huge, math.huge, colour, 1)
	if star == nil or sunburst == nil then
		rig.warn("a peak drop's burst has no lasers on this venue; the drop opens on its hero", slot.phase)
		return nil, nil
	end
	return star, sunburst
end

-- a stretch, its epochs not yet set (compile's epochs)
local function stepOf(engine: Engine, score: LaserScore.Score, slot: Slot, input: Input): Step
	local rig, map = engine.rig, input.sections
	local isBuild = slot.phase == PHASE.Build
	local steps = if isBuild then math.ceil(slot.shapeBars / map.BuildStepBars) else nil
	local hero = heroLayer(engine, slot, input)
	local accent: Layer? = nil
	if slot.phase == PHASE.Drop then
		hero, accent = dropLayers(rig, slot, hero)
	end
	local star, sunburst = nil, nil
	if slot.burst then
		star, sunburst = burstLayers(rig, slot)
	end
	local sweep: Layer? = nil
	if isBuild and slot.lastBuildBar then
		local fan = rig.members[LaserDraw.key(LEVEL.Fan, SHAPE.Sweep)]
		if #fan.members > 0 then
			local unit = units(rig, fan.members)[1]
			sweep = newLayer(LEVEL.Fan, SHAPE.Sweep, table.clone(unit), COLOUR.Hero, 1, LAYERS.Hero)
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
		epoch = 0,
		starEpoch = nil,
		sunburstEpoch = nil,
		sweepEpoch = nil,
		atLevel = table.freeze(atLevel),
	}
	return step
end

local function reducedOf(engine: Engine, score: LaserScore.Score): { LaserDraw.Reduced }
	local rig = engine.rig
	local out: { LaserDraw.Reduced } = {}
	local from: LaserNames.Colour = COLOUR.Hero
	for _, r in score.reduced do
		local found = shapeOf(rig, r.shape)
		local layer: Layer? = nil
		if found ~= nil then
			layer = layerOf(rig, found.level, found.shape, math.huge, rig.cap, r.colour, 1)
		end
		local reduced: LaserDraw.Reduced =
			{ startBeat = r.startBeat, endBeat = r.endBeat, layer = layer, from = from, epoch = 0 }
		table.insert(out, reduced)
		from = r.colour
	end
	return out
end

local function forcedOf(rig: Rig): { [string]: Layer }
	local out: { [string]: Layer } = {}
	for key, found in rig.members do
		local layer = layerOf(rig, found.level, found.shape, math.huge, rig.cap, COLOUR.Hero, 1)
		if layer ~= nil then
			out[key] = layer
		end
	end
	return out
end

-- a stretch part's shapes as one key: its hero's and its accent's
local function shapesKey(hero: Layer?, accent: Layer?): string
	local h = if hero ~= nil then LaserDraw.key(hero.level, hero.shape) else ""
	local a = if accent ~= nil then LaserDraw.key(accent.level, accent.shape) else ""
	return string.format(EPOCH_KEY, h, a)
end

-- every epoch of the engine (the header): between's first, then the stretches' in time order (the burst's star and
-- its sunburst, the hero's, the sweep's bar), each new where its shapes differ from the part before; then each REDUCE MOTION stretch's
-- and each forceable shape's, apart. Steps and reduced stretches are frozen here
local function epochsOf(engine: Engine)
	engine.betweenEpoch = BETWEEN_EPOCH
	local n, last = BETWEEN_EPOCH, shapesKey(engine.between, nil)
	local function advance(key: string): number
		if key ~= last then
			n, last = n + 1, key
		end
		return n
	end
	for k, step in engine.steps do
		if step.phase == PHASE.Between then
			step.epoch, last = engine.betweenEpoch, shapesKey(engine.between, nil)
		else
			if step.star ~= nil and step.sunburst ~= nil then
				step.starEpoch = advance(shapesKey(step.star, nil))
				step.sunburstEpoch = advance(shapesKey(step.sunburst, nil))
			end
			step.epoch = advance(shapesKey(step.hero, step.accent))
			if step.sweep ~= nil then
				step.sweepEpoch = advance(shapesKey(step.sweep, step.accent))
			end
		end
		engine.steps[k] = table.freeze(step)
	end
	for k, r in engine.reduced do
		n += 1
		r.epoch = n
		engine.reduced[k] = table.freeze(r)
	end
	local keys: { string } = {}
	for key in engine.forced do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		n += 1
		engine.forcedEpoch[key] = n
	end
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
		betweenEpoch = BETWEEN_EPOCH,
		forced = forcedOf(rig),
		forcedEpoch = {},
		sweepBars = input.sweepBars,
		forceHold = input.score.HoldBars.Edm,
		hops = hopsOf(map),
		chaseStep = score.chaseStep,
		hitBeats = rig.layout.tuning.HitBeats,
		onsetBeats = {},
		onsetTimes = {},
		onsetShapes = {},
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
