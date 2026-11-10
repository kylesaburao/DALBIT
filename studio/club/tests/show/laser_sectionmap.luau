--!strict
-- Offline tests for the laser engine's section map (studio/club/client/Show/Laser/SectionMap.luau, brief 51 items 2, 23
-- and 25; brief 55 items 2 to 4), on every track TrackData holds and on small hand-made analyses, with the tuning read from Kit.LaserEngine.
-- Each test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_sectionmap.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/SectionMap.luau
-- The runner passes Kit's source, the Roblox stubs' host and SectionMap's own text in as `...`. It prints one line per
-- test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc, sectionMapSrc = ...
local BeatMap = require("../../client/Show/BeatMap")
local SectionMap = require("../../client/Show/Laser/SectionMap")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

type Map = SectionMap.Map
type Bar = SectionMap.Bar
type TrackAnalysis = ShowTypes.TrackAnalysis

local PARAMS: SectionMap.Params = Kit.LaserEngine.Sections
local LABEL = ShowNames.SectionLabel
-- the text a pick or random draw would need in a module's source
local RANDOM_TEXT = { "KeyedRandom", "math.random", "Random.new" }

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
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

-- every track's key, sorted, and its compiled map
local KEYS: { string } = {}
for key in TrackData do
	table.insert(KEYS, key)
end
table.sort(KEYS)
local MAPS: { [string]: Map } = {}
for _, key in KEYS do
	local outcome = SectionMap.compile(TrackData[key], PARAMS)
	if outcome.ok then
		MAPS[key] = outcome.value
	end
end

local function eachMap(fn: (key: string, map: Map, analysis: TrackAnalysis) -> ())
	for _, key in KEYS do
		local map = MAPS[key]
		check(map ~= nil, key .. ": no map")
		fn(key, map, TrackData[key])
	end
end

-- a hand-made analysis: beats every half second from 0, downbeats every 4 beats from 0, phrases every 32, the sections
-- given as Parts
type Part = { startBeat: number, endBeat: number, label: ShowTypes.SectionLabel, energy: number }
local function analysisOf(beats: number, sections: { Part }): TrackAnalysis
	local times, downbeats, phrases = {}, {}, {}
	for i = 0, beats do
		table.insert(times, i * 0.5)
	end
	for b = 0, beats - 1, PARAMS.BarBeats do
		table.insert(downbeats, b)
	end
	for b = 0, beats - 1, 32 do
		table.insert(phrases, b)
	end
	local list: { ShowTypes.Section } = {}
	for _, s in sections do
		table.insert(
			list,
			{ startBeat = s.startBeat, endBeat = s.endBeat, label = s.label, energy = s.energy, confidence = 1 }
		)
	end
	return {
		key = "Synthetic",
		revision = 1,
		duration = beats * 0.5,
		beats = times,
		firstBeat = 0,
		downbeats = downbeats,
		phrases = phrases,
		sections = list,
		curves = {},
		missing = {},
	}
end

test("every real track compiles (catches a map that refuses a track the venues play)", function()
	for _, key in KEYS do
		check(MAPS[key] ~= nil, key .. ": compile refused it")
	end
end)

