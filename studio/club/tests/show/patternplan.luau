--!strict
-- Offline tests for the high-energy laser patterns (studio/club/client/Show/PatternPlan.luau, and rapid_fire and
-- tower_shapes in Lasers.luau and LaserLooks.luau): which phrases take a pattern, the turns, the short stretch and
-- BASELINE keeping their own look, 16ths slowed at the cap, onsets on a span's grid; rapid_fire's four groups, its white
-- hits, a refused step staying dark, reduced motion's steady form, and that it allocates nothing; tower_shapes' cut, refire,
-- order, wave, dark projectors and reduced motion. Run from the repo root:
--     luau studio/club/tests/show/patternplan.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own small parameters, so the expectations don't move when the venue's Kit is tuned.
local Beat = require("../../client/Show/Beat")
local Lasers = require("../../client/Show/Lasers")
local PatternPlan = require("../../client/Show/PatternPlan")
local RoomCue = require("../../client/Show/RoomCue")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")

type LaserRow = RoomTypes.LaserRow
type LaserParams = RoomTypes.LaserParams
type LaserPatternParams = RoomTypes.LaserPatternParams
type RoomContext = RoomTypes.RoomContext
type Projector = RoomTypes.Projector
type Onset = RoomTypes.Onset

local LOOK = RoomNames.LaserLook
local REL = RoomNames.Relationship
local ROLE = RoomNames.ColourRole
local GROUP = RoomNames.FireGroup
local LABEL = ShowNames.SectionLabel
local SCENE = ShowNames.SceneId

-- the tests' tempo: seconds a beat at 120, 16ths within a cap of CAP_FAST and past CAP_SLOW
local BEAT_SECONDS = 0.5
local CAP_FAST, CAP_SLOW = 10, 6
local PHRASE = 32
local BAR = 4
local TRACK_BEATS = 256
local ALLOC_RUNS = 2000
local ALLOC_MARGIN_KB = 1
local TOLERANCE = 1e-9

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local PATTERNS: LaserPatternParams = {
	minEnergy = 0.8,
	fastEnergy = 0.9,
	dropShare = 0.5,
	hardShare = 0.5,
	minBeats = 8,
	fastStep = 0.25,
	slowStep = 0.5,
	fireDuty = 0.5,
	hitEvery = 2,
	firePeriod = 8,
	fireRelationship = REL.RingChase,
	fireGroups = { GROUP.Chase, GROUP.Alternate, GROUP.Random, GROUP.Burst },
	groupBars = 2,
	chaseSectors = 4,
	alternateSectors = 4,
	randomShare = 0.3,
	turnBeats = 1,
	shapeOffsets = { 1, 2, 3, 4 },
	shapeBars = 4,
	cutBeats = 1,
	whiteBeats = 0.25,
	sequenceStep = 0.5,
	calmDim = 0.25,
	calmFadeBeats = 2,
}

local function laserParams(): LaserParams
	local widths: { [RoomTypes.LaserLook]: number } = { [LOOK.RapidFire] = 1, [LOOK.TowerShapes] = 1 }
	return {
		fadeBeats = 2,
		floor = 0.2,
		peak = 0.9,
		spreadShare = 0.4,
		curtainSpread = 0.1,
		scanAmplitude = 0.5,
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
		calmShare = 0.25,
		onsetPriority = 1,
		widths = widths,
		accentRest = true,
		patterns = PATTERNS,
	}
end

-- no energy curve, so Energy reads the sections' energies
local NO_CURVES: any = {}

-- a 120 BPM track of 8 phrases, with these (startBeat, endBeat, label, energy) sections
local function analysisOf(sections: { ShowTypes.Section }): ShowTypes.TrackAnalysis
	local beats: { number } = {}
	for i = 0, TRACK_BEATS do
		beats[i + 1] = i * BEAT_SECONDS
	end
	local downbeats: { number }, phrases: { number } = {}, {}
	for b = 0, TRACK_BEATS - 1, BAR do
		table.insert(downbeats, b)
	end
	for b = 0, TRACK_BEATS - 1, PHRASE do
		table.insert(phrases, b)
	end
	return {
		key = "test",
		revision = 1,
		duration = TRACK_BEATS * BEAT_SECONDS,
		beats = beats,
		firstBeat = 0,
		downbeats = downbeats,
		phrases = phrases,
		sections = sections,
		curves = NO_CURVES,
		missing = {},
	}
end

