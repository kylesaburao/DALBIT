--!strict
-- Offline tests for the show core's aim (studio/club/client/Show/Aim.luau and Vec.luau): every row of the golden
-- vectors from the archive's Python reference (fixtures/geometry.luau) within docs/18's tolerances (values 1e-6,
-- direction dot error 1e-8), a deterministic forward and inverse roundtrip through rotated mounts, and the explicit
-- failures (a target at the fixture, a missing capability, a zero normal). Run from the repo root:
--     luau studio/club/tests/show/aim.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Vec = require("../../client/Show/Vec")
local Aim = require("../../client/Show/Aim")
local Golden = require("./fixtures/geometry")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Limits = ShowTypes.Limits

local VALUE_TOLERANCE = 1e-6
local DOT_TOLERANCE = 1e-8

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

local function near(a: number, b: number, what: string)
	if not (math.abs(a - b) <= VALUE_TOLERANCE) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function nearVec(a: Vec3, b: Vec3, what: string)
	near(a.x, b.x, what .. ".x")
	near(a.y, b.y, what .. ".y")
	near(a.z, b.z, what .. ".z")
end

-- the two unit directions agree within the dot tolerance
local function sameDirection(a: Vec3, b: Vec3, what: string)
	local ua, ub = Vec.unit(a), Vec.unit(b)
	if ua == nil or ub == nil then
		error(what .. ": zero direction", 2)
	end
	local err = 1 - Vec.dot(ua, ub)
	if not (err <= DOT_TOLERANCE) then
		error(string.format("%s: dot error %.3g", what, err), 2)
	end
end

local function v3(t: { number }): Vec3
	return Vec.new(t[1], t[2], t[3])
end

local function limits(pan: { number }, tilt: { number }): Limits
	return {
		panMin = pan[1],
		panMax = pan[2],
		tiltMin = tilt[1],
		tiltMax = tilt[2],
		panVelocity = 1,
		tiltVelocity = 1,
		panAcceleration = 1,
		tiltAcceleration = 1,
	}
end

local IDENTITY: Mat3 = { r00 = 1, r01 = 0, r02 = 0, r10 = 0, r11 = 1, r12 = 0, r20 = 0, r21 = 0, r22 = 1 }

-- the rotation yaw about +Y, then pitch about +X, then roll about +Z (R = Ry Rx Rz), row-major
local function rotation(yaw: number, pitch: number, roll: number): Mat3
	local cy, sy, cx, sx, cz, sz =
		math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch), math.cos(roll), math.sin(roll)
	-- Rx Rz
	local a00, a01, a02 = cz, -sz, 0
	local a10, a11, a12 = cx * sz, cx * cz, -sx
	local a20, a21, a22 = sx * sz, sx * cz, cx
	return {
		r00 = cy * a00 + sy * a20,
		r01 = cy * a01 + sy * a21,
		r02 = cy * a02 + sy * a22,
		r10 = a10,
		r11 = a11,
		r12 = a12,
		r20 = -sy * a00 + cy * a20,
		r21 = -sy * a01 + cy * a21,
		r22 = -sy * a02 + cy * a22,
	}
end

local function head(position: Vec3, r: Mat3, l: Limits?): Fixture
	return {
		id = "head-00",
		family = ShowNames.Family.MovingHead,
		zoneId = "zone-00",
		bindingKey = "head-00",
		position = position,
		rotation = r,
		capabilities = { ShowNames.Capability.Intensity, ShowNames.Capability.Aim },
		tags = {},
		coordinate = {},
		phase = 0,
		limits = l,
	}
end

-- the MINSTD sequence in (0, 1) from a fixed seed, exact in doubles, so the roundtrip is the same on every run
local MINSTD_MULTIPLIER, MINSTD_MODULUS = 48271, 2147483647
local function sequence(seed: number): () -> number
	local state = seed
	return function(): number
		state = (state * MINSTD_MULTIPLIER) % MINSTD_MODULUS
		return state / MINSTD_MODULUS
	end
end

test("direction matches every golden row", function()
	for i, row in Golden.directions do
		local d = Aim.direction(row.pan, row.tilt)
		nearVec(d, v3(row.direction), "direction " .. i)
		near(Vec.norm(d), 1, "unit " .. i)
	end
end)

test("inverse matches every golden row", function()
	for _, row in Golden.inverseAim do
		local previous = { pan = row.previous[1], tilt = row.previous[2] }
		local got = Aim.inverse(v3(row.target), previous, limits(row.panLimits, row.tiltLimits))
		if row.reachable then
			if not got.ok then
				error(row.name .. ": expected a pose, got " .. got.reason)
			end
			near(got.value.pan, row.pan, row.name .. " pan")
			near(got.value.tilt, row.tilt, row.name .. " tilt")
			sameDirection(Aim.direction(got.value.pan, got.value.tilt), v3(row.target), row.name .. " aims")
		else
			if got.ok then
				error(string.format("%s: expected unreachable, got %g, %g", row.name, got.value.pan, got.value.tilt))
			end
			eq(got.reason, ShowNames.Reason.Unreachable, row.name .. " reason")
		end
	end
end)

