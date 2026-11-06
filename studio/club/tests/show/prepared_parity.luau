--!strict
-- Independent serialized prepared-show parity over the current 168-head Seoul rig.
-- Run from the repository root:
-- python3 studio/gates/luau_bundle.py studio/club/tests/show/prepared_parity.luau kit studio/npc/tests/kit.luau studio/club/client/VenueShow.luau studio/club/client/VenueTrack.luau studio/club/client/Show/ShowCore.luau studio/club/client/Show/ShowCompile.luau
-- The authoritative VenueTrack compiler is the oracle. Every comparison checks exact
-- fields, not a rounded digest; frame observations are copied before buffers are reused.
local VenueShow = require("../../client/VenueShow")
local VenueTrack = require("../../client/VenueTrack")
local PreparedTypes = require("../../client/PreparedTrackTypes")
local Index = require("../../client/PreparedData/Index")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulRoom = require("../../client/SeoulRoom")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local RoomTypes = require("../../client/Show/RoomTypes")
local RoomShow = require("../../client/Show/RoomShow")
local BeatMap = require("../../client/Show/BeatMap")
local ShowNames = require("../../client/Show/ShowNames")
local TrackData = require("../../client/Show/TrackData")
local VenueBeams = require("../../client/VenueBeams")
local RaveShow = require("../../client/RaveShow")
local ClubWarn = require("../../client/ClubWarn")
local Fixture = require("./prepared_parity_fixture")
local Probe = require("./prepared_parity_probe")
local kitSource, stubsSource, venueSource, trackSource, coreSource, compileSource = ...
local Kit = require("../KitShim")(kitSource, stubsSource)

type Comfort = ShowTypes.ComfortPolicy
type Session = VenueShow.Session
type PreparedTrack = PreparedTypes.PreparedTrack

type Live = { intensity: number, color: ShowTypes.Vec3 }
type Pair = { oracle: Session, hydrated: Session, live: Live, compileCalls: { count: number } }

local KEY = "StadiumBigRoomHouseD" -- first complete-song acceptance fixture from brief 45
local VENUE = Kit.ShowVenues.hanmadang
local FLASH_RATE = VENUE.Show.Flash.MaxRate
local NORMAL: Comfort = { flashMaxRate = FLASH_RATE, reduceMotion = false }
local REDUCED: Comfort = { flashMaxRate = FLASH_RATE, reduceMotion = true }
local SCENE = ShowNames.SceneId
local passed, failed = 0, {}
local warnings: { string } = {}
local function warnCollect(message: string)
	table.insert(warnings, message)
end
local beams = VenueBeams.of(VENUE, ClubWarn.new("prepared_parity", warnCollect))
local manifest = VenueBeams.manifest(SeoulManifest.build(SeoulPlan, Kit), beams, warnCollect)
local kit = VenueBeams.kit({ Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }, beams)
local data = Index.get(VENUE.Id, KEY)
assert(data ~= nil, "generated first-slice payload missing")
local payload: PreparedTrack = data
local untouched = Fixture.copy(payload)

