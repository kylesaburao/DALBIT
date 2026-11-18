--!strict
-- The Build's shared fit-out layout (split from Build/init): the values and plan helpers the system, zone and props
-- modules (Systems, Sound, Zones*, HwaDetail, UmbraParts, PropZones*) all read, and the registry's types. Owned by the
-- Build's owner (studio/build).
--   Common.F                                  Kit.Finish
--   Common.PLATE, Common.G                    Plan.PLATE, Plan.GLASS_IN
--   Common.child(parent, name): Instance    parent's child `name`, built before; an error when it is missing
--   Common.rect(r): Rect                      a copy of plan rect r {x0, y0, x1, y1}
--   Common.square(x, y, h): Rect              the square rect of half-side h centred on plan (x, y)
--   Common.columnLabel(c): string             a mega-column's grid label from its plan centre in Plan.COLS
--   Common.MULLION_IN, Common.inMullions(r)   the lower facade mullions' inner faces, and a rect stopped at them
--   Common.tintedLines(): { Line }            the tinted lower facade runs
--   Common.Tables                             the grill tables' centres by where they stand (northRooms, westRooms,
--                                             hwaOpen, terrace)
--   Common.zL and the lower floor's shared layouts and finishes (ALL_SIDES, OPPOSITE, FACING, ROOM_SEATS, HWA_*,
--   CLUB_*, UMBRA_STOOL, WEST_SOBAN), and the door and set names (DOOR_SWING, FLUSH_LEAF, CLUB_SOUND)
-- Types: Rect, Point, Centre, Line, Finish (Facade.Finish), Vitrine (Fitout.vitrineLayout's inside), Builder (one system's or zone's builder: it builds into the folder it is given) and
-- Registry ({ [system]: { [zone]: Builder } }, a module's part of Build.ZONES or Build.PROPS; Build/init merges them).
-- ModuleScript at ServerStorage.DalbitBuild.Build.Common. Mirror of studio/build/Build/Common.luau in the project
-- folder.
local Kit = require("../Kit")
local Facade = require("./Facade")

export type Rect = { number }
export type Point = { number }
-- a grill table's plan centre {tx, ty} (Tables), named when its setting chunk's name is not the settings' default
export type Centre = { [number]: number, name: string? }
export type Line = { axis: string, c: number, a0: number, a1: number }
export type Finish = Facade.Finish
-- a case's inside (Fitout.vitrineLayout): its rect, floor and top, and its shelves' and rails' heights
export type Vitrine = { rect: Rect, zFloor: number, zTop: number, shelves: { number }, rails: { number } }
export type Builder = (f: Instance) -> ()
export type Registry = { [string]: { [string]: Builder } }

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local F = Kit.Finish

local PLATE, G = Plan.PLATE, Plan.GLASS_IN

-- The child `name` of `parent` that the build made before this step (a system's folder, a zone's chunk): an error
-- naming both when it is missing.
local function child(parent: Instance?, name: string): Instance
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	assert(found ~= nil, "Build: no " .. name .. " under " .. (if parent ~= nil then parent:GetFullName() else "nil"))
	return found
end

local function rect(r: Rect): Rect
	return { r[1], r[2], r[3], r[4] }
end

-- A mega-column's grid label (A1 ... C3) from its plan centre c in Plan.COLS: the RING letter of its x, the RING
-- number of its y.
local function columnLabel(c: Point): string
	return ({ "A", "B", "C" })[assert(table.find(Plan.RING, c[1]), "columnLabel: x off the ring")]
		.. assert(table.find(Plan.RING, c[2]), "columnLabel: y off the ring")
end

-- Swing doors are built parked open, turned this many plan degrees about the hinge from closed
-- (a half turn, flat against the wall).
local DOOR_SWING = 180
-- the ECLIPSE flush door's leaf: Systems.Lower builds it, Systems.Sound finds it for MusicRooms
local FLUSH_LEAF = "FlushDoorLeaf"
-- the club's set: its Kit.Sound zone and asset, which Systems.Sound names its chunk and player by and
-- ECLIPSE's light rig follows
local CLUB_SOUND = { "Eclipse", "MusicEclipse" }

-- The lower facade mullions' inner faces stand this far in from the plate's edges: walls and
-- furniture against the facade stop there.
local MULLION_IN = G + D.MULLION_D / 2

-- Rect r stopped at the lower facade mullions' inner faces (the plan runs some rects to the glass
-- line).
local function inMullions(r: Rect): Rect
	local lo, hi = MULLION_IN, PLATE - MULLION_IN
	return { math.max(r[1], lo), math.max(r[2], lo), math.min(r[3], hi), math.min(r[4], hi) }
end

-- The tinted lower facade runs (Plan.TINTED_GLASS, lines {x0, y0, x1, y1}), each {axis, c, a0, a1}:
-- a line along plan `axis` at c across it.
local function tintedLines(): { Line }
	local out: { Line } = {}
	for _, t in Plan.TINTED_GLASS do
		if t[2] == t[4] then
			table.insert(out, { axis = "x", c = t[2], a0 = t[1], a1 = t[3] })
		else
			table.insert(out, { axis = "y", c = t[1], a0 = t[2], a1 = t[4] })
		end
	end
	return out
end

-- The grill tables' centres {tx, ty} from Plan, by where they stand; the furniture and the
-- table settings both read them from here.
local Tables = {}

-- the lower floor's north private rooms': one per room, then the second ones (NORTH_ROOM_EXTRA_TABLES)
function Tables.northRooms(): { Centre }
	local out: { Centre } = {}
	for _, r in Plan.NORTH_ROOMS do
		table.insert(out, { r[3], Plan.NORTH_ROOM_TABLE_Y })
	end
	for _, e in Plan.NORTH_ROOM_EXTRA_TABLES do
		table.insert(out, { e[2], Plan.NORTH_ROOM_TABLE_Y })
	end
	return out
end

-- the lower floor's west private rooms', long axis north-south: each room's WEST_ROOM_TABLES (none in the restroom
-- room, one in the platform room)
function Tables.westRooms(): { Centre }
	local out: { Centre } = {}
	for _, ys in Plan.WEST_ROOM_TABLES do
		for _, y in ys do
			table.insert(out, { Plan.WEST_ROOM_TABLE_X, y })
		end
	end
	return out
