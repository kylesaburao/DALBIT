-- Offline tests for the server's cue clock (the pure module studio/club/CueClock.luau): the cues each tick's window
-- takes, a cue exactly on a tick, a track change, a restart, a seek and the pause. Run from the repo root:
--     luau studio/club/tests/cueclock.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The maps and the
-- seek jump are the tests' own, so the expectations don't move when Kit is tuned.
local CueClock = require("../CueClock")
local ClubCues = require("../client/ClubCues")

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

local JUMP = 0.5 -- the tests' seek jump
local MAP = (ClubCues.parse("0 build, 2 drop, 4 break, 6 drop peak, 10 burst"))

-- the times of a step's cues, as "t kind" joined
local function got(cues)
	local out = {}
	for _, c in cues do
		table.insert(out, c.t .. " " .. c.kind .. (if c.peak then " peak" else ""))
	end
	return table.concat(out, ",")
end

test("a track from its start: the window opens at 0, then runs tick to tick", function()
	local c = CueClock.new()
	local cues, change = CueClock.step(c, "A", 0.1, 100.1, false, MAP, JUMP)
	eq(change, "join", "first change")
	eq(got(cues), "0 build", "first tick")
	cues, change = CueClock.step(c, "A", 1.9, 101.9, false, MAP, JUMP)
	eq(change, nil, "no change")
	eq(got(cues), "", "nothing yet")
	cues = CueClock.step(c, "A", 6.2, 106.2, false, MAP, JUMP)
	-- a long tick (4.3 s of position over 4.3 s of clock) is no seek: every cue it passed fires
	eq(got(cues), "2 drop,4 break,6 drop peak", "a long tick")
end)

test("each cue once, in order, the peak flag carried", function()
	local c = CueClock.new()
	CueClock.step(c, "A", 0, 100, false, MAP, JUMP)
	local seen = {}
	for i = 1, 60 do
		local t = i * 0.2
		for _, cue in (CueClock.step(c, "A", t, 100 + t, false, MAP, JUMP)) do
			table.insert(seen, cue)
		end
	end
	eq(got(seen), "2 drop,4 break,6 drop peak,10 burst", "all")
end)

test("a cue exactly on a tick fires on that tick and not the next", function()
	local c = CueClock.new()
	CueClock.step(c, "A", 1, 101, false, MAP, JUMP)
	eq(got((CueClock.step(c, "A", 2, 102, false, MAP, JUMP))), "2 drop", "on 2")
	eq(got((CueClock.step(c, "A", 2.2, 102.2, false, MAP, JUMP))), "", "after 2")
end)

test("joining mid-track skips what has passed", function()
	local c = CueClock.new()
	local cues, change = CueClock.step(c, "A", 5, 100, false, MAP, JUMP)
	eq(change, "join", "change")
	eq(got(cues), "", "skipped")
	eq(got((CueClock.step(c, "A", 6, 101, false, MAP, JUMP))), "6 drop peak", "the next")
end)

test("a track change resets: the new track's window opens at its start", function()
	local c = CueClock.new()
	CueClock.step(c, "A", 9, 100, false, MAP, JUMP)
	local cues, change = CueClock.step(c, "B", 0.2, 100.2, false, MAP, JUMP)
	eq(change, "new", "change")
	eq(got(cues), "0 build", "B from 0")
	-- the same key started again is a change too
	CueClock.step(c, "B", 7, 107, false, MAP, JUMP)
	cues, change = CueClock.step(c, "B", 0.1, 107.2, false, MAP, JUMP)
	eq(change, "new", "restart")
	eq(got(cues), "0 build", "restart from 0")
end)

test("a seek skips the cues it passes", function()
	local c = CueClock.new()
	CueClock.step(c, "A", 1, 100, false, MAP, JUMP)
	local cues, change = CueClock.step(c, "A", 7, 100.2, false, MAP, JUMP)
	eq(change, nil, "a forward seek is no change")
	eq(got(cues), "", "passed cues skipped")
	eq(got((CueClock.step(c, "A", 10, 103.2, false, MAP, JUMP))), "10 burst", "then on")
end)

test("paused, nothing fires; the resume carries on from where it held", function()
	local c = CueClock.new()
	CueClock.step(c, "A", 1.5, 100, false, MAP, JUMP)
	-- PausedAt 1.8: the position holds while the server clock runs on
	eq(got((CueClock.step(c, "A", 1.8, 100.3, true, MAP, JUMP))), "", "pausing")
	local cues, change = CueClock.step(c, "A", 1.8, 160, true, MAP, JUMP)
	eq(change, nil, "a long pause is no change")
	eq(got(cues), "", "held")
	-- resumed: a new TrackStart that far back, so the position runs on from 1.8
	eq(got((CueClock.step(c, "A", 2.0, 160.2, false, MAP, JUMP))), "2 drop", "resumed")
end)

test("an empty map fires nothing", function()
	local c = CueClock.new()
	local empty = (ClubCues.parse(""))
	for i = 0, 20 do
		eq(#(CueClock.step(c, "E", i, 100 + i, false, empty, JUMP)), 0, "tick " .. i)
	end
end)

-- a deck off its own tempo (a player DJ's: song seconds per server second); the tests' own, above any reach a seek jump
-- would forgive over the long tick below
local FAST = 1.25

test("at a deck's speed a long tick is no seek: every cue it passed fires", function()
	local c = CueClock.new()
	CueClock.step(c, "A", 0.1, 100, false, MAP, JUMP, FAST)
	-- 4 s of clock at FAST is 5 s of song: 1 s past where speed 1 puts it, twice the seek jump
	local cues, change = CueClock.step(c, "A", 0.1 + 4 * FAST, 104, false, MAP, JUMP, FAST)
	eq(change, nil, "no change")
	eq(got(cues), "2 drop,4 break", "the long tick at speed")
end)

test("without the speed the same drift reads as a seek and skips (what speed nil assumes: 1)", function()
	local c = CueClock.new()
	CueClock.step(c, "A", 0.1, 100, false, MAP, JUMP)
	eq(got((CueClock.step(c, "A", 0.1 + 4 * FAST, 104, false, MAP, JUMP))), "", "skipped as a seek")
	local same = CueClock.new()
	CueClock.step(same, "A", 0.1, 100, false, MAP, JUMP, 1)
	eq(got((CueClock.step(same, "A", 0.1 + 4 * FAST, 104, false, MAP, JUMP, 1))), "", "speed 1 is speed nil")
end)

test("at a deck's speed a real seek still skips, and the pause still holds", function()
	local c = CueClock.new()
	CueClock.step(c, "A", 0.1, 100, false, MAP, JUMP, FAST)
	eq(got((CueClock.step(c, "A", 7, 100.2, false, MAP, JUMP, FAST))), "", "a seek forward at speed")
	eq(got((CueClock.step(c, "A", 7.2, 100.36, false, MAP, JUMP, FAST))), "", "on from the seek, no cue in the window")
	eq(got((CueClock.step(c, "A", 7.2, 130, true, MAP, JUMP, FAST))), "", "paused at speed")
	eq(got((CueClock.step(c, "A", 10.0, 132.24, false, MAP, JUMP, FAST))), "10 burst", "resumed at speed")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " cue clock test(s) failed: " .. table.concat(failed, "; "))
end