test("scalar baseline on every golden target agrees with the reference pose or failure", function()
	for _, row in Golden.inverseAim do
		local prior = { pan = row.previous[1], tilt = row.previous[2] }
		local fixture = head(Vec.new(0, 0, 0), IDENTITY, limits(row.panLimits, row.tiltLimits))
		local point = v3(row.target)
		local pan, tilt, reason = Aim.worldPose(fixture, point.x, point.y, point.z, prior)
		if row.reachable then
			near(assert(pan, row.name), row.pan, "pan")
			near(assert(tilt, row.name), row.tilt, "tilt")
			eq(reason, nil, "valid")
		else
			eq(reason, ShowNames.Reason.Unreachable, "unreachable")
		end
		local _, _, missing = Aim.worldPose(fixture, 0, 0, 0, prior)
		eq(missing, ShowNames.Reason.UndefinedDirection, "zero")
	end
end)

test("reflect matches every golden row", function()
	for i, row in Golden.reflect do
		local got = Aim.reflect(v3(row.point), v3(row.planePoint), v3(row.normal))
		if not got.ok then
			error("reflect " .. i .. ": " .. got.reason)
		end
		nearVec(got.value, v3(row.reflected), "reflect " .. i)
	end
end)

test("the mount transforms are each other's inverse", function()
	local r = rotation(0.7, -0.4, 1.9)
	local v = Vec.new(1.5, -2, 0.25)
	nearVec(Aim.toLocal(r, Aim.toWorld(r, v)), v, "local of world")
	nearVec(Aim.toWorld(r, Aim.toLocal(r, v)), v, "world of local")
	-- column 0 is the local +X axis in world
	nearVec(Aim.toWorld(r, Vec.new(1, 0, 0)), Vec.new(r.r00, r.r10, r.r20), "local +X")
end)

test("a deterministic forward and inverse roundtrip through rotated mounts", function()
	local rand = sequence(41)
	local wide = limits({ -3 * math.pi, 3 * math.pi }, { -math.pi / 2, math.pi / 2 })
	for i = 1, 200 do
		local r = rotation((rand() * 2 - 1) * math.pi, (rand() * 2 - 1) * math.pi, (rand() * 2 - 1) * math.pi)
		local fixture = head(Vec.new(rand() * 20 - 10, rand() * 8, rand() * 20 - 10), r, wide)
		local pan = (rand() * 2 - 1) * 3 * math.pi
		local tilt = (rand() * 2 - 1) * 0.49 * math.pi
		local throw = 1 + rand() * 30
		local target = Aim.worldPoint(fixture, pan, tilt, throw)
		local previous = { pan = pan + (rand() - 0.5) * 0.2, tilt = tilt + (rand() - 0.5) * 0.2 }
		local got = Aim.aimAt(fixture, target, previous)
		if not got.ok then
			error("roundtrip " .. i .. ": " .. got.reason)
		end
		local back = Aim.worldPoint(fixture, got.value.pan, got.value.tilt, throw)
		sameDirection(Vec.sub(back, fixture.position), Vec.sub(target, fixture.position), "roundtrip " .. i)
		-- the previous pose is the nearest branch, so the solve returns the pose that made the target
		near(got.value.pan, pan, "roundtrip pan " .. i)
		near(got.value.tilt, tilt, "roundtrip tilt " .. i)
	end
end)

test("a head pointing straight down keeps its previous pan", function()
	-- a downward-hung head: tilt -pi/2 is straight down, the range stops short of horizontal
	local down = limits({ -3 * math.pi, 3 * math.pi }, { -math.pi / 2, -5 * math.pi / 180 })
	local fixture = head(Vec.new(0, 10, 0), IDENTITY, down)
	local got = Aim.aimAt(fixture, Vec.new(0, 0, 0), { pan = 0.8, tilt = -1 })
	if not got.ok then
		error("expected a pose, got " .. got.reason)
	end
	near(got.value.pan, 0.8, "pan")
	near(got.value.tilt, -math.pi / 2, "tilt")
	-- a target above the head is outside the tilt range: unreachable, not clamped
	local above = Aim.aimAt(fixture, Vec.new(3, 20, 0), { pan = 0, tilt = -1 })
	eq(above.ok, false, "above is not reached")
	if not above.ok then
		eq(above.reason, ShowNames.Reason.Unreachable, "above reason")
	end
end)