end

-- HWA lower's open floor's (phase 5c2), long axis east-west
function Tables.hwaOpen(): { Centre }
	local out: { Centre } = {}
	for _, t in Plan.HWA_OPEN_TABLES do
		table.insert(out, { t[1], t[2] })
	end
	return out
end

-- the terrace's, the slice's first (Systems.Portal)
function Tables.terrace(): { Centre }
	local out: { Centre } = {}
	for _, gy in Plan.TERRACE_Y do
		table.insert(out, { Plan.TERRACE_X, gy })
	end
	return out
end

-- ---------------------------------------------------------------- lower-floor fit-out
-- Layouts shared by the lower floor's zones and their props. Heights are read from Plan above the
-- lower floor zL.
local zL = Plan.Z_LOWER
local ALL_SIDES = { S = true, N = true, W = true, E = true }
local OPPOSITE = { S = "N", N = "S", W = "E", E = "W" }
local FACING = { N = 0, S = 180, W = 90, E = -90 } -- the plan yaw of a seat facing toward a side
local ROOM_SEATS = 4 -- HWA lower's grill tables (private rooms, open floor) seat 4 (README section 11)
-- HWA lower's grill tables (phase 5c2): Korean modern chairs (A1), the detailed table (A7-A10), its finishes also the
-- soban's (Fitout.soban: field, border, inlay, well, frame), and the floor cushions'
local HWA_CHAIR = {
	frame = F.LowerSeat,
	seat = F.HwaSeat,
	piping = F.HwaPiping,
	trim = F.HwaTrim,
	joinery = F.HwaJoinery,
	wear = F.HwaPiping,
}
local HWA_TABLE = {
	field = F.HwaTop,
	border = F.HwaTop,
	inlay = F.HwaTrim,
	well = F.GrillWell,
	cabinet = P.Hood,
	trim = F.HwaTrim,
}
local HWA_SOBAN =
	{ field = F.LowerSeat, border = F.LowerSeat, inlay = F.HwaTrim, well = F.GrillWell, frame = F.LowerSeat }
