--!strict
-- The show core's pendulum motion (brief 41 item 15; archive docs/12 "HYPNOSIS" and docs/07's pendulum,
-- p_i = p0 + A sin(psi + phi_i) with bounded tilt): each head swings in pan about its centre aim, tilt held, opposed
-- banks swinging against each other. Every value is a pure function of the beat and what was compiled once, so a seek
-- or a late join agrees with every frame. In a cue starting at beat b0, with period P = periodBeats:
--   - the centre aim p0 is Aim.aimAt's pose at the zone's floor centre (c.x, c.y - h.y, c.z) nearest the fixture's
--     rest (a fixture's footprint moves that point to the middle of its own area). A head that can't aim there swings
--     about its rest instead, every frame reason Downgraded (I12);
--   - pan = p0.pan + side d a sin(2 pi ((beat - b0) / P + lag u)) and tilt = p0.tilt, so the tilt stays at a
--     reachable pose and the sinusoid reverses smoothly. u is the fixture's GroupSlot.u; side is +1 in an odd group
--     and -1 in an even one (spatial_banks' opposed banks: docs/07's "opposing pendulums"); d (+1 or -1) is the cue's
--     keyed direction (KeyedRandom over its variationKey), fixed per cue;
--   - the wanted amplitude is A = atan(spreadShare L / D), the angle the zone's long half extent L times spreadShare
--     subtends at the head's distance D from the floor centre, times motionScale (Comfort.motionScale, never above 1).
--     With a footprint, L is scaled and D measured to the moved point, so the swing fits the head's own area;
--   - a = min(A motionScale, allowed), allowed being docs/07's periodic bounds turned round: a sinusoid of period
--     T = P times the beat map's shortest beat fits the pan caps when T >= max(2 pi a / v, 2 pi sqrt(a / amax),
--     2 pi cbrt(a / jmax)) (Motion.sinusoidPeriod), so a <= min(v s T / 2 pi, amax (T / 2 pi)^2, jmax (T / 2 pi)^3)
--     with v the pan velocity cap times the speed share s = motionScale, and the swing stays inside the pan range
--     (a <= the room either side of p0). Reason Downgraded means exactly that allowed is below A motionScale, so a
--     swing the caps can't follow is shrunk explicitly (I12), never asked for;
--   - speed is motionScale; a pose outside the limits (a rest outside them) is Unreachable with nil pan and tilt.
-- The lag is the spec's extra pendulum_slot_lag (SceneExtras): the phase lag across all the slots in cycles, default
-- Pendulum.SLOT_LAG, in [0, 1]; 0 swings every head of a bank together.
--
-- API:
--   Pendulum.SLOT_LAG                                            the lag's default, in cycles
--   Pendulum.EXTRAS                                              its ExtraDefs
--   Pendulum.valid(spec, zones) -> boolean                       the spec's fields and its extras
--   Pendulum.direction(variationKey) -> number                   +1 or -1
--   Pendulum.prepare(fixture, rest, slot, spec, zone, shortestBeat) -> PendulumFixture   at the spec's lag
--   Pendulum.compile(startBeat, variationKey, periodBeats) -> PendulumCue   frozen, one per cue
--   Pendulum.amplitude(prepared, motionScale) -> (number, boolean)  a and whether the caps or range lowered it
--   Pendulum.aim(prepared, cue, beat, motionScale) -> (pan?, tilt?, speed, reason?)
-- The per-frame calls allocate nothing. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames, SceneTypes, Aim,
-- KeyedRandom, SceneExtras and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.Pendulum. Mirror of
-- studio/club/client/Show/Pendulum.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local Aim = require("./Aim")
local KeyedRandom = require("./KeyedRandom")
local SceneExtras = require("./SceneExtras")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type RestPose = ShowTypes.RestPose
type Reason = ShowTypes.Reason
type GroupSlot = SceneTypes.GroupSlot
type ExtraDef = SceneExtras.ExtraDef

-- one fixture's pendulum constants: its centre pose and whether it is the rest fallback, its bank's side, its slot's
-- u, the scene's lag across the slots (cycles), the wanted amplitude A (radians), the caps' amplitude bounds
-- (velocity: radians per unit speed share; the acceleration and jerk bounds together: radians) and the pan room either
-- side of the centre
export type PendulumFixture = {
	fixture: Fixture,
	centre: RestPose,
	fallback: boolean,
	side: number,
	u: number,
	slotLag: number,
	wanted: number,
	velocityBound: number,
	otherBound: number,
	room: number,
}

-- one cue's pendulum: its start beat, keyed direction and period
export type PendulumCue = { startBeat: number, direction: number, periodBeats: number }

