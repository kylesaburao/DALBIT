--!strict
-- Offline tests for the Seoul 2100 stadium's moving-head manifest (studio/club/client/SeoulManifest.luau) on the real
-- generated data, studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau. It checks that
-- Show/Manifest.validate passes; only the 168 heads are emitted (144 ring, 24 pylon), in the rows' order, with the data's
-- ids, binding keys and zone ids; ring phases; positions follow the plan-to-world mapping; every mount is a rotation
-- whose -Z faces the stadium centre (Root x, y); the zones are the referenced rows and their parents, with the plan's
-- height as world Y and the rows' NO_PARENT and FOCUS_AT_CENTRE sentinels as nil; the phases; limits and rest; the
-- revision is Root.version read in base 16; the output is deterministic and independent of the rows' order. Copies of
-- the data with one bad row check the failures: a head naming an unknown zone fails validate with Show/Manifest's
-- reason, and an unknown Topology or a version that isn't hex is an error. Run from the repo root:
--     luau studio/club/tests/show/seoul_manifest.luau
-- It prints a FAIL line per failing test and ends with one DONE line of totals; it exits with an error when a test
-- fails. The counts are the data's (brief 43: 168 heads, 48 on each of three head rings), so a regenerated plan that
-- changes them fails on purpose.
local SeoulManifest = require("../../client/SeoulManifest")
local Manifest = require("../../client/Show/Manifest")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Plan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")

type Vec3 = ShowTypes.Vec3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type ManifestT = ShowTypes.Manifest
type PlanInput = SeoulManifest.PlanInput
type FixtureRow = SeoulManifest.FixtureRow

local TOL = 1e-9
local AIM_TOL = 1e-4 -- the data's Yaw and Position carry three decimals, so -Z meets the centre to about 2e-5
local HEADS = 168
local RING_HEADS = 144
local PYLON_HEADS = 24
local VERSION_BASE = 16
-- the generator's "none" sentinels in a Zones row (seoul_production_client.py's NO_PARENT and FOCUS_AT_CENTRE)
local NO_PARENT = ""
local FOCUS_AT_CENTRE = 0
local UNKNOWN_ZONE = "no.such.zone" -- a zone id no row has
local NOT_HEX = "not-hex" -- a Root.version that isn't a base-16 number

local names = Plan.Production.Names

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

local function near(a: number, b: number, tol: number, what: string)
	if math.abs(a - b) > tol then
		error(string.format("%s: expected %.12f, got %.12f", what, b, a), 2)
	end
end

local function nearV(a: Vec3, b: Vec3, tol: number, what: string)
	near(a.x, b.x, tol, what .. ".x")
	near(a.y, b.y, tol, what .. ".y")
	near(a.z, b.z, tol, what .. ".z")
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

local function worldOf(p: Vec3): Vec3
	return { x = p.x, y = Plan.Root.z + p.z, z = -p.y }
end

local function zoneById(m: ManifestT): { [string]: Zone }
	local out: { [string]: Zone } = {}
	for _, z in m.zones do
		out[z.id] = z
	end
	return out
end

-- a copy of the data whose Root and Fixtures and Zones lists can be edited without touching the module's tables
local function editable(): PlanInput
	local plan = table.clone(Plan)
	plan.Root = table.clone(Plan.Root)
	plan.Production = table.clone(Plan.Production)
	plan.Production.Fixtures = table.clone(Plan.Production.Fixtures)
	plan.Production.Zones = table.clone(Plan.Production.Zones)
	return plan
end

local manifest = SeoulManifest.build(Plan, nil)
local rows: { [string]: FixtureRow } = {}
for _, row in Plan.Production.Fixtures do
	rows[row.Id] = row
end

------------------------------------------------------------------ tests
test("Manifest.validate passes; the manifest's own fields", function()
	local outcome = Manifest.validate(manifest)
	local problem = Manifest.check(manifest)
	assert(outcome.ok, "validate: " .. (if problem ~= nil then problem.reason .. " " .. problem.subject else "?"))
	eq(manifest.schemaVersion, ShowNames.SchemaVersion, "schemaVersion")
	eq(manifest.venueId, names.Venue, "venueId")
	eq(manifest.revision, tonumber(Plan.Root.version, VERSION_BASE), "revision")
	eq(manifest.units.name, ShowNames.Unit, "units.name")
	eq(manifest.units.metersPerUnit, Plan.Root.mPerStud, "units.metersPerUnit")
end)

