--!strict
-- The show core's per-phrase plan (brief 41 item 5): the exact scene planner, a port of the archive's
-- reference/psc/planner.py plan_scenes, and the compiler that binds one track's ShowScore from its analysis once, so
-- the score is fixed per track and a late join or a seek can't give a different history (I05, I09).
--
-- planScenes is the reference's dynamic program over states (previous scene, run length, rare count): states in
-- (previous, run, rare) order, scenes in id order, a candidate's value score + sceneScore - transition, less
-- repetitionPenalty on a repeat, ties to the lexicographically smaller path; the best final state by (score, then the
-- smaller path). sceneScore is -(2 (energy - E)^2 + (fluidity - F)^2), a feature absent from the row reading
-- FEATURE_DEFAULT. A transition (from, to) absent from the list costs 0; a forbidden one is excluded; from START is
-- the first phrase.
--
-- compile binds the score:
--   - the cues cover the track, [the beat map's first knot, its last knot) in beats, in order, with no gap or overlap,
--     so every beat of the track has exactly one cue:
--       - one cue per phrase: phrase k is [phrases[k], phrases[k + 1]) in beats, the last ending at the last knot,
--         each clipped to the track; a phrase that ends at or before its start (after clipping) has no cue. The last
--         phrase cue so always ends at the last knot (a phrase past it is empty and its predecessor is clipped there).
--         A last span shorter than TAIL_SHARE of the phrase length (phrases[n] - phrases[n - 1]) joins the span before
--         it, so the score never ends in a short fragment (the last phrase, FINALE's, takes the tail);
--       - a BASELINE cue over [first knot, the first phrase cue's start) when the first phrase starts after the first
--         knot; with no phrase cue (a failure below) one BASELINE cue covers the whole track;
--       - a phrase whose pick has ignitionBeats (SceneRules) is two cues: IGNITION over its first ignitionBeats beats,
--         keyed ignitionIndex(k), then its scene over the rest, keyed k;
--       - a cue's index keys its id (KeyedRandom.fromInt) and variation: phrase cues 1 to n, the leading cue
--         LEAD_INDEX and phrase k's IGNITION cue ignitionIndex(k) = FORCED_INDEX - k (from FORCED_INDEX - 1 down), so
--         adding the lead or an IGNITION cue moves no other cue's id or variation;
--   - a phrase's features: energy the Energy mean over the phrase's song time (unknown is 0, calm, I08); fluidity
--     absent, so the planner reads its default;
--   - the scenes: config.scenes with a config.fits entry. One scene binds every cue to it with no plan; two or more
--     run the scene rule (SceneRules.plan, the scene before the first phrase BASELINE when the lead cue plays, the
--     scorer sceneScore over config.fits), and its reasons become ShowScore.notes: one per downgraded phrase cue, by
--     its id, and the plan's own with cueId nil. config.planner (REFERENCE_POLICY when nil) gives presetRevision;
--   - each cue's variation: variation is KeyedRandom.hash of (seed, track key, cue index, scene id), variationKey its
--     8-digit hex text, so a scene's choices key on the cue alone;
--   - a failure (no phrases: Unknown; phrases not finite and increasing, an empty scene list or a scene without a fit:
--     InvalidInput; no feasible sequence: Infeasible) binds every cue to BASELINE and records the reason in
--     ShowScore.fallback (A18: the fallback terminates).
--
-- API:
--   ScenePlan.START, ScenePlan.FEATURE_DEFAULT, ScenePlan.REFERENCE_POLICY, ScenePlan.COMPILER_VERSION,
--   ScenePlan.LEAD_INDEX, ScenePlan.FORCED_INDEX
--   ScenePlan.ignitionIndex(k) -> number                   the index keying phrase k's IGNITION cue
--   ScenePlan.TAIL_SHARE, ScenePlan.phraseSpans(phrases, firstBeat, lastBeat) -> { { number } }?
--       the phrase cues' [start, end) spans, above; nil when the phrases are not finite and strictly increasing
--   ScenePlan.sceneScore(scene, feature) -> number
--   ScenePlan.planScenes(features, scenes, policy) -> Outcome<PlanResult>
--       InvalidInput for no scenes, duplicate scene ids, rareBudget < 0, maxRepeat < 1, a negative
--       repetitionPenalty or a non-forbidden transition cost that is negative or non-finite; Infeasible when no
--       sequence fits (the reference's ValueError, so the caller applies its fallback)
--   ScenePlan.compile(config, map, energy) -> ShowScore      frozen; never fails (failures fall back, above)
--   ScenePlan.forcedCue(config, scene, map) -> ScoreCue      scene over the whole track, [first knot, last knot), keyed
--                                                            as a cue of index FORCED_INDEX (ShowCompile.forced, for
--                                                            ShowCore's evaluateForced); never part of a score
-- Compile time only: it allocates freely. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames, BeatMap,
-- Energy, KeyedRandom, SceneRules and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.ScenePlan. Mirror of
-- studio/club/client/Show/ScenePlan.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local BeatMap = require("./BeatMap")
local Energy = require("./Energy")
local KeyedRandom = require("./KeyedRandom")
local SceneRules = require("./SceneRules")
local Vec = require("./Vec")

type ShowConfig = ShowTypes.ShowConfig
type ShowScore = ShowTypes.ShowScore
type ScoreCue = ShowTypes.ScoreCue
type SceneId = ShowTypes.SceneId
type Reason = ShowTypes.Reason
type PlannerParams = ShowTypes.PlannerParams
type Outcome<T> = ShowTypes.Outcome<T>
type BeatMap = BeatMap.BeatMap
type EnergyTrack = Energy.EnergyTrack
type Pick = SceneRules.Pick
type ScoreNote = ShowTypes.ScoreNote

-- a scene the planner may pick: its id and its fit (ShowTypes.SceneFit)
export type PlanScene = { id: string, energy: number, fluidity: number, rare: boolean }
-- one phrase's features; nil reads FEATURE_DEFAULT
export type PlanFeature = { energy: number?, fluidity: number? }
-- the cost of following scene from with scene to; forbidden excludes it (cost then unused)
export type PlanTransition = { from: string, to: string, forbidden: boolean, cost: number }
export type PlanPolicy = {
	rareBudget: number,
	maxRepeat: number,
	repetitionPenalty: number,
	transitions: { PlanTransition },
}
export type PlanResult = { path: { string }, score: number }

-- a dynamic-program state: the previous scene, its run, the rare count, the best score and its path
type State = { previous: string, run: number, rare: number, score: number, path: { string } }

local REASON = ShowNames.Reason

local ScenePlan = {}

-- the previous scene before the first phrase
ScenePlan.START = ""
-- the value of a feature absent from a row (the reference's features.get default)
ScenePlan.FEATURE_DEFAULT = 0.5
-- the reference's own defaults for plan_scenes, played when the config names no policy; presetRevision 0 marks a
-- score with no versioned preset
ScenePlan.REFERENCE_POLICY = table.freeze({
	rareBudget = 1,
	maxRepeat = 2,
	repetitionPenalty = 0.15,
	presetRevision = 0,
}) :: PlannerParams
-- this compiler's version, recorded in every score (I09)
ScenePlan.COMPILER_VERSION = 3
-- the index that keys the leading BASELINE cue's id and variation, below every phrase cue's
ScenePlan.LEAD_INDEX = 0
-- the index that keys a forced cue's id and variation (forcedCue), below the leading cue's
ScenePlan.FORCED_INDEX = -1
-- a trailing span shorter than this share of the phrase length (the last two phrase starts' step) joins the span before
ScenePlan.TAIL_SHARE = 0.5

function ScenePlan.ignitionIndex(k: number): number
	return ScenePlan.FORCED_INDEX - k
end

-- sceneScore's weight on the energy term
local ENERGY_WEIGHT = 2
-- the separator of a state key's fields: a byte no scene id holds
local KEY_SEPARATOR = "\0"
-- variationKey is the hash as 8 hex digits
local VARIATION_FORMAT = "%08x"

function ScenePlan.sceneScore(scene: PlanScene, feature: PlanFeature): number
	local e = if feature.energy ~= nil then feature.energy else ScenePlan.FEATURE_DEFAULT
	local f = if feature.fluidity ~= nil then feature.fluidity else ScenePlan.FEATURE_DEFAULT
	local de, df = scene.energy - e, scene.fluidity - f
	return -(ENERGY_WEIGHT * (de * de) + df * df)
end

local function pathLess(a: { string }, b: { string }): boolean
	for i = 1, math.min(#a, #b) do
		if a[i] ~= b[i] then
			return a[i] < b[i]
		end
	end
	return #a < #b
end

local function stateLess(a: State, b: State): boolean
	if a.previous ~= b.previous then
		return a.previous < b.previous
	end
	if a.run ~= b.run then
		return a.run < b.run
	end
	return a.rare < b.rare
end

-- the transitions as from -> to -> entry; nil when a usable cost is invalid
local function transitionMap(transitions: { PlanTransition }): { [string]: { [string]: PlanTransition } }?
	local map: { [string]: { [string]: PlanTransition } } = {}
	for _, t in transitions do
		if not t.forbidden and not (Vec.finite(t.cost) and t.cost >= 0) then
			return nil
		end
		local row = map[t.from]
		if row == nil then
			row = {}
			map[t.from] = row
		end
		row[t.to] = t
	end
	return map
end

local function policyValid(scenes: { PlanScene }, policy: PlanPolicy): boolean
	if #scenes == 0 or not (policy.rareBudget >= 0 and policy.maxRepeat >= 1 and policy.repetitionPenalty >= 0) then
		return false
	end
	local seen: { [string]: boolean } = {}
	for _, scene in scenes do
		if seen[scene.id] ~= nil then
			return false
		end
		seen[scene.id] = true
	end
	return true
end

-- one phrase's step: every state followed by every scene, keeping the best candidate per next state
local function step(
	states: { State },
	scenes: { PlanScene },
	feature: PlanFeature,
	policy: PlanPolicy,
	costs: { [string]: { [string]: PlanTransition } }
): { State }
	local nextStates: { [string]: State } = {}
	for _, state in states do
		local row = costs[state.previous]
		for _, scene in scenes do
			local repeated = state.previous == scene.id
			local run = if repeated then state.run + 1 else 1
			local rare = state.rare + (if scene.rare then 1 else 0)
			local entry = if row ~= nil then row[scene.id] else nil
			local forbidden = entry ~= nil and entry.forbidden
			if not forbidden and run <= policy.maxRepeat and rare <= policy.rareBudget then
				local transition = if entry ~= nil then entry.cost else 0
				local value = state.score + ScenePlan.sceneScore(scene, feature) - transition
				if repeated then
					value -= policy.repetitionPenalty
				end
				local path = table.clone(state.path)
				table.insert(path, scene.id)
				local key = scene.id
					.. KEY_SEPARATOR
					.. KeyedRandom.fromInt(run)
					.. KEY_SEPARATOR
					.. KeyedRandom.fromInt(rare)
				local incumbent = nextStates[key]
				if
					incumbent == nil
					or value > incumbent.score
					or (value == incumbent.score and pathLess(path, incumbent.path))
				then
					nextStates[key] = { previous = scene.id, run = run, rare = rare, score = value, path = path }
				end
			end
		end
	end
	local out: { State } = {}
	for _, state in nextStates do
		table.insert(out, state)
	end
	table.sort(out, stateLess)
	return out
end

function ScenePlan.planScenes(features: { PlanFeature }, scenes: { PlanScene }, policy: PlanPolicy): Outcome<PlanResult>
	local costs = transitionMap(policy.transitions)
	if costs == nil or not policyValid(scenes, policy) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	local ordered = table.clone(scenes)
	table.sort(ordered, function(a: PlanScene, b: PlanScene): boolean
		return a.id < b.id
	end)
	local states: { State } = { { previous = ScenePlan.START, run = 0, rare = 0, score = 0, path = {} } }
	for _, feature in features do
		states = step(states, ordered, feature, policy, costs)
		if #states == 0 then
			return { ok = false, reason = REASON.Infeasible }
		end
	end
	local best = states[1]
	for _, state in states do
		if state.score > best.score or (state.score == best.score and pathLess(state.path, best.path)) then
			best = state
		end
	end
	return { ok = true, value = { path = best.path, score = best.score } }
end

function ScenePlan.phraseSpans(phrases: { number }, firstBeat: number, lastBeat: number): { { number } }?
	local spans: { { number } } = {}
	for k, start in phrases do
		if not Vec.finite(start) or (k > 1 and start <= phrases[k - 1]) then
			return nil
		end
		local finish = math.min(if k < #phrases then phrases[k + 1] else lastBeat, lastBeat)
		local from = math.max(start, firstBeat)
		if finish > from then
			table.insert(spans, { from, finish })
		end
	end
	local n = #spans
	if n >= 2 and #phrases >= 2 then
		local tail, length = spans[n], phrases[#phrases] - phrases[#phrases - 1]
		if tail[2] - tail[1] < ScenePlan.TAIL_SHARE * length then
			spans[n - 1] = { spans[n - 1][1], tail[2] }
			spans[n] = nil
		end
	end
	return spans
end

-- the planner's scenes from config.scenes and config.fits; nil when the list is empty or a scene has no fit
local function planScenesOf(config: ShowConfig): { PlanScene }?
	if #config.scenes == 0 then
		return nil
	end
	local out: { PlanScene } = {}
	for _, id: SceneId in config.scenes do
		local fit = config.fits[id]
		if fit == nil then
			return nil
		end
		local name: string = id
		table.insert(out, { id = name, energy = fit.energy, fluidity = fit.fluidity, rare = fit.rare })
	end
	return out
end

-- each span's pick and the plan's own reason, or nil and the reason the plan failed
local function choose(
	config: ShowConfig,
	spans: { { number } },
	map: BeatMap,
	energy: EnergyTrack
): ({ Pick }?, Reason?)
	local scenes = planScenesOf(config)
	if scenes == nil then
		return nil, REASON.InvalidInput
	end
	if #scenes == 1 then
		local picks: { Pick } = {}
		for k in spans do
			picks[k] = { scene = config.scenes[1], ignitionBeats = nil, reason = nil }
		end
		return picks, nil
	end
	local energies: { number } = {}
	for _, span in spans do
		local t0, t1 = BeatMap.timeAt(map, span[1]), BeatMap.timeAt(map, span[2])
		table.insert(energies, if t0 ~= nil and t1 ~= nil then Energy.mean(energy, t0, t1) else 0)
	end
	local function scorer(scene: SceneId, e: number, f: number?): number
		local fit = config.fits[scene]
		if fit == nil then
			return SceneRules.NO_FIT_SCORE
		end
		local planned: PlanScene = { id = scene, energy = fit.energy, fluidity = fit.fluidity, rare = fit.rare }
		return ScenePlan.sceneScore(planned, { energy = e, fluidity = f })
	end
	local previous: SceneId? = if spans[1][1] > map.firstBeat then ShowNames.SceneId.Baseline else nil
	local plan = SceneRules.plan(config, spans, energies, previous, scorer, map)
	return plan.picks, plan.reason
end

local function cue(config: ShowConfig, index: number, scene: SceneId, span: { number }): ScoreCue
	local hash = KeyedRandom.hash({
		KeyedRandom.fromInt(config.seed),
		config.analysis.key,
		KeyedRandom.fromInt(index),
		scene,
	})
	return table.freeze({
		id = KeyedRandom.fromInt(index),
		sceneId = scene,
		startBeat = span[1],
		endBeat = span[2],
		variation = hash,
		variationKey = string.format(VARIATION_FORMAT, hash),
	})
end

function ScenePlan.forcedCue(config: ShowConfig, scene: SceneId, map: BeatMap): ScoreCue
	return cue(config, ScenePlan.FORCED_INDEX, scene, { map.firstBeat, map.firstBeat + #map.times - 1 })
end

function ScenePlan.compile(config: ShowConfig, map: BeatMap, energy: EnergyTrack): ShowScore
	local analysis = config.analysis
	local firstBeat, lastBeat = map.firstBeat, map.firstBeat + #map.times - 1
	local spans = ScenePlan.phraseSpans(analysis.phrases, firstBeat, lastBeat)
	local picks: { Pick }?, reason: Reason? = nil, nil
	if spans == nil then
		reason = REASON.InvalidInput
	elseif #spans == 0 then
		reason = REASON.Unknown
	else
		picks, reason = choose(config, spans, map, energy)
	end
	-- a plan's own reason is a note; a failure's is the fallback
	local notes: { ScoreNote } = {}
	if picks ~= nil and reason ~= nil then
		table.insert(notes, table.freeze({ cueId = nil, reason = reason }))
		reason = nil
	end
	local cues: { ScoreCue } = {}
	local bound: { { number } } = if spans ~= nil then spans else {}
	local head = if #bound > 0 then bound[1][1] else lastBeat
	if head > firstBeat then
		table.insert(cues, cue(config, ScenePlan.LEAD_INDEX, ShowNames.SceneId.Baseline, { firstBeat, head }))
	end
	for index, span in bound do
		local pick = if picks ~= nil then picks[index] else nil
		local scene: SceneId = if pick ~= nil then pick.scene else ShowNames.SceneId.Baseline
		local from = span[1]
		if pick ~= nil and pick.ignitionBeats ~= nil then
			from += pick.ignitionBeats
			local ignition = { span[1], from }
			table.insert(cues, cue(config, ScenePlan.ignitionIndex(index), ShowNames.SceneId.Ignition, ignition))
		end
		table.insert(cues, cue(config, index, scene, { from, span[2] }))
		if pick ~= nil and pick.reason ~= nil then
			table.insert(notes, table.freeze({ cueId = KeyedRandom.fromInt(index), reason = pick.reason }))
		end
	end
	local policy = if config.planner ~= nil then config.planner else ScenePlan.REFERENCE_POLICY
	return table.freeze({
		trackKey = analysis.key,
		seed = config.seed,
		analysisRevision = analysis.revision,
		venueRevision = config.manifest.revision,
		presetRevision = policy.presetRevision,
		compilerVersion = ScenePlan.COMPILER_VERSION,
		cues = table.freeze(cues),
		fallback = reason,
		notes = table.freeze(notes),
	})
end

return table.freeze(ScenePlan)