local function test(name: string, run: () -> ())
	local ok, err = pcall(function(): unknown
		run()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function deps(live: Live, prepared: PreparedTrack?, compileCalls: { count: number }?): VenueShow.Deps
	local room = SeoulRoom.build(SeoulPlan, Kit, warnCollect)
	if compileCalls ~= nil then
		local atmosphere = room.atmosphere
		room = table.clone(room)
		room.atmosphere = function(key: string, clock: RoomTypes.BeatClock): RoomShow.AtmosphereConfig
			compileCalls.count += 1
			return atmosphere(key, clock)
		end
	end
	return {
		venueId = VENUE.Id,
		show = VENUE.Show,
		kit = kit,
		manifest = manifest,
		hardTracks = Kit.Sound.Party[VENUE.Lists.Hard],
		tracks = TrackData,
		baselineSource = function(_id: string, _time: number, _beat: number): ShowTypes.BaselineLight
			return { intensity = live.intensity, color = live.color }
		end,
		speedScale = 1, -- SeoulManifest caps are the renderer's own, per RaveRigVenue.OWN_CAPS.
		room = room,
		trackCues = RaveShow.showCues(VENUE.Show.Cues, ClubWarn.new("prepared_parity", warnCollect)),
		warn = warnCollect,
		prepared = if prepared ~= nil
			then function(key: string): PreparedTrack?
				return if key == KEY then prepared else nil
			end
			else nil,
	}
end

local function newPair(comfort: Comfort, custom: PreparedTrack?): Pair
	local live: Live = { intensity = 0.17, color = { x = 0.2, y = 0.4, z = 0.8 } }
	local compileCalls = { count = 0 }
	local oracle = VenueShow.new(deps(live, nil, nil))
	local hydrated = VenueShow.new(deps(live, if custom ~= nil then custom else payload, compileCalls))
	assert(oracle.prepare(KEY, nil, comfort), "oracle prepare failed")
	assert(hydrated.prepare(KEY, nil, comfort), "hydrated prepare failed")
	return { oracle = oracle, hydrated = hydrated, live = live, compileCalls = compileCalls }
end

local function track(session: Session): VenueTrack.Track
	local value = session.trackOf(KEY)
	assert(value ~= nil, "no prepared track")
	return value
end

local function compare(pair: Pair, time: number, comfort: Comfort, scene: ShowTypes.SceneId?, jumped: boolean)
	local input: VenueShow.Input =
		{ trackKey = KEY, songTime = time, comfort = comfort, scene = scene, jumped = jumped }
	local expected = Fixture.frame(pair.oracle.step(input))
	local actual = Fixture.frame(pair.hydrated.step(input))
	local label =
		string.format("%s @ %.17g calm=%s scene=%s", KEY, time, tostring(comfort.reduceMotion), tostring(scene))
	Fixture.same(actual, expected, label .. ".frame")
	Fixture.same(Fixture.state(track(pair.hydrated)), Fixture.state(track(pair.oracle)), label .. ".state")
	Fixture.same(pair.hydrated.sceneAt(KEY, time, scene), pair.oracle.sceneAt(KEY, time, scene), label .. ".sceneAt")
end

local function compareStatic(pair: Pair)
	local expected, actual = track(pair.oracle), track(pair.hydrated)
	assert(expected.heads ~= nil and actual.heads ~= nil, "missing heads")
	Fixture.same(actual.heads.score, expected.heads.score, "score")
	Fixture.same(actual.scenes, expected.scenes, "configured scenes")
	Fixture.same(actual.onsetTimes, expected.onsetTimes, "head onset times")
	Fixture.same(actual.refused, expected.refused, "head flash refusals")
	Fixture.same(Fixture.copy(actual.room), Fixture.copy(expected.room), "complete room data")
	Fixture.same(actual.beats, expected.beats, "beat map")
	assert(#actual.out == 0 and #expected.out == 0, "prepare wrote output")
end

local function mutationCheck()
	Fixture.same(payload, untouched, "serialized payload mutated")
end

test("exact oracle comparison preserves nonfinite sentinels and rejects lossy values", function()
	Fixture.same(math.huge, math.huge, "positive infinity")
	Fixture.same(-math.huge, -math.huge, "negative infinity")
	assert(not pcall(Fixture.same, math.huge, -math.huge, "infinity sign"), "opposite infinities compared equal")
	assert(not pcall(Fixture.same, 0, -0.0, "zero sign"), "signed zero compared equal")
	assert(not pcall(Fixture.same, 1, 1 + 2 ^ -52, "adjacent doubles"), "adjacent doubles compared equal")
	assert(not pcall(Fixture.same, 0 / 0, 0 / 0, "NaN"), "NaN compared equal")
end)

test("serialized first slice uses the complete current Seoul fixture", function()
	local planHeads = 0
	for _, fixture in SeoulPlan.Production.Fixtures do
		if fixture.Family == SeoulPlan.Production.Names.Family.Head then
			planHeads += 1
		end
	end
	assert(#manifest.fixtures == planHeads and planHeads > 0, "incomplete stadium manifest")
	assert(Index.supported(VENUE.Id, KEY), "shipped first-slice key not supported")
	Fixture.assertFrozen(payload)
	print(string.format("INFO  %s fixtures=%d", KEY, #manifest.fixtures))
end)

for _, initial in { NORMAL, REDUCED } do
	test("ordinary exact boundaries and settings toggles from calm=" .. tostring(initial.reduceMotion), function()
		local pair = newPair(initial)
		compareStatic(pair)
		local times = Fixture.times(track(pair.oracle))
		assert(#times > #TrackData[KEY].sections, "boundary coverage is empty")
		for _, time in times do
			compare(pair, time, initial, nil, false)
		end
		-- Settings exposes ReduceMotion as a boolean; flash rate is the rig's cap.
		-- Exercise each allowed value after entry, then return to the initial value.
		for _, policy in { NORMAL, REDUCED, initial } do
			for _, share in { 0, 1 / 4, 1 / 2, 3 / 4, 1 } do
				compare(pair, TrackData[KEY].duration * share, policy, nil, true)
			end
		end
		for _, invalid in { -math.huge, math.huge, 0 / 0 } do
			compare(pair, invalid, initial, nil, true)
		end
		assert(pair.compileCalls.count == 0, "matched generated policy invoked room planner")
		mutationCheck()
		print(string.format("INFO  boundary cases=%d calm=%s", #times, tostring(initial.reduceMotion)))
	end)
end

test("every configured forced scene agrees under both comfort modes and when cleared", function()
	for _, policy in { NORMAL, REDUCED } do
		local pair = newPair(policy)
		local oracle = track(pair.oracle)
		assert(oracle.heads ~= nil and oracle.beats ~= nil, "missing score")
		for _, scene: ShowTypes.SceneId in Fixture.scenes(oracle) do
			local times = { 0, TrackData[KEY].duration }
			for _, cue in oracle.heads.score.cues do
				local midpoint = (cue.startBeat + cue.endBeat) / 2
				local at = BeatMap.timeAt(oracle.beats, midpoint)
				assert(at ~= nil, "cue time missing")
				table.insert(times, at)
			end
			for _, time in times do
				compare(pair, time, policy, scene, false)
			end
			local expected, actual = track(pair.oracle).forced[scene], track(pair.hydrated).forced[scene]
			if type(expected) == "table" and type(actual) == "table" then
				Fixture.same(Fixture.copy(actual.room), Fixture.copy(expected.room), "complete forced room " .. scene)
			end
			compare(pair, TrackData[KEY].duration / 2, policy, nil, true)
		end
		assert(pair.compileCalls.count == 0, "forced scene invoked room planner")
	end
	mutationCheck()
end)

test("explicit custom sparse flash policy preserves the compiler's results", function()
	-- A lower supported compiler input probes policy variation beyond the two
	-- player settings values; this is development data, not a shipped cap claim.
	local sparse: Comfort = { flashMaxRate = NORMAL.flashMaxRate / 12, reduceMotion = false }
	local live: Live = { intensity = 0.17, color = { x = 0.2, y = 0.4, z = 0.8 } }
	local made = VenueTrack.prepare(deps(live, nil, nil), KEY, TrackData[KEY].duration, { sparse })
	assert(made.ok, "custom policy preparation failed")
	local custom = made.value
	local before = Fixture.copy(custom)
	local pair = newPair(sparse, custom)
	compareStatic(pair)
	for _, time in Fixture.times(track(pair.oracle)) do
		compare(pair, time, sparse, nil, false)
	end
	for _, scene: ShowTypes.SceneId in Fixture.scenes(track(pair.oracle)) do
		compare(pair, TrackData[KEY].duration / 2, sparse, scene, true)
	end
	assert(pair.compileCalls.count == 0, "matching custom policy invoked room planner")
	Fixture.same(custom, before, "custom prepared payload mutated")
	mutationCheck()
end)

test("unsupported development comfort falls back once with a diagnostic and preserves output", function()
	local unsupported: Comfort = { flashMaxRate = NORMAL.flashMaxRate / 12, reduceMotion = false }
	local beforeWarnings = #warnings
	local pair = newPair(unsupported)
	assert(#warnings > beforeWarnings, "unsupported policy gave no diagnostic")
	assert(pair.compileCalls.count == 1, "unsupported policy did not compile only the requested room")
	compareStatic(pair)
	local warned = #warnings
	for _, time in Fixture.times(track(pair.oracle)) do
		compare(pair, time, unsupported, nil, false)
	end
	assert(pair.compileCalls.count == 1, "unsupported policy repeatedly compiled during ordinary playback")
	assert(#warnings == warned, "unsupported policy repeated its diagnostic")
	for _, scene: ShowTypes.SceneId in Fixture.scenes(track(pair.oracle)) do
		compare(pair, TrackData[KEY].duration / 2, unsupported, scene, true)
		local count = pair.compileCalls.count
		compare(pair, TrackData[KEY].duration / 2, unsupported, scene, false)
		assert(pair.compileCalls.count == count, "development forced scene repeatedly compiled")
	end
	mutationCheck()
end)

test("an unknown development requested track preserves BASELINE with an explicit bounded fallback", function()
	local key = "PreparedParityDevelopmentTrack" -- deliberately absent from shipped analysis and the generated index
	assert(TrackData[key] == nil and not Index.supported(VENUE.Id, key), "development key is shipped")
	local live: Live = { intensity = 0.4, color = { x = 0.7, y = 0.2, z = 0.1 } }
	local compileCalls = { count = 0 }
	local oracle = VenueShow.new(deps(live, nil, nil))
	local hydrated = VenueShow.new(deps(live, payload, compileCalls))
	local beforeWarnings = #warnings
	local duration = TrackData[KEY].duration
	assert(
		oracle.prepare(key, duration, NORMAL) and hydrated.prepare(key, duration, NORMAL),
		"development track refused"
	)
	assert(#warnings > beforeWarnings, "development track gave no diagnostic")
	local warned, compiles = #warnings, compileCalls.count
	for _, share in { 0, 1 / 4, 3 / 4, 1 / 8, 1 } do
		local input: VenueShow.Input =
			{ trackKey = key, duration = duration, songTime = duration * share, comfort = NORMAL, jumped = true }
		Fixture.same(
			Fixture.frame(hydrated.step(input)),
			Fixture.frame(oracle.step(input)),
			"development fallback frame"
		)
	end
	assert(
		compileCalls.count == compiles and compiles <= 1,
		"development track triggered repeated or repertoire preparation"
	)
	assert(#warnings == warned, "development fallback repeatedly warned")
	mutationCheck()
end)

test("a required shipped key missing from the package is rejected with no compiler fallback", function()
	local live: Live = { intensity = 0.5, color = { x = 0.1, y = 0.2, z = 0.3 } }
	local calls = { count = 0 }
	local required = deps(live, nil, calls)
	required.prepared = function(_key: string): PreparedTrack?
		return nil
	end
	required.requiredPrepared = { [KEY] = true }
	local beforeWarnings = #warnings
	local session = VenueShow.new(required)
	assert(not session.prepare(KEY, nil, NORMAL), "missing required shipped data was accepted")
	assert(#warnings > beforeWarnings, "missing required shipped data gave no diagnostic")
	assert(calls.count == 0 and session.trackOf(KEY) == nil, "required missing key silently ran compiler")
	mutationCheck()
end)

test("live BASELINE values remain bound after hydration and agree with a fresh compiler", function()
	local pair = newPair(NORMAL)
	local at = TrackData[KEY].duration / 2
	compare(pair, at, NORMAL, SCENE.Baseline, true)
	local before = Fixture.frame(
		pair.hydrated.step({ trackKey = KEY, songTime = at, comfort = NORMAL, jumped = true, scene = SCENE.Baseline })
	)
	pair.live.intensity = 0.83
	pair.live.color = { x = 0.9, y = 0.1, z = 0.3 }
	compare(pair, at, NORMAL, SCENE.Baseline, true)
	local now = Fixture.frame(
		pair.hydrated.step({ trackKey = KEY, songTime = at, comfort = NORMAL, jumped = true, scene = SCENE.Baseline })
	)
	assert(not pcall(Fixture.same, now, before, "baseline must change"), "live baseline did not affect output")
	local fresh = VenueShow.new(deps(pair.live, nil, nil))
	local input: VenueShow.Input =
		{ trackKey = KEY, songTime = at, comfort = NORMAL, jumped = true, scene = SCENE.Baseline }
	Fixture.same(now, Fixture.frame(fresh.step(input)), "fresh compiler baseline")
	assert(pair.compileCalls.count == 0, "BASELINE invoked room planner")
	mutationCheck()
end)

test("forward/backward seeks, pause, interleaved sessions and fresh reentry remain independent", function()
	local a, b = newPair(NORMAL), newPair(REDUCED)
	local duration = TrackData[KEY].duration
	for _, share in { 0, 1 / 4, 3 / 4, 3 / 4, 1 / 8, 7 / 8, 0, 1 } do
		local time = duration * share
		compare(a, time, NORMAL, nil, true)
		local before = Fixture.copy(track(a.hydrated))
		local cursors = Fixture.state(track(a.hydrated))
		compare(b, duration - time, REDUCED, SCENE.Orbit, true)
		Fixture.same(Fixture.copy(track(a.hydrated)), before, "interleaved track A changed")
		Fixture.same(Fixture.state(track(a.hydrated)), cursors, "interleaved cursors A changed")
	end
	compare(a, duration / 2, NORMAL, nil, false)
	compare(a, duration / 2, NORMAL, nil, false)
	local ta, tb = track(a.hydrated), track(b.hydrated)
	assert(
		not rawequal(ta, tb) and not rawequal(ta.out, tb.out) and not rawequal(ta.held, tb.held),
		"shared output buffers"
	)
	assert(ta.room ~= nil and tb.room ~= nil and not rawequal(ta.room.output, tb.room.output), "shared room output")
	local reentry = newPair(NORMAL)
	compare(reentry, duration / 2, NORMAL, SCENE.Baseline, true)
	assert(not rawequal(track(reentry.hydrated), ta), "reentry reused the discarded track")
	assert(
		a.compileCalls.count + b.compileCalls.count + reentry.compileCalls.count == 0,
		"reentry invoked room planner"
	)
	mutationCheck()
end)

test("known serialized hydration and reentry call no heavy planner entry points", function()
	local probe = Probe.new({ venue = venueSource, track = trackSource, core = coreSource, compile = compileSource })
	local live: Live = { intensity = 0.5, color = { x = 0.1, y = 0.2, z = 0.3 } }
	local calibration = probe.module.new(deps(live, nil, nil))
	assert(calibration.prepare(KEY, nil, NORMAL), "counter calibration compile failed")
	calibration.step({
		trackKey = KEY,
		songTime = TrackData[KEY].duration / 2,
		comfort = NORMAL,
		jumped = true,
		scene = SCENE.Orbit,
	})
	local calibrated = 0
	for _, name in Probe.EntryPoints do
		assert((probe.calls[name] or 0) > 0, "uncalibrated planner counter: " .. name)
		calibrated += 1
	end
	assert(calibrated > 0, "planner probe failed to observe the authoritative compiler")
	table.clear(probe.calls)
	for _ = 1, 2 do
		local session = probe.module.new(deps(live, payload, nil))
		assert(session.prepare(KEY, nil, NORMAL), "instrumented hydration failed")
		local scenes = Fixture.scenes(track(session))
		for _, policy in { NORMAL, REDUCED, NORMAL } do
			for _, scene: ShowTypes.SceneId in scenes do
				for _, share in { 1 / 4, 3 / 4, 1 / 8 } do
					session.step({
						trackKey = KEY,
						songTime = TrackData[KEY].duration * share,
						comfort = policy,
						jumped = true,
						scene = scene,
					})
				end
			end
		end
	end
	for name, count in probe.calls do
		assert(count == 0, name .. " ran during known-song hydration/playback/reentry")
	end
	mutationCheck()
	print(string.format("INFO  calibrated planner entry points=%d; hydrated calls=0", calibrated))
end)

print(string.format("INFO  diagnostic warnings=%d", #warnings))
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("prepared_parity: " .. table.concat(failed, ", "))
end
