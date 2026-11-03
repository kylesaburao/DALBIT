--!strict
-- Offline tests for the show core's spec-driven scenes (brief 41 item 15: ShowCore, ShowCompile, Scenes and the orbit
-- and hold_fan families) on the tests' synthetic rig (rig.luau) and the catalogue's heads rows (specs.luau): the new
-- names tables and the catalogue fixture's words, ORBIT and HAMMER run as specs matching their own paths exactly,
-- COUNTERPOINT as a pure catalogue row, the active share's lit subset, a grouping fallback's Downgraded reason, a
-- scene with no registered family or no spec failing new, evaluateForced (listed and unlisted scenes, comfort, a
-- scene the score never plays prepared on its first ask and cached equal to a fresh compile), a 4-beat cue through
-- both families, and a minimal synthesized analysis (beats from one BPM, one section, every curve
-- unknown) playing BASELINE, and two Shows from different configs evaluated interleaved agreeing with each alone
-- (answer 23: no module-level state is shared). Run from the repo root:
--     luau studio/club/tests/show/showspecs.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowCore = require("../../client/Show/ShowCore")
local Scenes = require("../../client/Show/Scenes")
local SceneTypes = require("../../client/Show/SceneTypes")
local Groupings = require("../../client/Show/Groupings")
local BeatMap = require("../../client/Show/BeatMap")
local OrbitFamily = require("../../client/Show/OrbitFamily")
local HoldFanFamily = require("../../client/Show/HoldFanFamily")
local Rows = require("./fixtures/scenespecs")
local Rig = require("./rig")
local Specs = require("./specs")

type ShowConfig = ShowTypes.ShowConfig
type Show = ShowTypes.Show
type SceneId = ShowTypes.SceneId
type SceneSpec = ShowTypes.SceneSpec
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type TrackAnalysis = ShowTypes.TrackAnalysis

local SCENE = ShowNames.SceneId
local REASON = ShowNames.Reason
local NORMAL: ComfortPolicy = { flashMaxRate = 3, reduceMotion = false }
local CALM: ComfortPolicy = { flashMaxRate = 3, reduceMotion = true }
local TIMES = { 0.5, 9, 17.25, 33, 47.5, 61, 75.75, 89 }

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function build(config: ShowConfig): Show
	local made = ShowCore.new(config)
	if not made.ok then
		error("ShowCore.new failed: " .. made.reason, 2)
	end
	return made.value
end

local function sameIntent(a: FixtureIntent, b: FixtureIntent, what: string)
	eq(a.fixtureId, b.fixtureId, what .. " id")
	eq(a.pan, b.pan, what .. " pan")
	eq(a.tilt, b.tilt, what .. " tilt")
	eq(a.speed, b.speed, what .. " speed")
	eq(a.intensity, b.intensity, what .. " intensity")
	eq(a.valid, b.valid, what .. " valid")
	eq(a.reason, b.reason, what .. " reason")
end

local function snapshot(show: Show, t: number, comfort: ComfortPolicy): { FixtureIntent }
	local out: { FixtureIntent } = {}
	show.evaluate(t, comfort, out)
	return out
end

local function forced(show: Show, scene: SceneId, t: number, comfort: ComfortPolicy): { FixtureIntent }
	local out: { FixtureIntent } = {}
	show.evaluateForced(scene, t, comfort, out)
	return out
end

local function sameShows(a: Show, b: Show, what: string)
	for _, comfort in { NORMAL, CALM } do
		for _, t in TIMES do
			local x, y = snapshot(a, t, comfort), snapshot(b, t, comfort)
			for i, intent in x do
				sameIntent(intent, y[i], string.format("%s t %s fixture %d", what, tostring(t), i))
			end
		end
	end
end

-- ORBIT's catalogue row matching the rig's config.orbit
local function orbitSpec(config: ShowConfig): SceneSpec
	local spec = Specs.spec(SCENE.Orbit, Rig.PIT)
	spec.spreadShare = config.orbit.radiusShare
	spec.periodBeats = config.orbit.periodBeats
	return spec
end

