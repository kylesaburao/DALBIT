-- Offline tests for the Seoul roof's dry zone (brief 42 answer 129: the pure module studio/sky/client/DryZone.luau).
-- Run from the repo root:
--     luau studio/sky/tests/dryzone.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plans, ground
-- height and fade below are the tests' own (SeoulShowPlan's shape, not its numbers), so the expectations don't move
-- when the plan or WeatherConfig is tuned.
local DryZone = require("../client/DryZone")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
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

local function truthy(v, what: string)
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, ", "))
end
