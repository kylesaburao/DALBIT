--!strict
-- Edit-only horizontal construction. Slice the surveyed contours once at
-- their vertices, pairing crossings so the plate, pool and hall stay clear.
-- build93 shares the perimeter and full roof. ceiling makes only the gallery
-- layer with the three double-height openings beneath that roof.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local Plan = require("./ResidenceShellPlan")
local Kit, P, L = N.Kit, N.P, N.Plan
local R = Rooms.byId
local SCALE = N.MetresPerStud
local TOL = Kit.Detail.JOINT_TOL * SCALE
local GALLERY, ENVELOPE = "GalleryCeiling", "Envelope"
type Polygon = Rooms.Polygon
type Edge = { south: number, north: number }
type Sheet = { parent: Instance, name: string, lo: number, hi: number, finish: N.Finish }

-- Wedge +Z backs onto the wider edge of the bay, -Y onto its rectangle.
local function triangle(s: Sheet, a: number, b: number, v0: number, v1: number, sign: number)
	local width = math.abs(b - a)
	if width <= TOL then
		return
	end
	local back = sign * math.sign(b - a)
	local p = Instance.new("WedgePart")
	p.Name = s.name
	p.Size = Vector3.new(s.hi - s.lo, width, v1 - v0) / SCALE
	p.CFrame = N.cf((a + b) / 2, (v0 + v1) / 2, (s.lo + s.hi) / 2)
		* CFrame.Angles(0, if back > 0 then math.pi else 0, sign * back * math.pi / 2)
	Kit.finish(p, s.finish)
	p.Parent = s.parent
end

local function at(e: Edge, x: number): number
	return e.south + (e.north - e.south) * x
end

-- A narrow reveal can travel farther along a diagonal than it is wide.
-- Split by its clear width so every trapezoid has a rectangular middle.
local function bay(s: Sheet, left: Edge, right: Edge, v0: number, v1: number)
	local run = math.max(math.abs(left.north - left.south), math.abs(right.north - right.south))
	local narrow = math.min(right.south - left.south, right.north - left.north)
	local count = if narrow > TOL then math.max(1, math.ceil(run / narrow)) else 1
	for i = 1, count do
		local a, b = (i - 1) / count, i / count
		local x0, x1, y0, y1 = at(left, a), at(left, b), at(right, a), at(right, b)
		local u0, u1 = math.max(x0, x1), math.min(y0, y1)
		local south, north = v0 + (v1 - v0) * a, v0 + (v1 - v0) * b
		assert(u1 >= u0 - TOL, "ResidenceShellSkin: invalid trapezoid")
		if u1 - u0 > TOL then
			N.box(s.parent, s.name, u0, south, s.lo, u1, north, s.hi, s.finish)
		end
		triangle(s, x0, x1, south, north, -1)
		triangle(s, y0, y1, south, north, 1)
	end
end

local function crossings(paths: { Polygon }, south: number, north: number): { Edge }
	local edges: { Edge } = {}
	for _, path in paths do
		for i, p in path do
			local q = path[i % #path + 1]
			if math.min(p[2], q[2]) <= south and math.max(p[2], q[2]) >= north then
				local slope = (q[1] - p[1]) / (q[2] - p[2])
				table.insert(edges, { south = p[1] + slope * (south - p[2]), north = p[1] + slope * (north - p[2]) })
			end
		end
	end
	table.sort(edges, function(a, b)
		return a.south + a.north < b.south + b.north
	end)
	return edges
end

local function sheet(parent: Instance, name: string, paths: { Polygon }, lo: number, hi: number, finish: N.Finish)
	local s: Sheet = { parent = parent, name = name, lo = lo, hi = hi, finish = finish }
	local levels: { number } = {}
	for _, path in paths do
		for _, p in path do
			if table.find(levels, p[2]) == nil then
				table.insert(levels, p[2])
			end
		end
	end
	table.sort(levels)
	for i = 2, #levels do
		local south, north = levels[i - 1], levels[i]
		local edges = crossings(paths, south, north)
		assert(#edges % 2 == 0, "ResidenceShellSkin: incomplete contour")
		for j = 1, #edges, 2 do
			bay(s, edges[j], edges[j + 1], south, north)
		end
	end
end

local function envelope(m: Instance)
	sheet(m, "RevealFloor", { Rooms.innerGlass, L.Plate }, Kit.Residence.ShellBottom, 0, P.Oak)
	sheet(m, "RoofPlate", { Rooms.innerGlass, L.Hall }, R.W01.ceiling, Kit.Residence.ShellTop, P.Concrete)
end

local function gallery(m: Instance, openings: { Polygon })
	local contours = { Rooms.innerGlass, L.Hall, R.W01.poly }
	for _, opening in openings do
		table.insert(contours, opening)
	end
	sheet(m, GALLERY, contours, Rooms.galleryCeiling, R.W01.ceiling, P.Paving)
end

local function ceiling(parent: Instance): Model
	local upper = require("./Residence93StructurePlan")
	local m, flush = Kit.chunk(GALLERY)
	local openings: { Polygon } = {}
	for _, r in upper.cuts do
		table.insert(openings, { { r[1], r[2] }, { r[3], r[2] }, { r[3], r[4] }, { r[1], r[4] } })
	end
	gallery(m, openings)
	return Kit.structural(flush(parent))
end

local function build93(parent: Instance)
	local m, flush = Kit.chunk(ENVELOPE)
	envelope(m)
	Kit.structural(m)
	ceiling(m)
	flush(parent)
end

local function build(parent: Instance)
	local m, flush = Kit.chunk(ENVELOPE)
	local roof = Rooms.galleryCeiling
	envelope(m)
	gallery(m, {})
	for _, room in Rooms.list do
		if not room.subspace and room.ceiling < roof then
			local zone = N.model(m, room.id)
			sheet(zone, "Ceiling", { Plan.envelope(room) }, room.ceiling, room.ceiling + Rooms.wall, P.Paving)
		end
	end
	Kit.structural(flush(parent))
end

return table.freeze({ build = build, build93 = build93, ceiling = ceiling })
