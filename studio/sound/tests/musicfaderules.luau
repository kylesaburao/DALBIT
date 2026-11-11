--!strict
-- Offline tests for the crossfade's rules (the pure module studio/sound/client/MusicFadeRules.luau): the overlap a request
-- asks for, where the next track starts, the old track's tail a client keeps and the equal-power gains. Run from the repo
-- root:
--     luau studio/sound/tests/musicfaderules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The times and
-- lengths are the tests' own.
local Rules = require("../client/MusicFadeRules")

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

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local LENGTH = 200
local TOLERANCE = 0.5

test("seconds: a positive request, cut to half the track", function()
	eq(Rules.seconds(8, LENGTH), 8, "as asked")
	eq(Rules.seconds(150, LENGTH), 100, "half the track")
end)

test("seconds: anything not a positive finite number is no overlap", function()
	eq(Rules.seconds(nil, LENGTH), 0, "nil")
	eq(Rules.seconds("8", LENGTH), 0, "text")
	eq(Rules.seconds(0, LENGTH), 0, "zero")
	eq(Rules.seconds(-3, LENGTH), 0, "negative")
	eq(Rules.seconds(0 / 0, LENGTH), 0, "NaN")
	eq(Rules.seconds(math.huge, LENGTH), 0, "infinity")
end)

test("plannedEnd: the end less the overlap", function()
	eq(Rules.plannedEnd(1000, LENGTH, 8), 1192, "end less 8")
	eq(Rules.plannedEnd(1000, LENGTH, 0), 1200, "no overlap, the end")
end)

test("tail: a natural change inside the overlap keeps the old track's tail", function()
	local t = Rules.tail({ start = 1000, length = LENGTH }, 1192, 8, TOLERANCE)
	assert(t ~= nil, "a tail")
	near(t.position, 192, "seconds into the old track")
	near(t.remaining, 8, "seconds left")
end)

test("tail: a change a little late or early inside the tolerance still keeps it", function()
	assert(Rules.tail({ start = 1000, length = LENGTH }, 1191.6, 8, TOLERANCE) ~= nil, "early by under the tolerance")
	assert(Rules.tail({ start = 1000, length = LENGTH }, 1196, 8, TOLERANCE) ~= nil, "late, 4 s left")
end)

test("tail: a skip or pick mid-track is a hard cut, as is a change after the end or with no overlap", function()
	eq(Rules.tail({ start = 1000, length = LENGTH }, 1100, 8, TOLERANCE), nil, "a skip")
	eq(Rules.tail({ start = 1000, length = LENGTH }, 1200, 8, TOLERANCE), nil, "ended")
	eq(Rules.tail({ start = 1000, length = LENGTH }, 1201, 8, TOLERANCE), nil, "past the end")
	eq(Rules.tail({ start = 1000, length = LENGTH }, 1192, 0, TOLERANCE), nil, "no overlap set")
	eq(Rules.tail({ start = 1000, length = 0 }, 1192, 8, TOLERANCE), nil, "no length known")
end)

test("gains: equal power, the old out and the new in", function()
	local out0, in0 = Rules.gains(0, 8)
	near(out0, 1, "out at the start")
	near(in0, 0, "in at the start")
	local outH, inH = Rules.gains(4, 8)
	near(outH * outH + inH * inH, 1, "constant power at the middle")
	local out1, in1 = Rules.gains(8, 8)
	near(out1, 0, "out at the end")
	near(in1, 1, "in at the end")
	local outLate, inLate = Rules.gains(20, 8)
	near(outLate, 0, "clamped out")
	near(inLate, 1, "clamped in")
end)

test("gains: no span is the new track alone", function()
	local o, i = Rules.gains(0, 0)
	eq(o, 0, "out")
	eq(i, 1, "in")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, "; "))
end
