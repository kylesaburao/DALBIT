--!strict
-- Offline tests for the Seoul 2100 stadium's moving-head manifest (studio/club/client/SeoulManifest.luau) on a
-- hand-written SeoulShowPlan (the client data shape of docs/detail-notes/seoul/production.md): 48 ring heads over six
-- sectors, three pylons of three heads, non-head rows the manifest skips, the zones, HeadLimits and HeadRest. It checks
-- that Show/Manifest.validate passes; only heads are emitted; ids, binding keys, zone ids and ring phases are the data's;
-- positions follow the plan-to-world mapping; every mount is a rotation whose -Z faces the stadium centre; the zones are
-- the referenced rows and their parents, with the plan's height as world Y; the rows' NO_PARENT and FOCUS_AT_CENTRE
-- sentinels become nil; the phases; limits and rest; the output is deterministic and independent of the rows' order; a
-- head naming an unknown zone fails validate with Show/Manifest's reason. Run from the repo root:
--     luau studio/club/tests/show/seoul_manifest.luau
-- It prints a FAIL line per failing test and ends with one DONE line of totals; it exits with an error when a test
-- fails. The plan is the test's own, so the expectations don't move when the stadium is tuned.
local SeoulManifest = require("../../client/SeoulManifest")
local Manifest = require("../../client/Show/Manifest")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type ManifestT = ShowTypes.Manifest
type PlanInput = SeoulManifest.PlanInput
type FixtureRow = SeoulManifest.FixtureRow
type ZoneRow = SeoulManifest.ZoneRow
type PlanVec = SeoulManifest.PlanVec

local TOL = 1e-9

------------------------------------------------------------------ the mock SeoulShowPlan
local GROUND_Z = 12.5 -- Root.z: the street's world height
local M_PER_STUD = 0.28
local VERSION = 7
local RING_R = 150 -- the ring heads' plan radius about the stadium centre (plan origin)
local RING_Z = 60
local RING_HEADS = 48
local SECTORS = 6
local SECTOR_DEG = 360 / SECTORS
local PYLONS = { 30, 150, 270 } -- each pylon's azimuth
local PYLON_R = 200
local PYLON_SPREAD = 4 -- a pylon's heads sit at -SPREAD, 0 and +SPREAD along its tangent
local PYLON_Z = { 40, 45, 50 }
local FLOOR_HALF = 220
local LIMITS = {
	PanMin = -1.5 * math.pi,
	PanMax = 1.5 * math.pi,
	TiltMin = -math.pi / 2,
	TiltMax = math.pi / 6,
	PanVelocity = 3,
	TiltVelocity = 2,
	PanAcceleration = 8,
	TiltAcceleration = 6,
}
local REST = { Pan = 0, Tilt = -math.pi / 2 }

-- the generator's names, each written once here: the ones the manifest reads (Production.Names' shape as PlanInput
-- types it) and the others the mock uses, which the manifest never reads (zone ids come from the rows)
local NAMES: SeoulManifest.PlanNames = { Venue = "hanmadang", Family = { Head = "head" }, Group = { Ring = "ring" } }
local OTHER = {
	Family = { Laser = "laser", Speaker = "speaker", Wash = "wash" },
	Group = { Pylon = "pylon", Drum = "drum" },
	Zone = { Floor = "floor", Ring = "ring", SectorPrefix = "sector.", PylonPrefix = "pylon." },
}
-- the core's topologies as the generator writes them: plain strings
-- the generator's "none" sentinels in a Zones row (seoul_production_client.py's NO_PARENT and FOCUS_AT_CENTRE)
local NO_PARENT = ""
local FOCUS_AT_CENTRE = 0
local PYLON_FOCUS = 4 -- pylon 1's FocusHeight; the other pylons aim at their centre's height
local SURFACE: string = ShowNames.Topology.Surface
local RING: string = ShowNames.Topology.Ring
local VOLUME: string = ShowNames.Topology.Volume

local function pv(x: number, y: number, z: number): PlanVec
	return { x = x, y = y, z = z }
end

local function azimuthOf(x: number, y: number): number
	return math.deg(math.atan2(y, x)) % 360
end

local function sectorZone(n: number): string
	return OTHER.Zone.SectorPrefix .. n
