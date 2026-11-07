--!strict
-- Run by: sh studio/club/tests/show/eclipse_proofs.sh [--plain] [ref]
-- Prints the flash limits' outcome on the Hanmadang show, so two trees can be compared byte for byte (ECLIPSE's own
-- accepted flashes are eclipse_dump's ACCEPTED lines). eclipse_proofs.sh runs it on the working tree and on a ref and
-- compares the two. For every track of Kit.Sound.Party.Hanmadang and of the venue's club playlist, through
-- VenueTrack.compile on SeoulRoom and SeoulManifest in normal motion at the venue's flash cap:
--   TRACK: per flash family but the lasers the onsets the guard (FlashGuard) accepts and refuses, and a fingerprint of
--     those families' accepted onsets' times;
--   LASER_TRACK: the same for the lasers' family alone;
--   ROOMRATE: the highest accepted rate over the venue's Flash.Window, every family's cluster starts together, and the
--     cap Flash.MaxRate;
--   LASER_LOOK: the laser onsets accepted and refused per laser look;
--   CALMRATE: the same rate under reduced motion (the room's calm plan, which accepts no flash) and the cap
--     Flash.CalmRate;
--   NOLASER_TRACK and NOLASER_ROOMRATE: TRACK and ROOMRATE again under the plan the guard makes with no laser onsets
--     (noLaserPlan), the room with no lasers: they read no laser value, so a change to the lasers alone
--     leaves them the same.
-- TRACK holds no laser value and LASER_ lines only laser values. ROOMRATE and CALMRATE are neither: the guard keeps one budget for
-- every family (a laser onset can start or join another family's cluster, and the lasers rank above the events), so a
-- change to the lasers alone can move it and TRACK's accepted counts. The two fingerprints add to one modulo
-- FINGERPRINT_MOD.
-- PARTY and TRACKS count the tracks; NODATA names a track with no TrackData. It does not check the rate against the cap
-- itself: it exits nonzero only on an error, and ends with DONE. To run it alone, from the repo root, give
-- luau_bundle.py this file and the sources `kit studio/npc/tests/kit.luau`.
local kitSrc, stubsSrc = ...
local ClubWarn = require("../../client/ClubWarn")
local FlashGuard = require("../../client/Show/FlashGuard")
local RaveShow = require("../../client/RaveShow")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local RoomTypes = require("../../client/Show/RoomTypes")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local SeoulRoom = require("../../client/SeoulRoom")
local TrackData = require("../../client/Show/TrackData")
local VenueBeams = require("../../client/VenueBeams")
local VenueTrack = require("../../client/VenueTrack")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

local FAMILIES = {
	RoomNames.RoomFamily.Heads,
	RoomNames.RoomFamily.Architecture,
	RoomNames.RoomFamily.Lasers,
	RoomNames.RoomFamily.Events,
}
local FINGERPRINT_MOD = 1000003
local FINGERPRINT_SCALE = 1000
local RATE_FORMAT = "%.3f"
local LOOK_PATTERN = "^([%w_]+):"
local LOOK_UNKNOWN = "?"
local LASER_PREFIX = "LASER_"
local NOLASER_PREFIX = "NOLASER_"

local function warnLine(m: string)
	print("WARN " .. m)
end

local venue = Kit.ShowVenues.hanmadang
local flash = venue.Show.Flash
local warnOnce = ClubWarn.new("flash_probe", warnLine)
local beams = VenueBeams.of(venue, warnOnce)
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
	trackCues = RaveShow.showCues(venue.Show.Cues, warnOnce),
	warn = warnLine,
}
local comfort: any = { flashMaxRate = flash.MaxRate, reduceMotion = false }

-- one plan's outcome on a compiled room's onsets: the TRACK row (every family but the lasers) and the LASER_TRACK row
-- after the track key, the laser onsets accepted and refused per look, and the most accepted cluster starts in a window
type Tally = { row: { string }, laserRow: { string }, looks: { [string]: { number } }, maxCount: number }

local function tally(key: string, room: any, plan: any): Tally
	local t: Tally = { row = { key }, laserRow = { key }, looks = {}, maxCount = 0 }
	local fingerprint, laserFingerprint = 0, 0
	for _, family in FAMILIES do
		local isLaser = family == RoomNames.RoomFamily.Lasers
		local accepted, refused, familyFingerprint = 0, 0, 0
		for _, onset in room.onsets[family] or {} do
			local ok = FlashGuard.accepted(plan, RoomShow.requestId(family :: any, onset.id))
			if ok then
				accepted += 1
				t.maxCount = math.max(t.maxCount, FlashGuard.count(plan, onset.time - flash.Window, onset.time))
				familyFingerprint = (familyFingerprint + math.floor(onset.time * FINGERPRINT_SCALE) * #family)
					% FINGERPRINT_MOD
			else
				refused += 1
			end
			if isLaser then
				local look = string.match(onset.id, LOOK_PATTERN) or LOOK_UNKNOWN
				local counts = t.looks[look]
				if counts == nil then
					counts = { 0, 0 }
					t.looks[look] = counts
				end
				counts[if ok then 1 else 2] += 1
			end
		end
		local into = if isLaser then t.laserRow else t.row
		table.insert(into, tostring(accepted))
		table.insert(into, tostring(refused))
		if isLaser then
			laserFingerprint = (laserFingerprint + familyFingerprint) % FINGERPRINT_MOD
		else
			fingerprint = (fingerprint + familyFingerprint) % FINGERPRINT_MOD
		end
	end
	table.insert(t.row, tostring(fingerprint))
	table.insert(t.laserRow, tostring(laserFingerprint))
	return t
end

-- the guard's normal-motion plan over the room's onsets of every family but the lasers, with the room's flash params:
-- the plan a room with no lasers compiles, since no other family's onsets read the lasers (RoomShow familyOnsets)
local function noLaserPlan(room: any): any
	local requests: { RoomTypes.FlashRequest } = {}
	for _, family in FAMILIES do
		if family ~= RoomNames.RoomFamily.Lasers then
			for _, onset in room.onsets[family] or {} do
				local id = RoomShow.requestId(family :: any, onset.id)
				table.insert(
					requests,
					{ time = onset.time, family = family :: any, priority = onset.priority, id = id }
				)
			end
		end
	end
	local plan = FlashGuard.compile(requests, deps.room.flash, false)
	if not plan.ok then
		error("flash_probe: the no-laser flash plan failed: " .. tostring(plan.reason))
	end
	return plan.value
end

local function rateRow(name: string, key: string, maxCount: number, cap: number)
	print(
		name
			.. "\t"
			.. key
			.. "\t"
			.. string.format(RATE_FORMAT, maxCount / flash.Window)
			.. "\t"
			.. string.format(RATE_FORMAT, cap)
	)
end

-- one track's TRACK, LASER_TRACK and ROOMRATE rows, its LASER_LOOK rows, its CALMRATE row, and its NOLASER_TRACK and
-- NOLASER_ROOMRATE rows
local function printTrack(key: string, duration: number)
	local compiled: any = VenueTrack.compile(deps, key, duration, comfort, ClubWarn.new("compile", warnLine))
	local room = compiled.room
	local t = tally(key, room, room.flash)
	print("TRACK\t" .. table.concat(t.row, "\t"))
	print(LASER_PREFIX .. "TRACK\t" .. table.concat(t.laserRow, "\t"))
	rateRow("ROOMRATE", key, t.maxCount, flash.MaxRate)
	local names = {}
	for name in t.looks do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		print(LASER_PREFIX .. "LOOK\t" .. key .. "\t" .. name .. "\t" .. t.looks[name][1] .. "\t" .. t.looks[name][2])
	end
	rateRow("CALMRATE", key, tally(key, room, room.calmFlash).maxCount, flash.CalmRate)
	local bare = tally(key, room, noLaserPlan(room))
	print(NOLASER_PREFIX .. "TRACK\t" .. table.concat(bare.row, "\t"))
	rateRow(NOLASER_PREFIX .. "ROOMRATE", key, bare.maxCount, flash.MaxRate)
end

print("TRACK\tkey\theadsA\theadsR\tarchA\tarchR\teventA\teventR\tfp")
print(LASER_PREFIX .. "TRACK\tkey\tlaserA\tlaserR\tfp")
print("ROOMRATE\tkey\tmaxRate\tcap")
print("CALMRATE\tkey\tmaxRate\tcalmCap")
print(NOLASER_PREFIX .. "TRACK\tkey\theadsA\theadsR\tarchA\tarchR\teventA\teventR\tfp")
print(NOLASER_PREFIX .. "ROOMRATE\tkey\tmaxRate\tcap")
local list = table.clone(Kit.Sound.Party.Hanmadang)
print("PARTY", #list)
for _, key in Kit.Sound.Playlists[venue.Lists.Club] do
	if table.find(list, key) == nil then
		table.insert(list, key)
	end
end
local total = 0
for _, key in list do
	local track = TrackData[key]
	if track == nil then
		print("NODATA", key)
	else
		printTrack(key, track.duration)
		total += 1
	end
end
print("TRACKS", total)
print("DONE")
