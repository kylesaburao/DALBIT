--!strict
-- Offline tests for the generated track analyses (studio/club/client/Show/TrackData.luau, written by
-- docs/detail-notes/show-control/tools/track_analysis.py): every key a show venue plays has one, BeatMap takes each, and
-- each keeps the contract (ShowTypes.TrackAnalysis): beats strictly increasing from firstBeat, downbeats and phrases on
-- whole bar and phrase steps, sections covering [firstBeat, last knot) without overlap, every energy in [0, 1] or nil
-- with a reason, curves in [0, 1] with sorted gaps inside them, every absent curve's reason in missing, and each
-- track's BeatMap.meanBpm inside Kit.ClubLife.B2B.TempoRange and, for the logged tracks, equal to the generator's
-- report. The keys (every Kit.ShowVenues entry's club and hard sets, VenueLists.keys: ECLIPSE's
-- first), bar and phrase (Kit.ClubLife's BarBeats and PhraseBeats) come from live Kit, so a song added to any venue's
-- lists without its data fails here
-- (docs/ops/adding-music.md). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/trackdata.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs. It prints one line per test and ends with the totals; it exits with an error when a test
-- fails.
local BeatMap = require("../../client/Show/BeatMap")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local VenueLists = require("../../client/VenueLists")
local VenueNames = require("../../client/VenueNames")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type TrackAnalysis = ShowTypes.TrackAnalysis
type Curve = ShowTypes.Curve
type CurveName = ShowTypes.CurveName

-- every show venue's keys, in VenueLists' order, and Kit's bar and phrase
local expected: { keys: { string }, barBeats: number, phraseBeats: number } = {
	keys = VenueLists.keys(Kit.ShowVenues, Kit.Sound.Playlists, Kit.Sound.Party, VenueNames.Default),
	barBeats = Kit.ClubLife.BarBeats,
	phraseBeats = Kit.ClubLife.PhraseBeats,
}

-- track_analysis.py's report on the committed logs ("tempo: derived <BPM> BPM (mean over the knots ...)"), as it
-- prints it (two decimals), per logged track: BeatMap.meanBpm must print the same
local REPORTED_BPM: { [string]: string } = table.freeze({
	MusicEclipse = "120.00",
	EclipseDarkTechno = "121.99",
	EclipseDarkHouse = "121.98",
	EclipseTechnoPulse = "126.78",
	EclipseMinimalTechno = "127.65",
	EclipseIndustrialHeartbeat = "133.01",
	EclipseGravityPulse = "144.60",
	EclipseDarkMatter = "150.00",
	EclipseAcidWasteland = "138.41",
	EclipseHardstyle = "150.98",
})
local BPM_FORMAT = "%.2f" -- the report's format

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

local function unit(x: number): boolean
	return x >= 0 and x <= 1
end

local function isLabel(label: ShowTypes.SectionLabel): boolean
	for _, v in pairs(ShowNames.SectionLabel) do
		if v == label then
			return true
		end
	end
	return false
end

-- each track in Kit's list order, so a failure names the same key every run
local function eachTrack(fn: (key: string, a: TrackAnalysis) -> ())
	for _, key in expected.keys do
		local a = TrackData[key]
		check(a ~= nil, key .. ": no analysis")
		fn(key, a)
	end
end

local function steps(list: { number }, step: number, first: number, last: number, what: string)
	check(#list > 0, what .. ": empty")
	check(list[1] >= first and list[1] < first + step, what .. ": the first is not inside the first step")
	for i = 2, #list do
		check(list[i] - list[i - 1] == step, string.format("%s: step %d is not %d", what, i, step))
	end
	check(list[#list] <= last and list[#list] + step > last, what .. ": doesn't run to the last knot")
end

test("every key a show venue plays has an analysis under its own key, and no other", function()
	local count = 0
	for key, a in TrackData do
		count += 1
		check(a.key == key, key .. ": key field " .. a.key)
		check(table.find(expected.keys, key) ~= nil, key .. ": not a key a show venue plays")
	end
	local missing: { string } = {}
	for _, key in expected.keys do
		if TrackData[key] == nil then
			table.insert(missing, key)
		end
	end
	check(#missing == 0, #missing .. " keys with no analysis: " .. table.concat(missing, " "))
	check(count == #expected.keys, string.format("%d analyses for %d keys", count, #expected.keys))
end)

test("BeatMap takes every analysis; beats strictly increase from firstBeat 0", function()
	eachTrack(function(key, a)
		local map = BeatMap.fromAnalysis(a)
		check(map.ok, key .. ": BeatMap.fromAnalysis failed")
		check(a.firstBeat == 0, key .. ": firstBeat is not 0")
		check(#a.beats >= 2, key .. ": under two knots")
		for i = 2, #a.beats do
			check(a.beats[i] > a.beats[i - 1], string.format("%s: knot %d doesn't increase", key, i))
		end
		check(a.beats[1] >= 0 and a.beats[#a.beats] <= a.duration, key .. ": knots outside the track")
	end)
end)

test("downbeats every bar and phrases every phrase, each phrase on a downbeat", function()
	eachTrack(function(key, a)
		local last = a.firstBeat + #a.beats - 1
		steps(a.downbeats, expected.barBeats, a.firstBeat, last, key .. " downbeats")
		steps(a.phrases, expected.phraseBeats, a.firstBeat, last, key .. " phrases")
		for _, p in a.phrases do
			check(table.find(a.downbeats, p) ~= nil, string.format("%s: phrase %d is not a downbeat", key, p))
		end
	end)
end)

test("sections cover [firstBeat, last knot) without overlap; energy in [0, 1] or nil with a reason", function()
	eachTrack(function(key, a)
		local last = a.firstBeat + #a.beats - 1
		check(#a.sections > 0, key .. ": no sections")
		check(a.sections[1].startBeat == a.firstBeat, key .. ": the first section doesn't start at firstBeat")
		check(a.sections[#a.sections].endBeat == last, key .. ": the last section doesn't end at the last knot")
		for i, s in a.sections do
			local what = string.format("%s section %d", key, i)
			check(s.startBeat < s.endBeat, what .. ": empty")
			check(i == 1 or s.startBeat == a.sections[i - 1].endBeat, what .. ": a gap or an overlap before it")
			check(isLabel(s.label), what .. ": label " .. s.label)
			check(unit(s.confidence), what .. ": confidence outside [0, 1]")
			local energy = s.energy
			if energy ~= nil then
				check(unit(energy), what .. ": energy outside [0, 1]")
			else
				check(s.reason ~= nil, what .. ": energy nil without a reason")
			end
		end
	end)
end)

local function checkCurve(c: Curve, what: string)
	check(c.hop > 0 and #c.values > 0, what .. ": no hop or no values")
	for i, v in c.values do
		check(unit(v), string.format("%s: value %d outside [0, 1]", what, i))
	end
	local gaps = c.gaps
	if gaps ~= nil then
		local finish = c.start + #c.values * c.hop
		for i, g in gaps do
			check(g.startTime < g.endTime, string.format("%s: gap %d empty", what, i))
			check(g.startTime >= c.start and g.endTime <= finish, string.format("%s: gap %d outside it", what, i))
			check(i == 1 or g.startTime >= gaps[i - 1].endTime, string.format("%s: gap %d out of order", what, i))
		end
	end
end

test("curves in [0, 1] with gaps sorted inside them; every absent curve has a reason", function()
	eachTrack(function(key, a)
		-- every field of ShowTypes.Curves, by its ShowNames.Curve name
		local curves: { { name: CurveName, curve: Curve? } } = {
			{ name = ShowNames.Curve.Rms, curve = a.curves.rms },
			{ name = ShowNames.Curve.Bass, curve = a.curves.bass },
			{ name = ShowNames.Curve.Mid, curve = a.curves.mid },
			{ name = ShowNames.Curve.High, curve = a.curves.high },
			{ name = ShowNames.Curve.Energy, curve = a.curves.energy },
		}
		for _, entry in curves do
			local name: CurveName = entry.name
			local c = entry.curve
			if c ~= nil then
				checkCurve(c, key .. " " .. name)
				check(a.missing[name] == nil, key .. " " .. name .. ": both present and missing")
			else
				check(a.missing[name] ~= nil, key .. " " .. name .. ": absent without a reason")
			end
		end
	end)
end)

test("a track's confidence is in [0, 1], or nil with a reason", function()
	eachTrack(function(key, a)
		local confidence = a.confidence
		if confidence ~= nil then
			check(unit(confidence), key .. ": confidence outside [0, 1]")
		else
			check(a.reason ~= nil, key .. ": confidence nil without a reason")
		end
	end)
end)

test("each track's meanBpm is inside Kit's B2B.TempoRange, and the generator's report for the logged tracks", function()
	local range = Kit.ClubLife.B2B.TempoRange
	eachTrack(function(key, a)
		local bpm = BeatMap.meanBpm(a)
		check(bpm ~= nil, key .. ": no meanBpm")
		local value = bpm :: number
		check(value >= range[1] and value < range[2], string.format("%s: meanBpm %.2f outside TempoRange", key, value))
		local reported = REPORTED_BPM[key]
		if reported ~= nil then
			local printed = string.format(BPM_FORMAT, value)
			check(printed == reported, key .. ": meanBpm " .. printed .. ", the report's " .. reported)
		end
	end)
end)

test("meanBpm is nil under two knots or for a span that isn't positive", function()
	local a = TrackData[expected.keys[1]]
	local function with(beats: { number }): TrackAnalysis
		local copy = table.clone(a)
		copy.beats = beats
		return copy
	end
	check(BeatMap.meanBpm(with({})) == nil, "no knots")
	check(BeatMap.meanBpm(with({ 1 })) == nil, "one knot")
	check(BeatMap.meanBpm(with({ 2, 2 })) == nil, "a zero span")
	check(BeatMap.meanBpm(with({ 2, 1 })) == nil, "a negative span")
	check(BeatMap.meanBpm(with({ 0, 0.5, 1 })) == 120, "two beats a second")
end)

test("the data is frozen", function()
	check(table.isfrozen(TrackData), "TrackData")
	eachTrack(function(key, a)
		check(table.isfrozen(a) and table.isfrozen(a.beats) and table.isfrozen(a.sections), key)
	end)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " track data test(s) failed: " .. table.concat(failed, "; "))
end
