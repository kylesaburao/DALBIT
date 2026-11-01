-- Offline tests for studio/lifts/client/LiftRead.luau, the lift client's reckoning on plain values (a car's door
-- fraction, a ride's counter number, list attributes and the held pulse). Run from the repo root:
--     luau studio/lifts/tests/liftread.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The names and values
-- below are the tests' own.
local LiftRead = require("../client/LiftRead")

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

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local DOOR = { Open = "dOpen", Opening = "dOpening", Closing = "dClosing" }

test("doorFrac: open, shut and unknown", function()
	near(LiftRead.doorFrac(DOOR.Open, nil, nil, nil, 5, DOOR), 1)
	near(LiftRead.doorFrac("dClosed", 0.5, 1, 2, 5, DOOR), 0)
	near(LiftRead.doorFrac(nil, nil, nil, nil, 5, DOOR), 0)
end)

test("doorFrac: opening from a part-open door, linear", function()
	-- from 0.5 at t0 = 10 over 2 s: a quarter of the way at 10.5 -> 0.5 + 0.5 * 0.25
	near(LiftRead.doorFrac(DOOR.Opening, 0.5, 10, 2, 10.5, DOOR), 0.625)
	near(LiftRead.doorFrac(DOOR.Opening, 0.5, 10, 2, 13, DOOR), 1, "clamped past the end")
	near(LiftRead.doorFrac(DOOR.Opening, 0.5, 10, 2, 9, DOOR), 0.5, "clamped before the start")
end)

test("doorFrac: closing, and the defaults for missing values", function()
	near(LiftRead.doorFrac(DOOR.Closing, 0.8, 0, 4, 1, DOOR), 0.6)
	near(LiftRead.doorFrac(DOOR.Closing, nil, 0, 4, 1, DOOR), 0, "from defaults to 0")
	near(LiftRead.doorFrac(DOOR.Opening, nil, nil, nil, 7, DOOR), 1, "no duration: at once")
	near(LiftRead.doorFrac(DOOR.Opening, 0, nil, 4, 7, DOOR), 0, "no t0: starts now")
end)

test("rideNumber runs and rounds from one floor's number to the other's", function()
	eq(LiftRead.rideNumber(150, 181, 0, 10, 0), 150)
	eq(LiftRead.rideNumber(150, 181, 0, 10, 5), 166) -- 165.5 rounds up
	eq(LiftRead.rideNumber(150, 181, 0, 10, 20), 181)
	eq(LiftRead.rideNumber(181, 0, 0, 10, 5), 91) -- 90.5 rounds up, going down
end)

test("listed finds whole keys only", function()
	eq(LiftRead.listed("150,151,181", "151", ","), true)
	eq(LiftRead.listed("150,151,181", "15", ","), false)
	eq(LiftRead.listed("150,151,181", nil, ","), false)
	eq(LiftRead.listed("G", "G", ","), true)
end)

test("set holds each key", function()
	local s = LiftRead.set("a,b", ",")
	eq(s.a, true)
	eq(s.b, true)
	eq(s.c, nil)
	eq(LiftRead.set("", ",")[""], true, "an empty list is one empty key")
end)

test("pulse: 0 at the start, 1 at half the period, back at the period", function()
	near(LiftRead.pulse(0, 2), 0)
	near(LiftRead.pulse(1, 2), 1)
	near(LiftRead.pulse(0.5, 2), 0.5)
	near(LiftRead.pulse(2, 2), 0)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("liftread: " .. #failed .. " failed")
end
