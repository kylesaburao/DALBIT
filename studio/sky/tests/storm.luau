-- Offline tests for the weather's pure modules (brief 34): the storm plan (studio/sky/client/StormPlan.luau), the
-- misty dawn (studio/sky/client/DawnMist.luau), the street's weight (studio/sky/client/Outdoors.luau), the rain's fades
-- (studio/sky/client/RainFade.luau), a staff Cycle out of a stormy night (with studio/sky/client/SkyClock.luau) and
-- the values they read (studio/sky/client/WeatherConfig.luau). Run from the repo root:
--     luau studio/sky/tests/storm.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The plan's tests
-- use their own seeds and settings where a number is asserted, so they don't move when WeatherConfig is tuned.
local StormPlan = require("../client/StormPlan")
local DawnMist = require("../client/DawnMist")
local Outdoors = require("../client/Outdoors")
local WeatherConfig = require("../client/WeatherConfig")
local SkyNames = require("../client/SkyNames")
local RainFade = require("../client/RainFade")
local SkyClock = require("../client/SkyClock")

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
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local SEED = 1798765432.125 -- a server time, as CycleStart is
local S = WeatherConfig.Storm

test("the hash is in [0, 1), the same for the same inputs and spread across them", function()
	local buckets = { 0, 0, 0, 0 }
	for k = 1, 4000 do
		local h = StormPlan.hash(SEED, k, 1)
		eq(h >= 0 and h < 1, true, "in range " .. k)
		eq(StormPlan.hash(SEED, k, 1), h, "the same " .. k)
		buckets[math.floor(h * 4) + 1] += 1
	end
	for i, n in buckets do
		eq(n > 800 and n < 1200, true, "quarter " .. i .. " (" .. n .. ")")
	end
	eq(StormPlan.hash(SEED, 1, 1) ~= StormPlan.hash(SEED, 1, 2), true, "salts differ")
	eq(StormPlan.hash(SEED, 1, 1) ~= StormPlan.hash(SEED + 1, 1, 1), true, "seeds differ")
end)

test("about one shower in three is a storm, the same on every call", function()
	local storms = 0
	for n = 0, 2999 do
		local storm = StormPlan.isStorm(SEED, n, S.chance)
		eq(StormPlan.isStorm(SEED, n, S.chance), storm, "deterministic " .. n)
		if storm then
			storms += 1
		end
	end
	eq(storms > 900 and storms < 1100, true, "share " .. storms .. " of 3000")
	eq(StormPlan.isStorm(SEED, 5, 0), false, "chance 0: never")
	eq(StormPlan.isStorm(SEED, 5, 1), true, "chance 1: always")
end)

