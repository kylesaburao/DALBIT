--!strict
-- Offline test for VenueTrack's coordination feed (brief 85, deps.coord): compileRoom plans the layer's fires in place of
-- the laser engine's onsets inside the spans the layer drives the lasers in, and the engine's alone elsewhere. On the
-- stadium's first sampled track, the engine's onsets are read off an unfed compile; a fed compile with a fake feed then
-- gives: the engine's onsets outside the span kept and those inside dropped, the feed's onsets appended, the feed called
-- under the comfort's reduce motion; a feed that raises warns once and keeps the engine's onsets; a feed that gives nil
-- keeps them too. Each check names the failure it catches.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_venuetrack.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BeatMap = require("../../client/Show/BeatMap")
local ClubWarn = require("../../client/ClubWarn")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local RaveShow = require("../../client/RaveShow")
local RoomNames = require("../../client/Show/RoomNames")
local SampleTracks = require("./fixtures/sampletracks")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local SeoulRoom = require("../../client/SeoulRoom")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local VenueBeams = require("../../client/VenueBeams")
local VenueTrack = require("../../client/VenueTrack")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

local LASERS = RoomNames.RoomFamily.Lasers
local venue = Kit.ShowVenues.hanmadang
local NORMAL = { flashMaxRate = venue.Show.Flash.MaxRate, reduceMotion = false }

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local warnings: { string } = {}
local function warnLine(message: string)
	table.insert(warnings, message)
end

local beams = VenueBeams.of(venue, ClubWarn.new("coord_venuetrack", warnLine))
local deps: any = {
	venueId = venue.Id,
	show = venue.Show,
	kit = VenueBeams.kit({ Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }, beams),
	manifest = VenueBeams.manifest(SeoulManifest.build(SeoulPlan, Kit), beams, warnLine),
	hardTracks = Kit.Sound.Party[venue.Lists.Hard],
	tracks = TrackData,
	baselineSource = function(_i: string, _t: number, _b: number): any
		return { intensity = 0 }
	end,
	speedScale = 1,
	room = SeoulRoom.build(SeoulPlan, Kit, warnLine),
	trackCues = RaveShow.showCues(venue.Show.Cues, ClubWarn.new("coord_venuetrack", warnLine)),
	warn = warnLine,
}

local keys: { string } = {}
for _, source in { Kit.Sound.Party[venue.Lists.Hard], Kit.Sound.Playlists[venue.Lists.Club] } do
	for _, key in source do
		if TrackData[key] ~= nil then
			table.insert(keys, key)
		end
	end
end
table.sort(keys)
local key = SampleTracks.take(keys)[1]
local analysis: ShowTypes.TrackAnalysis = TrackData[key]
local quiet = ClubWarn.new("coord_venuetrack", warnLine)

local t = VenueTrack.compile(deps, key, analysis.duration, NORMAL, quiet)
local plain = (t.room :: any).onsets[LASERS] :: { ShowTypes.Onset }
local ids: { [string]: number } = {}
local times: { number } = {}
for _, onset in plain do
	ids[onset.id] = onset.time
	table.insert(times, onset.time)
end
table.sort(times)
assert(#times >= 4, "the sampled track has too few laser onsets to split a span from")

local host = assert(deps.room.laserHost, "the stadium's room has a LaserHost")
local _, map = LaserHost.engine(host, key, analysis)
local beatMap = assert(map, "the track has a beat map")
local function beatAtTime(time: number): number
	return assert(BeatMap.beatAt(beatMap, time))
end
-- a span from between the first two onsets to between the last two: the first and last stay outside it
local from = beatAtTime((times[1] + times[2]) / 2)
local to = beatAtTime((times[#times - 1] + times[#times]) / 2)
local FED: ShowTypes.Onset = { id = "coord:fed", time = (times[2] + times[3]) / 2, priority = 1, emitters = { "x" } }

local seenReduce: boolean? = nil
local function feedOf(result: any): VenueTrack.CoordFeed
	return function(_key, _host, _analysis, reduceMotion, _beatTime, _priority)
		seenReduce = reduceMotion
		if result == "raise" then
			error("the feed's own failure")
		end
		return result
	end
end

local function roomOnsets(feed: VenueTrack.CoordFeed?, comfort: any): { ShowTypes.Onset }
	deps.coord = feed
	VenueTrack.compileRoom(deps, t, comfort, quiet)
	return (t.room :: any).onsets[LASERS]
end

local function idsOf(list: { ShowTypes.Onset }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, onset in list do
		out[onset.id] = true
	end
	return out
end

local fed = idsOf(roomOnsets(feedOf({ onsets = { FED }, spans = { { startBeat = from, endBeat = to } } }), NORMAL))
local wantKept = 0
local keptOk = fed[FED.id] == true
for id, time in ids do
	local inside = time > (times[1] + times[2]) / 2 and time < (times[#times - 1] + times[#times]) / 2
	if not inside then
		wantKept += 1
	end
	keptOk = keptOk and (fed[id] == true) == not inside
end
check(
	keptOk and wantKept >= 2,
	"the layer's fires replace the engine's onsets inside its spans only: the engine's outside kept, those inside dropped, the feed's appended"
)
check(seenReduce == false, "the feed is called under the comfort's reduce motion (here off)")
roomOnsets(feedOf({ onsets = {}, spans = {} }), { flashMaxRate = NORMAL.flashMaxRate, reduceMotion = true })
check(
	seenReduce == true,
	"the feed is called under REDUCE MOTION when the comfort is on (catches a feed told motion is off)"
)

local none = idsOf(roomOnsets(feedOf(nil), NORMAL))
local sameAsPlain = true
for id in ids do
	sameAsPlain = sameAsPlain and none[id] == true
end
check(
	sameAsPlain and none[FED.id] == nil,
	"a feed that gives nil (no pattern plays the track) keeps the engine's onsets alone"
)

local before = #warnings
local raised = idsOf(roomOnsets(feedOf("raise"), NORMAL))
local keptEngine = true
for id in ids do
	keptEngine = keptEngine and raised[id] == true
end
check(
	keptEngine and #warnings == before + 1,
	"a feed that raises is warned once and the room plans the engine's onsets (catches a raise that drops the lasers' flashes)"
)

check(
	next(idsOf(roomOnsets(nil, NORMAL))) ~= nil and idsOf(roomOnsets(nil, NORMAL))[FED.id] == nil,
	"with no feed the room plans the engine's onsets as today"
)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error("coord_venuetrack: " .. failed .. " failed")
end
