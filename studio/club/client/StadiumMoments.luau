--!strict
-- The stadium's special moments on its heads (ECLIPSE's rule, RaveRigCones.aimHeads; brief 46 items 51 and 80): from a
-- peak drop's lead through the ease after it every head aims by the moment's shape (ClubRave.momentAim) on the venue's own
-- floor, the shape the Beams' MomentRing of the floor's half and the aim MomentAir of the way up to the head's own height
-- (0: the floor, so the pools move across the crowd), in the cones' level (the lead's black, the moment's pulse, the ease's
-- looks) whatever the scene gives, at MomentPanSpeed. The aim is momentBlend of the way from the session's aim to the
-- shape's, the two taken as world points as ClubRig lerps them. Pure Luau, no Roblox API: every value is passed in. C, the
-- rave's cones values, stay as they are: ECLIPSE aims by them.
--   StadiumMoments.factor(manifest, C, beams, warn) -> number?
--     how much faster than the lap the circle turns the fastest-turning beam, over the venue's heads and floor
--     (ClubRave.momentFactor at the moment's ring of the floor's short half): VenueHeadLevels' deps.momentFactor. nil,
--     warned, with no floor
--   StadiumMoments.new(manifest, C, beams, warn) -> Moments?
--     the moments over manifest (its fixtures are the heads, head N's level the State's coneG[N]), C the rave's cones
--     values (ClubRave.params' cones), beams the venue's (VenueBeams.of): a frozen copy of C with the Beams' momentRing and
--     momentAir as its MomentRing and Air, made once here. Beams missing either keep C's two, warned. The floor is the one
--     manifest zone other zones name as their parent, its centre and plan halves in world studs. nil, warned, with no such
--     zone: the rig runs with no moments
--   StadiumMoments.write(m, s, frame) -> { FixtureIntent }?
--     s the heads' State this frame (VenueHeadLevels.state; nil under reduce motion, with no track or no grid). While
--     s has a moment, an intent for each of frame.heads[1 .. frame.headCount], in their order, in records m holds and
--     writes again each frame; frame.heads is left as it is. nil with no moment. A session intent with no aim gives the
--     shape's aim alone, warned once. Each pan is the session's plus the short way to the aim, moved a whole turn back
--     inside the head's pan limits when past them: the head turns the short way (StadiumHeads.shortWay), as ClubRig's
--     heads do, so the circle never winds up and the ease lands on the session's own pan
-- Allocation per frame: none. State: each handle's own; the module holds none.
-- Test: studio/club/tests/show/venue_head_levels.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumMoments. Mirror of studio/club/client/StadiumMoments.luau.
local Aim = require("./Show/Aim")
local ClubRave = require("./ClubRave")
local ClubWarn = require("./ClubWarn")
local ShowTypes = require("./Show/ShowTypes")
local VenueBeams = require("./VenueBeams")

type FixtureIntent = ShowTypes.FixtureIntent
type Fixture = ShowTypes.Fixture
type Manifest = ShowTypes.Manifest
type Zone = ShowTypes.Zone
type Vec3 = ShowTypes.Vec3
type Values = ClubRave.Values
type Beams = VenueBeams.Beams

local MODULE = "StadiumMoments"
local TURN = 2 * math.pi -- a full turn, in radians
local NO_FLOOR = "the manifest has no one zone that other zones name as their parent; the heads run no moments"
local NOT_IN_MANIFEST = "an intent names a fixture that isn't in the manifest; it keeps the session's intent"
local NO_SHARES = "the venue's Beams have no MomentRing or no MomentAir; its special moments keep the rave's"
local NO_AIM = "a session intent has no aim through a moment; the head takes the shape's aim alone"

-- a head: its fixture, its bearing round the floor's middle (a share of a turn, ClubRave.momentAim's a) and its speed
-- share in a moment (of its manifest limits)
type Place = { fixture: Fixture, around: number, speed: number }
-- the fields of a session frame read here (VenueShow.Frame has them)
export type Heads = { heads: { FixtureIntent }, headCount: number }
export type Moments = {
	cones: Values,
	floor: Zone,
	places: { Place },
	byId: { [string]: number },
	out: { FixtureIntent },
	-- the session's aim as a world point, written each use
	point: Vec3,
	warnOnce: ClubWarn.Warner,
}

local StadiumMoments = {}

-- the one zone other zones name as their parent, or nil
local function floorOf(manifest: Manifest): Zone?
	local parentId: string? = nil
	for _, z in manifest.zones do
		local parent = z.parentId
		if parent ~= nil and parentId ~= nil and parent ~= parentId then
			return nil
		end
		parentId = if parent ~= nil then parent else parentId
	end
	for _, z in manifest.zones do
		if z.id == parentId then
			return z
		end
	end
	return nil
end

-- the floor's plain height (its box's underside)
local function floorY(floor: Zone): number
	return floor.center.y - floor.halfExtents.y
end

-- C with the Beams' ring and air in place of its own, C itself (warned) when the Beams lack either
local function conesOf(C: Values, beams: Beams, warn: (message: string) -> ()): Values
	local ring, air = beams.momentRing, beams.momentAir
	if ring == nil or air == nil then
		warn(MODULE .. ": " .. NO_SHARES)
		return C
	end
	local cones = table.clone(C)
	cones.MomentRing, cones.Air = ring, air
	return table.freeze(cones)
end

