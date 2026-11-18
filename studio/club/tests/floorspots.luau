--!strict
-- Offline tests of the stadium's crowd spots (FloorSpots.spread, brief 59 item 1) on the real SeoulPlan and Kit's values.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/floorspots.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau in as `...`; KitShim (beside this test) loads Kit behind
-- those stubs. It checks: the rule is keyed and repeats; every spot keeps between the floor's InnerR plus the inset and
-- Spread's Outer and off the plan's solid
-- rows; the dancers fill from the stage out (the user: "Fill from the stage out"): the list's first are the innermost,
-- the crowd is denser at the stage than at the back, and a full crowd reaches Outer; the dancers stand clear for a
-- walker (brief 46 item 70: "walkers get through"); each has spots to drift to; pairs can form at every level; and the
-- ring and ECLIPSE's list stay as they are.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local SeoulPlan = require("../../context/SeoulPlan")
local SeoulNames = require("../../context/SeoulNames")
local KeyedRandom = require("../client/Show/KeyedRandom")
local FloorSpots = require("../FloorSpots")
local VenueCrowd = require("../VenueCrowd")
local VenueFloor = require("../VenueFloor")
local VenueGeometry = require("../VenueGeometry")
local VenueRun = require("../VenueRun")

type Point = FloorSpots.Point

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local CL = Kit.ClubLife
local VENUE = Kit.ShowVenues.hanmadang
local CROWD = VENUE.Crowd
local SPREAD = CROWD.Spread
local COUNTS = CROWD.Counts
local LEVELS = { COUNTS.Low, COUNTS.Night, COUNTS.Full }
local INSET = CL.SpotInset
-- the studs a 4-wide walker and a standing body need between two dancers' centres
local WALKER_ROOM = 2 * CL.AgentRadius + CL.StandRoom
-- a part this far over the floor is one a body walks over (the floor's own bands)
local WALKED_OVER = 0.6

local function geometry(): VenueRun.Geometry
	local GEO = VENUE.Geometry
	local raw, why = VenueGeometry.fromPlan(VenueRun.find(SeoulPlan, GEO.Path), VenueRun.find(SeoulPlan, GEO.Gates))
	assert(raw ~= nil, why)
	local base = VenueRun.find(SeoulPlan, GEO.Base)
	local geo, whyGeo = VenueRun.geometry(raw, base :: number)
	assert(geo ~= nil, whyGeo)
	return geo
end

local GEOMETRY = geometry()
local FLOOR = GEOMETRY.Floor
local CENTRE = FLOOR.Centre
-- the spots' inner edge: the floor's InnerR (the podium's edge) plus the inset
local INNER = FLOOR.InnerR + INSET

local function spreadFor(key: string): { Point }
	return FloorSpots.spread(FLOOR, {
		values = SPREAD,
		count = COUNTS.Full,
		inset = INSET,
		key = key,
		unit = KeyedRandom.unit,
	})
end

local SPOTS = spreadFor(VENUE.Id)

local function gap(a: Point, b: Point): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

local function radius(p: Point): number
	return gap(p, CENTRE)
end

-- whether dancer b stands as dancer a's partner
local function partners(a: number, b: number): boolean
	local lo, hi = math.min(a, b), math.max(a, b)
	return hi == lo + 1 and hi % SPREAD.PairEvery == 0
end

test("the spots are the real data path's and repeat for a key", function()
	local warnings = 0
	local data = VenueRun.crowd({
		id = VENUE.Id,
		crowd = CROWD,
		geometry = GEOMETRY,
		spacing = CL.SpotSpacing,
		inset = INSET,
		keyed = KeyedRandom,
		warn = function()
			warnings += 1
		end,
	})
	assert(data ~= nil, "the crowd's data")
	eq(warnings, 0, "warnings")
	eq(#data.spots, #SPOTS, "the data path's spots")
	for i, p in SPOTS do
		check(p.x == data.spots[i].x and p.y == data.spots[i].y, "spot " .. i .. " differs from the data path's")
	end
	local other = spreadFor(VENUE.Id .. "x")
	check(other[1].x ~= SPOTS[1].x, "another key draws other spots")
end)

test("the list holds every dancer's spot, then its pod", function()
	check(#SPOTS > COUNTS.Full, "pods after the dancers: " .. #SPOTS)
	check(#SPOTS <= COUNTS.Full * (1 + SPREAD.Pod), "at most a pod each: " .. #SPOTS)
	for _, p in SPOTS do
		eq(p.z, FLOOR.Z, "on the floor")
	end
end)

test("every spot keeps to the radii and outside every box grown by the inset", function()
	for i, p in SPOTS do
		local r = radius(p)
		check(r >= INNER and r <= SPREAD.Outer, "spot " .. i .. " at r " .. r)
		check(r >= FLOOR.InnerR + INSET and r <= FLOOR.OuterR - INSET, "spot " .. i .. " off the floor at r " .. r)
		for _, b in FLOOR.Exclusions do
			local inside = p.x >= b.min.x - INSET
				and p.x <= b.max.x + INSET
				and p.y >= b.min.y - INSET
				and p.y <= b.max.y + INSET
			check(not inside, "spot " .. i .. " in an exclusion")
		end
	end
end)

test("every spot stands clear of the plan's solid rows by the path agent and a margin", function()
	local R = SeoulNames.Rows
	local P = R.Columns.Parts
	local base = SeoulPlan.Root.z
	local least = math.huge
	local sections: { any } = { SeoulPlan.Stadium, SeoulPlan.Production }
	for _, section in sections do
		local names = section[R.Key.Strings]
		for _, row in section[R.Key.Parts] do
			local flags = names[row[P.flags]]
			if flags == nil or string.find(flags, R.Flag.Decor, 1, true) == nil then
				-- SeoulRows' frame: yaw, then pitch about local X's top, then roll; X is sx, up is sz and Z is sy
				local p, q = math.rad(row[P.pitch]), math.rad(row[P.roll])
				local c, s = math.abs(math.cos(p)), math.abs(math.sin(p))
				local cq, sq = math.abs(math.cos(q)), math.abs(math.sin(q))
				local hz = (s * row[P.sx] + c * cq * row[P.sz] + c * sq * row[P.sy]) / 2
				local hx = (c * row[P.sx] + s * row[P.sz]) / 2
				local hy = (sq * c * row[P.sz] + cq * row[P.sy]) / 2
				local z = row[P.cz] + base - FLOOR.Z
				if z + hz > WALKED_OVER and z - hz < CL.AgentHeight then
					local yaw = math.rad(row[P.yaw])
					local cy, sy = math.cos(yaw), math.sin(yaw)
					for _, spot in SPOTS do
						local dx, dy = spot.x - row[P.cx], spot.y - row[P.cy]
						local u = math.max(math.abs(dx * cy + dy * sy) - hx, 0)
						local v = math.max(math.abs(-dx * sy + dy * cy) - hy, 0)
						least = math.min(least, math.sqrt(u * u + v * v))
					end
				end
			end
		end
	end
	check(least >= CL.AgentRadius + CL.VoxelSize - 1, "a spot is " .. least .. " from a solid")
end)

-- catches arrivals spread over the whole floor: they take the list's first free spot, so a part-full crowd stands
-- round the stage only when the list runs from the stage out (a pair's partner may stand up to PairGap further)
test("the dancers run from the stage out, so every level's crowd is the innermost", function()
	for i = 1, COUNTS.Full do
		for j = i + 1, COUNTS.Full do
			local ri, rj = radius(SPOTS[i]), radius(SPOTS[j])
			check(
				ri <= rj + SPREAD.PairGap,
				"dancer " .. i .. " at r " .. ri .. " stands past dancer " .. j .. " at r " .. rj
			)
		end
	end
end)

-- catches a crowd as thin at the stage as at the back: the user's "packed tight there and looser further out"
test("the full crowd is denser at the stage than at the back", function()
	local mid = (INNER + SPREAD.Outer) / 2
	local front, back = 0, 0
	for i = 1, COUNTS.Full do
		if radius(SPOTS[i]) < mid then
			front += 1
		else
			back += 1
		end
	end
	local frontArea = mid * mid - INNER * INNER
	local backArea = SPREAD.Outer * SPREAD.Outer - mid * mid
	check(front / frontArea > back / backArea, front .. " at the front, " .. back .. " at the back")
end)

-- catches a full crowd that stops short of the back of the floor: its outermost dancer stands within Far (the spacing
-- at Outer) of Outer
test("the full crowd reaches Outer", function()
	local most = 0
	for i = 1, COUNTS.Full do
		most = math.max(most, radius(SPOTS[i]))
	end
	check(most >= SPREAD.Outer - SPREAD.Far, "the outermost dancer at r " .. most)
end)

test("a walker has room between any two dancers but a pair", function()
	for i = 1, COUNTS.Full do
		for j = i + 1, COUNTS.Full do
			if not partners(i, j) then
				local d = gap(SPOTS[i], SPOTS[j])
				check(d >= WALKER_ROOM, "dancers " .. i .. " and " .. j .. " stand " .. d .. " apart")
			end
		end
	end
end)

test("every dancer has spots to drift to, at every level's span", function()
	local reach = CL.DriftReach
	eq(SPREAD.Reach, reach, "a drift's own reach")
	for i = 1, COUNTS.Full do
		local n = 0
		for j, q in SPOTS do
			local d = gap(SPOTS[i], q)
			if j ~= i and d >= reach[1] and d <= reach[2] then
				n += 1
			end
		end
		check(n >= 1, "dancer " .. i .. " has no spot to drift to")
	end
	for _, count in LEVELS do
		eq(VenueFloor.span(count, CROWD.DriftRoom, #SPOTS), #SPOTS, count .. " dancers' span")
	end
end)

test("no two spots stand under a drift's reach, and a pod's drift never starts a walk back", function()
	local least = math.huge
	for i = 1, #SPOTS do
		for j = i + 1, #SPOTS do
			least = math.min(least, gap(SPOTS[i], SPOTS[j]))
		end
	end
	check(least >= CL.DriftReach[1] - 1e-6, "two spots stand " .. least .. " apart")
	check(SPREAD.PodR[2] < CL.WalkBackReach, "a pod's drift starts a walk back")
end)

test("pairs can form at every level", function()
	eq(SPREAD.PairGap, CL.PairGap, "a pair's own gap")
	for _, count in LEVELS do
		local couples = 0
		for i = 1, count do
			for j = i + 1, count do
				local d = gap(SPOTS[i], SPOTS[j])
				if d >= CL.PairRange[1] and d <= CL.PairRange[2] then
					couples += 1
				end
			end
		end
		check(couples >= math.floor(count / SPREAD.PairEvery), count .. " dancers: " .. couples .. " couples")
	end
end)

test("a floor with no room gives no spots", function()
	local shut = table.clone(SPREAD)
	shut.Outer = INNER - 1
	local opts = { values = shut, count = COUNTS.Full, inset = INSET, key = VENUE.Id, unit = KeyedRandom.unit }
	eq(#FloorSpots.spread(FLOOR, opts), 0, "an empty range")
	local boxed = table.clone(FLOOR)
	local all = { x = CENTRE.x, y = CENTRE.y, z = 0 }
	local whole = FLOOR.OuterR
	boxed.Exclusions = {
		{
			min = { x = all.x - whole, y = all.y - whole, z = 0 },
			max = { x = all.x + whole, y = all.y + whole, z = 0 },
		},
	}
	opts.values = SPREAD
	eq(#FloorSpots.spread(boxed, opts), 0, "a floor all excluded")
end)

test("the ring and ECLIPSE's list are unchanged by the rule", function()
	eq(Kit.ShowVenues.eclipse.Crowd.Spread, nil, "ECLIPSE's entry names no spread")
	local warned = 0
	local function warn()
		warned += 1
	end
	local list = { { x = 1, y = 2, z = 3 } }
	eq(VenueCrowd.spots({ spots = list, spacing = 4, inset = 2 }, warn), list, "an explicit list")
	local ring = VenueCrowd.spots({ floor = FLOOR, spacing = CL.SpotSpacing, inset = INSET }, warn)
	local direct = FloorSpots.ring(FLOOR, CL.SpotSpacing, INSET)
	eq(#ring, #direct, "the ring's spots")
	for i, p in direct do
		eq(ring[i].x, p.x, "ring spot x")
		eq(ring[i].y, p.y, "ring spot y")
	end
	eq(warned, 0, "warnings")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(table.concat(failed, "; "))
end
