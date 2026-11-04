--!strict
-- Offline tests for the show core's scene planner (studio/club/client/Show/ScenePlan.luau): every golden row of
-- fixtures/planner.luau (the reference's plan_scenes, its exact float ties and the infeasible case as an explicit
-- Infeasible failure), the invalid policies, and the score compiler's binding (one cue per phrase, BASELINE alone, a
-- drop by the scene rule's set (scenerules.luau covers the rule),
-- the fallback with its reason, keyed variations, the cues covering the track with BASELINE before the first phrase,
-- found by ShowCore's lookup). Run from the repo root:
--     luau studio/club/tests/show/planner.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The compiler cases
-- use the tests' own small track, so the expectations don't move when a scene is tuned.
local ScenePlan = require("../../client/Show/ScenePlan")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local BeatMap = require("../../client/Show/BeatMap")
local Energy = require("../../client/Show/Energy")
local KeyedRandom = require("../../client/Show/KeyedRandom")
local fixtures = require("./fixtures/planner")
local Rig = require("./rig")

type PlanFeature = ScenePlan.PlanFeature
type PlanScene = ScenePlan.PlanScene
type PlanTransition = ScenePlan.PlanTransition

-- the golden tolerance for a replayed score (archive docs/18-validation-and-acceptance.md)
local TOLERANCE = 1e-9
-- a song time just after the track's start, before its first phrase in the coverage test
local JUST_AFTER_START = 0.01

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

type Row = typeof(fixtures.planScenes[1])

local function policy(row: Row, transitions: { PlanTransition }): ScenePlan.PlanPolicy
	return {
		rareBudget = row.rareBudget,
		maxRepeat = row.maxRepeat,
		repetitionPenalty = row.repetitionPenalty,
		transitions = transitions,
	}
end

