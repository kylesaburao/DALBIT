--!strict
-- Offline tests for the room composer (studio/club/client/Show/RoomShow.luau) over a synthetic two-minute track on a
-- non-uniform beat map, sixteen cues of SCENE_BEATS beats, one per scene row in fixtures/roomspecs.luau: every scene
-- evaluates with every family's intent, compiles are deterministic, each emitter's accepted flashes stand at least 1 /
-- the flash params' maxRate apart, the lasers' and the architecture's onsets name every projector and domain (no
-- family-wide key), every accepted laser and architecture onset finds its accepted entry from the time
-- the family rebuilds per frame, BASELINE and times outside the score give no intent, two shows from different configs
-- evaluate independently when interleaved, and evaluate allocates nothing. Run from the repo root:
--     luau studio/club/tests/show/roomshow.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The params are the
-- tests' own small values, so the expectations don't move when a venue is tuned.
local Beat = require("../../client/Show/Beat")
local BeatMap = require("../../client/Show/BeatMap")
local FlashGuard = require("../../client/Show/FlashGuard")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackCues = require("../../client/Show/TrackCues")
local rows = require("./fixtures/roomspecs")

type RoomConfig = RoomShow.RoomConfig
type RoomShowT = RoomShow.RoomShow
type RoomInputs = RoomTypes.RoomInputs
type RoomFamily = RoomTypes.RoomFamily
type SceneId = ShowTypes.SceneId
type LaserLook = RoomTypes.LaserLook
type EventSequence = RoomNames.EventSequence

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

local Scene = ShowNames.SceneId
local Family = RoomNames.RoomFamily
local EventFamily = RoomNames.EventFamily
local A: RoomTypes.RoomAccent = RoomNames.Accent.AccentA
local B: RoomTypes.RoomAccent = RoomNames.Accent.AccentB

-- the scenes in the catalogue's order, one cue each
local SCENES: { SceneId } = {
	Scene.Rest,
	Scene.Nocturne,
	Scene.Orbit,
	Scene.Tidal,
	Scene.Hypnosis,
	Scene.Machine,
	Scene.Hammer,
	Scene.Fracture,
	Scene.Convergence,
	Scene.Void,
	Scene.Bloom,
	Scene.Ignition,
	Scene.Supernova,
	Scene.Afterglow,
	Scene.Counterpoint,
	Scene.Finale,
}
local SCENE_BEATS = 16
local LAST_BEAT = #SCENES * SCENE_BEATS
local PER_BAR = 4
-- the tempo: BASE_PERIOD seconds a beat, swinging by WOBBLE over WOBBLE_BEATS beats, so the 256 beats last two minutes
-- and no two knot segments are alike
local BASE_PERIOD = 120 / LAST_BEAT
local WOBBLE = 0.03
local WOBBLE_BEATS = 7
-- the frame step for sweeps, in seconds
local FRAME = 1 / 30
-- the flash limit's test policy: each emitter's flashes a second, and the gates' tolerance, under half its gap
local MAX_RATE = 3
local TOLERANCE = 1 / 32
-- the allocation check's evaluations and its margin in KB
local ALLOC_RUNS = 2000
local ALLOC_MARGIN_KB = 1

local function beatTimes(): { number }
	local times = { 0 }
	for b = 1, LAST_BEAT do
		table.insert(times, times[b] + BASE_PERIOD + WOBBLE * math.sin(b / WOBBLE_BEATS))
	end
	return times
end

local TIMES = beatTimes()

local function timeOfBeat(b: number): number
	return TIMES[b + 1]
end

