--!strict
-- Independent serialized prepared-show parity over the Seoul rig's heads in the generated plan.
-- Run from the repository root:
-- python3 studio/gates/luau_bundle.py studio/club/tests/show/prepared_parity.luau kit studio/npc/tests/kit.luau studio/club/client/VenueShow.luau studio/club/client/VenueTrack.luau studio/club/client/Show/ShowCore.luau studio/club/client/Show/ShowCompile.luau
-- The authoritative VenueTrack compiler is the oracle. Every comparison checks exact
-- fields, not a rounded digest; the oracle's frame is copied before the candidate steps, so a shared buffer shows.
local VenueShow = require("../../client/VenueShow")
local VenueTrack = require("../../client/VenueTrack")
local PreparedTypes = require("../../client/PreparedTrackTypes")
local Index = require("../../client/PreparedNumerics/Index")
local NumericalTypes = require("../../client/PreparedSceneData")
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
local kitSource, stubsSource, venueSource, trackSource, coreSource, compileSource, externalFullReference = ...
local Kit = require("../KitShim")(kitSource, stubsSource)

type Comfort = ShowTypes.ComfortPolicy
type Session = VenueShow.Session
type PreparedTrack = PreparedTypes.PreparedTrack
type Numerics = NumericalTypes.TrackNumerics

type Live = { intensity: number, color: ShowTypes.Vec3 }
type Pair = { oracle: Session, hydrated: Session, reference: Session?, live: Live, compileCalls: { count: number } }

local KEY = "StadiumBigRoomHouseD" -- first complete-song acceptance fixture from brief 45
local VENUE = Kit.ShowVenues.hanmadang
local FLASH_RATE = VENUE.Show.Flash.MaxRate
local NORMAL: Comfort = { flashMaxRate = FLASH_RATE, reduceMotion = false }
local REDUCED: Comfort = { flashMaxRate = VENUE.Show.Flash.CalmRate, reduceMotion = true }
local SCENE = ShowNames.SceneId
local passed, failed = 0, {}
local warnings: { string } = {}
local function warnCollect(message: string)
	table.insert(warnings, message)
end
-- Every oracle shares one scene memo (prepared_parity_probe's contract); the candidates stay on the required modules.
local sources: Probe.Sources = { venue = venueSource, track = trackSource, core = coreSource, compile = compileSource }
local sceneMemo: Probe.SceneMemo = {}
local oracleProbe = Probe.new(sources, sceneMemo)
local beams = VenueBeams.of(VENUE, ClubWarn.new("prepared_parity", warnCollect))
local manifest = VenueBeams.manifest(SeoulManifest.build(SeoulPlan, Kit), beams, warnCollect)
local kit = VenueBeams.kit({ Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }, beams)
local data = Index.get(VENUE.Id, KEY)
assert(data ~= nil, "generated first-slice payload missing")
local payload: Numerics = data
-- An external experiment driver may explicitly supply the preserved full artifact.
-- Default repository tests require only the shipped numerical index and compiler.
local fullReference: PreparedTrack? = externalFullReference
local fullUntouched = Fixture.copy(fullReference)
local legacy: { value: PreparedTrack? } = { value = fullReference }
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

local function deps(live: Live, prepared: Numerics?, compileCalls: { count: number }?): VenueShow.Deps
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
		numerics = if prepared ~= nil
			then function(key: string): Numerics?
				return if key == KEY then prepared else nil
			end
			else nil,
	}
end

