--!strict
-- CoordTypes: the shared records of the show coordination layer (brief 85 items 1 to 7), so every package of the layer
-- and every pattern's data name one shape. The names that fill them are CoordNames'; colour roles are the laser score's
-- (LaserNames.Colour: hero is the track's first colour, accent its second, white for hits and strobes only); head
-- limits and poses are the show core's (ShowTypes). Times are in beats on the track's one beat grid (Show/Beat), never
-- seconds, except where a field says so.
--
-- The song read (SongGrid, item 1):
--   SongRun     one stretch of the track that plays one pattern slot, cut on bar lines: its section kind after the
--               precedence (the outro, then builds and drops, then the short-section and partial-phrase rule), the
--               phrase it started on, and whether it holds the look before it
--   SongPos     one frame's place on the grid: the beat, bar and step, the run playing and where in it
-- Orders (FixtureOrders, item 2):
--   FixtureRef  one fixture of one layer: its layer, its index in that layer's own list and its stable id
--   Order       a named order's groups in rank order (group k is rank k - 1); a fixture may sit in more than one group
--               and an order may mix layers (Stations)
--   Site        a fixture as the orders read it: its ref, its plan position and, where the venue's data has them, its
--               azimuth and pylon
--   Anchors     the venue's points the orders measure from: the DJ, the floor's centre and the mirror line's normal
-- Phase (PhaseRule, item 3):
--   PhaseRule   how an order's ranks spread round one cycle, with the chase's pointers and per-phrase reversal
--   Grid        a layer's beat grid: its step (a fraction of a beat), its lap (whole beats), its offset after the leader,
--               how long a fire lasts, a skipped cycle and a latch (lit members hold)
-- The pattern (PatternSlot, items 4 and 7):
--   At          a point in a section: share of the section's length plus beats (share 1, beats -1 is its last beat)
--   Levels, Colours  a layer plan's levels (base, hot, tail, a rise per bar, a ramp, a fade-in, a step table) and
--               colours (a swap)
--   LayerPlan   one layer's job in a stage: role, look (its beams and step table), order and the groups of it
--               covered, phase rule or rank map, grid, levels, colours, its own start and stop, whether it needs a
--               build before it, and for heads the look sequence and move
--   Stage       a stretch of a section from At: which layers lead, and every layer's plans
--   VenuePlan   a section's stages at one venue and its REDUCE MOTION form (no flashes, no strobes, no white)
--   SectionEntry when a pattern plays (a section kind, a phrase parity, reversed for the outro) and its venue plans
--   Variant, Variants  a per-track variant: a patch on the rule of every plan marked varies, picked by
--               (the track's index in its venue's Kit playlist + offset) modulo the list's length
--   Pattern     a pattern: its name, its entries, its variants and its landing-light brightness
-- Heads (HeadLooks and MovePlan, item 5):
--   HeadSite    a head as the looks read it: id, pivot, ring rank and whether it is a pylon head
--   HeadLook    a named look's floor target per head, in the head list's order
--   MoveDecision how a change between looks is made: its kind and its window
-- Landing light (LandingLights, item 6):
--   LandingSpot one lit head's landing: where the beam hits, its unit direction, the pool's radius, level and colour
--   LandingPick which spots take a real light and which keep a drawn pool, as indices into the spots
-- Kit (Kit.ShowCoord, read by the layer alone):
--   Tuning      the Kit table's shape, one sub-table per package; OrderRules one venue's order rules
-- Pure: types only. Test: studio/club/tests/show/coord_skeleton.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.CoordTypes. Mirror of studio/club/client/Show/Coord/CoordTypes.luau.
local CoordNames = require("./CoordNames")
local LaserNames = require("../Laser/LaserNames")
local ShowTypes = require("../ShowTypes")

type Section = CoordNames.Section
type Layer = CoordNames.Layer
type OrderName = CoordNames.OrderName
type Colour = LaserNames.Colour
export type Vec3 = ShowTypes.Vec3

-- the song read ----------------------------------------------------------------------------------------------------

export type SongRun = {
	section: Section,
	-- SectionMap's section index of the section the run sits in
	sectionIndex: number,
	-- 1-based: the section's 8-bar phrase the run starts on, counted from the section's first bar
	phrase: number,
	-- 1-based: this run's count among the runs of its pattern slot in the section (a CAROUSEL phrase's reversal)
	run: number,
	startBeat: number,
	endBeat: number,
	sectionStartBeat: number,
	sectionEndBeat: number,
	-- the outro: the slot plays reversed
	reversed: boolean,
	-- a short section: the look before it holds (the base look when there is none)
	held: boolean,
	-- the run follows a build directly (BURST's fly-out from the meeting point)
	afterBuild: boolean,
}

export type SongPos = {
	beat: number,
	-- SectionMap's bar number (0 on the pickup)
	bar: number,
	-- 0-based beat in the bar
	beatInBar: number,
	-- the finest steps (Kit.ShowCoord.Grid.StepBeats) since the run's start
	step: number,
	-- beats since the run's start
	beatsIn: number,
	-- seconds a beat here (Beat.sample's period)
	period: number,
	-- the run playing; nil off the track's bars
	run: SongRun?,
	-- the run after it on the track (nil: none, or no run playing)
	nextRun: SongRun?,
}

-- orders -----------------------------------------------------------------------------------------------------------

export type FixtureRef = { layer: Layer, index: number, id: string }

export type Order = { name: OrderName, groups: { { FixtureRef } } }

export type Orders = { [OrderName]: Order }

export type Site = { ref: FixtureRef, position: Vec3, azimuth: number?, pylon: number? }

export type Anchors = { dj: Vec3, centre: Vec3, mirrorNormal: Vec3 }

-- phase ------------------------------------------------------------------------------------------------------------

export type PhaseRule = {
	kind: CoordNames.RuleKind,
	-- the share of a cycle the order's ranks spread over (a chase 1, a half-cycle wave 0.5)
	span: number?,
	-- a chase's pointers (1 when nil) and how they travel
	pointers: number?,
	pointerMode: CoordNames.PointerMode?,
	-- the run's direction turns on each later run of the slot in the section (CAROUSEL's phrases)
	reverseEachRun: boolean?,
	-- every second cycle runs back (KICK WAVE's BOUNCE)
	bounce: boolean?,
	-- each cycle fires one side of this order's two groups in turn (KICK WAVE's SIDES on Halves)
	halves: OrderName?,
}

-- a variant's patch on a plan's rule: each field it sets replaces the rule's
export type RulePatch = {
	kind: CoordNames.RuleKind?,
	span: number?,
	pointers: number?,
	pointerMode: CoordNames.PointerMode?,
	reverseEachRun: boolean?,
	bounce: boolean?,
	halves: OrderName?,
	-- replaces the plan grid's skipCycles (KICK WAVE SIDES' rest cycles)
	skipCycles: { number }?,
	-- multiplies the plan grid's lapBeats (CAROUSEL OPPOSITES: two pointers on a half-length lap, 1/2 at both venues)
	lapScale: number?,
}

