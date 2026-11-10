--!strict
-- LaserPlan: a venue's record and a track's laser engine (brief 51 items 1, 17, 22, 23, 29, 41, 47, 52, 55 to 57, 79
-- and 92; brief 55 items 9, 15, 18 and 19). The engine selects nothing: no cast and no sampling here or anywhere it requires.
-- rig(input) builds a venue's record once, cheaply: its layout (LaserField.layout, each emitter's window its span,
-- which the shapes hold targets to: brief 55 items 30 and 31), its spans (the input's), its beam cap, and every
-- shape's members from the layout: the live lasers in azimuth order (layout.order) at every level, the venue's core
-- (layout.core) for a roof shape (LaserVenueShapes.Roof), each with the most beams one lights (1 for a
-- shape that lights one beam per laser, LaserVenueShapes.OneBeam; else the most fan beams of its members,
-- LaserField.fanBeams).
-- compile builds the track's SectionMap and LaserScore, then turns each score slot into a stretch (LaserDraw.Step) of
-- layers:
--   - a layer's shape is the slot's; a shape with no members (a venue with no live laser) leaves its layer dark, warned;
--   - its members: the shape's, thinned to the beam cap (Tuning.BeamCap over the most beams one lights) by a fixed rule
--     with no random draw: units (a mirrored pair together, else one laser) in azimuth order, the most n of them that
--     fit taken evenly round the venue (LaserFit's thin rule), taking turns (brief 55 item 33, LaserFit's turns): a run
--     of stretches with one hero and accent shape keeps one set, and each new run of the same energy step that thins
--     the same lasers to the same count keeps the set one unit on round the venue; a stretch's fallbacks, a forced shape and the between look keep
--     the turn-0 set. REDUCE MOTION's stretches take turns too, each its own run. A roof shape numbers its
--     spokes round its drawers, so it is drawn by its whole core or not at all, one beam per laser as a hero or a
--     hero's fallback (brief 55 item 25: within the cap); a drop with a roof hero gives the accent the other lasers.
--     The energy plan (brief 55 item 18, its steps EnergyStep's) builds in steps: the Calm step (calm sections, intros
--     and rests) lights at most CalmBeams beams (item 9), one per laser (each member's fan's middle beam,
--     Layer.oneBeam: a slow venue-wide sheet or halo, answer 3), so up to CalmBeams lasers spread evenly; the Groove
--     step (a main section) one neighbour group's lasers, at most GrooveBeams beams, the group walking round the venue
--     in azimuth order slot by slot; a build's groups join with its steps (item 23: ceil(groups * step / steps) of them
--     from the group after the last groove's), its turn quickening (LaserField.turnBars), its last bar narrowing to one
--     unit's fan sweep and its dark beat before the drop; only a drop lights every laser, to the cap. An intro's slow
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
--     than its step's;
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
-- Pure: no Roblox API, no Kit; the score's keyed pick (LaserScore, at compile) is the only keyed choice. Allocation:
-- rig builds the record; compile builds the engine; onsets its onsets. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserPlan. Mirror of studio/club/client/Show/Laser/LaserPlan.luau. Test:
-- studio/club/tests/show/laser_engine.luau.
local BeatMap = require("../BeatMap")
local EnergyStep = require("./EnergyStep")
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")
local LaserFit = require("./LaserFit")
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
type Pool = LaserFit.Pool
type Turns = LaserFit.Turns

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
local ONSET_ID = "%s:%.4f"
local LEVELS: { string } = { LEVEL.Fan, LEVEL.Group, LEVEL.Venue }
-- the onset grid as a share of a hit's length: half, so every hit's start and every chase step lands on it
local GRID_SHARE = 1 / 2
-- a stretch part's shapes as one key (shapesKey): its hero's key and its accent's
local EPOCH_KEY = "%s|%s"
-- between tracks' epoch; every other epoch counts up from it
local BETWEEN_EPOCH = 0

local LaserPlan = {}

-- the fitting rule (LaserFit)
local units, thin, whole, fit = LaserFit.units, LaserFit.thin, LaserFit.whole, LaserFit.fit
local groupsFrom, within = LaserFit.groupsFrom, LaserFit.within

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
	-- each emitter's window, its span, which put holds targets to (brief 55 items 30 and 31)
	local windows: { [number]: LaserField.Window } = {}
	for i, span in input.spans do
		if span ~= nil then
			windows[i] = span
		end
	end
	local layout =
		LaserField.layout(input.emitters, input.anchors, input.rig, input.names, input.shapes, input.warn, windows)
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
		spans = input.spans,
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
	index: number,
	oneBeam: boolean
): Layer
	local layer: Layer = {
		level = level,
		shape = shape,
		members = table.freeze(members),
		colour = colour,
		bright = bright,
		index = index,
		oneBeam = oneBeam,
	}
	return table.freeze(layer)
