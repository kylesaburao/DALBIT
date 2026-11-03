--!strict
-- The show core's scene rule (brief 41 answers 12 and 17): which scene each phrase of a track plays, by its section
-- and the track's set, fixed per track (I05). ScenePlan.compile calls it once per track, when config.scenes lists two
-- or more scenes, and turns the picks into the score's cues.
--
-- A phrase is one of the spans ScenePlan passes in (ScenePlan.phraseSpans, in order); the last span is the track's last
-- phrase. Its section is the first listed section with startBeat <= the span's start < endBeat (none: no section). A
-- drop phrase's section has the label Drop, and a drop run is a maximal run of consecutive drop phrases. The breaks are
-- TrackCues' (TrackCues.sectionStarts, so the heads' breaks are the lights'): a Break starts at the first section
-- that isn't a drop after a run of drop sections and, as the rig reads a cue map (a break ends the drop look until
-- the next drop), holds until the next section that starts a Drop. A phrase is a break phrase when its start falls in
-- that hold. Builds are TrackCues' Build, the same as the label Build: a section that starts both a Break and a Build
-- is a build, as CONVERGENCE leads into the drop. A Breakdown outside a hold is no break.
--
-- Each phrase's candidate set, the first that applies:
--   - the last phrase: FINALE;
--   - the peak phrase: SUPERNOVA. The peak is the phrase, other than the last, with the highest energy (the Energy
--     mean over the phrase, the planner's own feature), among the drop phrases when any is a drop, else among all;
--     the earlier wins a tie. A track of one phrase has no peak;
--   - the phrase after the peak, unless it is the last and only when SUPERNOVA plays: AFTERGLOW;
--   - by section: a drop phrase DROPS[set], a Build BUILDS, a break phrase BREAKS, any other or none OTHERS.
-- A forced set (FINALE, SUPERNOVA, AFTERGLOW) whose scene the config can't play gives way to the phrase's label set,
-- with reason Downgraded on the phrase.
-- A scene is playable when config.scenes lists it and config.fits holds its fit; the rest are dropped from each set.
--
-- Choosing inside the sets: this module's own dynamic program over the phrases, restricted per phrase to its set (not
-- ScenePlan.planScenes, which takes one scene list for every phrase); it scores as planScenes does and breaks ties the
-- same way. A path's value is first its downgrades (fewer wins), then the sum of each pick's score (the injected
-- Scorer, ScenePlan.sceneScore of the scene's fit at the phrase's energy; higher wins), then the lexicographically
-- smaller path of scene ids. No scene follows itself; the rare budget and the repetition penalty don't apply (the rule
-- places the rare scenes). Each phrase may also take BASELINE as a downgrade (reason Downgraded on it) when its set
-- lacks it, playable or not, scoring NO_FIT_SCORE without a fit. BASELINE following BASELINE is allowed only as a
-- downgrade. So an empty set, or a set that can only repeat its neighbour (two build phrases running), plays a
-- downgrade, and the plan is never infeasible.
-- The drop energies: before the fit, the energies of the phrases whose set is DROPS[set] (the drop phrases left to
-- choose, not the forced ones) are mapped linearly onto the energy range of that set's playable scenes' fits: the
-- track's hardest of them to the range's top and its softest to its bottom, so the hardest drops take the set's top
-- scene (HAMMER, BLOOM) and the softer the others. One such phrase, or all at one energy, maps to the range's middle;
-- with no playable drop scene the energies stay. The peak and every other phrase read the phrase's own energy. A drop
-- phrase picks by energy alone (answer 12: "by energy"): each candidate is scored at its own fit's fluidity, so the
-- fluidity term is 0 and the planner's default fluidity can't hold the top scene off its hardest drops.
-- `previous` is the scene before the first phrase (BASELINE when ScenePlan leads with a BASELINE cue), which the first
-- pick doesn't repeat.
--
-- IGNITION: on the first phrase of each drop run, other than the last phrase, IGNITION plays the phrase's first
-- config.specs[IGNITION].durationBeats beats and the phrase's pick the rest (Pick.ignitionBeats). Without IGNITION in
-- config.scenes or its spec, or on a phrase no longer than those beats, the pick plays the whole phrase with reason
-- Downgraded.
-- config.set nil reads DEFAULT_SET, the club set, with RulePlan.reason Unknown.
--
-- API:
--   SceneRules.BREAKS, SceneRules.BUILDS, SceneRules.DROPS[SetKind], SceneRules.OTHERS: { SceneId }   the label sets
--   SceneRules.DEFAULT_SET: SetKind                                    the set a config without one plays
--   SceneRules.NO_FIT_SCORE: number                                    a downgraded BASELINE's score without a fit
--   SceneRules.labelSets(analysis, spans, map, set) -> ({ { SceneId } }, { boolean })
--       each span's set by its section, above (before the forced sets), and whether it is a drop phrase
--   SceneRules.plan(config, spans, energies, previous, scorer, map) -> RulePlan
--       spans the phrases' [start, end) in beats (at least one), energies each one's energy, map the track's beat map;
--       picks[k] is span k's
-- Compile time only: it allocates freely. Pure: no Roblox API, no Kit, no state; requires ShowTypes, ShowNames,
-- BeatMap and TrackCues.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.SceneRules. Mirror of studio/club/client/Show/SceneRules.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local BeatMap = require("./BeatMap")
local TrackCues = require("./TrackCues")

