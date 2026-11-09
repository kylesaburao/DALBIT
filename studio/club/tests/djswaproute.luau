--!strict
-- Offline tests of DjSwapRoute (studio/club/DjSwapRoute.luau) on the real SeoulPlan: the route is whole, its spots are clear
-- of the room's furniture, and each path is the reverse of the other.
-- Run from the repo root:
--     luau studio/club/tests/djswaproute.luau
local DjRotation = require("../DjRotation")
local DjSwapRoute = require("../DjSwapRoute")
local SeoulNames = require("../../context/SeoulNames")
local SeoulPlan = require("../../context/SeoulPlan")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local BELOW: any = SeoulPlan.Below
local ROWS: any = SeoulNames.Rows
local SPOTS, SPACING, INSET, STEP, HEIGHT, BASE = 3, 4, 2, 0.5, 5, SeoulPlan.Root.z
local BODY = 1 -- a body's half-width: Kit.ClubLife.StandRoom's half
local OPTS = {
	base = BASE,
	spots = SPOTS,
	spacing = SPACING,
	inset = INSET,
	body = BODY,
	standStep = STEP,
	agentHeight = HEIGHT,
}

local function room(): any
	for _, r in BELOW.Rooms do
		if r.name == DjSwapRoute.PLAN.Room then
			return r
		end
	end
	error("no room")
end

local function make(): DjSwapRoute.Route
	local route, why = DjSwapRoute.fromPlan(BELOW, ROWS, OPTS)
	assert(route ~= nil, tostring(why))
	return route
end