end

-- a hero layer of a shape at its level, its members capped to count lasers and the beam cap left; a roof shape under a
-- cap lights one beam per laser (brief 55 items 25 and 27: a forced, reduced or between roof shape), the uncapped burst
-- its whole fans
local function layerOf(
	rig: Rig,
	level: string,
	shape: string,
	count: number,
	beams: number,
	colour: Colour,
	bright: number,
	turns: Turns?
): Layer?
	local found = rig.members[LaserDraw.key(level, shape)]
	if found == nil or #found.members == 0 then
		return nil
	end
	local oneBeam = whole(level, shape) and beams < math.huge
	local most = if oneBeam then 1 else math.max(1, found.perEmitter)
	local members = fit(rig.layout, level, shape, found.members, math.min(count, beams // most), turns)
	return newLayer(level, shape, table.clone(members), colour, bright, LAYERS.Hero, oneBeam)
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

local STEP = EnergyStep.Step

-- each slot's pool by its index (the header): a groove (main) slot one group, walking the groups in azimuth order slot
-- by slot; a build's step its groups joining from the group after the last groove's, ceil(groups * step / steps) of
-- them; every other slot none (every laser). places holds a groove's group and a build's first group, by slot index
local function poolsOf(
	engine: Engine,
	score: LaserScore.Score,
	input: Input
): ({ [number]: Pool }, { [number]: number })
	local layout = engine.rig.layout
	local groups = #layout.groupOrder
	local pools: { [number]: Pool } = {}
	local places: { [number]: number } = {}
	if groups == 0 then
		return pools, places
	end
	local walk, buildFirst = 0, 1
	for k, slot in score.slots do
		local energy = EnergyStep.ofPhase(slot.phase)
		if energy == STEP.Groove then
			walk += 1
			places[k] = (walk - 1) % groups + 1
			pools[k] = groupsFrom(layout, places[k], 1)
		elseif energy == STEP.Build then
			if slot.startBar == slot.segmentBar then
				buildFirst = walk % groups + 1
			end
			local steps = math.ceil(slot.shapeBars / input.sections.BuildStepBars)
			local step = math.min(slot.buildStep or steps, steps)
			places[k] = buildFirst
			pools[k] = groupsFrom(layout, buildFirst, math.ceil(groups * step / steps))
		end
	end
	return pools, places
end

-- a slot's hero budget by its phase (the header): the members it may use, the most lasers and beams it lights, and
-- its level
local function heroBudget(
	rig: Rig,
	slot: Slot,
	found: LaserDraw.Members,
	pool: Pool?
): ({ number }, number, number, number, boolean)
	local level, all = found.level, within(found, pool)
	local beams = rig.cap
	local energy = EnergyStep.ofPhase(slot.phase)
	local calm = energy == STEP.Calm
	-- one beam per laser: a calm layer (item 9), or a roof shape drawn by its whole core (brief 55 item 25)
	local oneBeam = calm or whole(level, found.shape)
	if calm then
		beams = math.min(rig.cap, rig.tuning.CalmBeams)
	elseif energy == STEP.Groove then
		beams = math.min(rig.cap, rig.tuning.GrooveBeams)
	end
	if slot.sparse then
		local bright = if level == LEVEL.Fan then 1 else rig.tuning.IntroLevel
		local first = units(rig.layout, all)[1]
		return all, if level == LEVEL.Fan then (if first ~= nil then #first else 0) else #all, beams, bright, oneBeam
	end
	return all, #all, beams, 1, oneBeam
end

-- a layer of a shape from its budget: members, at most count of them and beams beams
local function budgeted(
	rig: Rig,
	found: LaserDraw.Members,
	members: { number },
	count: number,
	beams: number,
	colour: Colour,
	bright: number,
	index: number,
	oneBeam: boolean,
	turns: Turns?
): Layer?
	local most = if oneBeam then 1 else math.max(1, found.perEmitter)
	local fitted = fit(rig.layout, found.level, found.shape, members, math.min(count, beams // most), turns)
	if #fitted == 0 then
		return nil
	end
	return newLayer(found.level, found.shape, table.clone(fitted), colour, bright, index, oneBeam)
end

-- a slot's hero layer by its phase (the header), its thinning taking turns when turns is given
local function heroLayer(engine: Engine, slot: Slot, pool: Pool?, turns: Turns?): Layer?
	local hero = slot.hero
	if hero == nil then
		return nil
	end
	local rig = engine.rig
	local found = shapeOf(rig, hero)
	if found == nil then
		return nil
	end
	local members, count, beams, bright, oneBeam = heroBudget(rig, slot, found, pool)
	local layer = budgeted(rig, found, members, count, beams, heroColour(slot), bright, LAYERS.Hero, oneBeam, turns)
	if layer == nil then
		-- an empty layer: it draws nothing, so its fallback shows (LaserFrame)
		return newLayer(found.level, found.shape, {}, heroColour(slot), bright, LAYERS.Hero, oneBeam)
	end
	return layer
end

-- a drop's accent (pick, the accent shape's members) and its hero, the accent at most AccentShare of the lit lasers and
-- of the beams, both within the cap, each thinning taking turns
local function dropLayers(rig: Rig, slot: Slot, hero: Layer?, pick: LaserDraw.Members, turns: Turns): (Layer?, Layer?)
	if hero == nil then
		return hero, nil
	end
	local level, shape = pick.level, pick.shape
	local heroPick = rig.members[LaserDraw.key(hero.level, hero.shape)]
	local heroWhole = whole(hero.level, hero.shape)
	local taken: { [number]: boolean } = {}
	local beamsLeft = rig.cap
	local from = pick.members
	if heroWhole then
		-- a whole-pick hero keeps every drawer; the accent takes from the rest (a whole-pick accent only untouched)
		for _, i in hero.members do
			taken[i] = true
		end
		beamsLeft -= #hero.members * (if hero.oneBeam then 1 else heroPick.perEmitter)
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
	local count = math.floor(rig.tuning.AccentShare * (#hero.members + #pick.members))
	local share = math.floor(rig.tuning.AccentShare * math.max(0, beamsLeft)) // math.max(1, pick.perEmitter)
	local accentMembers = fit(rig.layout, level, shape, from, math.min(count, share), turns)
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
		heroMembers = thin(rig.layout, rest, beamsLeft // math.max(1, heroPick.perEmitter), turns)
	end
	local colour: Colour = COLOUR.Accent
	local accentColour = slot.accentColour
	if accentColour ~= nil then
		colour = accentColour :: Colour
	end
	local newHero =
		newLayer(hero.level, hero.shape, table.clone(heroMembers), hero.colour, hero.bright, LAYERS.Hero, hero.oneBeam)
	if #accentMembers == 0 then
		return newHero, nil
	end
	return newHero, newLayer(level, shape, table.clone(accentMembers), colour, 1, LAYERS.Accent, false)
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

-- a stretch, its epochs not yet set (compile's epochs); its thinning takes turns. A drop with an accent thins its hero
-- once, after the accent's pick, so a set it doesn't show takes no turn
local function stepOf(
	engine: Engine,
	score: LaserScore.Score,
	slot: Slot,
	input: Input,
	pool: Pool?,
	turns: Turns
): Step
	local rig, map = engine.rig, input.sections
	local isBuild = slot.phase == PHASE.Build
	local steps = if isBuild then math.ceil(slot.shapeBars / map.BuildStepBars) else nil
	local accentShape = slot.accent
	local pick = if slot.phase == PHASE.Drop and accentShape ~= nil then shapeOf(rig, accentShape) else nil
	local hero = heroLayer(engine, slot, pool, if pick ~= nil then nil else turns)
	local accent: Layer? = nil
	if pick ~= nil then
		hero, accent = dropLayers(rig, slot, hero, pick, turns)
	end
	local star, sunburst = nil, nil
	if slot.burst then
		star, sunburst = burstLayers(rig, slot)
	end
	local sweep: Layer? = nil
	if isBuild and slot.lastBuildBar then
		local fan = rig.members[LaserDraw.key(LEVEL.Fan, SHAPE.Sweep)]
		if #fan.members > 0 then
			local unit = units(rig.layout, fan.members)[1]
			sweep = newLayer(LEVEL.Fan, SHAPE.Sweep, table.clone(unit), COLOUR.Hero, 1, LAYERS.Hero, false)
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
	local bars = engine.bars
	local step: Step = {
		phase = slot.phase,
		startBeat = slot.startBeat,
		endBeat = slot.endBeat,
		startBar = slot.startBar,
		endBar = slot.startBar + slot.bars - 1,
		shapeBar = if isBuild then slot.segmentBar else slot.startBar,
		shapeBars = if isBuild then slot.shapeBars else slot.bars,
		turnBars = LaserField.turnBars(rig.layout.tuning, slot.phase, slot.buildStep, steps),
		hero = hero,
		accent = accent,
		heroFallbacks = {},
		accentFallbacks = {},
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

-- a layer's fallbacks: the earlier layers (latest first) in another shape, each refitted to the budget (within pool,
-- count lasers, beams beams) in this layer's colour, level and index, one beam per laser in a calm layer or for a roof
-- shape (heroBudget); those that fit none left out
local function fallbacksFor(
	rig: Rig,
	layer: Layer,
	seen: { Layer },
	pool: Pool?,
	count: number,
	beams: number,
	calm: boolean
): { Layer }
	local out: { Layer } = {}
	for _, before in seen do
		local found = rig.members[LaserDraw.key(before.level, before.shape)]
		if before.shape ~= layer.shape and found ~= nil then
			local members = within(found, pool)
			local one = calm or whole(found.level, found.shape)
			local fallback = budgeted(rig, found, members, count, beams, layer.colour, layer.bright, layer.index, one)
			if fallback ~= nil then
				table.insert(out, fallback)
			end
		end
	end
	return table.freeze(out)
end

-- notes a layer as the latest seen: each shape once, latest first
local function note(seen: { Layer }, layer: Layer)
	for k, before in seen do
		if before.shape == layer.shape then
			table.remove(seen, k)
			break
		end
	end
	table.insert(seen, 1, layer)
end

-- each stretch's fallbacks (the header), budgeted by what its layer was meant to light: a hero its phase's budget (a
-- drop's hero the cap less its accent's beams), an accent its own beams
-- a groove's or build's layer's own shape in each other neighbour group alone, from the one after place round (the
-- header)
local function otherGroups(rig: Rig, layer: Layer, place: number, count: number, beams: number, out: { Layer })
	local found = rig.members[LaserDraw.key(layer.level, layer.shape)]
	local order = rig.layout.groupOrder
	for j = 1, #order - 1 do
		local members = within(found, groupsFrom(rig.layout, place + j, 1))
		local other =
			budgeted(rig, found, members, count, beams, layer.colour, layer.bright, layer.index, layer.oneBeam)
		if other ~= nil then
			table.insert(out, other)
		end
	end
end

local function fallbacksOf(
	engine: Engine,
	score: LaserScore.Score,
	pools: { [number]: Pool },
	places: { [number]: number }
)
	local rig = engine.rig
	local heroes: { Layer }, accents: { Layer } = {}, {}
	local between = engine.between
	if between ~= nil then
		note(heroes, between)
	end
	for k, step in engine.steps do
		local slot = score.slots[k]
		local hero, accent = step.hero, step.accent
		local accentBeams = 0
		if accent ~= nil then
			local found = rig.members[LaserDraw.key(accent.level, accent.shape)]
			accentBeams = #accent.members * math.max(1, found.perEmitter)
			-- an accent's fallbacks keep off the hero's lasers, so drawing one never overwrites the hero
			local free: Pool = {}
			for _, i in rig.layout.order do
				free[i] = true
			end
			if hero ~= nil then
				for _, i in hero.members do
					free[i] = nil
				end
			end
			step.accentFallbacks = fallbacksFor(rig, accent, accents, free, #accent.members, accentBeams, false)
			if #accent.members > 0 then
				note(accents, accent)
			end
		end
		if hero ~= nil then
			local found = rig.members[LaserDraw.key(hero.level, hero.shape)]
			local pool = pools[k]
			local _, count, beams = heroBudget(rig, slot, found, pool)
			local calm = EnergyStep.ofPhase(slot.phase) == STEP.Calm
			local fallbacks = fallbacksFor(rig, hero, heroes, pool, count, beams - accentBeams, calm)
			local place = places[k]
			if place ~= nil then
				fallbacks = table.clone(fallbacks)
				otherGroups(rig, hero, place, count, beams, fallbacks)
				table.freeze(fallbacks)
			end
			step.heroFallbacks = fallbacks
			if #hero.members > 0 then
				note(heroes, hero)
			end
		end
	end
end

-- REDUCE MOTION's stretches, each its own run of turns
local function reducedOf(engine: Engine, score: LaserScore.Score): { LaserDraw.Reduced }
	local rig = engine.rig
	local out: { LaserDraw.Reduced } = {}
	local from: LaserNames.Colour = COLOUR.Hero
	local turns = LaserFit.turns()
	for _, r in score.reduced do
		local found = shapeOf(rig, r.shape)
		local layer: Layer? = nil
		if found ~= nil then
			LaserFit.newRun(turns)
			layer = layerOf(rig, found.level, found.shape, math.huge, rig.cap, r.colour, 1, turns)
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

-- the hit signature at a beat (0: no hit): which beam's hit leads, so a chase moving to another beam is a new onset;
-- emitters takes the ids of the lasers in the hit
local function signature(engine: Engine, beat: number, emitters: { string }): number
	if not LaserFrame.hitAt(engine, beat, emitters) then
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
				local emitters = {}
				local sig = signature(engine, beat, emitters)
				local t = BeatMap.timeAt(map, beat)
				if sig ~= 0 and sig ~= last and t ~= nil then
					table.insert(engine.onsetBeats, beat)
					table.insert(engine.onsetTimes, t)
					table.insert(engine.onsetShapes, engine.out.hero or SHAPE.Star)
					table.insert(engine.onsetEmitters, table.freeze(emitters))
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
		holdBeats = score.holdBeats,
		hops = hopsOf(map),
		chaseStep = score.chaseStep,
		hitBeats = rig.layout.tuning.HitBeats,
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
	local pools, places = poolsOf(engine, score, input)
	-- thinned lasers take turns (the header): each energy step its own turns, a new run where a slot's hero or accent
	-- shape changes
	local turns: { [string]: Turns } = {}
	local run: string? = nil
	for k, slot in score.slots do
		local key = string.format(EPOCH_KEY, slot.hero or "", slot.accent or "")
		if key ~= run then
			for _, t in turns do
				LaserFit.newRun(t)
			end
			run = key
		end
		local energy = EnergyStep.ofPhase(slot.phase)
		local own = turns[energy]
		if own == nil then
			own = LaserFit.turns()
			turns[energy] = own
		end
		local step = stepOf(engine, score, slot, input, pools[k], own)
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
			table.insert(
				out,
				{ id = id, time = beatTime(beat), priority = priority, emitters = engine.onsetEmitters[k] }
			)
		end
	end
	return #out - before
end

return table.freeze(LaserPlan)
