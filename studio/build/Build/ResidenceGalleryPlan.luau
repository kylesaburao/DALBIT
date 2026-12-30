--!strict
-- Wall elevations in upper GUST metres. A bay's origin is the finished
-- wall face, +Z points into the gallery. Only the inward faces of the
-- perimeter have window stations, measured counterclockwise from midspan.
local Rooms = require("./ResidenceRooms")
local R, GLASS = Rooms.byId, Rooms.innerGlass
local HALF = Rooms.wall / 2
local SOUTH, NORTH, WEST = 1, 5, 7

export type Medium = "diptych" | "ink" | "panorama" | "scroll" | "moon"
export type Bay = {
	name: string,
	medium: Medium,
	u: number,
	v: number,
	yaw: number,
	span: number,
	width: number,
	height: number,
	centre: number,
	face: number?,
}
local bays: { Bay } = {}

local function hang(
	name: string,
	medium: Medium,
	u: number,
	v: number,
	yaw: number,
	span: number,
	width: number,
	height: number,
	centre: number,
	face: number?
)
	table.insert(
		bays,
		table.freeze({
			name = name,
			medium = medium,
			u = u,
			v = v,
			yaw = yaw,
			span = span,
			width = width,
			height = height,
			centre = centre,
			face = face,
		})
	)
end

-- Across from the window seats, two pairs of painted screens. Leave the
-- opening between the baths and the clipped corner of Q02 unlined.
local function north(r: Rooms.Room, name: string, medium: Medium, width: number, height: number, centre: number)
	local a = if r == R.Q02 then R.H09.u1 else r.u0
	hang(name, medium, (a + r.u1) / 2, r.v1 + HALF, 180, r.u1 - a - Rooms.wall, width, height, centre)
end
north(R.P08, "Persimmon", "diptych", 4.2, 2.15, 1.84)
north(R.P10, "Indigo", "diptych", 3.6, 1.85, 1.67)
north(R.Q02, "Mist", "ink", 5.1, 1.85, 1.75)
north(R.H09, "HighPass", "ink", 3.6, 2.1, 1.92)
local guest = R.Q05
hang(
	"Foothills",
	"ink",
	guest.u0 - HALF,
	(guest.v0 + guest.v1) / 2,
	-90,
	guest.v1 - guest.v0 - Rooms.wall,
	5.6,
	2.1,
	1.78
)

-- The pool wall runs from the mitre to the return of the plant room.
local function south(r: Rooms.Room, name: string, medium: Medium, width: number, height: number, centre: number)
	local a = if r == R.W01 then r.poly[1][1] + Rooms.wall else r.u0
	local b = if r == R.W01 then R.H07.u0 else r.u1
	hang(name, medium, (a + b) / 2, r.v0 - HALF, 0, b - a - Rooms.wall, width, height, centre)
end
south(R.W01, "Tide", "panorama", 7.2, 2.15, 1.8)
south(R.H07, "Undertow", "panorama", 6.2, 1.65, 1.72)
south(R.H10, "Fulcrum", "scroll", 3.2, 2.15, 1.92)
south(R.H04, "Orbit", "moon", 3.6, 1.85, 1.67)
south(R.H03, "Pendulum", "scroll", 4.2, 1.95, 1.83)
south(R.H05, "Counterweight", "scroll", 2.8, 2.25, 1.7)

-- Recessed views alternate with narrow prints. Centre the end pieces on
-- the three long approaches, inside the lines of their side returns.
local n, s = GLASS[NORTH][2] - Rooms.wall, GLASS[SOUTH][2] + Rooms.wall
local w = GLASS[WEST][1] + Rooms.wall
local function endWidth(a: number, b: number): number
	return 2 * (math.min(math.abs(a), math.abs(b)) - Rooms.wall)
end
hang("HarvestMoon", "moon", w, 0, 90, endWidth(R.W02.v1, guest.v0), 4.45, 2.5, 1.93, WEST)
hang("Dawn", "ink", 0, n, 0, endWidth(R.P13.u1, R.P14.u0), 4.35, 1.78, 1.78, NORTH)
hang("Nightfall", "diptych", 0, s, 180, endWidth(R.H10.u1, R.H04.u0), 3.75, 2.3, 1.85, SOUTH)
hang("Equinox", "scroll", (R.P14.u1 + R.P08.u0) / 2, n, 0, 3.8, 1.6, 2.1, 1.76, NORTH)
hang("Balance", "moon", (R.P13.u0 + R.Q02.u1) / 2, n, 0, 3.8, 2, 1.84, 1.64, NORTH)
hang("Spindle", "scroll", (R.H04.u1 + R.H03.u0) / 2, s, 180, 3.8, 1.55, 2.3, 1.81, SOUTH)

hang("Spool", "diptych", (R.H09.u1 + R.H09.u0) / 2, n, 0, 5, 3.3, 2.1, 1.72, NORTH)
hang("Crescent", "moon", (R.H10.u0 + R.H07.u1) / 2, s, 180, 3.8, 2.1, 1.8, 1.87, SOUTH)

local function checkView(face: number, lo: number, hi: number)
	for _, bay in bays do
		if bay.face == face then
			local x = if face == WEST then -bay.v elseif face == NORTH then -bay.u else bay.u
			assert(x + bay.span / 2 <= lo or x - bay.span / 2 >= hi, `ResidenceGallery: {bay.name} covers a view`)
		end
	end
end

return table.freeze({ bays = table.freeze(bays), checkView = checkView })
