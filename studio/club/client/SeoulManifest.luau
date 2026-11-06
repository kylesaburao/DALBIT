--!strict
-- The Seoul 2100 stadium's (한마당 CONVERGENCE) moving heads as the show core's manifest (brief 42; the venue contract,
-- docs/detail-notes/show-control/venues.md v1.2; docs/detail-notes/seoul/production.md "Client data" and "The manifest
-- builder"), built from the venue's generated client data SeoulShowPlan, never from loaded Instances (invariant I02).
-- Pure Luau, no Roblox API: the runner passes the module the venue entry's Plan field names in as `plan`.
--   SeoulManifest.build(plan, kit) -> ShowTypes.Manifest
--     fixtures: the Production.Fixtures rows whose Family is Names.Family.Head, in the rows' order; every other family
--     stays in the data (b1: room families reach the core through the venue's Room module). Each:
--       id          the row's Id (stable for the venue's life)
--       bindingKey  the row's BindingKey (the built fixture model's Name)
--       zoneId      the row's Zone
--       position    the row's Position (the tilt axis, the aim origin) in world studs: X = plan x,
--                   Y = Root.z + plan z, Z = -plan y
--       rotation    Kit.yaw(row.Yaw) as a row-major Mat3: mount-local +X at plan angle Yaw, +Y up, -Z at plan angle
--                   Yaw + 90 (EclipseManifest's mount convention); the data writes Yaw so that -Z is a ring head's
--                   inward normal (Yaw = Azimuth + 90, Azimuth counter-clockwise from plan +x) and a pylon head's
--                   facing toward the stadium centre
--       limits      Production.HeadLimits (one set for every head), each fixture its own copy; no jerk cap
--       rest        Production.HeadRest
--       phase       its place round its zone in cycles, (k - 1) / n: the zone's n heads ordered by Azimuth, ties by Id
--       coordinate  ringPhase = Azimuth / 360 for the heads whose Group is Names.Group.Ring; none for the others
--       tags        its Group
--       capabilities intensity, colour, aim and beam width (ShowNames.Capability)
--       footprint   for the heads whose Group is Names.Group.Ring, so each lights its own floor area in every scene;
--                   none for the others, which keep the whole floor. pivot is the parent zone's Center; scale is the
--                   larger plan half of the head's own zone row over the larger plan half of that row's parent; centre
--                   is the head's floor point moved a quarter turn counter-clockwise of its Azimuth by LEAN_SHARE of the
--                   area's half width (the own row's larger plan half), the same way round for every head: a pinwheel
--                   that keeps each ring's radial band, never crosses the middle, and never aims the area's middle
--                   straight down, where a pan swing wouldn't move the beam. A ring head whose zone row or its parent is
--                   missing is an error
--     zones: the Production.Zones rows a head names plus their ParentId chains, in the rows' order, in world studs
--     (Center as a position; HalfExtents' plan z is world Y and plan y world Z; FocusHeight unchanged). The rows carry
--     sentinels, never nil: ParentId NO_PARENT is no parent and FocusHeight FOCUS_AT_CENTRE is the centre's height, each
--     emitted as nil. A pylon head whose Zone names no row is still emitted, so Show/Manifest.validate rejects the manifest
--     (invalid_input).
--     units: ShowNames.Unit at Root.mPerStud metres; venueId Names.Venue; revision Root.version (the plan's hex hash)
--     read as a base-16 number, an error when it isn't one; schemaVersion ShowNames.SchemaVersion.
--   `kit` is the venue contract's second argument; the stadium's manifest reads no Kit value today.
-- Values: SeoulShowPlan (its exported type is PlanInput) Root (z, mPerStud, version) and Production (Names, Fixtures, Zones, HeadLimits, HeadRest);
-- names from Show/ShowNames. An unknown zone Topology is an error.
-- Test: studio/club/tests/show/seoul_manifest.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.SeoulManifest. Mirror of studio/club/client/SeoulManifest.luau.
local ShowTypes = require("./Show/ShowTypes")
local ShowNames = require("./Show/ShowNames")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Footprint = ShowTypes.Footprint
type Zone = ShowTypes.Zone
type Limits = ShowTypes.Limits
type Manifest = ShowTypes.Manifest

local MODULE = "SeoulManifest"
local TURN_DEG = 360 -- degrees in a turn: Azimuth / TURN_DEG is the ring phase in cycles
local LEAN_SHARE = 1 / 4 -- how far round the ring a head's floor area sits off its floor point, in shares of its half width
local VERSION_BASE = 16 -- Root.version is a hex digest (seoul_plan.py's version_of)
-- a Zones row's ParentId when it has no parent; mirrors studio/context/seoul_production_client.py's NO_PARENT
local NO_PARENT = ""
-- a Zones row's FocusHeight when its patterns aim at the centre's height; mirrors seoul_production_client.py's
-- FOCUS_AT_CENTRE
local FOCUS_AT_CENTRE = 0

-- the generated data's type (ReplicatedStorage.DalbitShared.SeoulShowPlan's exported SeoulShowPlan, the type of the
-- table it returns), named through typeof so the type is read and the module is never loaded here
export type PlanInput = typeof(require("../DalbitShared/SeoulShowPlan"))
-- one Production.Fixtures row and one Production.Zones row, as the generated type has them
export type FixtureRow = typeof(require("../DalbitShared/SeoulShowPlan").Production.Fixtures[1])
export type ZoneRow = typeof(require("../DalbitShared/SeoulShowPlan").Production.Zones[1])

local SeoulManifest = {}

-- a plan point to world studs
local function world(plan: PlanInput, p: Vec3): Vec3
	return { x = p.x, y = plan.Root.z + p.z, z = -p.y }
end

-- Kit.yaw(deg) = CFrame.Angles(0, rad(deg), 0) as a row-major Mat3
local function yawMat(deg: number): Mat3
	local c, s = math.cos(math.rad(deg)), math.sin(math.rad(deg))
	return { r00 = c, r01 = 0, r02 = s, r10 = 0, r11 = 1, r12 = 0, r20 = -s, r21 = 0, r22 = c }
end

-- a row's Topology as the core's: the ShowNames.Topology value it names
local function topology(row: ZoneRow): ShowTypes.Topology
	local T, v = ShowNames.Topology, row.Topology
	if v == T.Ring then
		return T.Ring
	elseif v == T.Path then
		return T.Path
	elseif v == T.Surface then
		return T.Surface
	elseif v == T.Volume then
		return T.Volume
	elseif v == T.Graph then
		return T.Graph
	end
	error(string.format("%s: zone %s has an unknown Topology %s", MODULE, row.Id, v))
end

-- a row's parent zone id, nil for NO_PARENT
local function parentOf(row: ZoneRow): string?
	return if row.ParentId == NO_PARENT then nil else row.ParentId
end

local function zone(plan: PlanInput, row: ZoneRow): Zone
	local h = row.HalfExtents
	return {
		id = row.Id,
		parentId = parentOf(row),
		center = world(plan, row.Center),
		halfExtents = { x = h.x, y = h.z, z = h.y },
		topology = topology(row),
		focusHeight = if row.FocusHeight == FOCUS_AT_CENTRE then nil else row.FocusHeight,
	}
end

local function limits(plan: PlanInput): Limits
	local l = plan.Production.HeadLimits
	return {
		panMin = l.PanMin,
		panMax = l.PanMax,
		tiltMin = l.TiltMin,
		tiltMax = l.TiltMax,
		panVelocity = l.PanVelocity,
		tiltVelocity = l.TiltVelocity,
		panAcceleration = l.PanAcceleration,
		tiltAcceleration = l.TiltAcceleration,
	}
end

-- the head rows, in the rows' order
local function heads(plan: PlanInput): { FixtureRow }
	local out: { FixtureRow } = {}
	local head = plan.Production.Names.Family.Head
	for _, row in plan.Production.Fixtures do
		if row.Family == head then
			table.insert(out, row)
		end
	end
	return out
end

-- each head's phase in cycles by Id: its place round its zone (by Azimuth, ties by Id) over the zone's head count
local function phases(rows: { FixtureRow }): { [string]: number }
	local byZone: { [string]: { FixtureRow } } = {}
	for _, row in rows do
		local list = byZone[row.Zone]
		if list == nil then
			list = {}
			byZone[row.Zone] = list
		end
		table.insert(list, row)
	end
	local out: { [string]: number } = {}
	for _, list in byZone do
		table.sort(list, function(a: FixtureRow, b: FixtureRow): boolean
			if a.Azimuth ~= b.Azimuth then
				return a.Azimuth < b.Azimuth
			end
			return a.Id < b.Id
		end)
		for k, row in list do
			out[row.Id] = (k - 1) / #list
		end
	end
	return out
end

-- every Zones row by its Id
local function zoneRows(plan: PlanInput): { [string]: ZoneRow }
	local byId: { [string]: ZoneRow } = {}
	for _, row in plan.Production.Zones do
		byId[row.Id] = row
	end
	return byId
end

-- a ZoneRow's larger plan half extent
local function longHalf(row: ZoneRow): number
	return math.max(row.HalfExtents.x, row.HalfExtents.y)
end

-- a ring head's own floor area (the header's rule)
local function footprintOf(plan: PlanInput, row: FixtureRow, byId: { [string]: ZoneRow }): Footprint
	local own = byId[row.Zone]
	if own == nil then
		error(string.format("%s: ring head %s names no zone row %s", MODULE, row.Id, row.Zone))
	end
	local parent = byId[own.ParentId]
	if parent == nil then
		error(string.format("%s: zone %s has no parent row %s", MODULE, own.Id, own.ParentId))
	end
	local half = longHalf(own)
	local lean = half * LEAN_SHARE
	local azimuth = math.rad(row.Azimuth)
	local pivot = world(plan, parent.Center)
	-- counter-clockwise in plan: Azimuth's unit (cos, sin) turned a quarter, (-sin, cos)
	return {
		pivot = pivot,
		centre = world(plan, {
			x = row.Position.x - lean * math.sin(azimuth),
			y = row.Position.y + lean * math.cos(azimuth),
			z = parent.Center.z,
		}),
		scale = half / longHalf(parent),
	}
end

local function fixture(
	plan: PlanInput,
	row: FixtureRow,
	phase: number,
	lim: Limits,
	byId: { [string]: ZoneRow }
): Fixture
	local names = plan.Production.Names
	local rest = plan.Production.HeadRest
	local cap = ShowNames.Capability
	return {
		id = row.Id,
		family = ShowNames.Family.MovingHead,
		zoneId = row.Zone,
		bindingKey = row.BindingKey,
		position = world(plan, row.Position),
		-- Kit.yaw(Yaw): -Z a quarter turn counter-clockwise of +X in plan
		rotation = yawMat(row.Yaw),
		capabilities = { cap.Intensity, cap.Color, cap.Aim, cap.BeamWidth },
		tags = { row.Group },
		coordinate = if row.Group == names.Group.Ring then { ringPhase = (row.Azimuth % TURN_DEG) / TURN_DEG } else {},
		phase = phase,
		-- each fixture its own copy, so a caller's edit of one never reaches another
		limits = table.clone(lim),
		rest = { pan = rest.Pan, tilt = rest.Tilt },
		footprint = if row.Group == names.Group.Ring then footprintOf(plan, row, byId) else nil,
	}
end

-- the zone rows the heads name, closed over their ParentId chains, in the rows' order
local function zones(plan: PlanInput, rows: { FixtureRow }, byId: { [string]: ZoneRow }): { Zone }
	local wanted: { [string]: boolean } = {}
	for _, row in rows do
		local id: string? = row.Zone
		while id ~= nil and wanted[id] == nil do
			wanted[id] = true
			local z = byId[id]
			id = if z ~= nil then parentOf(z) else nil
		end
	end
	local out: { Zone } = {}
	for _, row in plan.Production.Zones do
		if wanted[row.Id] ~= nil then
			table.insert(out, zone(plan, row))
		end
	end
	return out
end

-- the manifest's revision: Root.version, the generator's hex hash of the plan, as a number
local function revision(plan: PlanInput): number
	local n = tonumber(plan.Root.version, VERSION_BASE)
	if n == nil then
		error(string.format("%s: Root.version %s is not a base-%d number", MODULE, plan.Root.version, VERSION_BASE))
	end
	return n
end

function SeoulManifest.build(plan: PlanInput, _kit: unknown): Manifest
	local rows = heads(plan)
	local phase = phases(rows)
	local lim = limits(plan)
	local byId = zoneRows(plan)
	local fixtures: { Fixture } = {}
	for _, row in rows do
		table.insert(fixtures, fixture(plan, row, phase[row.Id], lim, byId))
	end
	return {
		schemaVersion = ShowNames.SchemaVersion,
		venueId = plan.Production.Names.Venue,
		revision = revision(plan),
		units = { name = ShowNames.Unit, metersPerUnit = plan.Root.mPerStud },
		fixtures = fixtures,
		zones = zones(plan, rows, byId),
	}
end

return table.freeze(SeoulManifest)
