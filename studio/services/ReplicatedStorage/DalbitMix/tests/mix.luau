--!strict
-- Offline tests for MIX's pure rules (MixRules over MixConfig and MixNames). Each test names the failure it catches. The
-- tracks are synthetic grids (bpm and a first beat), so no club code or Kit runs; every window, point and gain is
-- read from MixConfig, and the periods and times are worked from them. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixRules = require("../MixRules")

type MixTrack = MixRules.MixTrack
type Timing = MixRules.Timing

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

local BPM = 120 -- the tests' tempo
local BAR = 4 -- the tests' beats per bar
local PHRASE = 32 -- the tests' beats per phrase
local FIRST_BEAT = 0.3 -- the tests' grid zero, in song seconds
local P = MixRules.period(BPM)
local TIMING: Timing = { nextLead = 20, padSeconds = 4, barBeats = BAR }

local function makeTrack(length: number): MixTrack
	local phrases = {}
	local t = FIRST_BEAT
	while t < length do
		table.insert(phrases, t)
		t += PHRASE * P
	end
	return {
		bpm = BPM,
		length = length,
		phrases = phrases,
		beatsAt = function(seconds: number): number?
			return (seconds - FIRST_BEAT) / P
		end,
		timeAt = function(beats: number): number?
			return FIRST_BEAT + beats * P
		end,
	}
end

local Tap, Drop, Rating, Reject = MixNames.Tap, MixNames.Drop, MixNames.Rating, MixNames.Reject

test("period is 60 over bpm", function()
	check(near(MixRules.period(BPM), 0.5), "120 bpm is 0.5 s")
end)

test("target is the last phrase far enough before NEXT, not the last phrase", function()
	local track = makeTrack(200)
	local target = MixRules.target(track, TIMING)
	check(target ~= nil, "a 200 s track has a target")
	local latest = track.length - TIMING.nextLead - MixConfig.Target.BarsBeforeNext * BAR * P
	check((target :: number) <= latest, "target is a bar before the NEXT pick")
	for _, start in track.phrases do
		if start <= latest then
			check((target :: number) >= start, "no later eligible phrase was skipped")
		end
	end
end)

test("a track too short for the row and riser has no window", function()
	check(MixRules.target(makeTrack(30), TIMING) == nil, "30 s track: no target")
end)

test("a phrase whose tap row would open before the song starts is not the target", function()
	local track = makeTrack(200)
	local early = MixRules.rowStart(track, track.phrases[1], TIMING)
	check(early < 0, "the first phrase's row opens before 0")
	check(MixRules.target(track, TIMING) ~= track.phrases[1], "the first phrase is skipped")
end)

test("riser and tap row are placed from the target", function()
	local track = makeTrack(200)
	check(near(MixRules.riserAt(100, TIMING), 100 - TIMING.padSeconds), "riser a pad before the drop")
	check(
		near(MixRules.rowStart(track, 100, TIMING), 100 - TIMING.padSeconds - MixConfig.Tap.RowBeats * P),
		"row opens RowBeats before the riser"
	)
end)

test("tapOffset is signed from the nearest beat, early negative", function()
	local track = makeTrack(200)
	local late = MixRules.tapOffset(track, FIRST_BEAT + 10 * P + 0.05)
	local early = MixRules.tapOffset(track, FIRST_BEAT + 10 * P - 0.05)
	check(late ~= nil and near(late, 0.05), "late is positive")
	check(early ~= nil and near(early, -0.05), "early is negative")
	local nearNext = MixRules.tapOffset(track, FIRST_BEAT + 10 * P + 0.45)
	check(nearNext ~= nil and near(nearNext, -0.05), "past half a period snaps to the next beat")
end)

test("tapOffset is nil off the grid", function()
	local track = makeTrack(200)
	track.beatsAt = function(_: number): number?
		return nil
	end
	check(MixRules.tapOffset(track, 5) == nil, "no beats, no offset")
end)

