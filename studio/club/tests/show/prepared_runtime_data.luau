--!strict
-- Complete first-song payload rejects runtime values anywhere in ordinary, comfort or forced plans.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/prepared_runtime_data.luau kit studio/npc/tests/kit.luau
local VenueTrack = require("../../client/VenueTrack")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulRoom = require("../../client/SeoulRoom")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local TrackData = require("../../client/Show/TrackData")
local ShowTypes = require("../../client/Show/ShowTypes")
local VenueBeams = require("../../client/VenueBeams")
local RaveShow = require("../../client/RaveShow")
local ClubWarn = require("../../client/ClubWarn")
local kitSource, stubsSource = ...
local Kit = require("../KitShim")(kitSource, stubsSource)
local venue = Kit.ShowVenues.hanmadang
local key = "StadiumBigRoomHouseD" -- brief 45 complete first-song acceptance fixture
local function warnLine(message: string)
	print(message)
end
local warnOnce = ClubWarn.new("prepared_runtime_data", warnLine)
local beams = VenueBeams.of(venue, warnOnce)
local manifest = VenueBeams.manifest(SeoulManifest.build(SeoulPlan, Kit), beams, warnLine)
local deps: VenueTrack.Deps = {
	venueId = venue.Id,
	show = venue.Show,
	kit = VenueBeams.kit({ Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }, beams),
	manifest = manifest,
	hardTracks = Kit.Sound.Party[venue.Lists.Hard],
	tracks = TrackData,
	baselineSource = function(_id: string, _time: number, _beat: number): ShowTypes.BaselineLight
		return { intensity = 0 }
	end,
	speedScale = 1, -- Seoul manifest caps are the renderer's own, matching RaveRigVenue.OWN_CAPS.
	room = SeoulRoom.build(SeoulPlan, Kit, warnLine),
	trackCues = RaveShow.showCues(venue.Show.Cues, warnOnce),
	warn = warnLine,
}
local rate = venue.Show.Flash.MaxRate
local prepared = VenueTrack.prepare(deps, key, TrackData[key].duration, {
	{ flashMaxRate = rate, reduceMotion = false },
	{ flashMaxRate = rate, reduceMotion = true },
})
assert(prepared.ok, "complete first-song preparation failed")
local entries = 0
local plain: (unknown, string) -> ()
plain = function(value: unknown, path: string)
	local kind = type(value)
	assert(
		kind == "table" or kind == "number" or kind == "boolean" or kind == "string",
		path .. ": unsupported " .. kind
	)
	if type(value) == "table" then
		-- This dynamic validator narrows only the table container; every key and value is checked recursively.
		for field, child in value :: { [unknown]: unknown } do
			assert(type(field) == "string" or type(field) == "number", path .. ": invalid key")
			entries += 1
			plain(child, path .. "." .. tostring(field))
		end
	end
end
plain(prepared.value, "PreparedTrack")
print("PASS complete first-song plain payload: " .. entries .. " entries; ordinary, comfort and all forced scenes")