export type Grid = {
	-- one step, as a fraction of a beat (a sixteenth 0.25, an eighth 0.5)
	stepBeats: number,
	-- one cycle in beats (a whole number of steps)
	lapBeats: number,
	-- one cycle only, then the members hold their last state (BURST's wave out)
	once: boolean?,
	-- beats this layer's cycle runs behind its order's (the stadium hoops half a beat after the heads)
	offsetBeats: number?,
	-- beats a fire lasts (one step when nil)
	fireBeats: number?,
	-- every this-many cycles the last is left out (KICK WAVE's laser-free half bar)
	skipEvery: number?,
	-- the 0-based cycles left out of each skipEvery-long block (all of skipEvery's last cycle when nil)
	skipCycles: { number }?,
	-- a member that lights holds lit to the plan's end (RUNWAY's rows)
	latch: boolean?,
}

-- the pattern ------------------------------------------------------------------------------------------------------

export type At = { share: number, beats: number }

export type Levels = {
	base: number,
	hot: number?,
	-- the level for the step after a fire (CAROUSEL's 0.6)
	tail: number?,
	-- the level rises this much a bar from the plan's start, up to hot (RUNWAY's pars)
	risePerBar: number?,
	-- the level moves from base to hot evenly over this span from the plan's start (RISER's REDUCE MOTION rise over a
	-- build of any length)
	rampOver: At?,
	-- the plan fades in over this many beats instead of snapping on (REDUCE MOTION; Kit.ShowCoord.Grid.ReduceFadeBeats
	-- at least)
	fadeBeats: number?,
	-- a step table of wave values in [0, 1]: the level is base + (hot - base) * value, one value a grid step
	steps: { number }?,
}

export type Colours = {
	base: Colour,
	-- the fire's colour, cycling one a lap (KICK WAVE's first colour on beat 1, second on beat 3)
	hot: { Colour }?,
	-- the step table gives the share of the accent colour (CANOPY's pars)
	mixBySteps: boolean?,
	-- the base colour swaps between hero and accent every this many beats, crossfading over Levels.fadeBeats
	-- (REDUCE MOTION's swap on phrase lines)
	swapBeats: number?,
}

-- a look change: its kind and its window's length (share of the section plus beats), ending where it lands: land
-- (from the plan's start) for a one-off move such as BURST's fly-out on beat 4, else the bar line of the next look
export type HeadMove = { kind: CoordNames.MoveKind, window: At, land: At? }

export type HeadPlan = {
	-- the looks in turn, each held holdBars bars (one look: no change)
	looks: { CoordNames.HeadLookName },
	holdBars: number,
	-- how each change is made, its window ending on the bar line it lands on
	move: HeadMove,
}

export type LayerPlan = {
	layer: Layer,
	role: CoordNames.Role,
	-- the layer's figure by name: a key of the look table the layer's adapter owns (a laser fan, a fence, an iris)
	look: string?,
	-- a step table (one value a grid step, in [0, 1]) the look reads for its own moving value: RISER's iris radius,
	-- CANOPY's far-end height. The look's geometry is its adapter's code
	lookSteps: { number }?,
	-- lookSteps stretched evenly over this span from the plan's start, the last value held, no wrap (RISER's iris over
	-- a build of any length); one value a grid step, wrapping, when nil
	lookSpan: At?,
	-- which beams of each fixture's figure the plan lights (1-based); every beam when nil (BURST's interleaved halves,
	-- REDUCE MOTION's thinned fan, RUNWAY's second beam)
	beams: { number }?,
	-- the order the plan addresses, and which of its groups (1-based) it covers; every group when nil
	order: OrderName?,
	groups: { number }?,
	rule: PhaseRule?,
	-- the step each group of the order fires on, in place of the rule's place, by group (0-based steps): a
	-- pattern's own rank map (RUNWAY's LED on bars 1, 1, 2, 3, 4, 5, 8)
	rankSteps: { number }?,
	grid: Grid?,
	levels: Levels,
	colours: Colours,
	-- the plan starts this far into its stage (at its stage's start when nil) and stops this far in (at its stage's end
	-- when nil). Two plans on one fixture both play: the higher level shows, the later plan's colour on a tie
	start: At?,
	stop: At?,
	-- heads only: the look sequence and the move
	heads: HeadPlan?,
	-- a variant's patch applies to this plan's rule
	varies: boolean?,
	-- the plan fires in both halves whatever the variant's halves patch says (KICK WAVE SIDES' stadium LED rings)
	bothHalves: boolean?,
	-- the plan plays only when the run follows a build (true) or only when it doesn't (false); always when nil
	afterBuild: boolean?,
}