-- HAMMER's catalogue row matching the rig's config.hammer
local function hammerSpec(config: ShowConfig): SceneSpec
	local h = config.hammer
	local spec = Specs.spec(SCENE.Hammer, Rig.PIT, Specs.rigMirror())
	spec.periodBeats, spec.spreadShare = h.holdBeats, h.spreadShare
	spec.floor, spec.peak, spec.pulseEvery, spec.pulseWidth = h.floor, h.peak, h.every, h.width
	return spec
end

local function namesTable<V>(t: { [string]: V }, what: string): { [V]: boolean }
	eq(table.isfrozen(t), true, what .. " frozen")
	local seen: { [V]: boolean } = {}
	for _, v in t do
		eq(seen[v], nil, what .. " unique")
		seen[v] = true
	end
	return seen
end

test("the names tables hold every catalogue word", function()
	local scenes = namesTable(ShowNames.SceneId, "SceneId")
	local patterns = namesTable(ShowNames.Pattern, "Pattern")
	local groupings = namesTable(ShowNames.Grouping, "Grouping")
	local envelopes = namesTable(ShowNames.Envelope, "Envelope")
	local transitions = namesTable(ShowNames.Transition, "Transition")
	namesTable(ShowNames.SetKind, "SetKind")
	eq(#Rows, 16, "sixteen catalogue rows")
	for _, row in Rows do
		eq(scenes[row.sceneId], true, "scene " .. row.sceneId)
		eq(patterns[row.pattern], true, "pattern " .. row.pattern)
		eq(groupings[row.grouping], true, "grouping " .. row.grouping)
		eq(envelopes[row.envelope], true, "envelope " .. row.envelope)
		eq(transitions[row.entry], true, "entry " .. row.entry)
		eq(transitions[row.exit], true, "exit " .. row.exit)
	end
	local count = 0
	for _ in ShowNames.SceneId do
		count += 1
	end
	eq(count, 17, "sixteen presets and baseline")
end)

test("ORBIT and HAMMER as specs match their own paths exactly", function()
	local all = { SCENE.Baseline, SCENE.Orbit, SCENE.Hammer }
	local plain = Rig.config(all)
	plain.orbit.breathBeats = plain.orbit.periodBeats
	local specced = Rig.config(all)
	specced.orbit.breathBeats = specced.orbit.periodBeats
	specced.specs = { [SCENE.Orbit] = orbitSpec(specced), [SCENE.Hammer] = hammerSpec(specced) }
	sameShows(build(plain), build(specced), "specs")
	local empty = Rig.config(all)
	empty.specs = {}
	sameShows(build(Rig.config(all)), build(empty), "an empty spec table")
end)

test("COUNTERPOINT is a pure catalogue row: orbiting, steady, every head lit", function()
	local config = Rig.config({ SCENE.Counterpoint })
	config.fits[SCENE.Counterpoint] = { energy = 0.65, fluidity = 0.7, rare = false }
	config.specs = { [SCENE.Counterpoint] = Specs.spec(SCENE.Counterpoint, Rig.PIT) }
	local show = build(config)
	local peak = Specs.row(SCENE.Counterpoint).peak
	for _, t in TIMES do
		for i, intent in snapshot(show, t, NORMAL) do
			eq(intent.valid, true, "valid " .. i)
			eq(intent.intensity, math.min(peak, Rig.HARD_MAX), "steady peak " .. i)
			eq(intent.color, nil, "the venue's colour")
			assert(intent.reason ~= nil or (intent.pan ~= nil and intent.tilt ~= nil), "aims " .. i)
		end
	end
end)

test("the active share lights a stable subset per cue (answer 17)", function()
	local config = Rig.config({ SCENE.Counterpoint })
	config.fits[SCENE.Counterpoint] = { energy = 0.65, fluidity = 0.7, rare = false }
	local spec = Specs.spec(SCENE.Counterpoint, Rig.PIT)
	spec.activeShare = 0.25
	config.specs = { [SCENE.Counterpoint] = spec }
	local show = build(config)
	local beat = 60 / Rig.BPM
	for k = 0, 7 do
		local start = k * Rig.PHRASE * beat
		local a, b = snapshot(show, start + 1, NORMAL), snapshot(show, start + 9, NORMAL)
		local lit = 0
		for i, intent in a do
			if intent.intensity > 0 then
				lit += 1
			end
			eq(intent.intensity > 0, b[i].intensity > 0, "the same heads through the cue " .. k)
			eq(intent.valid, true, "dark heads stay valid")
		end
		eq(lit, 3, "ceil(0.25 x 12) lit in cue " .. k)
	end
end)

test("a grouping fallback reports Downgraded", function()
	local config = Rig.config({ SCENE.Hammer })
	config.specs = { [SCENE.Hammer] = Specs.spec(SCENE.Hammer, Rig.PIT) }
	local show = build(config)
	local downgraded = 0
	for _, intent in snapshot(show, 20, NORMAL) do
		if intent.reason == REASON.Downgraded then
			downgraded += 1
		end
	end
	assert(downgraded > 0, "mirror_pairs without a plane falls back, reason Downgraded")
end)

test("a listed scene with no family or no spec fails new", function()
	local config = Rig.config({ SCENE.Baseline, SCENE.Rest })
	config.fits[SCENE.Rest] = { energy = 0.08, fluidity = 0.9, rare = false }
	local bare = ShowCore.new(config)
	eq(bare.ok, false, "no spec")
	if not bare.ok then
		eq(bare.reason, REASON.InvalidInput, "no spec reason")
	end
	config.specs = { [SCENE.Rest] = Specs.spec(SCENE.Rest, Rig.PIT) }
	eq(Scenes.family(Specs.row(SCENE.Rest).pattern), nil, "hold has no family yet")
	local unregistered = ShowCore.new(config)
	eq(unregistered.ok, false, "no family")
	if not unregistered.ok then
		eq(unregistered.reason, REASON.InvalidInput, "no family reason")
	end
	local bad = Rig.config({ SCENE.Counterpoint })
	bad.fits[SCENE.Counterpoint] = { energy = 0.65, fluidity = 0.7, rare = false }
	local spec = Specs.spec(SCENE.Counterpoint, Rig.PIT)
	spec.activeShare = 0
	bad.specs = { [SCENE.Counterpoint] = spec }
	eq(ShowCore.new(bad).ok, false, "a zero active share")
	local events = Rig.config({ SCENE.Baseline })
	events.eventBeats = { 4, 2 }
	eq(ShowCore.new(events).ok, false, "event beats out of order")
end)

test("evaluateForced plays a listed scene over the whole track, an unlisted one invalid", function()
	local config = Rig.config({ SCENE.Baseline, SCENE.Orbit, SCENE.Hammer, SCENE.Counterpoint })
	config.fits[SCENE.Counterpoint] = { energy = 0.65, fluidity = 0.7, rare = false }
	config.specs = { [SCENE.Counterpoint] = Specs.spec(SCENE.Counterpoint, Rig.PIT) }
	local show, again = build(config), build(config)
	local baselineOnly = build(Rig.config({ SCENE.Baseline }))
	for _, t in TIMES do
		for _, scene: SceneId in { SCENE.Baseline, SCENE.Orbit, SCENE.Hammer, SCENE.Counterpoint } do
			local a, b = forced(show, scene, t, NORMAL), forced(again, scene, t, NORMAL)
			for i, intent in a do
				sameIntent(intent, b[i], scene .. " deterministic " .. i)
				eq(intent.valid, true, scene .. " valid " .. i)
			end
			for i, intent in forced(show, scene, t, CALM) do
				if intent.speed ~= nil then
					assert(intent.speed <= Rig.CALM, scene .. " calm speed " .. i)
				end
			end
		end
		local base, plain = forced(show, SCENE.Baseline, t, NORMAL), snapshot(baselineOnly, t, NORMAL)
		for i, intent in base do
			sameIntent(intent, plain[i], "forced BASELINE is BASELINE " .. i)
		end
		for i, intent in forced(show, SCENE.Supernova, t, NORMAL) do
			eq(intent.valid, false, "unlisted invalid " .. i)
			eq(intent.reason, REASON.InvalidInput, "unlisted reason " .. i)
			eq(intent.intensity, 0, "unlisted dark " .. i)
		end
	end
	eq(show.evaluateForced(SCENE.Orbit, 0 / 0, NORMAL, {}), #config.manifest.fixtures, "a NaN time writes every intent")
end)

test("a listed scene the score never plays is prepared on its first forced ask, cached as a fresh compile", function()
	local function config(): ShowConfig
		local c = Rig.config({ SCENE.Baseline, SCENE.Hammer })
		c.fits[SCENE.Hammer] = { energy = 0.9, fluidity = 0.12, rare = true }
		c.planner = { rareBudget = 0, maxRepeat = 99, repetitionPenalty = 0, presetRevision = 1 }
		return c
	end
	local show = build(config())
	for _, cue in show.score.cues do
		eq(cue.sceneId, SCENE.Baseline, "the score never plays HAMMER")
	end
	local plain = build(Rig.config({ SCENE.Baseline }))
	for _, t in TIMES do
		local a, b = snapshot(show, t, NORMAL), snapshot(plain, t, NORMAL)
		for i, intent in a do
			sameIntent(intent, b[i], "the score plays as BASELINE alone " .. i)
		end
	end
	for k = #TIMES, 1, -1 do
		local t = TIMES[k]
		local fresh = forced(build(config()), SCENE.Hammer, t, NORMAL)
		for _ = 1, 2 do
			for i, intent in forced(show, SCENE.Hammer, t, NORMAL) do
				sameIntent(intent, fresh[i], "cached forced HAMMER " .. i)
				eq(intent.valid, true, "valid " .. i)
			end
		end
	end
	for _ = 1, 2 do
		for i, intent in forced(show, SCENE.Orbit, 20, NORMAL) do
			eq(intent.reason, REASON.InvalidInput, "an unlisted scene, asked twice " .. i)
			eq(intent.valid, false, "invalid " .. i)
		end
	end
end)

test("a 4-beat cue compiles through both families (cues aren't phrases)", function()
	local config = Rig.config({})
	local fixtures = config.manifest.fixtures
	local made = BeatMap.fromAnalysis(config.analysis)
	assert(made.ok, "beat map")
	local map = made.value
	local zone = config.manifest.zones[1]
	local rests: { ShowTypes.RestPose }, aims: { boolean } = {}, {}
	for i, f in fixtures do
		local rest = f.rest
		assert(rest ~= nil, "the rig's heads have rests")
		rests[i] = rest
		aims[i] = Groupings.aims(f)
	end
	local cue =
		{ id = "4", sceneId = SCENE.Ignition, startBeat = 64, endBeat = 68, variation = 7, variationKey = "00000007" }
	local cases: { { family: SceneTypes.PatternFamily, spec: SceneSpec } } = {
		{ family = OrbitFamily, spec = orbitSpec(config) },
		{ family = HoldFanFamily, spec = hammerSpec(config) },
	}
	for _, case in cases do
		local family, spec = case.family, case.spec
		eq(family.valid(spec, { [zone.id] = zone }), true, "valid")
		local prepared = family.prepare({
			sceneId = SCENE.Ignition,
			spec = spec,
			fixtures = fixtures,
			rests = rests,
			aims = aims,
			zones = { [zone.id] = zone },
			zone = zone,
			map = map,
			shortestBeat = 60 / Rig.BPM,
			grouped = Groupings.form(fixtures, spec.grouping, zone, spec.groups, spec.mirror),
		})
		local compiled = prepared.compile(cue, 1)
		local t0 = assert(BeatMap.timeAt(map, 64))
		for i = 1, #fixtures do
			local pan, tilt, speed, reason = compiled.aim(i, t0 + 0.5, 65, 1)
			eq(speed, 1, "speed " .. i)
			assert((pan ~= nil and tilt ~= nil) or reason ~= nil, "aim or reason " .. i)
		end
	end
end)

test("two Shows share no state: interleaved equals each alone (answer 23)", function()
	local function first(): ShowConfig
		local config = Rig.config({ SCENE.Baseline, SCENE.Orbit, SCENE.Counterpoint })
		config.fits[SCENE.Counterpoint] = { energy = 0.65, fluidity = 0.7, rare = false }
		local spec = Specs.spec(SCENE.Counterpoint, Rig.PIT)
		spec.activeShare = 0.4
		config.specs = { [SCENE.Counterpoint] = spec }
		return config
	end
	local function second(): ShowConfig
		local config = Rig.config({ SCENE.Baseline, SCENE.Hammer })
		config.seed = 7
		config.analysis = Rig.analysis(150)
		for _ = 1, 3 do
			table.remove(config.manifest.fixtures)
		end
		config.specs = { [SCENE.Hammer] = hammerSpec(config) }
		return config
	end
	local aloneA, aloneB = build(first()), build(second())
	local expectA, expectB = {}, {}
	for k, t in TIMES do
		expectA[k] = { snapshot(aloneA, t, NORMAL), forced(aloneA, SCENE.Counterpoint, t, CALM) }
		expectB[k] = { snapshot(aloneB, t, NORMAL), forced(aloneB, SCENE.Hammer, t, CALM) }
	end
	local a, b = build(first()), build(second())
	for k, t in TIMES do
		local gotB = snapshot(b, t, NORMAL)
		local gotA = snapshot(a, t, NORMAL)
		local forcedA = forced(a, SCENE.Counterpoint, t, CALM)
		local forcedB = forced(b, SCENE.Hammer, t, CALM)
		for i, intent in gotA do
			sameIntent(intent, expectA[k][1][i], "A " .. i)
			sameIntent(forcedA[i], expectA[k][2][i], "A forced " .. i)
		end
		for i, intent in gotB do
			sameIntent(intent, expectB[k][1][i], "B " .. i)
			sameIntent(forcedB[i], expectB[k][2][i], "B forced " .. i)
		end
	end
end)

-- a track with no data beyond its tempo: beats from one BPM, one whole-track section, every curve unknown
local function synthesized(bpm: number, seconds: number, phrases: { number }): TrackAnalysis
	local beat = 60 / bpm
	local beats, downbeats = {}, {}
	local count = math.floor(seconds / beat)
	for i = 0, count do
		table.insert(beats, i * beat)
		if i % 4 == 0 and i < count then
			table.insert(downbeats, i)
		end
	end
	local C = ShowNames.Curve
	return {
		key = "synthesized",
		revision = 1,
		duration = seconds,
		beats = beats,
		firstBeat = 0,
		downbeats = downbeats,
		phrases = phrases,
		sections = {
			{
				startBeat = 0,
				endBeat = count,
				label = ShowNames.SectionLabel.Unknown,
				energy = nil,
				confidence = 0,
				reason = REASON.Unknown,
			},
		},
		curves = {},
		missing = {
			[C.Rms] = REASON.Unknown,
			[C.Bass] = REASON.Unknown,
			[C.Mid] = REASON.Unknown,
			[C.High] = REASON.Unknown,
			[C.Energy] = REASON.Unknown,
		},
		confidence = nil,
		reason = REASON.Unknown,
	}
end

test("a minimal synthesized analysis plays BASELINE", function()
	for _, phrases in { {}, { 0 } } do
		local config = Rig.config({ SCENE.Baseline })
		config.analysis = synthesized(124, 180, phrases)
		local show = build(config)
		eq(#show.score.cues, 1, "one cue")
		eq(show.score.cues[1].sceneId, SCENE.Baseline, "BASELINE")
		eq(show.score.fallback, if #phrases == 0 then REASON.Unknown else nil, "fallback")
		for _, t in { 0, 12.5, 90, 179 } do
			for i, intent in snapshot(show, t, NORMAL) do
				eq(intent.valid, true, "valid " .. i)
				assert(intent.pan ~= nil and intent.tilt ~= nil, "scans " .. i)
			end
		end
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " show specs test(s) failed: " .. table.concat(failed, "; "))
end
