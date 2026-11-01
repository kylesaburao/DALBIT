-- Offline tests for a dancer's stint (the pure module studio/club/ClubLifeStint.luau): the event's hold, the walk back,
-- a drift or shuffle arriving or timing out, ClubDance's hold, a drift falling due and the settle before a shuffle.
-- Run from the repo root:
--     luau studio/club/tests/clublifestint.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cfg is the
-- tests' own (Kit.ClubLife's shape, not its numbers), so the expectations don't move when Kit is tuned.
local Stint = require("../ClubLifeStint")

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

local function eq(a, b, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local CFG = { SpotReach = 1, WalkBackReach = 10, DriftTimeout = 5, SettleTime = 2 }
local A = Stint.Action

test("running and the event's hold", function()
	local s = Stint.new(100, 0, 1000)
	eq(Stint.running(s, 50, false), true, "before its stop")
	eq(Stint.running(s, 150, false), false, "past its stop")
	eq(Stint.running(s, 150, true), true, "held by the event")
	eq(Stint.hold(s, true), false, "held")
	eq(Stint.hold(s, true), false, "still held")
	eq(Stint.hold(s, false), true, "released once")
	eq(Stint.hold(s, false), false, "not again")
end)

test("off the floor's reach: walk back first, books cleared", function()
	local s = Stint.new(100, 0, 0)
	Stint.moving(s, 10)
	eq(Stint.step(s, 11, 20, true, CFG), A.WalkBack, "walk back")
	eq(s.movingSince, nil, "not moving")
	eq(s.offSince, nil, "not off")
end)

test("a drift under way arrives, steers or times out", function()
	local s = Stint.new(100, 0, 1000)
	Stint.moving(s, 10)
	eq(Stint.step(s, 11, 3, false, CFG), A.Steer, "steer")
	eq(Stint.step(s, 12, 0.5, false, CFG), A.Arrive, "arrive")
	eq(s.movingSince, nil, "stopped")
	Stint.moving(s, 20)
	eq(Stint.step(s, 26, 3, false, CFG), A.Timeout, "timeout")
end)

test("held by ClubDance: no drift or shuffle", function()
	local s = Stint.new(100, 0, 0)
	s.offSince = 5
	eq(Stint.step(s, 10, 3, true, CFG), A.Held, "held")
	eq(s.offSince, nil, "settle cleared")
end)

test("a drift falls due", function()
	local s = Stint.new(100, 0, 10)
	eq(Stint.step(s, 9, 0, false, CFG), A.Stay, "not yet")
	eq(Stint.step(s, 10, 0, false, CFG), A.Drift, "due")
end)

test("pushed off: settle, then shuffle back", function()
	local s = Stint.new(100, 0, 1000)
	eq(Stint.step(s, 10, 3, false, CFG), A.Stay, "first off")
	eq(s.offSince, 10, "settling since")
	eq(Stint.step(s, 11, 3, false, CFG), A.Stay, "settling")
	eq(Stint.step(s, 12, 3, false, CFG), A.Shuffle, "shuffle")
	eq(s.movingSince, 12, "moving")
	eq(s.offSince, nil, "settle cleared")
	local t = Stint.new(100, 0, 1000)
	t.offSince = 5
	eq(Stint.step(t, 6, 0.5, false, CFG), A.Stay, "back on its spot")
	eq(t.offSince, nil, "settle cleared on the spot")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " stint test(s) failed: " .. table.concat(failed, "; "))
end