test("bars are gapless over the whole track (catches lost or doubled beats)", function()
	eachMap(function(key, map, analysis)
		check(map.bars[1].startBeat == analysis.firstBeat, key .. ": first bar not at the first knot")
		check(map.endBeat == analysis.firstBeat + #analysis.beats - 1, key .. ": end not the last knot")
		for i, bar in map.bars do
			check(bar.index == i and bar.endBeat > bar.startBeat, key .. ": bar " .. i .. " empty or misnumbered")
			check(i == #map.bars or map.bars[i + 1].startBeat == bar.endBeat, key .. ": gap after bar " .. i)
			check(
				bar.number == BeatMap.bisectRight(analysis.downbeats, bar.startBeat),
				key .. ": bar number off Beat's"
			)
		end
	end)
end)

test("each bar takes its section's label, a lead-in bar build, never unknown (catches a misread section)", function()
	eachMap(function(key, map, analysis)
		for _, bar in map.bars do
			check(bar.label ~= LABEL.Unknown, key .. ": unknown label kept")
			local s = analysis.sections[bar.section]
			if s ~= nil and s.label ~= LABEL.Unknown then
				local expected = if bar.leadIn then LABEL.Build else s.label
				check(bar.label == expected, key .. ": bar " .. bar.index .. " not its section's label")
				check(bar.startBeat >= s.startBeat and bar.startBeat < s.endBeat, key .. ": section index off")
			end
		end
	end)
end)

test("drop starts are each drop run's first downbeat (catches a drop landing mid-drop or on the pickup)", function()
	eachMap(function(key, map)
		local listed = 0
		for i, bar in map.bars do
			local before = map.bars[i - 1]
			local after = before == nil or before.label ~= LABEL.Drop or before.number == 0
			local first = bar.label == LABEL.Drop and bar.number > 0 and after
			check(bar.dropStart == first, key .. ": bar " .. i .. " drop start wrong")
			if first then
				listed += 1
				check(map.dropBeats[listed] == bar.startBeat, key .. ": dropBeats out of step")
			end
		end
		check(listed == #map.dropBeats, key .. ": dropBeats count")
	end)
end)

test("builds step every BuildStepBars and end with the dark beat before the drop (catches a missing pause)", function()
	local darkBeats = 0
	eachMap(function(key, map)
		local runStart = 0
		for i, bar in map.bars do
			if bar.label ~= LABEL.Build then
				check(bar.buildStep == nil and bar.darkBeat == nil, key .. ": step outside a build")
				runStart = 0
				continue
			end
			runStart = if runStart == 0 then i else runStart
			check(bar.buildStep == (i - runStart) // PARAMS.BuildStepBars + 1, key .. ": build step " .. i)
			local nextBar = map.bars[i + 1]
			local last = nextBar == nil or nextBar.label ~= LABEL.Build
			check(bar.lastBuildBar == last, key .. ": last build bar " .. i)
			if last and nextBar ~= nil and nextBar.dropStart then
				check(bar.darkBeat == nextBar.startBeat - 1, key .. ": dark beat not one beat before the drop")
				check((bar.darkBeat or -math.huge) >= bar.startBeat, key .. ": dark beat outside the build's last bar")
				darkBeats += 1
			else
				check(bar.darkBeat == nil, key .. ": dark beat without a drop after it")
			end
		end
	end)
	check(darkBeats > 0, "no real track has a build before a drop")
end)

-- the bars of a hand-made map whose label is build, and how many of them are lead-in bars
local function buildBars(bars: { Bar }, from: number, to: number): (number, number)
	local builds, leadIns = 0, 0
	for i = from, to do
		builds += if bars[i].label == LABEL.Build then 1 else 0
		leadIns += if bars[i].leadIn then 1 else 0
	end
	return builds, leadIns
end

test("every drop on every real track has a build ending in its dark beat (catches a drop with no lead-in)", function()
	local drops = 0
	eachMap(function(key, map)
		for i, bar in map.bars do
			local before = map.bars[i - 1]
			-- a free bar: one before the landing that isn't the pickup (a drop can't follow a drop bar)
			if bar.dropStart and before ~= nil and before.number > 0 then
				drops += 1
				check(
					before.label == LABEL.Build and before.lastBuildBar,
					key .. ": drop at bar " .. i .. " has no build"
				)
				check(before.darkBeat == bar.startBeat - 1, key .. ": drop at bar " .. i .. " has no dark beat")
			end
		end
	end)
	check(drops > 0, "no real drop with a bar before it")
end)

test("a marked build keeps its own length; lead-ins never enter one (catches a lead-in stretching a build)", function()
	eachMap(function(key, map, analysis)
		for s, section in analysis.sections do
			if section.label ~= LABEL.Build then
				continue
			end
			for _, bar in map.bars do
				if bar.section == s then
					check(bar.label == LABEL.Build and not bar.leadIn, key .. ": marked build bar changed")
				end
			end
		end
	end)
	-- a 3-bar marked build before a drop stays 3 bars with no lead-in
	local a = analysisOf(64, {
		{ startBeat = 0, endBeat = 36, label = LABEL.Main, energy = 0.3 },
		{ startBeat = 36, endBeat = 48, label = LABEL.Build, energy = 0.4 },
		{ startBeat = 48, endBeat = 64, label = LABEL.Drop, energy = 0.9 },
	})
	local bars = SectionMap.compile(a, PARAMS).value.bars
	local builds, leadIns = buildBars(bars, 1, #bars)
	check(builds == 3 and leadIns == 0, "marked build length " .. builds .. ", lead-ins " .. leadIns)
end)

test("a lead-in takes LeadInBars, or the bars there are after a drop or the start (catches the short case)", function()
	local beatsPer = PARAMS.BarBeats
	local long = PARAMS.LeadInBars + 4 -- main bars before the first drop: more than a lead-in
	local short = PARAMS.LeadInBars - 5 -- main bars between the two drops: fewer than a lead-in
	local d1 = long * beatsPer
	local d1End = d1 + 4 * beatsPer
	local d2 = d1End + short * beatsPer
	local a = analysisOf(d2 + 4 * beatsPer, {
		{ startBeat = 0, endBeat = d1, label = LABEL.Main, energy = 0.3 },
		{ startBeat = d1, endBeat = d1End, label = LABEL.Drop, energy = 0.9 },
		{ startBeat = d1End, endBeat = d2, label = LABEL.Main, energy = 0.3 },
		{ startBeat = d2, endBeat = d2 + 4 * beatsPer, label = LABEL.Drop, energy = 0.9 },
	})
	local bars = SectionMap.compile(a, PARAMS).value.bars
	local _, firstLeadIn = buildBars(bars, 1, long)
	check(firstLeadIn == PARAMS.LeadInBars and not bars[long - PARAMS.LeadInBars].leadIn, "first lead-in")
	local _, secondLeadIn = buildBars(bars, long + 5, long + 4 + short)
	check(secondLeadIn == short, "short lead-in takes " .. secondLeadIn .. " of " .. short)
	check(bars[long + 4 + short].darkBeat == d2 - 1, "short lead-in's dark beat")
	-- a drop on the first downbeat has no bar before it: no build
	local onStart = analysisOf(32, { { startBeat = 0, endBeat = 32, label = LABEL.Drop, energy = 0.9 } })
	local startBars = SectionMap.compile(onStart, PARAMS).value.bars
	check(select(1, buildBars(startBars, 1, #startBars)) == 0, "a build before the track's first beat")
end)

test("an early drop's lead-in is its last OpeningLeadInBars bars (catches an opening read as build)", function()
	local beatsPer = PARAMS.BarBeats
	-- main bars before the first drop: fewer than a lead-in, so it reaches the opening
	local early = PARAMS.LeadInBars - 2
	local d1 = early * beatsPer
	local a = analysisOf(d1 + 4 * beatsPer, {
		{ startBeat = 0, endBeat = d1, label = LABEL.Main, energy = 0.3 },
		{ startBeat = d1, endBeat = d1 + 4 * beatsPer, label = LABEL.Drop, energy = 0.9 },
	})
	local compiled = SectionMap.compile(a, PARAMS)
	if not compiled.ok then
		error("the section map refused the analysis")
	end
	local bars = compiled.value.bars
	local ramp = PARAMS.OpeningLeadInBars
	local builds, leadIns = buildBars(bars, 1, early)
	check(builds == ramp and leadIns == ramp, "opening lead-in takes " .. builds .. " of " .. ramp)
	local kept = true
	for k = 1, early - ramp do
		kept = kept and bars[k].label == LABEL.Main and not bars[k].leadIn
	end
	check(kept, "the bars before the ramp keep their section")
	check(bars[early - ramp + 1].leadIn and bars[early].darkBeat == d1 - 1, "the ramp ends with the drop's dark beat")
end)

test("a hand-made 7-bar build steps 1,1,2,2,3,3,4 and goes dark on its last beat (catches the step count)", function()
	local a = analysisOf(64, {
		{ startBeat = 0, endBeat = 28, label = LABEL.Build, energy = 0.3 },
		{ startBeat = 28, endBeat = 64, label = LABEL.Drop, energy = 0.9 },
	})
	local outcome = SectionMap.compile(a, PARAMS)
	check(outcome.ok, "refused")
	local bars = outcome.value.bars
	for i = 1, 7 do
		check(bars[i].buildStep == (i - 1) // PARAMS.BuildStepBars + 1, "step " .. i)
	end
	check(bars[7].lastBuildBar and bars[7].darkBeat == 27, "dark beat")
	check(bars[8].dropStart, "drop start")
end)

test("a long high stretch rests, never early in a drop or on a build (catches 16+ bars at full tilt)", function()
	local rests = 0
	eachMap(function(key, map)
		local run, sinceLanding = 0, math.huge
		for _, bar in map.bars do
			sinceLanding = if bar.dropStart then 1 elseif bar.high then sinceLanding + 1 else math.huge
			if bar.rest then
				rests += 1
				check(bar.high and not bar.dropStart and bar.label ~= LABEL.Build, key .. ": rest on the wrong bar")
				check(sinceLanding > PARAMS.RestAfterBars, key .. ": rest inside a drop's first bars")
				run = 0
			elseif bar.high and not bar.dropStart then
				run += 1
				check(run <= PARAMS.RestAfterBars + PARAMS.RestBars, key .. ": no rest in a long high stretch")
			else
				run = 0
			end
		end
	end)
	check(rests > 0, "no real track rests")
end)

test(
	"quiet bars are exactly the soft main bars, for the calm set (brief 55 item 4; catches a soft bar left out)",
	function()
		local quietTotal = 0
		eachMap(function(key, map)
			for _, bar in map.bars do
				local soft = bar.label == LABEL.Main and not bar.high and not bar.rest and bar.number > 0
				check(bar.quiet == (soft and bar.energy <= PARAMS.QuietEnergy), key .. ": quiet on the wrong bar")
				quietTotal += if bar.quiet then 1 else 0
			end
		end)
		check(quietTotal > 0, "no real track has a quiet main bar")
	end
)

test("barAt finds each bar by binary search and nil outside the track (catches an off-by-one lookup)", function()
	eachMap(function(key, map)
		for _, bar in map.bars do
			check(SectionMap.barAt(map, bar.startBeat) == bar, key .. ": barAt start")
			check(SectionMap.barAt(map, (bar.startBeat + bar.endBeat) / 2) == bar, key .. ": barAt middle")
		end
		check(SectionMap.barAt(map, map.bars[1].startBeat - 1) == nil, key .. ": before the track")
		check(SectionMap.barAt(map, map.endBeat) == nil, key .. ": at the end")
		check(SectionMap.barAt(map, 0 / 0) == nil, key .. ": NaN")
	end)
end)

test("the same analysis compiles to the same map (catches order- or state-dependent bars)", function()
	for _, key in KEYS do
		local again = SectionMap.compile(TrackData[key], PARAMS)
		check(again.ok, key .. ": refused the second time")
		local a, b = MAPS[key].bars, again.value.bars
		check(#a == #b, key .. ": bar count differs")
		for i, bar in a do
			local o = b[i]
			local same = bar.startBeat == o.startBeat and bar.endBeat == o.endBeat and bar.label == o.label
			same = same and bar.energy == o.energy and bar.buildStep == o.buildStep and bar.darkBeat == o.darkBeat
			same = same and bar.rest == o.rest and bar.quiet == o.quiet and bar.dropStart == o.dropStart
			check(same, key .. ": bar " .. i .. " differs")
		end
	end
end)

test("invalid params are refused (catches a zero step or share past 1 compiling)", function()
	local a = TrackData[KEYS[1]]
	local zeroStep: SectionMap.Params = table.clone(PARAMS)
	zeroStep.BuildStepBars = 0
	check(not SectionMap.compile(a, zeroStep).ok, "zero build step")
	local pastOne: SectionMap.Params = table.clone(PARAMS)
	pastOne.QuietEnergy = 2
	check(not SectionMap.compile(a, pastOne).ok, "share past 1")
end)

test("the section map makes no keyed or random pick (catches a pick outside LaserScore)", function()
	check(type(sectionMapSrc) == "string", "pass SectionMap's source (see the header)")
	for _, text in RANDOM_TEXT do
		check(string.find(sectionMapSrc, text, 1, true) == nil, "SectionMap mentions " .. text)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("laser_sectionmap: " .. #failed .. " failed")
end
