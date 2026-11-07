--!strict
-- The show core's ORBIT scene (brief 41 item 5; archive docs/12 "ORBIT"): flowing circles. Every value is a pure
-- function of the beat, so a seek or a late join agrees with every frame (A04, A11). In a cue starting at beat b0:
--   - the target is Patterns.orbit round the zone's floor center (c.x, c.y - h.y, c.z), radii h.x and h.z times
--     radiusShare times the radius factor f, at phase direction * (beat - b0) / periodBeats + Fixture.phase, where
--     direction (+1 or -1) is the cue's keyed variation (KeyedRandom over the cue's variationKey), fixed per cue;
--   - f = min(motionScale, allowed): the comfort motion scale shrinks the circle (Comfort.motionScale, never above 1),
--     and allowed is the rate check. At prepare the circle is measured at LEVELS radius factors k / LEVELS, each over
--     SAMPLES points with the path's analytic velocity at the beat map's shortest beat (PathRate.worstShare;
--     samples inside PathRate.SINGULAR_COSINE's cone round the pan axis and unreachable samples are skipped, those
--     passes left to the renderer's caps), keeping the worst share of the caps per level, nondecreasing
--     (PathRate.levelShares). Per frame allowed is PathRate.allowedScale at speed motionScale: the largest factor
--     whose share is at most the speed. Reason Downgraded means exactly that allowed is below motionScale, so a
--     circle the caps can't follow is shrunk explicitly (I12), never asked for;
--   - speed is motionScale, the share of the caps the renderer may use;
--   - pan and tilt are Aim.aimAt's pose nearest the fixture's rest: Unreachable gives nil with the reason, never a
--     clamped pose (I12);
--   - the light is Patterns.breathing between floor and peak over breathBeats from b0 (a slow swell, not a flash);
--   - the cue's entry is followed at the renderer's caps (the scene plans no entry move).
--
-- API:
--   Orbit.SAMPLES, Orbit.LEVELS                                 the rate check's points round the circle, its radius levels
--   Orbit.valid(params, zones) -> boolean
--   Orbit.prepare(fixture, rest, params, zone, shortestBeat) -> OrbitFixture
--   Orbit.direction(variationKey) -> number                     +1 or -1
--   Orbit.radiusFactor(prepared, motionScale) -> (number, boolean)
--       f and whether it is lowered below motionScale by the rate check (allocates nothing)
--   Orbit.aim(prepared, params, startBeat, direction, beat, motionScale) -> (pan?, tilt?, speed, reason?)
--   Orbit.light(params, startBeat, beat) -> number
-- aim allocates Patterns.orbit's records and what Aim.aimAt returns; light allocates nothing. Pure: no Roblox API, no
-- Kit; requires ShowTypes, ShowNames, Aim, KeyedRandom, PathRate, Patterns and Vec. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Orbit. Mirror of studio/club/client/Show/Orbit.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Aim = require("./Aim")
local KeyedRandom = require("./KeyedRandom")
local PathRate = require("./PathRate")
local Patterns = require("./Patterns")
local Vec = require("./Vec")

type OrbitParams = ShowTypes.OrbitParams
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type RestPose = ShowTypes.RestPose
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3

-- one fixture's orbit constants: its circle at full radius and its worst share of the caps per radius level
-- (shares[k + 1] at factor k / LEVELS, shares[1] = 0 for a still target; empty without limits)
export type OrbitFixture = {
	fixture: Fixture,
	rest: RestPose,
	center: Vec3,
	radiusX: number,
	radiusZ: number,
	shares: { number },
}

local REASON = ShowNames.Reason
local TAU = 2 * math.pi
-- shares and intensities are in [0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1
-- a keyed unit value below this turns the orbit one way, at or above it the other
local DIRECTION_SPLIT = 0.5

-- the rate check's per-sample route, read once here instead of through PathRate's table on each sample
local worstShare = PathRate.worstShare

local Orbit = {}

local SAMPLES = 192
Orbit.SAMPLES = SAMPLES
Orbit.LEVELS = 64

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

function Orbit.valid(params: OrbitParams, zones: { [string]: Zone }): boolean
	return zones[params.zoneId] ~= nil
		and positive(params.periodBeats)
		and positive(params.breathBeats)
		and params.radiusShare > SHARE_MIN
		and params.radiusShare <= SHARE_MAX
		and params.floor >= SHARE_MIN
		and params.floor <= params.peak
		and params.peak <= SHARE_MAX
end

-- the worst share of the caps round the circle at radius factor f, the circle taking periodSeconds, at least floor
local function shareAt(prepared: OrbitFixture, periodSeconds: number, f: number, floor: number): number
	local limits = prepared.fixture.limits
	if limits == nil then
		return 0
	end
	local worst = floor
	local w = TAU / periodSeconds
	local rx, rz = prepared.radiusX * f, prepared.radiusZ * f
	local center = prepared.center
	local fixture = prepared.fixture
	for i = 0, SAMPLES - 1 do
		local a = TAU * i / SAMPLES
		-- Patterns.orbit's point at phase i / SAMPLES and height 0, with its operand order: this angle divides first, so
		-- it can round differently from a
		local phaseAngle = TAU * (i / SAMPLES)
		local px, py, pz = center.x + rx * math.cos(phaseAngle), center.y + 0, center.z + rz * math.sin(phaseAngle)
		local vx, vz = -rx * w * math.sin(a), rz * w * math.cos(a)
		worst = worstShare(fixture, limits, worst, px, py, pz, vx, 0, vz)
	end
	return worst
end

function Orbit.prepare(
	fixture: Fixture,
	rest: RestPose,
	params: OrbitParams,
	zone: Zone,
	shortestBeat: number
): OrbitFixture
	local c, h = zone.center, zone.halfExtents
	local prepared: OrbitFixture = {
		fixture = fixture,
		rest = rest,
		center = Vec.new(c.x, c.y - h.y, c.z),
		radiusX = h.x * params.radiusShare,
		radiusZ = h.z * params.radiusShare,
		shares = table.freeze({}),
	}
	if fixture.limits ~= nil then
		local period = params.periodBeats * shortestBeat
		prepared.shares = PathRate.levelShares(Orbit.LEVELS, function(f: number, floor: number): number
			return shareAt(prepared, period, f, floor)
		end)
	end
	return table.freeze(prepared)
end

function Orbit.direction(variationKey: string): number
	return if KeyedRandom.unit({ variationKey }) < DIRECTION_SPLIT then 1 else -1
end

function Orbit.radiusFactor(prepared: OrbitFixture, motionScale: number): (number, boolean)
	local f = math.min(motionScale, PathRate.allowedScale(prepared.shares, motionScale, motionScale))
	return f, f < motionScale
end

function Orbit.aim(
	prepared: OrbitFixture,
	params: OrbitParams,
	startBeat: number,
	direction: number,
	beat: number,
	motionScale: number
): (number?, number?, number, Reason?)
	local f, lowered = Orbit.radiusFactor(prepared, motionScale)
	local reason: Reason? = if lowered then REASON.Downgraded else nil
	local phase = direction * (beat - startBeat) / params.periodBeats + prepared.fixture.phase
	local target = Patterns.orbit(prepared.center, prepared.radiusX * f, prepared.radiusZ * f, phase, 0)
	local pose = Aim.aimAt(prepared.fixture, target, prepared.rest)
	if not pose.ok then
		return nil, nil, motionScale, pose.reason
	end
	return pose.value.pan, pose.value.tilt, motionScale, reason
end

function Orbit.light(params: OrbitParams, startBeat: number, beat: number): number
	return Patterns.breathing(beat, params.breathBeats, startBeat, params.floor, params.peak)
end

return table.freeze(Orbit)
