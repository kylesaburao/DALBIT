--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The breathing_crown pattern's PatternFamily (brief 41 item 15; archive docs/07 "Breathing crown", docs/12 BLOOM and
-- FINALE): a fan of heads round the zone, each on a ring at its radial sector's angle, the ring breathing out and in.
-- In a cue from beat b0:
--   - the target is RingPath's ring of the spec's zone at angle u turns, u the fixture's GroupSlot.u (radial_sectors:
--     its angle round the zone centre; a fallback grouping's rank still spreads the heads round the ring), and radius
--     share r = r0 + g dr (1 - cos psi) / 2 with psi = 2 pi (beat - b0) / periodBeats: r0 = spreadShare * innerShare,
--     r0 + dr = spreadShare, so the crown starts in, opens to spreadShare half a period later and closes again;
--   - g is the breath's depth factor, min(motionScale, allowed). The radius derivative is the crown's whole motor
--     demand (the angle holds): at prepare each Aim fixture's worst share of its caps along its own radial line is
--     measured at LEVELS depths k / LEVELS, SAMPLES points round the breath each, with the target's analytic
--     velocity dr/dt = g dr sin(psi) pi / (periodBeats * the beat map's shortest beat) (RingPath.worstShare; the singular
--     cone and unreachable samples are skipped, as Orbit's), kept nondecreasing (PathRate.levelShares); the scene
--     keeps each level's worst over its fixtures, so the crown breathes as one. allowed is PathRate.allowedScale at
--     speed motionScale. Under comfort the breath is motionScale as deep; a breath the caps can't follow is shallower
--     with reason Downgraded on every frame of the cue (I12). Depth 0 is a still crown at r0, which always fits;
--   - speed is the frame's motionScale; pan and tilt are RingPath.aim's (Unreachable gives nil, never clamped).
-- innerShare is the spec's extra breathing_inner_share (SceneExtras), the closed crown's radius as a share of the open
-- one: default INNER_SHARE, in (0, 1), so the crown never closes onto one point and always breathes; valid checks it.
-- The light is Envelopes' (soft_pulse, falling), never this module's.
-- Returns its PatternFamily (SceneTypes), frozen. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames,
-- SceneTypes, PathRate, RingPath, SceneExtras and Vec. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.BreathingCrownFamily. Mirror of studio/club/client/Show/BreathingCrownFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local PathRate = require("./PathRate")
local RingPath = require("./RingPath")
local SceneExtras = require("./SceneExtras")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type Zone = ShowTypes.Zone
type Fixture = ShowTypes.Fixture
type Reason = ShowTypes.Reason
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type SceneData = FamilyDataTypes.SceneData
type CueData = FamilyDataTypes.CueData
type Ring = RingPath.Ring
type ExtraDef = SceneExtras.ExtraDef

local REASON = ShowNames.Reason
local TAU = 2 * math.pi
-- the default of the closed crown's radius as a share of the open one (spreadShare)
local INNER_SHARE = 0.5
-- the rate check: breath depth levels, and points round one breath at each
local LEVELS = 32
local SAMPLES = 96
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1

local INNER_SHARE_DEF = SceneExtras.def(
	ShowNames.Extra.BreathingInnerShare,
	INNER_SHARE,
	SHARE_MIN,
	SHARE_MAX,
	SceneExtras.OPEN,
	SceneExtras.OPEN
)
local EXTRAS: { ExtraDef } = table.freeze({ INNER_SHARE_DEF })

-- the rate check's per-sample route, read once here instead of through RingPath's table on each sample
local worstShareAt = RingPath.worstShareAt

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

local function valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and positive(spec.periodBeats)
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
		and SceneExtras.valid(spec, EXTRAS)
end

-- the worst share of fixture f's caps round one breath of depth g along its line at the angle whose cosine and sine are
-- c and s, at least floor; rise[i] and sinPsi[i] are the breath's 1 - cos psi and sin psi at sample i
local function breathShare(
	f: Fixture,
	ring: Ring,
	c: number,
	s: number,
	inner: number,
	depth: number,
	periodSeconds: number,
	floor: number,
	rise: { number },
	sinPsi: { number }
): number
	local worst = floor
	for i = 1, SAMPLES do
		local rho = inner + depth * rise[i] / 2
		local rhoRate = depth * sinPsi[i] * math.pi / periodSeconds
		worst = worstShareAt(f, ring, c, s, 0, rho, rhoRate, worst)
	end
	return worst
end

-- each depth level's worst share over the scene's Aim fixtures: a fixture's floor is the level's worst so far, as only a
-- sample above that can change the level
local function measure(scene: SceneContext, ring: Ring, inner: number, depth: number): { number }
	local period = scene.spec.periodBeats * scene.shortestBeat
	-- each sample's phase depends on no depth or fixture: built once here, dropped when this returns
	local rise: { number }, sinPsi: { number } = table.create(SAMPLES), table.create(SAMPLES)
	for i = 0, SAMPLES - 1 do
		local psi = TAU * i / SAMPLES
		rise[i + 1] = 1 - math.cos(psi)
		sinPsi[i + 1] = math.sin(psi)
	end
	local heads: { Fixture }, cosTurn: { number }, sinTurn: { number } = {}, {}, {}
	for i, f in scene.fixtures do
		if scene.aims[i] and f.limits ~= nil then
			local c, s = RingPath.direction(scene.grouped.slots[i].u)
			table.insert(heads, f)
			table.insert(cosTurn, c)
			table.insert(sinTurn, s)
		end
	end
	return PathRate.levelShares(LEVELS, function(g: number, floor: number): number
		local worst = floor
		local breath = depth * g
		for h, f in heads do
			worst = breathShare(f, ring, cosTurn[h], sinTurn[h], inner, breath, period, worst, rise, sinPsi)
		end
		return worst
	end)
end

local function prepareData(scene: SceneContext): SceneData
	local spec = scene.spec
	local ring = RingPath.of(scene.zone)
	table.freeze(ring.center)
	local inner = spec.spreadShare * SceneExtras.value(spec, INNER_SHARE_DEF)
	local depth = spec.spreadShare - inner
	return table.freeze({
		breathingCrown = table.freeze({
			ring = ring,
			inner = inner,
			depth = depth,
			shares = measure(scene, ring, inner, depth),
		}),
	})
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	local constants = data.breathingCrown
	assert(constants ~= nil, "BreathingCrownFamily: missing scene data")
	local ring, inner, depth, shares = constants.ring, constants.inner, constants.depth, constants.shares
	local slots, period = scene.grouped.slots, scene.spec.periodBeats
	local function prepareCue(cue: ScoreCue, motionScale: number): CueData
		local g = math.min(motionScale, PathRate.allowedScale(shares, motionScale, motionScale))
		local reason: Reason? = if g < motionScale then REASON.Downgraded else nil
		local breath = depth * g
		local startBeat = cue.startBeat
		return table.freeze({
			breathingCrown = table.freeze({ breath = breath, startBeat = startBeat, reason = reason }),
		})
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.breathingCrown
		assert(plan ~= nil, "BreathingCrownFamily: missing cue data")
		local breath, startBeat = plan.breath, plan.startBeat
		local reason: Reason? = plan.reason
		return table.freeze({
			aim = function(
				index: number,
				_songTime: number,
				beat: number,
				scale: number
			): (number?, number?, number, Reason?)
				if not scene.aims[index] then
					return nil, nil, scale, REASON.MissingCapability
				end
				local rho = inner + breath * (1 - math.cos(TAU * (beat - startBeat) / period)) / 2
				return RingPath.aim(scene.fixtures[index], scene.rests[index], ring, slots[index].u, rho, scale, reason)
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

local BreathingCrownFamily: PatternFamily =
	table.freeze({ valid = valid, prepare = prepare, prepareData = prepareData, bind = bind })

return BreathingCrownFamily
