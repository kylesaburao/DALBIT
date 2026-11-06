--!strict
-- Offline tests for the Seoul roof's dry zone (brief 42 answer 129: the pure module studio/sky/client/DryZone.luau).
-- Run from the repo root:
--     luau studio/sky/tests/dryzone.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plans, ground
-- height and fade below are the tests' own (SeoulShowPlan's shape, not its numbers), so the expectations don't move
-- when the plan or WeatherConfig is tuned; the last tests read the real SeoulShowPlan and expect only what holds for
-- any roof: it loads, it is dry under its polygons and it rains past them.
local DryZone = require("../client/DryZone")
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

local K = DryZone.Keys

test("inside reads a polygon in either winding, its edge inside", function()
	local ccw = { { x = 0, y = 0 }, { x = 10, y = 0 }, { x = 10, y = 10 }, { x = 0, y = 10 } }
	local cw = { ccw[4], ccw[3], ccw[2], ccw[1] }
	for _, pts in { ccw, cw } do
		assert(DryZone.inside(pts, 5, 5), "the middle")
		assert(DryZone.inside(pts, 10, 5), "the edge")
		assert(not DryZone.inside(pts, 10.5, 5), "past the edge")
		assert(not DryZone.inside(pts, 5, -1), "below")
	end
end)
local GROUND = -500 -- the test plan's street height (Root.z)
local FADE = 10
local Z_MIN, Z_MAX = 0, 40

-- a plan whose dry zone is the given polygons (plan studs) over Z_MIN..Z_MAX
local function planWith(polygons: { { { x: number, y: number } } }): any
	return {
		Root = { x = 0, y = 0, z = GROUND },
		[K.Section] = { [K.Zone] = { Polygons = polygons, ZMin = Z_MIN, ZMax = Z_MAX } },
	}
end

-- a square from (x0, y0) to (x1, y1), counter-clockwise
local function square(x0: number, y0: number, x1: number, y1: number): { { x: number, y: number } }
	return { { x = x0, y = y0 }, { x = x1, y = y0 }, { x = x1, y = y1 }, { x = x0, y = y1 } }
end

local function zoneOf(plan: any): DryZone.Zone
	local zone, why = DryZone.fromPlan(plan)
	truthy(zone ~= nil, "zone read: " .. tostring(why))
	return zone :: DryZone.Zone
end

-- the share at plan (px, py, pz), through the world transform
local function at(zone: DryZone.Zone?, px: number, py: number, pz: number): number
	return DryZone.cover(zone, px, GROUND + pz, -py, FADE)
end

local one = zoneOf(planWith({ square(0, 0, 100, 100) }))

test("toPlan: world X is plan x, world Z is -plan y, world Y is ground + plan z", function()
	local px, py, pz = DryZone.toPlan(GROUND, 3, GROUND + 7, -10)
	near(px, 3, "x")
	near(py, 10, "y")
	near(pz, 7, "z")
end)

test("inside the polygon and its z range: dry", function()
	near(at(one, 50, 50, 10), 0, "centre")
	near(at(one, 1, 99, Z_MIN), 0, "near a corner at the bottom of the range")
end)

test("on the edge: dry", function()
	near(at(one, 100, 50, 10), 0, "edge")
	near(at(one, 0, 0, 10), 0, "corner")
end)

test("outside past the fade: full rain", function()
	near(at(one, 100 + FADE, 50, 10), 1, "at the band's end")
	near(at(one, 300, -300, 10), 1, "far")
end)

test("on the fade band: linear between dry and full", function()
	near(at(one, 100 + FADE / 2, 50, 10), 0.5, "half the band past an edge")
	near(at(one, 50, -FADE / 4, 10), 0.25, "a quarter of the band past the other side")
	local s = at(one, 100 + 3, 100 + 4, 10) -- 5 studs from the corner
	near(s, 5 / FADE, "past a corner, by the distance to it")
end)

test("a fade of 0 is a hard edge", function()
	near(DryZone.cover(one, 100.001, GROUND + 10, -50, 0), 1, "just outside")
	near(DryZone.cover(one, 99.999, GROUND + 10, -50, 0), 0, "just inside")
end)

test("above or below the z range: full rain", function()
	near(at(one, 50, 50, Z_MAX + 1), 1, "above the roof")
	near(at(one, 50, 50, Z_MIN - 1), 1, "below the range")
	near(at(one, 50, 50, Z_MAX), 0, "at the top of the range")
end)

