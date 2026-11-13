--!strict
-- Offline tests for the Hanmadang stadium roof's polygons (brief 42 answer 129; the pure module
-- studio/sky/client/BowlRoof.luau). Run from the repo root:
--     luau studio/sky/tests/bowlroof.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plans and ground
-- height below are the tests' own (SeoulShowPlan's shape, not its numbers), so the expectations don't move when the
-- plan is regenerated; the last tests read the real SeoulShowPlan and expect only what holds for any roof: it loads, a
-- point under its polygons or on any of their edges reads inside, and a point past them is in none.
local BowlRoof = require("../client/BowlRoof")
local SeoulShowPlan = require("../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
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

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

type Pts = { { x: number, y: number } }

local K = BowlRoof.Keys
local GROUND = -500 -- the test plan's street height (Root.z)
local Z_MIN, Z_MAX = 0, 40

-- a plan whose roof is the given polygons (plan studs) over Z_MIN..Z_MAX
local function planWith(polygons: { Pts }): any
	return {
		Root = { x = 0, y = 0, z = GROUND },
		[K.Section] = { [K.Zone] = { Polygons = polygons, ZMin = Z_MIN, ZMax = Z_MAX } },
	}
end

-- a square from (x0, y0) to (x1, y1), counter-clockwise
local function square(x0: number, y0: number, x1: number, y1: number): Pts
	return { { x = x0, y = y0 }, { x = x1, y = y0 }, { x = x1, y = y1 }, { x = x0, y = y1 } }
end

local function zoneOf(plan: any): BowlRoof.Zone
	local zone, why = BowlRoof.fromPlan(plan)
	truthy(zone ~= nil, "zone read: " .. tostring(why))
	return zone :: BowlRoof.Zone
end

-- whether plan point (px, py) is inside any of the zone's polygons
local function inAny(zone: BowlRoof.Zone, px: number, py: number): boolean
	for _, pts in zone.polygons do
		if BowlRoof.inside(pts, px, py) then
			return true
		end
	end
	return false
end

local ON_EDGE = 1e-9 -- plan studs: a point interpolated along an edge is off it by float error, far under this

-- the distance from (px, py) to the segment a to b
local function toSegment(a: { x: number, y: number }, b: { x: number, y: number }, px: number, py: number): number
	local ex, ey = b.x - a.x, b.y - a.y
	local t = math.clamp(((px - a.x) * ex + (py - a.y) * ey) / (ex * ex + ey * ey), 0, 1)
	local dx, dy = px - (a.x + t * ex), py - (a.y + t * ey)
	return math.sqrt(dx * dx + dy * dy)
end

-- whether plan point (px, py) is inside one of the zone's polygons or on an edge of one, to float error
local function onOrIn(zone: BowlRoof.Zone, px: number, py: number): boolean
	if inAny(zone, px, py) then
		return true
	end
	for _, pts in zone.polygons do
		for i, a in pts do
			if toSegment(a, pts[i % #pts + 1], px, py) <= ON_EDGE then
				return true
			end
		end
	end
	return false
end

test("inside reads a polygon in either winding, its edge inside", function()
	local ccw = square(0, 0, 10, 10)
	local cw = { ccw[4], ccw[3], ccw[2], ccw[1] }
	for _, pts in { ccw, cw } do
		truthy(BowlRoof.inside(pts, 5, 5), "the middle")
		truthy(BowlRoof.inside(pts, 10, 5), "the edge")
		truthy(BowlRoof.inside(pts, 0, 0), "a corner")
		truthy(not BowlRoof.inside(pts, 10.5, 5), "past the edge")
		truthy(not BowlRoof.inside(pts, 5, -1), "below")
	end
end)

test("toPlan: world X is plan x, world Z is -plan y, world Y is ground + plan z", function()
	local px, py, pz = BowlRoof.toPlan(GROUND, 3, GROUND + 7, -10)
	near(px, 3, "x")
	near(py, 10, "y")
	near(pz, 7, "z")
end)

test("fromPlan: the zone's polygons run counter-clockwise, with its z range and ground", function()
	local cw = zoneOf(planWith({ { { x = 0, y = 0 }, { x = 0, y = 100 }, { x = 100, y = 100 }, { x = 100, y = 0 } } }))
	truthy(#cw.polygons == 1, "one polygon")
	local pts = cw.polygons[1]
	local twice = 0
	for i, a in pts do
		local b = pts[i % #pts + 1]
		twice += a.x * b.y - b.x * a.y
	end
	truthy(twice > 0, "counter-clockwise")
	near(cw.zMin, Z_MIN, "zMin")
	near(cw.zMax, Z_MAX, "zMax")
	near(cw.ground, GROUND, "ground")
end)

test("polygons sharing an edge: every point of the seam is inside one", function()
	local pair = zoneOf(planWith({ square(0, 0, 100, 100), square(100, 0, 200, 100) }))
	truthy(inAny(pair, 100, 50), "on the seam")
	truthy(inAny(pair, 100, 0), "the seam's end")
	truthy(not inAny(pair, 150, 101), "past both")
end)

test("fromPlan: absent plan, Roof or DryZone is no zone and no reason", function()
	local cases: { any } = {
		nil,
		{ Root = { z = GROUND } },
		{ Root = { z = GROUND }, [K.Section] = {} },
	}
	for i = 1, 3 do
		local zone, why = BowlRoof.fromPlan(cases[i])
		truthy(zone == nil, "case " .. i .. " has no zone")
		truthy(why == nil, "case " .. i .. " has no reason: " .. tostring(why))
	end
end)

test("fromPlan: a malformed zone is no zone, with a reason", function()
	local bad: { any } = {
		planWith({ { { x = 0, y = 0 }, { x = 1, y = 0 } } }), -- two points
		planWith({ { { x = 0, y = 0 }, { x = 1, y = 0 }, { x = 2, y = 0 } } }), -- no area
		planWith({ { { x = 0, y = 0 }, { x = 0, y = 0 }, { x = 1, y = 1 } } }), -- a repeated point
		planWith({ -- concave
			{ { x = 0, y = 0 }, { x = 10, y = 0 }, { x = 5, y = 2 }, { x = 10, y = 10 }, { x = 0, y = 10 } },
		}),
		planWith({}), -- no polygons
		{
			Root = { z = GROUND },
			[K.Section] = { [K.Zone] = { Polygons = { square(0, 0, 1, 1) }, ZMin = 5, ZMax = 5 } },
		},
		{ [K.Section] = { [K.Zone] = { Polygons = { square(0, 0, 1, 1) }, ZMin = 0, ZMax = 5 } } }, -- no Root.z
		{ Root = { z = GROUND }, [K.Section] = { [K.Zone] = true } },
	}
	for i, plan in bad do
		local zone, why = BowlRoof.fromPlan(plan)
		truthy(zone == nil, "case " .. i .. " has no zone")
		truthy(type(why) == "string", "case " .. i .. " has a reason")
	end
end)

-- a square from (0, 0) to (100, 100) whose top edge is dented by the given depth at x = 50, the dent reached by a short
-- edge from (50, 100), so that edge points well off the top edge's line, as the rounded roof's short edges do
local function dentedSquare(depth: number): Pts
	return {
		{ x = 0, y = 0 },
		{ x = 100, y = 0 },
		{ x = 100, y = 100 },
		{ x = 50, y = 100 },
		{ x = 49.996, y = 100 - depth },
		{ x = 0, y = 100 },
	}
end

test("fromPlan: a dent at the tolerance is accepted, one clearly past it refused", function()
	local dented = {
		{ x = 0, y = 0 },
		{ x = 50, y = BowlRoof.DentTolerance },
		{ x = 100, y = 0 },
		{ x = 100, y = 100 },
		{ x = 0, y = 100 },
	}
	truthy(BowlRoof.fromPlan(planWith({ dented })) ~= nil, "a dent of exactly the tolerance")
	local past = table.clone(dented)
	past[2] = { x = 50, y = 2 * BowlRoof.DentTolerance }
	local zone, why = BowlRoof.fromPlan(planWith({ past }))
	truthy(zone == nil and type(why) == "string", "a dent of twice the tolerance")
end)

test("fromPlan: non-convex shapes of only small dents or only left turns are refused", function()
	-- a shallow hollow along the top edge in steps too small for any corner to dent past the tolerance
	local hollow = { { x = 0, y = 0 }, { x = 100, y = 0 }, { x = 100, y = 100 } }
	local steps = 1000
	for k = 1, steps - 1 do
		local x = 100 * (1 - k / steps)
		table.insert(hollow, { x = x, y = 100 - x * (100 - x) / 2500 })
	end
	table.insert(hollow, { x = 0, y = 100 })
	local crossed = { { x = 0, y = 0 }, { x = 10, y = 10 }, { x = 10, y = 0 }, { x = 0, y = 12 } } -- a bowtie
	local star: Pts = {} -- a pentagram, every turn the same way
	for k = 0, 4 do
		local angle = k * 4 * math.pi / 5
		table.insert(star, { x = 10 * math.cos(angle), y = 10 * math.sin(angle) })
	end
	local shapes: { [string]: Pts } = { hollow = hollow, crossed = crossed, star = star }
	for name, pts in shapes do
		local zone, why = BowlRoof.fromPlan(planWith({ pts }))
		truthy(zone == nil and type(why) == "string", name)
	end
end)

test("a dented polygon: inside reads it as it is, far from the dent too", function()
	local pts = dentedSquare(0.0009)
	zoneOf(planWith({ pts }))
	-- (1, 99) is on the wrong side of the dent's short edge's line, though well inside the polygon
	truthy(BowlRoof.inside(pts, 1, 99), "inside, past the short edge's line")
	truthy(BowlRoof.inside(pts, 50, 99.999), "inside, just under the dent")
	truthy(not BowlRoof.inside(pts, 49.996, 99.9995), "in the notch of the dent itself")
	truthy(not BowlRoof.inside(pts, 50, 100.5), "past the top edge")
end)

test("dented polygons sharing an edge: every point of the seam reads inside", function()
	local left = { { x = 0, y = 0 }, { x = 49.9995, y = 0.0005 }, { x = 50.0004, y = 33.3333 } }
	table.insert(left, { x = 49.9992, y = 33.3336 }) -- a dent on the seam's own side, from the rounding
	table.insert(left, { x = 0, y = 100 })
	local seamA, seamB = left[3], left[5]
	local right = { seamA, { x = 100, y = 40 }, seamB }
	local zone = zoneOf(planWith({ left, right }))
	for k = 0, 64 do
		local t = k / 64
		local x, y = seamA.x + t * (seamB.x - seamA.x), seamA.y + t * (seamB.y - seamA.y)
		truthy(onOrIn(zone, x, y), "along the seam at " .. t)
	end
end)

-- the real plan's roof and its polygons as the plan holds them
local realRoof = SeoulShowPlan.Roof.DryZone

local function realZone(): BowlRoof.Zone
	local zone, why = BowlRoof.fromPlan(SeoulShowPlan)
	truthy(zone ~= nil, "the real plan's zone: " .. tostring(why))
	truthy(why == nil, "the real plan has no reason: " .. tostring(why))
	return zone :: BowlRoof.Zone
end

test("the real plan: fromPlan reads its zone", function()
	truthy(#realZone().polygons == #realRoof.Polygons, "every polygon")
end)

test("the real plan: inside under every polygon, right up to each corner", function()
	local zone = realZone()
	for i, pts in realRoof.Polygons do
		local cx, cy = 0, 0
		for _, p in pts do
			cx += p.x / #pts
			cy += p.y / #pts
		end
		for j, p in pts do
			for _, t in { 0, 0.5, 0.9, 0.999 } do
				local x, y = p.x + t * (cx - p.x), p.y + t * (cy - p.y)
				truthy(BowlRoof.inside(pts, x, y), `polygon {i} corner {j} at {t}: inside`)
				truthy(inAny(zone, x, y), `polygon {i} corner {j} at {t}: in the zone`)
			end
		end
	end
end)

test("the real plan: inside along every edge, no leak in a seam", function()
	local zone = realZone()
	for i, pts in realRoof.Polygons do
		for j, a in pts do
			local b = pts[j % #pts + 1]
			for k = 0, 8 do
				local t = k / 8
				truthy(onOrIn(zone, a.x + t * (b.x - a.x), a.y + t * (b.y - a.y)), `polygon {i} edge {j} at {t}`)
			end
		end
	end
end)

test("the real plan: past the polygons is in none", function()
	local zone = realZone()
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	for _, pts in realRoof.Polygons do
		for _, p in pts do
			x0, x1, y0, y1 = math.min(x0, p.x), math.max(x1, p.x), math.min(y0, p.y), math.max(y1, p.y)
		end
	end
	for _, corner in { { x0, y0 }, { x0, y1 }, { x1, y0 }, { x1, y1 } } do
		local dx, dy = corner[1] - (x0 + x1) / 2, corner[2] - (y0 + y1) / 2
		truthy(not inAny(zone, corner[1] + dx, corner[2] + dy), "past the bounding box")
	end
	-- the polygons are a fan from one point; each outer corner pushed straight out of it leaves every polygon
	local hub = realRoof.Polygons[1][1]
	for i, pts in realRoof.Polygons do
		truthy(pts[1].x == hub.x and pts[1].y == hub.y, `polygon {i} starts at the fan's hub`)
		local p = pts[2]
		local dx, dy = p.x - hub.x, p.y - hub.y
		local scale = 1 + 1 / math.sqrt(dx * dx + dy * dy)
		truthy(not inAny(zone, hub.x + scale * dx, hub.y + scale * dy), `past polygon {i}'s outer corner`)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, ", "))
end
