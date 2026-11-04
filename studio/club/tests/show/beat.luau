--!strict
-- Offline tests for the room's canonical beat clock (studio/club/client/Show/Beat.luau): every BeatSample field at
-- chosen times over a hand-built analysis (non-uniform knots, downbeats every 4 beats, phrases every 32), before,
-- inside and after the map, plus the build failures and the non-finite sample. Run from the repo root:
--     luau studio/club/tests/show/beat.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The analysis uses
-- the tests' own small values, so the expectations don't move when a venue is tuned.
local Beat = require("../../client/Show/Beat")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local RoomTypes = require("../../client/Show/RoomTypes")

type TrackAnalysis = ShowTypes.TrackAnalysis
type BeatClock = RoomTypes.BeatClock
type BeatSample = RoomTypes.BeatSample

local TOLERANCE = 1e-9
-- the test track: beats 0 to LAST_BEAT, SLOW seconds a beat up to beat SWITCH, FAST after
local LAST_BEAT = 64
local SWITCH = 16
local SLOW = 0.5
local FAST = 0.6
local PER_BAR = 4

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

local function near(a: number, b: number, what: string)
	if not (math.abs(a - b) <= TOLERANCE) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function timeOfBeat(b: number): number
	if b <= SWITCH then
		return SLOW * b
	end
	return SLOW * SWITCH + FAST * (b - SWITCH)
end

local function analysis(downbeats: { number }?, phrases: { number }?): TrackAnalysis
	local beats = {}
	for b = 0, LAST_BEAT do
		table.insert(beats, timeOfBeat(b))
	end
	local bars = {}
	for b = PER_BAR, LAST_BEAT, PER_BAR do
		table.insert(bars, b)
	end
	return {
		key = "beat-test",
		revision = 1,
		duration = timeOfBeat(LAST_BEAT),
		beats = beats,
		firstBeat = 0,
		downbeats = if downbeats ~= nil then downbeats else bars,
		phrases = if phrases ~= nil then phrases else { 8, 40 },
		sections = {},
		curves = {},
		missing = {},
	}
end

local function clock(): BeatClock
	local outcome = Beat.build(analysis(nil, nil), PER_BAR)
	if not outcome.ok then
		error("build failed: " .. outcome.reason)
	end
	return outcome.value
end

local function expectSample(c: BeatClock, t: number, want: { [string]: number })
	local s = Beat.newSample()
	if not Beat.sample(c, t, s) then
		error("sample returned false at " .. t)
	end
	local got: { [string]: number } = {
		beat = s.beat,
		beatIndex = s.beatIndex,
		phase = s.phase,
		bar = s.bar,
		beatInBar = s.beatInBar,
		barPhase = s.barPhase,
		period = s.period,
		phrase = s.phrase,
	}
	for field, value in want do
		near(got[field], value, string.format("t=%g %s", t, field))
	end
end

test("before the map holds at the first beat and counts back from the first downbeat", function()
	expectSample(clock(), -1, {
		beat = 0,
		beatIndex = 0,
		phase = 0,
		bar = 0,
		beatInBar = 0,
		barPhase = 0,
		period = SLOW,
		phrase = 0,
	})
end)

test("before the first downbeat the bar fields count back modulo the bar", function()
	-- beat 2.5: 1.5 beats before the downbeat at 4, so beat 2 of the bar counted back
	expectSample(clock(), timeOfBeat(2.5), {
		beat = 2.5,
		beatIndex = 2,
		phase = 0.5,
		bar = 0,
		beatInBar = 2,
		barPhase = 2.5 / PER_BAR,
		period = SLOW,
		phrase = 0,
	})
end)

test("inside the map every field reads its segment, bar and phrase", function()
	expectSample(clock(), timeOfBeat(20.3), {
		beat = 20.3,
		beatIndex = 20,
		phase = 0.3,
		bar = 5,
		beatInBar = 0,
		barPhase = 0.3 / PER_BAR,
		period = FAST,
		phrase = 1,
	})
	expectSample(clock(), timeOfBeat(43.75), {
		beat = 43.75,
		beatIndex = 43,
		phase = 0.75,
		bar = 10,
		beatInBar = 3,
		barPhase = 3.75 / PER_BAR,
		period = FAST,
		phrase = 2,
	})
end)

test("a knot and a downbeat exactly", function()
	expectSample(clock(), timeOfBeat(8), {
		beat = 8,
		beatIndex = 8,
		phase = 0,
		bar = 2,
		beatInBar = 0,
		barPhase = 0,
		period = SLOW,
		phrase = 1,
	})
end)

test("after the map holds at the last beat with the last segment's period", function()
	expectSample(clock(), 1000, {
		beat = LAST_BEAT,
		beatIndex = LAST_BEAT,
		phase = 0,
		bar = LAST_BEAT / PER_BAR,
		beatInBar = 0,
		barPhase = 0,
		period = FAST,
		phrase = 2,
	})
end)

test("with no downbeats or phrases the bar counts from the first beat and phrase is 0", function()
	local outcome = Beat.build(analysis({}, {}), PER_BAR)
	if not outcome.ok then
		error("build failed")
	end
	expectSample(outcome.value, timeOfBeat(5.5), { bar = 0, beatInBar = 1, barPhase = 1.5 / PER_BAR, phrase = 0 })
end)

test("a non-finite time returns false and leaves the sample unchanged", function()
	local c = clock()
	local s = Beat.newSample()
	Beat.sample(c, timeOfBeat(20.3), s)
	local before = s.beat
	for _, t in { 0 / 0, math.huge, -math.huge } do
		if Beat.sample(c, t, s) then
			error("sample accepted a non-finite time")
		end
	end
	near(s.beat, before, "unchanged beat")
end)

test("build rejects a bad bar length, downbeats or phrases", function()
	local cases: { { a: TrackAnalysis, perBar: number } } = {
		{ a = analysis(nil, nil), perBar = 0 },
		{ a = analysis(nil, nil), perBar = 2.5 },
		{ a = analysis(nil, nil), perBar = 0 / 0 },
		{ a = analysis({ 4, 0 / 0 }, nil), perBar = PER_BAR },
		{ a = analysis({ 8, 4 }, nil), perBar = PER_BAR },
		{ a = analysis(nil, { 8, 8 }), perBar = PER_BAR },
	}
	for i, case in cases do
		local outcome = Beat.build(case.a, case.perBar)
		if outcome.ok or outcome.reason ~= ShowNames.Reason.InvalidInput then
			error("case " .. i .. " was not rejected as invalid input")
		end
	end
end)

test("the clock and the module are frozen", function()
	local c = clock()
	if
		not (table.isfrozen(Beat) and table.isfrozen(c) and table.isfrozen(c.downbeats) and table.isfrozen(c.phrases))
	then
		error("not frozen")
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " beat test(s) failed: " .. table.concat(failed, "; "))
end