local function newPair(comfort: Comfort, custom: Numerics?): Pair
	local live: Live = { intensity = 0.17, color = { x = 0.2, y = 0.4, z = 0.8 } }
	local compileCalls = { count = 0 }
	local oracle = oracleProbe.module.new(deps(live, nil, nil))
	local hydrated = VenueShow.new(deps(live, if custom ~= nil then custom else payload, compileCalls))
	assert(oracle.prepare(KEY, nil, comfort), "oracle prepare failed")
	assert(hydrated.prepare(KEY, nil, comfort), "hydrated prepare failed")
	local reference: Session? = nil
	if fullReference ~= nil then
		local referenceDeps = deps(live, nil, nil)
		referenceDeps.prepared = function(_key: string): PreparedTrack?
			return fullReference
		end
		local session = VenueShow.new(referenceDeps)
		assert(session.prepare(KEY, nil, comfort), "external full reference prepare failed")
		reference = session
	end
	return { oracle = oracle, hydrated = hydrated, reference = reference, live = live, compileCalls = compileCalls }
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
	local actual = pair.hydrated.step(input)
	local label =
		string.format("%s @ %.17g calm=%s scene=%s", KEY, time, tostring(comfort.reduceMotion), tostring(scene))
	Fixture.sameFrame(actual, expected, label .. ".frame")
	if pair.reference ~= nil then
		Fixture.sameFrame(pair.reference.step(input), expected, label .. ".externalFullReference")
	end
	Fixture.sameState(track(pair.hydrated), track(pair.oracle), label .. ".state")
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
	Fixture.same(fullReference, fullUntouched, "external full reference mutated")
end

test("exact oracle comparison preserves nonfinite sentinels and rejects lossy values", function()
	Fixture.same(math.huge, math.huge, "positive infinity")
	Fixture.same(-math.huge, -math.huge, "negative infinity")
	assert(not pcall(Fixture.same, math.huge, -math.huge, "infinity sign"), "opposite infinities compared equal")
	assert(not pcall(Fixture.same, 0, -0.0, "zero sign"), "signed zero compared equal")
	assert(not pcall(Fixture.same, 1, 1 + 2 ^ -52, "adjacent doubles"), "adjacent doubles compared equal")
	assert(not pcall(Fixture.same, 0 / 0, 0 / 0, "NaN"), "NaN compared equal")
end)

