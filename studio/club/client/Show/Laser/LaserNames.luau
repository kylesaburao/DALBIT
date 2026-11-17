--!strict
-- LaserNames: the laser engine's names (brief 51): its levels, every shape of the user's menu (items 9 to 15 and
-- 30 to 33; brief 76 items 3 and 14) with the level it plays at, the track genres (item 22), the score's phases, the
-- colour roles a layer takes (items 24 and 47), the sync modes (brief 76 items 1 and 14) and each shape's family (brief
-- 76 item 4). Every name the engine, its score and its tests compare comes from here; Kit's per-track
-- overrides (Kit.LaserTracks.Overrides) hold these values as text, checked against these tables by
-- studio/club/tests/show/laser_score.luau.
--   LaserNames.Level      fan (one emitter's 5-beam fan), group (a neighbour group), venue (the whole venue), room
--                         (brief 76's coordinated shapes round the whole venue, each drawn by its own shape module:
--                         LaserDraw's dispatch by shape)
--   LaserNames.Shape      every shape, by its menu name
--   LaserNames.LevelOf    each shape's level
--   LaserNames.Sync       how a shape's lasers move together (brief 76 item 1): together, mirrored left and right, a
--                         wave rolling round the room; and kaleidoscope (item 14), four mirrored quarters round the
--                         floor's centre (item 20)
--   LaserNames.Family     a shape's family by its look (brief 76 items 4 and 20: "same family" is a family table): fan
--                         sweeps, chases, snaps, sheets and lattices, radial shapes and rings
--   LaserNames.FamilyOf   each shape's family: a drop's accent is a shape of its hero's family
--   LaserNames.Genre      techno or edm (EDM and house)
--   LaserNames.Phase      what a stretch of the score plays: between tracks, intro, calm, main, build, drop, rest
--                         (the calm look after a long high stretch)
--   LaserNames.Colour     a layer's colour role: the track pair's hero or accent colour, or white (hits only)
--   LaserNames.ColourPairs the track colour pairs a score picks from: the room's two accents (RoomNames.Accent), each
--                         way round, as { hero, accent }
--   LaserNames.isShape(name) -> boolean, LaserNames.isGenre(name) -> boolean
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserNames. Mirror of
-- studio/club/client/Show/Laser/LaserNames.luau.
local RoomNames = require("../RoomNames")

export type Level = "fan" | "group" | "venue" | "room"
export type Shape =
	-- a fan's moves (items 9, 13 and 30)
	"open_close"
	| "sweep"
	| "ripple"
	| "scissor"
	| "cone"
	| "height_wave"
	| "flicker_chase"
	| "roll"
	| "slow_fan"
	-- a neighbour group's shapes (items 10 and 14)
	| "converge"
	| "sheet"
	| "joined_fan"
	| "cross_x"
	| "crossfire"
	| "cage"
	| "group_chase"
	| "tunnel"
	-- the whole venue's shapes (items 11 and 15)
	| "star"
	| "ceiling"
	| "halo"
	| "columns"
	| "sunburst"
	| "vortex"
	| "light_walls"
	| "grid_ceiling"
	-- the coordinated shapes round the whole venue (brief 76 items 3 and 14)
	| "room_chase"
	| "call_response"
	| "beat_snaps"
	| "strobe_lattice"
	| "stack_up"
	| "wipe"
	| "shockwave"
	| "pinwheel"
	| "zigzag"
	| "waterfall"
	| "starfield"
export type Sync = "together" | "mirrored" | "wave" | "kaleidoscope"
export type Family = "fan_sweep" | "chase" | "snap" | "sheet" | "radial"
export type Genre = "techno" | "edm"
export type Phase = "between" | "intro" | "calm" | "main" | "build" | "drop" | "rest"
export type Colour = "hero" | "accent" | "white"
export type ColourPair = { hero: RoomNames.RoomAccent, accent: RoomNames.RoomAccent }

local LEVEL: { Fan: Level, Group: Level, Venue: Level, Room: Level } =
	{ Fan = "fan", Group = "group", Venue = "venue", Room = "room" }

local SHAPE: {
	OpenClose: Shape,
	Sweep: Shape,
	Ripple: Shape,
	Scissor: Shape,
	Cone: Shape,
	HeightWave: Shape,
	FlickerChase: Shape,
	Roll: Shape,
	SlowFan: Shape,
	Converge: Shape,
	Sheet: Shape,
	JoinedFan: Shape,
	CrossX: Shape,
	Crossfire: Shape,
	Cage: Shape,
	GroupChase: Shape,
	Tunnel: Shape,
	Star: Shape,
	Ceiling: Shape,
	Halo: Shape,
	Columns: Shape,
	Sunburst: Shape,
	Vortex: Shape,
	LightWalls: Shape,
	GridCeiling: Shape,
	RoomChase: Shape,
	CallResponse: Shape,
	BeatSnaps: Shape,
	StrobeLattice: Shape,
	StackUp: Shape,
	Wipe: Shape,
	Shockwave: Shape,
	Pinwheel: Shape,
	Zigzag: Shape,
	Waterfall: Shape,
	Starfield: Shape,
} =
	{
		OpenClose = "open_close",
		Sweep = "sweep",
		Ripple = "ripple",
		Scissor = "scissor",
		Cone = "cone",
		HeightWave = "height_wave",
		FlickerChase = "flicker_chase",
		Roll = "roll",
		SlowFan = "slow_fan",
		Converge = "converge",
		Sheet = "sheet",
		JoinedFan = "joined_fan",
		CrossX = "cross_x",
		Crossfire = "crossfire",
		Cage = "cage",
		GroupChase = "group_chase",
		Tunnel = "tunnel",
		Star = "star",
		Ceiling = "ceiling",
		Halo = "halo",
		Columns = "columns",
		Sunburst = "sunburst",
		Vortex = "vortex",
		LightWalls = "light_walls",
		GridCeiling = "grid_ceiling",
		RoomChase = "room_chase",
		CallResponse = "call_response",
		BeatSnaps = "beat_snaps",
		StrobeLattice = "strobe_lattice",
		StackUp = "stack_up",
		Wipe = "wipe",
		Shockwave = "shockwave",
		Pinwheel = "pinwheel",
		Zigzag = "zigzag",
		Waterfall = "waterfall",
		Starfield = "starfield",
	}

local LEVEL_OF: { [Shape]: Level } = {
	[SHAPE.OpenClose] = LEVEL.Fan,
	[SHAPE.Sweep] = LEVEL.Fan,
	[SHAPE.Ripple] = LEVEL.Fan,
	[SHAPE.Scissor] = LEVEL.Fan,
	[SHAPE.Cone] = LEVEL.Fan,
	[SHAPE.HeightWave] = LEVEL.Fan,
	[SHAPE.FlickerChase] = LEVEL.Fan,
	[SHAPE.Roll] = LEVEL.Fan,
	[SHAPE.SlowFan] = LEVEL.Fan,
	[SHAPE.Converge] = LEVEL.Group,
	[SHAPE.Sheet] = LEVEL.Group,
	[SHAPE.JoinedFan] = LEVEL.Group,
	[SHAPE.CrossX] = LEVEL.Group,
	[SHAPE.Crossfire] = LEVEL.Group,
	[SHAPE.Cage] = LEVEL.Group,
	[SHAPE.GroupChase] = LEVEL.Group,
	[SHAPE.Tunnel] = LEVEL.Group,
	[SHAPE.Star] = LEVEL.Venue,
	[SHAPE.Ceiling] = LEVEL.Venue,
	[SHAPE.Halo] = LEVEL.Venue,
	[SHAPE.Columns] = LEVEL.Venue,
	[SHAPE.Sunburst] = LEVEL.Venue,
	[SHAPE.Vortex] = LEVEL.Venue,
	[SHAPE.LightWalls] = LEVEL.Venue,
	[SHAPE.GridCeiling] = LEVEL.Venue,
	[SHAPE.RoomChase] = LEVEL.Room,
	[SHAPE.CallResponse] = LEVEL.Room,
	[SHAPE.BeatSnaps] = LEVEL.Room,
	[SHAPE.StrobeLattice] = LEVEL.Room,
	[SHAPE.StackUp] = LEVEL.Room,
	[SHAPE.Wipe] = LEVEL.Room,
	[SHAPE.Shockwave] = LEVEL.Room,
	[SHAPE.Pinwheel] = LEVEL.Room,
	[SHAPE.Zigzag] = LEVEL.Room,
	[SHAPE.Waterfall] = LEVEL.Room,
	[SHAPE.Starfield] = LEVEL.Room,
}

local SYNC: { Together: Sync, Mirrored: Sync, Wave: Sync, Kaleidoscope: Sync } =
	{ Together = "together", Mirrored = "mirrored", Wave = "wave", Kaleidoscope = "kaleidoscope" }

local FAMILY: { FanSweep: Family, Chase: Family, Snap: Family, Sheet: Family, Radial: Family } =
	{ FanSweep = "fan_sweep", Chase = "chase", Snap = "snap", Sheet = "sheet", Radial = "radial" }

-- each shape's family by its look (brief 76 item 4): fans that sweep, open and roll; beams that run laser to laser;
-- still shapes that snap on the beat; sheets and lattices of beams; shapes round a point or a ring
local FAMILY_OF: { [Shape]: Family } = {
	[SHAPE.OpenClose] = FAMILY.FanSweep,
	[SHAPE.Sweep] = FAMILY.FanSweep,
	[SHAPE.Ripple] = FAMILY.FanSweep,
	[SHAPE.Scissor] = FAMILY.FanSweep,
	[SHAPE.Cone] = FAMILY.FanSweep,
	[SHAPE.HeightWave] = FAMILY.FanSweep,
	[SHAPE.Roll] = FAMILY.FanSweep,
	[SHAPE.SlowFan] = FAMILY.FanSweep,
	[SHAPE.JoinedFan] = FAMILY.FanSweep,
	[SHAPE.FlickerChase] = FAMILY.Chase,
	[SHAPE.GroupChase] = FAMILY.Chase,
	[SHAPE.RoomChase] = FAMILY.Chase,
	[SHAPE.CallResponse] = FAMILY.Chase,
	[SHAPE.StackUp] = FAMILY.Chase,
	[SHAPE.Zigzag] = FAMILY.Chase,
	[SHAPE.Waterfall] = FAMILY.Chase,
	[SHAPE.Starfield] = FAMILY.Chase,
	[SHAPE.BeatSnaps] = FAMILY.Snap,
	[SHAPE.Star] = FAMILY.Snap,
	[SHAPE.CrossX] = FAMILY.Snap,
	[SHAPE.Crossfire] = FAMILY.Snap,
	[SHAPE.Sheet] = FAMILY.Sheet,
	[SHAPE.Cage] = FAMILY.Sheet,
	[SHAPE.Ceiling] = FAMILY.Sheet,
	[SHAPE.GridCeiling] = FAMILY.Sheet,
	[SHAPE.LightWalls] = FAMILY.Sheet,
	[SHAPE.Columns] = FAMILY.Sheet,
	[SHAPE.StrobeLattice] = FAMILY.Sheet,
	[SHAPE.Wipe] = FAMILY.Sheet,
	[SHAPE.Converge] = FAMILY.Radial,
	[SHAPE.Tunnel] = FAMILY.Radial,
	[SHAPE.Halo] = FAMILY.Radial,
	[SHAPE.Sunburst] = FAMILY.Radial,
	[SHAPE.Vortex] = FAMILY.Radial,
	[SHAPE.Shockwave] = FAMILY.Radial,
	[SHAPE.Pinwheel] = FAMILY.Radial,
}

local GENRE: { Techno: Genre, Edm: Genre } = { Techno = "techno", Edm = "edm" }

local PHASE: {
	Between: Phase,
	Intro: Phase,
	Calm: Phase,
	Main: Phase,
	Build: Phase,
	Drop: Phase,
	Rest: Phase,
} =
	{
		Between = "between",
		Intro = "intro",
		Calm = "calm",
		Main = "main",
		Build = "build",
		Drop = "drop",
		Rest = "rest",
	}

local COLOUR: { Hero: Colour, Accent: Colour, White: Colour } = { Hero = "hero", Accent = "accent", White = "white" }

local ACCENT = RoomNames.Accent
local COLOUR_PAIRS: { ColourPair } = {
	table.freeze({ hero = ACCENT.AccentA, accent = ACCENT.AccentB }),
	table.freeze({ hero = ACCENT.AccentB, accent = ACCENT.AccentA }),
}

local LaserNames = {}

LaserNames.Level = table.freeze(LEVEL)
LaserNames.Shape = table.freeze(SHAPE)
LaserNames.LevelOf = table.freeze(LEVEL_OF)
LaserNames.Sync = table.freeze(SYNC)
LaserNames.Family = table.freeze(FAMILY)
LaserNames.FamilyOf = table.freeze(FAMILY_OF)
LaserNames.Genre = table.freeze(GENRE)
LaserNames.Phase = table.freeze(PHASE)
LaserNames.Colour = table.freeze(COLOUR)
LaserNames.ColourPairs = table.freeze(COLOUR_PAIRS)

function LaserNames.isShape(name: string): boolean
	return LEVEL_OF[name :: Shape] ~= nil
end

function LaserNames.isGenre(name: string): boolean
	return name == GENRE.Techno or name == GENRE.Edm
end

return table.freeze(LaserNames)
