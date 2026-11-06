--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The drifting_arcs pattern's PatternFamily (brief 41 item 15; archive docs/12 "NOCTURNE", docs/07 "Sparse drifting
-- arcs"): each head's target drifts in slow arcs over the zone's floor, a sum of low-frequency stateless smooth noise
-- fields in target coordinates, never an integrated random walk, so every frame is a pure function of the beat (A04,
-- A11). In a cue, for an Aim fixture, at beat b:
--   - each horizontal axis a (x, z) takes n_a(b) = sum over the octaves k of WEIGHTS[k] (2 Patterns.mixedNoise(key,
--     b, periodBeats / DIVISORS[k]) - 1), in (-1, 1) since the weights sum to 1; each key is fixed per fixture, cue,
--     axis and octave (KeyedRandom.hash over (variationKey, the fixture's id, the axis name, the octave) as decimal
--     text, built at compile), so two heads and two cues drift differently and a head's path is fixed per cue;
--   - the target is the zone's floor centre (c.x, c.y - h.y, c.z) plus f spreadShare (h.x n_x, 0, h.z n_z): inside
--     spreadShare of the zone for any f <= 1;
--   - f = min(motionScale, allowed): comfort's motion scale shrinks the drift (never above 1), and allowed is the rate
--     check. The quintic blend's slope is at most SMOOTH5_SLOPE, so |dn_a/db| <= D = sum WEIGHTS[k] 2 SMOOTH5_SLOPE
--     DIVISORS[k] / periodBeats, and at the beat map's shortest beat the target moves at most f spreadShare h_a D /
--     shortestBeat units a second on each axis. At prepare, per Aim fixture, PathRate.levelShares measures LEVELS
--     drift factors, each over a GRID by GRID mesh of its footprint: the joints' rates are linear in the velocity, so
--     PathRate.instantRates along each axis at its bound, summed per joint, is the worst velocity in that box (samples
--     inside PathRate.SINGULAR_COSINE's cone of the pan axis and unreachable samples are skipped, left to the
--     renderer's caps, as Orbit's). Per frame allowed is PathRate.allowedScale at speed motionScale; reason Downgraded
--     means exactly that allowed is below motionScale, so a drift the caps can't follow is shrunk explicitly (I12);
--   - speed is motionScale; pan and tilt are Aim.aimAt's pose nearest the fixture's rest, nil with the reason when
--     unreachable, never clamped; the cue's entry is followed at the renderer's caps.
-- The light is never the family's: the core runs Envelopes by spec.envelope.
-- Returns its PatternFamily (SceneTypes), frozen. aim allocates what Aim.aimAt returns and Patterns.mixedNoise's knot
-- index text (the target goes in the compiled cue's scratch record, overwritten on every call). Pure: no Roblox API,
-- no Kit; requires ShowTypes, ShowNames, SceneTypes, Aim, KeyedRandom, PathRate, Patterns and Vec. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.DriftingArcsFamily. Mirror of studio/club/client/Show/DriftingArcsFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local Aim = require("./Aim")
local KeyedRandom = require("./KeyedRandom")
local PathRate = require("./PathRate")
local Patterns = require("./Patterns")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type Fixture = ShowTypes.Fixture
type Limits = ShowTypes.Limits
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type SceneData = FamilyDataTypes.SceneData
type CueData = FamilyDataTypes.CueData

-- one Aim fixture's drift constants: its footprint's floor centre and full half extents (spreadShare of the zone's),
-- and its worst share of the caps per drift level (shares[k + 1] at factor k / LEVELS; empty without limits)
type Drifter = FamilyDataTypes.Drifter

-- one fixture's noise keys in a cue, one per octave on each axis
type Keys = FamilyDataTypes.Keys

local REASON = ShowNames.Reason
-- the key fields naming each horizontal axis
local AXIS = table.freeze({ X = "x", Z = "z" })
-- the octaves: each field's knot interval is periodBeats / DIVISORS[k], weighted WEIGHTS[k] (the weights sum to 1)
local DIVISORS: { number } = table.freeze({ 1, 2 })
local WEIGHTS: { number } = table.freeze({ 2 / 3, 1 / 3 })
-- the steepest slope of Motion.smooth5's quintic, 15/8 at u = 1/2 (Motion's header): mixedNoise's blend
local SMOOTH5_SLOPE = 15 / 8
-- a unit noise value u in [0, 1) maps to the signed 2 u - 1, so its slope doubles
local SIGNED_SCALE = 2
local SIGNED_SHIFT = 1
-- the rate check's drift levels and its mesh's points per axis
local LEVELS = 32
local GRID = 15
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1

local NO_SHARES: { number } = table.freeze({})

-- the drift's largest |dn/dbeat| on one axis
local function slopeBound(periodBeats: number): number
	local d = 0
	for k, divisor in DIVISORS do
		d += WEIGHTS[k] * SIGNED_SCALE * SMOOTH5_SLOPE * divisor / periodBeats
	end
	return d
end

-- the worst share of the caps over the footprint at drift factor f, the target moving at most (vx, 0, vz) at f = 1
local function shareAt(fixture: Fixture, limits: Limits, d: Drifter, vx: number, vz: number, f: number): number
	local worst = 0
	local alongX, alongZ = Vec.new(vx * f, 0, 0), Vec.new(0, 0, vz * f)
	for i = 0, GRID - 1 do
		for j = 0, GRID - 1 do
			local u, w = SIGNED_SCALE * i / (GRID - 1) - SIGNED_SHIFT, SIGNED_SCALE * j / (GRID - 1) - SIGNED_SHIFT
			local point = Vec.new(d.center.x + f * d.spreadX * u, d.center.y, d.center.z + f * d.spreadZ * w)
			local panX, tiltX, cosTilt = PathRate.instantRates(fixture, point, alongX)
			local panZ, tiltZ = PathRate.instantRates(fixture, point, alongZ)
			if
				panX ~= nil
				and tiltX ~= nil
				and panZ ~= nil
				and tiltZ ~= nil
				and cosTilt >= PathRate.SINGULAR_COSINE
			then
				worst = math.max(worst, PathRate.ratio(limits, panX + panZ, tiltX + tiltZ))
			end
		end
	end
	return worst
end

local function drifter(scene: SceneContext, fixture: Fixture, center: Vec3): Drifter
	local h, s = scene.zone.halfExtents, scene.spec.spreadShare
	local d: Drifter = { center = center, spreadX = s * h.x, spreadZ = s * h.z, shares = NO_SHARES }
	local limits = fixture.limits
	if limits ~= nil then
		local perSecond = slopeBound(scene.spec.periodBeats) / scene.shortestBeat
		local vx, vz = d.spreadX * perSecond, d.spreadZ * perSecond
		d.shares = PathRate.levelShares(LEVELS, function(f: number): number
			return shareAt(fixture, limits, d, vx, vz, f)
		end)
	end
	return table.freeze(d)
end

local function valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and Vec.finite(spec.periodBeats)
		and spec.periodBeats > 0
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
end

local function keysOf(variationKey: string, id: string): Keys
	local x, z = {}, {}
	for k in DIVISORS do
		local octave = KeyedRandom.fromInt(k)
		x[k] = KeyedRandom.fromInt(KeyedRandom.hash({ variationKey, id, AXIS.X, octave }))
		z[k] = KeyedRandom.fromInt(KeyedRandom.hash({ variationKey, id, AXIS.Z, octave }))
	end
	return table.freeze({ x = table.freeze(x), z = table.freeze(z) })
end

-- n(beat) on one axis, in (-1, 1)
local function drift(keys: { string }, beat: number, periodBeats: number): number
	local n = 0
	for k, key in keys do
		local u = Patterns.mixedNoise(key, beat, periodBeats / DIVISORS[k])
		n += WEIGHTS[k] * (SIGNED_SCALE * u - SIGNED_SHIFT)
	end
	return n
end

-- the drift factor at motionScale and whether the rate check lowered it below motionScale
local function factor(d: Drifter, motionScale: number): (number, boolean)
	local f = math.min(motionScale, PathRate.allowedScale(d.shares, motionScale, motionScale))
	return f, f < motionScale
end

local function prepareData(scene: SceneContext): SceneData
	local c, h = scene.zone.center, scene.zone.halfExtents
	local center = table.freeze(Vec.new(c.x, c.y - h.y, c.z))
	local drifters: { [number]: Drifter } = {}
	for i, f in scene.fixtures do
		if scene.aims[i] then
			drifters[i] = drifter(scene, f, center)
		end
	end
	return table.freeze({ driftingArcs = table.freeze({ fixtures = table.freeze(drifters) }) })
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	local constants = data.driftingArcs
	assert(constants ~= nil, "DriftingArcsFamily: missing scene data")
	local drifters = constants.fixtures
	local periodBeats = scene.spec.periodBeats
	local function prepareCue(cue: ScoreCue, _motionScale: number): CueData
		local keys: { [number]: Keys } = {}
		for i in drifters do
			keys[i] = keysOf(cue.variationKey, scene.fixtures[i].id)
		end
		return table.freeze({ driftingArcs = table.freeze({ keys = table.freeze(keys) }) })
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.driftingArcs
		assert(plan ~= nil, "DriftingArcsFamily: missing cue data")
		local keys = plan.keys
		local scratch = Vec.new(0, 0, 0)
		return table.freeze({
			aim = function(
				index: number,
				_songTime: number,
				beat: number,
				motionScale: number
			): (number?, number?, number, Reason?)
				local d, k = drifters[index], keys[index]
				if d == nil or k == nil then
					return nil, nil, motionScale, REASON.MissingCapability
				end
				local f, lowered = factor(d, motionScale)
				scratch.x = d.center.x + f * d.spreadX * drift(k.x, beat, periodBeats)
				scratch.y = d.center.y
				scratch.z = d.center.z + f * d.spreadZ * drift(k.z, beat, periodBeats)
				local pose = Aim.aimAt(scene.fixtures[index], scratch, scene.rests[index])
				if not pose.ok then
					return nil, nil, motionScale, pose.reason
				end
				return pose.value.pan, pose.value.tilt, motionScale, if lowered then REASON.Downgraded else nil
			end,
		})
	end
	local function compile(cue: ScoreCue, motionScale: number): CompiledCue
		return bindCue(cue, prepareCue(cue, motionScale))
	end
	return table.freeze({ compile = compile, prepareCue = prepareCue, bindCue = bindCue })
end

local function prepare(scene: SceneContext): PreparedScene
	return bind(scene, prepareData(scene))
end

local DriftingArcsFamily: PatternFamily =
	table.freeze({ valid = valid, prepare = prepare, prepareData = prepareData, bind = bind })

return DriftingArcsFamily