local function analysis(): ShowTypes.TrackAnalysis
	local bars, phrases = {}, {}
	for b = 0, LAST_BEAT - 1, PER_BAR do
		table.insert(bars, b)
	end
	for b = 0, LAST_BEAT - 1, SCENE_BEATS do
		table.insert(phrases, b)
	end
	local quarter = LAST_BEAT / 4
	local Label = ShowNames.SectionLabel
	return {
		key = "room-test",
		revision = 1,
		duration = TIMES[#TIMES],
		beats = TIMES,
		firstBeat = 0,
		downbeats = bars,
		phrases = phrases,
		sections = {
			{ startBeat = 0, endBeat = quarter, label = Label.Intro, energy = 0.2, confidence = 1 },
			{ startBeat = quarter, endBeat = 2 * quarter, label = Label.Build, energy = 0.6, confidence = 1 },
			{ startBeat = 2 * quarter, endBeat = 3 * quarter, label = Label.Drop, energy = 0.95, confidence = 1 },
			{ startBeat = 3 * quarter, endBeat = LAST_BEAT, label = Label.Outro, energy = 0.4, confidence = 1 },
		},
		curves = {},
		missing = {},
	}
end

local ANALYSIS = analysis()

local function clock(): RoomTypes.BeatClock
	local made = Beat.build(ANALYSIS, PER_BAR)
	assert(made.ok, "beat clock")
	return made.value
end

local CLOCK = clock()

local function score(scenes: { SceneId }): ShowTypes.ShowScore
	local cues: { ShowTypes.ScoreCue } = {}
	for i, scene: SceneId in scenes do
		local id = tostring(i)
		table.insert(cues, {
			id = id,
			sceneId = scene,
			startBeat = (i - 1) * SCENE_BEATS,
			endBeat = i * SCENE_BEATS,
			variation = i,
			variationKey = id,
		})
	end
	return {
		trackKey = "room-test",
		seed = 1,
		analysisRevision = 1,
		venueRevision = 1,
		presetRevision = 1,
		compilerVersion = 1,
		cues = cues,
	}
end

-- the beat a scene's cue starts on in a score of scenes
local function cueStart(scenes: { SceneId }, scene: SceneId): number
	local i = table.find(scenes, scene)
	assert(i ~= nil, "no cue for " .. scene)
	return (i - 1) * SCENE_BEATS
end

-- drops at the starts of the impact scenes, so the events have peaks
local function trackCues(scenes: { SceneId }): { TrackCues.Cue }
	local Drop: ShowTypes.CueKind = ShowNames.CueKind.Drop
	return {
		{ t = timeOfBeat(cueStart(scenes, Scene.Bloom)), kind = Drop, peak = false },
		{ t = timeOfBeat(cueStart(scenes, Scene.Ignition)), kind = Drop, peak = true },
		{ t = timeOfBeat(cueStart(scenes, Scene.Supernova)), kind = Drop, peak = true },
	}
end

local ALL_LOOKS: { LaserLook } = {}
for _, look in (RoomNames.LaserLook :: unknown) :: { [string]: LaserLook } do
	table.insert(ALL_LOOKS, look)
end

local function laserParams(): RoomTypes.LaserParams
	local widths: { [LaserLook]: number } = {}
	for _, look: LaserLook in ALL_LOOKS do
		widths[look] = 1
	end
	return {
		fadeBeats = 2,
		floor = 0.2,
		peak = 0.9,
		spreadShare = 0.5,
		curtainSpread = 0.1,
		scanAmplitude = 0.3,
		driftAmplitude = 0.1,
		baseTilt = 0.2,
		tiltAmplitude = 0.3,
		fanClosing = 0.5,
		latticeCrossing = 0.3,
		tunnelRadius = 0.3,
		tunnelCenterY = 0.5,
		gateStepBeats = 1,
		gateWidthBeats = 0.5,
		stabAttackBeats = 0.25,
		stabDecayBeats = 1,
		heartbeatSpacingBeats = 0.5,
		chaseGroupSize = 2,
		stackEdge = 0.25,
		bloomStartShare = 0.1,
		bloomEndShare = 0.6,
		calmShare = 0.5,
		onsetPriority = 3,
		widths = widths,
	}
end

local function archParams(): RoomTypes.ArchParams
	return {
		floor = 0.05,
		accentShare = 0.7,
		fadeBeats = 2,
		calmShare = 0.5,
		strobe = true,
		strobeBeats = 0.25,
		lobeWidth = 0.08,
		cometTrail = 0.1,
		driftWidth = 0.2,
		driftContrast = 0.4,
		auroraLobes = 3,
		auroraWidth = 0.15,
		auroraSpread = 0.5,
		clockworkSteps = 8,
		clockworkGlide = 0.25,
		clockworkStrobe = true,
		alternateEvery = 1,
		alternateWidth = 0.5,
		alternateFlashes = true,
		gapShare = 0.3,
		gapEvery = 8,
		barfillEdge = 0.1,
		eclipseWidth = 0.05,
		eclipseDrift = 0.1,
		rippleSpeed = 1,
		rippleWidth = 0.1,
		impactPeriods = 1,
		impactDelay = 0.5,
		impactDecay = 0.5,
		sparkleDensity = 0.3,
		emberEvery = 4,
		emberStagger = 0.5,
		emberAttack = 0.1,
		emberDecay = 1,
		lockPhase = nil,
		holdAnchor = 8,
		holdBeats = 4,
		washAccentEnergy = 0.7,
	}
end

local function shape(target: number, drift: number): RoomTypes.PresetShape
	return { target = target, drift = drift, lift = 0.5, mistShare = 0.25 }
end

local function atmosphereParams(): RoomTypes.AtmosphereParams
	local Preset = RoomNames.AtmospherePreset
	return {
		presets = {
			[Preset.Clear] = shape(0.2, 0.01),
			[Preset.Veil] = shape(1, 0.02),
			[Preset.Velvet] = shape(0.8, 0.005),
			[Preset.Pressure] = shape(1.2, 0.03),
			[Preset.PulseClouds] = shape(0.9, 0.04),
			[Preset.Residual] = shape(0.5, 0.01),
			[Preset.ImpactPlume] = shape(1.1, 0.05),
			[Preset.FadeOut] = shape(0.3, 0.01),
		},
		sourceCap = 10,
		initialDensity = 0.4,
		baselineResponseSeconds = 20,
		fadeSteps = 8,
		transitionSeconds = 2,
		noiseInterval = 4,
		noiseDepth = 0.2,
		puffs = {
			enabled = true,
			share = 0.6,
			maxPerSong = 6,
			cooldown = 3,
			maxLate = 0.25,
			duration = 1.5,
			pulseIntensity = 0.5,
			impactIntensity = 1,
			emitterIds = { "n1", "n2" },
			seedKey = "room-test",
		},
	}
end

local function familyParams(flash: boolean, priority: number): RoomTypes.EventFamilyParams
	local sequences: { EventSequence } = { RoomNames.EventSequence.LeftRight, RoomNames.EventSequence.AllAtOnce }
	return {
		cooldown = 4,
		cap = 8,
		sequences = sequences,
		stagger = 0.1,
		duration = 1.5,
		minIntensity = 0.5,
		maxLate = 0.25,
		flash = flash,
		priority = priority,
	}
end

-- a head flash on every beat of the scene's cue, so the heads' emitter has flashes for the limit to space
local function headOnsets(scenes: { SceneId }, scene: SceneId): { ShowTypes.Onset }
	local list: { ShowTypes.Onset } = {}
	local from = cueStart(scenes, scene)
	for b = from, from + SCENE_BEATS - 1 do
		table.insert(list, { id = "head:" .. b, time = timeOfBeat(b), priority = 2 })
	end
	return list
end

local DOMAIN = RoomNames.DomainTopology

-- a config over a score of scenes; wide gives the second venue's rig (more projectors, other domains)
local function config(scenes: { SceneId }, wide: boolean): RoomConfig
	local projectors: { RoomTypes.Projector } = {
		{ id = "left", rayCount = 6, coordinate = 0.2, side = -1 },
		{ id = "right", rayCount = 6, coordinate = 0.8, side = 1 },
	}
	local domains: { RoomTypes.ArchDomain } = {
		{ id = "halo", topology = DOMAIN.Ring, sampleCount = 24, origin = 0, direction = 1, radius = 0.5 },
		{ id = "wall", topology = DOMAIN.Path, sampleCount = 10, origin = 0, direction = 1, radius = 1 },
	}
	if wide then
		table.insert(projectors, { id = "centre", rayCount = 9, coordinate = 0.5, side = 1 })
		domains =
			{ { id = "corona", topology = DOMAIN.Ring, sampleCount = 40, origin = 0.25, direction = -1, radius = 0.9 } }
	end
	return {
		trackKey = if wide then "room-test-b" else "room-test-a",
		analysis = ANALYSIS,
		clock = CLOCK,
		score = score(scenes),
		trackCues = trackCues(scenes),
		rows = rows,
		semantic = {
			energyStep = 0.25,
			maxLate = 0.5,
			accent = { base = A, drop = B, dropMinBeats = 16, peakAllBeats = 4 },
		},
		lasers = { projectors = projectors, params = laserParams() },
		arch = { domains = domains, params = archParams() },
		atmosphere = {
			zones = { { id = "floor", weight = 1, bias = 0 }, { id = "bar", weight = 0.5, bias = 0.1 } },
			params = atmosphereParams(),
			puffBeats = CLOCK.phrases,
		},
		events = {
			emitters = {
				[EventFamily.Jets] = { "jet1", "jet2", "jet3", "jet4" },
				[EventFamily.Confetti] = { "box" },
				[EventFamily.Sparks] = { "sparkL", "sparkR" },
			},
			params = {
				[EventFamily.Jets] = familyParams(true, 1),
				[EventFamily.Confetti] = familyParams(false, 0),
				[EventFamily.Sparks] = familyParams(false, 0),
			},
		},
		flash = { maxRate = MAX_RATE },
		flashTolerance = TOLERANCE,
		headOnsets = headOnsets(scenes, Scene.Hammer),
	}
end

local function compile(c: RoomConfig): RoomShowT
	local made = RoomShow.compile(c)
	if not made.ok then
		error("RoomShow.compile failed: " .. made.reason, 2)
	end
	return made.value
end

-- the second venue's score: BASELINE first, then the scenes in reverse
local function reversed(): { SceneId }
	local list: { SceneId } = { Scene.Baseline }
	for i = #SCENES, 1, -1 do
		table.insert(list, SCENES[i])
	end
	return list
end

local REVERSED = reversed()

local function newInputs(): RoomInputs
	return {
		beat = 0,
		beatSeconds = BASE_PERIOD,
		accent = A,
		allAccent = false,
		energy = 0.5,
		reduceMotion = false,
		flashMaxRate = MAX_RATE,
	}
end

local SAMPLE = Beat.newSample()

-- the adapter's per-frame inputs at a song time, from the beat clock
local function inputsAt(t: number, out: RoomInputs)
	assert(Beat.sample(CLOCK, t, SAMPLE), "beat sample")
	out.beat = SAMPLE.beat
	out.beatSeconds = SAMPLE.period
	out.accent = if SAMPLE.phrase % 2 == 0 then A else B
	out.allAccent = SAMPLE.beatIndex % SCENE_BEATS == 0
	out.energy = (SAMPLE.beatIndex % SCENE_BEATS) / SCENE_BEATS
end

local ROLE = RoomNames.ColourRole
local ROLE_CODE: { [string]: number } = {}
for i, role in ipairs({ ROLE.Base, ROLE.Accent, ROLE.ImpactWhite, ROLE.Ambient }) do
	ROLE_CODE[role] = i
end

-- every output number of a frame folded into one number, so two frames compare exactly
local function digest(show: RoomShowT, row: RoomTypes.RoomRow?): number
	local out = show.output
	if row == nil then
		-- no intent: the buffers hold the last frame's values, which nobody reads
		return if out.hasLasers or out.hasArch or out.hasWash or out.hasAtmosphere or out.strobe ~= 0 then -1 else 0
	end
	local d = 1
	local function add(x: number)
		d = d * 1.000003 + x
	end
	add(if out.hasLasers then 1 else 0)
	add(if out.hasArch then 1 else 0)
	add(if out.hasAtmosphere then 1 else 0)
	add(out.strobe)
	add(out.wash.mix)
	add(ROLE_CODE[out.wash.role])
	for _, frame in out.lasers do
		add(frame.brightness + frame.width)
		for _, ray in frame.rays do
			add(ray.x + 3 * ray.y + 7 * ray.intensity + ROLE_CODE[ray.role] + (if ray.valid then 0.5 else 0))
		end
	end
	for _, frame in out.arch do
		for i, level in frame.levels do
			add(level + 2 * frame.accentShares[i])
		end
	end
	for _, s in out.atmosphere do
		if not out.hasAtmosphere then
			break
		end
		add(s.density + s.lift + s.patchPhase + s.mistShare + ROLE_CODE[s.role])
	end
	return d
end

-- the digest of every frame of a sweep from before the track to after it
local function sweep(show: RoomShowT): { number }
	local digests = {}
	local inputs = newInputs()
	local t = -1
	while t < TIMES[#TIMES] + 1 do
		inputsAt(t, inputs)
		table.insert(digests, digest(show, RoomShow.evaluate(show, t, inputs)))
		t += FRAME
	end
	return digests
end

local SHOW = compile(config(SCENES, false))

test("every scene row evaluates with every family's intent, over the whole cue", function()
	local inputs = newInputs()
	for i, scene: SceneId in SCENES do
		local row = rows[scene]
		assert(row ~= nil, "fixture row " .. scene)
		local from, to = timeOfBeat((i - 1) * SCENE_BEATS), timeOfBeat(i * SCENE_BEATS)
		local t = from
		while t < to do
			inputsAt(t, inputs)
			local got = RoomShow.evaluate(SHOW, t, inputs)
			assert(got == row, scene .. ": wrong row at " .. t)
			local out = SHOW.output
			assert(
				out.hasLasers and out.hasArch and out.hasWash and out.hasAtmosphere,
				scene .. ": a family has no intent"
			)
			assert(out.context.cueStartBeat == (i - 1) * SCENE_BEATS, scene .. ": context cue")
			t += FRAME
		end
	end
end)

test("compiles are deterministic: the same config gives the same frames, flashes and events", function()
	local again = compile(config(SCENES, false))
	local a, b = sweep(SHOW), sweep(again)
	assert(#a == #b, "sweep lengths")
	for i = 1, #a do
		assert(a[i] == b[i], "frame " .. i .. " differs")
	end
	for id in SHOW.flash.acceptedIds do
		assert(again.flash.acceptedIds[id] == true, "accepted " .. id .. " differs")
	end
	assert(#SHOW.events == #again.events, "event count")
	for i, ev in SHOW.events do
		assert(again.events[i].id == ev.id and again.events[i].time == ev.time, "event " .. i)
	end
end)

test("each emitter's accepted flashes stand at least 1 / maxRate apart", function()
	local emitters = 0
	for key, times in FlashGuard.emitterTimes(SHOW.flash) do
		emitters += 1
		for k = 2, #times do
			local gap = times[k] - times[k - 1]
			assert(gap >= 1 / MAX_RATE, string.format("%s: two flashes %.4f s apart at %.4f", key, gap, times[k]))
		end
	end
	assert(emitters > 1, "fewer than two emitters flashed")
	assert(#SHOW.onsets[Family.Heads] > 0 and #SHOW.onsets[Family.Lasers] > 0, "families missing onsets")
	assert(#SHOW.onsets[Family.Architecture] > 0, "no architecture onsets")
end)

test("the lasers' and the architecture's onsets name every projector and domain; no family key is limited", function()
	local cfg = config(SCENES, false)
	for family, records in { [Family.Lasers] = cfg.lasers.projectors, [Family.Architecture] = cfg.arch.domains } do
		for _, onset in SHOW.onsets[family] do
			local named = onset.emitters
			assert(named ~= nil and #named == #records, family .. " onset " .. onset.id .. " names the wrong count")
			for k, r in records do
				assert(named[k] == r.id, family .. " onset " .. onset.id .. " names " .. tostring(named[k]))
			end
		end
	end
	for _, family in { Family.Lasers, Family.Architecture } do
		assert(
			FlashGuard.emitterTimes(SHOW.flash)[FlashGuard.emitterKey(family, nil)] == nil,
			family .. " shares one key"
		)
	end
end)

-- every accepted onset of a family, as the family rebuilds its time on frames from half a beat before it to one
-- beat after it, passes the family's gate
local function rebuiltTimesPass(family: RoomFamily, gate: (time: number) -> boolean): number
	local checked = 0
	for _, onset in SHOW.onsets[family] do
		if FlashGuard.accepted(SHOW.flash, RoomShow.requestId(family, onset.id)) then
			local onsetBeat = BeatMap.beatAt(CLOCK.map, onset.time)
			assert(onsetBeat ~= nil, "onset beat")
			for step = -4, 8 do
				local beat = onsetBeat + step / 8
				local t = BeatMap.timeAt(CLOCK.map, beat)
				assert(t ~= nil and Beat.sample(CLOCK, t, SAMPLE), "frame")
				local rebuilt = t + (onsetBeat - SAMPLE.beat) * SAMPLE.period
				assert(gate(rebuilt), string.format("%s onset %s rejected from beat %.3f", family, onset.id, beat))
			end
			checked += 1
		end
	end
	return checked
end

test("every accepted laser and architecture onset finds its entry from the family's rebuilt time", function()
	assert(rebuiltTimesPass(Family.Lasers, SHOW.laserGate) > 0, "no accepted laser onset")
	assert(rebuiltTimesPass(Family.Architecture, SHOW.archGate) > 0, "no accepted architecture onset")
	assert(rebuiltTimesPass(Family.Heads, SHOW.headsGate) > 0, "no accepted head onset")
end)

test("BASELINE and times outside the score give no intent", function()
	local show = compile(config(REVERSED, true))
	local inputs = newInputs()
	for _, t in { -1, timeOfBeat(SCENE_BEATS / 2), TIMES[#TIMES] + 1 } do
		inputsAt(t, inputs)
		assert(RoomShow.evaluate(show, t, inputs) == nil, "intent at " .. t)
		local out = show.output
		assert(not (out.hasLasers or out.hasArch or out.hasWash or out.hasAtmosphere), "a flag at " .. t)
		assert(out.strobe == 0, "strobe at " .. t)
	end
	inputsAt(timeOfBeat(SCENE_BEATS + 1), inputs)
	assert(RoomShow.evaluate(show, timeOfBeat(SCENE_BEATS + 1), inputs) == rows[REVERSED[2]], "the cue after BASELINE")
end)

test("reduced motion: calmEvents hold no flash family's events", function()
	assert(next(SHOW.calmFlash.acceptedIds) == nil, "a flash accepted under reduced motion")
	for _, ev in SHOW.calmEvents do
		assert(ev.family ~= EventFamily.Jets, "a jet under reduced motion")
	end
	assert(#SHOW.calmEvents <= #SHOW.events, "calm events")
end)

test("two shows from different configs evaluate independently when interleaved", function()
	local a = compile(config(SCENES, false))
	local b = compile(config(REVERSED, true))
	local aloneA, aloneB = sweep(a), sweep(b)
	local inputs = newInputs()
	local t, i = -1, 1
	while t < TIMES[#TIMES] + 1 do
		inputsAt(t, inputs)
		local da = digest(a, RoomShow.evaluate(a, t, inputs))
		-- b at a different time each frame, so a shared buffer would show
		local tb = TIMES[#TIMES] - t
		inputsAt(tb, inputs)
		RoomShow.evaluate(b, tb, inputs)
		assert(da == aloneA[i], "show a changed at frame " .. i)
		assert(a.output ~= b.output and a.laserRig ~= b.laserRig and a.archRig ~= b.archRig, "shared buffers")
		t += FRAME
		i += 1
	end
	-- b's frames, evaluated interleaved in reverse, match b alone at the same times
	local j = 1
	t = -1
	while t < TIMES[#TIMES] + 1 do
		inputsAt(TIMES[#TIMES] - t, inputs)
		RoomShow.evaluate(a, TIMES[#TIMES] - t, inputs)
		inputsAt(t, inputs)
		assert(digest(b, RoomShow.evaluate(b, t, inputs)) == aloneB[j], "show b changed at frame " .. j)
		t += FRAME
		j += 1
	end
end)

test("evaluate allocates nothing", function()
	local inputs = newInputs()
	local from = timeOfBeat(cueStart(SCENES, Scene.Machine))
	inputsAt(from, inputs)
	RoomShow.evaluate(SHOW, from, inputs)
	local before = gcinfo()
	for k = 1, ALLOC_RUNS do
		local t = from + (k % 300) * 0.01
		inputs.beat = BeatMap.beatAt(CLOCK.map, t) or 0
		RoomShow.evaluate(SHOW, t, inputs)
	end
	local after = gcinfo()
	assert(after - before <= ALLOC_MARGIN_KB, string.format("the heap grew %.2f KB", after - before))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("roomshow: " .. table.concat(failed, ", "))
end
