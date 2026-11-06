--!strict
-- Offline tests for the show core's manifest check (studio/club/client/Show/Manifest.luau): a valid rig passes
-- unchanged, rotated mounts within the tolerance pass, and each failure names its reason and the id it concerns:
-- a duplicate fixture id, a scaled or mirrored rotation, unordered limits, a zero cap, a missing zone, an aiming head
-- without limits, a rest pose outside its limits and a non-finite position. Run from the repo root:
--     luau studio/club/tests/show/manifest.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rig is the
-- tests' own, so the expectations don't move when a venue is tuned.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Manifest = require("../../client/Show/Manifest")

type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Manifest = ShowTypes.Manifest
type Reason = ShowTypes.Reason

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

-- a yaw about +Y, as a downward-hung head's plan yaw
local function yaw(a: number): Mat3
	local c, s = math.cos(a), math.sin(a)
	return { r00 = c, r01 = 0, r02 = s, r10 = 0, r11 = 1, r12 = 0, r20 = -s, r21 = 0, r22 = c }
end

local function head(id: string, x: number): Fixture
	return {
		id = id,
		family = ShowNames.Family.MovingHead,
		zoneId = "floor",
		bindingKey = id,
		position = { x = x, y = 8, z = 0 },
		rotation = yaw(x / 10),
		capabilities = { ShowNames.Capability.Intensity, ShowNames.Capability.Aim },
		tags = {},
		coordinate = { ringPhase = 0 },
		phase = 0,
		limits = {
			panMin = -3 * math.pi,
			panMax = 3 * math.pi,
			tiltMin = -math.pi / 2,
			tiltMax = -5 * math.pi / 180,
			panVelocity = 2,
			tiltVelocity = 1.5,
			panAcceleration = 8,
			tiltAcceleration = 6,
			jerk = 40,
		},
		rest = { pan = 0, tilt = -math.pi / 2 },
	}
end

local function rig(): Manifest
	return {
		schemaVersion = 1,
		venueId = "venue-test",
		revision = 3,
		units = { name = "stud", metersPerUnit = 0.28 },
		fixtures = { head("head-01", -6), head("head-02", 6), head("head-03", 0) },
		zones = {
			{
				id = "room",
				center = { x = 0, y = 4, z = 0 },
				halfExtents = { x = 20, y = 4, z = 20 },
				topology = ShowNames.Topology.Volume,
			},
			{
				id = "floor",
				parentId = "room",
				center = { x = 0, y = 0, z = 0 },
				halfExtents = { x = 10, y = 0, z = 10 },
				topology = ShowNames.Topology.Surface,
				focusHeight = 0,
			},
		},
	}
end

local function fails(m: Manifest, reason: Reason, subject: string, what: string)
	local got = Manifest.validate(m)
	if got.ok then
		error(what .. ": the manifest passed", 2)
	end
	eq(got.reason, reason, what .. " reason")
	local problem = Manifest.check(m)
	if problem == nil then
		error(what .. ": check found nothing", 2)
	end
	eq(problem.subject, subject, what .. " subject")
end

test("a valid rig passes unchanged", function()
	local m = rig()
	local got = Manifest.validate(m)
	if not got.ok then
		error("rejected: " .. got.reason)
	end
	eq(got.value, m, "the same manifest")
	eq(Manifest.check(m), nil, "no problem")
end)

test("a duplicate fixture id fails", function()
	local m = rig()
	m.fixtures[3].id = "head-01"
	fails(m, ShowNames.Reason.InvalidInput, "head-01", "duplicate")
end)

test("a bad rotation fails", function()
	local scaled = rig()
	local r = table.clone(scaled.fixtures[2].rotation)
	r.r00 *= 2
	scaled.fixtures[2].rotation = r
	fails(scaled, ShowNames.Reason.InvalidInput, "head-02", "scaled")
	-- orthonormal but det -1: a reflection, not a rotation
	local mirrored = rig()
	mirrored.fixtures[1].rotation = { r00 = -1, r01 = 0, r02 = 0, r10 = 0, r11 = 1, r12 = 0, r20 = 0, r21 = 0, r22 = 1 }
	fails(mirrored, ShowNames.Reason.InvalidInput, "head-01", "mirrored")
	-- an error well inside the tolerance passes
	local close = rig()
	local c = table.clone(close.fixtures[1].rotation)
	c.r11 += Manifest.ROTATION_TOLERANCE / 10
	close.fixtures[1].rotation = c
	eq(Manifest.validate(close).ok, true, "within tolerance")
end)

test("bad limits fail", function()
	local unordered = rig()
	local l = unordered.fixtures[1].limits
	if l ~= nil then
		l.tiltMin, l.tiltMax = l.tiltMax, l.tiltMin
	end
	fails(unordered, ShowNames.Reason.InvalidInput, "head-01", "unordered")
	local zeroCap = rig()
	local z = zeroCap.fixtures[2].limits
	if z ~= nil then
		z.panAcceleration = 0
	end
	fails(zeroCap, ShowNames.Reason.InvalidInput, "head-02", "zero cap")
	local badJerk = rig()
	local j = badJerk.fixtures[3].limits
	if j ~= nil then
		j.jerk = -1
	end
	fails(badJerk, ShowNames.Reason.InvalidInput, "head-03", "negative jerk")
	local noLimits = rig()
	noLimits.fixtures[2].limits = nil
	fails(noLimits, ShowNames.Reason.MissingCapability, "head-02", "aim without limits")
	local restOutside = rig()
	restOutside.fixtures[1].rest = { pan = 0, tilt = 0 }
	fails(restOutside, ShowNames.Reason.InvalidInput, "head-01", "rest outside")
end)

test("references and values fail when they don't hold", function()
	local noZone = rig()
	noZone.fixtures[3].zoneId = "balcony"
	fails(noZone, ShowNames.Reason.InvalidInput, "head-03", "missing zone")
	local noParent = rig()
	noParent.zones[2].parentId = "attic"
	fails(noParent, ShowNames.Reason.InvalidInput, "floor", "missing parent")
	local nan = rig()
	nan.fixtures[2].position = { x = 0 / 0, y = 0, z = 0 }
	fails(nan, ShowNames.Reason.InvalidInput, "head-02", "NaN position")
	local units = rig()
	units.units = { name = "stud", metersPerUnit = 0 }
	fails(units, ShowNames.Reason.InvalidInput, "venue-test", "zero unit")
end)

test("a footprint passes when finite and fails when not", function()
	local at = { x = 1, y = 0, z = 2 }
	local good = rig()
	good.fixtures[2].footprint = { pivot = at, centre = at, scale = 1 / 2 }
	eq(Manifest.check(good), nil, "a valid footprint")
	local nan = rig()
	nan.fixtures[2].footprint = { pivot = at, centre = { x = 0 / 0, y = 0, z = 0 }, scale = 1 / 2 }
	fails(nan, ShowNames.Reason.InvalidInput, "head-02", "NaN centre")
	local far = rig()
	far.fixtures[2].footprint = { pivot = { x = math.huge, y = 0, z = 0 }, centre = at, scale = 1 / 2 }
	fails(far, ShowNames.Reason.InvalidInput, "head-02", "infinite pivot")
	for _, bad in { 0, -1, 0 / 0, math.huge } do
		local m = rig()
		m.fixtures[2].footprint = { pivot = at, centre = at, scale = bad }
		fails(m, ShowNames.Reason.InvalidInput, "head-02", "scale " .. tostring(bad))
	end
end)

test("the module is frozen", function()
	eq(table.isfrozen(Manifest), true, "Manifest frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " show manifest test(s) failed: " .. table.concat(failed, "; "))
end
