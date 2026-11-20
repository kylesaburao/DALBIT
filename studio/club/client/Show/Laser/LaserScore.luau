--!strict
-- LaserScore: a track's laser plan (brief 51 items 22 to 25, 29 to 37, 41, 47, 50, 52 and 54 to 57), compiled once per
-- track from its SectionMap, Kit.LaserTracks and Kit.LaserEngine.Score. The only keyed pick in the laser path is here,
-- at compile time, on the track key (KeyedRandom): the signature hero, the colour pair and each menu's order. Evaluation
-- (slotAt, reducedAt) only looks a slot up, so a track's score is the same every play.
--
-- The track:
--   - genre: Kit.LaserTracks.Overrides[key].genre, else techno when the key holds TechnoMarker, else EDM (item 59);
--   - signature hero (item 50): the override's hero, else a keyed pick from the genre's drop heroes;
--   - colour pair (items 47 and 50): the override's index into LaserNames.ColourPairs, else a keyed pick;
--   - holdBeats (brief 55 item 19, the tuning's) and chaseStep (item 27, a share of a bar: Fast at FastBpm and over) for the engine.
-- Each bar takes a phase: between on the pickup before the first downbeat (item 56: the between-tracks halo holds until
-- the first look snaps in on the first downbeat), rest, build, drop, intro, calm (breakdown, outro and SectionMap's quiet
-- main bars: brief 55 item 4) or main, in that order of precedence (SectionMap's flags and labels); no phase is dark
-- (brief 55 items 2 and 3). A segment is a run of bars of one phase and one section (a build runs whole; a drop's
-- downbeat always starts one). Its shape length (items 54 and 60): a build's and a between segment's whole length; on a techno track Slow; otherwise Fast in drops, Slow in intro, calm and rest, Default in
-- main. Inside a segment the shape changes every shape length from the segment's start, the last clipped by its end.
-- Shapes (items 30 to 33, 36, 57; brief 76 items 6 and 15): each phase and genre has a menu (MENUS below); each menu's
-- order is a keyed permutation per track (item 37), walked on across the track. A menu lists a shape that the engine
-- doesn't draw in full yet (LaserDraw.isReady false) without it ever being picked: compile walks only the ready
-- shapes, so a shape enters the score when its module lists it in Ready. A drop's downbeat lands on the signature
-- hero (item 50, a keyed pick from the hero menu, the biggest set: brief 76 item 20), its later slots walking the other
-- heroes; each drop slot carries one accent (item 29, on at most a quarter of the lasers: the engine's share), a ready
-- shape of the hero's family (brief 76 item 4: ACCENT_POOL, the family's shapes a drop may play, walked per family),
-- the hero's own shape when its family has no other. A peak drop's slot after its burst plays the strobe lattice (the
-- peak moments: brief 76 item 6). A build holds one shape and splits into slots at each step and at its
-- last bar (item 23), which carries the dark beat before a drop. A drop whose downbeat is within PeakBars bars of a peak
-- beat bursts (item 41: Burst, star then sunburst on the next beat). Sync (brief 76 items 1 and 14): a stretch with a
-- fan-level or room-level hero or accent picks how its lasers move together (Slot.sync, a keyed pick per shape
-- stretch: a build holds one across its slots), one of together, mirrored or wave and, in a drop, kaleidoscope;
-- its accent shares it. Colours (items 24 and 47): every lit layer takes
-- the pair's hero colour, a drop's accent layer the accent colour, and only drops have white hits. Intro slots are
-- sparse (item 57: one slow fan per side or a faint ceiling).
-- REDUCE MOTION (item 52): the reduced slots, one per phrase stretch, a still laser ceiling whose colour alternates the
-- pair's hero and accent on each phrase line.
--
-- API:
--   LaserScore.Burst: { Shape }                   a peak drop's burst shapes, one a beat from its downbeat
--   LaserScore.PeakLattice: Shape                 the shape the peak drop's slot after its burst plays
--   LaserScore.Menu, LaserScore.Menus             the menus' names and each menu's shapes by genre (every listed
--                                                  shape, ready or not: placement by phase)
--   LaserScore.AccentPool: { [Family]: { Shape } } the shapes a drop may use as an accent, by the hero's family
--   LaserScore.Between: Look                       the look between tracks (item 56)
--   LaserScore.genreOf(tracks, key) -> Genre
--   LaserScore.phaseOf(bar) -> Phase              a SectionMap bar's phase (the precedence above); EnergyStep's source
--   LaserScore.compile(input) -> Outcome<Score>     the frozen score; Reason.InvalidInput for invalid tuning, a
--                                                  non-positive bpm or an override that names no genre, no drop hero
--                                                  of its genre or no colour pair
--   LaserScore.slotAt(score, beat) -> Slot?        the slot holding a beat: a binary search that allocates nothing;
--                                                  nil outside the track's bars
--   LaserScore.reducedAt(score, beat) -> ReducedSlot?  the same over the reduced slots
--   LaserScore.order(score, phase, accent) -> { Shape }?  the track's keyed order of the ready shapes of the menu a
--                                                  phase walks (a drop's hero menu, or with accent the accent pool of
--                                                  the signature hero's family): the order a caller walks for the
--                                                  next shape when one can't be thrown; nil for between
-- Pure: no Roblox API, no Kit and no venue names. Test: studio/club/tests/show/laser_score.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserScore. Mirror of studio/club/client/Show/Laser/LaserScore.luau.
local BeatMap = require("../BeatMap")
local KeyedRandom = require("../KeyedRandom")
local LaserDraw = require("./LaserDraw")
local LaserNames = require("./LaserNames")
local SectionMap = require("./SectionMap")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type Shape = LaserNames.Shape
type Level = LaserNames.Level
type Genre = LaserNames.Genre
type Phase = LaserNames.Phase
type Colour = LaserNames.Colour
type Family = LaserNames.Family
type Sync = LaserNames.Sync
type Bar = SectionMap.Bar

-- one Kit.LaserTracks.Overrides entry: text values from LaserNames, checked by compile
export type Override = { genre: string?, hero: string?, colourPair: number? }
-- Kit.LaserTracks
export type Tracks = { TechnoMarker: string, Overrides: { [string]: Override } }
-- Kit.LaserEngine.Score
export type Tuning = {
	ShapeBars: { Fast: number, Default: number, Slow: number },
	HoldBeats: number,
	ChaseStep: { Fast: number, Slow: number, FastBpm: number },
	PeakBars: number,
}
export type Input = {
	map: SectionMap.Map,
	tracks: Tracks,
	tuning: Tuning,
	-- the track's tempo (BeatMap.meanBpm)
	bpm: number,
	-- the beats of the track's major drops (the venue's peak source)
	peakBeats: { number },
	-- whether the engine draws a shape in full (default LaserDraw.isReady): the score walks only those
	ready: ((shape: string) -> boolean)?,
}
export type Look = { phase: Phase, level: Level, hero: Shape, colour: Colour }
-- one stretch of the score, [startBeat, endBeat) over bars startBar .. startBar + bars - 1 (SectionMap bar indices).
-- segmentBar is its segment's first bar, the anchor its shape grid of shapeBars counts from; hero and level are nil
-- for between (the venue's Between look)
export type Slot = {
	phase: Phase,
	startBar: number,
	bars: number,
	startBeat: number,
	endBeat: number,
	segmentBar: number,
	shapeBars: number,
	level: Level?,
	hero: Shape?,
	accent: Shape?,
	heroColour: Colour?,
	accentColour: Colour?,
	whiteHits: boolean,
	sparse: boolean,
	buildStep: number?,
	lastBuildBar: boolean,
	darkBeat: number?,
	burst: boolean,
	-- brief 76 items 1 and 14: how its lasers move together, the keyed pick PICK.Sync (nil: together; set where its
	-- hero or accent is fan-level or room-level)
	sync: Sync?,
}
export type ReducedSlot = {
	startBar: number,
	bars: number,
	startBeat: number,
	endBeat: number,
	level: Level,
	shape: Shape,
	colour: Colour,
}
export type Score = {
	trackKey: string,
	genre: Genre,
	hero: Shape,
	colourPair: LaserNames.ColourPair,
	holdBeats: number,
	chaseStep: number,
	slots: { Slot },
	starts: { number },
	reduced: { ReducedSlot },
	reducedStarts: { number },
	endBeat: number,
	-- each menu's keyed order for this track, by menu name
	orders: { [string]: { Shape } },
}

local SHAPE = LaserNames.Shape
local PHASE = LaserNames.Phase
local GENRE = LaserNames.Genre
local COLOUR = LaserNames.Colour
local FAMILY = LaserNames.Family
local LABEL = ShowNames.SectionLabel

-- the keyed picks' field names, each salting one pick on the track key
local PICK =
	table.freeze({ Hero = "signature_hero", Colours = "colour_pair", Order = "menu_order", Sync = "sync_mode" })
-- the menus' names, the keys of MENUS
local MENU = table.freeze({
	Intro = "intro",
	Calm = "calm",
	Main = "main",
	Build = "build",
	Hero = "hero",
	Accent = "accent",
})

-- the shapes both genres share, by where brief 76 items 6 and 15 place them: room chase, call and response, beat snaps,
-- wipe, pinwheel and waterfall in main; room chase and stack-up in builds; beat snaps, wipe, pinwheel, waterfall,
-- zigzag and shockwave among a drop's heroes (the shockwave lands on a slot's downbeat); starfield in intro and calm
-- (a breakdown is calm). The strobe lattice is no menu's: PEAK_LATTICE plays it at a drop's peak
local MAIN_ROOM = { SHAPE.RoomChase, SHAPE.CallResponse, SHAPE.BeatSnaps, SHAPE.Wipe, SHAPE.Pinwheel, SHAPE.Waterfall }
local DROP_ROOM = { SHAPE.BeatSnaps, SHAPE.Wipe, SHAPE.Pinwheel, SHAPE.Waterfall, SHAPE.Zigzag, SHAPE.Shockwave }

local function joined(first: { Shape }, second: { Shape }): { Shape }
	local out: { Shape } = {}
	for _, list in { first, second } do
		for _, shape in list do
			table.insert(out, shape)
		end
	end
	return table.freeze(out)
end

-- each menu by genre (items 30 to 33 and 57, filtered by item 36's genre looks; main takes the menu's remaining shapes).
-- Main and build hold no venue-level shape (brief 55 item 18: only drops get the venue-wide shapes, calm sections their
-- slow sheets and halos at CalmBeams). Main draws every laser at one beam (brief 76 item 16), so it holds no ripple
-- or roll (a fan of one beam doesn't read them). A hero menu's new shapes follow the old, so the signature pick keeps its
-- index while the new shapes aren't ready; the accent has no menu, its pool is ACCENT_POOL's
local MENUS: { [string]: { [Genre]: { Shape } } } = table.freeze({
	[MENU.Intro] = table.freeze({
		[GENRE.Edm] = table.freeze({ SHAPE.SlowFan, SHAPE.Ceiling, SHAPE.Starfield }),
		[GENRE.Techno] = table.freeze({ SHAPE.SlowFan, SHAPE.Ceiling, SHAPE.Starfield }),
	}),
	[MENU.Calm] = table.freeze({
		[GENRE.Edm] = table.freeze({ SHAPE.Ceiling, SHAPE.Halo, SHAPE.SlowFan, SHAPE.Tunnel, SHAPE.Starfield }),
		[GENRE.Techno] = table.freeze({ SHAPE.Ceiling, SHAPE.Tunnel, SHAPE.SlowFan, SHAPE.Starfield }),
	}),
	[MENU.Main] = table.freeze({
		[GENRE.Edm] = joined({
			SHAPE.Sweep,
			SHAPE.HeightWave,
			SHAPE.Sheet,
			SHAPE.JoinedFan,
			SHAPE.CrossX,
			SHAPE.Cage,
		}, MAIN_ROOM),
		[GENRE.Techno] = joined({ SHAPE.Sheet, SHAPE.Sweep, SHAPE.Tunnel }, MAIN_ROOM),
	}),
	[MENU.Build] = table.freeze({
		[GENRE.Edm] = table.freeze({
			SHAPE.Converge,
			SHAPE.GroupChase,
			SHAPE.Cone,
			SHAPE.RoomChase,
			SHAPE.StackUp,
		}),
		[GENRE.Techno] = table.freeze({
			SHAPE.Converge,
			SHAPE.GroupChase,
			SHAPE.Cone,
			SHAPE.RoomChase,
			SHAPE.StackUp,
		}),
	}),
	[MENU.Hero] = table.freeze({
		[GENRE.Edm] = joined({ SHAPE.Star, SHAPE.OpenClose, SHAPE.Crossfire, SHAPE.Sunburst }, DROP_ROOM),
		[GENRE.Techno] = joined({ SHAPE.Ceiling, SHAPE.Sheet, SHAPE.Tunnel }, DROP_ROOM),
	}),
})
-- a drop's accent pool by the hero's family (brief 76 item 4): the family's shapes a drop may play (no calm or
-- breakdown look, no stack-up, no lattice), walked in the track's keyed order; the hero's own shape stands in when the
-- family has no other ready shape
local ACCENT_POOL: { [Family]: { Shape } } = table.freeze({
	[FAMILY.FanSweep] = table.freeze({
		SHAPE.Scissor,
		SHAPE.Sweep,
		SHAPE.Ripple,
		SHAPE.HeightWave,
		SHAPE.Roll,
		SHAPE.OpenClose,
		SHAPE.Cone,
	}),
	[FAMILY.Chase] = table.freeze({
		SHAPE.FlickerChase,
		SHAPE.GroupChase,
		SHAPE.RoomChase,
		SHAPE.CallResponse,
		SHAPE.Zigzag,
		SHAPE.Waterfall,
	}),
	[FAMILY.Snap] = table.freeze({ SHAPE.BeatSnaps, SHAPE.Star, SHAPE.CrossX, SHAPE.Crossfire }),
	[FAMILY.Sheet] = table.freeze({
		SHAPE.Sheet,
		SHAPE.Cage,
		SHAPE.Ceiling,
		SHAPE.GridCeiling,
		SHAPE.LightWalls,
		SHAPE.Columns,
		SHAPE.Wipe,
	}),
	[FAMILY.Radial] = table.freeze({
		SHAPE.Converge,
		SHAPE.Tunnel,
		SHAPE.Sunburst,
		SHAPE.Vortex,
		SHAPE.Pinwheel,
		SHAPE.Shockwave,
	}),
})
-- the sync modes a stretch picks from (brief 76 item 1; item 14 adds kaleidoscope to drops)
local SYNC = LaserNames.Sync
local SYNCS: { Sync } = table.freeze({ SYNC.Together, SYNC.Mirrored, SYNC.Wave })
local DROP_SYNCS: { Sync } = table.freeze({ SYNC.Together, SYNC.Mirrored, SYNC.Wave, SYNC.Kaleidoscope })
-- the levels whose shapes move with a sync
local SYNCED_LEVELS: { [Level]: boolean } =
	table.freeze({ [LaserNames.Level.Fan] = true, [LaserNames.Level.Room] = true })
-- the shape the slot after a peak drop's burst plays (brief 76 item 6: the strobe lattice only at a drop's peak)
local PEAK_LATTICE: Shape = SHAPE.StrobeLattice
-- the working name of a family's accent walk: the accent menu's name and the family
local ACCENT_WALK = "%s_%s"
-- the menu a phase walks (drop walks Hero and Accent; between takes none)
local PHASE_MENU: { [Phase]: string } = table.freeze({
	[PHASE.Intro] = MENU.Intro,
	[PHASE.Calm] = MENU.Calm,
	[PHASE.Rest] = MENU.Calm,
	[PHASE.Main] = MENU.Main,
	[PHASE.Build] = MENU.Build,
})

local LaserScore = {}

LaserScore.Burst = table.freeze({ SHAPE.Star, SHAPE.Sunburst })
LaserScore.PeakLattice = PEAK_LATTICE
LaserScore.Menu = MENU
LaserScore.Menus = MENUS
LaserScore.AccentPool = ACCENT_POOL
LaserScore.Between = table.freeze({
	phase = PHASE.Between,
	level = LaserNames.LevelOf[SHAPE.Halo],
	hero = SHAPE.Halo,
	colour = COLOUR.Hero,
}) :: Look

-- the compile's working state: the track's picks and each menu's walk
type Walk = { order: { Shape }, next: number }
type State = {
	input: Input,
	genre: Genre,
	hero: Shape,
	ready: (shape: string) -> boolean,
	-- each menu's walk, and each family's accent walk (by accentWalkName) with at least one ready shape
	walks: { [string]: Walk },
	others: Walk,
}

local function invalid<T>(): Outcome<T>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

local function positive(x: number): boolean
	return BeatMap.isFinite(x) and x > 0
end

local function wholeCount(x: number): boolean
	return positive(x) and x == math.floor(x)
end

local function validTuning(t: Tuning): boolean
	local s = t.ShapeBars
	local shapes = wholeCount(s.Fast) and wholeCount(s.Default) and wholeCount(s.Slow)
	local holds = positive(t.HoldBeats)
	local c = t.ChaseStep
	return shapes and holds and positive(c.Fast) and positive(c.Slow) and positive(c.FastBpm) and wholeCount(t.PeakBars)
end

function LaserScore.genreOf(tracks: Tracks, key: string): Genre
	local override = tracks.Overrides[key]
	if override ~= nil and override.genre ~= nil and LaserNames.isGenre(override.genre) then
		return override.genre :: Genre
	end
	return if string.find(key, tracks.TechnoMarker, 1, true) ~= nil then GENRE.Techno else GENRE.Edm
end

-- a keyed index in [1, n] on the track key and a pick's field
local function keyedIndex(key: string, field: string, n: number): number
	return KeyedRandom.hash({ key, field }) % n + 1
end

-- a menu in this track's order: sorted by each shape's keyed hash (item 37). Numeric loops keep the shapes' type.
local function keyedOrder(key: string, menu: string, shapes: { Shape }): { Shape }
	local ranks: { number } = table.create(#shapes)
	local positions: { number } = table.create(#shapes)
	for i = 1, #shapes do
		ranks[i] = KeyedRandom.hash({ key, PICK.Order, menu, shapes[i] })
		positions[i] = i
	end
	table.sort(positions, function(a: number, b: number): boolean
		return ranks[a] < ranks[b]
	end)
	local order: { Shape } = table.create(#shapes)
	for i = 1, #positions do
		order[i] = shapes[positions[i]]
	end
	return order
end

local function take(walk: Walk): Shape
	local shape: Shape = walk.order[(walk.next - 1) % #walk.order + 1]
	walk.next += 1
	return shape
end

-- the shapes of a list the engine draws in full, in the list's order
local function readyOf(shapes: { Shape }, ready: (shape: string) -> boolean): { Shape }
	local out: { Shape } = {}
	for _, shape in shapes do
		if ready(shape) then
			table.insert(out, shape)
		end
	end
	return out
end

local function accentWalkName(family: string): string
	return string.format(ACCENT_WALK, MENU.Accent, family)
end

-- the accent walk of a hero shape's family, nil for a shape with no family
local function accentWalkOf(hero: Shape): string?
	local family = LaserNames.FamilyOf[hero]
	return if family ~= nil then accentWalkName(family) else nil
end

-- the track's picks from its overrides and the key; nil when an override is invalid
local function picks(input: Input, genre: Genre, ready: (shape: string) -> boolean): (Shape?, LaserNames.ColourPair?)
	local key = input.map.trackKey
	local override = input.tracks.Overrides[key]
	local heroes = readyOf(MENUS[MENU.Hero][genre], ready)
	if #heroes == 0 then
		return nil, nil
	end
	local colourPairs = LaserNames.ColourPairs
	local hero: Shape? = heroes[keyedIndex(key, PICK.Hero, #heroes)]
	local pair: LaserNames.ColourPair? = colourPairs[keyedIndex(key, PICK.Colours, #colourPairs)]
	if override == nil then
		return hero, pair
	end
	if override.genre ~= nil and not LaserNames.isGenre(override.genre) then
		return nil, nil
	end
	local namedHero = override.hero
	if namedHero ~= nil then
		local found = table.find(heroes, namedHero :: Shape)
		hero = if found ~= nil then heroes[found] else nil
	end
	local namedPair = override.colourPair
	if namedPair ~= nil then
		pair = colourPairs[namedPair]
	end
	return hero, pair
end

local function newState(input: Input, genre: Genre, hero: Shape, ready: (shape: string) -> boolean): State
	local key = input.map.trackKey
	local walks: { [string]: Walk } = {}
	for menu, byGenre in MENUS do
		local shapes = readyOf(byGenre[genre], ready)
		if #shapes > 0 then
			walks[menu] = { order = keyedOrder(key, menu, shapes), next = 1 }
		end
	end
	for family, pool in ACCENT_POOL do
		local shapes = readyOf(pool, ready)
		if #shapes > 0 then
			local name = accentWalkName(family)
			walks[name] = { order = keyedOrder(key, name, shapes), next = 1 }
		end
	end
	local others: { Shape } = {}
	for _, shape in walks[MENU.Hero].order do
		if shape ~= hero then
			table.insert(others, shape)
		end
	end
	if #others == 0 then
		table.insert(others, hero)
	end
	return {
		input = input,
		genre = genre,
		hero = hero,
		ready = ready,
		walks = walks,
		others = { order = others, next = 1 },
	}
end

function LaserScore.phaseOf(bar: Bar): Phase
	if bar.number == 0 then
		return PHASE.Between
	elseif bar.rest then
		return PHASE.Rest
	elseif bar.label == LABEL.Build then
		return PHASE.Build
	elseif bar.label == LABEL.Drop then
		return PHASE.Drop
	elseif bar.label == LABEL.Intro then
		return PHASE.Intro
	elseif bar.label == LABEL.Breakdown or bar.label == LABEL.Outro or bar.quiet then
		return PHASE.Calm
	end
	return PHASE.Main
end

-- whether bar i starts a new segment after bar i - 1
local function startsSegment(bars: { Bar }, i: number): boolean
	if i == 1 then
		return true
	end
	local bar, before = bars[i], bars[i - 1]
	local phase: Phase = LaserScore.phaseOf(bar)
	if phase ~= LaserScore.phaseOf(before) or bar.dropStart then
		return true
	end
	return phase ~= PHASE.Build and bar.section ~= before.section
end

-- a segment's shape length (items 54 and 60)
local function shapeBarsOf(state: State, phase: Phase, segmentBars: number): number
	local s = state.input.tuning.ShapeBars
	if phase == PHASE.Build or phase == PHASE.Between then
		return segmentBars
	elseif state.genre == GENRE.Techno then
		return s.Slow
	elseif phase == PHASE.Drop then
		return s.Fast
	elseif phase == PHASE.Main then
		return s.Default
	end
	return s.Slow
end

local function isPeak(input: Input, i: number): boolean
	local bars, reach = input.map.bars, input.tuning.PeakBars
	local from = bars[math.max(1, i - reach)].startBeat
	local to = bars[math.min(#bars, i + reach - 1)].endBeat
	for _, beat in input.peakBeats do
		if beat >= from and beat < to then
			return true
		end
	end
	return false
end

local function newSlot(phase: Phase, bars: { Bar }, segment: number, a: number, b: number, shapeBars: number): Slot
	return {
		phase = phase,
		startBar = a,
		bars = b - a + 1,
		startBeat = bars[a].startBeat,
		endBeat = bars[b].endBeat,
		segmentBar = segment,
		shapeBars = shapeBars,
		level = nil,
		hero = nil,
		accent = nil,
		heroColour = nil,
		accentColour = nil,
		whiteHits = false,
		sparse = phase == PHASE.Intro,
		buildStep = bars[a].buildStep,
		lastBuildBar = bars[b].lastBuildBar,
		darkBeat = bars[b].darkBeat,
		burst = false,
		sync = nil,
	}
end

local function differs(a: Shape, b: Shape): boolean
	return a ~= b
end

-- a drop's accent for its hero: the next shape of the hero's family walk that isn't the hero, else the hero's own
local function accentFor(state: State, hero: Shape): Shape
	local name = accentWalkOf(hero)
	local walk = if name ~= nil then state.walks[name] else nil
	if walk == nil then
		return hero
	end
	for _ = 1, #walk.order do
		local shape: Shape = take(walk)
		if differs(shape, hero) then
			return shape
		end
	end
	return hero
end

local function movesWithSync(shape: Shape?): boolean
	return shape ~= nil and SYNCED_LEVELS[LaserNames.LevelOf[shape]] == true
end

-- the slot's sync (brief 76 items 1 and 14): a keyed pick per shape stretch, which a build's slots share (it holds one
-- shape); nil where neither layer moves with a sync
local function syncOf(state: State, slot: Slot): Sync?
	if not (movesWithSync(slot.hero) or movesWithSync(slot.accent)) then
		return nil
	end
	local modes = if slot.phase == PHASE.Drop then DROP_SYNCS else SYNCS
	local anchor = if slot.phase == PHASE.Build then slot.segmentBar else slot.startBar
	local fields = { state.input.map.trackKey, PICK.Sync, KeyedRandom.fromInt(anchor) }
	return modes[KeyedRandom.hash(fields) % #modes + 1]
end

-- the slot's shapes and colours for its phase
local function dress(state: State, slot: Slot, hero: Shape?)
	local phase = slot.phase
	if phase == PHASE.Between then
		slot.hero, slot.heroColour = LaserScore.Between.hero, LaserScore.Between.colour
	else
		slot.hero, slot.heroColour = hero, COLOUR.Hero
	end
	local shown: Shape? = slot.hero
	if phase == PHASE.Drop then
		slot.accent = if shown ~= nil then accentFor(state, shown) else nil
		slot.accentColour, slot.whiteHits = COLOUR.Accent, true
	end
	slot.level = if shown ~= nil then LaserNames.LevelOf[shown] else nil
	slot.sync = syncOf(state, slot)
end

-- the next hero shape of a segment's phase: a drop's downbeat the signature, a drop's later shapes the other heroes
local function nextHero(state: State, phase: Phase, dropStart: boolean): Shape?
	if phase == PHASE.Drop then
		return if dropStart then state.hero else take(state.others)
	end
	local menu = PHASE_MENU[phase]
	local walk = if menu ~= nil then state.walks[menu] else nil
	return if walk ~= nil then take(walk) else nil
end

-- a build's slots: one shape, split at each step and at its last bar
local function buildSlots(state: State, a: number, b: number, out: { Slot })
	local bars = state.input.map.bars
	local hero: Shape? = nextHero(state, PHASE.Build, false)
	local from = a
	for i = a, b do
		local nextBar = bars[i + 1]
		local cut = i == b or bars[i].lastBuildBar or nextBar.lastBuildBar or nextBar.buildStep ~= bars[i].buildStep
		if cut then
			local slot = newSlot(PHASE.Build, bars, a, from, i, b - a + 1)
			dress(state, slot, hero)
			table.insert(out, slot)
			from = i + 1
		end
	end
end

-- the hero of a segment's slot: the strobe lattice for the slot right after a peak drop's burst (when the engine draws
-- it: a peak's moment, brief 76 item 6, kept within the beam caps), else the phase's next hero
local function heroOf(state: State, phase: Phase, dropStart: boolean, afterBurst: boolean): Shape?
	if afterBurst and state.ready(PEAK_LATTICE) then
		return PEAK_LATTICE
	end
	return nextHero(state, phase, dropStart)
end

-- one segment's slots, bars a .. b, cut on its shape length from its start
local function segmentSlots(state: State, a: number, b: number, out: { Slot })
	local bars = state.input.map.bars
	local phase: Phase = LaserScore.phaseOf(bars[a])
	if phase == PHASE.Build then
		buildSlots(state, a, b, out)
		return
	end
	local length = shapeBarsOf(state, phase, b - a + 1)
	local afterBurst = false
	for from = a, b, length do
		local slot = newSlot(phase, bars, a, from, math.min(from + length - 1, b), length)
		local dropStart = from == a and bars[a].dropStart
		dress(state, slot, heroOf(state, phase, dropStart, afterBurst))
		slot.burst = dropStart and isPeak(state.input, a)
		afterBurst = slot.burst
		table.insert(out, slot)
	end
end

-- REDUCE MOTION's slots: a still ceiling a phrase stretch each, the colour alternating on phrase lines
local function reducedSlots(bars: { Bar }): { ReducedSlot }
	local out: { ReducedSlot } = {}
	local from = 1
	for i = 1, #bars do
		if i == #bars or bars[i + 1].phraseLine then
			local colour: Colour = if #out % 2 == 0 then COLOUR.Hero else COLOUR.Accent
			table.insert(
				out,
				table.freeze({
					startBar = from,
					bars = i - from + 1,
					startBeat = bars[from].startBeat,
					endBeat = bars[i].endBeat,
					level = LaserNames.LevelOf[SHAPE.Ceiling],
					shape = SHAPE.Ceiling,
					colour = colour,
				})
			)
			from = i + 1
		end
	end
	return out
end

local function slotStarts(list: { Slot }): { number }
	local starts = table.create(#list)
	for i, item in list do
		starts[i] = item.startBeat
	end
	return table.freeze(starts)
end

local function reducedStarts(list: { ReducedSlot }): { number }
	local starts = table.create(#list)
	for i, item in list do
		starts[i] = item.startBeat
	end
	return table.freeze(starts)
end

local function scoreSlots(state: State): { Slot }
	local bars = state.input.map.bars
	local slots: { Slot } = {}
	local a = 1
	for i = 1, #bars do
		if i == #bars or startsSegment(bars, i + 1) then
			segmentSlots(state, a, i, slots)
			a = i + 1
		end
	end
	for _, slot in slots do
		table.freeze(slot)
	end
	return table.freeze(slots)
end

function LaserScore.compile(input: Input): Outcome<Score>
	if not validTuning(input.tuning) or not positive(input.bpm) then
		return invalid()
	end
	local key = input.map.trackKey
	local genre: Genre = LaserScore.genreOf(input.tracks, key)
	local ready = if input.ready ~= nil then input.ready else LaserDraw.isReady
	local hero: Shape?, pair: LaserNames.ColourPair? = picks(input, genre, ready)
	if hero == nil or pair == nil then
		return invalid()
	end
	local tuning = input.tuning
	local state = newState(input, genre, hero, ready)
	local orders: { [string]: { Shape } } = {}
	for menu, walk in state.walks do
		orders[menu] = table.freeze(table.clone(walk.order))
	end
	local slots = scoreSlots(state)
	local reduced = table.freeze(reducedSlots(input.map.bars))
	local score: Score = table.freeze({
		trackKey = key,
		genre = genre,
		hero = hero,
		colourPair = pair,
		holdBeats = tuning.HoldBeats,
		chaseStep = if input.bpm >= tuning.ChaseStep.FastBpm then tuning.ChaseStep.Fast else tuning.ChaseStep.Slow,
		slots = slots,
		starts = slotStarts(slots),
		reduced = reduced,
		reducedStarts = reducedStarts(reduced),
		endBeat = input.map.endBeat,
		orders = table.freeze(orders),
	})
	return { ok = true, value = score }
end

-- the index of the item holding beat in a list with these starts, 0 when none does
local function indexAt(starts: { number }, endBeat: number, beat: number): number
	if not BeatMap.isFinite(beat) or beat >= endBeat then
		return 0
	end
	return BeatMap.bisectRight(starts, beat)
end

function LaserScore.slotAt(score: Score, beat: number): Slot?
	local k = indexAt(score.starts, score.endBeat, beat)
	return if k > 0 then score.slots[k] else nil
end

function LaserScore.reducedAt(score: Score, beat: number): ReducedSlot?
	local k = indexAt(score.reducedStarts, score.endBeat, beat)
	return if k > 0 then score.reduced[k] else nil
end

function LaserScore.order(score: Score, phase: Phase, accent: boolean): { Shape }?
	if phase == PHASE.Drop then
		local name = accentWalkOf(score.hero)
		return score.orders[if accent and name ~= nil then name else MENU.Hero]
	end
	local menu = PHASE_MENU[phase]
	return if menu ~= nil then score.orders[menu] else nil
end

return table.freeze(LaserScore)
