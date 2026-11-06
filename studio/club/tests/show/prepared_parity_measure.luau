--!strict
-- One fresh-process numerical-stage experiment, not the behavior parity suite.
-- Run from the repo root after extracting the original first-key seconds into the named text file:
-- python3 studio/gates/luau_bundle.py studio/club/tests/show/prepared_parity_measure.luau kit studio/npc/tests/kit.luau /private/tmp/prepared-parity-original-first-seconds.txt
-- The text file is derived from the recorded profile, never a repeated original34 run.
local bootstrapStarted = os.clock()
local VenueShow = require("../../client/VenueShow")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulRoom = require("../../client/SeoulRoom")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local NumericalTypes = require("../../client/PreparedSceneData")
local TrackData = require("../../client/Show/TrackData")
local VenueBeams = require("../../client/VenueBeams")
local RaveShow = require("../../client/RaveShow")
local ClubWarn = require("../../client/ClubWarn")
local kitSource, stubsSource, originalSecondsSource = ...
local Kit = require("../KitShim")(kitSource, stubsSource)
local key = "StadiumBigRoomHouseD"
local venue = Kit.ShowVenues.hanmadang
local originalSeconds = tonumber(originalSecondsSource)
assert(originalSeconds ~= nil and originalSeconds > 0, "pass the recorded original first-key seconds")
local function fail(message: string)
	error(message)
end
local beams = VenueBeams.of(venue, ClubWarn.new("prepared_parity_measure", fail))
local manifest = VenueBeams.manifest(SeoulManifest.build(SeoulPlan, Kit), beams, fail)
local policy: ShowTypes.ComfortPolicy = { flashMaxRate = venue.Show.Flash.MaxRate, reduceMotion = false }
local deps: VenueShow.Deps = {
	venueId = venue.Id,
	show = venue.Show,
	kit = VenueBeams.kit({ Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }, beams),
	manifest = manifest,
	hardTracks = Kit.Sound.Party[venue.Lists.Hard],
	tracks = TrackData,
	baselineSource = function(_id: string, _time: number, _beat: number): ShowTypes.BaselineLight
		return { intensity = 0 }
	end,
	speedScale = 1,
	room = SeoulRoom.build(SeoulPlan, Kit, fail),
	trackCues = RaveShow.showCues(venue.Show.Cues, ClubWarn.new("prepared_parity_measure", fail)),
	warn = fail,
}
local function memoryKiB(): number?
	local ok, count = pcall(function(): unknown
		return gcinfo()
	end)
	return if ok and type(count) == "number" then count else nil
end
local bootstrapSeconds = os.clock() - bootstrapStarted
local beforeLoadKiB = memoryKiB()
local requireStarted = os.clock()
local Index = require("../../client/PreparedNumerics/Index")
local requireSeconds = os.clock() - requireStarted
local decodeStarted = os.clock()
local data = Index.get(venue.Id, key)
local decodeSeconds = os.clock() - decodeStarted
assert(data ~= nil and data.kind == NumericalTypes.Kind, "no compact first-track payload")
local afterLoadKiB = memoryKiB()
deps.numerics = function(requested: string): NumericalTypes.TrackNumerics?
	return if requested == key then data else nil
end
local prepareStarted = os.clock()
local session = VenueShow.new(deps)
assert(session.prepare(key, nil, policy), "numerical requested-track preparation failed")
local prepareSeconds = os.clock() - prepareStarted
local afterPrepareKiB = memoryKiB()
local track = session.trackOf(key)
assert(track ~= nil and track.config ~= nil, "no numerical track config")
local forcedMaxSeconds, forcedTotalSeconds = 0, 0
for _, scene: ShowTypes.SceneId in track.config.scenes do
	assert(track.forced[scene] == nil, "first-force case already cached")
	local forcedStarted = os.clock()
	session.step({
		trackKey = key,
		songTime = TrackData[key].duration / 2,
		comfort = policy,
		jumped = true,
		scene = scene,
	})
	local seconds = os.clock() - forcedStarted
	forcedMaxSeconds = math.max(forcedMaxSeconds, seconds)
	forcedTotalSeconds += seconds
	print(string.format("FIRST_FORCE scene=%s seconds=%.17g", scene, seconds))
end
local reentryStarted = os.clock()
local reentry = VenueShow.new(deps)
assert(reentry.prepare(key, nil, policy), "numerical reentry prepare failed")
local reentrySeconds = os.clock() - reentryStarted
local afterForcesAndReentryKiB = memoryKiB()
local requestedSeconds = decodeSeconds + prepareSeconds
print(
	string.format(
		"MEASURE key=%s fixtures=%d bootstrapSeconds=%.17g registryRequireSeconds=%.17g payloadDecodeSeconds=%.17g requestedPrepareSeconds=%.17g requestedLoadAndPrepareSeconds=%.17g totalColdPackageAndPrepareSeconds=%.17g originalPrepareSeconds=%.17g prepareRemovedShare=%.17g loadAndPrepareRemovedShare=%.17g reentrySeconds=%.17g firstForcedMaxSeconds=%.17g firstForcedTotalSeconds=%.17g",
		key,
		#manifest.fixtures,
		bootstrapSeconds,
		requireSeconds,
		decodeSeconds,
		prepareSeconds,
		requestedSeconds,
		requireSeconds + requestedSeconds,
		originalSeconds,
		1 - prepareSeconds / originalSeconds,
		1 - requestedSeconds / originalSeconds,
		reentrySeconds,
		forcedMaxSeconds,
		forcedTotalSeconds
	)
)
print(
	string.format(
		"MEMORY unit=KiB beforeLoad=%s afterLoad=%s afterPrepare=%s afterForcesAndReentry=%s forcedGC=false includesUncollectedGarbage=true",
		tostring(beforeLoadKiB),
		tostring(afterLoadKiB),
		tostring(afterPrepareKiB),
		tostring(afterForcesAndReentryKiB)
	)
)
print("DONE numerical first-track measurement; elapsed os.clock intervals, not OS CPU or live arrival")
