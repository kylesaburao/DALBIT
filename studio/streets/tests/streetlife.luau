-- Offline tests for the street life's rules (brief 34; the pure modules StreetRain and StreetActs, with
-- StreetLifeConfig's values): who carries an umbrella in rain and how fast the rest walk, when the busker plays and who
-- stops to watch, where the vendor stands at its stall's griddle, its timing and its lines. The vendor's place is
-- checked against the real DistrictPlan, worked by hand from District.tent's counter. Run from the repo root:
--     luau studio/streets/tests/streetlife.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The sky's segments
-- below are the tests' own, in Kit.Atmosphere.Segments' shape.
local StreetRain = require("../StreetRain")
local StreetActs = require("../StreetActs")
local C = require("../StreetLifeConfig")
local DistrictPlan = require("../../context/DistrictPlan")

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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %.4f, got %.4f", what, expected, actual), 2)
	end
end

test("about two thirds of the walkers carry an umbrella, the same ones every time, spread evenly", function()
	local n, runs = 0, 0
	for k = 1, 30 do
		if StreetRain.carries(k, C.Rain.Share) then
			n += 1
		end
		eq(StreetRain.carries(k, C.Rain.Share), StreetRain.carries(k, C.Rain.Share), "walker " .. k .. " twice")
	end
	eq(n, 20, "carriers among 30")
	-- every run of three walkers has two carriers
	for k = 1, 28, 3 do
		runs = 0
		for j = k, k + 2 do
			if StreetRain.carries(j, C.Rain.Share) then
				runs += 1
			end
		end
		eq(runs, 2, "carriers in walkers " .. k .. " to " .. k + 2)
	end
end)

test("it rains at the street from WetFrom up, and only the walkers with no umbrella hurry then", function()
	eq(StreetRain.wet(0, C.Rain.WetFrom), false, "dry")
	eq(StreetRain.wet(C.Rain.WetFrom, C.Rain.WetFrom), true, "at WetFrom")
	eq(StreetRain.wet(1, C.Rain.WetFrom), true, "a full shower")
	near(StreetRain.pace(6, false, false, C.Rain.Hurry), 6, "dry, no umbrella")
	near(StreetRain.pace(6, true, true, C.Rain.Hurry), 6, "wet, an umbrella")
	near(StreetRain.pace(6, true, false, C.Rain.Hurry), 6 * C.Rain.Hurry, "wet, no umbrella")
	eq(C.Rain.Hurry > 1, true, "hurrying is faster")
end)