type ShowConfig = ShowTypes.ShowConfig
type SceneId = ShowTypes.SceneId
type SetKind = ShowTypes.SetKind
type SectionLabel = ShowTypes.SectionLabel
type Section = ShowTypes.Section
type Reason = ShowTypes.Reason
type TrackAnalysis = ShowTypes.TrackAnalysis
type BeatMap = BeatMap.BeatMap

-- a scene's score at a phrase's energy and fluidity (nil: the planner's default; ScenePlan passes sceneScore over
-- config.fits)
export type Scorer = (scene: SceneId, energy: number, fluidity: number?) -> number
-- one phrase's pick: the scene it plays, IGNITION's beats at its start (nil: none), and the reason when the pick is
-- not the rule's own (Downgraded)
export type Pick = { scene: SceneId, ignitionBeats: number?, reason: Reason? }
-- the picks per span, and the reason the whole plan reads a default (config.set nil: Unknown)
export type RulePlan = { picks: { Pick }, reason: Reason? }

-- one choice of a phrase: its scene, whether it is a downgrade, and its score
type Option = { scene: SceneId, downgraded: boolean, score: number }
-- a dynamic-program state: the previous scene, the path's downgrades and score, its scenes and which were downgrades
type State = { previous: SceneId?, downgrades: number, score: number, path: { SceneId }, flags: { boolean } }

local SCENE = ShowNames.SceneId
local LABEL = ShowNames.SectionLabel
local SET = ShowNames.SetKind
local REASON = ShowNames.Reason
local KIND = ShowNames.CueKind

local SceneRules = {}

local BREAKS: { SceneId } = table.freeze({ SCENE.Rest, SCENE.Nocturne, SCENE.Void })
local BUILDS: { SceneId } = table.freeze({ SCENE.Convergence })
local HARD_DROPS: { SceneId } = table.freeze({ SCENE.Hammer, SCENE.Machine, SCENE.Fracture })
local CLUB_DROPS: { SceneId } = table.freeze({ SCENE.Orbit, SCENE.Tidal, SCENE.Bloom, SCENE.Counterpoint })
local DROPS: { [SetKind]: { SceneId } } = table.freeze({ [SET.Hard] = HARD_DROPS, [SET.Club] = CLUB_DROPS })
local OTHERS: { SceneId } = table.freeze({ SCENE.Baseline, SCENE.Hypnosis })
local DEFAULT_SET: SetKind = SET.Club

SceneRules.BREAKS = BREAKS
SceneRules.BUILDS = BUILDS
SceneRules.DROPS = DROPS
SceneRules.OTHERS = OTHERS
SceneRules.DEFAULT_SET = DEFAULT_SET
-- sceneScore's best value: a fitless BASELINE downgrade costs nothing beyond its downgrade
SceneRules.NO_FIT_SCORE = 0
-- where in the fit range a lone drop energy (or a track of equal ones) maps: the middle
local MIDDLE = 0.5

