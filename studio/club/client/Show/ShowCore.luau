--!strict
-- The show core's entry point (brief 41 items 5 and 6): ShowCore.new compiles one track's show from the ShowConfig an
-- adapter fills, and the Show it returns fills one FixtureIntent per manifest fixture each frame. Pure: no Roblox
-- API, no Kit, no venue names.
--
--   ShowCore.new(config: ShowConfig) -> Outcome<Show>
--       validates the manifest (Manifest.validate; its schemaVersion must be ShowNames.SchemaVersion) and the config
--       (an integer seed, calmShare in (0, 1], a finite non-negative hardMax, BASELINE's scan, and the parameters of
--       every other scene config.scenes lists), each failure InvalidInput (or the manifest check's own reason); builds
--       the BeatMap from the analysis (its failure passes through), the Energy signal, the score (ScenePlan.compile:
--       fixed per track, I05; a plan failure is an all-BASELINE score with ShowScore.fallback set, A18), HAMMER's
--       mirror groups and plans and every fixture's constants, all once.
--   show.score: ShowScore
--   show.evaluate(songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }) -> number
--       fills out[i] for manifest.fixtures[i] and returns the fixture count. It reuses out's records, creating one only
--       where out[i] is nil, and never touches entries past the count. Every channel of an intent is written here and
--       nowhere else (I03). Per frame:
--         - beat = BeatMap.beatAt(songTime); a non-finite song time writes every intent dark, valid false, reason
--           InvalidInput;
--         - the cue: the last cue starting at or before the beat (binary search) when the beat is before its end,
--           else BASELINE;
--         - BASELINE: intensity and colour from config.baselineSource, aim from BaselineScan; ORBIT and HAMMER: their
--           scene's light (colour nil: the venue's own) and aim;
--         - comfort: Comfort.motionScale lowers motion (BASELINE's speed and spread, ORBIT's circle, HAMMER's plan),
--           and HAMMER's pulses take Hammer.every (the flash cap, or the floor under reduced motion); comfort only
--           lowers (I04: the beat map never changes);
--         - intensity = Compositor.composeScalar(light, no layers, hardMax, 1): never above hardMax or the unit
--           range. A light that isn't finite and non-negative is dark, valid false, reason InvalidInput;
--         - a fixture without Aim gets pan, tilt and speed nil with reason MissingCapability; an unreachable target
--           gives pan and tilt nil with reason Unreachable (valid stays true, I12); a lowered path gives Downgraded.
--       Determinism: an intent is a pure function of (songTime, comfort) and the compiled show, so evaluation order, a
--       seek and a late join all agree (A04, A11).
--       Allocation per frame: none in the core itself. The calls it makes allocate: Aim.aimAt's result records (every
--       aiming fixture), BaselineScan's target record, Patterns.orbit's two records (ORBIT), Compositor.composeScalar's
--       layer copy and id set (every fixture), and whatever config.baselineSource returns (BASELINE). HAMMER's aim and
--       light allocate nothing.
-- Requires ShowTypes, ShowNames, BeatMap, Comfort, Compositor, Energy, Manifest, ScenePlan, BaselineScan, Orbit,
-- Hammer, Patterns and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.ShowCore. Mirror of
-- studio/club/client/Show/ShowCore.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local BeatMap = require("./BeatMap")
local Comfort = require("./Comfort")
local Compositor = require("./Compositor")
local Energy = require("./Energy")
local Manifest = require("./Manifest")
local ScenePlan = require("./ScenePlan")
local BaselineScan = require("./BaselineScan")
local Orbit = require("./Orbit")
local Hammer = require("./Hammer")
local Patterns = require("./Patterns")
local Vec = require("./Vec")

type ShowConfig = ShowTypes.ShowConfig
type Show = ShowTypes.Show
type ShowScore = ShowTypes.ShowScore
type ScoreCue = ShowTypes.ScoreCue
type Fixture = ShowTypes.Fixture
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type RestPose = ShowTypes.RestPose
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type Layer = ShowTypes.Layer
type Outcome<T> = ShowTypes.Outcome<T>
type BeatMap = BeatMap.BeatMap
type EnergyTrack = Energy.EnergyTrack
type ScanFixture = BaselineScan.ScanFixture
type OrbitFixture = Orbit.OrbitFixture
type HammerGroups = Hammer.HammerGroups
type HammerPlan = Hammer.HammerPlan
type PairGroup = Patterns.PairGroup

-- one fixture's compiled constants; scan and orbit are nil without Aim (orbit also when no cue plays ORBIT)
type FixturePlan = {
	fixture: Fixture,
	aims: boolean,
	scan: ScanFixture?,
	orbit: OrbitFixture?,
	group: PairGroup,
}

-- one cue's compiled data: its orbit direction and, for HAMMER, its plans at full motion and at the calm share
type CuePlan = { cue: ScoreCue, direction: number, full: HammerPlan?, calm: HammerPlan? }