end
local function pylonZone(n: number): string
	return OTHER.Zone.PylonPrefix .. n
end

local function head(id: string, key: string, group: string, p: PlanVec, zoneId: string): FixtureRow
	-- the mount's yaw: +X along the tangent, so -Z faces the centre (SeoulManifest's header)
	local az = azimuthOf(p.x, p.y)
	return {
		Id = id,
		Family = NAMES.Family.Head,
		Group = group,
		Position = p,
		Yaw = (az + 90) % 360,
		Azimuth = az,
		BindingKey = key,
		Zone = zoneId,
	}
end

local function fixtureRows(): { FixtureRow }
	local rows: { FixtureRow } = {}
	local n = 0
	for k = 1, RING_HEADS do
		local az = (k - 0.5) * 360 / RING_HEADS
		local sector = math.floor(az / SECTOR_DEG) + 1
		local p = pv(RING_R * math.cos(math.rad(az)), RING_R * math.sin(math.rad(az)), RING_Z)
		n += 1
		table.insert(
			rows,
			head(string.format("ring.mh.%02d", k), "Head_" .. n, NAMES.Group.Ring, p, sectorZone(sector))
		)
		if k % 16 == 0 then -- non-head rows between the heads: a ring laser and a ring speaker
			local laser = head("ring.laser." .. k, "Laser_" .. k, NAMES.Group.Ring, p, pylonZone(99))
			laser.Family = OTHER.Family.Laser
			table.insert(rows, laser)
			local speaker = head("ring.pa." .. k, "Speaker_" .. k, NAMES.Group.Ring, p, OTHER.Zone.Ring)
			speaker.Family = OTHER.Family.Speaker
			table.insert(rows, speaker)
		end
	end
	for i, paz in PYLONS do
		local c, s = math.cos(math.rad(paz)), math.sin(math.rad(paz))
		for j, z in PYLON_Z do
			local along = (j - 2) * PYLON_SPREAD
			local p = pv(PYLON_R * c - along * s, PYLON_R * s + along * c, z)
			n += 1
			table.insert(
				rows,
				head(string.format("pylon.%d.mh.%d", i, j), "Head_" .. n, OTHER.Group.Pylon, p, pylonZone(i))
			)
		end
	end
	local wash = head("s3.drum_wash.001", "Wash_1", OTHER.Group.Drum, pv(230, 0, 20), OTHER.Zone.Floor)
	wash.Family = OTHER.Family.Wash
	table.insert(rows, wash)
	return rows
end

local function zoneRows(): { ZoneRow }
	local rows: { ZoneRow } = {
		{
			Id = OTHER.Zone.Floor,
			Topology = SURFACE,
			Center = pv(0, 0, 0),
			HalfExtents = pv(FLOOR_HALF, FLOOR_HALF, 0),
			FocusHeight = FOCUS_AT_CENTRE,
			ParentId = NO_PARENT,
		},
		{
			Id = OTHER.Zone.Ring,
			Topology = RING,
			Center = pv(0, 0, RING_Z),
			HalfExtents = pv(RING_R, RING_R, 0),
			FocusHeight = FOCUS_AT_CENTRE,
			ParentId = NO_PARENT,
		},
	}
	for n = 1, SECTORS do
		local mid = math.rad((n - 0.5) * SECTOR_DEG)
		table.insert(rows, {
			Id = sectorZone(n),
			Topology = SURFACE,
			Center = pv(100 * math.cos(mid), 100 * math.sin(mid), 0),
			HalfExtents = pv(60, 50, 0),
			FocusHeight = FOCUS_AT_CENTRE,
			ParentId = OTHER.Zone.Floor,
		})
	end
	for i, paz in PYLONS do
		local c, s = math.cos(math.rad(paz)), math.sin(math.rad(paz))
		table.insert(rows, {
			Id = pylonZone(i),
			Topology = VOLUME,
			Center = pv(160 * c, 160 * s, 6),
			HalfExtents = pv(20, 12, 8), -- distinct per axis: catches a swapped plan y and z
			FocusHeight = if i == 1 then PYLON_FOCUS else FOCUS_AT_CENTRE,
			ParentId = NO_PARENT,
		})
	end
	return rows
end