function StadiumMoments.factor(manifest: Manifest, C: Values, beams: Beams, warn: (message: string) -> ()): number?
	local floor = floorOf(manifest)
	if floor == nil then
		warn(MODULE .. ": " .. NO_FLOOR)
		return nil
	end
	local cones = conesOf(C, beams, warn)
	local c, y = floor.center, floorY(floor)
	local heads: { ClubRave.Head } = {}
	for i, f in manifest.fixtures do
		local dx, dz = f.position.x - c.x, f.position.z - c.z
		heads[i] = { r = math.sqrt(dx * dx + dz * dz), drop = (1 - cones.Air) * (f.position.y - y) }
	end
	return ClubRave.momentFactor(cones.MomentRing * math.min(floor.halfExtents.x, floor.halfExtents.z), heads)
end

function StadiumMoments.new(manifest: Manifest, C: Values, beams: Beams, warn: (message: string) -> ()): Moments?
	local floor = floorOf(manifest)
	if floor == nil then
		warn(MODULE .. ": " .. NO_FLOOR)
		return nil
	end
	local places: { Place }, byId: { [string]: number }, out: { FixtureIntent } = {}, {}, {}
	for i, f in manifest.fixtures do
		local limits = f.limits
		local p = f.position
		places[i] = {
			fixture = f,
			around = (math.atan2(-(p.z - floor.center.z), p.x - floor.center.x) / TURN) % 1,
			speed = if limits ~= nil then math.rad(C.MomentPanSpeed) / limits.panVelocity else 1,
		}
		byId[f.id] = i
		out[i] = { fixtureId = f.id, intensity = 0, valid = true }
	end
	return {
		cones = conesOf(C, beams, warn),
		floor = floor,
		places = places,
		byId = byId,
		out = out,
		point = { x = 0, y = 0, z = 0 },
		warnOnce = ClubWarn.new(MODULE, warn),
	}
end

-- pan, moved a whole turn back inside the limits when past them
local function inLimits(pan: number, limits: ShowTypes.Limits?): number
	if limits == nil then
		return pan
	end
	if pan > limits.panMax then
		return pan - TURN
	elseif pan < limits.panMin then
		return pan + TURN
	end
	return pan
end

-- the head's aim into to: the shape's point, blend of the way from the session's (from) when that has an aim
local function aimInto(
	m: Moments,
	place: Place,
	from: FixtureIntent,
	to: FixtureIntent,
	shape: string,
	age: number,
	lap: number,
	blend: number
)
	local C, floor, fixture = m.cones, m.floor, place.fixture
	local half, L = floor.halfExtents, fixture.position
	local x, z = ClubRave.momentAim(C, shape, age, place.around, lap, half.x, half.z)
	local y = floorY(floor)
	local dx, dy, dz = floor.center.x + x - L.x, y + C.Air * (L.y - y) - L.y, floor.center.z + z - L.z
	local sessionPan, sessionTilt = from.pan, from.tilt
	local has = from.valid and sessionPan ~= nil and sessionTilt ~= nil
	if not has then
		m.warnOnce(NO_AIM, from.fixtureId)
	elseif blend < 1 and sessionPan ~= nil and sessionTilt ~= nil then
		local throw = math.sqrt(dx * dx + dy * dy + dz * dz)
		local q = Aim.worldPointInto(fixture, sessionPan, sessionTilt, throw, m.point)
		dx += (q.x - L.x - dx) * (1 - blend)
		dy += (q.y - L.y - dy) * (1 - blend)
		dz += (q.z - L.z - dz) * (1 - blend)
	end
	-- the point in the mount's frame (Aim.toLocal's R^T), then Aim's pan and tilt of it
	local r = fixture.rotation
	local lx = r.r00 * dx + r.r10 * dy + r.r20 * dz
	local ly = r.r01 * dx + r.r11 * dy + r.r21 * dz
	local lz = r.r02 * dx + r.r12 * dy + r.r22 * dz
	local horizontal = math.sqrt(lx * lx + lz * lz)
	to.tilt = math.atan2(ly, horizontal)
	if horizontal < Aim.SINGULAR_HORIZONTAL then
		-- straight down: the pan is free, the head keeps its own
		to.pan = nil
		return
	end
	local pan = math.atan2(lx, -lz)
	if has and sessionPan ~= nil then
		pan = sessionPan + Aim.wrapAngle(pan - sessionPan)
	end
	to.pan = inLimits(pan, fixture.limits)
end

function StadiumMoments.write(m: Moments, s: ClubRave.State?, frame: Heads): { FixtureIntent }?
	if s == nil then
		return nil
	end
	local blend: number?, shape: string?, age: number?, lap: number? =
		s.momentBlend, s.momentShape, s.momentAge, s.momentLap
	if blend == nil or shape == nil or age == nil or lap == nil then
		return nil
	end
	local coneG: { number } = s.coneG
	for i = 1, frame.headCount do
		local from = frame.heads[i]
		local n = m.byId[from.fixtureId]
		local to = m.out[i]
		to.fixtureId, to.color, to.beamWidth = from.fixtureId, from.color, from.beamWidth
		if n ~= nil then
			to.valid, to.reason = true, nil
			to.intensity, to.speed = coneG[n], m.places[n].speed
			aimInto(m, m.places[n], from, to, shape, age, lap, blend)
		else
			m.warnOnce(NOT_IN_MANIFEST, from.fixtureId)
			to.valid, to.reason, to.intensity, to.speed = from.valid, from.reason, from.intensity, from.speed
			to.pan, to.tilt = from.pan, from.tilt
		end
	end
	return m.out
end

return table.freeze(StadiumMoments)
