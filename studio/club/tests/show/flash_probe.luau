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
--   LASER_LOOK: the laser onsets accepted and refused per laser look.
-- TRACK holds no laser value and LASER_ lines only laser values. ROOMRATE is neither: the guard keeps one budget for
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

-- one track's TRACK, LASER_TRACK and ROOMRATE rows and its LASER_LOOK rows
local function printTrack(key: string, duration: number)
	local compiled: any = VenueTrack.compile(deps, key, duration, comfort, ClubWarn.new("compile", warnLine))
	local room = compiled.room
	local row, laserRow = { key }, { key }
	local looks: { [string]: { number } } = {}
	local fingerprint, laserFingerprint, maxCount = 0, 0, 0
	for _, family in FAMILIES do
		local isLaser = family == RoomNames.RoomFamily.Lasers
		local accepted, refused, familyFingerprint = 0, 0, 0
		for _, onset in room.onsets[family] or {} do
			local ok = FlashGuard.accepted(room.flash, RoomShow.requestId(family :: any, onset.id))
			if ok then
				accepted += 1
				maxCount = math.max(maxCount, FlashGuard.count(room.flash, onset.time - flash.Window, onset.time))
				familyFingerprint = (familyFingerprint + math.floor(onset.time * FINGERPRINT_SCALE) * #family)
					% FINGERPRINT_MOD
			else
				refused += 1
			end
			if isLaser then
				local look = string.match(onset.id, LOOK_PATTERN) or LOOK_UNKNOWN
				local counts = looks[look]
				if counts == nil then
					counts = { 0, 0 }
					looks[look] = counts
				end
				counts[if ok then 1 else 2] += 1
			end
		end
		local into = if isLaser then laserRow else row
		table.insert(into, tostring(accepted))
		table.insert(into, tostring(refused))
		if isLaser then
			laserFingerprint = (laserFingerprint + familyFingerprint) % FINGERPRINT_MOD
		else
			fingerprint = (fingerprint + familyFingerprint) % FINGERPRINT_MOD
		end
	end
	table.insert(row, tostring(fingerprint))
	table.insert(laserRow, tostring(laserFingerprint))
	print("TRACK\t" .. table.concat(row, "\t"))
	print(LASER_PREFIX .. "TRACK\t" .. table.concat(laserRow, "\t"))
	local rate = string.format(RATE_FORMAT, maxCount / flash.Window)
	print("ROOMRATE\t" .. key .. "\t" .. rate .. "\t" .. string.format(RATE_FORMAT, flash.MaxRate))
	local names = {}
	for name in looks do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		print(LASER_PREFIX .. "LOOK\t" .. key .. "\t" .. name .. "\t" .. looks[name][1] .. "\t" .. looks[name][2])
	end
end

print("TRACK\tkey\theadsA\theadsR\tarchA\tarchR\teventA\teventR\tfp")
print(LASER_PREFIX .. "TRACK\tkey\tlaserA\tlaserR\tfp")
print("ROOMRATE\tkey\tmaxRate\tcap")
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
