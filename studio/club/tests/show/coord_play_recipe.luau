--!strict
-- Offline tests for the coordinated-firing play recipes' committed data (brief 85; ServerStorage.DalbitPlayKit.
-- PlayKitRecipeCoordData): each venue's track and every case's seek and section times are recomputed here from SongGrid on
-- the track's real analysis (TrackData, SectionMap over Kit.LaserEngine.Sections, BeatMap.timeAt, Kit.ClubLife's bar and
-- phrase, the committed rounding) and must equal what the recipe commits, as must the pattern and variant the real
-- patterns (CoordPatterns over PatternValues.fromKit, PatternSlot.pick and PatternSlot.variant) give each run. Each test
-- names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_play_recipe.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per test and ends with the
-- totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local BeatMap = require("../../client/Show/BeatMap")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local Data = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local SectionMap = require("../../client/Show/Laser/SectionMap")
local ShowTypes = require("../../client/Show/ShowTypes")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local TrackData = require("../../client/Show/TrackData")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

type SongRun = CoordTypes.SongRun
type Grid = SongGrid.Grid

local SECTION = CoordNames.Section
local CASE = Data.Case
local BAR = Kit.ClubLife.BarBeats
local PARAMS: SongGrid.Params = {
	BarBeats = BAR,
	PhraseBeats = Kit.ClubLife.PhraseBeats,
	StepBeats = Kit.ShowCoord.Grid.StepBeats,
}
-- the checklist's lead-in: a case's pattern starts one bar after the seek, and RiserBurst's seek is two bars before the
-- drop
local SEEK_BARS = 1
local DROP_SEEK_BARS = 2
local PATTERNS = CoordPatterns.build(PatternValues.fromKit(Kit), function(message: string)
	error("a pattern was refused: " .. message)
end)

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
local function must<T>(value: T?, what: string): T
	if value == nil then
		error(what, 2)
	end
	return value
end
local function unwrap<T>(outcome: ShowTypes.Outcome<T>, what: string): T
	if not outcome.ok then
		error(what .. ": refused with " .. outcome.reason, 2)
	end
	return outcome.value
end

-- a venue's track as the recipe reads it: its grid and beat map
type Track = { grid: Grid, beats: BeatMap.BeatMap, key: string }
local function trackOf(key: string): Track
	local analysis = must(TrackData[key], key .. ": no TrackData")
	local map = unwrap(SectionMap.compile(analysis, Kit.LaserEngine.Sections), key .. ": section map")
	return {
		grid = unwrap(SongGrid.build(map, PARAMS), key .. ": grid"),
		beats = unwrap(BeatMap.fromAnalysis(analysis), key .. ": beat map"),
		key = key,
	}
end

local function rawTime(t: Track, beat: number): number
	local seconds = BeatMap.timeAt(t.beats, beat)
	if seconds == nil then
		error("no time at beat " .. beat, 2)
	end
	return seconds
end
local function timeOf(t: Track, beat: number): number
	return Data.seconds(rawTime(t, beat))
end
local function beatLength(t: Track, beat: number): number
	return Data.seconds(rawTime(t, beat + 1) - rawTime(t, beat))
end
-- the seek a run takes: `bars` bars before its start, never before the track's start
local function seekOf(t: Track, beat: number, bars: number): number
	return math.max(0, timeOf(t, beat - bars * BAR))
end

-- the runs a case plays at, found as the checklist names them
type Found = { run: SongRun, after: SongRun?, seekBeat: number, seek0: boolean }
local function find(t: Track, case: string): Found
	local runs = t.grid.runs
	for i, run in runs do
		local nextRun = runs[i + 1]
		if case == CASE.Runway and run.section == SECTION.Intro and not run.held then
			return { run = run, seekBeat = 0, seek0 = true }
		elseif
			case == CASE.Carousel
			and run.section == SECTION.Main
			and run.phrase == 1
			and not run.held
			and nextRun ~= nil
			and nextRun.section == SECTION.Main
			and nextRun.sectionIndex == run.sectionIndex
		then
			return { run = run, seekBeat = run.startBeat - SEEK_BARS * BAR, seek0 = false }
		elseif
			case == CASE.KickWave
			and run.section == SECTION.Main
			and run.phrase == 2
			and not run.held
			and run.sectionIndex == (runs[i - 1] :: SongRun).sectionIndex
			and (runs[i - 1] :: SongRun).phrase == 1
		then
			return { run = run, seekBeat = run.startBeat - SEEK_BARS * BAR, seek0 = false }
		elseif case == CASE.Canopy and run.section == SECTION.Calm and not run.held then
			return { run = run, seekBeat = run.startBeat - SEEK_BARS * BAR, seek0 = false }
		elseif case == CASE.RiserBurst and run.section == SECTION.Drop and run.afterBuild then
			return { run = run, after = runs[i - 1], seekBeat = run.startBeat - DROP_SEEK_BARS * BAR, seek0 = false }
		end
	end
	error(t.key .. ": no run for the " .. case .. " case")
end

local function patternOf(run: SongRun): CoordTypes.Pattern
	return must(PatternSlot.pick(PATTERNS, run), "no pattern plays run " .. run.section)
end

-- the venues the recipe covers, by their Kit id
local VENUE_IDS = { Kit.ShowVenues.eclipse.Id, Kit.ShowVenues.hanmadang.Id }

local function eachVenue(fn: (id: string, venue: Data.Venue, track: Track) -> ())
	for _, id in VENUE_IDS do
		local venue = must(Data.Venues[id], id .. ": no committed venue")
		fn(id, venue, trackOf(venue.track))
	end