test("tap grades split at the config fractions", function()
	check(MixRules.gradeTap(0, P) == Tap.On, "dead on")
	check(MixRules.gradeTap(MixConfig.Tap.OnFraction * P, P) == Tap.On, "the ON edge is ON")
	check(MixRules.gradeTap(-MixConfig.Tap.OnFraction * P * 1.01, P) == Tap.Close, "just early of ON is CLOSE")
	check(MixRules.gradeTap(MixConfig.Tap.CloseFraction * P, P) == Tap.Close, "the CLOSE edge is CLOSE")
	check(MixRules.gradeTap(MixConfig.Tap.CloseFraction * P * 1.01, P) == Tap.Miss, "beyond CLOSE is MISS")
end)

test("windows scale with the period, not fixed seconds", function()
	local slowP = MixRules.period(BPM / 2)
	local offset = MixConfig.Tap.OnFraction * P * 1.5
	check(MixRules.gradeTap(offset, P) == Tap.Close, "at the fast tempo this is CLOSE")
	check(MixRules.gradeTap(offset, slowP) == Tap.On, "at half the tempo the same offset is ON")
end)

test("drop grades are measured from the riser moment", function()
	local target = 100
	local at = MixRules.riserAt(target, TIMING)
	local grade, err = MixRules.gradeDrop(at, target, TIMING, P)
	check(grade == Drop.Clean and near(err, 0), "exact press is CLEAN")
	grade, err = MixRules.gradeDrop(at - MixConfig.Drop.CleanFraction * P * 1.01, target, TIMING, P)
	check(grade == Drop.Near and err < 0, "early beyond CLEAN is NEAR and negative")
	grade = MixRules.gradeDrop(at + MixConfig.Drop.NearFraction * P * 1.01, target, TIMING, P)
	check(grade == Drop.Missed, "late beyond NEAR is MISSED")
	grade = MixRules.gradeDrop(target, target, TIMING, P)
	check(grade == Drop.Missed, "pressing at the drop itself, a pad late, is MISSED")
end)

local function taps(good: number, total: number): { MixNames.TapGrade }
	local list: { MixNames.TapGrade } = {}
	for i = 1, total do
		table.insert(list, if i <= good then Tap.Close else Tap.Miss)
	end
	return list
end

test("a good row needs RowGood CLOSE-or-better taps, ON counts", function()
	check(MixRules.rowGood(taps(MixConfig.Tap.RowGood, MixConfig.Tap.RowTaps)), "exactly enough is good")
	check(not MixRules.rowGood(taps(MixConfig.Tap.RowGood - 1, MixConfig.Tap.RowTaps)), "one short is not")
	local onTaps: { MixNames.TapGrade } = {}
	for _ = 1, MixConfig.Tap.RowGood do
		table.insert(onTaps, Tap.On)
	end
	check(MixRules.rowGood(onTaps), "ON taps count as good")
end)

test("track points add the row and the drop, 0 to MaxPoints", function()
	local good = taps(MixConfig.Tap.RowTaps, MixConfig.Tap.RowTaps)
	local bad = taps(0, MixConfig.Tap.RowTaps)
	check(MixRules.trackPoints(good, Drop.Clean) == MixConfig.Track.MaxPoints, "a perfect track is the maximum")
	check(MixRules.trackPoints(good, Drop.Near) == MixConfig.Tap.RowPoints + MixConfig.Drop.NearPoints, "row and NEAR")
	check(MixRules.trackPoints(bad, Drop.Clean) == MixConfig.Drop.CleanPoints, "drop alone")
	check(MixRules.trackPoints(bad, Drop.Missed) == 0, "nothing")
	check(MixRules.trackPoints({}, nil) == 0, "an unmixed track scores 0")
end)