test("dry is exactly cover at 0", function()
	local function dry(zone: DryZone.Zone?, px: number, py: number, pz: number): boolean
		return DryZone.dry(zone, px, GROUND + pz, -py)
	end
	truthy(dry(one, 50, 50, 10), "inside")
	truthy(dry(one, 100, 50, 10), "on the edge")
	truthy(not dry(one, 100.5, 50, 10), "on the fade band: rain is falling, so not dry")
	truthy(not dry(one, 300, 50, 10), "past the fade")
	truthy(not dry(one, 50, 50, 1000), "above the z range")
	truthy(not dry(nil, 50, 50, 10), "no zone")
	truthy(dry(one, 100.5, 50, 10) == (at(one, 100.5, 50, 10) == 0), "the fade band agrees with cover")
	truthy(dry(one, 50, 50, 10) == (at(one, 50, 50, 10) == 0), "inside agrees with cover")
end)

test("no zone: full rain", function()
	near(DryZone.cover(nil, 0, 0, 0, FADE), 1, "nil zone")
end)

test("several polygons: dry in any, the nearest sets the fade", function()
	local two = zoneOf(planWith({ square(0, 0, 100, 100), square(200, 0, 300, 100) }))
	near(at(two, 250, 50, 10), 0, "inside the second")
	near(at(two, 50, 50, 10), 0, "inside the first")
	near(at(two, 150, 50, 10), 1, "between, far from both")
	near(at(two, 197, 50, 10), 3 / FADE, "near the second")
end)

test("polygons sharing an edge stay dry along it", function()
	local pair = zoneOf(planWith({ square(0, 0, 100, 100), square(100, 0, 200, 100) }))
	near(at(pair, 100, 50, 10), 0, "on the seam")
	near(at(pair, 100, 0, 10), 0, "the seam's end")
end)

test("either winding reads the same", function()
	local cw = zoneOf(planWith({ { { x = 0, y = 0 }, { x = 0, y = 100 }, { x = 100, y = 100 }, { x = 100, y = 0 } } }))
	near(at(cw, 50, 50, 10), 0, "inside")
	near(at(cw, 100 + FADE / 2, 50, 10), 0.5, "on the band")
end)

test("fromPlan: absent plan, Roof or DryZone is no zone and no reason", function()
	local cases: { any } = {
		nil,
		{ Root = { z = GROUND } },
		{ Root = { z = GROUND }, [K.Section] = {} },
	}
	for i = 1, 3 do
		local zone, why = DryZone.fromPlan(cases[i])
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
		local zone, why = DryZone.fromPlan(plan)
		truthy(zone == nil, "case " .. i .. " has no zone")
		truthy(type(why) == "string", "case " .. i .. " has a reason")
	end
end)

-- a square from (0, 0) to (100, 100) whose top edge is dented by the given depth at x = 50, the dent reached by a short
-- edge from (50, 100), so that edge points well off the top edge's line, as the rounded roof's short edges do
local function dentedSquare(depth: number): { { x: number, y: number } }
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
		{ x = 50, y = DryZone.DentTolerance },
		{ x = 100, y = 0 },
		{ x = 100, y = 100 },
		{ x = 0, y = 100 },
	}
	truthy(DryZone.fromPlan(planWith({ dented })) ~= nil, "a dent of exactly the tolerance")
	local past = table.clone(dented)
	past[2] = { x = 50, y = 2 * DryZone.DentTolerance }
	local zone, why = DryZone.fromPlan(planWith({ past }))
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
	local star: { { x: number, y: number } } = {} -- a pentagram, every turn the same way
	for k = 0, 4 do
		local angle = k * 4 * math.pi / 5
		table.insert(star, { x = 10 * math.cos(angle), y = 10 * math.sin(angle) })
	end
	local shapes: { [string]: { { x: number, y: number } } } = { hollow = hollow, crossed = crossed, star = star }
	for name, pts in shapes do
		local zone, why = DryZone.fromPlan(planWith({ pts }))
		truthy(zone == nil and type(why) == "string", name)
	end
end)

test("a dented polygon: inside and cover read it as it is, far from the dent too", function()
	local pts = dentedSquare(0.0009)
	local zone = zoneOf(planWith({ pts }))
	-- (1, 99) is on the wrong side of the dent's short edge's line, though well inside the polygon
	truthy(DryZone.inside(pts, 1, 99), "inside, past the short edge's line")
	near(at(zone, 1, 99, 10), 0, "dry, past the short edge's line")
	truthy(DryZone.inside(pts, 50, 99.999), "inside, just under the dent")
	near(at(zone, 50, 99.999, 10), 0, "dry, just under the dent")
	truthy(not DryZone.inside(pts, 49.996, 99.9995), "in the notch of the dent itself")
	truthy(at(zone, 49.996, 99.9995, 10) < DryZone.DentTolerance / FADE, "next to nothing in the notch")
	near(at(zone, 50, 100 + FADE, 10), 1, "full rain past the fade above it")
end)

