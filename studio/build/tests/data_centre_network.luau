--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_network.luau kit studio/npc/tests/kit.luau
-- Check the five disjoint physical networks, all row and plant contacts, and the
-- clearance of the routes including space reserved for sleeves and takeoffs.
local kitSrc, stubs = ...
local D = require("../../npc/tests/kitload").load(kitSrc, stubs, require("../Plan")).DataCentre
local N = require("../Build/DataCentreNetworkLayout")
local R = require("../Build/DataCentreKitRacks")
local L = require("../Build/DataCentreLayout")
local g = N.build()
local S = N.Service
local epsilon = 1e-6
local function near(x: number, y: number)
	assert(math.abs(x - y) < epsilon, string.format("%g expected %g", x, y))
end

local neighbors: { [N.Point]: { N.Point } } = {}
local ids: { [N.Point]: string } = {}
local function edge(p: N.Point, q: N.Point, id: string)
	assert(ids[p] == nil or ids[p] == id, "Shorted services")
	ids[p] = id
	local list = neighbors[p]
	if list == nil then
		list = {}
		neighbors[p] = list
	end
	assert(table.find(list, q) == nil, "Duplicate span")
	table.insert(list, q)
end
for _, s in g.spans do
	edge(s.a, s.b, s.id)
	edge(s.b, s.a, s.id)
end