local function section(a: number, b: number, label: ShowTypes.SectionLabel, energy: number): ShowTypes.Section
	return { startBeat = a, endBeat = b, label = label, energy = energy, confidence = 1 }
end

local function roomRow(rapid: RoomTypes.LaserRapid?): RoomTypes.RoomRow
	local row: any = {
		laser = {
			look = LOOK.Pendulum,
			relationship = REL.Identical,
			periodBeats = 4,
			activeShare = 0.4,
			rapid = rapid,
		},
	}
	return row
end

type TestCue = { scene: ShowTypes.SceneId, a: number, b: number }

local function cue(scene: ShowTypes.SceneId, a: number, b: number): TestCue
	return { scene = scene, a = a, b = b }
end

local function scoreOf(cues: { TestCue }): ShowTypes.ShowScore
	local list: { ShowTypes.ScoreCue } = {}
	for i, c in cues do
		list[i] = {
			id = "c" .. i,
			sceneId = c.scene,
			startBeat = c.a,
			endBeat = c.b,
			variation = 0,
			variationKey = "k",
		}
	end
	local score: any = { cues = list }
	return score
end

local function planOf(
	sections: { ShowTypes.Section },
	cues: { TestCue },
	rows: { [ShowTypes.SceneId]: RoomTypes.RoomRow },
	hard: boolean,
	peaks: { number },
	maxRate: number
): (PatternPlan.Plan, RoomTypes.BeatClock)
	local analysis = analysisOf(sections)
	local clock = Beat.build(analysis, BAR)
	assert(clock.ok, "clock")
	local made = RoomCue.new(scoreOf(cues), clock.value.map, rows)
	assert(made.ok, "cues")
	local plan = PatternPlan.compile({
		analysis = analysis,
		clock = clock.value,
		cues = made.value,
		peakBeats = peaks,
		hard = hard,
		params = PATTERNS,
		maxRate = maxRate,
	})
	assert(plan.ok, "plan")
	return plan.value, clock.value
end

-- a plain row over the whole track, the sections' energy 1 in drops and low elsewhere
local ROWS = { [SCENE.Tidal] = roomRow(nil), [SCENE.Hammer] = roomRow({ minEnergy = 0.5 }) }
local WHOLE = { cue(SCENE.Tidal, 0, TRACK_BEATS) }

local function patternAt(plan: PatternPlan.Plan, beat: number): RoomTypes.LaserLook?
	local row = PatternPlan.rowAt(plan, beat)
	return if row ~= nil then row.look else nil
end

test("pick reads a peak, a rapid row's bar, and drop or hard at minEnergy", function()
	check(PatternPlan.pick(PATTERNS, nil, false, true, 0), "a peak always")
	check(PatternPlan.pick(PATTERNS, { minEnergy = 0.5 }, false, false, 0.5), "rapid at its bar")
	check(not PatternPlan.pick(PATTERNS, { minEnergy = 0.5 }, false, false, 0.49), "rapid under it")
	check(PatternPlan.pick(PATTERNS, nil, true, false, 0.8), "drop at the bar")
	check(not PatternPlan.pick(PATTERNS, nil, true, false, 0.79), "drop under it")
	check(not PatternPlan.pick(PATTERNS, nil, false, false, 1), "a plain club phrase never")
	check(not PatternPlan.pick(PATTERNS, { minEnergy = 0.5 }, false, false, 1, true), "a calm row off a drop")
	check(PatternPlan.pick(PATTERNS, nil, true, false, 0.8, true), "a calm row in a drop at the bar")
	check(
		not PatternPlan.pick(PATTERNS, nil, true, false, 0.79, true),
		"a calm row in a drop under it: only ever narrower"
	)
	check(PatternPlan.pick(PATTERNS, nil, false, true, 0, true), "a calm row with a major drop")
end)

test("drop phrases take turns, the rest keep their look, and the energy is a share of the track's top", function()
	local plan = planOf({
		section(0, 64, LABEL.Main, 0.1),
		section(64, 128, LABEL.Drop, 0.5),
		section(128, 160, LABEL.Main, 0.5),
		section(160, 256, LABEL.Drop, 0.2),
	}, WHOLE, ROWS, false, {}, CAP_FAST)
	check(patternAt(plan, 10) == nil, "a quiet main")
	check(patternAt(plan, 70) == LOOK.RapidFire, "first turn fires")
	check(patternAt(plan, 100) == LOOK.TowerShapes, "second turn draws")
	check(patternAt(plan, 130) == nil, "a loud main in a club track")
	check(patternAt(plan, 170) == nil, "a drop under the bar of the track's top")
end)

