--!strict
-- Offline test of the DJs' on-air swap's new-track rule (studio/club/DjOnAirChange.luau), as ClubLifeMusic's drop tick runs it:
-- the real CueClock reads the deck on air, DjOnAirChange filters its change and the real DjMix puts the other player on air.
-- While the zone is handed to a player DJ's decks a backward move by the same key (a hot cue jumping back, a CUE return, a loop
-- wrap) keeps the player on air and its mix's end, and a new key swaps it; the house's restart of the same track still swaps
-- it. The seek jump is the test's own, so the expectations don't move when Kit is tuned. Each test names the failure it
-- catches. Run from the repo root:
--     luau studio/club/tests/djonairchange.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CueClock = require("../CueClock")
local DjMix = require("../DjMix")
local DjOnAirChange = require("../DjOnAirChange")

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(what .. ": got " .. tostring(a) .. ", wanted " .. tostring(b), 2)
	end
end

local SEEK_JUMP = 1 -- the test's cue clock tolerance, seconds
local TICK = 0.25 -- the test's tick, server seconds
local MIX_SECONDS = 32 -- the test's mix length, song seconds
local NAMES = { OnAir = "On", MixEnd = "End" }
local NO_CUES: { CueClock.Cue } = {}

type Run = { clock: CueClock.Clock, mix: DjMix.Mix, written: { [string]: string | number }, now: number }

local function fresh(): Run
	local written: { [string]: string | number } = {}
	local mix = DjMix.new({
		players = { "A", "B" },
		onAir = "A",
		names = NAMES,
		set = function(name: string, value: string | number)
			written[name] = value
		end,
	})
	return { clock = CueClock.new(), mix = mix, written = written, now = 0 }
end

-- one drop tick at the deck's key and position, as ClubLifeMusic's: the clock's track before the step, the filtered change
local function tick(run: Run, key: string, pos: number, handed: boolean)
	run.now += TICK
	local last = run.clock.track
	local _, change = CueClock.step(run.clock, key, pos, run.now, false, NO_CUES, SEEK_JUMP, 1)
	DjMix.step(run.mix, DjOnAirChange.of(change, last, key, handed), 0, false)
end

test(
	"a handed deck jumping back in its track keeps the player on air (catches a hot cue read as a new track)",
	function()
		local run = fresh()
		tick(run, "Song", 60, true)
		tick(run, "Song", 60 + TICK, true)
		eq(run.written.On, "A", "joined")
		tick(run, "Song", 12, true) -- a hot cue, a CUE return or a loop wrap: back past the seek jump
		eq(run.written.On, "A", "the same key moving back")
		tick(run, "Song", 12 + TICK, true)
		eq(run.written.On, "A", "and playing on")
	end
)

test("a handed deck's new key swaps the player on air (catches a real track change lost)", function()
	local run = fresh()
	tick(run, "Song", 60, true)
	tick(run, "Other", 0, true)
	eq(run.written.On, "B", "a new key")
	tick(run, "Song", 90, true)
	eq(run.written.On, "A", "and back on the next key")
end)

test("the house restarting the same track still swaps (catches the house's rule changed)", function()
	local run = fresh()
	tick(run, "Song", 60, false)
	tick(run, "Song", 0, false)
	eq(run.written.On, "B", "the same key started again")
	eq(DjOnAirChange.of(nil, "Song", "Song", true), nil, "no change stays none")
	eq(DjOnAirChange.of(CueClock.CHANGE.JOIN, nil, "Song", true), CueClock.CHANGE.JOIN, "a join passes")
end)

test("a handed deck's hot cue republishes no mix's end (catches DjMixEnd moved by a jump)", function()
	local run = fresh()
	-- one drop tick as ClubLifeMusic's, the mix's end published when due: the deck's start is now minus its place
	local function tickEnd(key: string, pos: number)
		run.now += TICK
		local last = run.clock.track
		local _, change = CueClock.step(run.clock, key, pos, run.now, false, NO_CUES, SEEK_JUMP, 1)
		local start = run.now - pos
		if DjMix.step(run.mix, DjOnAirChange.of(change, last, key, true), start, false, true) then
			DjMix.publishEnd(run.mix, start, MIX_SECONDS)
		end
	end
	tickEnd("Song", 60)
	local mixEnd = run.written.End
	eq(mixEnd, run.now - 60 + MIX_SECONDS, "published on the first tick")
	tickEnd("Song", 12)
	eq(run.written.End, mixEnd, "kept after the jump back")
	eq(run.written.On, "A", "and the same player on air")
	tickEnd("Other", 0)
	eq(run.written.End, run.now + MIX_SECONDS, "a new key publishes its own")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("djonairchange: " .. failed .. " failed")
end