local REASON = ShowNames.Reason
local TAU = 2 * math.pi
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1
-- a keyed unit value below this swings one way first, at or above it the other
local DIRECTION_SPLIT = 0.5
-- groups alternate sides: an odd group swings +sin, an even one -sin
local PARITY = 2
-- the lag across the slots spans from none to one whole cycle
local LAG_MIN = 0
local LAG_MAX = 1

local Pendulum = {}

-- a quarter cycle of lag across all the slots: a gentle ripple, the geometry stable
Pendulum.SLOT_LAG = 1 / 4

local SLOT_LAG_DEF = SceneExtras.def(
	ShowNames.Extra.PendulumSlotLag,
	Pendulum.SLOT_LAG,
	LAG_MIN,
	LAG_MAX,
	SceneExtras.CLOSED,
	SceneExtras.CLOSED
)
local EXTRAS: { ExtraDef } = table.freeze({ SLOT_LAG_DEF })
Pendulum.EXTRAS = EXTRAS

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

function Pendulum.valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and positive(spec.periodBeats)
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
		and SceneExtras.valid(spec, EXTRAS)
end

function Pendulum.direction(variationKey: string): number
	return if KeyedRandom.unit({ variationKey }) < DIRECTION_SPLIT then 1 else -1
end

function Pendulum.prepare(
	fixture: Fixture,
	rest: RestPose,
	slot: GroupSlot,
	spec: SceneSpec,
	zone: Zone,
	shortestBeat: number
): PendulumFixture
	local c, h = zone.center, zone.halfExtents
	local floorCentre = Vec.new(c.x, c.y - h.y, c.z)
	local pose = Aim.aimAt(fixture, floorCentre, rest)
	local centre = if pose.ok then pose.value else rest
	local distance = Vec.norm(Vec.sub(floorCentre, fixture.position))
	local long = math.max(h.x, h.z) * spec.spreadShare
	local footprint = fixture.footprint
	if footprint ~= nil then
		local x, z = Aim.footprintXZ(footprint, floorCentre.x, floorCentre.z)
		distance = Vec.norm(Vec.sub(Vec.new(x, floorCentre.y, z), fixture.position))
		long *= footprint.scale
	end
	local velocityBound, otherBound, room = math.huge, math.huge, math.huge
	local limits = fixture.limits
	if limits ~= nil then
		-- the sinusoid's angular frequency at the shortest beat: a = v / w, amax / w^2, jmax / w^3 at the bound
		local w = TAU / (spec.periodBeats * shortestBeat)
		velocityBound = limits.panVelocity / w
		otherBound = limits.panAcceleration / (w * w)
		local jerk = limits.jerk
		if jerk ~= nil then
			otherBound = math.min(otherBound, jerk / (w * w * w))
		end
		room = math.max(0, math.min(limits.panMax - centre.pan, centre.pan - limits.panMin))
	end
	return table.freeze({
		fixture = fixture,
		centre = centre,
		fallback = not pose.ok,
		side = if slot.group % PARITY == 1 then 1 else -1,
		u = slot.u,
		slotLag = SceneExtras.value(spec, SLOT_LAG_DEF),
		wanted = if distance > 0 then math.atan(long / distance) else 0,
		velocityBound = velocityBound,
		otherBound = otherBound,
		room = room,
	})
end

function Pendulum.compile(startBeat: number, variationKey: string, periodBeats: number): PendulumCue
	return table.freeze({
		startBeat = startBeat,
		direction = Pendulum.direction(variationKey),
		periodBeats = periodBeats,
	})
end

function Pendulum.amplitude(prepared: PendulumFixture, motionScale: number): (number, boolean)
	local want = prepared.wanted * motionScale
	local allowed = math.min(prepared.velocityBound * motionScale, prepared.otherBound, prepared.room)
	if allowed < want then
		return allowed, true
	end
	return want, false
end

function Pendulum.aim(
	prepared: PendulumFixture,
	cue: PendulumCue,
	beat: number,
	motionScale: number
): (number?, number?, number, Reason?)
	local a, lowered = Pendulum.amplitude(prepared, motionScale)
	local phase = (beat - cue.startBeat) / cue.periodBeats + prepared.slotLag * prepared.u
	local centre = prepared.centre
	local pan = centre.pan + prepared.side * cue.direction * a * math.sin(TAU * phase)
	local limits = prepared.fixture.limits
	if limits == nil or not Aim.reachable(limits, pan, centre.tilt) then
		return nil, nil, motionScale, REASON.Unreachable
	end
	local reason: Reason? = if lowered or prepared.fallback then REASON.Downgraded else nil
	return pan, centre.tilt, motionScale, reason
end

return table.freeze(Pendulum)