local marked: { [N.Point]: boolean } = {}
local function mark(p: N.Point, id: string, degree: number)
	assert(ids[p] == id and not marked[p] and #neighbors[p] == degree, "Incorrect or duplicate fitting")
	marked[p] = true
end
for _, node in g.nodes do
	mark(node.at, node.id, if node.kind == N.Kind.Bend then 2 elseif node.kind == N.Kind.Tee then 3 else 4)
end

-- Traverse the installed spans from each plant terminal. The open optical
-- ladder originates at network cabinets, so use the first run as its root.
local contacts: { [string]: { [number]: N.Landing } } = {}
for _, port in g.landings do
	mark(port.at, port.id, 1)
	local list = contacts[port.id]
	if list == nil then
		list = {}
		contacts[port.id] = list
	end
	assert(list[port.row] == nil, "Two takeoffs for the same run")
	list[port.row] = port
end
local visited: { [N.Point]: boolean } = {}
local function checkRoute(id: string)
	local entries = contacts[id]
	local source = entries[if id == S.Fibre then 1 else 0]
	if id ~= S.Fibre then
		local wall = if id == S.B then 1 else -1
		near(source.at.u, wall * 50)
		near(source.at.h, R.PlantTop)
		local ports: { [string]: number } = R.PlantPorts
		near(source.at.v, ports[id])
	else
		assert(entries[0] == nil, "Unexpected fibre inlet")
	end
	local queue = { source.at }
	visited[source.at] = true
	while #queue > 0 do
		local p = assert(table.remove(queue))
		for _, other in neighbors[p] do
			if not visited[other] then
				visited[other] = true
				table.insert(queue, other)
			end
		end
	end
	local total = 0
	for i, rect in L.rows do
		local port = entries[i]
		assert(visited[port.at], id .. " missing " .. R.id(i))
		local run = R.run(rect, L.counts[i])
		local side = port.side
		assert(math.abs(side) == 1 and side == contacts[S.A][i].side, "Mismatched row ends")
		local power = id == S.A or id == S.B
		local offset = if power then -R.Crown elseif id == S.Fibre then 0.054 else 0.151
		local v = if power
			then (if id == S.A then R.Shoulder else -R.Shoulder)
			elseif id == S.Fibre then 0.404
			else R.Mains[if id == S.Supply then 1 else 2].y
		local x = if side < 0 then run.start else run.stop
		near(port.at.u, x + side * offset)
		near(port.at.v, run.middle + v)
		near(port.at.h, if power then L.heights.rows[2] else 3.30)
		-- March the contiguous cabinet modules to the far termination.
		near(x - side * L.counts[i] * R.Pitch, if side < 0 then run.stop else run.start)
		total += L.counts[i]
	end
	assert(total == 1694 and #L.rows == 123, "Incomplete floor")
end
for _, id in { S.A, S.B, S.Fibre, S.Supply, S.Return } do
	checkRoute(id)
end
for p in neighbors do
	assert(visited[p] and marked[p], "Unconnected or unmarked span")
end
print("PASS", #g.landings, "landings", #g.nodes, "fittings", #g.spans, "spans")

type Bounds = { u: number, v: number, x: number, y: number, low: number, high: number, span: N.Span }
local function bounds(s: N.Span): Bounds
	local a, b = s.a, s.b
	local r = if s.main
		then 0.08
		elseif s.id == S.Fibre then 0.045
		elseif s.id == S.Supply or s.id == S.Return then 0.025
		else 0.05
	local length = math.abs(a.u - b.u) + math.abs(a.v - b.v) + math.abs(a.h - b.h)
	assert(length + epsilon >= (if s.main then 0.16 else 0.09), "Short fitting")
	assert(
		(if a.u ~= b.u then 1 else 0) + (if a.v ~= b.v then 1 else 0) + (if a.h ~= b.h then 1 else 0) == 1,
		"Diagonal"
	)
	return {
		u = math.min(a.u, b.u) - r,
		v = math.min(a.v, b.v) - r,
		x = math.max(a.u, b.u) + r,
		y = math.max(a.v, b.v) + r,
		low = math.min(a.h, b.h) - (if a.h == b.h then r else 0),
		high = math.max(a.h, b.h) + r,
		span = s,
	}
end
local function separated(b: Bounds, r: { number }): boolean
	return b.u >= r[3] or b.x <= r[1] or b.v >= r[4] or b.y <= r[2]
end
-- Study polygons are counterclockwise. Test the inward normal of every edge.
local function plane(b: Bounds, polygon: { { number } }, inside: boolean): boolean
	for i, p in polygon do
		local q = polygon[i % #polygon + 1]
		local a, c = p[2] - q[2], q[1] - p[1]
		local u = if (a > 0) == inside then b.u else b.x
		local v = if (c > 0) == inside then b.v else b.y
		if a * (u - p[1]) + c * (v - p[2]) < 0 then
			return not inside
		end
	end
	return inside
end
local function keepouts(b: Bounds)
	assert(plane(b, L.perimeter, true), "Outside hall")
	assert(separated(b, L.core) or plane(b, L.corePolygon, false), "Core")
	assert(separated(b, L.stairs) and separated(b, D.LocalShaft) and separated(b, D.LocalApron), "Stair or local lift")
	for _, room in { L.plant.A, L.plant.B, L.plant.Cooling } do
		assert(separated(b, { room[1][1], room[1][2], room[3][1], room[3][2] }), "Plant wall")
	end
	for _, pier in L.circles do
		local u, v, r = pier[1] :: number, pier[2] :: number, pier[3] :: number
		local du, dv = u - math.clamp(u, b.u, b.x), v - math.clamp(v, b.v, b.y)
		assert(du * du + dv * dv > r * r, "Pier " .. tostring(pier[4]))
	end
	assert(
		b.low >= L.heights.rows[2]
			and b.high
				< math.min(
					L.heights.hangers[1],
					L.heights.room[1],
					L.walkwayLevels.lowest,
					L.heights.bridges[1],
					L.heights.trusses[1]
				),
		"Vertical reservation"
	)
end
local boxes: { Bounds } = {}
for _, span in g.spans do
	local b = bounds(span)
	keepouts(b)
	table.insert(boxes, b)
end
table.sort(boxes, function(a: Bounds, b: Bounds)
	return a.u < b.u
end)
for i, b in boxes do
	for j = i + 1, #boxes do
		local c = boxes[j]
		if c.u >= b.x then
			break
		end
		if c.v < b.y and c.y > b.v and c.low < b.high and c.high > b.low then
			local a, z = b.span, c.span
			assert(a.a == z.a or a.a == z.b or a.b == z.a or a.b == z.b, "Collision outside a junction")
		end
	end
end
print("ALL PASS network routes", #g.stations, "support stations")
