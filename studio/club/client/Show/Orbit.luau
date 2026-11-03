--!strict
-- The show core's ORBIT scene (brief 41 item 5; archive docs/12 "ORBIT"): flowing circles. Every value is a pure
-- function of the beat, so a seek or a late join agrees with every frame (A04, A11). In a cue starting at beat b0:
--   - the target is Patterns.orbit round the zone's floor center (c.x, c.y - h.y, c.z), radii h.x and h.z times
--     radiusShare times the radius factor f, at phase direction * (beat - b0) / periodBeats + Fixture.phase, where
--     direction (+1 or -1) is the cue's keyed variation (KeyedRandom over the cue's variationKey), fixed per cue;
--   - f = motionScale * min(1, headroom): the comfort motion scale shrinks the circle (Comfort.motionScale, never
--     above 1), and headroom is the rate check: PathRate over ORBIT_SAMPLES points of the full circle at the beat
--     map's shortest beat, so a circle the caps can't follow is shrunk with reason Downgraded (I12), never asked for;
--   - speed is motionScale, the share of the caps the renderer may use;
--   - pan and tilt are Aim.aimAt's pose nearest the fixture's rest: Unreachable gives nil with the reason, never a
--     clamped pose (I12);
--   - the light is Patterns.breathing between floor and peak over breathBeats from b0 (a slow swell, not a flash);
--   - the cue's entry is followed at the renderer's caps (the scene plans no entry move).
--
-- API:
--   Orbit.SAMPLES                                               the rate check's points round the circle
--   Orbit.valid(params, zones) -> boolean
--   Orbit.prepare(fixture, rest, params, zone, shortestBeat) -> OrbitFixture
--   Orbit.direction(variationKey) -> number                     +1 or -1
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

export type OrbitFixture = {
	fixture: Fixture,
	rest: RestPose,
	center: Vec3,
	radiusX: number,
	radiusZ: number,
	headroom: number,
}

local REASON = ShowNames.Reason
local TAU = 2 * math.pi
-- shares and intensities are in [0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1
-- a keyed unit value below this turns the orbit one way, at or above it the other
local DIRECTION_SPLIT = 0.5

local Orbit = {}

Orbit.SAMPLES = 48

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

local function headroomOf(prepared: OrbitFixture, periodSeconds: number): number
	local limits = prepared.fixture.limits
	if limits == nil then
		return math.huge
	end
	local panMax, tiltMax = 0, 0
	local w = TAU / periodSeconds
	for i = 0, Orbit.SAMPLES - 1 do
		local a = TAU * i / Orbit.SAMPLES
		local point = Patterns.orbit(prepared.center, prepared.radiusX, prepared.radiusZ, i / Orbit.SAMPLES, 0)
		local velocity = Vec.new(-prepared.radiusX * w * math.sin(a), 0, prepared.radiusZ * w * math.cos(a))
		local pan, tilt = PathRate.rates(prepared.fixture, prepared.rest, point, velocity)
		if pan ~= nil and tilt ~= nil then
			panMax, tiltMax = math.max(panMax, pan), math.max(tiltMax, tilt)
		end
	end
	return PathRate.headroom(limits, panMax, tiltMax)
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
		headroom = math.huge,
	}
	prepared.headroom = headroomOf(prepared, params.periodBeats * shortestBeat)
	return table.freeze(prepared)
end

function Orbit.direction(variationKey: string): number
	return if KeyedRandom.unit({ variationKey }) < DIRECTION_SPLIT then 1 else -1
end

function Orbit.aim(
	prepared: OrbitFixture,
	params: OrbitParams,
	startBeat: number,
	direction: number,
	beat: number,
	motionScale: number
): (number?, number?, number, Reason?)
	local room = math.min(SHARE_MAX, prepared.headroom)
	local reason: Reason? = if room < SHARE_MAX then REASON.Downgraded else nil
	local f = motionScale * room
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
