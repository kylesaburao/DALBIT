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
local SPOTS, SPACING, INSET, REACH, STEP, HEIGHT, BASE = 3, 4, 2, 1.5, 0.5, 5, SeoulPlan.Root.z
local OPTS = {
	base = BASE,
	spots = SPOTS,
	spacing = SPACING,
	inset = INSET,
	reach = REACH,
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

local function ring(): ({ DjRotation.Counter }, DjRotation.Point)
	local out: { DjRotation.Counter } = {}
	for _, c in SeoulPlan.Production.Spots.Counters do
		local s: any = c.Stand
		table.insert(out, { Station = tostring(c.Station), Stand = { x = s[1], y = s[2], z = s[3] + BASE } })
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
		check(math.abs(spot.at.x - r.cx) <= r.w / 2 - INSET, "inside the room's width")
		check(math.abs(spot.at.y - r.cy) <= r.d / 2 - INSET, "inside the room's depth")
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

test("a path up ends on the counter and down is its reverse, with the door's legs on the door", function()
	local route = make()
	local counters, centre = ring()
	for _, c in counters do
		local up, down = DjSwapRoute.paths(route, counters, centre, c.Station, 1, { Lane = -3.75, Step = 19 })
		assert(up ~= nil and down ~= nil, "paths")
		local n = #up.points
		eq(n, #down.points, "as many points")
		eq(up.points[1], route.spots[1].at, "from the spot")
		eq(up.points[2], route.gate.at, "through the gate")
		eq(up.points[n].x, c.Stand.x, "onto the Stand's x")
		eq(up.points[n].y, c.Stand.y, "onto the Stand's y")
		eq(up.points[n].z, c.Stand.z, "onto the Stand's z")
		eq(up.ready, n - 1, "ready before the Stand")
		eq(up.points[up.releaseAfter], route.body[1], "let go past the door")
		for i = 1, n do
			eq(down.points[i], up.points[n - i + 1], "reversed")
		end
		eq(down.points[down.holdBefore], route.gate.at, "held for the gate")
		eq(down.releaseAfter, n, "let go at the spot")
		check(DjSwapRoute.length(up, up.ready) > 0, "a length")
	end
end)

test("the pit end stands clear of the threshold, for a body stopping a reach short from either side", function()
	local route = make()
	local gallery: any = nil
	for _, c in BELOW.Corridors do
		if c.name == DjSwapRoute.PLAN.Corridor then
			gallery = c
		end
	end
	local pitEnd = route.body[2]
	eq(pitEnd.y, gallery.a[2], "on the gallery's axis")
	check(pitEnd.x - REACH - gallery.a[1] >= INSET - 1e-6, "a body a reach short of it has the agent's radius clear")
end)

test("no leg along the gallery is longer than the walk's Step, so a failed one costs little", function()
	local route = make()
	local counters, centre = ring()
	local LEG = 19
	local up, down = DjSwapRoute.paths(route, counters, centre, counters[1].Station, 1, { Lane = -3.75, Step = LEG })
	assert(up ~= nil and down ~= nil, "paths")
	eq(up.points[3], route.body[1], "outside the door first")
	local i = 3
	while up.points[i] ~= route.body[2] do
		local a, b = up.points[i], up.points[i + 1]
		check(math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) <= LEG + 1e-6, "leg " .. i .. " within the Step")
		eq(b.y, a.y, "on the gallery's axis")
		i += 1
	end
	check(i > 3, "the gallery's run is split")
	eq(up.releaseAfter, 3, "the door let go outside it")
	eq(down.points[down.holdBefore - 1], route.body[1], "held from the point outside it")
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
