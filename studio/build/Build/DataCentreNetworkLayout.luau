--!strict
-- GUST interconnect centre lines in upper U,V metres. A span ends at each
-- junction. Crossings on different levels are separate, even within one service.
-- Row zero is the hall side of a plant outlet. Other landings face the signed U end.
local L = require("./DataCentreLayout")
local R = require("./DataCentreKitRacks")
local Layout = {}
local Service = table.freeze({ A = R.Feed[1], B = R.Feed[2], Fibre = "Fibre", Supply = "Supply", Return = "Return" })
Layout.Service = Service
-- Stock in metres, shared by the network constructor and wall glands.
Layout.Main = table.freeze({ bus = 0.13, depth = 0.074, ladder = 0.136, pipe = 0.04, vertical = 0.10, socket = 0.152 })
Layout.Kind = table.freeze({ Bend = "bend", Tee = "tee", Cross = "cross" })

export type Point = { u: number, v: number, h: number }
export type Span = { a: Point, b: Point, id: string, main: boolean }
export type Node = { at: Point, id: string, kind: string }
export type Landing = { at: Point, id: string, row: number, side: number }
export type Station = { at: Point, alongU: boolean, length: number }
export type Graph = { spans: { Span }, nodes: { Node }, landings: { Landing }, stations: { Station } }

-- Main corridors follow the cross aisles and the outer suspended walks.
-- The smaller inner runs stop short of the stair and the rotated shaft.
local OUTER, AISLE, INNER = 47.30, 26.55, 7.80
local STAIR = L.stairs[2]
local PITCH = 0.18
local SPINE, TIE = 3.99, R.PlantTop
local DRY, WET = 3.61, 3.40
local NECK = 3.30
local OUTLET = 50
local SUPPORT = 4
local PAD = 0.08
local ROW_BIAS = -0.10

-- Each transverse link has its own lane. The lower pair lands on the machine
-- circuit of the exchanger. Fibre interconnects the network cabinets directly.
type Route = {
	id: string,
	lane: number,
	shoulder: number,
	setback: number,
	base: number,
	level: number,
	north: number,
	south: number,
	source: number,
}
local ports = R.PlantPorts
local top = L.heights.rows[2]
local routes: { Route } = {
	{
		id = Service.A,
		lane = -1,
		shoulder = R.FeedSides[1] * R.Shoulder,
		setback = -R.Crown,
		base = top,
		level = DRY,
		north = ports.A,
		south = -17.4,
		source = -1,
	},
	{
		id = Service.B,
		lane = 1,
		shoulder = R.FeedSides[2] * R.Shoulder,
		setback = -R.Crown,
		base = top,
		level = DRY,
		north = ports.B,
		south = -17.1,
		source = 1,
	},
	{
		id = Service.Fibre,
		lane = 0,
		shoulder = 0.404,
		setback = 0.054,
		base = NECK,
		level = DRY,
		north = 18,
		south = -16.8,
		source = 0,
	},
	{
		id = Service.Supply,
		lane = -2,
		shoulder = R.Mains[1].y,
		setback = 0.151,
		base = NECK,
		level = WET,
		north = 17.3,
		south = ports.Supply,
		source = -1,
	},
	{
		id = Service.Return,
		lane = 2,
		shoulder = R.Mains[2].y,
		setback = 0.151,
		base = NECK,
		level = WET,
		north = 18.7,
		south = ports.Return,
		source = -1,
	},
}

type Spine = { axis: number, cuts: { [number]: Point }, taps: { [number]: { Point } } }
type Lanes = { [number]: Spine }
type Field = { main: Lanes, south: Lanes, west: Lanes }
local function mm(x: number): number
	return math.round(x * 1000) / 1000
end
local function point(u: number, v: number, h: number): Point
	return { u = mm(u), v = mm(v), h = h }
end
local function span(g: Graph, route: Route, a: Point, b: Point, main: boolean)
	table.insert(g.spans, { id = route.id, a = a, b = b, main = main })