-- the walk round the stand ring: the test's own values, about the stadium's (venuegeometry prints Kit's derived Lane and
-- Step: the walk band's middle is the stand ring)
local LANE, STEP_ROUND = 0, 4

-- each DJ set's stands as a ring (VenueDjs': Station each stand's index), and the floor's centre
local function rings(): ({ { DjRotation.Counter } }, DjRotation.Point)
	local out: { { DjRotation.Counter } } = {}
	for _, set in SeoulPlan.Production.Spots.Sets do
		local ring: { DjRotation.Counter } = {}
		for i, p in set.Stands do
			local s: any = p
			table.insert(ring, { Station = tostring(i), Stand = { x = s[1], y = s[2], z = s[3] + BASE } })
		end
		table.insert(out, ring)
	end
	local centre: any = SeoulPlan.Production.Spots.Floor.Centre
	return out, { x = centre[1], y = centre[2], z = 0 }
end

test("the route runs from outside the door along the gallery and up the whole spiral", function()
	local route = make()
	local door = route.body[1]
	local r = room()
	eq(door.x, route.gate.at.x, "outside the door, on the gate's line")
	eq(door.z, r.z + BASE, "on the room's floor")
	local stair: any = nil
	for _, s in BELOW.Stairs do
		if s.name == DjSwapRoute.PLAN.Stair then
			stair = s
		end
	end
	local last = stair.flights[#stair.flights]
	local head = route.body[#route.body]
	eq(head.z, last.z1 + BASE, "the head on the deck")
	for i = 2, #route.body do
		check(route.body[i].z >= route.body[i - 1].z, "never down on the way up, at point " .. i)
	end
end)

test("the gate is the green room's own door", function()
	local route = make()
	local r = room()
	eq(route.gate.at.x, r.cx, "the door's middle")
	check(math.abs(route.gate.at.y - (r.cy - r.d / 2)) < r.doors[1].width, "on the door's side")
end)

test("the spots are in the room, spaced, and no solid part stands on one", function()
	local route = make()
	local r = room()
	eq(#route.spots, SPOTS, "spots")
	local P = ROWS.Columns.Parts
	for i, spot in route.spots do
		check(math.abs(spot.at.x - r.cx) <= r.w / 2 - BODY, "inside the room's width")
		check(math.abs(spot.at.y - r.cy) <= r.d / 2 - BODY, "inside the room's depth")
		eq(spot.at.z, r.z + BASE, "on the floor")
		local door = math.sqrt((spot.at.x - route.gate.at.x) ^ 2 + (spot.at.y - route.gate.at.y) ^ 2)
		check(door >= route.gate.width, "a door's width clear of the door")
		for j = i + 1, #route.spots do
			local other = route.spots[j].at
			local gap = math.sqrt((spot.at.x - other.x) ^ 2 + (spot.at.y - other.y) ^ 2)
			check(gap >= SPACING - 1e-6, "spots spaced")
		end
		local flagNames: { string } = BELOW.Strings
		for _, row in BELOW.Parts do
			local flags = flagNames[row[P.flags]]
			local solid = flags == nil or string.find(flags, ROWS.Flag.Decor, 1, true) == nil
			local bottom, top = row[P.cz] - row[P.sz] / 2, row[P.cz] + row[P.sz] / 2
			if solid and top > r.z + STEP and bottom < r.z + HEIGHT then
				local c, n = math.abs(math.cos(math.rad(row[P.yaw]))), math.abs(math.sin(math.rad(row[P.yaw])))
				local hx = (row[P.sx] * c + row[P.sy] * n) / 2
				local hy = (row[P.sx] * n + row[P.sy] * c) / 2
				local inside = math.abs(spot.at.x - row[P.cx]) < hx and math.abs(spot.at.y - row[P.cy]) < hy
				check(not inside, "a part stands on spot " .. i)
			end
		end
	end
end)

test("a missing place is named, and gives no route", function()
	local copy: any = table.clone(BELOW)
	copy.Stairs = {}
	local route, why = DjSwapRoute.fromPlan(copy, ROWS, OPTS)
	eq(route, nil, "no route")
	eq(why, DjSwapRoute.Reason.NoStair, "the stair")
	copy = table.clone(BELOW)
	copy.Gates = {}
	route, why = DjSwapRoute.fromPlan(copy, ROWS, OPTS)
	eq(route, nil, "no route")
	eq(why, DjSwapRoute.Reason.NoGate, "the gate")
end)

test("no room for the spots gives no route", function()
	local o = table.clone(OPTS)
	o.spots = 1000
	local route, why = DjSwapRoute.fromPlan(BELOW, ROWS, o)
	eq(route, nil, "no route")
	eq(why, DjSwapRoute.Reason.NoSpots, "the spots")
end)

test("a path up ends on the stand and down is its reverse, with the door's legs on the door", function()
	local route = make()
	local sets, centre = rings()
	for _, counters in sets do
		for _, c in counters do
			local up, down =
				DjSwapRoute.paths(route, counters, centre, c.Station, 1, { Lane = LANE, Step = STEP_ROUND })
			assert(up ~= nil and down ~= nil, "paths")
			local n = #up.points
			eq(n, #down.points, "as many points")
			eq(up.points[1], route.spots[1].at, "from the spot")
			eq(up.points[3], route.gate.at, "through the gate")
			eq(up.points[n].x, c.Stand.x, "onto the Stand's x")
			eq(up.points[n].y, c.Stand.y, "onto the Stand's y")
			eq(up.points[n].z, c.Stand.z, "onto the Stand's z")
			eq(up.ready, n - 1, "ready before the Stand")
			eq(up.points[up.releaseAfter], route.body[1], "let go past the door")
			for i = 1, n do
				eq(down.points[i], up.points[n - i + 1], "reversed")
			end
			eq(down.points[n - 2], route.gate.at, "down through the gate")
			check(DjSwapRoute.length(up, up.ready) > 0, "a length")
		end
	end
end)

-- how far over the feet a part counts: a riser and a half, so a flight's own treads under and just ahead of the feet don't
local OVER_FEET, RISER = 1.5, 1

type Solid = {
	cx: number,
	cy: number,
	c: number,
	n: number,
	hx: number,
	hy: number,
	z0: number,
	z1: number,
	name: string,
}

-- the solid parts of a section's rows, but the given model's (a door leaf that swings away)
local function solidsOf(section: any, skipModel: number?): { Solid }
	local out: { Solid } = {}
	local names: { string } = section[ROWS.Key.Strings]
	local P = ROWS.Columns.Parts
	for _, row in section[ROWS.Key.Parts] do
		local flags = names[row[P.flags]]
		if (flags == nil or string.find(flags, ROWS.Flag.Decor, 1, true) == nil) and row[P.model] ~= skipModel then
			local model = section[ROWS.Key.Models][row[P.model]]
			table.insert(out, {
				cx = row[P.cx],
				cy = row[P.cy],
				c = math.cos(math.rad(row[P.yaw])),
				n = math.sin(math.rad(row[P.yaw])),
				hx = row[P.sx] / 2,
				hy = row[P.sy] / 2,
				z0 = row[P.cz] - row[P.sz] / 2 + BASE,
				z1 = row[P.cz] + row[P.sz] / 2 + BASE,
				name = tostring(names[model[ROWS.Columns.Models.name]]),
			})
		end
	end
	return out
end

-- the green room's door's gate row
local function gateRow(route: DjSwapRoute.Route): any
	local G = ROWS.Columns.Gates
	for _, row in BELOW[ROWS.Key.Gates] do
		if row[G.cx] == route.gate.at.x and row[G.cy] == route.gate.at.y and row[G.hz] + BASE == route.gate.at.z then
			return row
		end
	end
	error("no gate row")
end

-- the door's leaf, swung open
local function openLeaf(route: DjSwapRoute.Route): Solid
	local row = gateRow(route)
	local G = ROWS.Columns.Gates
	local hinge, at = route.gate.hinge, route.gate.at
	local yaw = math.atan2(at.y - hinge.y, at.x - hinge.x) + math.rad(row[G.openYaw])
	local half = route.gate.width / 2
	return {
		cx = hinge.x + half * math.cos(yaw),
		cy = hinge.y + half * math.sin(yaw),
		c = math.cos(yaw),
		n = math.sin(yaw),
		hx = half,
		hy = 0.2,
		z0 = at.z,
		z1 = at.z + HEIGHT,
		name = "the open leaf",
	}
end

-- what a body at feet (x, y, z) runs into among solids, or nil
local function clipAt(solids: { Solid }, x: number, y: number, z: number): Solid?
	for _, s in solids do
		if s.z1 > z + OVER_FEET and s.z0 < z + HEIGHT then
			local dx, dy = x - s.cx, y - s.cy
			if math.abs(dx * s.c + dy * s.n) < s.hx + BODY and math.abs(-dx * s.n + dy * s.c) < s.hy + BODY then
				return s
			end
		end
	end
	return nil
end

-- checks every leg of the points against solids, a sample every half stud; forward is enough as a body sweeps the same line
-- both ways
local function checkClear(points: { DjRotation.Point }, solids: { Solid })
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local gap = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
		local x0, x1 = math.min(a.x, b.x) - 10, math.max(a.x, b.x) + 10
		local y0, y1 = math.min(a.y, b.y) - 10, math.max(a.y, b.y) + 10
		local near: { Solid } = {}
		for _, s in solids do
			local reach = math.max(s.hx, s.hy) * 1.5
			if s.cx + reach > x0 and s.cx - reach < x1 and s.cy + reach > y0 and s.cy - reach < y1 then
				table.insert(near, s)
			end
		end
		local samples = math.max(1, math.ceil(gap * 2))
		for k = 0, samples do
			local t = k / samples
			local x, y, z = a.x + t * (b.x - a.x), a.y + t * (b.y - a.y), a.z + t * (b.z - a.z)
			local hit = clipAt(near, x, y, z)
			if hit ~= nil then
				error(
					string.format(
						"leg %d to %.1f, %.1f, %.1f runs into %s at %.1f, %.1f, %.1f",
						i,
						b.x,
						b.y,
						b.z,
						hit.name,
						x,
						y,
						z
					)
				)
			end
		end
	end
end

test("no leg of any way runs through a solid part, at a body's half-width", function()
	local route = make()
	local sets, centre = rings()
	local solids = solidsOf(BELOW, gateRow(route)[ROWS.Columns.Gates.model])
	for _, s in solidsOf(SeoulPlan.Production) do
		table.insert(solids, s)
	end
	table.insert(solids, openLeaf(route))
	local straight = pcall(checkClear, { route.body[3], route.body[7] }, solids)
	eq(straight, false, "the straight line round the spiral would run through its block, so the check finds solids")
	for _, counters in sets do
		for spot = 1, SPOTS do
			local up = DjSwapRoute.paths(
				route,
				counters,
				centre,
				counters[1].Station,
				spot,
				{ Lane = LANE, Step = STEP_ROUND }
			)
			assert(up ~= nil, "a path")
			checkClear(up.points, solids)
		end
		for _, c in counters do
			local up = DjSwapRoute.paths(route, counters, centre, c.Station, 1, { Lane = LANE, Step = STEP_ROUND })
			assert(up ~= nil, "a path")
			checkClear(up.points, solids)
		end
	end
end)

test("on every flight the feet stay within half a riser of the treads and of the plan's line", function()
	local route = make()
	local stair: any = nil
	for _, s in BELOW.Stairs do
		if s.name == DjSwapRoute.PLAN.Stair then
			stair = s
		end
	end
	-- the feet's height over the plan point (x, y), from the body's legs
	local function feetAt(x: number, y: number, z0: number, z1: number): number?
		for i = 2, #route.body do
			local a, b = route.body[i - 1], route.body[i]
			local gap = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
			if gap > 0 then
				local t = ((x - a.x) * (b.x - a.x) + (y - a.y) * (b.y - a.y)) / (gap * gap)
				local px, py = a.x + t * (b.x - a.x), a.y + t * (b.y - a.y)
				local z = a.z + t * (b.z - a.z)
				if
					t >= 0
					and t <= 1
					and math.abs(px - x) < 1e-6
					and math.abs(py - y) < 1e-6
					and z >= z0 - 1
					and z <= z1 + 1
				then
					return z
				end
			end
		end
		return nil
	end
	for f, flight in stair.flights do
		local run = math.sqrt((flight.a[1] - flight.b[1]) ^ 2 + (flight.a[2] - flight.b[2]) ^ 2)
		if run > 0 then
			local z0, z1 = flight.z0 + BASE, flight.z1 + BASE
			local treads = flight.risers - 1
			for k = 0, 60 do
				local t = k / 60
				local x, y =
					flight.a[1] + t * (flight.b[1] - flight.a[1]), flight.a[2] + t * (flight.b[2] - flight.a[2])
				local feet = feetAt(x, y, z0, z1)
				assert(feet ~= nil, "the way runs on flight " .. f)
				local rise = (z1 - z0) / flight.risers
				check(math.abs(feet - (z0 + t * (z1 - z0))) <= rise / 2 + 1e-3, "off the plan's line on flight " .. f)
				local tread = math.min(math.floor(t * treads) + 1, treads)
				check(
					math.abs(feet - (z0 + tread * rise)) <= rise / 2 + 1e-3,
					"off the tread on flight " .. f .. " at " .. k
				)
			end
		end
	end
	eq(RISER, 1, "the riser the band allows")
end)

test("the door's points: straight through it, held from inside or outside, let go on the other side", function()
	local route = make()
	local sets, centre = rings()
	local counters = sets[1]
	local up, down =
		DjSwapRoute.paths(route, counters, centre, counters[1].Station, 1, { Lane = LANE, Step = STEP_ROUND })
	assert(up ~= nil and down ~= nil, "paths")
	eq(up.points[2], route.inside, "from inside the room")
	eq(up.points[3], route.gate.at, "through the gate")
	eq(up.points[4], route.body[1], "to outside")
	eq(route.inside.x, route.gate.at.x, "straight in")
	eq(up.points[up.holdBefore], route.inside, "open by the point inside")
	eq(up.points[up.releaseAfter], route.body[1], "let go outside")
	eq(down.points[down.holdBefore], route.body[1], "open by the point outside")
	eq(down.points[down.releaseAfter], route.inside, "let go inside")
end)

test("the walk's length is the flat run", function()
	local path: DjSwapRoute.Path = {
		points = { { x = 0, y = 0, z = 0 }, { x = 3, y = 4, z = 100 }, { x = 3, y = 14, z = 0 } },
		holdBefore = 2,
		releaseAfter = 3,
		ready = 2,
	}
	eq(DjSwapRoute.length(path, 2), 5, "first leg")
	eq(DjSwapRoute.length(path, 3), 15, "both")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
