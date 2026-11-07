--!strict
-- Bounded representative exact parity for every configured shipped venue/key.
-- Full first-song boundaries live in prepared_parity; real one-shots live in
-- prepared_parity_events. This is behavioral comparison, not a repeated profile.
-- python3 studio/gates/luau_bundle.py studio/club/tests/show/prepared_parity_repertoire.luau kit studio/npc/tests/kit.luau
local VenueShow = require("../../client/VenueShow")
local VenueTrack = require("../../client/VenueTrack")
local VenueLists = require("../../client/VenueLists")
local VenueBeams = require("../../client/VenueBeams")
local Index = require("../../client/PreparedNumerics/Index")
local NumericalTypes = require("../../client/PreparedSceneData")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseRoom = require("../../client/EclipseRoom")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulRoom = require("../../client/SeoulRoom")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local BeatMap = require("../../client/Show/BeatMap")
local TrackData = require("../../client/Show/TrackData")
local RaveShow = require("../../client/RaveShow")
local ClubWarn = require("../../client/ClubWarn")
local Fixture = require("./prepared_parity_fixture")
local kitSource, stubSource = ...
local Kit, Plan = require("../KitShim")(kitSource, stubSource)
local BOUNDARY_BUDGET = 24 -- sampled edges per key; every score cue also gets its own midpoint
local total, frames = 0, 0
local warnings: { string } = {}
local function warnCollect(message: string)
	table.insert(warnings, message)
end
local function getTrack(session: VenueShow.Session, key: string): VenueTrack.Track
	local value = session.trackOf(key)
	assert(value ~= nil, "no prepared track: " .. key)
	return value
