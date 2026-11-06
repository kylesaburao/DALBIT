--!strict
-- Offline tests for the Seoul 2100 stadium's moving-head manifest (studio/club/client/SeoulManifest.luau) on the real
-- generated data, studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau. It checks that
-- Show/Manifest.validate passes; only the 72 heads are emitted (48 ring, 24 pylon), in the rows' order, with the data's
-- ids, binding keys and zone ids; ring phases; positions follow the plan-to-world mapping; every mount is a rotation
-- whose -Z faces the stadium centre (Root x, y); the zones are the referenced rows and their parents, with the plan's
-- height as world Y and the rows' NO_PARENT and FOCUS_AT_CENTRE sentinels as nil; the phases; limits and rest; the
-- revision is Root.version read in base 16; the output is deterministic and independent of the rows' order. Copies of
-- the data with one bad row check the failures: a head naming an unknown zone fails validate with Show/Manifest's
-- reason, and an unknown Topology or a version that isn't hex is an error. Ring heads have a footprint and pylon heads
-- don't, and HYPNOSIS's swing moves each ring head's beam on the floor. Run from the repo root:
--     luau studio/club/tests/show/seoul_manifest.luau
-- It prints a FAIL line per failing test and ends with one DONE line of totals; it exits with an error when a test
-- fails. The counts are the data's (brief 46: 72 heads, 16 on each of three head rings), so a regenerated plan that
-- changes them fails on purpose.
local SeoulManifest = require("../../client/SeoulManifest")
local Manifest = require("../../client/Show/Manifest")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Aim = require("../../client/Show/Aim")
local Pendulum = require("../../client/Show/Pendulum")
local SceneTypes = require("../../client/Show/SceneTypes")
local Plan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")

type Vec3 = ShowTypes.Vec3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type ManifestT = ShowTypes.Manifest
type PlanInput = SeoulManifest.PlanInput
type FixtureRow = SeoulManifest.FixtureRow

local TOL = 1e-9
local AIM_TOL = 1e-4 -- the data's Yaw and Position carry three decimals, so -Z meets the centre to about 2e-5
local HEADS = 72
local RING_HEADS = 48
local PYLON_HEADS = 24
local VERSION_BASE = 16
-- the generator's "none" sentinels in a Zones row (seoul_production_client.py's NO_PARENT and FOCUS_AT_CENTRE)
local NO_PARENT = ""
local FOCUS_AT_CENTRE = 0
local UNKNOWN_ZONE = "no.such.zone" -- a zone id no row has
local NOT_HEX = "not-hex" -- a Root.version that isn't a base-16 number

-- HYPNOSIS's row (the catalogue's period and spread; the rest are what SceneSpec requires and Pendulum.prepare ignores)
local HYPNOSIS: ShowTypes.SceneSpec = {
	pattern = ShowNames.Pattern.Pendulum,
	grouping = ShowNames.Grouping.SpatialBanks,
	periodBeats = 16,
	envelope = ShowNames.Envelope.SoftPulse,
	floor = 0.3,
	peak = 0.55,
	activeShare = 1,
	entry = ShowNames.Transition.Morph,
	exit = ShowNames.Transition.Crossfade,
	durationBeats = 32,
	rare = false,
	zoneId = UNKNOWN_ZONE,
	spreadShare = 0.6,
	groups = 4,
	pulseEvery = 1,
	pulseWidth = 0.5,
}
local SHORTEST_BEAT = 60 / 128 -- seconds: a typical set's beat
local SLOT: SceneTypes.GroupSlot = { group = 1, groupCount = 4, u = 0 }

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