test("the flashes: ordered, inside the window, one per slot at most, strengths in range, split windows agree", function()
	local cfg = { slot = 10, slotChance = 0.8, strength = { min = 0.4, max = 1 } }
	local from, to = 1000, 2000
	local all = StormPlan.flashes(SEED, from, to, cfg)
	eq(#all > 60 and #all < 100, true, "about 80 in 100 slots (" .. #all .. ")")
	local slots = {}
	for i, f in all do
		eq(f.at >= from and f.at < to, true, "inside " .. i)
		eq(f.strength >= 0.4 and f.strength <= 1, true, "strength " .. i)
		if i > 1 then
			eq(f.at > all[i - 1].at, true, "ordered " .. i)
		end
		local slot = math.floor(f.at / cfg.slot)
		eq(slots[slot], nil, "one in slot " .. slot)
		slots[slot] = true
	end
	-- the server schedules a window at a time: the windows' flashes are the whole's
	local pieces = {}
	for a = from, to - 1, 7 do
		for _, f in StormPlan.flashes(SEED, a, math.min(a + 7, to), cfg) do
			table.insert(pieces, f)
		end
	end
	eq(#pieces, #all, "split count")
	for i, f in all do
		eq(pieces[i].at, f.at, "split at " .. i)
		eq(pieces[i].strength, f.strength, "split strength " .. i)
	end
	eq(#StormPlan.flashes(SEED, from, to, { slot = 10, slotChance = 0, strength = cfg.strength }), 0, "none")
end)

test("the flash's envelope: rises, peaks, restrikes and ends", function()
	local F = { rise = 0.04, decay = 0.2, second = 0.15, secondShare = 0.6, duration = 0.8 }
	eq(StormPlan.envelope(-0.01, F), 0, "before")
	near(StormPlan.envelope(0.02, F), 0.5, "half way up")
	near(StormPlan.envelope(0.04, F), 1, "peak")
	eq(StormPlan.envelope(0.8, F), 0, "over")
	local dip = StormPlan.envelope(0.149, F)
	local restrike = StormPlan.envelope(0.19, F)
	eq(restrike > dip, true, "the restrike lifts it")
	for t = 0, 0.79, 0.01 do
		local e = StormPlan.envelope(t, F)
		eq(e >= 0 and e <= 1, true, "in range at " .. t)
	end
end)

test("the bolt: the same for the same flash, in the ring, down through the deck, joined", function()
	local B = S.Bolt
	local H = 180
	local a = StormPlan.bolt(SEED, B, H)
	local b = StormPlan.bolt(SEED, B, H)
	eq(#a, B.segments + B.branchSegments, "pieces")
	for i, p in a do
		eq(p.a.x, b[i].a.x, "same " .. i)
		eq(p.b.z, b[i].b.z, "same " .. i)
	end
	local top, bottom = a[1].a, a[B.segments].b
	eq(top.z, 0, "starts at the deck's top")
	near(bottom.z, -H, "ends at its base")
	local r = math.sqrt(top.x * top.x + top.y * top.y)
	eq(r >= B.ring.min - 1e-6 and r <= B.ring.max + 1e-6, true, "in the ring (" .. r .. ")")
	for i = 2, B.segments do
		eq(a[i].a, a[i - 1].b, "the stroke joined at " .. i)
	end
	eq(a[B.segments + 1].a, a[B.branchFrom].b, "the branch leaves its joint")
	for _, p in a do
		eq(p.b.z >= -H - 1e-6 and p.b.z <= 0, true, "inside the deck")
	end
	local other = StormPlan.bolt(SEED + 9, B, H)
	eq(other[1].a.x ~= top.x, true, "another flash, another place")
end)

test("the misty dawn's window: up from the dawn, full at sunrise, clear by mid-morning", function()
	local M = { riseFrom = "Dawn", fullAt = "Sunrise", hold = 0.25, clearBy = 0.5 }
	local keyAt = { Dawn = 100, Sunrise = 200 }
	local marks = DawnMist.marks(keyAt, 400, M) :: DawnMist.Marks
	eq(marks.rise, 100, "rise")
	eq(marks.full, 200, "full")
	eq(marks.hold, 300, "hold")
	eq(marks.clear, 400, "clear")
	eq(DawnMist.weight(50, marks), 0, "before")
	near(DawnMist.weight(150, marks), 0.5, "half up")
	eq(DawnMist.weight(250, marks), 1, "held")
	near(DawnMist.weight(350, marks), 0.5, "half cleared")
	eq(DawnMist.weight(400, marks), 0, "clear")
	eq(DawnMist.marks({ Dawn = 1 }, 400, M), nil, "a missing key")
	eq(DawnMist.armed(3, 3), true, "armed")
	eq(DawnMist.armed(2, 3), false, "another night")
	eq(DawnMist.armed(nil, 3), false, "never rained")
end)

test("the street's share: none above the deck's base, full a band below", function()
	eq(Outdoors.street(10, 0, 50), 0, "above")
	eq(Outdoors.street(0, 0, 50), 0, "at the base")
	near(Outdoors.street(-25, 0, 50), 0.5, "half")
	eq(Outdoors.street(-2000, 0, 50), 1, "the street")
	eq(Outdoors.weight(0.3, 10, 0, 50), 0.3, "the floor's weight above")
	eq(Outdoors.weight(0, -2000, 0, 50), 1, "the street below")
end)

test("WeatherConfig: frozen, sane, its attributes named in SkyNames", function()
	eq(table.isfrozen(WeatherConfig), true, "frozen")
	eq(S.chance > 0 and S.chance < 1, true, "chance")
	eq(S.strength.min > 0 and S.strength.max <= 1 and S.strength.min <= S.strength.max, true, "strength")
	eq(S.Bolt.branchFrom >= 1 and S.Bolt.branchFrom < S.Bolt.segments, true, "branch joint")
	eq(S.Bolt.ring.min < S.Bolt.ring.max, true, "ring")
	eq(2 * S.Bolt.flicker < S.Bolt.hold, true, "the flicker inside the hold")
	local F = WeatherConfig.Flash
	eq(F.second < F.duration and F.calmScale < 1, true, "flash")
	local M = WeatherConfig.Mist
	eq(M.hold < M.clearBy and M.clearBy <= 1, true, "mist window")
	for name in WeatherConfig.Attributes do
		eq((SkyNames.Attr :: any)[name], name, "SkyNames.Attr." .. name)
	end
end)

-- the tests' own day for the misty dawn: night from 0, Dawn at 400, Sunrise at 500 and a 300 s morning, a 1000 s
-- cycle; and their own rain fades
local DAY_PERIOD, NIGHT_AT = 1000, 50
local KEY_AT = { Night = 0, Dawn = 400, Sunrise = 500 }
local MORNING = 300
local IN_S, OUT_S = 40, 50
local TOL = 1e-6

test("the rain's fades: up over inS, down over outS, and a stop or rise carries on from the level shown", function()
	near(RainFade.level(nil, nil, 10, IN_S, OUT_S), 0, "no shower")
	near(RainFade.level(0, nil, IN_S / 2, IN_S, OUT_S), 0.5, "half way in")
	near(RainFade.level(0, nil, 1e6, IN_S, OUT_S), 1, "a staff shower never ends")
	near(RainFade.level(0, 100, 100 + OUT_S / 2, IN_S, OUT_S), 0.5, "half way out")
	local s, e = RainFade.stop(0.4, 1000, IN_S, OUT_S)
	near(RainFade.level(s, e, 1000, IN_S, OUT_S), 0.4, "a stop starts from the level shown")
	near(RainFade.level(s, e, 1000 + 0.4 * OUT_S, IN_S, OUT_S), 0, "and is dry at outS's pace")
	near(RainFade.level(RainFade.rise(0.4, 1000, IN_S), nil, 1000, IN_S, OUT_S), 0.4, "a rise starts from it")
end)

test("the fog follows the dawn's weight at most at the rain's fade pace", function()
	eq(DawnMist.toward(nil, 0.7, 5, IN_S, OUT_S), 0.7, "a first look shows the weight")
	near(DawnMist.toward(0, 1, IN_S / 4, IN_S, OUT_S), 0.25, "up at 1/inS")
	near(DawnMist.toward(1, 0, OUT_S / 4, IN_S, OUT_S), 0.75, "down at 1/outS")
	eq(DawnMist.toward(0.5, 0.52, 10, IN_S, OUT_S), 0.52, "never past the weight")
	eq(DawnMist.toward(0.5, 0.2, -3, IN_S, OUT_S), 0.5, "no step back in time")
	-- the dawn's own rise and clear, slower than the fades, pass unchanged
	local marks = assert(DawnMist.marks(KEY_AT, MORNING, WeatherConfig.Mist))
	local shown: number? = nil
	for t = marks.rise - 5, marks.clear + 5, 0.1 do
		local fog = DawnMist.toward(shown, DawnMist.weight(t, marks), 0.1, IN_S, OUT_S)
		near(fog, DawnMist.weight(t, marks), "the dawn at " .. t)
		shown = fog
	end
end)

test("Cycle from a held stormy night: no clock jump, no dawn fog, the storm fades at its pace", function()
	local marks = assert(DawnMist.marks(KEY_AT, MORNING, WeatherConfig.Mist))
	local start = SEED
	-- held at Night while the shared clock runs on to Sunrise, where the dawn's fog is full (the night armed it)
	local now = start + 4 * DAY_PERIOD + KEY_AT.Sunrise
	local held = { [SkyNames.Attr.CycleStart] = start, [SkyNames.Attr.HoldAt] = NIGHT_AT }
	local before = assert(SkyClock.skyAt(held, DAY_PERIOD, now))
	local clockAt = assert(SkyClock.skyAt({ [SkyNames.Attr.CycleStart] = start }, DAY_PERIOD, now))
	eq(DawnMist.weight(clockAt, marks), 1, "the clock's own place is the dawn's full fog")
	local cycling = { [SkyNames.Attr.CycleStart] = SkyClock.resume(start, NIGHT_AT, now, DAY_PERIOD) }
	local after = assert(SkyClock.skyAt(cycling, DAY_PERIOD, now))
	eq(math.abs(after - before) < TOL, true, "the time shown is the same (" .. before .. ", " .. after .. ")")
	eq(DawnMist.weight(after, marks), 0, "no dawn fog in the night")
	-- the fog shown eases to the new place's (none) at the fades' pace, never held
	local fog = DawnMist.toward(0, DawnMist.weight(after, marks), 1, IN_S, OUT_S)
	eq(fog, 0, "no fog after the cue")
	-- the storm cue still on: its rain stays full, as it should
	local s = now - 3 * IN_S
	near(RainFade.level(s, nil, now + 600, IN_S, OUT_S), 1, "the storm holds while its cue is on")
	-- the storm cue back to Auto in the night with no shower planned: down from full over outS, never held
	local s2, e2 = RainFade.stop(RainFade.level(s, nil, now, IN_S, OUT_S), now, IN_S, OUT_S)
	near(RainFade.level(s2, e2, now, IN_S, OUT_S), 1, "from the level shown")
	near(RainFade.level(s2, e2, now + OUT_S / 2, IN_S, OUT_S), 0.5, "half way at outS / 2")
	near(RainFade.level(s2, e2, now + OUT_S, IN_S, OUT_S), 0, "dry at outS")
end)

test("the mist is a third of its full strength, from one factor", function()
	local M = WeatherConfig.Mist
	for prop, full in M.Full do
		near(M.Shift.Atmosphere[prop], full * M.strength, "shift " .. prop)
	end
	near(M.strength, 1 / 3, "a light mist")
end)

test("the mist never adds to a shower still falling", function()
	near(DawnMist.clearOf(0.8, 0), 0.8, "dry")
	near(DawnMist.clearOf(0.8, 0.25), 0.6, "a fading shower")
	near(DawnMist.clearOf(0.8, 1), 0, "full rain")
	near(DawnMist.clearOf(0.8, 3), 0, "clamped")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