-- the first listed section covering a beat
local function sectionAt(sections: { Section }, beat: number): Section?
	for _, s in sections do
		if s.startBeat <= beat and beat < s.endBeat then
			return s
		end
	end
	return nil
end

local function playable(config: ShowConfig, scene: SceneId): boolean
	return table.find(config.scenes, scene) ~= nil and config.fits[scene] ~= nil
end

-- whether a beat falls in a break's hold: after a section starting a Break, before the next starting a Drop
local function inBreak(starts: { TrackCues.SectionStart }, beat: number): boolean
	local holding = false
	for _, start in starts do
		if start.section.startBeat > beat then
			break
		end
		for _, kind in start.kinds do
			if kind == KIND.Break then
				holding = true
			elseif kind == KIND.Drop then
				holding = false
			end
		end
	end
	return holding
end

function SceneRules.labelSets(
	analysis: TrackAnalysis,
	spans: { { number } },
	map: BeatMap,
	set: SetKind
): ({ { SceneId } }, { boolean })
	local starts = TrackCues.sectionStarts(analysis.sections, map)
	local sets: { { SceneId } }, isDrop: { boolean } = {}, {}
	for k, span in spans do
		local section = sectionAt(analysis.sections, span[1])
		local label: SectionLabel? = if section ~= nil then section.label else nil
		isDrop[k] = label == LABEL.Drop
		if label == LABEL.Drop then
			sets[k] = DROPS[set]
		elseif label == LABEL.Build then
			sets[k] = BUILDS
		elseif inBreak(starts, span[1]) then
			sets[k] = BREAKS
		else
			sets[k] = OTHERS
		end
	end
	return sets, isDrop
end

-- the peak span: the highest energy, the earlier on a tie, among the drops other than the last when any, else all
-- but the last; nil for one span
local function peakOf(isDrop: { boolean }, energies: { number }): number?
	local last = #energies
	local anyDrop = false
	for k = 1, last - 1 do
		anyDrop = anyDrop or isDrop[k]
	end
	local best: number? = nil
	for k = 1, last - 1 do
		if (isDrop[k] or not anyDrop) and (best == nil or energies[k] > energies[best]) then
			best = k
		end
	end
	return best
end

-- each span's candidate set and whether a forced scene gave way to the label set
local function candidateSets(
	config: ShowConfig,
	labelled: { { SceneId } },
	isDrop: { boolean },
	energies: { number }
): ({ { SceneId } }, { boolean })
	local last = #energies
	local peak = peakOf(isDrop, energies)
	local supernova = peak ~= nil and playable(config, SCENE.Supernova)
	local sets: { { SceneId } }, gaveWay: { boolean } = {}, {}
	for k = 1, last do
		local forced: SceneId? = nil
		if k == last then
			forced = SCENE.Finale
		elseif k == peak then
			forced = SCENE.Supernova
		elseif supernova and peak ~= nil and k == peak + 1 then
			forced = SCENE.Afterglow
		end
		local own = labelled[k]
		if forced ~= nil and playable(config, forced) then
			sets[k], gaveWay[k] = { forced }, false
		else
			sets[k], gaveWay[k] = own, forced ~= nil
		end
	end
	return sets, gaveWay
end

-- a phrase's options: its set's playable scenes, then BASELINE as a downgrade when the set lacks it
local function optionsOf(
	config: ShowConfig,
	set: { SceneId },
	energy: number,
	scorer: Scorer,
	dropSet: SetKind
): { Option }
	-- a drop phrase picks by energy alone: each scene scored at its own fluidity
	local byEnergy = set == DROPS[dropSet]
	local out: { Option } = {}
	local function add(scene: SceneId, downgraded: boolean)
		for _, o in out do
			if o.scene == scene then
				return
			end
		end
		local fit = config.fits[scene]
		local score = SceneRules.NO_FIT_SCORE
		if fit ~= nil then
			score = scorer(scene, energy, if byEnergy then fit.fluidity else nil)
		end
		table.insert(out, { scene = scene, downgraded = downgraded, score = score })
	end
	for _, scene: SceneId in set do
		if playable(config, scene) then
			add(scene, false)
		end
	end
	add(SCENE.Baseline, true)
	return out
end