test("a hard track's loud phrases take turns; a rapid row plays under the bar; a peak plays at any energy", function()
	local sections = { section(0, 128, LABEL.Main, 0.5), section(128, 256, LABEL.Main, 0.3) }
	local hard = planOf(sections, WHOLE, ROWS, true, {}, CAP_FAST)
	check(patternAt(hard, 10) == LOOK.RapidFire and patternAt(hard, 40) == LOOK.TowerShapes, "hard's turns")
	check(patternAt(hard, 130) == nil, "hard under the bar")
	local rapid = planOf(sections, { cue(SCENE.Hammer, 0, TRACK_BEATS) }, ROWS, false, {}, CAP_FAST)
	check(patternAt(rapid, 130) ~= nil, "a rapid row at 0.6 of the top")
	local peak = planOf(sections, WHOLE, ROWS, false, { 140 }, CAP_FAST)
	check(patternAt(peak, 130) == LOOK.RapidFire and patternAt(peak, 170) == nil, "the peak's phrase alone")
end)

test("a hard track gives its peaks, its drops, then its loudest phrases, up to hardShare", function()
	local plan = planOf({
		section(0, 64, LABEL.Drop, 0.2),
		section(64, 128, LABEL.Main, 0.5),
		section(128, 192, LABEL.Main, 0.4),
		section(192, 256, LABEL.Main, 0.3),
	}, WHOLE, ROWS, true, {}, CAP_FAST)
	check(patternAt(plan, 10) ~= nil, "a quiet drop plays first")
	check(patternAt(plan, 70) ~= nil, "the loudest phrases bring it to the share")
	check(patternAt(plan, 130) == nil and patternAt(plan, 200) == nil, "the rest keep their own look")
	local drops = planOf({
		section(0, 96, LABEL.Drop, 0.5),
		section(96, 192, LABEL.Drop, 0.3),
		section(192, 256, LABEL.Main, 0.9),
	}, WHOLE, ROWS, true, {}, CAP_FAST)
	check(patternAt(drops, 10) ~= nil and patternAt(drops, 100) ~= nil, "the loudest drops up to the share")
	check(patternAt(drops, 130) == nil, "drops past the share keep their own look")
	check(patternAt(drops, 200) == nil, "louder phrases wait for the drops")
	local peaked = planOf({
		section(0, 128, LABEL.Drop, 0.5),
		section(128, 256, LABEL.Main, 0.2),
	}, WHOLE, ROWS, true, { 240 }, CAP_FAST)
	check(patternAt(peaked, 230) ~= nil, "a peak's phrase before any drop, however quiet")
	check(patternAt(peaked, 90) ~= nil and patternAt(peaked, 100) == nil, "then the drops up to the share")
end)

test("on a hard track a calm row fires only in a drop, and its stretches don't count toward the share", function()
	local calm = table.clone(roomRow(nil))
	calm.laser = table.clone(calm.laser)
	calm.laser.calm = true
	local rows = table.clone(ROWS)
	rows[SCENE.Void] = calm
	local plan = planOf({
		section(0, 32, LABEL.Drop, 0.2),
		section(32, 64, LABEL.Main, 0.9),
		section(64, 128, LABEL.Main, 0.6),
		section(128, 160, LABEL.Main, 0.5),
		section(160, 256, LABEL.Main, 0.3),
	}, { cue(SCENE.Void, 0, 64), cue(SCENE.Tidal, 64, TRACK_BEATS) }, rows, true, {}, CAP_FAST)
	check(patternAt(plan, 10) ~= nil, "the calm row in a drop")
	check(patternAt(plan, 40) == nil, "the calm row off a drop, the loudest phrase")
	check(patternAt(plan, 70) ~= nil and patternAt(plan, 130) ~= nil, "the other rows take the share")
	check(patternAt(plan, 170) == nil, "up to the share")
end)