-- everything an evaluator reads, compiled once
type Compiled = {
	config: ShowConfig,
	map: BeatMap,
	energy: EnergyTrack,
	fixtures: { FixturePlan },
	cues: { CuePlan },
	starts: { number },
}

local REASON = ShowNames.Reason
local SCENE = ShowNames.SceneId
-- intensities are fractions of the calibrated maximum; the comfort ceiling is the whole range
local INTENSITY_MAX = 1
local DARK = 0
-- no compositor layers: the core is the channel's one writer
local NO_LAYERS: { Layer } = table.freeze({})
-- full motion, the calm share's upper bound: comfort never speeds up
local FULL_MOTION = 1
-- the neutral optical direction (ShowTypes: pan 0, tilt 0 is the mount's -Z), the rest of a fixture without limits
local NEUTRAL: RestPose = table.freeze({ pan = 0, tilt = 0 })

local ShowCore = {}

local function fail<T>(reason: Reason): Outcome<T>
	return { ok = false, reason = reason }
end

local function aims(f: Fixture): boolean
	return f.limits ~= nil and table.find(f.capabilities, ShowNames.Capability.Aim) ~= nil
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

local function zonesOf(config: ShowConfig): { [string]: Zone }
	local zones: { [string]: Zone } = {}
	for _, zone in config.manifest.zones do
		zones[zone.id] = zone
	end
	return zones
end

local function configValid(config: ShowConfig, zones: { [string]: Zone }): boolean
	local seed, calm, hardMax = config.seed, config.calmShare, config.hardMax
	if not (Vec.finite(seed) and seed == math.floor(seed)) then
		return false
	end
	if not (calm > 0 and calm <= FULL_MOTION) or not (Vec.finite(hardMax) and hardMax >= 0) then
		return false
	end
	if not BaselineScan.valid(config.baselineScan, zones) then
		return false
	end
	for _, scene in config.scenes do
		if scene == SCENE.Orbit and not Orbit.valid(config.orbit, zones) then
			return false
		elseif scene == SCENE.Hammer and not Hammer.valid(config.hammer, zones) then
			return false
		end
	end
	return true
end

local function plays(score: ShowScore, scene: string): boolean
	for _, cue in score.cues do
		if cue.sceneId == scene then
			return true
		end
	end
	return false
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
	score: ShowScore,
	map: BeatMap,
	groups: HammerGroups
): ({ FixturePlan }, { RestPose })
	local orbitZone = if plays(score, SCENE.Orbit) then zones[config.orbit.zoneId] else nil
	local beat = shortestBeat(map)
	local plans: { FixturePlan }, rests: { RestPose } = {}, {}
	for i, f in config.manifest.fixtures do
		local rest = restOf(f)
		local aiming = aims(f)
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

local function cuePlans(
	config: ShowConfig,
	zones: { [string]: Zone },
	score: ShowScore,
	map: BeatMap,
	groups: HammerGroups,
	rests: { RestPose }
): { CuePlan }
	local plans: { CuePlan } = {}
	local fixtures = config.manifest.fixtures
	for i, cue in score.cues do
		local full: HammerPlan?, calm: HammerPlan? = nil, nil
		if cue.sceneId == SCENE.Hammer then
			local zone = zones[config.hammer.zoneId]
			full = Hammer.compile(fixtures, rests, groups, config.hammer, zone, map, cue, FULL_MOTION)
			calm = Hammer.compile(fixtures, rests, groups, config.hammer, zone, map, cue, config.calmShare)
		end
		plans[i] = table.freeze({ cue = cue, direction = Orbit.direction(cue.variationKey), full = full, calm = calm })
	end
	return table.freeze(plans)
end