local function pathLess(a: { SceneId }, b: { SceneId }): boolean
	for i = 1, math.min(#a, #b) do
		if a[i] ~= b[i] then
			return a[i] < b[i]
		end
	end
	return #a < #b
end

local function better(a: State, b: State): boolean
	if a.downgrades ~= b.downgrades then
		return a.downgrades < b.downgrades
	end
	if a.score ~= b.score then
		return a.score > b.score
	end
	return pathLess(a.path, b.path)
end

-- one phrase's step: every state followed by every option, keeping the best per next scene
local function step(states: { State }, options: { Option }): { State }
	local nextStates: { [SceneId]: State } = {}
	for _, state in states do
		for _, o in options do
			local repeated = state.previous == o.scene
			if not repeated or o.scene == SCENE.Baseline then
				local downgraded = o.downgraded or repeated
				local path, flags = table.clone(state.path), table.clone(state.flags)
				table.insert(path, o.scene)
				table.insert(flags, downgraded)
				local candidate: State = {
					previous = o.scene,
					downgrades = state.downgrades + (if downgraded then 1 else 0),
					score = state.score + o.score,
					path = path,
					flags = flags,
				}
				local incumbent = nextStates[o.scene]
				if incumbent == nil or better(candidate, incumbent) then
					nextStates[o.scene] = candidate
				end
			end
		end
	end
	local out: { State } = {}
	for _, state in nextStates do
		table.insert(out, state)
	end
	table.sort(out, better)
	return out
end

-- the energies the fit reads: the drop phrases left to choose mapped onto the drop set's fit range (header)
local function fitEnergies(config: ShowConfig, sets: { { SceneId } }, energies: { number }, set: SetKind): { number }
	local drops = DROPS[set]
	local lo, hi = math.huge, -math.huge
	for _, scene: SceneId in drops do
		local fit = config.fits[scene]
		if fit ~= nil and playable(config, scene) then
			lo, hi = math.min(lo, fit.energy), math.max(hi, fit.energy)
		end
	end
	local soft, hard = math.huge, -math.huge
	for k, e in energies do
		if sets[k] == drops then
			soft, hard = math.min(soft, e), math.max(hard, e)
		end
	end
	local out = table.clone(energies)
	if lo > hi or soft > hard then
		return out
	end
	for k, e in energies do
		if sets[k] == drops then
			local share = if hard > soft then (e - soft) / (hard - soft) else MIDDLE
			out[k] = lo + share * (hi - lo)
		end
	end
	return out
end

-- IGNITION's beats when it can play, else nil
local function ignitionBeats(config: ShowConfig): number?
	local specs = config.specs
	if table.find(config.scenes, SCENE.Ignition) == nil or specs == nil then
		return nil
	end
	local spec = specs[SCENE.Ignition]
	return if spec ~= nil then spec.durationBeats else nil
end

function SceneRules.plan(
	config: ShowConfig,
	spans: { { number } },
	energies: { number },
	previous: SceneId?,
	scorer: Scorer,
	map: BeatMap
): RulePlan
	local given: SetKind? = config.set
	local set: SetKind = if given ~= nil then given else DEFAULT_SET
	local labelled, isDrop = SceneRules.labelSets(config.analysis, spans, map, set)
	local sets, gaveWay = candidateSets(config, labelled, isDrop, energies)
	local fitted = fitEnergies(config, sets, energies, set)
	local states: { State } = { { previous = previous, downgrades = 0, score = 0, path = {}, flags = {} } }
	for k in spans do
		states = step(states, optionsOf(config, sets[k], fitted[k], scorer, set))
	end
	local best = states[1]
	local beats = ignitionBeats(config)
	local picks: { Pick } = {}
	for k, span in spans do
		local downgraded = best.flags[k] or gaveWay[k]
		local ignition: number? = nil
		if isDrop[k] and (k == 1 or not isDrop[k - 1]) and k < #spans then
			if beats ~= nil and span[2] - span[1] > beats then
				ignition = beats
			else
				downgraded = true
			end
		end
		picks[k] =
			{ scene = best.path[k], ignitionBeats = ignition, reason = if downgraded then REASON.Downgraded else nil }
	end
	return { picks = picks, reason = if config.set == nil then REASON.Unknown else nil }
end

return table.freeze(SceneRules)