end

-- the track's 0-based place in the venue's Kit playlist: CoordVenue's playlistIndex (the club list, then the hard list)
local function indexOf(id: string, key: string): number?
	local lists = Kit.ShowVenues[id].Lists
	for _, list in { Kit.Sound.Playlists[lists.Club], Kit.Sound.Party[lists.Hard] } do
		local at = table.find(list, key)
		if at ~= nil then
			return at - 1
		end
	end
	return nil
end

test("the committed venues are exactly Kit's two show venues, each with every case", function()
	local count = 0
	for id in Data.Venues do
		count += 1
		check(table.find(VENUE_IDS, id) ~= nil, id .. ": a committed venue Kit.ShowVenues doesn't hold")
	end
	check(count == #VENUE_IDS, "a Kit show venue has no committed data")
	for _, id in VENUE_IDS do
		for _, case in Data.Cases do
			check(Data.Venues[id].cases[case] ~= nil, id .. ": no " .. case .. " case")
		end
	end
end)

test("each committed track has an asset, is in its venue's playlist and its index is the playlist place", function()
	eachVenue(function(id, venue)
		check(Kit.Sound.Assets[venue.track] ~= nil, id .. ": " .. venue.track .. " is no Kit.Sound.Assets key")
		local at = indexOf(id, venue.track)
		check(at ~= nil, id .. ": " .. venue.track .. " is in neither of the venue's Kit playlists")
		check(at == venue.index, id .. ": index " .. venue.index .. ", the playlist's place is " .. tostring(at))
	end)
end)

test(
	"every case's run qualifies: not held, a main with two phrases, a build before the drop outside the outro",
	function()
		eachVenue(function(id, _, track)
			local runs = track.grid.runs
			local outro = must(runs[#runs], "no runs")
			check(outro.section == SECTION.Outro, id .. ": the last run is not the outro")
			for _, case in Data.Cases do
				local found = find(track, case)
				check(not found.run.held, id .. " " .. case .. ": a held run plays no pattern")
				check(found.run.endBeat <= outro.startBeat, id .. " " .. case .. ": inside the outro")
				if case == CASE.RiserBurst then
					local build = must(found.after, id .. ": no build before the drop")
					check(build.section == SECTION.Build, id .. ": the run before the drop is not a build")
					check(
						found.seekBeat >= build.startBeat,
						id .. ": the build is shorter than the " .. DROP_SEEK_BARS .. " bars the seek leads by"
					)
				end
			end
		end)
	end
)

test("each case's seek, run times and beat are the grid's, to the committed millisecond", function()
	eachVenue(function(id, venue, track)
		for _, case in Data.Cases do
			local want = venue.cases[case]
			local found = find(track, case)
			local run = found.run
			local seek = if found.seek0 then 0 else seekOf(track, found.seekBeat, 0)
			local startBeat = if case == CASE.RiserBurst then must(found.after, "no build").startBeat else run.startBeat
			local label = id .. " " .. case
			check(want.seekS == seek, label .. ": seekS " .. want.seekS .. ", the grid gives " .. seek)
			check(
				want.startS == timeOf(track, startBeat),
				label .. ": startS " .. want.startS .. ", the grid gives " .. timeOf(track, startBeat)
			)
			check(
				want.endS == timeOf(track, run.endBeat),
				label .. ": endS " .. want.endS .. ", the grid gives " .. timeOf(track, run.endBeat)
			)
			check(
				want.beatS == beatLength(track, run.startBeat),
				label .. ": beatS " .. want.beatS .. ", the grid gives " .. beatLength(track, run.startBeat)
			)
			if case == CASE.RiserBurst then
				check(
					want.dropS == timeOf(track, run.startBeat),
					label .. ": dropS " .. tostring(want.dropS) .. ", the grid gives " .. timeOf(track, run.startBeat)
				)
			else
				check(want.dropS == nil, label .. ": a dropS on a case with no drop")
			end
		end
	end)
end)

test(
	"each case's pattern and variant are the real patterns' pick for its run and the track's playlist place",
	function()
		eachVenue(function(id, venue, track)
			for _, case in Data.Cases do
				local want = venue.cases[case]
				local found = find(track, case)
				local run = if case == CASE.RiserBurst then must(found.after, "no build") else found.run
				local pattern = patternOf(run)
				local label = id .. " " .. case
				check(
					want.pattern == pattern.name,
					label .. ": pattern " .. want.pattern .. ", the pick is " .. pattern.name
				)
				local variant = PatternSlot.variant(pattern, venue.index)
				local name = if variant ~= nil then variant.name else nil
				check(
					want.variant == name,
					label .. ": variant " .. tostring(want.variant) .. ", the pick is " .. tostring(name)
				)
				if case == CASE.RiserBurst then
					local after = patternOf(found.run)
					check(want.thenPattern == after.name, label .. ": thenPattern " .. tostring(want.thenPattern))
				else
					check(want.thenPattern == nil, label .. ": a thenPattern on a case with no drop")
				end
			end
		end)
	end
)

test("the two carousel and kick wave cases are phrases 1 and 2 of one main section, the odd and even slots", function()
	eachVenue(function(id, _, track)
		local carousel, kick = find(track, CASE.Carousel).run, find(track, CASE.KickWave).run
		check(carousel.sectionIndex == kick.sectionIndex, id .. ": the two phrases are of different sections")
		check(kick.phrase == carousel.phrase + 1, id .. ": the kick wave phrase doesn't follow the carousel's")
		check(carousel.endBeat == kick.startBeat, id .. ": a run lies between the two phrases")
	end)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
