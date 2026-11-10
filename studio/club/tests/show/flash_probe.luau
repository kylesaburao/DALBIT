--!strict
-- Run by: sh studio/club/tests/show/eclipse_proofs.sh [--plain] [ref]
-- Prints the flash limits' outcome on the Hanmadang show, so two trees can be compared byte for byte (ECLIPSE's own
-- accepted flashes are eclipse_dump's ACCEPTED lines). eclipse_proofs.sh runs it on the working tree and on a ref and
-- compares the two. For every track of Kit.Sound.Party.Hanmadang and of the venue's club playlist, through
-- VenueTrack.compile on SeoulRoom and SeoulManifest in normal motion at the venue's flash cap:
--   TRACK: per flash family but the lasers the onsets the limit (FlashGuard) accepts and refuses, and a fingerprint of
--     those families' accepted onsets' times;
--   LASER_TRACK: the same for the lasers' family alone;
--   EMITTERRATE: per emitter of every family but the lasers (FlashGuard.emitterTimes, by its key), the emitter's
--     highest rate (1 over its shortest gap between two accepted flashes; 0 with fewer than two) and the cap
--     Flash.MaxRate; LASER_EMITTERRATE: the same for the lasers' emitters;
--   LASER_LOOK: the laser onsets accepted and refused per laser look;
--   CALMRATE: the highest emitter rate under reduced motion (the room's calm plan, which accepts no flash) and the cap
--     Flash.CalmRate.
-- Each emitter is limited on its own, with no count shared between emitters or families, so TRACK and EMITTERRATE read
-- no laser value and LASER_ lines only laser values: a change to the lasers alone moves LASER_ lines only. The two
-- fingerprints add to one modulo FINGERPRINT_MOD. On a tree whose plan has no emitterTimes (a room-wide budget), each
-- family's accepted times stand in for its one emitter.
-- PARTY and TRACKS count the tracks; NODATA names a track with no TrackData. It does not check the rate against the cap
-- itself: it exits nonzero only on an error, and ends with DONE. To run it alone, from the repo root, give
-- luau_bundle.py this file and the sources `kit studio/npc/tests/kit.luau`.
local kitSrc, stubsSrc = ...
local ClubWarn = require("../../client/ClubWarn")
local FlashGuard = require("../../client/Show/FlashGuard")
local RaveShow = require("../../client/RaveShow")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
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
-- an emitter key's family, at its start: the family alone, or the family and a separator
local KEY_FAMILY = "^(%a+)"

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
-- after the track key, and the laser onsets accepted and refused per look
type Tally = { row: { string }, laserRow: { string }, looks: { [string]: { number } } }

local function tally(key: string, room: any, plan: any): Tally
	local t: Tally = { row = { key }, laserRow = { key }, looks = {} }
	local fingerprint, laserFingerprint = 0, 0
	for _, family in FAMILIES do
		local isLaser = family == RoomNames.RoomFamily.Lasers
		local accepted, refused, familyFingerprint = 0, 0, 0
		for _, onset in room.onsets[family] or {} do
			local ok = FlashGuard.accepted(plan, RoomShow.requestId(family :: any, onset.id))
			if ok then
				accepted += 1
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

-- each emitter's accepted flash times by key: the plan's emitterTimes, or its familyTimes by family name on a tree
-- without them
local function emitterTimes(plan: any): { [string]: { number } }
	if plan.emitterTimes ~= nil then
		return plan.emitterTimes
	end
	return plan.familyTimes
end

-- an emitter's highest rate: 1 over its shortest gap between two distinct accepted flashes, 0 with fewer than two
local function highestRate(times: { number }): number
	local shortest = math.huge
	for k = 2, #times do
		local gap = times[k] - times[k - 1]
		if gap > 0 then
			shortest = math.min(shortest, gap)
		end
	end
	return if shortest < math.huge then 1 / shortest else 0
end

local function sortedKeys(times: { [string]: { number } }): { string }
	local keys = {}
	for k in times do
		table.insert(keys, k)
	end
	table.sort(keys)
	return keys
end

local function isLaserKey(emitter: string): boolean
	return string.match(emitter, KEY_FAMILY) == RoomNames.RoomFamily.Lasers
end

local function rateRow(name: string, key: string, emitter: string, rate: number, cap: number)
	print(
		name
			.. "\t"
			.. key
			.. "\t"
			.. emitter
			.. "\t"
			.. string.format(RATE_FORMAT, rate)
			.. "\t"
			.. string.format(RATE_FORMAT, cap)
	)
end

-- one EMITTERRATE or LASER_EMITTERRATE row per emitter of the plan, in key order
local function emitterRows(key: string, plan: any)
	local times = emitterTimes(plan)
	for _, emitter in sortedKeys(times) do
		local name = if isLaserKey(emitter) then LASER_PREFIX .. "EMITTERRATE" else "EMITTERRATE"
		rateRow(name, key, emitter, highestRate(times[emitter]), flash.MaxRate)
	end
end

-- the highest emitter rate of a plan
local function planRate(plan: any): number
	local most = 0
	for _, times in emitterTimes(plan) do
		most = math.max(most, highestRate(times))
	end
	return most
end

-- one track's TRACK and LASER_TRACK rows, its EMITTERRATE and LASER_EMITTERRATE rows, its LASER_LOOK rows and its
-- CALMRATE row
local function printTrack(key: string, duration: number)
	local compiled: any = VenueTrack.compile(deps, key, duration, comfort, ClubWarn.new("compile", warnLine))
	local room = compiled.room
	local t = tally(key, room, room.flash)
	print("TRACK\t" .. table.concat(t.row, "\t"))
	print(LASER_PREFIX .. "TRACK\t" .. table.concat(t.laserRow, "\t"))
	emitterRows(key, room.flash)
	local names = {}
	for name in t.looks do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		print(LASER_PREFIX .. "LOOK\t" .. key .. "\t" .. name .. "\t" .. t.looks[name][1] .. "\t" .. t.looks[name][2])
	end
	print(
		"CALMRATE\t"
			.. key
			.. "\t"
			.. string.format(RATE_FORMAT, planRate(room.calmFlash))
			.. "\t"
			.. string.format(RATE_FORMAT, flash.CalmRate)
	)
end

print("TRACK\tkey\theadsA\theadsR\tarchA\tarchR\teventA\teventR\tfp")
print(LASER_PREFIX .. "TRACK\tkey\tlaserA\tlaserR\tfp")
print("EMITTERRATE\tkey\temitter\tmaxRate\tcap")
print(LASER_PREFIX .. "EMITTERRATE\tkey\temitter\tmaxRate\tcap")
print("CALMRATE\tkey\tmaxRate\tcalmCap")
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