test("a short stretch and BASELINE keep their own look, and a phrase's stretches share a turn", function()
	local cues = {
		cue(SCENE.Baseline, 0, 32),
		cue(SCENE.Ignition, 32, 36),
		cue(SCENE.Tidal, 36, 64),
		cue(SCENE.Hammer, 64, TRACK_BEATS),
	}
	local rows = table.clone(ROWS)
	rows[SCENE.Ignition] = roomRow(nil)
	local plan = planOf({ section(0, TRACK_BEATS, LABEL.Drop, 0.5) }, cues, rows, false, {}, CAP_FAST)
	check(patternAt(plan, 5) == nil, "BASELINE")
	check(patternAt(plan, 33) == nil, "the landing")
	check(patternAt(plan, 40) == LOOK.RapidFire, "the rest of its phrase")
	check(patternAt(plan, 70) == LOOK.TowerShapes, "the next phrase's turn")
	local row = PatternPlan.rowAt(plan, 40) :: LaserRow
	local span = row.span :: RoomTypes.LaserSpan
	check(span.anchorBeat == 32 and span.startBeat == 36 and span.endBeat == 64, "the stretch's span")
	check(span.restShare == 0.4, "the scene's own share")
end)

test("the step: 16ths at high energy, 8ths lower, and a 16th past the cap plays as an 8th", function()
	local sections =
		{ section(0, 128, LABEL.Drop, 1), section(128, 192, LABEL.Drop, 0.85), section(192, 256, LABEL.Main, 0) }
	local plan = planOf(sections, WHOLE, ROWS, false, {}, CAP_FAST)
	local fast = (PatternPlan.rowAt(plan, 5) :: LaserRow).span :: RoomTypes.LaserSpan
	check(fast.stepBeats == PATTERNS.fastStep, "16ths inside the cap")
	local low = (PatternPlan.rowAt(plan, 130) :: LaserRow).span :: RoomTypes.LaserSpan
	check(low.stepBeats == PATTERNS.slowStep, "8ths at the lower energy")
	local capped = planOf(sections, WHOLE, ROWS, false, {}, CAP_SLOW)
	local slowed = (PatternPlan.rowAt(capped, 5) :: LaserRow).span :: RoomTypes.LaserSpan
	check(slowed.stepBeats == PATTERNS.slowStep, "16ths at 8 a second past a cap of 6")
end)

test("invalid params and a zero cap are refused; the plan is seek-free and frozen", function()
	local analysis = analysisOf({ section(0, TRACK_BEATS, LABEL.Drop, 1) })
	local clock = Beat.build(analysis, BAR)
	assert(clock.ok, "clock")
	local made = RoomCue.new(scoreOf(WHOLE), clock.value.map, ROWS)
	assert(made.ok, "cues")
	local bad = table.clone(PATTERNS)
	bad.fireGroups = {}
	local input: PatternPlan.PlanInput = {
		analysis = analysis,
		clock = clock.value,
		cues = made.value,
		peakBeats = {},
		hard = false,
		params = bad,
		maxRate = CAP_FAST,
	}
	check(not PatternPlan.compile(input).ok, "no groups")
	input.params, input.maxRate = PATTERNS, 0
	check(not PatternPlan.compile(input).ok, "no cap")
	input.maxRate = CAP_FAST
	local plan = PatternPlan.compile(input)
	assert(plan.ok, "plan")
	check(table.isfrozen(plan.value.spans), "frozen")
end)

-- the rig: 4 projectors round the ring, 2 of them on towers, 4 rays each
local PROJECTORS: { Projector } = {
	{ id = "a", rayCount = 4, coordinate = 0, side = -1, tower = 1, towerPlace = 1 },
	{ id = "b", rayCount = 4, coordinate = 0.25, side = -1 },
	{ id = "c", rayCount = 4, coordinate = 0.5, side = 1, tower = 2, towerPlace = 1 },
	{ id = "d", rayCount = 4, coordinate = 0.75, side = 1 },
}

local function newRig(): Lasers.LaserRig
	local rig = Lasers.new(PROJECTORS)
	assert(rig.ok, "rig")
	return rig.value
end

local function context(beat: number, reduce: boolean): RoomContext
	return {
		songTime = beat * BEAT_SECONDS,
		beat = beat,
		beatSeconds = BEAT_SECONDS,
		cueStartBeat = 0,
		cueEndBeat = TRACK_BEATS,
		variation = 0,
		accent = RoomNames.Accent.AccentA,
		allAccent = false,
		energy = 1,
		reduceMotion = reduce,
		flashMaxRate = CAP_FAST,
	}
end