end
local function lanes(axes: { number }, route: Route): Lanes
	local result: Lanes = {}
	for _, axis in axes do
		result[axis] = { axis = mm(axis + route.lane * PITCH), cuts = {}, taps = {} }
	end
	return result
end
local function takeoff(g: Graph, r: Route, line: Spine, v: number, h: number, main: boolean): Point
	local seat = point(line.axis, v, SPINE)
	local low = point(line.axis, v, h)
	assert(line.cuts[seat.v] == nil, "Duplicate spine junction")
	line.cuts[seat.v] = seat
	span(g, r, seat, low, main)
	return low
end

-- Assign a single service end to each row. Prefer the cross aisle when
-- available, then the nearer side of the outboard or inner satellite.
local function connection(field: Field, start: number, stop: number, v: number): (Spine, number)
	for _, s in R.Sides do
		local u = if s < 0 then start else stop
		if math.abs(math.abs(u) - AISLE) <= 3 * R.Pitch then
			return field.main[math.sign(u) * AISLE], s
		end
	end
	local best, side, distance = field.main[-AISLE], -1, math.huge
	for _, s in R.Sides do
		local u = if s < 0 then start else stop
		for _, a in { -AISLE, AISLE, -OUTER, OUTER, -INNER, INNER } do
			local d = math.abs(u - a)
			if d < distance then
				local zone = if math.abs(a) ~= INNER or v > 0
					then field.main
					elseif v < STAIR then field.south
					else field.west
				if zone[a] ~= nil then
					best, side, distance = zone[a], s, d
				end
			end
		end
	end
	return best, side
end
local function branches(g: Graph, r: Route, field: Field)
	for i, rect in L.rows do
		local run = R.run(rect, L.counts[i])
		local line, side = connection(field, run.start, run.stop, run.middle)
		local endU = if side < 0 then run.start else run.stop
		local foot = point(endU + side * r.setback, run.middle + r.shoulder, r.base)
		local head = point(foot.u, foot.v, r.level)
		table.insert(g.landings, { at = foot, id = r.id, row = i, side = side })
		span(g, r, foot, head, false)
		-- Opposing runs share a single riser to the main directly above.
		local taps = line.taps[foot.v]
		if taps == nil then
			taps = { takeoff(g, r, line, foot.v, r.level, false) }
			line.taps[foot.v] = taps
		end
		table.insert(taps, head)
	end
end

local function byU(a: Point, b: Point): boolean
	return a.u < b.u
end
local function byV(a: Point, b: Point): boolean
	return a.v < b.v
end
local function chain(g: Graph, r: Route, points: { Point }, alongU: boolean, main: boolean)
	table.sort(points, if alongU then byU else byV)
	for i = 2, #points do
		span(g, r, points[i - 1], points[i], main)
	end
end

