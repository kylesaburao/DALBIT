--!strict
-- Offline tests for the stadium's laser engine wiring (brief 51 items 64, 83 and 92; slice 5b): the venue's input
-- (studio/club/client/Show/Laser/LaserVenueInput.luau) on the real SeoulShowPlan and Kit, its host
-- (studio/club/client/Show/Laser/LaserHost.luau), and ECLIPSE's switch. It checks:
--   - LaserVenueInput.stadium: an emitter per plan laser row, each with a span, and the plan's anchors;
--   - LaserHost: the venue's record built once (LaserEngine.rig), a track's engine held while it plays, its onsets
--     LaserEngine.onsets' over the whole track;
--   - LaserVenueInput.eclipseLive: the engine takes ECLIPSE only with its Booth and Walls sets both live (item 83);
--   - LaserVenueInput.eclipse and EclipseRoom.build (brief 55 items 5 and 12): on the real Plan, live, the room has a
--     LaserHost whose record holds the booth, wall and stack emitters, each with a span, and no laser projectors; with
--     Kit as it is (not live) no LaserHost and today's projectors.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_stadium.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check, INFO lines with
-- the measurements, and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local BeatMap = require("../../client/Show/BeatMap")
local EclipseRoom = require("../../client/EclipseRoom")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local RigRows = require("../../client/RigRows")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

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
local function warn(reason: string, detail: string?)
	table.insert(warnings, if detail ~= nil then reason .. " " .. detail else reason)
end

local VENUE_ID = "hanmadang"
local venue = Kit.ShowVenues[VENUE_ID]
local P = SeoulShowPlan.Production
local input = LaserVenueInput.stadium(SeoulShowPlan, Kit, VENUE_ID, warn)

-- the input
do
	local rows = 0
	for _, row in P.Fixtures do
		rows += if row.Family == P.Names.Family.Laser then 1 else 0
	end
	local spans = true
	for i in input.emitters do
		spans = spans and input.spans[i] ~= nil
	end
	check(#input.emitters == rows and rows > 0, `an emitter per plan laser row ({#input.emitters} of {rows})`)
	check(spans, "every emitter has a span")
	local anchors = RigRows.stadiumAnchors(P.Anchors)
	check(
		input.anchors.ceiling == anchors.ceiling and input.anchors.stage.z == anchors.stage.z,
		"the anchors are the plan's"
	)
	check(input.venue == VENUE_ID, "the input names the venue")
end

-- the host
local host = LaserHost.new(input, Kit, warn)
local rig = LaserHost.rig(host)
check(rig ~= nil, "the host builds the stadium's record")
check(LaserHost.rig(host) == rig, "the venue's record is built once")
local keys: { string } = {}
do
	local seen: { [string]: boolean } = {}
	for _, list in { Kit.Sound.Playlists[venue.Lists.Club], Kit.Sound.Party[venue.Lists.Hard] } do
		for _, key in list do
			if TrackData[key] ~= nil and not seen[key] then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	table.sort(keys)
end
check(#keys > 0, `the stadium's tracks ({#keys})`)
do
	local key = keys[1]
	local analysis: ShowTypes.TrackAnalysis = TrackData[key]
	local engine = LaserHost.engine(host, key, analysis)
	check(engine ~= nil and LaserHost.engine(host, key, analysis) == engine, "a track's engine is held while it plays")
	local onsets = LaserHost.onsets(host, key, analysis, 1)
	local own: { ShowTypes.Onset } = {}
	if engine ~= nil then
		local map = BeatMap.fromAnalysis(analysis)
		assert(map.ok and map.value ~= nil, key .. ": no beat map")
		local beats = map.value
		LaserEngine.onsets(engine, -math.huge, math.huge, function(beat: number): number
			return BeatMap.timeAt(beats, beat) :: number
		end, 1, own)
	end
	local same = onsets ~= nil and #onsets == #own
	if onsets ~= nil and same then
		for i, onset in onsets do
			same = same and onset.id == own[i].id and onset.time == own[i].time
		end
	end
	check(same, `the host's onsets are the engine's over the whole track ({#own})`)
end

-- the ECLIPSE switch (item 83): the engine takes over only when the Booth and Walls sets are both live
do
	local names = Kit.LaserRigNames
	local eclipse = Kit.ShowVenues.eclipse.Rig
	local function withLive(booth: boolean, walls: boolean)
		local sets = table.clone(eclipse.Sets)
		sets[names.Set.Booth] = table.clone(eclipse.Sets[names.Set.Booth])
		sets[names.Set.Walls] = table.clone(eclipse.Sets[names.Set.Walls])
		sets[names.Set.Booth].Live = booth
		sets[names.Set.Walls].Live = walls
		local changed = table.clone(eclipse)
		changed.Sets = sets
		return changed
	end
	local today = eclipse.Sets[names.Set.Booth].Live and eclipse.Sets[names.Set.Walls].Live
	check(LaserVenueInput.eclipseLive(eclipse, names) == today, "ECLIPSE's switch reads its Kit sets' Live")
	check(
		LaserVenueInput.eclipseLive(withLive(true, true), names),
		"with Booth and Walls live the engine takes ECLIPSE"
	)
	check(
		not LaserVenueInput.eclipseLive(withLive(true, false), names)
			and not LaserVenueInput.eclipseLive(withLive(false, true), names),
		"with either set not live ECLIPSE keeps today's laser looks"
	)

	-- the room both ways: Kit as it is, and a Kit with ECLIPSE's Booth and Walls live
	local room = EclipseRoom.build(Plan, Kit)
	check(
		(room.laserHost == nil) == not today and #room.lasers.projectors == (if today then 0 else #Plan.CLUB_LASERS),
		"Kit's switch: a LaserHost and no projectors only while live, else today's projectors"
	)
	local shows = table.clone(Kit.ShowVenues)
	local entry = table.clone(Kit.ShowVenues.eclipse)
	entry.Rig = withLive(true, true)
	shows.eclipse = entry
	local live = table.clone(Kit)
	live.ShowVenues = shows
	local liveRoom = EclipseRoom.build(Plan, live, function(message: string)
		warn(message)
	end)
	local host = liveRoom.laserHost
	check(host ~= nil and #liveRoom.lasers.projectors == 0, "live: the room has a LaserHost and no laser projectors")
	local record = if host ~= nil then LaserHost.rig(host) else nil
	local counts: { [string]: number } = {}
	local spanned = record ~= nil
	if record ~= nil then
		for i, e in record.layout.emitters do
			counts[e.set] = (counts[e.set] or 0) + 1
			spanned = spanned and record.spans[i] ~= nil
		end
	end
	local sets = eclipse.Sets
	check(
		counts[names.Set.Booth] == sets[names.Set.Booth].Count
			and counts[names.Set.Walls] == sets[names.Set.Walls].Count
			and counts[names.Set.Stacks] == sets[names.Set.Stacks].Count
			and spanned,
		"live: the record holds the booth, wall and stack emitters, each with a span"
	)
	local input = LaserVenueInput.eclipse(Plan, live, entry.Id, warn)
	check(
		input ~= nil and input.anchors.ceiling == Plan.CLUB_LASER_CEILING and input.rig == entry.Rig,
		"LaserVenueInput.eclipse: the plan's anchors and the venue's Rig"
	)
end

print(`INFO warnings: {#warnings}`)
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} check(s) failed`)
end