end
for _, venue in { Kit.ShowVenues.hanmadang, Kit.ShowVenues.eclipse } do
	local isStadium = venue.Id == Kit.ShowVenues.hanmadang.Id
	local keys = VenueLists.keys({ [venue.Id] = venue }, Kit.Sound.Playlists, Kit.Sound.Party, venue.Id)
	table.sort(keys)
	local beams = VenueBeams.of(venue, ClubWarn.new("prepared_parity_repertoire", warnCollect))
	local manifest = if isStadium then SeoulManifest.build(SeoulPlan, Kit) else EclipseManifest.build(Plan, Kit)
	manifest = VenueBeams.manifest(manifest, beams, warnCollect)
	local room = if isStadium
		then SeoulRoom.build(SeoulPlan, Kit, warnCollect)
		else EclipseRoom.build(Plan, Kit, warnCollect)
	local base: VenueShow.Deps = {
		venueId = venue.Id,
		show = venue.Show,
		kit = VenueBeams.kit({ Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }, beams),
		manifest = manifest,
		hardTracks = Kit.Sound.Party[venue.Lists.Hard],
		tracks = TrackData,
		baselineSource = function(_id: string, _time: number, _beat: number): ShowTypes.BaselineLight
			return { intensity = 0.37, color = { x = 0.2, y = 0.6, z = 0.8 } }
		end,
		speedScale = if isStadium then 1 else EclipseManifest.speedScale(Kit.ClubLife.Rave.Cones),
		room = room,
		trackCues = RaveShow.showCues(venue.Show.Cues, ClubWarn.new("prepared_parity_repertoire", warnCollect)),
		warn = warnCollect,
	}
	local normal: ShowTypes.ComfortPolicy = { flashMaxRate = venue.Show.Flash.MaxRate, reduceMotion = false }
	local calm: ShowTypes.ComfortPolicy = { flashMaxRate = venue.Show.Flash.CalmRate, reduceMotion = true }
	local configured, forcedCoverage = {}, {}
	for ordinal, key in keys do
		local data = Index.get(venue.Id, key)
		assert(
			data ~= nil and Index.supported(venue.Id, key),
			"missing shipped numerical data: " .. venue.Id .. "/" .. key
		)
		assert(
			data.kind == NumericalTypes.Kind
				and data.duration == TrackData[key].duration
				and data.analysisRevision == TrackData[key].revision,
			"wrong numerical identity/duration/revision: " .. key
		)
		Fixture.assertFrozen(data)
		local untouched = Fixture.copy(data)
		local candidateDeps = table.clone(base)
		candidateDeps.numerics = function(requested: string): NumericalTypes.TrackNumerics?
			return if requested == key then data else nil
		end
		candidateDeps.requiredPrepared = { [key] = true }
		local oracle, candidate = VenueShow.new(base), VenueShow.new(candidateDeps)
		assert(oracle.prepare(key, nil, normal) and candidate.prepare(key, nil, normal), "prepare failed: " .. key)
		local track = getTrack(oracle, key)
		assert(track.heads ~= nil and track.beats ~= nil and track.config ~= nil, "oracle has no score")
		Fixture.same((getTrack(candidate, key).heads :: ShowTypes.Show).score, track.heads.score, key .. ".score")
		local function compare(
			time: number,
			policy: ShowTypes.ComfortPolicy,
			scene: ShowTypes.SceneId?,
			jumped: boolean
		)
			local input: VenueShow.Input =
				{ trackKey = key, songTime = time, comfort = policy, scene = scene, jumped = jumped }
			local expected = Fixture.frame(oracle.step(input))
			Fixture.same(Fixture.frame(candidate.step(input)), expected, venue.Id .. "/" .. key .. ".frame")
			Fixture.same(Fixture.state(getTrack(candidate, key)), Fixture.state(getTrack(oracle, key)), key .. ".state")
			Fixture.same(candidate.sceneAt(key, time, scene), oracle.sceneAt(key, time, scene), key .. ".sceneAt")
			frames += 1
		end
		local edges = Fixture.times(track)
		local times: { number } = { edges[1], 0, TrackData[key].duration, edges[#edges] }
		local stride = math.max(1, math.ceil(#edges / BOUNDARY_BUDGET))
		for i = 1, #edges, stride do
			table.insert(times, edges[i])
		end
		for _, cue in track.heads.score.cues do
			local at = BeatMap.timeAt(track.beats, (cue.startBeat + cue.endBeat) / 2)
			assert(at ~= nil, "cue has no time")
			table.insert(times, at)
		end
		table.sort(times)
		for _, time in times do
			compare(time, normal, nil, false)
		end
		compare(TrackData[key].duration / 3, calm, nil, true)
		compare(TrackData[key].duration * 2 / 3, calm, nil, false)
		compare(TrackData[key].duration / 2, normal, nil, true)
		local scenes = Fixture.scenes(track)
		local selected: { [ShowTypes.SceneId]: boolean } = {}
		for offset = 0, 1 do
			selected[scenes[((ordinal - 1) * 2 + offset) % #scenes + 1]] = true
		end
		for _, scene: ShowTypes.SceneId in scenes do
			configured[scene] = true
			local specs = track.config.specs
			if scene ~= ShowNames.SceneId.Baseline and specs ~= nil and specs[scene] ~= nil then
				assert(data.scenes[scene] ~= nil, "missing configured scene numeric data: " .. key .. "/" .. scene)
			end
			if selected[scene] or (ordinal == #keys and forcedCoverage[scene] == nil) then
				compare(TrackData[key].duration / 2, normal, scene, true)
				compare(TrackData[key].duration / 3, calm, scene, true)
				forcedCoverage[scene] = true
			end
		end
		compare(TrackData[key].duration / 2, normal, nil, true)
		Fixture.same(data, untouched, "numerical payload mutated: " .. key)
		total += 1
		print(
			string.format(
				"PASS  repertoire %s/%s duration=%.17g cues=%d",
				venue.Id,
				key,
				data.duration,
				#track.heads.score.cues
			)
		)
	end
	local sceneCount = 0
	for scene in configured do
		assert(forcedCoverage[scene], "no forced output coverage for " .. venue.Id .. "/" .. scene)
		sceneCount += 1
	end
	print(string.format("INFO venue=%s keys=%d configuredAndForcedScenes=%d", venue.Id, #keys, sceneCount))
end
print(string.format("INFO representativeFrames=%d diagnostics=%d", frames, #warnings))
print(string.format("%d passed, 0 failed", total))