export type Stage = { start: At, lead: { Layer }, plans: { LayerPlan } }

export type VenuePlan = { stages: { Stage }, reduced: { Stage } }

export type SectionEntry = {
	section: Section,
	-- the phrases it plays (every phrase when nil)
	parity: CoordNames.Parity?,
	-- it plays reversed (the outro)
	reversed: boolean?,
	-- by venue id (a Kit.ShowVenues entry's Id)
	venues: { [string]: VenuePlan },
}

export type Variant = { name: string, patch: RulePatch }

export type Variants = { offset: number, list: { Variant } }

-- landing-light brightness: base on a held pool, hot on a fired one
export type LandingLevels = { base: number, hot: number }

export type Pattern = {
	name: string,
	entries: { SectionEntry },
	variants: Variants?,
	landing: LandingLevels,
}

-- heads ------------------------------------------------------------------------------------------------------------

export type HeadSite = { id: string, pivot: Vec3, ring: number?, pylon: boolean? }

export type HeadLook = { name: CoordNames.HeadLookName, targets: { Vec3 } }

export type MoveDecision = {
	kind: CoordNames.MoveKind,
	-- seconds the move needs at the caps, and the beat it starts on so it lands on its line
	seconds: number,
	startBeat: number,
}

-- landing light ----------------------------------------------------------------------------------------------------

export type LandingSpot = {
	hit: Vec3,
	-- unit direction of the beam, from the head toward the hit
	direction: Vec3,
	radius: number,
	level: number,
	colour: Vec3,
}

export type LandingPick = { real: { number }, realCount: number, drawn: { number }, drawnCount: number }

-- Kit.ShowCoord ----------------------------------------------------------------------------------------------------

-- one venue's order rules (by venue id): the counts its orders cut into and the ring order's sort keys, each where the
-- venue has that order
-- Blocks true: one block per pylon, counted from the pylon sites. RingEdges: upper radius bounds between the spec's
-- rings (from the stage centre). Rings: a count of rings cut per layer at its largest radius gaps, where RingEdges is
-- not given. StationsLeave: site ids no station holds (they only hold in CAROUSEL). Fence: CAROUSEL's laser station groups by beam side, one list of laser ids per group
-- number (the spec's e_fence). Tie: the share of plan depth under which two sites count as the same distance.
export type OrderRules = {
	Rows: number?,
	Quarters: number?,
	Stations: number?,
	Blocks: boolean?,
	RingEdges: { number }?,
	Rings: number?,
	RingSort: { CoordNames.SortKey }?,
	Fence: { { string } }?,
	StationsLeave: { string }?,
	Tie: number?,
}

export type Tuning = {
	Grid: { StepBeats: number, ReduceFadeBeats: number },
	Orders: { [string]: OrderRules },
	Phase: {},
	Heads: {},
	Landing: {
		Enabled: boolean,
		Angle: number,
		Shadows: boolean,
		Budget: number,
		Brightness: number,
		BrightnessMax: number,
		RangeMargin: number,
		DrawnPoolTone: number,
	},
	Pattern: { Enabled: boolean },
}

return table.freeze({})
