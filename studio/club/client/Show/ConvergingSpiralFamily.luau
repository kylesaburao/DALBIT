--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The converging_spiral pattern's PatternFamily (brief 41 item 15; archive docs/07 "Converging spiral", docs/12
-- CONVERGENCE): an orbit whose radius shrinks smoothly over the cue and stops above a minimum safe radius, the build
-- before a drop. In a cue from beat b0, with tau = beat - b0 beats:
--   - the target is RingPath's ring of the spec's zone at angle direction * rotation * tau / periodBeats + u turns and
--     radius share rho(tau): u is the fixture's GroupSlot.u (distributed: (r - 0.5) / n, so the heads share the
--     circle whatever their count), direction (+1 or -1) is Orbit.direction of the cue's variationKey, fixed per cue;
--   - rho falls monotonically from spreadShare to the floor spreadShare * floorShare (the minimum safe radius: the
--     beams converge on a ring, never on one point or onto the heads' foot points) along a raised cosine over the
--     scene's durationBeats, rho(tau) = floor + span (1 + cos(pi x)) / 2 with x = clamp(tau / durationBeats, 0, 1),
--     so it starts and lands with zero slope; a shorter cue stops partway down, a longer one (the forced whole-track
--     cue) orbits at the floor after it. The angle runs continuously through the cue;
--   - the rate check (I12), at prepare: over the annulus from the floor to spreadShare (RINGS radii by SAMPLES angles,
--     every angle being visited by the turning ring) each Aim fixture's worst share of its caps is measured for the
--     rotation alone (at the beat map's shortest beat) and for the shrink alone (at its peak rate, pi span / 2 over
--     durationBeats); the scene keeps the worst of its fixtures, so the formation turns as one. Rates are linear in
--     the path's speed and the two motions add at most their shares, so at compile, at motion scale m:
--       - the shrink takes at most radialBudget of m: past it the span is shrunk (the start radius lowered towards
--         the floor, the floor kept);
--       - the rotation factor is the largest up to m whose share fits what is left of m (RingPath.rateScale), so under
--         comfort the spiral turns m times as fast and converges over the same beats;
--     reason Downgraded on every frame of a cue whose span or rotation was lowered below m;
--   - speed is the frame's motionScale; pan and tilt are RingPath.aim's (Unreachable gives nil, never clamped).
-- The shape is the spec's extras (SceneExtras), each missing one at its default; valid checks them:
--   - spiral_floor_share, floorShare: the floor radius as a share of the start radius (spreadShare); default
--     FLOOR_SHARE, in (0, 1), so the spiral converges and never onto one point;
--   - spiral_radial_budget, radialBudget: the share of the motion scale the shrink may take before its span is
--     lowered; default RADIAL_BUDGET, in (0, 1];
--   - spiral_rotation, rotation: turns of the ring per periodBeats; default ROTATION, in [0, inf), 0 a still ring.
-- The light is Envelopes' (rising), never this module's.
-- Returns its PatternFamily (SceneTypes), frozen. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames,
-- SceneTypes, Orbit, RingPath, SceneExtras and Vec. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.ConvergingSpiralFamily. Mirror of studio/club/client/Show/ConvergingSpiralFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local Orbit = require("./Orbit")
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
-- the shape's defaults: the floor radius as a share of the starting radius (spreadShare), the share of the motion
-- scale the shrink may take before its span is lowered, and turns of the ring per periodBeats
local FLOOR_SHARE = 0.3
local RADIAL_BUDGET = 0.5
local ROTATION = 1
-- the rate check's mesh: radii from the floor to spreadShare, angles round the ring
local RINGS = 16
local SAMPLES = 96
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1

local OPEN, CLOSED, UNBOUNDED = SceneExtras.OPEN, SceneExtras.CLOSED, SceneExtras.UNBOUNDED
local EXTRA = ShowNames.Extra
local FLOOR_SHARE_DEF = SceneExtras.def(EXTRA.SpiralFloorShare, FLOOR_SHARE, SHARE_MIN, SHARE_MAX, OPEN, OPEN)
local RADIAL_BUDGET_DEF = SceneExtras.def(EXTRA.SpiralRadialBudget, RADIAL_BUDGET, SHARE_MIN, SHARE_MAX, OPEN, CLOSED)
local ROTATION_DEF = SceneExtras.def(EXTRA.SpiralRotation, ROTATION, 0, UNBOUNDED, CLOSED, OPEN)
local EXTRAS: { ExtraDef } = table.freeze({ FLOOR_SHARE_DEF, RADIAL_BUDGET_DEF, ROTATION_DEF })

-- the rate check's per-sample route, read once here instead of through RingPath's table on each sample
local worstPairShare = RingPath.worstPairShare

-- the scene's path constants: the start and floor radius shares, its turns per period and shrink budget, and the
-- worst shares of the caps (the scene's fixtures' max) of the rotation alone and of the shrink alone at their full
-- rates
type Spiral = FamilyDataTypes.Spiral

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

local function valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and positive(spec.periodBeats)
		and positive(spec.durationBeats)
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
		and SceneExtras.valid(spec, EXTRAS)
end

-- the worst shares over the annulus, at least the worst so far: the rotation alone at turnRate, the shrink alone at
-- rhoRate; cosTurn[i + 1] and sinTurn[i + 1] are the ring's direction at turns i / SAMPLES
local function fixtureShares(
	f: Fixture,
	ring: Ring,
	floor: number,
	start: number,
	turnRate: number,
	rhoRate: number,
	rotationSoFar: number,
	shrinkSoFar: number,
	cosTurn: { number },
	sinTurn: { number }
): (number, number)
	local rotation, shrink = rotationSoFar, shrinkSoFar
	for k = 0, RINGS do
		local rho = floor + (start - floor) * k / RINGS
		for i = 1, SAMPLES do
			local c, s = cosTurn[i], sinTurn[i]
			rotation, shrink = worstPairShare(f, ring, c, s, rho, turnRate, 0, rotation, 0, rhoRate, shrink)
		end
	end
	return rotation, shrink
end

local function measure(scene: SceneContext): Spiral
	local spec = scene.spec
	local ring = RingPath.of(scene.zone)
	table.freeze(ring.center)
	local start = spec.spreadShare
	local floor = start * SceneExtras.value(spec, FLOOR_SHARE_DEF)
	local rotation = SceneExtras.value(spec, ROTATION_DEF)
	local turnRate = rotation / (spec.periodBeats * scene.shortestBeat)
	local rhoRate = (start - floor) * math.pi / (2 * spec.durationBeats * scene.shortestBeat)
	local turning, shrink = 0, 0
	-- each sample's direction depends on no radius or fixture: built once here, dropped when this returns
	local cosTurn: { number }, sinTurn: { number } = table.create(SAMPLES), table.create(SAMPLES)
	for i = 0, SAMPLES - 1 do
		cosTurn[i + 1], sinTurn[i + 1] = RingPath.direction(i / SAMPLES)
	end
	for i, f in scene.fixtures do
		if scene.aims[i] then
			turning, shrink = fixtureShares(f, ring, floor, start, turnRate, rhoRate, turning, shrink, cosTurn, sinTurn)
		end
	end
	return table.freeze({
		ring = ring,
		start = start,
		floor = floor,
		rotation = rotation,
		radialBudget = SceneExtras.value(spec, RADIAL_BUDGET_DEF),
		rotationShare = turning,
		shrinkShare = shrink,
	})
end

local function prepareData(scene: SceneContext): SceneData
	return table.freeze({ convergingSpiral = measure(scene) })
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	local spiral = data.convergingSpiral
	assert(spiral ~= nil, "ConvergingSpiralFamily: missing scene data")
	local slots = scene.grouped.slots
	local duration, period = scene.spec.durationBeats, scene.spec.periodBeats
	local function prepareCue(cue: ScoreCue, motionScale: number): CueData
		local direction = Orbit.direction(cue.variationKey)
		local startBeat = cue.startBeat
		local budget = spiral.radialBudget * motionScale
		local spanFactor = if spiral.shrinkShare > budget then budget / spiral.shrinkShare else 1
		local turn, slowed =
			RingPath.rateScale(spiral.rotationShare, motionScale - spiral.shrinkShare * spanFactor, motionScale)
		local reason: Reason? = if slowed or spanFactor < 1 then REASON.Downgraded else nil
		local span = (spiral.start - spiral.floor) * spanFactor
		local spin = direction * spiral.rotation * turn / period
		return table.freeze({
			convergingSpiral = table.freeze({ span = span, spin = spin, startBeat = startBeat, reason = reason }),
		})
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.convergingSpiral
		assert(plan ~= nil, "ConvergingSpiralFamily: missing cue data")
		local span, spin, startBeat = plan.span, plan.spin, plan.startBeat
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
				local tau = beat - startBeat
				local x = math.clamp(tau / duration, 0, 1)
				local rho = spiral.floor + span * (1 + math.cos(math.pi * x)) / 2
				local turns = spin * tau + slots[index].u
				return RingPath.aim(scene.fixtures[index], scene.rests[index], spiral.ring, turns, rho, scale, reason)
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

local ConvergingSpiralFamily: PatternFamily =
	table.freeze({ valid = valid, prepare = prepare, prepareData = prepareData, bind = bind })

return ConvergingSpiralFamily