test("exact comparison names the full path and the exact reason on failure", function()
	-- Catches a lost nesting level, a wrong separator, a reordered check or a lost position
	-- prefix in the text a parity failure shows.
	local function failure(actual: unknown, expected: unknown, live: boolean?): string
		local compareWith: (unknown, unknown, string) -> () = if live then Fixture.sameLive else Fixture.same
		local ok, message = pcall(function(): unknown
			compareWith(actual, expected, "root")
			return nil
		end)
		assert(not ok, "difference compared equal")
		local raised = tostring(message)
		local text = string.match(raised, "^.-:%d+: (.*)$")
		assert(text ~= nil, "failure lost its chunk:line position: " .. raised)
		return text
	end
	local nested = failure({ a = { b = { 1, 2 } } }, { a = { b = { 1, 3 } } })
	assert(nested == "root.a.b.2: expected 3, got 2", nested)
	local unexpected = failure({ a = { b = 1, c = 2 } }, { a = { b = 1 } })
	assert(unexpected == "root.a.c: unexpected key", unexpected)
	local signedZero = failure({ a = { b = -0.0 } }, { a = { b = 0 } })
	assert(signedZero == "root.a.b: signed zero differs", signedZero)
	-- A live comparison raises the same text, and treats a function value as Fixture.copy does: absent.
	local function noop() end
	Fixture.sameLive({ a = { b = 1, f = noop } }, { a = { b = 1 } }, "root")
	Fixture.sameLive({ a = { b = 1 } }, { a = { b = 1, f = noop } }, "root")
	Fixture.same(Fixture.copy({ a = { b = 1, f = noop } }), { a = { b = 1 } }, "root")
	local liveNested = failure({ a = { b = { 1, 2 } } }, { a = { b = { 1, 3 } } }, true)
	assert(liveNested == "root.a.b.2: expected 3, got 2", liveNested)
	local liveUnexpected = failure({ a = { b = 1, c = 2 } }, { a = { b = 1, c = noop } }, true)
	assert(liveUnexpected == "root.a.c: unexpected key", liveUnexpected)
	local liveZero = failure({ a = { b = -0.0 } }, { a = { b = 0 } }, true)
	assert(liveZero == "root.a.b: signed zero differs", liveZero)
	local liveMissing = failure({ a = { b = noop } }, { a = { b = 1 } }, true)
	assert(liveMissing == "root.a.b: expected 1, got nil", liveMissing)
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
		assert(
			pair.compileCalls.count == 3,
			"supported policy changes did not retain exactly one room compile per change"
		)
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
		assert(pair.compileCalls.count == #Fixture.scenes(oracle), "forced room construction was not cached per scene")
	end
	mutationCheck()
end)

test("explicit custom sparse flash policy preserves the compiler's results", function()
	local sparse: Comfort = { flashMaxRate = NORMAL.flashMaxRate / 12, reduceMotion = false }
	local pair = newPair(sparse)
	compareStatic(pair)
	for _, time in Fixture.times(track(pair.oracle)) do
		compare(pair, time, sparse, nil, false)
	end
	assert(pair.compileCalls.count == 1, "sparse ordinary playback repeated room construction")
	for _, scene: ShowTypes.SceneId in Fixture.scenes(track(pair.oracle)) do
		compare(pair, TrackData[KEY].duration / 2, sparse, scene, true)
	end
	mutationCheck()
end)

-- This legacy API control is constructed offline when no explicit full reference
-- was supplied. It is not a shipped asset or the numerical candidate's load path.
local function legacyPayload(): PreparedTrack
	if legacy.value == nil then
		local live: Live = { intensity = 0.17, color = { x = 0.2, y = 0.4, z = 0.8 } }
		local made = oracleProbe.track.prepare(deps(live, nil, nil), KEY, TrackData[KEY].duration, { NORMAL, REDUCED })
		assert(made.ok, "legacy full control preparation failed")
		legacy.value = made.value
	end
	return legacy.value :: PreparedTrack
end

test("unsupported development comfort falls back once with a diagnostic and preserves output", function()
	local unsupported: Comfort = { flashMaxRate = NORMAL.flashMaxRate / 12, reduceMotion = false }
	local beforeWarnings = #warnings
	local live: Live = { intensity = 0.17, color = { x = 0.2, y = 0.4, z = 0.8 } }
	local compileCalls = { count = 0 }
	local legacyDeps = deps(live, nil, compileCalls)
	legacyDeps.prepared = function(_key: string): PreparedTrack?
		return legacyPayload()
	end
	local pair: Pair = {
		oracle = oracleProbe.module.new(deps(live, nil, nil)),
		hydrated = VenueShow.new(legacyDeps),
		live = live,
		compileCalls = compileCalls,
	}
	assert(
		pair.oracle.prepare(KEY, nil, unsupported) and pair.hydrated.prepare(KEY, nil, unsupported),
		"legacy fallback prepare failed"
	)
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

test("the numerical loader rejects the full-payload contract explicitly", function()
	local live: Live = { intensity = 0.5, color = { x = 0.1, y = 0.2, z = 0.3 } }
	local invalid = (legacyPayload() :: unknown) :: Numerics
	local ok, reason = pcall(function(): unknown
		VenueTrack.compileNumerics(deps(live, nil, nil), invalid, NORMAL, ClubWarn.new("prepared_parity", warnCollect))
		return nil
	end)
	assert(
		not ok and string.find(tostring(reason), "expected compact scene-numerics contract", 1, true) ~= nil,
		"old full shape was not explicitly rejected by the numerical loader"
	)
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
	required.numerics = function(_key: string): Numerics?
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

test("NoData withholds saved shipped analysis and preserves the intentional live BASELINE", function()
	local live: Live = { intensity = 0.4, color = { x = 0.7, y = 0.2, z = 0.1 } }
	local analyses = table.clone(TrackData)
	analyses[KEY] = nil
	local calls, loads = { count = 0 }, { count = 0 }
	local oracleDeps, candidateDeps = deps(live, nil, nil), deps(live, payload, calls)
	oracleDeps.tracks, candidateDeps.tracks = analyses, analyses
	candidateDeps.requiredPrepared = { [KEY] = true }
	candidateDeps.numerics = function(key: string): Numerics?
		loads.count += 1
		return if key == KEY then payload else nil
	end
	local oracle, candidate = VenueShow.new(oracleDeps), VenueShow.new(candidateDeps)
	local warned = #warnings
	local duration = TrackData[KEY].duration
	assert(oracle.prepare(KEY, duration, NORMAL) and candidate.prepare(KEY, duration, NORMAL), "NoData was rejected")
	assert(loads.count == 0, "NoData consulted saved analysis")
	local saidNoAnalysis = false
	for i = warned + 1, #warnings do
		if string.find(warnings[i], "has no Show/TrackData analysis", 1, true) ~= nil then
			saidNoAnalysis = true
		end
	end
	assert(saidNoAnalysis, "NoData lost its intentional no-analysis diagnostic")
	local function compareNoData(time: number)
		local input: VenueShow.Input =
			{ trackKey = KEY, duration = duration, songTime = time, comfort = NORMAL, jumped = true }
		local expected, actual = Fixture.frame(oracle.step(input)), candidate.step(input)
		Fixture.same(Fixture.frame(actual), expected, "NoData exact frame")
		assert(actual.headCount == #manifest.fixtures, "NoData lost baseline heads")
		local a, b = candidate.trackOf(KEY), oracle.trackOf(KEY)
		assert(a ~= nil and b ~= nil and a.heads ~= nil, "NoData has no track")
		Fixture.same(Fixture.state(a), Fixture.state(b), "NoData exact state")
		Fixture.same(candidate.sceneAt(KEY, time, nil), oracle.sceneAt(KEY, time, nil), "NoData sceneAt")
		for _, cue in a.heads.score.cues do
			assert(cue.sceneId == SCENE.Baseline, "NoData played saved choreography")
		end
	end
	for _, share in { 0, 1 / 4, 3 / 4, 1 / 8, 1 } do
		compareNoData(duration * share)
	end
	live.intensity, live.color = 0.8, { x = 0.2, y = 0.9, z = 0.4 }
	compareNoData(duration / 2)
	assert(loads.count == 0 and calls.count <= 1, "NoData eagerly prepared saved or unrelated work")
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
	local fresh = oracleProbe.module.new(deps(pair.live, nil, nil))
	local input: VenueShow.Input =
		{ trackKey = KEY, songTime = at, comfort = NORMAL, jumped = true, scene = SCENE.Baseline }
	Fixture.same(now, Fixture.frame(fresh.step(input)), "fresh compiler baseline")
	assert(pair.compileCalls.count == 1, "BASELINE repeated ordinary room construction")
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
		a.compileCalls.count == 1 and b.compileCalls.count == 2 and reentry.compileCalls.count == 1,
		"interleaving or reentry repeated cached room construction"
	)
	mutationCheck()
end)

test("known numerical loading and reentry skip expensive scene preparation and retain cheap construction", function()
	local probe = Probe.new(sources, sceneMemo)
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
	assert((probe.calls[Probe.EntryPoints.Family] or 0) == 0, "expensive family.prepareData ran on numerical path")
	for name, count in probe.calls do
		if string.sub(name, 1, #Probe.FamilyScenePrefix) == Probe.FamilyScenePrefix then
			assert(count == 0, name .. " ran during numerical playback/reentry")
		end
	end
	for _, name in Probe.EntryPoints do
		if name ~= Probe.EntryPoints.Family then
			print(string.format("INFO  retained construction %s calls=%d", name, probe.calls[name] or 0))
		end
	end
	mutationCheck()
	print(string.format("INFO  calibrated planner entry points=%d; expensive family preparation calls=0", calibrated))
end)

print(string.format("INFO  diagnostic warnings=%d", #warnings))
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("prepared_parity: " .. table.concat(failed, ", "))
end