local function spanRow(
	look: RoomTypes.LaserLook,
	step: number,
	startBeat: number,
	endBeat: number,
	first: number
): LaserRow
	local span: RoomTypes.LaserSpan = {
		anchorBeat = 32,
		startBeat = startBeat,
		endBeat = endBeat,
		stepBeats = step,
		sequenceBeats = 0.5,
		groupBeats = 8,
		firstShape = first,
		restShare = 0.5,
	}
	return { look = look, relationship = REL.RingChase, periodBeats = 8, activeShare = 1, span = span }
end

local FIRE = spanRow(LOOK.RapidFire, 0.25, 32, 64, 0)

local function litCount(rig: Lasers.LaserRig): number
	local lit = 0
	for _, frame in Lasers.frames(rig) do
		for _, ray in frame.rays do
			if ray.intensity > 0 then
				lit += 1
			end
		end
	end
	return lit
end

-- a beat of the group the variation's offset leaves at this many group holds in, inside a step's on share
local function groupsSeen(rig: Lasers.LaserRig, p: LaserParams): { [string]: boolean }
	local seen: { [string]: boolean } = {}
	for hold = 0, 3 do
		local beat = 32 + hold * 8
		check(Lasers.evaluate(rig, FIRE, context(beat, false), p, nil), "evaluates")
		seen[rig.state.fireGroup] = true
	end
	return seen
end

test("rapid_fire's groups: all four in turn, each lighting its own rays and moving by step", function()
	local rig, p = newRig(), laserParams()
	local seen = groupsSeen(rig, p)
	for _, name in { GROUP.Chase, GROUP.Alternate, GROUP.Random, GROUP.Burst } do
		check(seen[name] == true, "plays " .. name)
	end
	-- pick each group's beat and read the rays
	for hold = 0, 3 do
		local beat = 32 + hold * 8
		Lasers.evaluate(rig, FIRE, context(beat, false), p, nil)
		local group = rig.state.fireGroup
		local total = litCount(rig)
		if group == GROUP.Burst then
			check(total == 16, "burst lights every ray")
		elseif group == GROUP.Chase then
			check(total == 4, "the chase lights one sector of four")
		elseif group == GROUP.Alternate then
			check(total == 8, "alternate lights half")
		end
		local first = Lasers.frames(rig)[1].rays[1].intensity
		Lasers.evaluate(rig, FIRE, context(beat + 0.25, false), p, nil)
		if group == GROUP.Chase or group == GROUP.Alternate then
			check(Lasers.frames(rig)[1].rays[1].intensity ~= first, group .. " moves on the next step")
		end
	end
end)

test(
	"rapid_fire with groups: one group's turn at a time, one beam each, every ray on a burst, one held group when calm",
	function()
		local p = laserParams()
		p.patterns = assert(p.patterns, "patterns")
		local projectors: { RoomTypes.Projector } = {}
		for i = 1, 6 do
			table.insert(projectors, {
				id = "G" .. i,
				rayCount = 5,
				coordinate = (i - 1) / 6,
				side = if i <= 3 then -1 else 1,
				group = (i - 1) % 3 + 1,
			})
		end
		local made = Lasers.new(projectors)
		assert(made.ok, "rig")
		local rig = made.value
		local function lit(frame: RoomTypes.LaserFrame): number
			local n = 0
			for _, ray in frame.rays do
				n += if ray.intensity > 0 then 1 else 0
			end
			return n
		end
		-- a beat of each group's turn, over a whole group hold, so that burst, chase, alternate and random all play
		for beat = 32, 64, 0.25 do
			Lasers.evaluate(rig, FIRE, context(beat + 0.01, false), p, nil)
			local turn = math.floor(beat + 0.01) % 3 + 1
			for i, frame in Lasers.frames(rig) do
				check(
					lit(frame) <= (if rig.projectors[i].group == turn then 1 else 0),
					"the turn's lasers, one beam at most"
				)
			end
		end
		local burst = context(32.01, false)
		burst.allAccent = true
		Lasers.evaluate(rig, FIRE, burst, p, nil)
		check(litCount(rig) == 30, "a burst lights every ray of every laser")
		local first: { number } = {}
		for beat = 32, 40, 0.25 do
			Lasers.evaluate(rig, FIRE, context(beat, true), p, nil)
			for i, frame in Lasers.frames(rig) do
				first[i] = if first[i] == nil then lit(frame) else first[i]
				check(lit(frame) == first[i], "calm holds its lasers steady")
				check(
					lit(frame) == (if rig.projectors[i].group == 1 then 1 else 0),
					"calm holds one group on one beam each"
				)
			end
		end
	end
)