test("planScenes matches every golden row, ties and the infeasible case included", function()
	for _, row in fixtures.planScenes do
		local features: { PlanFeature } = {}
		for _, f in row.features do
			table.insert(features, {
				energy = if f.hasEnergy then f.energy else nil,
				fluidity = if f.hasFluidity then f.fluidity else nil,
			})
		end
		local scenes: { PlanScene } = {}
		for _, s in row.scenes do
			table.insert(scenes, { id = s.id, energy = s.energy, fluidity = s.fluidity, rare = s.rare })
		end
		local transitions: { PlanTransition } = {}
		for _, t in row.transitionCosts do
			table.insert(transitions, { from = t.from, to = t.to, forbidden = t.forbidden, cost = t.cost })
		end
		local result = ScenePlan.planScenes(features, scenes, policy(row, transitions))
		if not row.feasible then
			eq(result.ok, false, row.name .. " ok")
			if not result.ok then
				eq(result.reason, ShowNames.Reason.Infeasible, row.name .. " reason")
			end
		else
			if not result.ok then
				error(row.name .. ": failed with " .. result.reason)
			end
			eq(#result.value.path, #row.path, row.name .. " length")
			for i, id in row.path do
				eq(result.value.path[i], id, row.name .. " path " .. i)
			end
			if not (math.abs(result.value.score - row.score) <= TOLERANCE) then
				error(string.format("%s: score %.17g, expected %.17g", row.name, result.value.score, row.score))
			end
		end
	end
end)

test("the start sentinel names the first phrase's transitions", function()
	eq(ScenePlan.START, fixtures.planScenes[3].transitionCosts[2].from, "start")
end)

test("invalid policies fail with InvalidInput", function()
	local scenes: { PlanScene } = { { id = "a", energy = 0.5, fluidity = 0.5, rare = false } }
	local features: { PlanFeature } = { {} }
	local cases: { ScenePlan.PlanPolicy } = {
		{ rareBudget = -1, maxRepeat = 2, repetitionPenalty = 0, transitions = {} },
		{ rareBudget = 1, maxRepeat = 0, repetitionPenalty = 0, transitions = {} },
		{ rareBudget = 1, maxRepeat = 2, repetitionPenalty = -0.1, transitions = {} },
		{
			rareBudget = 1,
			maxRepeat = 2,
			repetitionPenalty = 0,
			transitions = { { from = "a", to = "a", forbidden = false, cost = -1 } },
		},
	}
	for i, p in cases do
		local r = ScenePlan.planScenes(features, scenes, p)
		eq(r.ok, false, "case " .. i)
	end
	local none = ScenePlan.planScenes(features, {}, cases[1])
	eq(none.ok, false, "no scenes")
	local twice = ScenePlan.planScenes(features, { scenes[1], scenes[1] }, {
		rareBudget = 1,
		maxRepeat = 2,
		repetitionPenalty = 0,
		transitions = {},
	})
	eq(twice.ok, false, "duplicate ids")
end)

-- every beat of the track is in exactly one cue: the cues run from the first knot to the last, each starting where the
-- previous ends, none empty, their ids distinct
local function covers(score: ShowTypes.ShowScore, analysis: ShowTypes.TrackAnalysis)
	local cues = score.cues
	assert(#cues > 0, "some cue")
	eq(cues[1].startBeat, analysis.firstBeat, "the first cue starts at the first knot")
	eq(cues[#cues].endBeat, analysis.firstBeat + #analysis.beats - 1, "the last cue ends at the last knot")
	local ids: { [string]: boolean } = {}
	for i, c in cues do
		assert(c.endBeat > c.startBeat, "cue " .. i .. " not empty")
		assert(ids[c.id] == nil, "cue id " .. c.id .. " distinct")
		ids[c.id] = true
		if i > 1 then
			eq(c.startBeat, cues[i - 1].endBeat, "cue " .. i .. " starts where the previous ends")
		end
	end
end

local function compiled(config: ShowTypes.ShowConfig)
	local map = BeatMap.fromAnalysis(config.analysis)
	assert(map.ok, "beat map")
	return ScenePlan.compile(config, map.value, Energy.build(config.analysis, map.value))
end

test("BASELINE alone binds every phrase to BASELINE with no fallback", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline })
	local score = compiled(config)
	eq(#score.cues, #config.analysis.phrases, "one cue per phrase")
	eq(score.fallback, nil, "fallback")
	for i, cue in score.cues do
		eq(cue.sceneId, ShowNames.SceneId.Baseline, "cue " .. i)
		eq(cue.startBeat, config.analysis.phrases[i], "start " .. i)
	end
	local last = score.cues[#score.cues]
	eq(last.endBeat, config.analysis.firstBeat + #config.analysis.beats - 1, "last cue ends at the last knot")
end)

-- the loud phrase the scene-rule cases label a drop (Rig.ENERGIES' first full-energy phrase)
local DROP_PHRASE = 4

test("three scenes plan every phrase by the scene rule: a hard drop to HAMMER, a club drop to ORBIT", function()
	local cases: { { set: ShowTypes.SetKind, scene: ShowTypes.SceneId } } = {
		{ set = ShowNames.SetKind.Hard, scene = ShowNames.SceneId.Hammer },
		{ set = ShowNames.SetKind.Club, scene = ShowNames.SceneId.Orbit },
	}
	for _, case in cases do
		local config = Rig.config({ ShowNames.SceneId.Baseline, ShowNames.SceneId.Orbit, ShowNames.SceneId.Hammer })
		config.set = case.set
		config.analysis = table.clone(config.analysis)
		local sections = table.clone(config.analysis.sections)
		sections[DROP_PHRASE] = table.clone(sections[DROP_PHRASE])
		sections[DROP_PHRASE].label = ShowNames.SectionLabel.Drop
		config.analysis.sections = sections
		local score = compiled(config)
		eq(score.fallback, nil, "fallback")
		eq(score.cues[DROP_PHRASE].sceneId, case.scene, case.set .. " drop")
		eq(score.compilerVersion, ScenePlan.COMPILER_VERSION, "compiler version")
	end
end)

test("the score and its variation keys are the same on every compile and key on the seed", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline, ShowNames.SceneId.Orbit, ShowNames.SceneId.Hammer })
	local a, b = compiled(config), compiled(config)
	for i, cue in a.cues do
		eq(cue.sceneId, b.cues[i].sceneId, "scene " .. i)
		eq(cue.variationKey, b.cues[i].variationKey, "key " .. i)
		eq(#cue.variationKey, 8, "hex digits " .. i)
	end
	local reseeded = table.clone(config)
	reseeded.seed = config.seed + 1
	local c = compiled(reseeded)
	eq(c.cues[1].variationKey ~= a.cues[1].variationKey, true, "another seed, another key")
end)

test("a plan failure falls back to all-BASELINE with its reason", function()
	local config = Rig.config({ ShowNames.SceneId.Orbit, ShowNames.SceneId.Hammer })
	config.planner = { rareBudget = 0, maxRepeat = 1, repetitionPenalty = 0, presetRevision = 3 }
	config.fits = table.clone(config.fits)
	config.fits[ShowNames.SceneId.Orbit] = { energy = 0.4, fluidity = 0.95, rare = true }
	config.fits[ShowNames.SceneId.Hammer] = { energy = 0.9, fluidity = 0.12, rare = true }
	local score = compiled(config)
	eq(score.fallback, nil, "the scene rule has no rare budget, so it never fails")
	eq(score.presetRevision, 3, "preset revision")
	local missing = Rig.config({ ShowNames.SceneId.Orbit, ShowNames.SceneId.Hammer })
	missing.fits = { [ShowNames.SceneId.Orbit] = missing.fits[ShowNames.SceneId.Orbit] }
	eq(compiled(missing).fallback, ShowNames.Reason.InvalidInput, "a scene without a fit")
	local empty = Rig.config({})
	eq(compiled(empty).fallback, ShowNames.Reason.InvalidInput, "no scenes")
	local phraseless = Rig.config({ ShowNames.SceneId.Baseline })
	phraseless.analysis = table.clone(phraseless.analysis)
	phraseless.analysis.phrases = {}
	local none = compiled(phraseless)
	eq(none.fallback, ShowNames.Reason.Unknown, "no phrases")
	eq(#none.cues, 1, "one cue")
	eq(none.cues[1].sceneId, ShowNames.SceneId.Baseline, "the whole track on BASELINE")
	covers(none, phraseless.analysis)
end)

test("the cues cover the track, BASELINE before the first phrase, and the cue lookup finds each", function()
	local config = Rig.config({ ShowNames.SceneId.Baseline, ShowNames.SceneId.Orbit, ShowNames.SceneId.Hammer })
	local planned = compiled(config)
	covers(planned, config.analysis)
	local late = table.clone(config)
	late.analysis = table.clone(config.analysis)
	local phrases = table.clone(config.analysis.phrases)
	table.remove(phrases, 1)
	late.analysis.phrases = phrases
	local score = compiled(late)
	covers(score, late.analysis)
	local lead = score.cues[1]
	eq(lead.sceneId, ShowNames.SceneId.Baseline, "the lead cue plays BASELINE")
	eq(lead.id, KeyedRandom.fromInt(ScenePlan.LEAD_INDEX), "the lead cue's id")
	eq(lead.endBeat, phrases[1], "the lead cue ends at the first phrase")
	eq(#score.cues, #phrases + 1, "one cue per phrase and the lead")
	for i = 2, #score.cues do
		eq(score.cues[i].id, KeyedRandom.fromInt(i - 1), "phrase cue id " .. i)
	end
	local map = BeatMap.fromAnalysis(late.analysis)
	assert(map.ok, "beat map")
	-- ShowCore's lookup: the last cue starting at or before the beat, when the beat is before its end
	local starts = {}
	for i, c in score.cues do
		starts[i] = c.startBeat
	end
	local function cueAt(beat: number): ShowTypes.ScoreCue?
		local k = BeatMap.bisectRight(starts, beat)
		return if k > 0 and beat < score.cues[k].endBeat then score.cues[k] else nil
	end
	local early = cueAt(BeatMap.beatAt(map.value, JUST_AFTER_START) :: number)
	assert(early ~= nil and early.id == lead.id, "just after 0 the lead cue plays")
	eq(early.sceneId, ShowNames.SceneId.Baseline, "just after 0 resolves to BASELINE")
	local first = cueAt(phrases[1])
	assert(first ~= nil and first.id == score.cues[2].id, "the first phrase's own cue at its start")
	for _, c in score.cues do
		eq(cueAt(c.startBeat), c, "each cue found at its start")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("planner tests failed: " .. table.concat(failed, ", "))
end
