--!strict
-- The stadium's special moments on its heads (ECLIPSE's rule, RaveRigCones.aimHeads; brief 46 items 51 and 80): from a
-- peak drop's lead through the ease after it the lit heads aim by the moment's shape (ClubRave.momentAim) on the venue's own
-- floor, the shape the Beams' MomentRing of the floor's half and the aim MomentAir of the way up to the head's own height
-- (0: the floor, so the pools move across the crowd), in the cones' level (the lead's black, the moment's pulse, the ease's
-- looks) whatever the scene gives, at MomentPanSpeed. The aim is momentBlend of the way from the session's aim to the
-- shape's, the two taken as world points as ClubRig lerps them. Pure Luau, no Roblox API: every value is passed in. C, the
-- rave's cones values, stay as they are: ECLIPSE aims by them.
-- So the crowd sees a ring of separate pools, a moment lights the Beams' MomentPools heads: that many columns evenly round,
-- by their place on the ring (StadiumHeadCap.slots), each column's innermost head, as its throw to the shapes is the shortest.
-- On the circle and the eight each keeps its own bearing, so they stay even; on the fan, where a bearing and its mirror land
-- on one point, they spread evenly across the floor's width in the order they hang, east first. Every other head holds the
-- session's aim and its level times 1 - momentBlend: dark from the lead through the moment, back with the ease.
--   StadiumMoments.factor(manifest, C, beams, warn) -> number?
--     how much faster than the lap the circle turns the fastest-turning beam, over the venue's heads and floor
--     (ClubRave.momentFactor at the moment's ring of the floor's short half): VenueHeadLevels' deps.momentFactor. nil,
--     warned, with no floor
--   StadiumMoments.new(manifest, C, beams, warn) -> Moments?
--     the moments over manifest (its fixtures are the heads, head N's level the State's coneG[N]), C the rave's cones
--     values (ClubRave.params' cones), beams the venue's (VenueBeams.of): a frozen copy of C with the Beams' momentRing and
--     momentAir as its MomentRing and Air and its momentChain as its MomentChain, made once here. Beams missing the ring or
--     the air keep C's two, warned. The floor is the one manifest zone other zones name as their parent, its centre and plan
--     halves in world studs. nil, warned, with no such zone: the rig runs with no moments. Beams missing a pool value
--     (momentPools, momentPoolWidth, momentPatchT, momentPoolSteps, patchT) or a manifest with no ring heads: every head stays
--     lit and m.look is nil, warned. A count that isn't a whole share of the columns is warned, and rounds to the nearest
--   StadiumMoments.write(m, s, frame) -> { FixtureIntent }?
--     s the heads' State this frame (VenueHeadLevels.state; nil under reduce motion, with no track or no grid). While
--     s has a moment, an intent for each of frame.heads[1 .. frame.headCount], in their order, in records m holds and
--     writes again each frame; frame.heads is left as it is. nil with no moment. A session intent with no aim gives a lit head
--     the shape's aim alone, warned once. Each lit head's pan is the session's plus the short way to the aim, moved a whole
--     turn back inside the head's pan limits when past them: the head turns the short way (StadiumHeads.shortWay), as
--     ClubRig's heads do, so the circle never winds up and the ease lands on the session's own pan. It also writes m.look
--     (ConeShape.PoolLook, StadiumRig.render's look; nil with no pool values): the blend momentBlend in MomentPoolSteps steps,
--     the width MomentPoolWidth and the strength that blend of the way from the Beams' PatchT to MomentPatchT, so a pool
--     returns to the ordinary at the ease's end. In the lead, the only other way in, every head is dark
-- Allocation per frame: none. State: each handle's own; the module holds none.
-- Test: studio/club/tests/show/venue_head_levels.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumMoments. Mirror of studio/club/client/StadiumMoments.luau.
local Aim = require("./Show/Aim")
local ClubRave = require("./ClubRave")
local ClubWarn = require("./ClubWarn")
local ConeShape = require("./ConeShape")
local ShowTypes = require("./Show/ShowTypes")
local StadiumHeadCap = require("./StadiumHeadCap")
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
local INNERMOST = 1 -- a column's innermost head's ring (StadiumHeadCap.Slot.ring)
local NO_FLOOR = "the manifest has no one zone that other zones name as their parent; the heads run no moments"
local NOT_IN_MANIFEST = "an intent names a fixture that isn't in the manifest; it keeps the session's intent"
local NO_SHARES = "the venue's Beams have no MomentRing or no MomentAir; its special moments keep the rave's"
local NO_AIM = "a session intent has no aim through a moment; the head takes the shape's aim alone"
local NO_POOLS =
	"the venue's Beams lack a moment pool value; its special moments keep every head lit and the ordinary pools"
local NO_RING = "the manifest has no ring heads; its special moments keep every head lit and the ordinary pools"
local NOT_EVEN =
	"the Beams' MomentPools isn't a whole share of the ring's columns; its pools aren't quite evenly spaced"

-- a head: its fixture, its bearing round the floor's middle (a share of a turn, ClubRave.momentAim's a), the bearing it takes
-- on the fan, its speed share in a moment (of its manifest limits) and whether a moment keeps it lit
type Place = { fixture: Fixture, around: number, fan: number, speed: number, lit: boolean }
-- the fields of a session frame read here (VenueShow.Frame has them)
export type Heads = { heads: { FixtureIntent }, headCount: number }
export type Moments = {
	cones: Values,
	floor: Zone,
	places: { Place },
	byId: { [string]: number },
	out: { FixtureIntent },
	-- how a moment shows its pools, written each frame (nil: the ordinary pools), the steps its blend moves in and the
	-- strengths it blends between
	look: ConeShape.PoolLook?,
	lookSteps: number,
	patchT: number,
	momentT: number,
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
	local chain = beams.momentChain
	if chain ~= nil then
		cones.MomentChain = chain
	end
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

-- the fixtures a moment keeps lit, by index: count columns evenly round, each one's innermost head; nil, warned, with none
local function litOf(fixtures: { Fixture }, count: number, warn: (message: string) -> ()): { [number]: boolean }?
	local slots = StadiumHeadCap.slots(fixtures)
	if #slots == 0 then
		warn(MODULE .. ": " .. NO_RING)
		return nil
	end
	local columns = slots[#slots].column
	if columns % count ~= 0 then
		warn(MODULE .. ": " .. NOT_EVEN)
	end
	local inner: { [number]: number } = {}
	for _, slot in slots do
		if slot.ring == INNERMOST then
			inner[slot.column] = slot.index
		end
	end
	local lit: { [number]: boolean } = {}
	for k = 0, count - 1 do
		lit[inner[1 + math.floor(k * columns / count)]] = true
	end
	return lit
end

-- the lit heads' bearings on the fan, by index: each aims across the floor at an even share of its width, in the order they
-- hang from east to west, so they never land on one point and their beams don't cross
local function fanOf(fixtures: { Fixture }, lit: { [number]: boolean }): { [number]: number }
	local order: { number } = {}
	for i in lit do
		table.insert(order, i)
	end
	table.sort(order, function(a: number, b: number): boolean
		local pa, pb = fixtures[a].position, fixtures[b].position
		if pa.x ~= pb.x then
			return pa.x > pb.x
		end
		return fixtures[a].id < fixtures[b].id
	end)
	local fan: { [number]: number } = {}
	for k, i in order do
		local across = if #order > 1 then 1 - 2 * (k - 1) / (#order - 1) else 0
		fan[i] = math.acos(across) / TURN
	end
	return fan
end

function StadiumMoments.new(manifest: Manifest, C: Values, beams: Beams, warn: (message: string) -> ()): Moments?
	local floor = floorOf(manifest)
	if floor == nil then
		warn(MODULE .. ": " .. NO_FLOOR)
		return nil
	end
	local count, width, momentT, steps, patchT =
		beams.momentPools, beams.momentPoolWidth, beams.momentPatchT, beams.momentPoolSteps, beams.patchT
	local full = count ~= nil and width ~= nil and momentT ~= nil and steps ~= nil and patchT ~= nil
	if not full then
		warn(MODULE .. ": " .. NO_POOLS)
	end
	local lit = if full and count ~= nil then litOf(manifest.fixtures, count, warn) else nil
	local fan = if lit ~= nil then fanOf(manifest.fixtures, lit) else nil
	local places: { Place }, byId: { [string]: number }, out: { FixtureIntent } = {}, {}, {}
	for i, f in manifest.fixtures do
		local limits = f.limits
		local p = f.position
		local around = (math.atan2(-(p.z - floor.center.z), p.x - floor.center.x) / TURN) % 1
		local onFan = if fan ~= nil then fan[i] else nil
		places[i] = {
			fixture = f,
			around = around,
			fan = if onFan ~= nil then onFan else around,
			speed = if limits ~= nil then math.rad(C.MomentPanSpeed) / limits.panVelocity else 1,
			lit = lit == nil or lit[i] == true,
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
		look = if lit ~= nil
				and width ~= nil
				and patchT ~= nil
			then { blend = 0, width = width, patchT = patchT }
			else nil,
		lookSteps = if steps ~= nil then steps else 1,
		patchT = if patchT ~= nil then patchT else 0,
		momentT = if momentT ~= nil then momentT else 0,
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
	local around = if shape == ClubRave.FAN then place.fan else place.around
	local x, z = ClubRave.momentAim(C, shape, age, around, lap, half.x, half.z)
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

-- to as from, its level times share
local function hold(from: FixtureIntent, to: FixtureIntent, share: number)
	to.valid, to.reason, to.intensity, to.speed = from.valid, from.reason, from.intensity * share, from.speed
	to.pan, to.tilt = from.pan, from.tilt
end

-- how the moment shows its pools at blend: its blend in look's steps, so a strength's transparencies are made once
local function lookInto(m: Moments, blend: number)
	local look = m.look
	if look ~= nil then
		local stepped = math.round(blend * m.lookSteps) / m.lookSteps
		look.blend, look.patchT = stepped, m.patchT * (1 - stepped) + m.momentT * stepped
	end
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
	lookInto(m, blend)
	local coneG: { number } = s.coneG
	for i = 1, frame.headCount do
		local from = frame.heads[i]
		local n = m.byId[from.fixtureId]
		local to = m.out[i]
		to.fixtureId, to.color, to.beamWidth = from.fixtureId, from.color, from.beamWidth
		local place = if n ~= nil then m.places[n] else nil
		if n ~= nil and place ~= nil and place.lit then
			to.valid, to.reason = true, nil
			to.intensity, to.speed = coneG[n], place.speed
			aimInto(m, place, from, to, shape, age, lap, blend)
		elseif place ~= nil then
			hold(from, to, 1 - blend)
		else
			m.warnOnce(NOT_IN_MANIFEST, from.fixtureId)
			hold(from, to, 1)
		end
	end
	return m.out
end

return table.freeze(StadiumMoments)