-- the seconds of the beat map segment holding beat
local function beatSeconds(map: BeatMap, beat: number): number
	local times = map.times
	local k = math.clamp(math.floor(beat - map.firstBeat), 0, #times - 2)
	return times[k + 2] - times[k + 1]
end

local function write(
	intent: FixtureIntent,
	pan: number?,
	tilt: number?,
	speed: number?,
	intensity: number,
	color: Vec3?,
	reason: Reason?
)
	intent.pan = pan
	intent.tilt = tilt
	intent.speed = speed
	intent.intensity = intensity
	intent.color = color
	intent.beamWidth = nil
	intent.valid = reason ~= REASON.InvalidInput
	intent.reason = reason
end

-- out[i] for fixture f, created only where it is missing
local function intentAt(out: { FixtureIntent }, i: number, f: Fixture): FixtureIntent
	local intent = out[i]
	if intent == nil then
		intent = { fixtureId = f.id, intensity = DARK, valid = true }
		out[i] = intent
	end
	intent.fixtureId = f.id
	return intent
end

-- one fixture's aim under the cue's scene: (pan, tilt, speed, reason)
local function aimOf(
	c: Compiled,
	i: number,
	plan: FixturePlan,
	cue: CuePlan?,
	songTime: number,
	beat: number,
	energy: number,
	motion: number
): (number?, number?, number?, Reason?)
	if not plan.aims then
		return nil, nil, nil, REASON.MissingCapability
	end
	local orbit = plan.orbit
	if cue ~= nil and cue.cue.sceneId == SCENE.Orbit and orbit ~= nil then
		return Orbit.aim(orbit, c.config.orbit, cue.cue.startBeat, cue.direction, beat, motion)
	end
	if cue ~= nil and cue.cue.sceneId == SCENE.Hammer then
		local hammer = if motion < FULL_MOTION then cue.calm else cue.full
		if hammer ~= nil then
			return Hammer.aim(hammer, i, songTime, beat, motion)
		end
	end
	local scan = plan.scan
	if scan == nil then
		return nil, nil, nil, REASON.MissingCapability
	end
	return BaselineScan.aim(scan, c.config.baselineScan, songTime, energy, motion)
end

-- one fixture's light under the cue's scene: (intensity, colour)
local function lightOf(c: Compiled, plan: FixturePlan, cue: CuePlan?, songTime: number, beat: number, every: number?)
	local config = c.config
	if cue ~= nil and cue.cue.sceneId == SCENE.Orbit then
		return Orbit.light(config.orbit, cue.cue.startBeat, beat), nil :: Vec3?
	end
	if cue ~= nil and cue.cue.sceneId == SCENE.Hammer then
		return Hammer.light(config.hammer, plan.group, cue.cue.startBeat, beat, every), nil :: Vec3?
	end
	local source = config.baselineSource(plan.fixture.id, songTime, beat)
	return source.intensity, source.color
end

local function darkAll(c: Compiled, out: { FixtureIntent }): number
	for i, plan in c.fixtures do
		write(intentAt(out, i, plan.fixture), nil, nil, nil, DARK, nil, REASON.InvalidInput)
	end
	return #c.fixtures
end

local function evaluator(c: Compiled): (number, ComfortPolicy, { FixtureIntent }) -> number
	local config, map = c.config, c.map
	return function(songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }): number
		local beat = BeatMap.beatAt(map, songTime)
		if beat == nil then
			return darkAll(c, out)
		end
		local motion = Comfort.motionScale(comfort, config.calmShare)
		local energy = Energy.smoothed(c.energy, songTime, config.baselineScan.energySmooth)
		local k = BeatMap.bisectRight(c.starts, beat)
		local cue = if k > 0 and beat < c.cues[k].cue.endBeat then c.cues[k] else nil
		local hammering = cue ~= nil and cue.cue.sceneId == SCENE.Hammer
		local every = if hammering then Hammer.every(config.hammer, beatSeconds(map, beat), comfort) else nil
		for i, plan in c.fixtures do
			local pan: number?, tilt: number?, speed: number?, reason: Reason? =
				aimOf(c, i, plan, cue, songTime, beat, energy, motion)
			local light, color = lightOf(c, plan, cue, songTime, beat, every)
			if not (Vec.finite(light) and light >= 0) then
				light, reason = DARK, REASON.InvalidInput
			end
			local intensity = Compositor.composeScalar(light, NO_LAYERS, config.hardMax, INTENSITY_MAX)
			write(intentAt(out, i, plan.fixture), pan, tilt, speed, intensity, color, reason)
		end
		return #c.fixtures
	end
end

local function compileShow(config: ShowConfig, map: BeatMap, zones: { [string]: Zone }): Outcome<Show>
	local energy = Energy.build(config.analysis, map)
	local score = ScenePlan.compile(config, map, energy)
	local groups: HammerGroups = { group = {}, slot = {}, partner = {} }
	if plays(score, SCENE.Hammer) then
		local grouped = Hammer.groups(config.manifest.fixtures, config.hammer)
		if not grouped.ok then
			return fail(grouped.reason)
		end
		groups = grouped.value
	end
	local fixtures, rests = fixturePlans(config, zones, score, map, groups)
	local starts: { number } = {}
	for i, cue in score.cues do
		starts[i] = cue.startBeat
	end
	local compiled: Compiled = table.freeze({
		config = config,
		map = map,
		energy = energy,
		fixtures = fixtures,
		cues = cuePlans(config, zones, score, map, groups, rests),
		starts = table.freeze(starts),
	})
	local show: Show = table.freeze({ score = score, evaluate = evaluator(compiled) })
	return { ok = true, value = show }
end

function ShowCore.new(config: ShowConfig): Outcome<Show>
	local manifest = Manifest.validate(config.manifest)
	if not manifest.ok then
		return fail(manifest.reason)
	end
	if config.manifest.schemaVersion ~= ShowNames.SchemaVersion then
		return fail(REASON.InvalidInput)
	end
	local map = BeatMap.fromAnalysis(config.analysis)
	if not map.ok then
		return fail(map.reason)
	end
	local zones = zonesOf(config)
	if not configValid(config, zones) then
		return fail(REASON.InvalidInput)
	end
	return compileShow(config, map.value, zones)
end

return table.freeze(ShowCore)
