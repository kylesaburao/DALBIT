--!strict
-- CoordNames: every name of the show coordination layer (brief 85 items 1 to 7), in one frozen table, so no module of
-- the layer and no pattern's data writes a name as a literal. The layer: one song read every fixture type follows, named
-- fixture orders, phase rules, layer roles, head looks and moves, the landing light and the pattern slot
-- (Show/Coord/CoordTypes gives the records these names fill).
--   CoordNames.Section    what a stretch of the track plays: the laser score's phases (LaserNames.Phase, its one
--                         home) and Outro, the track's last phrase, which takes precedence over the section map
--   CoordNames.Layer      the fixture types a pattern drives: the rig families' names (RigFamilies.Name, their one
--                         home: Lasers, Heads, Strobes, Wash for pars and washes, LedWalls for the LED) and Landing,
--                         the landing light
--   CoordNames.Role       a layer's job in a stage: Lead draws the picture, Support fires in the leader's order, Hold
--                         keeps a still base look, Dark is off
--   CoordNames.Order      the named fixture orders every venue builds (FixtureOrders): All (one group), Rows (by
--                         distance from the DJ), Quarters (round the room), Mirror (pairs across the room's centre
--                         line, from the line outward), Halves (the two sides of the mirror line), Blocks (the
--                         stadium's slices, one per pylon), Rings (by radius from the stage), Stations (a chase's
--                         stops, which may mix layers); and the three per-site orders, one group a site of a layer:
--                         Lanes (across the mirror line, south first), Depth (by distance from the DJ, nearest first)
--                         and RingSites (by ring, the outer ring first, then azimuth)
--   CoordNames.Rule       a phase rule's kind (PhaseRule): Unison, Chase (one turn over the order), Wave (a share of
--                         a turn over the order), Mirror (from the centre out), OddEven, Blocks
--   CoordNames.PointerMode how a chase's pointers travel: Same (each the same way, spread evenly), Mirror (two leave
--                         one station each way round and meet opposite)
--   CoordNames.Parity     which of a section's 8-bar phrases a pattern plays: Odd, Even
--   CoordNames.Move       how heads change look: Sweep (lit, every head together), Glide (lit, the same, over a long
--                         window), Dark (unlit, between unrelated looks), Snap (no travel: the look holds)
--   CoordNames.HeadLook   the named head looks (HeadLooks): ECLIPSE's Columns, Crown and Spread, the stadium's Rings,
--                         Spiral, OneRing and TightRing, and Meet (every pool on the venue's meeting point)
--   CoordNames.SortKey    the keys Kit.ShowCoord's ring order sorts by: Radius, Azimuth, Id
--   CoordNames.LaserLook  the lasers' figures a pattern's LayerPlan.look names (LaserNames.Shape's values, their one
--                         home; LaserCoordFigures draws each and gives its beams): ECLIPSE's RunwaySheet, CarouselFence,
--                         KickFan, KickFanThin, KickCross, KickCrossThin, BurstFan, BurstRungs, EclipseIris and
--                         CanopySheet; the stadium's DeckFan, DeckFanWide, HoopRim, HoopInner, HoopOuter, HoopPylonLow,
--                         HoopPylonHigh, StadiumIris and CanopyTent
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_skeleton.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.CoordNames. Mirror of studio/club/client/Show/Coord/CoordNames.luau.
local LaserNames = require("../Laser/LaserNames")
local RigFamilies = require("../../RigFamilies")

export type Section = LaserNames.Phase | "outro"
export type Layer = string
export type Role = "lead" | "support" | "hold" | "dark"
export type OrderName = string
export type RuleKind = "unison" | "chase" | "wave" | "mirror" | "odd_even" | "blocks"
export type PointerMode = "same" | "mirror"
export type Parity = "odd" | "even"
export type MoveKind = "sweep" | "glide" | "dark" | "snap"
export type HeadLookName = string
export type SortKey = "radius" | "azimuth" | "id"
export type LaserLook = LaserNames.Shape

local PHASE = LaserNames.Phase
local FAMILY = RigFamilies.Name

local SECTION: {
	Between: Section,
	Intro: Section,
	Calm: Section,
	Main: Section,
	Build: Section,
	Drop: Section,
	Rest: Section,
	Outro: Section,
} =
	{
		Between = PHASE.Between,
		Intro = PHASE.Intro,
		Calm = PHASE.Calm,
		Main = PHASE.Main,
		Build = PHASE.Build,
		Drop = PHASE.Drop,
		Rest = PHASE.Rest,
		Outro = "outro",
	}

local LAYER: { Lasers: Layer, Heads: Layer, Strobes: Layer, Wash: Layer, Led: Layer, LedBars: Layer, Landing: Layer } =
	{
		Lasers = FAMILY.Lasers,
		Heads = FAMILY.Heads,
		Strobes = FAMILY.Strobes,
		Wash = FAMILY.Wash,
		Led = FAMILY.LedWalls,
		-- the stadium's LED bars (r 67), apart from its LED strip rings (Led), so a pattern can hold one dark while the
		-- other fires (KICK WAVE, CAROUSEL)
		LedBars = "LedBars",
		Landing = "Landing",
	}

local ROLE: { Lead: Role, Support: Role, Hold: Role, Dark: Role } =
	{ Lead = "lead", Support = "support", Hold = "hold", Dark = "dark" }

local ORDER: {
	All: OrderName,
	Rows: OrderName,
	Quarters: OrderName,
	Mirror: OrderName,
	Halves: OrderName,
	Blocks: OrderName,
	Rings: OrderName,
	Stations: OrderName,
	Lanes: OrderName,
	Depth: OrderName,
	RingSites: OrderName,
} =
	{
		All = "all",
		Rows = "rows",
		Quarters = "quarters",
		Mirror = "mirror",
		Halves = "halves",
		Blocks = "blocks",
		Rings = "rings",
		Stations = "stations",
		Lanes = "lanes",
		Depth = "depth",
		RingSites = "ring_sites",
	}

local RULE: { Unison: RuleKind, Chase: RuleKind, Wave: RuleKind, Mirror: RuleKind, OddEven: RuleKind, Blocks: RuleKind } =
	{
		Unison = "unison",
		Chase = "chase",
		Wave = "wave",
		Mirror = "mirror",
		OddEven = "odd_even",
		Blocks = "blocks",
	}

local POINTER_MODE: { Same: PointerMode, Mirror: PointerMode } = { Same = "same", Mirror = "mirror" }

local PARITY: { Odd: Parity, Even: Parity } = { Odd = "odd", Even = "even" }

local MOVE: { Sweep: MoveKind, Glide: MoveKind, Dark: MoveKind, Snap: MoveKind } =
	{ Sweep = "sweep", Glide = "glide", Dark = "dark", Snap = "snap" }

local HEAD_LOOK: {
	Columns: HeadLookName,
	Crown: HeadLookName,
	Spread: HeadLookName,
	Rings: HeadLookName,
	Spiral: HeadLookName,
	OneRing: HeadLookName,
	TightRing: HeadLookName,
	Meet: HeadLookName,
} =
	{
		Columns = "columns",
		Crown = "crown",
		Spread = "spread",
		Rings = "rings",
		Spiral = "spiral",
		OneRing = "one_ring",
		TightRing = "tight_ring",
		Meet = "meet",
	}

local SORT_KEY: { Radius: SortKey, Azimuth: SortKey, Id: SortKey } =
	{ Radius = "radius", Azimuth = "azimuth", Id = "id" }

local SHAPE = LaserNames.Shape
local LASER_LOOK: {
	RunwaySheet: LaserLook,
	CarouselFence: LaserLook,
	KickFan: LaserLook,
	KickFanThin: LaserLook,
	KickCross: LaserLook,
	KickCrossThin: LaserLook,
	BurstFan: LaserLook,
	BurstRungs: LaserLook,
	EclipseIris: LaserLook,
	CanopySheet: LaserLook,
	DeckFan: LaserLook,
	DeckFanWide: LaserLook,
	HoopRim: LaserLook,
	HoopInner: LaserLook,
	HoopOuter: LaserLook,
	HoopPylonLow: LaserLook,
	HoopPylonHigh: LaserLook,
	StadiumIris: LaserLook,
	CanopyTent: LaserLook,
} =
	{
		RunwaySheet = SHAPE.RunwaySheet,
		CarouselFence = SHAPE.CarouselFence,
		KickFan = SHAPE.KickFan,
		KickFanThin = SHAPE.KickFanThin,
		KickCross = SHAPE.KickCross,
		KickCrossThin = SHAPE.KickCrossThin,
		BurstFan = SHAPE.BurstFan,
		BurstRungs = SHAPE.BurstRungs,
		EclipseIris = SHAPE.EclipseIris,
		CanopySheet = SHAPE.CanopySheet,
		DeckFan = SHAPE.DeckFan,
		DeckFanWide = SHAPE.DeckFanWide,
		HoopRim = SHAPE.HoopRim,
		HoopInner = SHAPE.HoopInner,
		HoopOuter = SHAPE.HoopOuter,
		HoopPylonLow = SHAPE.HoopPylonLow,
		HoopPylonHigh = SHAPE.HoopPylonHigh,
		StadiumIris = SHAPE.StadiumIris,
		CanopyTent = SHAPE.CanopyTent,
	}

return table.freeze({
	Section = table.freeze(SECTION),
	Layer = table.freeze(LAYER),
	Role = table.freeze(ROLE),
	Order = table.freeze(ORDER),
	Rule = table.freeze(RULE),
	PointerMode = table.freeze(POINTER_MODE),
	Parity = table.freeze(PARITY),
	Move = table.freeze(MOVE),
	HeadLook = table.freeze(HEAD_LOOK),
	SortKey = table.freeze(SORT_KEY),
	LaserLook = table.freeze(LASER_LOOK),
})
