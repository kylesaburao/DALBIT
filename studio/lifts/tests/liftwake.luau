-- Offline tests for studio/lifts/client/LiftWake.luau, the lift client's decision of which car states (and the player)
-- have per-frame work: a hold from a car's attributes, a settle after a change, one closing frame, unresolved parts and
-- the frames' change flag. Run from the repo root:
--     luau studio/lifts/tests/liftwake.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The names and values
-- below are the tests' own.
local LiftWake = require("../client/LiftWake")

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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local DOOR = { Opening = "Up", Closing = "Down" }
local SETTLE = 0.25
local FRAME = 1 / 60

-- a wake over holds the test sets by key (-math.huge: none), and how many times each key was derived
local function wakeOf()
	local holds: { [any]: number } = {}
	local derived: { [any]: number } = {}
	local wake = LiftWake.new(SETTLE, function(key: any, _t: number): number
		derived[key] = (derived[key] or 0) + 1
		return holds[key] or -math.huge
	end)
	return wake, holds, derived
end

-- frames from time t0 every FRAME until a frame leaves key asleep: the time it first slept, and how many frames woke it
local function runUntilAsleep(wake: LiftWake.Wake, key: any, t0: number): (number, number)
	local t, awake = t0, 0
	while t < t0 + 1000 do
		wake.frame(t)
		if not wake.awake(key) then
			return t, awake
		end
		awake += 1
		t += FRAME
	end
	error("never slept")
end

test("carHold: riding, held or a lit hall call hold with no end", function()
	eq(LiftWake.carHold(true, false, false, nil, nil, nil, 5, DOOR), math.huge, "riding")
	eq(LiftWake.carHold(false, true, false, "Down", 1, 1, 5, DOOR), math.huge, "held")
	eq(LiftWake.carHold(false, false, true, nil, nil, nil, 5, DOOR), math.huge, "called")
end)

test("carHold: opening and closing doors hold until they finish", function()
	eq(LiftWake.carHold(false, false, false, "Up", 10, 2, 11, DOOR), 12, "opening")
	eq(LiftWake.carHold(false, false, false, "Down", 10, 2, 11, DOOR), 12, "closing")
	eq(LiftWake.carHold(false, false, false, "Up", nil, nil, 11, DOOR), 11, "no times: at once")
end)

test("carHold: idle doors hold nothing", function()
	eq(LiftWake.carHold(false, false, false, "Closed", 10, 2, 11, DOOR), -math.huge, "closed")
	eq(LiftWake.carHold(false, false, false, nil, nil, nil, 11, DOOR), -math.huge, "none")
end)

test("a tracked key is awake on the first frame, derived once, then settles and sleeps", function()
	local wake, _, derived = wakeOf()
	wake.track("car")
	eq(wake.frame(0), true, "first frame")
	eq(wake.awake("car"), true, "awake")
	eq(derived.car, 1, "derived once")
	local slept = runUntilAsleep(wake, "car", FRAME)
	eq(slept > SETTLE, true, "stays awake the settle")
	eq(derived.car, 1, "not derived again without a mark")
end)

test("the frame after the last awake one is awake too, and nothing is awake after it", function()
	local wake = wakeOf()
	wake.track("car")
	wake.frame(0) -- settles until SETTLE
	eq(wake.frame(SETTLE - FRAME), true, "inside the settle")
	eq(wake.frame(SETTLE + FRAME), true, "one closing frame, past the settle")
	eq(wake.awake("car"), true, "closing frame awake")
	eq(wake.frame(SETTLE + 2 * FRAME), false, "then asleep")
	eq(wake.awake("car"), false, "asleep")
end)

test("a sleeping wake does no derive and reports no change", function()
	local wake, _, derived = wakeOf()
	wake.track("car")
	runUntilAsleep(wake, "car", 0)
	local before = derived.car
	for i = 1, 100 do
		eq(wake.frame(10 + i * FRAME), false, "asleep")
		eq(wake.changed(), false, "no change")
	end
	eq(derived.car, before, "no derive")
end)

