--!strict
-- LaserNames: the laser engine's names (brief 51): its three levels, every shape of the user's menu (items 9 to 15 and
-- 30 to 33) with the level it plays at, the track genres (item 22), the score's phases and the colour roles a layer
-- takes (items 24 and 47). Every name the engine, its score and its tests compare comes from here; Kit's per-track
-- overrides (Kit.LaserTracks.Overrides) hold these values as text, checked against these tables by
-- studio/club/tests/show/laser_score.luau.
--   LaserNames.Level      fan (one emitter's 5-beam fan), group (a neighbour group), venue (the whole venue)
--   LaserNames.Shape      every shape, by its menu name
--   LaserNames.LevelOf    each shape's level
--   LaserNames.Genre      techno or edm (EDM and house)
--   LaserNames.Phase      what a stretch of the score plays: between tracks, intro, calm, main, build, drop, rest
--                         (the calm look after a long high stretch) or dark
--   LaserNames.Colour     a layer's colour role: the track pair's hero or accent colour, or white (hits only)
--   LaserNames.ColourPairs the track colour pairs a score picks from: the room's two accents (RoomNames.Accent), each
--                         way round, as { hero, accent }
--   LaserNames.isShape(name) -> boolean, LaserNames.isGenre(name) -> boolean
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserNames. Mirror of
-- studio/club/client/Show/Laser/LaserNames.luau.
local RoomNames = require("../RoomNames")

export type Level = "fan" | "group" | "venue"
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
export type Genre = "techno" | "edm"
export type Phase = "between" | "intro" | "calm" | "main" | "build" | "drop" | "rest" | "dark"
export type Colour = "hero" | "accent" | "white"
export type ColourPair = { hero: RoomNames.RoomAccent, accent: RoomNames.RoomAccent }

local LEVEL: { Fan: Level, Group: Level, Venue: Level } = { Fan = "fan", Group = "group", Venue = "venue" }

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
	Dark: Phase,
} =
	{
		Between = "between",
		Intro = "intro",
		Calm = "calm",
		Main = "main",
		Build = "build",
		Drop = "drop",
		Rest = "rest",
		Dark = "dark",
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