test("the 168 heads only, in the rows' order, as moving heads with the data's ids, keys and zones", function()
	eq(#manifest.fixtures, HEADS, "fixtures")
	local order: { string } = {}
	for _, row in Plan.Production.Fixtures do
		if row.Family == names.Family.Head then
			table.insert(order, row.Id)
		end
	end
	local ring, pylon = 0, 0
	for k, f in manifest.fixtures do
		local row = rows[f.id]
		assert(row ~= nil, "no row " .. f.id)
		eq(f.id, order[k], "order " .. k)
		eq(f.family, ShowNames.Family.MovingHead, f.id .. " family")
		eq(f.bindingKey, row.BindingKey, f.id .. " bindingKey")
		eq(f.zoneId, row.Zone, f.id .. " zoneId")
		eq(#f.tags, 1, f.id .. " tags")
		eq(f.tags[1], row.Group, f.id .. " tag")
		ring += if row.Group == names.Group.Ring then 1 else 0
		pylon += if row.Group == names.Group.Pylon then 1 else 0
		local C = ShowNames.Capability
		for _, cap in { C.Intensity, C.Color, C.Aim, C.BeamWidth } do
			assert(table.find(f.capabilities, cap) ~= nil, f.id .. ": no " .. cap)
		end
	end
	eq(ring, RING_HEADS, "ring heads")
	eq(pylon, PYLON_HEADS, "pylon heads")
end)

test("ring heads carry ringPhase = Azimuth / 360; pylon heads none", function()
	for _, f in manifest.fixtures do
		local row = rows[f.id]
		local phase = f.coordinate.ringPhase
		if row.Group == names.Group.Ring then
			assert(phase ~= nil, f.id .. ": no ringPhase")
			near(phase, row.Azimuth / 360, TOL, f.id .. " ringPhase")
			assert(phase >= 0 and phase < 1, f.id .. ": ringPhase outside [0, 1)")
		else
			eq(phase, nil, f.id .. " ringPhase")
		end
	end
end)

test("positions in world studs: X = plan x, Y = Root.z + plan z, Z = -plan y", function()
	for _, f in manifest.fixtures do
		nearV(f.position, worldOf(rows[f.id].Position), TOL, f.id .. " position")
	end
end)

test("every rotation orthonormal with det +1, +Y up, -Z facing the stadium centre", function()
	local centre = worldOf({ x = Plan.Root.x, y = Plan.Root.y, z = 0 })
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
				near(dot, if i == j then 1 else 0, TOL, f.id .. " R^T R")
			end
		end
		local det = r.r00 * (r.r11 * r.r22 - r.r12 * r.r21)
			- r.r01 * (r.r10 * r.r22 - r.r12 * r.r20)
			+ r.r02 * (r.r10 * r.r21 - r.r11 * r.r20)
		near(det, 1, TOL, f.id .. " det")
		nearV(cols[2], { x = 0, y = 1, z = 0 }, TOL, f.id .. " +Y")
		local dx, dz = centre.x - f.position.x, centre.z - f.position.z
		local len = math.sqrt(dx * dx + dz * dz)
		nearV({ x = -r.r02, y = -r.r12, z = -r.r22 }, { x = dx / len, y = 0, z = dz / len }, AIM_TOL, f.id .. " -Z")
	end
end)

test("zones: the referenced rows and their parents, in the rows' order, in world studs", function()
	local wanted: { [string]: boolean } = {}
	local byId: { [string]: SeoulManifest.ZoneRow } = {}
	for _, row in Plan.Production.Zones do
		byId[row.Id] = row
	end
	for _, f in manifest.fixtures do
		local id = f.zoneId
		while id ~= NO_PARENT and wanted[id] == nil do
			wanted[id] = true
			id = byId[id].ParentId
		end
	end
	local want: { string } = {}
	for _, row in Plan.Production.Zones do
		if wanted[row.Id] ~= nil then
			table.insert(want, row.Id)
		end
	end
	eq(#manifest.zones, #want, "zones")
	for k, z in manifest.zones do
		local row = byId[want[k]]
		eq(z.id, row.Id, "zone order " .. k)
		nearV(z.center, worldOf(row.Center), TOL, row.Id .. " center")
		local h = row.HalfExtents
		nearV(z.halfExtents, { x = h.x, y = h.z, z = h.y }, TOL, row.Id .. " halfExtents")
		eq(z.topology, row.Topology, row.Id .. " topology")
		eq(z.parentId, if row.ParentId == NO_PARENT then nil else row.ParentId, row.Id .. " parentId")
		eq(z.focusHeight, if row.FocusHeight == FOCUS_AT_CENTRE then nil else row.FocusHeight, row.Id .. " focus")
	end
end)

test("the sentinels: NO_PARENT and FOCUS_AT_CENTRE become nil, a parent and a focus pass through", function()
	local zones = zoneById(manifest)
	local floor = zones[names.Zone.Floor]
	assert(floor ~= nil, "no floor zone")
	eq(floor.parentId, nil, "the parentless floor's parentId")
	eq(floor.focusHeight, nil, "the floor's focus at its centre")
	local sector = zones[names.Zone.SectorPrefix .. 1]
	assert(sector ~= nil, "no sector 1 zone")
	eq(sector.parentId, names.Zone.Floor, "sector 1's parentId")
	local pylonId = names.Zone.PylonPrefix .. 1
	local pylon = zones[pylonId]
	assert(pylon ~= nil, "no pylon 1 zone")
	for _, row in Plan.Production.Zones do
		if row.Id == pylonId then
			assert(row.FocusHeight ~= FOCUS_AT_CENTRE, "the data's pylon 1 focus is at its centre: pick another zone")
			eq(pylon.focusHeight, row.FocusHeight, "pylon 1's focusHeight")
		end
	end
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
	for zoneId, list in byZone do
		table.sort(list, function(a: Fixture, b: Fixture): boolean
			return a.phase < b.phase
		end)
		for k, f in list do
			near(f.phase, (k - 1) / #list, TOL, zoneId .. " " .. f.id .. " phase")
			if k > 1 then
				assert(rows[f.id].Azimuth >= rows[list[k - 1].id].Azimuth, zoneId .. ": phase not by Azimuth")
			end
		end
	end
end)

test("limits and rest from HeadLimits and HeadRest, a copy per head", function()
	local L, R = Plan.Production.HeadLimits, Plan.Production.HeadRest
	for _, f in manifest.fixtures do
		local lim, rest = f.limits, f.rest
		assert(lim ~= nil and rest ~= nil, f.id .. ": no limits or rest")
		eq(lim.panMin, L.PanMin, f.id .. " panMin")
		eq(lim.panMax, L.PanMax, f.id .. " panMax")
		eq(lim.tiltMin, L.TiltMin, f.id .. " tiltMin")
		eq(lim.tiltMax, L.TiltMax, f.id .. " tiltMax")
		eq(lim.panVelocity, L.PanVelocity, f.id .. " panVelocity")
		eq(lim.tiltVelocity, L.TiltVelocity, f.id .. " tiltVelocity")
		eq(lim.panAcceleration, L.PanAcceleration, f.id .. " panAcceleration")
		eq(lim.tiltAcceleration, L.TiltAcceleration, f.id .. " tiltAcceleration")
		eq(lim.jerk, nil, f.id .. " jerk")
		eq(rest.pan, R.Pan, f.id .. " rest.pan")
		eq(rest.tilt, R.Tilt, f.id .. " rest.tilt")
	end
	local a, b = manifest.fixtures[1].limits, manifest.fixtures[2].limits
	assert(a ~= nil and b ~= nil and a ~= b, "two heads share one limits table")
end)

test("deterministic: a second build is identical, and reversed rows give each head the same record", function()
	same(SeoulManifest.build(Plan, nil), manifest, "rebuild")
	local reversed = editable()
	local fx, zs = reversed.Production.Fixtures, reversed.Production.Zones
	for k = 1, #fx // 2 do
		fx[k], fx[#fx + 1 - k] = fx[#fx + 1 - k], fx[k]
	end
	for k = 1, #zs // 2 do
		zs[k], zs[#zs + 1 - k] = zs[#zs + 1 - k], zs[k]
	end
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
	local bad = editable()
	local fx = bad.Production.Fixtures
	local k = 0
	for i, row in fx do
		if row.Family == names.Family.Head then
			k = i
			break
		end
	end
	local row = table.clone(fx[k])
	row.Zone = UNKNOWN_ZONE
	fx[k] = row
	local m = SeoulManifest.build(bad, nil)
	local outcome = Manifest.validate(m)
	assert(not outcome.ok, "validate passed")
	eq(outcome.reason, ShowNames.Reason.InvalidInput, "reason")
	local problem = Manifest.check(m)
	assert(problem ~= nil, "no problem")
	eq(problem.subject, row.Id, "subject")
end)

test("a zone row with an unknown Topology is an error", function()
	local bad = editable()
	local zs = bad.Production.Zones
	local row = table.clone(zs[1])
	row.Topology = UNKNOWN_ZONE
	zs[1] = row
	local ok, err = pcall(SeoulManifest.build, bad, nil)
	assert(not ok, "build passed")
	assert(string.find(tostring(err), "SeoulManifest", 1, true) ~= nil, "error names no module: " .. tostring(err))
end)

test("a Root.version that isn't base 16 is an error", function()
	local bad = editable()
	bad.Root.version = NOT_HEX
	local ok, err = pcall(SeoulManifest.build, bad, nil)
	assert(not ok, "build passed")
	assert(string.find(tostring(err), "SeoulManifest", 1, true) ~= nil, "error names no module: " .. tostring(err))
end)

print(string.format("DONE %d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("seoul_manifest: " .. table.concat(failed, ", "))
end