test("the 72 heads only, in the rows' order, as moving heads with the data's ids, keys and zones", function()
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

-- the Zones row with this id
local function zoneRow(id: string): SeoulManifest.ZoneRow
	for _, row in Plan.Production.Zones do
		if row.Id == id then
			return row
		end
	end
	error("no zone row " .. id)
end

test("ring heads have a footprint from their own zone row, off their floor point; pylon heads have none", function()
	local m = SeoulManifest.build(Plan, nil)
	local byId = zoneById(m)
	local ring, leans = 0, {}
	for _, f in m.fixtures do
		local footprint = f.footprint
		if f.tags[1] == names.Group.Ring then
			assert(footprint ~= nil, f.id .. " has no footprint")
			ring += 1
			local own = zoneRow(f.zoneId)
			local parent = zoneRow(own.ParentId)
			local half = math.max(own.HalfExtents.x, own.HalfExtents.y)
			near(footprint.scale, half / math.max(parent.HalfExtents.x, parent.HalfExtents.y), TOL, f.id .. " scale")
			assert(footprint.scale > 0 and footprint.scale < 1, f.id .. " scale in range")
			nearV(footprint.pivot, byId[own.ParentId].center, TOL, f.id .. " pivot")
			local dx, dz = footprint.centre.x - f.position.x, footprint.centre.z - f.position.z
			local lean = math.sqrt(dx * dx + dz * dz)
			near(lean, half / 4, TOL, f.id .. " lean")
			-- the lean is round the ring: square to the line from the floor's centre, and the same way round every time
			local rx, rz = f.position.x - footprint.pivot.x, f.position.z - footprint.pivot.z
			local radius = math.sqrt(rx * rx + rz * rz)
			near((dx * rx + dz * rz) / (lean * radius), 0, AIM_TOL, f.id .. " lean is tangential")
			table.insert(leans, if rx * dz - rz * dx > 0 then 1 else -1)
		else
			eq(footprint, nil, f.id .. " footprint")
		end
	end
	eq(ring, RING_HEADS, "ring heads")
	for _, way in leans do
		eq(way, leans[1], "the pinwheel's way round")
	end
end)

test("a ring head's targets stay in its own area, whichever way the scene plays", function()
	local m = SeoulManifest.build(Plan, nil)
	for _, f in m.fixtures do
		local footprint = f.footprint
		if footprint ~= nil then
			local parent = zoneRow(zoneRow(f.zoneId).ParentId)
			local half = parent.HalfExtents.x * footprint.scale
			for _, s in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
				local x, z = Aim.footprintXZ(
					footprint,
					footprint.pivot.x + parent.HalfExtents.x * s[1],
					footprint.pivot.z + parent.HalfExtents.y * s[2]
				)
				assert(math.abs(x - footprint.centre.x) <= half + TOL, f.id .. " x out of its area")
				assert(math.abs(z - footprint.centre.z) <= half + TOL, f.id .. " z out of its area")
			end
		end
	end
end)

test("a ring head naming no zone row, or whose row has no parent row, is an error", function()
	local ringAt = 0
	for i, row in Plan.Production.Fixtures do
		if row.Family == names.Family.Head and row.Group == names.Group.Ring then
			ringAt = i
			break
		end
	end
	local bad = editable()
	local row = table.clone(bad.Production.Fixtures[ringAt])
	row.Zone = UNKNOWN_ZONE
	bad.Production.Fixtures[ringAt] = row
	local ok, err = pcall(SeoulManifest.build, bad, nil)
	assert(not ok, "no zone row: build passed")
	assert(string.find(tostring(err), "SeoulManifest", 1, true) ~= nil, "error names no module: " .. tostring(err))
	local orphan = editable()
	for i, z in orphan.Production.Zones do
		if z.Id == Plan.Production.Fixtures[ringAt].Zone then
			local copy = table.clone(z)
			copy.ParentId = UNKNOWN_ZONE
			orphan.Production.Zones[i] = copy
		end
	end
	local ok2 = pcall(SeoulManifest.build, orphan, nil)
	assert(not ok2, "no parent row: build passed")
end)

test("HYPNOSIS moves a ring head's beam on the floor: its centre aim is never straight down", function()
	local m = SeoulManifest.build(Plan, nil)
	local byId = zoneById(m)
	local spec = table.clone(HYPNOSIS)
	local ringHead = m.fixtures[#m.fixtures]
	assert(ringHead.footprint ~= nil, "the last head is a ring head")
	local zone = byId[zoneRow(ringHead.zoneId).ParentId]
	spec.zoneId = zone.id
	local floorY = zone.center.y - zone.halfExtents.y
	local slowest = math.huge
	for _, f in m.fixtures do
		if f.footprint ~= nil then
			local rest = assert(f.rest, f.id .. " rest")
			local p = Pendulum.prepare(f, rest, SLOT, spec, zone, SHORTEST_BEAT)
			local cue = Pendulum.compile(0, "cue", spec.periodBeats)
			local swing = 0
			local last: Vec3? = nil
			for beat = 0, spec.periodBeats, spec.periodBeats / 16 do
				local pan, tilt = Pendulum.aim(p, cue, beat, 1)
				assert(pan ~= nil and tilt ~= nil, f.id .. " aimed")
				local dir = Aim.toWorld(f.rotation, Aim.direction(pan, tilt))
				local t = (floorY - f.position.y) / dir.y
				local at = { x = f.position.x + dir.x * t, y = floorY, z = f.position.z + dir.z * t }
				if last ~= nil then
					swing += math.sqrt((at.x - last.x) ^ 2 + (at.z - last.z) ^ 2)
				end
				last = at
			end
			slowest = math.min(slowest, swing / (spec.periodBeats * SHORTEST_BEAT))
		end
	end
	print(string.format("HYPNOSIS slowest ring head's mean floor speed %.2f studs/s", slowest))
	assert(slowest > 0, "a ring head's beam stands still")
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