test("set rating thresholds", function()
	local function rate(total: number): string?
		local points = {}
		local left = total
		for _ = 1, MixConfig.Set.Tracks do
			local p = math.min(left, MixConfig.Track.MaxPoints)
			table.insert(points, p)
			left -= p
		end
		return MixRules.rateSet(points)
	end
	check(rate(MixConfig.Set.GoodAt - 1) == nil, "under GOOD is unrated")
	check(rate(MixConfig.Set.GoodAt) == Rating.Good, "GOOD at its threshold")
	check(rate(MixConfig.Set.GreatAt - 1) == Rating.Good, "just under GREAT is GOOD")
	check(rate(MixConfig.Set.GreatAt) == Rating.Great, "GREAT at its threshold")
	check(rate(MixConfig.Set.LegendaryAt - 1) == Rating.Great, "just under LEGENDARY is GREAT")
	check(rate(MixConfig.Set.LegendaryAt) == Rating.Legendary, "LEGENDARY at the maximum")
end)

test("only a full set of Tracks is rated", function()
	check(MixRules.rateSet({ 3, 3, 3 }) == nil, "three tracks: not rated")
	check(MixRules.rateSet({ 3, 3, 3, 3, 3 }) == nil, "five tracks: not a set")
end)

test("a perfect set is every track at the track maximum", function()
	check(MixConfig.Set.LegendaryAt == MixConfig.Set.Tracks * MixConfig.Track.MaxPoints, "LEGENDARY is all perfect")
end)

test("crowd gains per drop and row, capped at Max", function()
	local c = MixConfig.Crowd
	check(near(MixRules.crowdAfterTrack(0, Drop.Clean, false), c.CleanGain), "CLEAN")
	check(near(MixRules.crowdAfterTrack(0, Drop.Near, false), c.NearGain), "NEAR")
	check(near(MixRules.crowdAfterTrack(0, Drop.Missed, true), c.RowGain), "a good row alone")
	check(near(MixRules.crowdAfterTrack(0, Drop.Clean, true), c.CleanGain + c.RowGain), "both")
	check(MixRules.crowdAfterTrack(0.9, Drop.Clean, true) == c.Max, "never over Max")
	check(MixRules.crowdAfterTrack(0.2, nil, false) == 0.2, "an unmixed track adds nothing")
end)

test("crowd eases down by the rate and never below Min", function()
	local c = MixConfig.Crowd
	check(near(MixRules.crowdEase(0.5, 2), 0.5 - 2 * c.EasePerSecond), "two seconds of easing")
	check(MixRules.crowdEase(0.01, 100) == c.Min, "floor")
	check(MixRules.crowdEase(0.5, -3) == 0.5, "negative time never raises the level")
end)

test("a plausible report passes", function()
	local ok, why = MixRules.checkReport({ trackStart = 12, offsetsMs = { -40, 10, 200 } }, 5, P)
	check(ok and why == nil, "accepted")
	ok = MixRules.checkReport({ trackStart = 12, offsetsMs = {} }, nil, P)
	check(ok, "no taps and no earlier report is fine")
end)

test("a second report for one track start is a duplicate", function()
	local ok, why = MixRules.checkReport({ trackStart = 12, offsetsMs = {} }, 12, P)
	check(not ok and why == Reject.Duplicate, "same start refused")
end)

test("more than MaxOffsets is refused", function()
	local offsets = {}
	for _ = 1, MixConfig.Report.MaxOffsets + 1 do
		table.insert(offsets, 0)
	end
	local ok, why = MixRules.checkReport({ trackStart = 1, offsetsMs = offsets }, nil, P)
	check(not ok and why == Reject.TooMany, "9 offsets refused")
	table.remove(offsets)
	check((MixRules.checkReport({ trackStart = 1, offsetsMs = offsets }, nil, P)), "8 offsets pass")
end)

test("an offset beyond one period is refused, at the edge it passes", function()
	local limit = MixConfig.Report.OffsetFraction * P * MixConfig.Report.MsPerSecond
	local ok, why = MixRules.checkReport({ trackStart = 1, offsetsMs = { limit + 1 } }, nil, P)
	check(not ok and why == Reject.OutOfRange, "over the limit")
	ok, why = MixRules.checkReport({ trackStart = 1, offsetsMs = { -limit - 1 } }, nil, P)
	check(not ok and why == Reject.OutOfRange, "under the negative limit")
	check((MixRules.checkReport({ trackStart = 1, offsetsMs = { limit, -limit } }, nil, P)), "the edges pass")
end)

