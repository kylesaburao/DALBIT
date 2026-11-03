--!strict
-- Offline tests for the track analyses' codec (studio/club/client/Show/TrackCodec.luau): levels, beat times and steps
-- decode to the values the generator (docs/detail-notes/show-control/tools/track_analysis.py) encodes, and a bad
-- string errors instead of decoding to wrong data. Run from the repo root:
--     luau studio/club/tests/show/trackcodec.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The strings are the
-- tests' own, written in the codec's URL-safe base-64 digits ("A" is 0, "g" 32, "_" 63).
local TrackCodec = require("../../client/Show/TrackCodec")

-- rounding on the decoded doubles
local TOLERANCE = 1e-12
-- the codec's time unit, as the tests' own expectation of it
local UNIT = 1e-5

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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOLERANCE then
		error(string.format("%s: expected %.15g, got %.15g", what, b, a), 2)
	end
end

local function raises(fn: () -> (), what: string)
	local ok = pcall(fn)
	if ok then
		error(what .. ": expected an error", 2)
	end
end

test("levels: one digit a value over [0, 1]", function()
	local v = TrackCodec.decodeLevels("A_g")
	eq(#v, 3, "count")
	near(v[1], 0, "A")
	near(v[2], 1, "_")
	near(v[3], 32 / 63, "g")
	eq(#TrackCodec.decodeLevels(""), 0, "empty")
end)

test("times: first, then the running sum of three-digit deltas", function()
	-- "AAB" is 1 unit, "ABA" is 64, "BAA" is 4096
	local t = TrackCodec.decodeTimes(2.5, "AABABABAA")
	eq(#t, 4, "count")
	near(t[1], 2.5, "first")
	near(t[2], 2.5 + 1 * UNIT, "second")
	near(t[3], 2.5 + 65 * UNIT, "third")
	near(t[4], 2.5 + 4161 * UNIT, "fourth")
	eq(#TrackCodec.decodeTimes(1, ""), 1, "a lone first time")
end)

test("times: a long run of equal deltas carries no accumulated rounding", function()
	-- "MNQ" is 12 * 4096 + 13 * 64 + 16 = 50000 units, half a second
	local t = TrackCodec.decodeTimes(0, string.rep("MNQ", 1000))
	near(t[#t], 500, "the thousandth half second")
	for i = 2, #t do
		if not (t[i] > t[i - 1]) then
			error("times don't strictly increase at " .. i)
		end
	end
end)

test("steps: first to last inclusive by step", function()
	local s = TrackCodec.steps(3, 4, 15)
	eq(#s, 4, "count")
	eq(s[1], 3, "first")
	eq(s[4], 15, "last included")
	eq(#TrackCodec.steps(5, 4, 4), 0, "first past last")
end)

test("bad strings and steps raise", function()
	raises(function()
		TrackCodec.decodeLevels("A!")
	end, "a digit outside the alphabet")
	raises(function()
		TrackCodec.decodeTimes(0, "AABA")
	end, "a partial delta")
	raises(function()
		TrackCodec.decodeTimes(0, "AAA")
	end, "a zero delta")
	raises(function()
		TrackCodec.steps(0, 0, 4)
	end, "a zero step")
	raises(function()
		TrackCodec.steps(0, 0 / 0, 4)
	end, "a NaN step")
end)

test("the module is frozen", function()
	eq(table.isfrozen(TrackCodec), true, "frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " track codec test(s) failed: " .. table.concat(failed, "; "))
end