local function mockPlan(): PlanInput
	return {
		Root = { z = GROUND_Z, mPerStud = M_PER_STUD, version = VERSION },
		Production = {
			Names = NAMES,
			Fixtures = fixtureRows(),
			Zones = zoneRows(),
			HeadLimits = LIMITS,
			HeadRest = REST,
		},
	}
end

------------------------------------------------------------------ harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(string.format("%s: expected %.12f, got %.12f", what, b, a), 2)
	end
end

local function nearV(a: Vec3, b: Vec3, what: string)
	near(a.x, b.x, what .. ".x")
	near(a.y, b.y, what .. ".y")
	near(a.z, b.z, what .. ".z")
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

-- a deep comparison of two plain values: tables by their keys and values
local function same(a: unknown, b: unknown, path: string)
	if type(a) == "table" and type(b) == "table" then
		for k, v in a :: { [unknown]: unknown } do
			same(v, (b :: { [unknown]: unknown })[k], path .. "." .. tostring(k))
		end
		for k in b :: { [unknown]: unknown } do
			if (a :: { [unknown]: unknown })[k] == nil then
				error(path .. "." .. tostring(k) .. ": missing", 2)
			end
		end
		return
	end
	eq(a, b, path)
end

local function worldOf(p: PlanVec): Vec3
	return { x = p.x, y = GROUND_Z + p.z, z = -p.y }
end

local function rowsById(plan: PlanInput): { [string]: FixtureRow }
	local out: { [string]: FixtureRow } = {}
	for _, row in plan.Production.Fixtures do
		out[row.Id] = row
	end
	return out
end

local function zoneById(m: ManifestT): { [string]: Zone }
	local out: { [string]: Zone } = {}
	for _, z in m.zones do
		out[z.id] = z
	end
	return out
end

local plan = mockPlan()
local manifest = SeoulManifest.build(plan, nil)
local rows = rowsById(plan)
local headCount = RING_HEADS + #PYLONS * #PYLON_Z

------------------------------------------------------------------ tests
test("Manifest.validate passes; the manifest's own fields", function()
	local outcome = Manifest.validate(manifest)
	local problem = Manifest.check(manifest)
	assert(outcome.ok, "validate: " .. (if problem ~= nil then problem.reason .. " " .. problem.subject else "?"))
	eq(manifest.schemaVersion, ShowNames.SchemaVersion, "schemaVersion")
	eq(manifest.venueId, NAMES.Venue, "venueId")
	eq(manifest.revision, VERSION, "revision")
	eq(manifest.units.name, ShowNames.Unit, "units.name")
	eq(manifest.units.metersPerUnit, M_PER_STUD, "units.metersPerUnit")
end)

