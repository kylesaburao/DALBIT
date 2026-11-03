--!strict
-- The show core's compile step (brief 41 items 5, 6 and 15): everything ShowCore.new does once per track, so ShowCore
-- holds only the frame. Compile time only: it allocates freely. Pure: no Roblox API, no Kit, no venue names.
--
--   ShowCompile.valid(config, zones) -> boolean
--       an integer seed, calmShare in (0, 1], a finite non-negative hardMax, BASELINE's scan, eventBeats (when given)
--       finite and strictly increasing, and every scene config.scenes lists other than BASELINE: a scene with a spec
--       in config.specs passes Scenes.valid (its pattern registered, the shared fields, the family's valid); ORBIT and
--       HAMMER without one pass Orbit.valid and Hammer.valid over config.orbit and config.hammer; any other scene
--       without a spec fails. BASELINE never reads a spec.
--   ShowCompile.compile(config, map, zones) -> Outcome<Compiled>
--       the Energy signal; the score (ScenePlan.compile: fixed per track, I05; a plan failure is an all-BASELINE
--       score with ShowScore.fallback set, A18); every fixture's constants; HAMMER's mirror groups (Hammer.groups,
--       its failure passed through) when HAMMER is listed without a spec; per listed spec scene its grouping
--       (Groupings.form) and its family prepared once (PatternFamily.prepare); and a CuePlan for every score cue and
--       for one whole-track forced cue per listed scene (ScenePlan.forcedCue). A spec cue holds its family's cue
--       compiled at full motion and at calmShare, its envelope (Envelopes.compile over config.eventBeats) and its lit
--       subset (Groupings.lit at spec.activeShare, keyed by the cue's variationKey). A cue is any span the score gives
--       (a phrase or part of one): nothing here assumes one cue per phrase.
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

-- everything an evaluator reads: the score's cue plans with their start beats, and each listed scene's forced cue
export type Compiled = {
	config: ShowConfig,
	map: BeatMap,
	energy: EnergyTrack,
	score: ShowScore,
	fixtures: { FixturePlan },
	cues: { CuePlan },
	starts: { number },
	forced: { [string]: CuePlan },
}

-- a listed spec scene, prepared once
type SpecScene = { spec: SceneSpec, grouped: Grouped, prepared: PreparedScene }

-- what the cue plans are built from
type Setup = {
	config: ShowConfig,
	zones: { [string]: Zone },
	map: BeatMap,
	groups: HammerGroups,
	rests: { RestPose },
	specs: { [string]: SpecScene },
}

local REASON = ShowNames.Reason
local SCENE = ShowNames.SceneId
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

-- whether the scene is listed and runs from its own parameters rather than a spec
local function listedPlain(config: ShowConfig, scene: SceneId): boolean
	return table.find(config.scenes, scene) ~= nil and specOf(config, scene) == nil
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
	for _, scene in config.scenes do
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
	groups: HammerGroups
): ({ FixturePlan }, { RestPose })
	local orbitZone = if listedPlain(config, SCENE.Orbit) then zones[config.orbit.zoneId] else nil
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

-- every listed spec scene's grouping and prepared family
local function specScenes(config: ShowConfig, zones: { [string]: Zone }, map: BeatMap, rests: { RestPose })
	local out: { [string]: SpecScene } = {}
	local fixtures = config.manifest.fixtures
	local aims: { boolean } = {}
	for i, f in fixtures do
		aims[i] = Groupings.aims(f)
	end
	for _, scene in config.scenes do
		local spec = specOf(config, scene)
		local family = if spec ~= nil then Scenes.family(spec.pattern) else nil
		if spec ~= nil and family ~= nil then
			local zone = zones[spec.zoneId]
			local grouped = Groupings.form(fixtures, spec.grouping, zone, spec.groups, spec.mirror)
			local prepared = family.prepare(table.freeze({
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
			}))
			out[scene] = table.freeze({ spec = spec, grouped = grouped, prepared = prepared })
		end
	end
	return out
end

local function specCue(setup: Setup, scene: SpecScene, cue: ScoreCue): SpecCue
	local fixtures = setup.config.manifest.fixtures
	return table.freeze({
		full = scene.prepared.compile(cue, FULL_MOTION),
		calm = scene.prepared.compile(cue, setup.config.calmShare),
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

local function cuePlans(setup: Setup, score: ShowScore): ({ CuePlan }, { number }, { [string]: CuePlan })
	local plans: { CuePlan }, starts: { number } = {}, {}
	for i, cue in score.cues do
		plans[i] = cuePlan(setup, cue)
		starts[i] = cue.startBeat
	end
	local forced: { [string]: CuePlan } = {}
	for _, scene in setup.config.scenes do
		forced[scene] = cuePlan(setup, ScenePlan.forcedCue(setup.config, scene, setup.map))
	end
	return table.freeze(plans), table.freeze(starts), table.freeze(forced)
end

function ShowCompile.compile(config: ShowConfig, map: BeatMap, zones: { [string]: Zone }): Outcome<Compiled>
	local energy = Energy.build(config.analysis, map)
	local score = ScenePlan.compile(config, map, energy)
	local groups: HammerGroups = { group = {}, slot = {}, partner = {} }
	if listedPlain(config, SCENE.Hammer) then
		local grouped = Hammer.groups(config.manifest.fixtures, config.hammer)
		if not grouped.ok then
			return fail(grouped.reason)
		end
		groups = grouped.value
	end
	local fixtures, rests = fixturePlans(config, zones, map, groups)
	local setup: Setup = {
		config = config,
		zones = zones,
		map = map,
		groups = groups,
		rests = rests,
		specs = specScenes(config, zones, map, rests),
	}
	local cues, starts, forced = cuePlans(setup, score)
	local compiled: Compiled = table.freeze({
		config = config,
		map = map,
		energy = energy,
		score = score,
		fixtures = fixtures,
		cues = cues,
		starts = starts,
		forced = forced,
	})
	return { ok = true, value = compiled }
end

return table.freeze(ShowCompile)