-- Supports stay off the risers. Use the gaps between the two roof taps
-- wherever there is a row below. Carry the same pitch across the open aisles.
local function longitudinal(g: Graph, axis: number, points: { Point })
	local stops: { number } = {}
	local lo, hi = points[1].v + R.Pitch, points[#points].v - R.Pitch
	for _, rect in L.rows do
		local v = mm((rect[2] + rect[4]) / 2 + ROW_BIAS)
		if v >= lo and v <= hi and stops[#stops] ~= v then
			table.insert(stops, v)
		end
	end
	local function support(v: number)
		table.insert(g.stations, { at = point(axis, v, SPINE), alongU = false, length = 4 * PITCH + 2 * PAD })
	end
	if #stops == 0 then
		support((lo + hi) / 2)
		return
	end
	if stops[1] - lo > SUPPORT / 2 then
		table.insert(stops, 1, lo)
	end
	if hi - stops[#stops] > SUPPORT / 2 then
		table.insert(stops, hi)
	end
	for i, v in stops do
		if i > 1 then
			local delta = v - stops[i - 1]
			local n = math.ceil(delta / SUPPORT)
			for step = 1, n - 1 do
				support(v - delta * step / n)
			end
		end
		support(v)
	end
end
local function transverse(g: Graph, axes: { number }, v0: number, v1: number)
	for i = 2, #axes do
		local left, right = axes[i - 1], axes[i]
		local count = math.ceil((right - left) / SUPPORT)
		for j = 1, count do
			local u = left + (right - left) * (j - 0.5) / count
			table.insert(g.stations, { at = point(u, (v0 + v1) / 2, TIE), alongU = true, length = v1 - v0 + 2 * PAD })
		end
	end
end

local function ties(g: Graph, r: Route, field: Field)
	local north, south, spur = {}, {}, {}
	for _, axis in { -OUTER, -AISLE, -INNER, INNER, AISLE, OUTER } do
		table.insert(north, takeoff(g, r, field.main[axis], r.north, TIE, true))
	end
	for _, axis in { -AISLE, -INNER, INNER, AISLE } do
		local zone = if math.abs(axis) == INNER then field.south else field.main
		table.insert(south, takeoff(g, r, zone[axis], -32.1 + r.lane * 0.3, TIE, true))
	end
	table.insert(spur, takeoff(g, r, field.main[-AISLE], r.south, TIE, true))
	table.insert(spur, takeoff(g, r, field.west[-INNER], r.south, TIE, true))
	if r.source ~= 0 then
		local wet = r.level == WET
		local source = point(r.source * OUTLET, if wet then r.south else r.north, TIE)
		table.insert(g.landings, { at = source, id = r.id, row = 0, side = r.source })
		if wet then
			table.insert(spur, takeoff(g, r, field.main[-OUTER], r.south, TIE, true))
		end
		table.insert(if wet then spur else north, source)
	end
	chain(g, r, north, true, true)
	chain(g, r, south, true, true)
	chain(g, r, spur, true, true)
end
local function circuit(g: Graph, r: Route)
	local field: Field = {
		main = lanes({ -OUTER, -AISLE, -INNER, INNER, AISLE, OUTER }, r),
		south = lanes({ -INNER, INNER }, r),
		west = lanes({ -INNER }, r),
	}
	branches(g, r, field)
	ties(g, r, field)
	for _, zone in { field.main, field.south, field.west } do
		for axis, line in zone do
			for _, taps in line.taps do
				chain(g, r, taps, true, false)
			end
			local points = {}
			for _, p in line.cuts do
				table.insert(points, p)
			end
			chain(g, r, points, false, true)
			if r.id == Service.Fibre then
				longitudinal(g, axis, points)
			end
		end
	end
end

local function fittings(g: Graph)
	local degree: { [Point]: number } = {}
	for _, s in g.spans do
		for _, p in { s.a, s.b } do
			degree[p] = (degree[p] or 0) + 1
		end
	end
	for _, s in g.spans do
		for _, p in { s.a, s.b } do
			local count = degree[p]
			if count > 1 then
				local kind = if count == 2
					then Layout.Kind.Bend
					elseif count == 3 then Layout.Kind.Tee
					else Layout.Kind.Cross
				table.insert(g.nodes, { id = s.id, at = p, kind = kind })
				degree[p] = 0
			end
		end
	end
end

function Layout.build(): Graph
	local g: Graph = { spans = {}, nodes = {}, landings = {}, stations = {} }
	for _, r in routes do
		circuit(g, r)
	end
	transverse(g, { -OUTER, -AISLE, -INNER, INNER, AISLE, OUTER }, 17.3, 18.7)
	transverse(g, { -AISLE, -INNER, INNER, AISLE }, -32.7, -31.5)
	transverse(g, { -AISLE, -INNER }, -17.4, ports.Return)
	transverse(g, { -OUTER, -AISLE }, ports.Supply, ports.Return)
	fittings(g)
	return g
end
return table.freeze(Layout)
