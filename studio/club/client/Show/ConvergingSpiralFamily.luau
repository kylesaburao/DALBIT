--!strict
-- The converging_spiral pattern's PatternFamily (brief 41 item 15; archive docs/07 "Converging spiral", docs/12
-- CONVERGENCE): an orbit whose radius shrinks smoothly over the cue and stops above a minimum safe radius, the build
-- before a drop. In a cue from beat b0, with tau = beat - b0 beats:
--   - the target is RingPath's ring of the spec's zone at angle direction * rotation * tau / periodBeats + u turns and
--     radius share rho(tau): u is the fixture's GroupSlot.u (distributed: (r - 0.5) / n, so the heads share the
--     circle whatever their count), direction (+1 or -1) is Orbit.direction of the cue's variationKey, fixed per cue;
--   - rho falls monotonically from spreadShare to the floor spreadShare * FLOOR_SHARE (the minimum safe radius: the
--     beams converge on a ring, never on one point or onto the heads' foot points) along a raised cosine over the
--     scene's durationBeats, rho(tau) = floor + span (1 + cos(pi x)) / 2 with x = clamp(tau / durationBeats, 0, 1),
--     so it starts and lands with zero slope; a shorter cue stops partway down, a longer one (the forced whole-track
--     cue) orbits at the floor after it. The angle runs continuously through the cue;
--   - the rate check (I12), at prepare: over the annulus from the floor to spreadShare (RINGS radii by SAMPLES angles,
--     every angle being visited by the turning ring) each Aim fixture's worst share of its caps is measured for the
--     rotation alone (at the beat map's shortest beat) and for the shrink alone (at its peak rate, pi span / 2 over
--     durationBeats); the scene keeps the worst of its fixtures, so the formation turns as one. Rates are linear in
--     the path's speed and the two motions add at most their shares, so at compile, at motion scale m:
--       - the shrink takes at most RADIAL_BUDGET of m: past it the span is shrunk (the start radius lowered towards
--         the floor, the floor kept);
--       - the rotation factor is the largest up to m whose share fits what is left of m (RingPath.rateScale), so under
--         comfort the spiral turns m times as fast and converges over the same beats;
--     reason Downgraded on every frame of a cue whose span or rotation was lowered below m;
--   - speed is the frame's motionScale; pan and tilt are RingPath.aim's (Unreachable gives nil, never clamped).
-- The light is Envelopes' (rising), never this module's.
-- Returns its PatternFamily (SceneTypes), frozen. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames,
-- SceneTypes, Orbit, RingPath and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.ConvergingSpiralFamily. Mirror
-- of studio/club/client/Show/ConvergingSpiralFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local Orbit = require("./Orbit")
local RingPath = require("./RingPath")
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
type Ring = RingPath.Ring

local REASON = ShowNames.Reason
-- the floor radius as a share of the starting radius (spreadShare)
local FLOOR_SHARE = 0.3
-- the share of the motion scale the shrink may take before its span is lowered
local RADIAL_BUDGET = 0.5
-- turns of the ring per periodBeats
local ROTATION = 1
-- the rate check's mesh: radii from the floor to spreadShare, angles round the ring
local RINGS = 16
local SAMPLES = 96
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1

-- the scene's path constants: the start and floor radius shares, and the worst shares of the caps (the scene's
-- fixtures' max) of the rotation alone and of the shrink alone at their full rates
type Spiral = {
	ring: Ring,
	start: number,
	floor: number,
	rotationShare: number,
	shrinkShare: number,
}

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

local function valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and positive(spec.periodBeats)
		and positive(spec.durationBeats)
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
end

-- one fixture's worst shares over the annulus: the rotation alone at turnRate, the shrink alone at rhoRate
local function fixtureShares(
	f: Fixture,
	ring: Ring,
	floor: number,
	start: number,
	turnRate: number,
	rhoRate: number
): (number, number)
	local rotation, shrink = 0, 0
	for k = 0, RINGS do
		local rho = floor + (start - floor) * k / RINGS
		for i = 0, SAMPLES - 1 do
			local turns = i / SAMPLES
			rotation = math.max(rotation, RingPath.share(f, ring, turns, turnRate, rho, 0))
			shrink = math.max(shrink, RingPath.share(f, ring, turns, 0, rho, rhoRate))
		end
	end
	return rotation, shrink
end

local function measure(scene: SceneContext): Spiral
	local spec = scene.spec
	local ring = RingPath.of(scene.zone)
	local start = spec.spreadShare
	local floor = start * FLOOR_SHARE
	local turnRate = ROTATION / (spec.periodBeats * scene.shortestBeat)
	local rhoRate = (start - floor) * math.pi / (2 * spec.durationBeats * scene.shortestBeat)
	local rotation, shrink = 0, 0
	for i, f in scene.fixtures do
		if scene.aims[i] then
			local r, s = fixtureShares(f, ring, floor, start, turnRate, rhoRate)
			rotation, shrink = math.max(rotation, r), math.max(shrink, s)
		end
	end
	return table.freeze({
		ring = ring,
		start = start,
		floor = floor,
		rotationShare = rotation,
		shrinkShare = shrink,
	})
end

local function prepare(scene: SceneContext): PreparedScene
	local spec = scene.spec
	local spiral = measure(scene)
	local slots = scene.grouped.slots
	local duration, period = spec.durationBeats, spec.periodBeats
	local function compile(cue: ScoreCue, motionScale: number): CompiledCue
		local direction = Orbit.direction(cue.variationKey)
		local startBeat = cue.startBeat
		local budget = RADIAL_BUDGET * motionScale
		local spanFactor = if spiral.shrinkShare > budget then budget / spiral.shrinkShare else 1
		local turn, slowed =
			RingPath.rateScale(spiral.rotationShare, motionScale - spiral.shrinkShare * spanFactor, motionScale)
		local reason: Reason? = if slowed or spanFactor < 1 then REASON.Downgraded else nil
		local span = (spiral.start - spiral.floor) * spanFactor
		local spin = direction * ROTATION * turn / period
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
	return table.freeze({ compile = compile })
end

local ConvergingSpiralFamily: PatternFamily = table.freeze({ valid = valid, prepare = prepare })

return ConvergingSpiralFamily