test("dented polygons sharing an edge stay dry along it, with no leak in the seam", function()
	local left = { { x = 0, y = 0 }, { x = 49.9995, y = 0.0005 }, { x = 50.0004, y = 33.3333 } }
	table.insert(left, { x = 49.9992, y = 33.3336 }) -- a dent on the seam's own side, from the rounding
	table.insert(left, { x = 0, y = 100 })
	local seamA, seamB = left[3], left[5]
	local right = { seamA, { x = 100, y = 40 }, seamB }
	local zone = zoneOf(planWith({ left, right }))
	for k = 0, 64 do
		local t = k / 64
		local x, y = seamA.x + t * (seamB.x - seamA.x), seamA.y + t * (seamB.y - seamA.y)
		near(at(zone, x, y, 10), 0, "along the seam at " .. t)
	end
end)

-- the real plan's zone and its polygons as the plan holds them
local realRoof = SeoulShowPlan.Roof.DryZone
local realGround = SeoulShowPlan.Root.z
local realZ = (realRoof.ZMin + realRoof.ZMax) / 2

local function realZone(): DryZone.Zone
	local zone, why = DryZone.fromPlan(SeoulShowPlan)
	truthy(zone ~= nil, "the real plan's zone: " .. tostring(why))
	truthy(why == nil, "the real plan has no reason: " .. tostring(why))
	return zone :: DryZone.Zone
end

-- the share at plan (px, py), under the real roof's z range
local function realAt(zone: DryZone.Zone, px: number, py: number): number
	return DryZone.cover(zone, px, realGround + realZ, -py, FADE)
end

test("the real plan: fromPlan reads its zone", function()
	truthy(#realZone().polygons == #realRoof.Polygons, "every polygon")
end)

test("the real plan: dry under every polygon, right up to each corner", function()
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
				truthy(DryZone.inside(pts, x, y), `polygon {i} corner {j} at {t}: inside`)
				near(realAt(zone, x, y), 0, `polygon {i} corner {j} at {t}: dry`)
			end
		end
	end
end)

test("the real plan: dry along every edge, no leak in a seam", function()
	local zone = realZone()
	for i, pts in realRoof.Polygons do
		for j, a in pts do
			local b = pts[j % #pts + 1]
			for k = 0, 8 do
				local t = k / 8
				near(realAt(zone, a.x + t * (b.x - a.x), a.y + t * (b.y - a.y)), 0, `polygon {i} edge {j} at {t}`)
			end
		end
	end
end)

test("the real plan: wet outside the polygons and above the roof", function()
	local zone = realZone()
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	for _, pts in realRoof.Polygons do
		for _, p in pts do
			x0, x1, y0, y1 = math.min(x0, p.x), math.max(x1, p.x), math.min(y0, p.y), math.max(y1, p.y)
		end
	end
	for _, corner in { { x0, y0 }, { x0, y1 }, { x1, y0 }, { x1, y1 } } do
		local dx, dy = corner[1] - (x0 + x1) / 2, corner[2] - (y0 + y1) / 2
		near(realAt(zone, corner[1] + dx + FADE, corner[2] + dy), 1, "past the bounding box")
	end
	-- the polygons are a fan from one point; each outer corner pushed straight out of it leaves every polygon
	local hub = realRoof.Polygons[1][1]
	for i, pts in realRoof.Polygons do
		truthy(pts[1].x == hub.x and pts[1].y == hub.y, `polygon {i} starts at the fan's hub`)
		local p = pts[2]
		local dx, dy = p.x - hub.x, p.y - hub.y
		local scale = 1 + 1 / math.sqrt(dx * dx + dy * dy)
		truthy(realAt(zone, hub.x + scale * dx, hub.y + scale * dy) > 0, `past polygon {i}'s outer corner`)
	end
	local inner = realRoof.Polygons[1]
	local mx, my = (inner[1].x + inner[2].x) / 2, (inner[1].y + inner[2].y) / 2
	near(DryZone.cover(zone, mx, realGround + realRoof.ZMax + 1, -my, FADE), 1, "above the roof")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, ", "))
end
