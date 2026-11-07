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
	{ flashMaxRate = venue.Show.Flash.CalmRate, reduceMotion = true },
})
assert(prepared.ok, "complete first-song preparation failed")
-- Each forced room's static data is shared across policy entries, not compiled again.
for _, variants in prepared.value.forced do
	assert(#variants == 2, "forced policy coverage")
	assert(variants[1].room == variants[2].room, "forced room data duplicated across policies")
end
-- Ordinary and forced cues for a scene share the exact per-scene numerical preparation.
for _, id: ShowTypes.SceneId in prepared.value.heads.config.scenes do
	local scene = prepared.value.heads.compiled.scenes[id]
	if scene ~= nil then
		local forced = prepared.value.heads.forced[id]
		assert(forced ~= nil and forced.scenes[id] == scene, "scene preparation duplicated across ordinary/forced")
	end
end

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

-- Unsupported development inputs preserve the requested room and never start a repertoire warm-up.
local VenueShow = require("../../client/VenueShow")
local calls = 0
local room = deps.room
assert(room ~= nil, "first-song fixture has no room")
local countedRoom = table.clone(room)
countedRoom.atmosphere = function(track: string, clock)
	calls += 1
	return room.atmosphere(track, clock)
end
local injected = table.clone(deps)
injected.room = countedRoom
injected.requiredPrepared = { [key] = true }
injected.prepared = function(requested: string)
	return if requested == key then prepared.value else nil
end
local normal: ShowTypes.ComfortPolicy = { flashMaxRate = rate, reduceMotion = false }
local custom: ShowTypes.ComfortPolicy = { flashMaxRate = rate / 12, reduceMotion = false }
local session = VenueShow.new(injected)
assert(session.prepare(key, nil, normal), "saved prepare failed")
assert(calls == 0, "saved prepare compiled the room")
local function step(policy: ShowTypes.ComfortPolicy)
	return session.step({ trackKey = key, songTime = 3, comfort = policy, jumped = false })
end
assert(step(custom).room ~= nil, "unsupported policy lost the room")
assert(calls == 1, "unsupported policy did not compile exactly the requested room")
step(custom)
assert(calls == 1, "ordinary repeated frame compiled again")
assert(step(normal).room ~= nil and calls == 1, "supported policy did not return to saved room")
local dev: string? = nil
for candidate in TrackData do
	if candidate ~= key then
		dev = candidate
		break
	end
end
assert(dev ~= nil, "no development fixture key")
assert(session.prepare(dev, nil, normal), "off-list development track was disabled")
assert(calls == 2, "development fallback compiled more than the requested track")
session.prepare(dev, nil, normal)
assert(calls == 2, "development cached prepare compiled again")
local missing = table.clone(injected)
missing.prepared = function(_requested: string)
	return nil
end
assert(not VenueShow.new(missing).prepare(key, nil, normal), "missing required package was accepted")
print("PASS bounded development track/policy fallback and required-package rejection")

-- The compact experiment keeps the full prepared object only as an oracle.
local compact = VenueTrack.extractNumerics(prepared.value)
local before = os.clock()
local candidate = VenueTrack.compileNumerics(deps, compact, normal, warnOnce)
local residual = os.clock() - before
assert(candidate.heads ~= nil, "compact candidate has no heads")
local reference = VenueTrack.hydrate(deps, prepared.value, normal, warnOnce)
assert(reference.heads ~= nil, "full oracle has no heads")
local function sameHeads(left: { ShowTypes.FixtureIntent }, right: { ShowTypes.FixtureIntent })
	assert(#left == #right, "compact fixture count")
	for i, a in left do
		local b = right[i]
		assert(
			a.fixtureId == b.fixtureId
				and a.pan == b.pan
				and a.tilt == b.tilt
				and a.speed == b.speed
				and a.intensity == b.intensity
				and a.valid == b.valid
				and a.reason == b.reason
				and a.beamWidth == b.beamWidth,
			"compact head differs"
		)
		local x, y = a.color, b.color
		assert((x == nil) == (y == nil), "compact color presence")
		if x ~= nil and y ~= nil then
			assert(x.x == y.x and x.y == y.y and x.z == y.z, "compact color")
		end
	end
end
local forcedTotal, forcedMax = 0, 0
for _, id: ShowTypes.SceneId in prepared.value.heads.config.scenes do
	local started = os.clock()
	candidate.heads.evaluateForced(id, 3, normal, candidate.out)
	VenueTrack.forcedRoom(deps, candidate, id, warnOnce)
	local elapsed = os.clock() - started
	forcedTotal += elapsed
	forcedMax = math.max(forcedMax, elapsed)
	reference.heads.evaluateForced(id, 3, normal, reference.out)
	sameHeads(candidate.out, reference.out)
end
for _, policy in { normal, { flashMaxRate = venue.Show.Flash.CalmRate, reduceMotion = true } } do
	for _, time in { 0, 3, 17.5, 41, 56.25, 70, 99 } do
		candidate.heads.evaluate(time, policy, candidate.out)
		reference.heads.evaluate(time, policy, reference.out)
		sameHeads(candidate.out, reference.out)
	end
end
print(
	string.format(
		"PASS compact scene numerics residual %.6fs; forced first-use sum %.6fs max %.6fs (in-memory data, cold require/decode excluded)",
		residual,
		forcedTotal,
		forcedMax
	)
)
