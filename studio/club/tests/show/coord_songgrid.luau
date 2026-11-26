--!strict
-- Offline tests for the coordination layer's song read (studio/club/client/Show/Coord/SongGrid.luau, brief 85 item 1):
-- on every real track in TrackData for the tiling and the rules, on three named tracks (ECLIPSE's
-- EclipseIndustrialHeartbeat, the stadium's StadiumOverdriveRave and StadiumRave, which never breaks down) for the
-- section rules read off the map, and on hand-made analyses for each rule's exact numbers (a short section, a partial
-- phrase, a section cut by the outro, a build or drop inside the outro, the pickup). Lengths come from Kit.ClubLife
-- (BarBeats, PhraseBeats) and Kit.ShowCoord.Grid, so the expectations move with them. Each test names the failure it
-- catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_songgrid.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per test and ends with the
-- totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local Beat = require("../../client/Show/Beat")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LaserScore = require("../../client/Show/Laser/LaserScore")
local SectionMap = require("../../client/Show/Laser/SectionMap")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local TrackData = require("../../client/Show/TrackData")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

type Map = SectionMap.Map
type Grid = SongGrid.Grid
type SongRun = CoordTypes.SongRun
type TrackAnalysis = ShowTypes.TrackAnalysis

local SECTION = CoordNames.Section
local LABEL = ShowNames.SectionLabel
local SECTIONS: SectionMap.Params = Kit.LaserEngine.Sections
local PARAMS: SongGrid.Params = {
	BarBeats = Kit.ClubLife.BarBeats,
	PhraseBeats = Kit.ClubLife.PhraseBeats,
	StepBeats = Kit.ShowCoord.Grid.StepBeats,
}
local BAR = PARAMS.BarBeats
local PB = PARAMS.PhraseBeats // PARAMS.BarBeats
-- a section shorter than a phrase, and a partial phrase's bars
local SHORT = PB - 1
local LEFT = PB // 2
-- seconds a beat on the hand-made tracks
local SPB = 0.5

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

local function unwrap<T>(outcome: ShowTypes.Outcome<T>, what: string): T
	if not outcome.ok then
		error(what .. ": refused with " .. outcome.reason)
	end
	return outcome.value
end
local function must<T>(value: T?, what: string): T
	if value == nil then
		error(what)
	end
	return value
end

local function gridOf(map: Map): Grid
	return unwrap(SongGrid.build(map, PARAMS), map.trackKey .. ": build")
end

-- every real track's key, sorted, its map and grid
local KEYS: { string } = {}
for key in TrackData do
	table.insert(KEYS, key)
end
table.sort(KEYS)
local MAPS: { [string]: Map } = {}
local GRIDS: { [string]: Grid } = {}
for _, key in KEYS do
	local outcome = SectionMap.compile(TrackData[key], SECTIONS)
	if outcome.ok then
		MAPS[key] = outcome.value
		local grid = SongGrid.build(outcome.value, PARAMS)
		if grid.ok then
			GRIDS[key] = grid.value
		end
	end
end

local function eachTrack(fn: (key: string, map: Map, grid: Grid) -> ())
	for _, key in KEYS do
		check(MAPS[key] ~= nil and GRIDS[key] ~= nil, key .. ": no map or grid")
		fn(key, MAPS[key], GRIDS[key])
	end
end