test("a mark wakes the key at the next frame, settling from that frame", function()
	local wake = wakeOf()
	wake.track("car")
	runUntilAsleep(wake, "car", 0)
	wake.mark("car")
	eq(wake.changed(), false, "the mark is not a frame's")
	eq(wake.frame(100), true, "woken")
	eq(wake.changed(), true, "the frame is changed")
	eq(wake.frame(100 + SETTLE - FRAME), true, "settling from the frame that saw it, not the mark")
	eq(wake.frame(100 + SETTLE + FRAME), true, "closing frame")
	eq(wake.frame(100 + SETTLE + 2 * FRAME), false, "asleep")
end)

test("a hold keeps the key awake until it ends, then one closing frame", function()
	local wake, holds = wakeOf()
	holds.car = 20
	wake.track("car")
	wake.frame(10)
	eq(wake.frame(15), true, "holding")
	eq(wake.frame(19.99), true, "still holding")
	eq(wake.frame(20.01), true, "closing frame, past the end")
	eq(wake.awake("car"), true, "awake on it")
	eq(wake.frame(20.02), false, "asleep")
end)

test("an endless hold keeps awake until another mark derives none", function()
	local wake, holds = wakeOf()
	holds.car = math.huge
	wake.track("car")
	for i = 0, 99 do
		eq(wake.frame(i * 10), true, "awake at " .. i)
	end
	holds.car = -math.huge
	wake.mark("car")
	local slept = runUntilAsleep(wake, "car", 1000)
	eq(slept > 1000 + SETTLE, true, "settled after the mark")
end)

test("only a marked key is derived again", function()
	local wake, _, derived = wakeOf()
	wake.track("a")
	wake.track("b")
	wake.frame(0)
	wake.mark("a")
	wake.frame(1)
	eq(derived.a, 2, "a")
	eq(derived.b, 1, "b")
	wake.frame(2)
	eq(derived.a, 2, "a not again")
end)

test("keys sleep independently", function()
	local wake, holds = wakeOf()
	holds.busy = math.huge
	wake.track("busy")
	wake.track("idle")
	runUntilAsleep(wake, "idle", 0)
	eq(wake.frame(50), true, "the busy one keeps the frame")
	eq(wake.awake("busy"), true, "busy awake")
	eq(wake.awake("idle"), false, "idle asleep")
	eq(wake.changed(), false, "no change")
end)

test("markAll marks every known key", function()
	local wake, _, derived = wakeOf()
	wake.track("a")
	wake.track("b")
	wake.frame(0)
	wake.markAll()
	wake.frame(1)
	eq(derived.a, 2, "a")
	eq(derived.b, 2, "b")
end)

test("unresolved parts keep every key awake and every frame changed until none is left", function()
	local wake = wakeOf()
	wake.track("a")
	wake.track("b")
	runUntilAsleep(wake, "a", 0)
	wake.unresolved(2)
	for i = 1, 100 do
		eq(wake.frame(10 + i), true, "awake")
		eq(wake.awake("a"), true, "a awake")
		eq(wake.awake("b"), true, "b awake")
		eq(wake.changed(), true, "changed")
	end
	wake.unresolved(0)
	local slept = runUntilAsleep(wake, "a", 200)
	eq(slept <= 200 + 2 * FRAME, true, "asleep two frames on: the closing frame, then none")
end)

test("a key that is marked without being tracked is tracked", function()
	local wake, holds = wakeOf()
	holds.late = math.huge
	wake.mark("late")
	eq(wake.frame(0), true, "awake")
	eq(wake.awake("late"), true, "late awake")
end)

test("the player's key is its own", function()
	local wake = wakeOf()
	wake.track(LiftWake.Player)
	wake.track("car")
	runUntilAsleep(wake, "car", 0)
	wake.frame(100)
	eq(wake.awake(LiftWake.Player), false, "player asleep")
	wake.mark(LiftWake.Player)
	wake.frame(101)
	eq(wake.awake(LiftWake.Player), true, "player awake")
	eq(wake.awake("car"), false, "car asleep")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