test("a malformed report is refused, never thrown on", function()
	local bad: { unknown } = {
		"x",
		7,
		{},
		{ trackStart = "a", offsetsMs = {} },
		{ trackStart = 1 },
		{ trackStart = 1, offsetsMs = { "a" } },
		{ trackStart = 1, offsetsMs = { 0 / 0 } },
		{ trackStart = math.huge, offsetsMs = {} },
		{ trackStart = 1, offsetsMs = { math.huge } },
	}
	for i, r in bad do
		local ok, why = MixRules.checkReport(r, nil, P)
		check(not ok and why == Reject.Shape, "report " .. i .. " is refused as malformed")
	end
end)

test("landed: a press lands when its drop is within tolerance of a phrase start, as JobRules.dropLanded", function()
	local phrases = { 10, 26, 42 }
	local pad = 4
	local tol = 0.5
	check(MixRules.landed(phrases, 26 - pad, pad, tol), "exactly on a phrase")
	check(MixRules.landed(phrases, 26 - pad + tol, pad, tol), "late by the tolerance lands")
	check(MixRules.landed(phrases, 26 - pad - tol, pad, tol), "early by the tolerance lands")
	check(not MixRules.landed(phrases, 26 - pad + tol + 0.01, pad, tol), "just past the tolerance misses")
	check(not MixRules.landed({}, 5, pad, tol), "no phrases never lands")
end)

test("rating reach: GOOD stays with the DJ, GREAT and LEGENDARY go to the zone and count", function()
	check(not MixRules.reachesZone(MixNames.Rating.Good), "GOOD to the DJ only")
	check(MixRules.reachesZone(MixNames.Rating.Great) and MixRules.reachesZone(MixNames.Rating.Legendary), "zone")
	check(not MixRules.countsGreat(MixNames.Rating.Good), "GOOD is no great set")
	check(MixRules.countsGreat(MixNames.Rating.Great) and MixRules.countsGreat(MixNames.Rating.Legendary), "counts")
end)

test("words: the name in upper case and the rating", function()
	check(MixRules.words("Yuna", MixNames.Rating.Great) == "YUNA PLAYED A GREAT SET", "great")
	check(MixRules.words("a", MixNames.Rating.Legendary) == "A PLAYED A LEGENDARY SET", "legendary")
end)

test("gradeDropError: the drop windows, as shares of the period", function()
	local clean = MixConfig.Drop.CleanFraction * P
	local nearEdge = MixConfig.Drop.NearFraction * P
	check(MixRules.gradeDropError(0, P) == MixNames.Drop.Clean, "exact")
	check(MixRules.gradeDropError(-clean, P) == MixNames.Drop.Clean, "early edge")
	check(MixRules.gradeDropError(clean + 0.001, P) == MixNames.Drop.Near, "just past clean")
	check(MixRules.gradeDropError(nearEdge, P) == MixNames.Drop.Near, "nearEdge edge")
	check(MixRules.gradeDropError(nearEdge + 0.001, P) == MixNames.Drop.Missed, "past nearEdge")
end)

test("a report's dropMs must be a finite number when present", function()
	check((MixRules.checkReport({ trackStart = 1, offsetsMs = {}, dropMs = 5000 }, nil, P)), "any size passes")
	local ok, why = MixRules.checkReport({ trackStart = 1, offsetsMs = {}, dropMs = "x" }, nil, P)
	check(not ok and why == Reject.Shape, "text refused")
	ok, why = MixRules.checkReport({ trackStart = 1, offsetsMs = {}, dropMs = 0 / 0 }, nil, P)
	check(not ok and why == Reject.Shape, "NaN refused")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("FAIL " .. table.concat(failed, ", "))
end