test("the empty animation slots are named, sorted; an uploaded one is not", function()
	local m = StreetRain.missing({ B = 0, A = 0, C = 123 })
	eq(#m, 2, "missing")
	eq(m[1], "A", "first")
	eq(m[2], "B", "second")
	for name, id in C.Anim do
		eq(type(id), "number", name .. " is a number slot")
	end
end)

-- the tests' own sky: 60 s segments, the night from Blue to Dawn, its last segment NightEnd to Dawn
local SEGMENTS = {
	{ from = "Noon", to = "Blue", seconds = 60 },
	{ from = "Blue", to = "Night", seconds = 60 },
	{ from = "Night", to = "NightEnd", seconds = 60 },
	{ from = "NightEnd", to = "Dawn", seconds = 45 },
	{ from = "Dawn", to = "Noon", seconds = 60 },
}

test("the busker plays from dusk to late night: the sky's night with more than its last segment left", function()
	local late = StreetActs.lateSpan(SEGMENTS, "Dawn")
	eq(late, 45, "late night's length")
	eq(StreetActs.plays(nil, late), false, "by day")
	eq(StreetActs.plays(165, late), true, "at dusk")
	eq(StreetActs.plays(46, late), true, "before late night")
	eq(StreetActs.plays(45, late), false, "at late night")
	eq(StreetActs.plays(10, late), false, "before dawn")
	eq(StreetActs.lateSpan(SEGMENTS, "Missing"), 0, "no such key: plays all night")
end)

test("a walker stops to watch only within reach and one time in WatchShare, for a time in Watch", function()
	local cfg = { WatchReach = 10, WatchShare = 0.25 }
	eq(StreetActs.watches(10, 0, cfg), true, "at reach, a low roll")
	eq(StreetActs.watches(10.1, 0, cfg), false, "past reach")
	eq(StreetActs.watches(5, 0.25, cfg), false, "a roll at the share")
	eq(StreetActs.watches(5, 0.24, cfg), true, "a roll under the share")
	near(StreetActs.between({ 3, 7 }, 0), 3, "low roll")
	near(StreetActs.between({ 3, 7 }, 1), 7, "high roll")
	near(StreetActs.between({ 3, 7 }, 0.5), 5, "middle roll")
	eq(C.Busker.Watch[1] > 0 and C.Busker.Watch[2] >= C.Busker.Watch[1], true, "the config's watch range")
end)

test("the busker stands on the moon pool's north strip, clear of the street trees, facing the ring to the south", function()
	local x, y = C.Busker.At[1], C.Busker.At[2]
	local pool, plaza = DistrictPlan.PLAZAS.pool, DistrictPlan.PLAZAS.stone
	eq(y > pool[4] and y < plaza[2], true, "north of the pool, south of the plaza")
	local ring = DistrictPlan.PLACES.D.ring
	eq(ring.y < y, true, "the ring is south of it")
	eq(math.abs(x - ring.x) < ring.d / 2, true, "inside the ring's span seen from the south")
	-- a grate's width off every tree: half the grate, then about half again for the body and its guitar
	local grate = DistrictPlan.GROUND.street.D.grate.w
	for _, t in DistrictPlan.FURNITURE.tree do
		local clear = math.max(math.abs(t[1] - x), math.abs(t[2] - y))
		eq(clear >= grate, true, string.format("clear of the tree at %g, %g", t[1], t[2]))
	end
end)

test("the vendor's griddle is District.tent's first fitting on its stall's counter", function()
	-- stall 1 (120, -122, 136, -114, facing N): posts 0.3, so the counter runs 120.3 to 135.7 and the griddle's centre
	-- is a sixth of that in, 122.867; the counter's front at the stall's north edge, 2 deep after the post
	local M = DistrictPlan.PLACES.market
	local dims = {
		post = DistrictPlan.PLACES.D.tent.post,
		counterD = DistrictPlan.GROUND.D.market.counter_d,
		counterH = DistrictPlan.GROUND.D.market.counter_h,
		topT = 0.3, -- Kit.Detail.TOP_T, the tests' own copy (Kit does not load offline)
		floor = DistrictPlan.SUNKEN.z,
	}
	eq(M.faces[1], "N", "stall 1 faces north")
	local cook, backY = StreetActs.griddle(M.stalls[1], dims, false)
	near(cook[1], 120.3 + 15.4 / 6, "griddle x")
	near(cook[2], -114 - 0.3 - 1, "griddle y")
	near(cook[3], -14 + 3 + 0.3, "griddle top")
	near(backY, -114 - 0.3 - 2, "the counter's back face")
	-- a south-facing stall mirrors it
	eq(M.faces[5], "S", "stall 5 faces south")
	local cookS, backS = StreetActs.griddle(M.stalls[5], dims, true)
	near(cookS[2], -52 + 0.3 + 1, "south griddle y")
	near(backS, -52 + 0.3 + 2, "south counter's back face")
end)

test("the vendor stands behind the counter with its right hand over the griddle, facing across it", function()
	local at, faces = StreetActs.stand({ 100, -115, -10.7 }, -116.3, false, 1, 0.9, -14)
	near(at[1], 99, "north-facing: the griddle to its right (+x)")
	near(at[2], -117.2, "behind the back face")
	near(at[3], -14, "on the floor")
	near(faces[1], 99, "faces straight ahead")
	near(faces[2], -115, "faces the griddle's line")
	local atS = StreetActs.stand({ 100, -50, -10.7 }, -48.7, true, 1, 0.9, -14)
	near(atS[1], 101, "south-facing: the griddle to its right (-x)")
	near(atS[2], -47.8, "behind the back face, to the north")
	eq(C.Vendor.Stall >= 1 and C.Vendor.Stall <= #DistrictPlan.PLACES.market.stalls, true, "a stall of the plan's")
end)

test("the vendor flips about every Gap seconds and calls its lines in turn, upper case, no middle dot", function()
	near(StreetActs.nextAt(100, 30, 4, 0.5), 130, "a middle roll")
	near(StreetActs.nextAt(100, 30, 4, 0), 126, "a low roll")
	near(StreetActs.nextAt(100, 30, 4, 1), 134, "a high roll")
	local lines = C.Vendor.Lines
	eq(StreetActs.line(1, lines), lines[1], "first")
	eq(StreetActs.line(#lines + 1, lines), lines[1], "round again")
	for _, l in lines do
		eq(string.upper(l), l, l .. " is upper case")
		eq(string.find(l, "·", 1, true), nil, l .. " has no middle dot")
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("streetlife: " .. #failed .. " failed")
end