test(
	"rapid_fire's random group: partners draw alike, each lit laser's partner lit on the same ray, at the same share",
	function()
		local p = laserParams()
		local patterns = assert(p.patterns, "patterns")
		local half = 3
		local rays = 5
		local projectors: { RoomTypes.Projector } = {}
		for i = 1, 2 * half do
			table.insert(projectors, {
				id = "G" .. i,
				rayCount = rays,
				coordinate = (i - 1) / (2 * half),
				side = if i <= half then -1 else 1,
				group = (i - 1) % half + 1,
				pair = "G" .. (i - 1) % half + 1,
			})
		end
		local made = Lasers.new(projectors)
		assert(made.ok, "rig")
		local rig = made.value
		local function litRay(frame: RoomTypes.LaserFrame): number
			for k, ray in frame.rays do
				if ray.intensity > 0 then
					return k
				end
			end
			return 0
		end
		local frames = Lasers.frames(rig)
		local turns, lit = 0, 0
		for variation = 0, 39 do
			for beat = 32, 63.75, 0.25 do
				local ctx = context(beat + 0.01, false)
				ctx.variation = variation
				check(Lasers.evaluate(rig, FIRE, ctx, p, nil), "evaluates")
				if rig.state.fireGroup == GROUP.Random then
					for i = 1, half do
						local mine, theirs = litRay(frames[i]), litRay(frames[i + half])
						check(mine == theirs, "partners light the same ray")
						turns += if rig.projectors[i].group == math.floor(beat) % half + 1 then 1 else 0
						lit += if mine > 0 then 1 else 0
					end
				end
			end
		end
		check(turns > 0, "the random group plays")
		-- a laser on its turn lights if any of its rays draws under randomShare
		local expected = 1 - (1 - patterns.randomShare) ^ rays
		check(math.abs(lit / turns - expected) < 0.05, `the share of lit turns stays ({lit / turns} of {expected})`)
	end
)

test("rapid_fire: off between steps, sweeping while it fires, white on hits, the rest accent; seekable", function()
	local rig, p = newRig(), laserParams()
	local burst = 32
	for hold = 0, 3 do
		Lasers.evaluate(rig, FIRE, context(32 + hold * 8, false), p, nil)
		if rig.state.fireGroup == GROUP.Burst then
			burst = 32 + hold * 8
		end
	end
	Lasers.evaluate(rig, FIRE, context(burst + 0.2, false), p, nil)
	check(litCount(rig) == 0, "off after fireDuty of the step")
	Lasers.evaluate(rig, FIRE, context(burst + 0.26, false), p, nil)
	local x1 = Lasers.frames(rig)[1].rays[1].x
	check(litCount(rig) == 16, "on at the next step")
	local onRole = Lasers.frames(rig)[1].rays[1].role
	check(onRole == ROLE.Accent, "an off-hit step in the accent")
	Lasers.evaluate(rig, FIRE, context(burst + 1.01, false), p, nil)
	check(Lasers.frames(rig)[1].rays[1].x ~= x1, "the beams sweep on")
	local atHit = burst + (2 - (burst - 32) % 2) % 2
	Lasers.evaluate(rig, FIRE, context(atHit + 0.01, false), p, nil)
	check(Lasers.frames(rig)[1].rays[1].role == ROLE.ImpactWhite, "white on a hit")
	check(Lasers.frames(rig)[1].shape == nil, "fire has no shape")
	check(Lasers.frames(rig)[1].limited == true, "fire selects within the limit itself")
	Lasers.evaluate(rig, FIRE, context(burst + 0.26, false), p, nil)
	local again = newRig()
	Lasers.evaluate(again, FIRE, context(burst + 0.26, false), p, nil)
	check(again.frames[1].rays[1].x == Lasers.frames(rig)[1].rays[1].x, "the same beat reads the same")
end)

test("rapid_fire: a refused step stays dark; reduced motion is steady with no onset and calm motion", function()
	local rig, p = newRig(), laserParams()
	Lasers.evaluate(rig, FIRE, context(32.01, false), p, function(_t: number): boolean
		return false
	end)
	check(litCount(rig) == 0, "refused")
	local lits: { number } = {}
	for i = 0, 8 do
		Lasers.evaluate(rig, FIRE, context(32 + i * 0.11, true), p, function(_t: number): boolean
			return false
		end)
		lits[i + 1] = litCount(rig)
		check(Lasers.frames(rig)[1].rays[1].role == ROLE.Accent, "no white")
	end
	for _, lit in lits do
		check(lit == 8, "restShare of the rays hold steady")
	end
	local calm = newRig()
	Lasers.evaluate(calm, FIRE, context(32, true), p, nil)
	check(calm.frames[1].brightness == 1, "no fade")
end)