-- the first bar of the outro and the bars of a run, counted off the map
local function outroBeat(map: Map): number
	return map.bars[#map.bars - PB + 1].startBeat
end
local function barsIn(map: Map, run: SongRun): number
	local n = 0
	for _, bar in map.bars do
		if bar.startBeat >= run.startBeat and bar.startBeat < run.endBeat then
			n += 1
		end
	end
	return n
end
local function runAt(grid: Grid, beat: number): SongRun?
	for _, run in grid.runs do
		if beat >= run.startBeat and beat < run.endBeat then
			return run
		end
	end
	return nil
end
local function runsOf(grid: Grid, section: CoordNames.Section): { SongRun }
	local out = {}
	for _, run in grid.runs do
		if run.section == section then
			table.insert(out, run)
		end
	end
	return out
end

-- a hand-made analysis from a layout of { label, bars }: beats every SPB seconds from 0, downbeats every bar, phrases
-- every phrase, no energy curve (every bar quiet, none high but a drop's). shift moves the downbeats that many beats
-- later, which leaves the beats before the first downbeat a pickup bar
type Part = { label: ShowTypes.SectionLabel, bars: number }
local function analysisOf(layout: { Part }, shift: number): TrackAnalysis
	local total = 0
	for _, part in layout do
		total += part.bars * BAR
	end
	local times, downbeats, phrases = {}, {}, {}
	for i = 0, total do
		table.insert(times, i * SPB)
	end
	for b = shift, total - 1, BAR do
		table.insert(downbeats, b)
	end
	for b = shift, total - 1, PARAMS.PhraseBeats do
		table.insert(phrases, b)
	end
	local list: { ShowTypes.Section } = {}
	local at = 0
	for _, part in layout do
		table.insert(
			list,
			{ startBeat = at, endBeat = at + part.bars * BAR, label = part.label, energy = 0, confidence = 1 }
		)
		at += part.bars * BAR
	end
	return {
		key = "Synthetic",
		revision = 1,
		duration = total * SPB,
		beats = times,
		firstBeat = 0,
		downbeats = downbeats,
		phrases = phrases,
		sections = list,
		curves = {},
		missing = {},
	}
end

local function compileOf(analysis: TrackAnalysis): Map
	return unwrap(SectionMap.compile(analysis, SECTIONS), "the hand-made analysis")
end

-- an expected run: its section, bars, phrase, run number and flags
type Want = {
	section: CoordNames.Section,
	bars: number,
	phrase: number,
	run: number,
	held: boolean?,
	afterBuild: boolean?,
	reversed: boolean?,
}
local function expect(grid: Grid, wants: { Want }, label: string)
	check(#grid.runs == #wants, string.format("%s: %d runs, expected %d", label, #grid.runs, #wants))
	for i, want in wants do
		local run = grid.runs[i]
		local what = string.format("%s run %d (%s)", label, i, want.section)
		check(run.section == want.section, what .. ": section " .. run.section)
		check(barsIn(grid.map, run) == want.bars, what .. ": " .. barsIn(grid.map, run) .. " bars")
		check(
			run.phrase == want.phrase and run.run == want.run,
			what .. ": phrase " .. run.phrase .. " run " .. run.run
		)
		check(run.held == (want.held == true), what .. ": held " .. tostring(run.held))
		check(run.afterBuild == (want.afterBuild == true), what .. ": afterBuild " .. tostring(run.afterBuild))
		check(run.reversed == (want.reversed == true), what .. ": reversed " .. tostring(run.reversed))
	end
end

-- the hand-made track: a short intro, a main of two phrases and a partial one, a one-bar build, a short drop, a main
-- of a phrase and a partial one, a short breakdown, a main just over a phrase, a two-bar build, a drop, and a main the
-- outro cuts to a phrase and a partial one
local TRACK: { Part } = {
	{ label = LABEL.Intro, bars = SHORT },
	{ label = LABEL.Main, bars = 2 * PB + LEFT },
	{ label = LABEL.Build, bars = 1 },
	{ label = LABEL.Drop, bars = LEFT },
	{ label = LABEL.Main, bars = PB + LEFT },
	{ label = LABEL.Breakdown, bars = SHORT },
	{ label = LABEL.Main, bars = PB + 1 },
	{ label = LABEL.Build, bars = 2 },
	{ label = LABEL.Drop, bars = 3 },
	{ label = LABEL.Main, bars = 2 * PB + LEFT },
}

test("a track's runs follow the rules, bar for bar (catches a wrong cut, held flag, phrase or run number)", function()
	local grid = gridOf(compileOf(analysisOf(TRACK, 0)))
	expect(grid, {
		{ section = SECTION.Intro, bars = SHORT, phrase = 1, run = 1, held = true },
		{ section = SECTION.Main, bars = PB, phrase = 1, run = 1 },
		{ section = SECTION.Main, bars = PB + LEFT, phrase = 2, run = 1 },
		{ section = SECTION.Build, bars = 1, phrase = 1, run = 1 },
		{ section = SECTION.Drop, bars = LEFT, phrase = 1, run = 1, afterBuild = true },
		{ section = SECTION.Main, bars = PB + LEFT, phrase = 1, run = 1 },
		{ section = SECTION.Calm, bars = SHORT, phrase = 1, run = 1, held = true },
		{ section = SECTION.Main, bars = PB + 1, phrase = 1, run = 1 },
		{ section = SECTION.Build, bars = 2, phrase = 1, run = 1 },
		{ section = SECTION.Drop, bars = 3, phrase = 1, run = 1, afterBuild = true },
		{ section = SECTION.Main, bars = PB + LEFT, phrase = 1, run = 1 },
		{ section = SECTION.Outro, bars = PB, phrase = 1, run = 1, reversed = true },
	}, "hand-made")
end)

test("a section the outro cuts is measured to the line (catches a short remainder that plays)", function()
	-- the main's last bars fall in the outro: a phrase before the line plays, under a phrase is held
	local played = gridOf(compileOf(analysisOf({ { label = LABEL.Main, bars = 2 * PB } }, 0)))
	expect(played, {
		{ section = SECTION.Main, bars = PB, phrase = 1, run = 1 },
		{ section = SECTION.Outro, bars = PB, phrase = 1, run = 1, reversed = true },
	}, "a phrase left")
	local held = gridOf(compileOf(analysisOf({ { label = LABEL.Main, bars = PB + SHORT } }, 0)))
	expect(held, {
		{ section = SECTION.Main, bars = SHORT, phrase = 1, run = 1, held = true },
		{ section = SECTION.Outro, bars = PB, phrase = 1, run = 1, reversed = true },
	}, "under a phrase left")
	check(held.runs[1].sectionEndBeat == held.runs[2].startBeat, "the cut section ends on the outro line")
end)

test("a build or drop that would start inside the outro does not play (catches the exception lost)", function()
	local tail: { Part } = {
		{ label = LABEL.Main, bars = 2 * PB - 6 },
		{ label = LABEL.Build, bars = 2 },
		{ label = LABEL.Drop, bars = 3 },
	}
	local map = compileOf(analysisOf(tail, 0))
	check(#map.dropBeats == 1, "the drop is in the map")
	local grid = gridOf(map)
	expect(grid, {
		{ section = SECTION.Main, bars = SHORT, phrase = 1, run = 1, held = true },
		{ section = SECTION.Outro, bars = PB, phrase = 1, run = 1, reversed = true },
	}, "build and drop in the outro")
	-- a build or drop the line falls inside plays up to it
	local across = gridOf(compileOf(analysisOf({
		{ label = LABEL.Main, bars = PB },
		{ label = LABEL.Build, bars = 1 },
		{ label = LABEL.Drop, bars = PB + LEFT },
	}, 0)))
	check(across.runs[2].section == SECTION.Build and across.runs[3].section == SECTION.Drop, "build and drop play")
	check(across.runs[4].section == SECTION.Outro, "the outro follows the cut drop")
	check(across.runs[3].endBeat == across.runs[4].startBeat, "the drop is cut on the outro line")
	check(barsIn(across.map, across.runs[3]) == LEFT, "the drop plays up to the line")
end)

test("a track shorter than a phrase is all outro (catches an outro that needs a phrase before it)", function()
	local grid = gridOf(compileOf(analysisOf({ { label = LABEL.Main, bars = SHORT } }, 0)))
	expect(grid, { { section = SECTION.Outro, bars = SHORT, phrase = 1, run = 1, reversed = true } }, "short track")
end)

test("the pickup is one between run before the first downbeat (catches a pickup in the outro or a held one)", function()
	local map = compileOf(analysisOf(TRACK, BAR // 2))
	local grid = gridOf(map)
	local first = grid.runs[1]
	check(first.section == SECTION.Between and not first.held, "the first run is between")
	check(first.startBeat == 0 and first.endBeat == BAR // 2, "between is the pickup")
	check(grid.runs[2].startBeat == BAR // 2, "the next run starts on the first downbeat")
	check(grid.runs[#grid.runs].startBeat == outroBeat(map), "the outro is the last phrase's bars")
end)

test("every track's runs tile its bars on bar lines (catches a gap, an overlap or a cut off a bar line)", function()
	eachTrack(function(key, map, grid)
		check(#grid.runs > 0 and #grid.runs == #grid.starts, key .. ": runs and starts")
		check(grid.runs[1].startBeat == map.bars[1].startBeat, key .. ": first run not at the first bar")
		check(grid.runs[#grid.runs].endBeat == map.endBeat, key .. ": last run not at the end")
		for i, run in grid.runs do
			check(grid.starts[i] == run.startBeat and run.endBeat > run.startBeat, key .. ": run " .. i)
			check(i == #grid.runs or run.endBeat == grid.runs[i + 1].startBeat, key .. ": gap after run " .. i)
			local bar = SectionMap.barAt(map, run.startBeat)
			check(bar ~= nil and bar.startBeat == run.startBeat, key .. ": run " .. i .. " off a bar line")
			check(
				run.sectionStartBeat <= run.startBeat and run.sectionEndBeat >= run.endBeat,
				key .. ": section bounds"
			)
		end
	end)
end)

test("the outro is the last phrase of every track (catches an outro of the wrong length)", function()
	eachTrack(function(key, map, grid)
		local outros = runsOf(grid, SECTION.Outro)
		check(#outros == 1 and grid.runs[#grid.runs] == outros[1], key .. ": one outro, last")
		check(outros[1].reversed and outros[1].startBeat == outroBeat(map), key .. ": outro start")
		check(barsIn(map, outros[1]) == PB, key .. ": outro length")
		for _, run in grid.runs do
			check(run == outros[1] or not run.reversed, key .. ": only the outro is reversed")
			check(run == outros[1] or run.endBeat <= outros[1].startBeat, key .. ": a run reaches into the outro")
		end
	end)
end)

test("drop runs start on the map's drop downbeats, all before the outro (catches a second drop downbeat)", function()
	eachTrack(function(key, map, grid)
		local want: { number } = {}
		for _, beat in map.dropBeats do
			if beat < outroBeat(map) then
				table.insert(want, beat)
			end
		end
		local got: { number } = {}
		for _, run in runsOf(grid, SECTION.Drop) do
			local bar = SectionMap.barAt(map, run.startBeat)
			if bar ~= nil and bar.dropStart then
				table.insert(got, run.startBeat)
			end
		end
		check(#got == #want, string.format("%s: %d drop runs on drop downbeats, %d in the map", key, #got, #want))
		for i, beat in want do
			check(got[i] == beat, key .. ": drop downbeat " .. i)
		end
	end)
	for _, key in { "EclipseIndustrialHeartbeat", "StadiumOverdriveRave", "StadiumRave" } do
		local map, grid = MAPS[key], GRIDS[key]
		check(map ~= nil and grid ~= nil, key .. ": missing")
		for _, run in runsOf(grid, SECTION.Drop) do
			check(table.find(map.dropBeats, run.startBeat) ~= nil, key .. ": a drop run off the map's downbeats")
		end
	end
end)

test("builds, drops and rests always play, one run each (catches a held or split build or drop)", function()
	eachTrack(function(key, map, grid)
		for _, bar in map.bars do
			if bar.startBeat >= outroBeat(map) then
				break
			end
			local phase = LaserScore.phaseOf(bar)
			if phase == SECTION.Build or phase == SECTION.Drop or phase == SECTION.Rest then
				local run = runAt(grid, bar.startBeat)
				check(
					run ~= nil and run.section == phase and not run.held,
					key .. ": bar " .. bar.index .. " " .. phase
				)
			end
		end
		for _, run in grid.runs do
			if run.section == SECTION.Build or run.section == SECTION.Drop then
				check(run.phrase == 1 and run.run == 1, key .. ": a build or drop is one run")
			end
		end
	end)
end)

test("phrases count from a section's first bar (catches phrases counted from the track or a phrase line)", function()
	eachTrack(function(key, map, grid)
		for _, run in grid.runs do
			local phrased = run.section == SECTION.Intro or run.section == SECTION.Main or run.section == SECTION.Calm
			if not phrased then
				continue
			end
			local first = SectionMap.barAt(map, run.sectionStartBeat)
			local here = SectionMap.barAt(map, run.startBeat)
			if first == nil or here == nil then
				error(key .. ": no bar at a run's start")
			end
			if run.held then
				check(run.phrase == 1 and run.startBeat == run.sectionStartBeat, key .. ": a held run is its section")
				check(barsIn(map, run) < PB, key .. ": a held run is under a phrase")
				continue
			end
			check(here.index - first.index == (run.phrase - 1) * PB, key .. ": phrase " .. run.phrase .. " start")
			local bars = barsIn(map, run)
			if run.endBeat == run.sectionEndBeat then
				check(bars >= PB and bars < 2 * PB, key .. ": the last phrase carries the leftover bars")
			else
				check(bars == PB, key .. ": a phrase before the last is a phrase")
			end
			local slot = if run.section == SECTION.Main then (run.phrase + 1) // 2 else run.phrase
			check(run.run == slot, key .. ": run number")
		end
	end)
end)

test(
	"a held run follows a section of its own kind's short rule only (catches a held main of a phrase or more)",
	function()
		eachTrack(function(key, map, grid)
			for _, run in grid.runs do
				if run.held then
					check(
						run.section == SECTION.Intro or run.section == SECTION.Main or run.section == SECTION.Calm,
						key .. ": held kind"
					)
					check(barsIn(map, run) < PB, key .. ": held under a phrase")
				end
			end
		end)
	end
)

test("a quiet main bar stays in its main (StadiumOverdriveRave: one 26-bar main, not pieces)", function()
	local map, grid = MAPS.StadiumOverdriveRave, GRIDS.StadiumOverdriveRave
	check(map ~= nil and grid ~= nil, "track missing")
	-- the main section after the first drop: the bars the map labels main in its analysis section
	local drop = must(runsOf(grid, SECTION.Drop)[1], "no drop run")
	local after = must(runAt(grid, drop.endBeat), "no run after the first drop")
	check(after.section == SECTION.Main, "a main follows the first drop")
	local sectionBars = 0
	for _, bar in map.bars do
		if bar.section == after.sectionIndex and bar.label == LABEL.Main then
			sectionBars += 1
		end
	end
	local quiet = 0
	for _, bar in map.bars do
		if bar.section == after.sectionIndex and bar.quiet then
			quiet += 1
		end
	end
	check(quiet > 0, "the main holds quiet bars")
	local runs = 0
	for _, run in runsOf(grid, SECTION.Main) do
		if run.sectionIndex == after.sectionIndex then
			runs += 1
		end
	end
	check(runs == sectionBars // PB, string.format("%d main runs over %d bars", runs, sectionBars))
	check(runs >= 2, "the main plays both of its patterns")
end)

test("StadiumRave never breaks down: one main of phrases, no calm run (catches a break invented)", function()
	local map, grid = MAPS.StadiumRave, GRIDS.StadiumRave
	check(map ~= nil and grid ~= nil, "track missing")
	check(#runsOf(grid, SECTION.Calm) == 0, "no calm run")
	local mains = runsOf(grid, SECTION.Main)
	check(#mains >= 2, "the main has phrases")
	for i, run in mains do
		check(run.phrase == i and not run.held and run.sectionIndex == mains[1].sectionIndex, "phrase " .. i)
	end
end)

test("ECLIPSE: EclipseIndustrialHeartbeat's runs (catches a stage layout that doesn't read the map)", function()
	local map, grid = MAPS.EclipseIndustrialHeartbeat, GRIDS.EclipseIndustrialHeartbeat
	check(map ~= nil and grid ~= nil, "track missing")
	local first = grid.runs[1]
	check(first.section == SECTION.Intro and first.phrase == 1, "opens on an intro")
	local builds = runsOf(grid, SECTION.Build)
	check(#builds == #runsOf(grid, SECTION.Drop), "a build before every drop")
	for _, run in runsOf(grid, SECTION.Drop) do
		check(run.afterBuild, "a drop follows its build directly")
	end
	for i, run in grid.runs do
		local before = grid.runs[i - 1]
		local follows = before ~= nil and before.section == SECTION.Build
		check(run.afterBuild == (follows and run.phrase == 1), "afterBuild marks the run right after a build")
	end
end)

test(
	"at fills the run and the place in it from a Beat.sample (catches a wrong run, step or off-track answer)",
	function()
		local analysis = analysisOf(TRACK, BAR // 2)
		local grid = gridOf(compileOf(analysis))
		local clock = unwrap(Beat.build(analysis, BAR), "clock")
		local sample, pos = Beat.newSample(), SongGrid.newPos()
		local drop = runsOf(grid, SECTION.Drop)[1]
		if drop == nil then
			error("no drop run")
		end
		local function sampleAt(beat: number)
			check(Beat.sample(clock, beat * SPB, sample), "sample")
		end
		sampleAt(drop.startBeat + 1.25)
		check(SongGrid.at(grid, sample, pos) and pos.run == drop, "inside the drop")
		check(pos.beatsIn == 1.25 and pos.step == math.floor(1.25 / PARAMS.StepBeats), "beats and steps into the run")
		check(
			pos.beat == sample.beat and pos.bar == sample.bar and pos.beatInBar == sample.beatInBar,
			"the sample's bar"
		)
		check(pos.period == sample.period, "the sample's period")
		sampleAt(drop.startBeat)
		check(SongGrid.at(grid, sample, pos) and pos.run == drop and pos.step == 0, "on the run's first beat")
		sampleAt(drop.startBeat - 1e-3)
		check(SongGrid.at(grid, sample, pos) and pos.run ~= drop, "just before the drop is the run before")
		sampleAt(0)
		check(SongGrid.at(grid, sample, pos) and pos.run == grid.runs[1] and pos.bar == 0, "the pickup")
		sampleAt(grid.map.endBeat)
		check(not SongGrid.at(grid, sample, pos) and pos.run == nil, "the track's end is off the bars")
		sample.beat = 0 / 0
		check(not SongGrid.at(grid, sample, pos) and pos.run == nil, "a non-finite beat is off the bars")
	end
)

test("at allocates nothing and hands out the grid's own runs (catches a copy per frame)", function()
	local analysis = analysisOf(TRACK, 0)
	local grid = gridOf(compileOf(analysis))
	local clock = unwrap(Beat.build(analysis, BAR), "clock")
	local sample, pos = Beat.newSample(), SongGrid.newPos()
	local total = grid.map.endBeat
	local frames = 1000
	local before = gcinfo()
	for i = 0, frames - 1 do
		Beat.sample(clock, (i / frames) * total * SPB, sample)
		SongGrid.at(grid, sample, pos)
	end
	local grew = gcinfo() - before
	-- the probe sees allocation: a table a frame grows the heap
	local kept: { { number } } = {}
	local controlBefore = gcinfo()
	for i = 1, frames do
		kept[i] = { i }
	end
	check(gcinfo() - controlBefore > 0, "the probe sees a table a frame")
	check(grew <= 0, string.format("the heap grew %d KB over %d frames", grew, frames))
	check(table.find(grid.runs, pos.run :: SongRun) ~= nil, "the run is the grid's own")
end)

test(
	"fromEngine reads the engine's own bars and builds the same runs (catches a recompiled or diverging map)",
	function()
		local map = MAPS.StadiumOverdriveRave
		local grid = GRIDS.StadiumOverdriveRave
		check(map ~= nil and grid ~= nil, "track missing")
		local parts: SongGrid.MapParts =
			{ trackKey = map.trackKey, bars = map.bars, barStarts = map.starts, endBeat = map.endBeat }
		local made = unwrap(SongGrid.fromEngine(parts, PARAMS), "fromEngine")
		check(made.map.bars == map.bars, "the grid holds the engine's bar table")
		check(#made.map.dropBeats == #map.dropBeats, "the drop downbeats match the map's")
		check(#made.runs == #grid.runs, "same run count")
		for i, run in grid.runs do
			local other = made.runs[i]
			check(
				other.section == run.section and other.startBeat == run.startBeat and other.endBeat == run.endBeat,
				"run " .. i
			)
		end
	end
)

test("build refuses bad input without raising (catches a raise or a grid from nonsense)", function()
	local map = MAPS[KEYS[1]]
	local function refused(patch: { [string]: number }, label: string)
		local params: { [string]: number } = table.clone(PARAMS :: any)
		for k, v in patch do
			params[k] = v
		end
		local outcome = SongGrid.build(map, params :: any)
		check(not outcome.ok and outcome.reason == ShowNames.Reason.InvalidInput, label)
	end
	refused({ BarBeats = 0 }, "no bar")
	refused({ BarBeats = PARAMS.BarBeats + 0.5 }, "half-beat bar")
	refused({ PhraseBeats = PARAMS.BarBeats + 1 }, "phrase not whole bars")
	refused({ PhraseBeats = 0 }, "no phrase")
	refused({ StepBeats = 0 }, "no step")
	refused({ StepBeats = 0 / 0 }, "step NaN")
	local empty: Map = { trackKey = "", bars = {}, starts = {}, endBeat = 0, dropBeats = {} }
	check(not SongGrid.build(empty, PARAMS).ok, "a map with no bar")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("coord_songgrid: " .. #failed .. " failed")
end
