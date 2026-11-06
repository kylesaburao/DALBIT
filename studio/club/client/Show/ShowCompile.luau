--!strict
-- The show core's compile step (brief 41 items 5, 6 and 15): everything ShowCore.new does once per track, so ShowCore
-- holds only the frame. Compile time only: it allocates freely. Pure: no Roblox API, no Kit, no venue names.
--
--   ShowCompile.zonesOf(config) -> { [string]: Zone }
--       the manifest's zones by id, the zones valid and compile take
--   ShowCompile.valid(config, zones) -> boolean
--       an integer seed, calmShare in (0, 1], a finite non-negative hardMax, BASELINE's scan, eventBeats (when given)
--       finite and strictly increasing, transitionBeats (when given) finite and non-negative, and every scene
--       config.scenes lists other than BASELINE: a scene with a spec in config.specs passes Scenes.valid (its pattern
--       registered, the shared fields, the family's valid); ORBIT and HAMMER without one pass Orbit.valid and
--       Hammer.valid over config.orbit and config.hammer; any other scene without a spec fails. BASELINE never reads a
--       spec.
--   ShowCompile.compile(config, map, zones) -> Outcome<Compiled>
--       the Energy signal; the score (ScenePlan.compile: fixed per track, I05; a plan failure is an all-BASELINE
--       score with ShowScore.fallback set, A18); then the score's cues, preparing only the scenes they play: every
--       fixture's constants (ORBIT's when the score plays ORBIT without a spec), HAMMER's mirror groups (Hammer.groups,
--       its failure passed through) when it plays HAMMER without a spec, each played spec scene's grouping
--       (Groupings.form) and its family prepared once (PatternFamily.prepare), and a CuePlan per cue. A spec cue holds
--       its family's cue compiled at full motion and at calmShare, its envelope (Envelopes.compile over
--       config.eventBeats) and its lit subset (Groupings.lit at spec.activeShare, keyed by the cue's variationKey). A
--       cue is any span the score gives (a phrase or part of one): nothing here assumes one cue per phrase. A scene
--       config.scenes lists but the score never plays costs nothing here and can't fail compile.
--   ShowCompile.forced(compiled, scene) -> Outcome<Compiled>
--       scene's whole-track forced cue (ScenePlan.forcedCue) compiled the same way, preparing that scene alone, over
--       compiled's beat map, energy and score: InvalidInput for a scene config.scenes doesn't list, and a preparation
--       failure (Hammer.groups') passed through. ShowCore calls it the first time evaluateForced asks for a scene.
-- Requires ShowTypes, ShowNames, SceneTypes, BeatMap, Energy, ScenePlan, BaselineScan, Orbit, Hammer, Patterns,
-- Envelopes, Groupings, Scenes and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.ShowCompile. Mirror of
-- studio/club/client/Show/ShowCompile.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local BeatMap = require("./BeatMap")
local Energy = require("./Energy")
local ScenePlan = require("./ScenePlan")
local BaselineScan = require("./BaselineScan")
local Orbit = require("./Orbit")
local Hammer = require("./Hammer")
local Patterns = require("./Patterns")
local Envelopes = require("./Envelopes")
local Groupings = require("./Groupings")
local Scenes = require("./Scenes")
local Vec = require("./Vec")
local PreparedSceneData = require("../PreparedSceneData")

type ShowConfig = ShowTypes.ShowConfig
type ShowScore = ShowTypes.ShowScore
type ScoreCue = ShowTypes.ScoreCue
type SceneId = ShowTypes.SceneId
type SceneSpec = ShowTypes.SceneSpec
type Fixture = ShowTypes.Fixture
type RestPose = ShowTypes.RestPose
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type Outcome<T> = ShowTypes.Outcome<T>
type BeatMap = BeatMap.BeatMap
type EnergyTrack = Energy.EnergyTrack
type ScanFixture = BaselineScan.ScanFixture
type OrbitFixture = Orbit.OrbitFixture
type HammerGroups = Hammer.HammerGroups
type HammerPlan = Hammer.HammerPlan
type PairGroup = Patterns.PairGroup
type EnvelopeCue = Envelopes.EnvelopeCue
type GroupSlot = SceneTypes.GroupSlot
type Grouped = SceneTypes.Grouped
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type SceneContext = SceneTypes.SceneContext
type SceneData = SceneTypes.PreparedFamilyScene
type CueData = SceneTypes.PreparedFamilyCue

-- one fixture's compiled constants; scan and orbit are nil without Aim (orbit also when ORBIT isn't listed or has a
-- spec)
export type FixturePlan = {
	fixture: Fixture,
	aims: boolean,
	scan: ScanFixture?,
	orbit: OrbitFixture?,
	group: PairGroup,
}

-- one spec cue: its family's cue at full motion and at the calm share, its envelope, the grouping's slots, which
-- fixtures are lit, and the grouping's Downgraded reason
export type SpecCue = {
	fullData: CueData,
	calmData: CueData,
	full: CompiledCue,
	calm: CompiledCue,
	envelope: EnvelopeCue,
	slots: { GroupSlot },
	lit: { boolean },
	reason: Reason?,
}

-- one cue's compiled data: its orbit direction, HAMMER's plans at full motion and at the calm share, and a spec
-- scene's SpecCue
export type CuePlan = { cue: ScoreCue, direction: number, full: HammerPlan?, calm: HammerPlan?, spec: SpecCue? }

-- everything an evaluator reads: the cue plans in order with their start beats (the score's, or one forced cue)
export type Compiled = {
	-- Optional compact numerical input is retained for lazy forced scenes; nil is the unbaked oracle.
	sceneData: PreparedSceneData.SceneNumerics?,
	config: ShowConfig,
	zones: { [string]: Zone },
	map: BeatMap,
	energy: EnergyTrack,
	score: ShowScore,
	fixtures: { FixturePlan },
	cues: { CuePlan },
	starts: { number },
	scenes: { [string]: PreparedSpecScene },
}

-- a spec scene the cues play, prepared once
export type PreparedSpecScene = { context: SceneContext, data: SceneData }
type SpecScene = { spec: SceneSpec, grouped: Grouped, prepared: PreparedScene, saved: PreparedSpecScene }
type ScenePreparation = { [string]: SpecScene }
export type Prepared = { compiled: Compiled, forced: { [SceneId]: Compiled } }
export type PreparedSpecCue = {
	full: CueData,
	calm: CueData,
	envelope: EnvelopeCue,
	slots: { GroupSlot },
	lit: { boolean },
	reason: Reason?,
}
export type PreparedCuePlan = {
	cue: ScoreCue,
	direction: number,
	full: HammerPlan?,
	calm: HammerPlan?,
	spec: PreparedSpecCue?,
}
export type PreparedCompiled = {
	map: BeatMap,
	energy: EnergyTrack,
	score: ShowScore,
	fixtures: { FixturePlan },
	cues: { PreparedCuePlan },
	starts: { number },
	scenes: { [string]: PreparedSpecScene },
}

-- what the cue plans are built from
type Setup = {
	config: ShowConfig,
	zones: { [string]: Zone },
	map: BeatMap,
	groups: HammerGroups,
	rests: { RestPose },
	specs: { [string]: SpecScene },
}

local SCENE = ShowNames.SceneId
local REASON = ShowNames.Reason
-- full motion, the calm share's upper bound: comfort never speeds up
local FULL_MOTION = 1
-- the neutral optical direction (ShowTypes: pan 0, tilt 0 is the mount's -Z), the rest of a fixture without limits
local NEUTRAL: RestPose = table.freeze({ pan = 0, tilt = 0 })

local ShowCompile = {}

local function fail<T>(reason: Reason): Outcome<T>
	return { ok = false, reason = reason }
end

-- the pose a stateless aim stays nearest: the fixture's rest, else the middle of its limits
local function restOf(f: Fixture): RestPose
	local rest, limits = f.rest, f.limits
	if rest ~= nil then
		return rest
	end
	if limits == nil then
		return NEUTRAL
	end
	return { pan = (limits.panMin + limits.panMax) / 2, tilt = (limits.tiltMin + limits.tiltMax) / 2 }
end

-- the scene's spec, nil for BASELINE and a scene without one
local function specOf(config: ShowConfig, scene: SceneId): SceneSpec?
	local specs = config.specs
	if specs == nil or scene == SCENE.Baseline then
		return nil
	end
	return specs[scene]
end

-- whether the cues play the scene from its own parameters rather than a spec
local function playsPlain(config: ShowConfig, scenes: { SceneId }, scene: SceneId): boolean
	return table.find(scenes, scene) ~= nil and specOf(config, scene) == nil
end

local function increasing(beats: { number }?): boolean
	if beats == nil then
		return true
	end
	for i, beat in beats do
		if not Vec.finite(beat) or (i > 1 and beat <= beats[i - 1]) then
			return false
		end
	end
	return true
end

local function sceneValid(config: ShowConfig, zones: { [string]: Zone }, scene: SceneId): boolean
	if scene == SCENE.Baseline then
		return true
	end
	local spec = specOf(config, scene)
	if spec ~= nil then
		return Scenes.valid(spec, zones)
	elseif scene == SCENE.Orbit then
		return Orbit.valid(config.orbit, zones)
	elseif scene == SCENE.Hammer then
		return Hammer.valid(config.hammer, zones)
	end
	return false
end

function ShowCompile.zonesOf(config: ShowConfig): { [string]: Zone }
	local zones: { [string]: Zone } = {}
	for _, zone in config.manifest.zones do
		zones[zone.id] = zone
	end
	return zones
end

function ShowCompile.valid(config: ShowConfig, zones: { [string]: Zone }): boolean
	local seed, calm, hardMax = config.seed, config.calmShare, config.hardMax
	if not (Vec.finite(seed) and seed == math.floor(seed)) then
		return false
	end
	if not (calm > 0 and calm <= FULL_MOTION) or not (Vec.finite(hardMax) and hardMax >= 0) then
		return false
	end
	if not BaselineScan.valid(config.baselineScan, zones) or not increasing(config.eventBeats) then
		return false
	end
	local transitionBeats = config.transitionBeats
	if transitionBeats ~= nil and not (Vec.finite(transitionBeats) and transitionBeats >= 0) then
		return false
	end
	for _, scene: SceneId in config.scenes do
		if not sceneValid(config, zones, scene) then
			return false
		end
	end
	return true
end

local function shortestBeat(map: BeatMap): number
	local shortest = math.huge
	for i = 2, #map.times do
		shortest = math.min(shortest, map.times[i] - map.times[i - 1])
	end
	return shortest
end

local function fixturePlans(
	config: ShowConfig,
	zones: { [string]: Zone },
	map: BeatMap,
	groups: HammerGroups,
	scenes: { SceneId }
): ({ FixturePlan }, { RestPose })
	local orbitZone = if playsPlain(config, scenes, SCENE.Orbit) then zones[config.orbit.zoneId] else nil
	local beat = shortestBeat(map)
	local plans: { FixturePlan }, rests: { RestPose } = {}, {}
	for i, f in config.manifest.fixtures do
		local rest = restOf(f)
		local aiming = Groupings.aims(f)
		local group: PairGroup? = groups.group[f.id]
		rests[i] = rest
		plans[i] = table.freeze({
			fixture = f,
			aims = aiming,
			scan = if aiming then BaselineScan.prepare(f, rest, config.baselineScan, zones) else nil,
			orbit = if aiming and orbitZone ~= nil then Orbit.prepare(f, rest, config.orbit, orbitZone, beat) else nil,
			group = if group ~= nil then group else Patterns.PairGroup.A,
		})
	end
	return table.freeze(plans), rests
end

-- every played spec scene's grouping and prepared family
local function specScenes(
	config: ShowConfig,
	zones: { [string]: Zone },
	map: BeatMap,
	rests: { RestPose },
	scenes: { SceneId },
	cache: ScenePreparation?,
	sceneData: PreparedSceneData.SceneNumerics?
)
	local out: { [string]: SpecScene } = {}
	local fixtures = config.manifest.fixtures
	local aims: { boolean } = {}
	for i, f in fixtures do
		aims[i] = Groupings.aims(f)
	end
	for _, scene: SceneId in scenes do
		local cached = if cache ~= nil then cache[scene] else nil
		if cached ~= nil then
			out[scene] = cached
			continue
		end
		local spec = specOf(config, scene)
		local family = if spec ~= nil then Scenes.family(spec.pattern) else nil
		if spec ~= nil and family ~= nil then
			local zone = zones[spec.zoneId]
			local grouped = Groupings.form(fixtures, spec.grouping, zone, spec.groups, spec.mirror)
			local context: SceneContext = table.freeze({
				sceneId = scene,
				spec = spec,
				fixtures = fixtures,
				rests = rests,
				aims = aims,
				zones = zones,
				zone = zone,
				map = map,
				shortestBeat = shortestBeat(map),
				grouped = grouped,
			})
			local data
			if sceneData ~= nil then
				data = sceneData[scene]
				assert(data ~= nil, "ShowCompile: published scene numerics are missing for " .. scene)
			else
				data = family.prepareData(context)
			end
			local prepared = family.bind(context, data)
			out[scene] = table.freeze({
				spec = spec,
				grouped = grouped,
				prepared = prepared,
				saved = { context = context, data = data },
			})
			if cache ~= nil then
				cache[scene] = out[scene]
			end
		end
	end
	return out
end

local function specCue(setup: Setup, scene: SpecScene, cue: ScoreCue): SpecCue
	local fixtures = setup.config.manifest.fixtures
	local full = scene.prepared.prepareCue(cue, FULL_MOTION)
	local calm = scene.prepared.prepareCue(cue, setup.config.calmShare)
	return table.freeze({
		fullData = full,
		calmData = calm,
		full = scene.prepared.bindCue(cue, full),
		calm = scene.prepared.bindCue(cue, calm),
		envelope = Envelopes.compile(scene.spec, cue, setup.config.eventBeats),
		slots = scene.grouped.slots,
		lit = table.freeze(Groupings.lit(fixtures, scene.grouped, scene.spec.activeShare, cue.variationKey)),
		reason = scene.grouped.reason,
	})
end

local function cuePlan(setup: Setup, cue: ScoreCue): CuePlan
	local config = setup.config
	local full: HammerPlan?, calm: HammerPlan? = nil, nil
	local scene = setup.specs[cue.sceneId]
	if scene == nil and cue.sceneId == SCENE.Hammer then
		local zone, fixtures = setup.zones[config.hammer.zoneId], config.manifest.fixtures
		full = Hammer.compile(fixtures, setup.rests, setup.groups, config.hammer, zone, setup.map, cue, FULL_MOTION)
		calm =
			Hammer.compile(fixtures, setup.rests, setup.groups, config.hammer, zone, setup.map, cue, config.calmShare)
	end
	return table.freeze({
		cue = cue,
		direction = Orbit.direction(cue.variationKey),
		full = full,
		calm = calm,
		spec = if scene ~= nil then specCue(setup, scene, cue) else nil,
	})
end

local function cuePlans(setup: Setup, cues: { ScoreCue }): ({ CuePlan }, { number })
	local plans: { CuePlan }, starts: { number } = {}, {}
	for i, cue in cues do
		plans[i] = cuePlan(setup, cue)
		starts[i] = cue.startBeat
	end
	return table.freeze(plans), table.freeze(starts)
end

-- the distinct scenes the cues play
local function scenesOf(cues: { ScoreCue }): { SceneId }
	local out: { SceneId } = {}
	for _, cue in cues do
		if table.find(out, cue.sceneId) == nil then
			table.insert(out, cue.sceneId)
		end
	end
	return out
end

-- the plans for cues, preparing only the scenes they play
local function build(
	config: ShowConfig,
	zones: { [string]: Zone },
	map: BeatMap,
	energy: EnergyTrack,
	score: ShowScore,
	cues: { ScoreCue },
	cache: ScenePreparation?,
	sceneData: PreparedSceneData.SceneNumerics?
): Outcome<Compiled>
	local scenes = scenesOf(cues)
	local groups: HammerGroups = { group = {}, slot = {}, partner = {} }
	if playsPlain(config, scenes, SCENE.Hammer) then
		local grouped = Hammer.groups(config.manifest.fixtures, config.hammer)
		if not grouped.ok then
			return fail(grouped.reason)
		end
		groups = grouped.value
	end
	local fixtures, rests = fixturePlans(config, zones, map, groups, scenes)
	local setup: Setup = {
		config = config,
		zones = zones,
		map = map,
		groups = groups,
		rests = rests,
		specs = specScenes(config, zones, map, rests, scenes, cache, sceneData),
	}
	local plans, starts = cuePlans(setup, cues)
	local saved: { [string]: PreparedSpecScene } = {}
	for id, scene in setup.specs do
		saved[id] = scene.saved
	end
	local compiled: Compiled = table.freeze({
		config = config,
		sceneData = sceneData,
		zones = zones,
		map = map,
		energy = energy,
		score = score,
		fixtures = fixtures,
		cues = plans,
		starts = starts,
		scenes = saved,
	})
	return { ok = true, value = compiled }
end

local function compile(
	config: ShowConfig,
	map: BeatMap,
	zones: { [string]: Zone },
	cache: ScenePreparation?,
	sceneData: PreparedSceneData.SceneNumerics?
): Outcome<Compiled>
	local energy = Energy.build(config.analysis, map)
	local score = ScenePlan.compile(config, map, energy)
	return build(config, zones, map, energy, score, score.cues, cache, sceneData)
end

local function forced(compiled: Compiled, scene: SceneId, cache: ScenePreparation?): Outcome<Compiled>
	local config = compiled.config
	if table.find(config.scenes, scene) == nil then
		return fail(REASON.InvalidInput)
	end
	local cue = ScenePlan.forcedCue(config, scene, compiled.map)
	return build(
		config,
		compiled.zones,
		compiled.map,
		compiled.energy,
		compiled.score,
		{ cue },
		cache,
		compiled.sceneData
	)
end

function ShowCompile.compile(
	config: ShowConfig,
	map: BeatMap,
	zones: { [string]: Zone },
	sceneData: PreparedSceneData.SceneNumerics?
): Outcome<Compiled>
	return compile(config, map, zones, nil, sceneData)
end

function ShowCompile.forced(compiled: Compiled, scene: SceneId): Outcome<Compiled>
	return forced(compiled, scene, nil)
end

-- One offline export shares each scene's geometry preparation across its ordinary and forced cues.
-- The cache belongs to this exact config/map/zone call and never escapes into playback or another track.
function ShowCompile.prepare(config: ShowConfig, map: BeatMap, zones: { [string]: Zone }): Outcome<Prepared>
	local cache: ScenePreparation = {}
	local made = compile(config, map, zones, cache, nil)
	if not made.ok then
		return fail(made.reason)
	end
	local all: { [SceneId]: Compiled } = {}
	for _, scene: SceneId in config.scenes do
		local result = forced(made.value, scene, cache)
		if not result.ok then
			return fail(result.reason)
		end
		all[scene] = result.value
	end
	return { ok = true, value = { compiled = made.value, forced = all } }
end

-- Export only values; evaluators and their closures are rebound from the stored family payloads.
function ShowCompile.export(c: Compiled): PreparedCompiled
	local cues: { PreparedCuePlan } = {}
	for i, plan in c.cues do
		local spec = plan.spec
		cues[i] = {
			cue = plan.cue,
			direction = plan.direction,
			full = plan.full,
			calm = plan.calm,
			spec = if spec ~= nil
				then {
					full = spec.fullData,
					calm = spec.calmData,
					envelope = spec.envelope,
					slots = spec.slots,
					lit = spec.lit,
					reason = spec.reason,
				}
				else nil,
		}
	end
	return {
		map = c.map,
		energy = c.energy,
		score = c.score,
		fixtures = c.fixtures,
		cues = cues,
		starts = c.starts,
		scenes = c.scenes,
	}
end

function ShowCompile.hydrate(config: ShowConfig, data: PreparedCompiled): Compiled
	local scenes: { [string]: PreparedScene } = {}
	for id, saved in data.scenes do
		local family = Scenes.family(saved.context.spec.pattern)
		assert(family ~= nil, "ShowCompile: prepared scene family is missing")
		scenes[id] = family.bind(saved.context, saved.data)
	end
	local cues: { CuePlan } = {}
	for i, plan in data.cues do
		local spec = plan.spec
		local bound: SpecCue? = nil
		if spec ~= nil then
			local scene = scenes[plan.cue.sceneId]
			assert(scene ~= nil, "ShowCompile: prepared cue scene is missing")
			bound = {
				fullData = spec.full,
				calmData = spec.calm,
				full = scene.bindCue(plan.cue, spec.full),
				calm = scene.bindCue(plan.cue, spec.calm),
				envelope = spec.envelope,
				slots = spec.slots,
				lit = spec.lit,
				reason = spec.reason,
			}
		end
		cues[i] = { cue = plan.cue, direction = plan.direction, full = plan.full, calm = plan.calm, spec = bound }
	end
	return {
		config = config,
		zones = ShowCompile.zonesOf(config),
		map = data.map,
		energy = data.energy,
		score = data.score,
		fixtures = data.fixtures,
		cues = cues,
		starts = data.starts,
		scenes = data.scenes,
	}
end

return table.freeze(ShowCompile)
