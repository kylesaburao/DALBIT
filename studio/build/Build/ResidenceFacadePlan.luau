--!strict
-- Upper GUST metres. The rear of each course seats on the surveyed inside
-- glass. The tower keeps its glazing, outer blades and corner screens.
local Rooms = require("./ResidenceRooms")
local between = require("./ResidenceShellPlan").between
local GLASS = Rooms.innerGlass
local CEILING = Rooms.galleryCeiling
local ROOF = Rooms.byId.W01.ceiling
local NAME = table.freeze({ band = "EdgeBand", lip = "TitaniumLip", hood = "Spandrel", fin = "JambFin" })
type Polygon = Rooms.Polygon
type Views = typeof(require("./ResidenceShell").views())
type Bounds = { ShellBottom: number, ShellTop: number }
export type Course = {
	name: string,
	path: Polygon,
	bottom: number,
	top: number,
	depth: number,
	closed: boolean,
}

-- Parallel offset of the octagon. At a mitre the centre line extends
-- beyond the tangent by half the thickness times tan(half the turn).
local function ring(depth: number): Polygon
	local offset = depth / 2
	local reach = offset * math.tan(math.pi / #GLASS)
	local path: Polygon = {}
	for _, p in GLASS do
		local u, v = p[1], p[2]
		table.insert(path, {
			u + math.sign(u) * (if math.abs(u) == GLASS[3][1] then offset else reach),
			v + math.sign(v) * (if math.abs(v) == GLASS[5][2] then offset else reach),
		})
	end
	return path
end

local function station(path: Polygon, face: number, x: number): { number }
	local a, b = path[face], path[face % #path + 1]
	return between({ (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }, b, x)
end

local function make(views: Views, bounds: Bounds, jamb: number, depth: number): { Course }
	local courses: { Course } = {}
	local function add(name: string, path: Polygon, bottom: number, top: number, thickness: number, closed: boolean)
		table.insert(
			courses,
			{ name = name, path = path, bottom = bottom, top = top, depth = thickness, closed = closed }
		)
	end

	local skin, raised = ring(depth), ring(2 * depth)
	add(NAME.band, skin, bounds.ShellBottom, 0, depth, true)
	add(NAME.lip, raised, CEILING, CEILING + jamb, 2 * depth, true)
	add(NAME.hood, skin, CEILING + jamb, ROOF, depth, true)
	add(NAME.band, skin, ROOF, bounds.ShellTop, depth, true)

	-- The sorted shell schedule sets every cut. Follow the opaque pier
	-- from each right jamb to the next left one, including blind chamfers.
	for i, w in views do
		local face = w.face
		local function upright(lo: number, hi: number)
			local path = { station(raised, face, lo), station(raised, face, hi) }
			add(NAME.fin, path, 0, CEILING, 2 * depth, false)
		end
		upright(w.lo - jamb, w.lo)
		upright(w.hi, w.hi + jamb)
		local bay = { station(skin, face, w.lo), station(skin, face, w.hi) }
		add(NAME.hood, bay, 0, w.sill, depth, false)
		add(NAME.hood, bay, w.head, CEILING, depth, false)

		local nextView = views[i % #views + 1]
		local pier = { station(skin, face, w.hi + jamb) }
		local stop = nextView.face + (if i == #views then #skin else 0)
		for j = face + 1, stop do
			table.insert(pier, skin[(j - 1) % #skin + 1])
		end
		table.insert(pier, station(skin, nextView.face, nextView.lo - jamb))
		add(NAME.hood, pier, 0, CEILING, depth, false)
	end
	return courses
end

return table.freeze({ make = make, name = NAME })