test("rapid_fire and tower_shapes allocate nothing per frame", function()
	local rig, p = newRig(), laserParams()
	local shapes = spanRow(LOOK.TowerShapes, 16, 32, 64, 0)
	local ctx = context(32, false)
	Lasers.evaluate(rig, FIRE, ctx, p, nil)
	Lasers.evaluate(rig, shapes, ctx, p, nil)
	local before = gcinfo()
	for i = 1, ALLOC_RUNS do
		ctx.beat = 32 + (i % 128) * 0.25
		ctx.songTime = ctx.beat * BEAT_SECONDS
		Lasers.evaluate(rig, if i % 2 == 0 then FIRE else shapes, ctx, p, nil)
	end
	local grown = gcinfo() - before
	check(grown <= ALLOC_MARGIN_KB, "allocated " .. grown .. " KB")
end)

test("the onsets: one per step on the anchor's grid, inside the span", function()
	local p = laserParams()
	local out: { Onset } = {}
	local function beatTime(b: number): number
		return b * BEAT_SECONDS
	end
	local row = spanRow(LOOK.RapidFire, 0.5, 36, 40, 0)
	check(Lasers.onsets(row, p, 36, 40, beatTime, out) == 8, "8 8ths in 4 beats")
	check(out[1].time == 36 * BEAT_SECONDS, "from the span's start")
	local shapes: { Onset } = {}
	local draw = spanRow(LOOK.TowerShapes, 16, 36, 64, 0)
	-- 8ths from 36 up to the cut a beat before 48, then from 48 to the span's end with no cut
	check(Lasers.onsets(draw, p, 36, 64, beatTime, shapes) == 22 + 32, "the refires and their turns, none in the cut")
	check(shapes[1].time == 36 * BEAT_SECONDS and shapes[2].time == 36.5 * BEAT_SECONDS, "from the span's start")
	check(
		shapes[22].time == 46.5 * BEAT_SECONDS and shapes[23].time == 48 * BEAT_SECONDS,
		"the change on the anchor's grid"
	)
	local ids: { [string]: boolean } = {}
	for _, onset in shapes do
		check(ids[onset.id] == nil, "each onset's id is its own")
		ids[onset.id] = true
	end
end)

test("tower_shapes: the order, cut a beat before the bar, white on the refire, others dark", function()
	local rig, p = newRig(), laserParams()
	local row = spanRow(LOOK.TowerShapes, 16, 32, 80, 1)
	local frames = Lasers.frames(rig)
	local function at(beat: number): RoomTypes.LaserShape
		check(Lasers.evaluate(rig, row, context(beat, false), p, nil), "evaluates")
		return frames[1].shape :: RoomTypes.LaserShape
	end
	local refire = at(32.1)
	check(refire.offset == 2 and refire.level == 1 and refire.white, "the refire")
	check(frames[1].rays[1].role == ROLE.ImpactWhite and frames[1].rays[1].intensity == 1, "its rays carry it")
	check(frames[2].shape == nil and frames[2].brightness == 0 and not frames[2].rays[1].valid, "others dark")
	check(frames[4].rays[2].intensity == 0, "others have every ray dark")
	local held = at(40)
	check(held.level == 1 and not held.white and frames[1].rays[1].role == ROLE.Accent, "held in the accent")
	check(at(46.9).level == 1, "still lit before the cut")
	local cut = at(47.5)
	check(cut.level == 0 and cut.offset == 2, "the cut keeps the shape")
	local next = at(48)
	check(next.offset == 3 and next.level == 1 and next.white, "the next refires on the downbeat")
	check(at(79.5).level == 1, "no cut at the span's end")
	local other = at(70)
	check(other.offset == 4, "in order, from the span's first")
	Lasers.evaluate(rig, spanRow(LOOK.RapidFire, 0.25, 32, 64, 0), context(40, false), p, nil)
	check(frames[1].shape == nil, "another look clears the shape")
end)