test("only the heads, in the rows' order, as moving heads with the data's ids, keys and zones", function()
	eq(#manifest.fixtures, headCount, "fixtures")
	local order: { string } = {}
	for _, row in plan.Production.Fixtures do
		if row.Family == NAMES.Family.Head then
			table.insert(order, row.Id)
		end
	end
	for k, f in manifest.fixtures do
		local row = rows[f.id]
		assert(row ~= nil, "no row " .. f.id)
		eq(f.id, order[k], "order " .. k)
		eq(row.Family, NAMES.Family.Head, f.id .. " family row")
		eq(f.family, ShowNames.Family.MovingHead, f.id .. " family")
		eq(f.bindingKey, row.BindingKey, f.id .. " bindingKey")
		eq(f.zoneId, row.Zone, f.id .. " zoneId")
		eq(#f.tags, 1, f.id .. " tags")
		eq(f.tags[1], row.Group, f.id .. " tag")
		for _, cap in { ShowNames.Capability.Intensity, ShowNames.Capability.Color, ShowNames.Capability.Aim } do
			assert(table.find(f.capabilities, cap) ~= nil, f.id .. ": no " .. cap)
		end
		assert(table.find(f.capabilities, ShowNames.Capability.BeamWidth) ~= nil, f.id .. ": no beam width")
	end
end)

test("ring heads carry ringPhase = Azimuth / 360; pylon heads none", function()
	local ring = 0
	for _, f in manifest.fixtures do
		local row = rows[f.id]
		local phase = f.coordinate.ringPhase
		if row.Group == NAMES.Group.Ring then
			ring += 1
			assert(phase ~= nil, f.id .. ": no ringPhase")
			near(phase, row.Azimuth / 360, f.id .. " ringPhase")
			assert(phase >= 0 and phase < 1, f.id .. ": ringPhase outside [0, 1)")
		else
			eq(phase, nil, f.id .. " ringPhase")
		end
	end
	eq(ring, RING_HEADS, "ring heads")
end)

test("positions in world studs: X = plan x, Y = Root.z + plan z, Z = -plan y", function()
	for _, f in manifest.fixtures do
		nearV(f.position, worldOf(rows[f.id].Position), f.id .. " position")
	end
end)

test("every rotation orthonormal with det +1, -Z facing the centre, +Y up", function()
	for _, f in manifest.fixtures do
		local r = f.rotation
		local cols = {
			{ x = r.r00, y = r.r10, z = r.r20 },
			{ x = r.r01, y = r.r11, z = r.r21 },
			{ x = r.r02, y = r.r12, z = r.r22 },
		}
		for i = 1, 3 do
			for j = 1, 3 do
				local dot = cols[i].x * cols[j].x + cols[i].y * cols[j].y + cols[i].z * cols[j].z
				near(dot, if i == j then 1 else 0, f.id .. " R^T R")
			end
		end
		local det = r.r00 * (r.r11 * r.r22 - r.r12 * r.r21)
			- r.r01 * (r.r10 * r.r22 - r.r12 * r.r20)
			+ r.r02 * (r.r10 * r.r21 - r.r11 * r.r20)
		near(det, 1, f.id .. " det")
		nearV(cols[2], { x = 0, y = 1, z = 0 }, f.id .. " +Y")
		-- -Z (minus column 2) against the horizontal direction from the head to the stadium centre (plan origin)
		local p = f.position
		local len = math.sqrt(p.x * p.x + p.z * p.z)
		nearV({ x = -r.r02, y = -r.r12, z = -r.r22 }, { x = -p.x / len, y = 0, z = -p.z / len }, f.id .. " -Z inward")
	end
end)

test("zones: the referenced rows and their parents, in world studs", function()
	local zones = zoneById(manifest)
	local want = { OTHER.Zone.Floor }
	for n = 1, SECTORS do
		table.insert(want, sectorZone(n))
	end
	for i = 1, #PYLONS do
		table.insert(want, pylonZone(i))
	end
	eq(#manifest.zones, #want, "zones")
	for k, id in want do
		eq(manifest.zones[k].id, id, "zone order " .. k)
	end
	assert(zones[OTHER.Zone.Ring] == nil, "the ring zone is named by no head")
	assert(zones[pylonZone(99)] == nil, "a laser's zone was emitted")
	for _, row in plan.Production.Zones do
		local z = zones[row.Id]
		if z ~= nil then
			nearV(z.center, worldOf(row.Center), row.Id .. " center")
			local h = row.HalfExtents
			nearV(z.halfExtents, { x = h.x, y = h.z, z = h.y }, row.Id .. " halfExtents")
			eq(z.topology, row.Topology, row.Id .. " topology")
			eq(z.parentId, if row.ParentId == NO_PARENT then nil else row.ParentId, row.Id .. " parentId")
			eq(z.focusHeight, if row.FocusHeight == FOCUS_AT_CENTRE then nil else row.FocusHeight, row.Id .. " focus")
		end
	end
end)

test("the sentinels: NO_PARENT and FOCUS_AT_CENTRE become nil", function()
	local zones = zoneById(manifest)
	eq(zones[OTHER.Zone.Floor].parentId, nil, "the parentless floor's parentId")
	eq(zones[OTHER.Zone.Floor].focusHeight, nil, "the floor's focus at its centre")
	eq(zones[sectorZone(1)].parentId, OTHER.Zone.Floor, "a sector's parentId")
	eq(zones[pylonZone(1)].focusHeight, PYLON_FOCUS, "pylon 1's focusHeight")
	eq(zones[pylonZone(2)].focusHeight, nil, "pylon 2's focus at its centre")
	eq(zones[pylonZone(2)].parentId, nil, "the parentless pylon zone's parentId")
end)

test("phases: each head's place round its zone by Azimuth, in cycles", function()
	local byZone: { [string]: { Fixture } } = {}
	for _, f in manifest.fixtures do
		local list = byZone[f.zoneId]
		if list == nil then
			list = {}
			byZone[f.zoneId] = list
		end
		table.insert(list, f)
	end
	eq(#byZone[sectorZone(1)], RING_HEADS / SECTORS, "heads in sector 1")
	eq(#byZone[pylonZone(2)], #PYLON_Z, "heads in pylon 2")
	for zoneId, list in byZone do
		table.sort(list, function(a: Fixture, b: Fixture): boolean
			return a.phase < b.phase
		end)
		for k, f in list do
			near(f.phase, (k - 1) / #list, zoneId .. " " .. f.id .. " phase")
			if k > 1 then
				assert(rows[f.id].Azimuth >= rows[list[k - 1].id].Azimuth, zoneId .. ": phase not by Azimuth")
			end
		end
	end
end)

test("limits and rest from HeadLimits and HeadRest, a copy per head", function()
	for _, f in manifest.fixtures do
		local lim, rest = f.limits, f.rest
		assert(lim ~= nil and rest ~= nil, f.id .. ": no limits or rest")
		eq(lim.panMin, LIMITS.PanMin, f.id .. " panMin")
		eq(lim.panMax, LIMITS.PanMax, f.id .. " panMax")
		eq(lim.tiltMin, LIMITS.TiltMin, f.id .. " tiltMin")
		eq(lim.tiltMax, LIMITS.TiltMax, f.id .. " tiltMax")
		eq(lim.panVelocity, LIMITS.PanVelocity, f.id .. " panVelocity")
		eq(lim.tiltVelocity, LIMITS.TiltVelocity, f.id .. " tiltVelocity")
		eq(lim.panAcceleration, LIMITS.PanAcceleration, f.id .. " panAcceleration")
		eq(lim.tiltAcceleration, LIMITS.TiltAcceleration, f.id .. " tiltAcceleration")
		eq(lim.jerk, nil, f.id .. " jerk")
		eq(rest.pan, REST.Pan, f.id .. " rest.pan")
		eq(rest.tilt, REST.Tilt, f.id .. " rest.tilt")
	end
	local a, b = manifest.fixtures[1].limits, manifest.fixtures[2].limits
	assert(a ~= nil and b ~= nil and a ~= b, "two heads share one limits table")
end)

test("deterministic: a second build is identical, and reversed rows give each head the same record", function()
	same(SeoulManifest.build(mockPlan(), nil), manifest, "rebuild")
	local reversed = mockPlan()
	local fx, zs = reversed.Production.Fixtures, reversed.Production.Zones
	local fx2: { FixtureRow }, zs2: { ZoneRow } = {}, {}
	for k = #fx, 1, -1 do
		table.insert(fx2, fx[k])
	end
	for k = #zs, 1, -1 do
		table.insert(zs2, zs[k])
	end
	reversed.Production.Fixtures, reversed.Production.Zones = fx2, zs2
	local m2 = SeoulManifest.build(reversed, nil)
	eq(#m2.fixtures, #manifest.fixtures, "fixtures")
	local byId: { [string]: Fixture } = {}
	for _, f in m2.fixtures do
		byId[f.id] = f
	end
	for _, f in manifest.fixtures do
		same(byId[f.id], f, f.id)
	end
	same(zoneById(m2), zoneById(manifest), "zones")
end)

test("a head naming an unknown zone fails validate with invalid_input", function()
	local bad = mockPlan()
	local row = bad.Production.Fixtures[1]
	row.Zone = pylonZone(42)
	local m = SeoulManifest.build(bad, nil)
	local outcome = Manifest.validate(m)
	assert(not outcome.ok, "validate passed")
	eq(outcome.reason, ShowNames.Reason.InvalidInput, "reason")
	local problem = Manifest.check(m)
	assert(problem ~= nil, "no problem")
	eq(problem.subject, row.Id, "subject")
end)

test("a zone row with an unknown Topology is an error", function()
	local bad = mockPlan()
	bad.Production.Zones[1].Topology = OTHER.Zone.Floor
	local ok, err = pcall(SeoulManifest.build, bad, nil)
	assert(not ok, "build passed")
	assert(string.find(tostring(err), "SeoulManifest", 1, true) ~= nil, "error names no module: " .. tostring(err))
end)

print(string.format("DONE %d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("seoul_manifest: " .. table.concat(failed, ", "))
end