local WEST_SOBAN = "Soban" -- the west platform's soban: its chunk's name, which the food runtime keys its grill by
local HWA_CUSHION = { seat = F.HwaSeat, piping = F.HwaPiping, tassel = F.HwaTrim }
-- HWA lower's detailed stools (communal, glass bar; phase 5c2): charcoal wool on walnut frames, brass trim
local HWA_STOOL = { seat = F.HwaSeat, piping = F.HwaPiping, frame = F.LowerSeat, trim = F.HwaTrim }
-- the glass bar's under-bar stations in order along it (Fitout.underBar): no glass washer, whose rack's glasses would
-- be transparent behind the bar's Glass
local HWA_STATIONS = { "mat", "well", "garnish", "mat", "garnish", "well", "mat" }
-- the communal duct (E5): dark sheet, dark joint collars, brass hangers; its louvres (E7): brass frames, dark blades
local HWA_DUCT_FINISH = { body = P.Hood, collar = P.Grate, hanger = F.HwaTrim }
local HWA_LOUVRE_FINISH = { frame = F.HwaTrim, blade = P.Grate }
-- HWA lower's hidden downlights (item 5): a black ring round a recessed diffuser; its ceiling services (I6): brass
-- sprinklers, black detectors and plates, dark grilles, in this repeating order over the services' points
local HWA_DOWNLIGHT_FINISH = { ring = P.Hood, glow = P.Glow }
local HWA_SERVICE_FINISH = { trim = F.HwaTrim, body = P.Hood, grille = P.Grate }
local HWA_SERVICES = { "sprinkler", "detector", "sprinkler", "speaker", "sprinkler", "diffuser" }

-- Square rect of half-side h centred on plan (x, y).
local function square(x: number, y: number, h: number): Rect
	return { x - h, y - h, x + h, y + h }
end

-- ECLIPSE's furniture finishes (phase 5c1): stools; table, ledge and bar tops (A7: a polished field, a
-- black border, a brass inlay); ledges; upholstered seating.
local CLUB_STOOL = { seat = F.ClubSeat, piping = F.ClubPiping, frame = F.ClubFurniture, trim = F.ClubTrim }
local CLUB_TOP = { field = F.ClubTop, border = F.ClubFurniture, inlay = F.ClubTrim }
-- UMBRA's bar stools (C8): teal velvet with gold piping on lacquer legs with gold sabots
local UMBRA_STOOL = { seat = F.UmbraSeat, piping = F.UmbraPiping, frame = F.UmbraFrame, trim = F.UmbraGold }
local CLUB_LEDGE = { top = F.ClubTop, frame = F.ClubFurniture, trim = F.ClubTrim }
local CLUB_SEATING = {
	seat = F.ClubSeat,
	piping = F.ClubPiping,
	frame = F.ClubFurniture,
	top = F.ClubTop,
	trim = F.ClubTrim,
	throw = F.ClubThrow,
}
-- the service bar's under-bar stations in order along it (Fitout.underBar): two bartenders' stations either
-- side of the glass washer, each a mat with its tools, an ice well and a garnish tray
local CLUB_STATIONS = { "mat", "well", "garnish", "washer", "garnish", "well", "mat" }

return table.freeze({
	child = child,
	F = F,
	G = G,
	PLATE = PLATE,
	rect = rect,
	columnLabel = columnLabel,
	DOOR_SWING = DOOR_SWING,
	FLUSH_LEAF = FLUSH_LEAF,
	CLUB_SOUND = CLUB_SOUND,
	MULLION_IN = MULLION_IN,
	inMullions = inMullions,
	tintedLines = tintedLines,
	Tables = Tables,
	zL = zL,
	ALL_SIDES = ALL_SIDES,
	OPPOSITE = OPPOSITE,
	FACING = FACING,
	ROOM_SEATS = ROOM_SEATS,
	HWA_CHAIR = HWA_CHAIR,
	HWA_TABLE = HWA_TABLE,
	HWA_SOBAN = HWA_SOBAN,
	WEST_SOBAN = WEST_SOBAN,
	HWA_CUSHION = HWA_CUSHION,
	HWA_STOOL = HWA_STOOL,
	HWA_STATIONS = HWA_STATIONS,
	HWA_DUCT_FINISH = HWA_DUCT_FINISH,
	HWA_LOUVRE_FINISH = HWA_LOUVRE_FINISH,
	HWA_DOWNLIGHT_FINISH = HWA_DOWNLIGHT_FINISH,
	HWA_SERVICE_FINISH = HWA_SERVICE_FINISH,
	HWA_SERVICES = HWA_SERVICES,
	square = square,
	CLUB_STOOL = CLUB_STOOL,
	CLUB_TOP = CLUB_TOP,
	UMBRA_STOOL = UMBRA_STOOL,
	CLUB_LEDGE = CLUB_LEDGE,
	CLUB_SEATING = CLUB_SEATING,
	CLUB_STATIONS = CLUB_STATIONS,
})