test("the explicit failures", function()
	local fixture = head(Vec.new(1, 2, 3), IDENTITY, limits({ -1, 1 }, { -1, 1 }))
	local at = Aim.localTarget(fixture, Vec.new(1, 2, 3))
	eq(at.ok, false, "a target at the fixture")
	if not at.ok then
		eq(at.reason, ShowNames.Reason.UndefinedDirection, "at the fixture reason")
	end
	local aimed = Aim.aimAt(fixture, Vec.new(1, 2, 3), { pan = 0, tilt = 0 })
	if not aimed.ok then
		eq(aimed.reason, ShowNames.Reason.UndefinedDirection, "aimAt at the fixture reason")
	else
		error("aimAt at the fixture gave a pose")
	end
	local noLimits = Aim.aimAt(head(Vec.new(0, 0, 0), IDENTITY, nil), Vec.new(0, 0, -1), { pan = 0, tilt = 0 })
	if not noLimits.ok then
		eq(noLimits.reason, ShowNames.Reason.MissingCapability, "no limits reason")
	else
		error("aimAt without limits gave a pose")
	end
	local zero = Aim.inverse(Vec.new(0, 0, 0), { pan = 0, tilt = 0 }, limits({ -1, 1 }, { -1, 1 }))
	if not zero.ok then
		eq(zero.reason, ShowNames.Reason.UndefinedDirection, "zero direction reason")
	else
		error("a zero direction gave a pose")
	end
	local unordered = Aim.inverse(Vec.new(0, 0, -1), { pan = 0, tilt = 0 }, limits({ 1, -1 }, { -1, 1 }))
	if not unordered.ok then
		eq(unordered.reason, ShowNames.Reason.InvalidInput, "unordered limits reason")
	else
		error("unordered limits gave a pose")
	end
	local flat = Aim.reflect(Vec.new(1, 0, 0), Vec.new(0, 0, 0), Vec.new(0, 0, 0))
	if not flat.ok then
		eq(flat.reason, ShowNames.Reason.InvalidInput, "zero normal reason")
	else
		error("a zero normal gave a point")
	end
end)

test("a footprint moves a target's plan x and z into the head's own area, its height kept", function()
	local plain = head(Vec.new(0, 10, 0), IDENTITY, limits({ -7, 7 }, { -2, 2 }))
	local own = table.clone(plain)
	own.footprint = { pivot = Vec.new(100, 0, 200), centre = Vec.new(3, 0, -4), scale = 1 / 4 }
	local rest: ShowTypes.RestPose = { pan = 0, tilt = -1 }
	local cases = {
		{ Vec.new(100, 0, 200), Vec.new(3, 0, -4) },
		{ Vec.new(108, 0, 192), Vec.new(5, 0, -6) },
		{ Vec.new(92, 2, 200), Vec.new(1, 2, -4) },
	}
	for k, case in cases do
		local x, z = Aim.footprintXZ(assert(own.footprint, "footprint"), case[1].x, case[1].z)
		near(x, case[2].x, "x " .. k)
		near(z, case[2].z, "z " .. k)
		local moved = Aim.aimAt(own, case[1], rest)
		local direct = Aim.aimAtWorld(plain, case[2], rest)
		assert(moved.ok and direct.ok, "aimed " .. k)
		eq(moved.value.pan, direct.value.pan, "pan " .. k)
		eq(moved.value.tilt, direct.value.tilt, "tilt " .. k)
		local final = Aim.aimAtWorld(own, case[2], rest)
		assert(final.ok, "final " .. k)
		eq(final.value.pan, direct.value.pan, "aimAtWorld applies no footprint, pan " .. k)
	end
end)

test("without a footprint aimAt is localTarget then inverse, exactly", function()
	local rand = sequence(30)
	local wide = limits({ -7, 7 }, { -7, 7 })
	for k = 1, 200 do
		local f = head(Vec.new(rand() * 20 - 10, rand() * 8, rand() * 20 - 10), IDENTITY, wide)
		local point = Vec.new(rand() * 40 - 20, rand() * 8, rand() * 40 - 20)
		local rest: ShowTypes.RestPose = { pan = rand() * 2 - 1, tilt = rand() * 2 - 1 }
		local aimed = Aim.aimAt(f, point, rest)
		local dir = Aim.localTarget(f, point)
		assert(aimed.ok and dir.ok, "aimed " .. k)
		local direct = Aim.inverse(dir.value, rest, wide)
		assert(direct.ok, "inverse " .. k)
		eq(aimed.value.pan, direct.value.pan, "pan " .. k)
		eq(aimed.value.tilt, direct.value.tilt, "tilt " .. k)
	end
end)

test("the module is frozen", function()
	eq(table.isfrozen(Aim), true, "Aim frozen")
	eq(table.isfrozen(Vec), true, "Vec frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " show aim test(s) failed: " .. table.concat(failed, "; "))
end