test("tower_shapes: a refused refire has no cut and no white", function()
	local rig, p = newRig(), laserParams()
	local row = spanRow(LOOK.TowerShapes, 16, 32, 80, 0)
	local function no(_t: number): boolean
		return false
	end
	Lasers.evaluate(rig, row, context(47.5, false), p, no)
	check((rig.frames[1].shape :: RoomTypes.LaserShape).level == 1, "no cut")
	Lasers.evaluate(rig, row, context(48.1, false), p, no)
	check(not (rig.frames[1].shape :: RoomTypes.LaserShape).white, "no white")
end)

test("tower_shapes under reduced motion: no cut, no white, a dim change", function()
	local rig, p = newRig(), laserParams()
	local row = spanRow(LOOK.TowerShapes, 16, 32, 80, 0)
	local frames = rig.frames
	local lowest = 1
	for i = 0, 96 do
		Lasers.evaluate(rig, row, context(32 + i * 0.5, true), p, nil)
		local shape = frames[1].shape :: RoomTypes.LaserShape
		check(not shape.white, "no white")
		lowest = math.min(lowest, shape.level)
	end
	check(math.abs(lowest - PATTERNS.calmDim) < TOLERANCE, "dims to calmDim at a change, no lower")
end)

test("tower_shapes: one laser per tower on 8ths from the refire, a refused turn keeping the one before", function()
	local list: { Projector } = {}
	for tower = 1, 2 do
		for place = 1, 3 do
			-- the rig sorts by coordinate, against the rows' order, so a place can only come from its row
			local coordinate = (tower - 1) * 0.5 + (3 - place) * 0.1
			local id = `t{tower}p{place}`
			table.insert(
				list,
				{ id = id, rayCount = 4, coordinate = coordinate, side = 1, tower = tower, towerPlace = place }
			)
		end
	end
	local made = Lasers.new(list)
	assert(made.ok, "rig")
	local rig, p = made.value, laserParams()
	local row = spanRow(LOOK.TowerShapes, 16, 32, 80, 0)
	local function litAt(beat: number, reduce: boolean, gate: RoomTypes.FlashGate?): string
		check(Lasers.evaluate(rig, row, context(beat, reduce), p, gate), "evaluates")
		local names: { string } = {}
		for _, frame in rig.frames do
			local on = frame.rays[1].intensity > 0
			check(on == (frame.shape ~= nil and frame.shape.level > 0), "the rays carry the shape")
			if on then
				table.insert(names, frame.projectorId)
			end
		end
		table.sort(names)
		return table.concat(names, " ")
	end
	check(litAt(32.1, false, nil) == "t1p1 t2p1", "the refire: place 1 on both towers")
	check(litAt(32.6, false, nil) == "t1p2 t2p2", "the next 8th: place 2")
	check(litAt(33.1, false, nil) == "t1p3 t2p3", "then place 3")
	check(litAt(33.6, false, nil) == "t1p1 t2p1", "and round")
	check(litAt(48.1, false, nil) == "t1p1 t2p1", "each shape starts at place 1")
	check(litAt(47.5, false, nil) == "", "the cut darkens them")
	local function refuse(from: number, to: number): RoomTypes.FlashGate
		return function(t: number): boolean
			return not (t >= (from - 0.01) * BEAT_SECONDS and t <= (to + 0.01) * BEAT_SECONDS)
		end
	end
	check(litAt(32.6, false, refuse(32.5, 32.5)) == "t1p1 t2p1", "a refused turn keeps the one before")
	check(litAt(33.1, false, refuse(32.5, 32.5)) == "t1p3 t2p3", "the next accepted turn is its own")
	check(litAt(33.1, false, refuse(32.5, 33)) == "t1p1 t2p1", "two refused keep the same")
	check(
		litAt(47.6, false, refuse(48, 48)) == litAt(46.6, false, nil),
		"a refused refire: no cut, the last turn holds"
	)
	row = spanRow(LOOK.TowerShapes, 16, 36, 80, 0)
	check(litAt(36.1, false, nil) == "t1p1 t2p1", "a span off the grid: place 1 at its own refire")
	check(litAt(37.1, false, nil) == "t1p3 t2p3", "counting from there")
	for i = 0, 40 do
		check(litAt(36 + i * 0.3, true, nil) == "t1p1 t2p1", "reduced motion: place 1, steady")
	end
end)

test("Lasers.new: a tower with no place is invalid", function()
	check(not Lasers.new({ { id = "x", rayCount = 1, coordinate = 0, side = 1, tower = 1 } }).ok, "refused")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("patternplan: " .. table.concat(failed, ", "))
end
