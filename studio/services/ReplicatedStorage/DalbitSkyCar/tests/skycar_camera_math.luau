--!strict
-- Offline tests for the sky car camera's rotation (ReplicatedStorage.DalbitSkyCar.SkyCarCameraMath). They catch a jump
-- at the sit (the rotation not taken from that moment), a turn composed the wrong way round (the sit's rotation not
-- taken off first), a REDUCE MOTION rotation that keeps the car's bank or pitch or loses or flips its heading, a nose-up
-- or nose-down car with no heading, and a rotation that is not a rotation; and the pilot's chase view (brief 69 items
-- 19 and 68): a camera inside or under the hull's box, leaned or not, for any zoom, pitch and look point inside the
-- box, or not behind it; a chase that ignores the zoom where nothing is in the way; a seat view that isn't the zoom's
-- innermost; a heading off the pilot's facing on either bench; and a heading ease that goes the long way round or
-- overshoots. The chase's configs are the test's own (the clamp holds for any). Matrices come from the test's own
-- angle builders (Roblox's CFrame.Angles conventions), as plain numbers. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_camera_math.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarCameraMath = require("../SkyCarCameraMath")

type Mat = SkyCarCameraMath.Mat

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
-- the tests' own tolerance for a float's last bits after a few products
local EPS = 1e-12
local function same(a: Mat, b: Mat, what: string)
	for i = 1, 9 do
		if math.abs(a[i] - b[i]) > EPS then
			error(string.format("%s: entry %d expected %.17g, got %.17g", what, i, b[i], a[i]), 2)
		end
	end
end

local function mul(a: Mat, b: Mat): Mat
	local out = {}
	for r = 0, 2 do
		for c = 0, 2 do
			out[r * 3 + c + 1] = a[r * 3 + 1] * b[c + 1] + a[r * 3 + 2] * b[c + 4] + a[r * 3 + 3] * b[c + 7]
		end
	end
	return out
end
-- right-handed turns about x (pitch), y (yaw) and z (roll), as CFrame.fromAxisAngle
local function rx(t: number): Mat
	local c, s = math.cos(t), math.sin(t)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
local function ry(t: number): Mat
	local c, s = math.cos(t), math.sin(t)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
local function rz(t: number): Mat
	local c, s = math.cos(t), math.sin(t)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
local IDENTITY = SkyCarCameraMath.new()

test("at the sit the rotation is none", function()
	local car = mul(ry(1.1), mul(rx(0.2), rz(-0.3)))
	local out = SkyCarCameraMath.new()
	SkyCarCameraMath.relative(car, car, out)
	same(out, IDENTITY, "relative(car, car)")
end)

test("the turn since the sit is the car's own: now = turn * sit", function()
	local sit = ry(0.7)
	local turn = mul(ry(-2.4), rz(0.15))
	local out = SkyCarCameraMath.new()
	SkyCarCameraMath.relative(mul(turn, sit), sit, out)
	same(out, turn, "relative")
end)

test("level keeps the heading and drops the bank and pitch", function()
	local out = SkyCarCameraMath.new()
	for _, yaw in { 0, 0.4, -1.3, 2.9, math.pi } do
		SkyCarCameraMath.level(mul(ry(yaw), mul(rx(0.3), rz(-0.2))), out)
		same(out, ry(yaw), "level at yaw " .. yaw)
	end
end)

test("level of a car nose up or down takes the heading of its right", function()
	local out = SkyCarCameraMath.new()
	SkyCarCameraMath.level(mul(ry(0.9), rx(math.pi / 2)), out)
	same(out, ry(0.9), "nose up")
	SkyCarCameraMath.level(mul(ry(-0.5), rx(-math.pi / 2)), out)
	same(out, ry(-0.5), "nose down")
end)

test("each result is a rotation: orthonormal, determinant 1", function()
	local out = SkyCarCameraMath.new()
	SkyCarCameraMath.relative(mul(ry(0.3), rz(0.4)), mul(rx(0.2), ry(-1)), out)
	same(mul(out, { out[1], out[4], out[7], out[2], out[5], out[8], out[3], out[6], out[9] }), IDENTITY, "R R^T")
	local det = out[1] * (out[5] * out[9] - out[6] * out[8])
		- out[2] * (out[4] * out[9] - out[6] * out[7])
		+ out[3] * (out[4] * out[8] - out[5] * out[7])
	assert(math.abs(det - 1) < EPS, "determinant " .. det)
end)

test("set copies", function()
	local out = SkyCarCameraMath.new()
	SkyCarCameraMath.set(out, ry(0.5))
	same(out, ry(0.5), "set")
end)

-- ---------------------------------------------------------------- the pilot's chase view

type Hull = SkyCarCameraMath.Hull
type ChaseConfig = SkyCarCameraMath.ChaseConfig

-- the test's own chase configs: one with margins, one with none, one with its pitch limits crossed
local CONFIGS: { ChaseConfig } = {
	{ BehindHull = 5, OverHull = 2, LookDownMin = 5, LookDownMax = 70, SeatZoom = 1.5, HeadingEase = 0.5 },
	{ BehindHull = 0, OverHull = 0, LookDownMin = 0, LookDownMax = 89, SeatZoom = 0.5, HeadingEase = 0 },
	{ BehindHull = 2, OverHull = 1, LookDownMin = 40, LookDownMax = 20, SeatZoom = 2, HeadingEase = 1 },
}
-- the test's own hulls: long, wide, tall, and leaned to a third of a right angle
local HULLS: { Hull } = {
	{ length = 9, width = 4, height = 3, tilt = math.rad(15) },
	{ length = 3, width = 8, height = 2, tilt = 0 },
	{ length = 5, width = 5, height = 6, tilt = math.pi / 6 },
}
local ZOOMS = { 0, 0.5, 1, 4, 15, 60, 400 }

-- the highest a corner of the hull's box rises turned by m about its centre
local function topOf(hull: Hull, m: Mat): number
	local most = -math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local x, y, z = sx * hull.width, sy * hull.height, sz * hull.length
				most = math.max(most, m[4] * x + m[5] * y + m[6] * z)
			end
		end
	end
	return most
end

test("the chase camera is above the hull's box and behind it for any zoom, pitch, lean and look point", function()
	for _, cfg in CONFIGS do
		for _, hull in HULLS do
			-- the box turned by its most lean every way, and by any yaw the eased heading lags
			local leans = {}
			for _, a in { -hull.tilt, 0, hull.tilt } do
				for _, b in { -hull.tilt, 0, hull.tilt } do
					for _, yaw in { 0, 0.7, -2.1, math.pi } do
						table.insert(leans, mul(ry(yaw), mul(rx(a), rz(b))))
					end
				end
			end
			for _, zoom in ZOOMS do
				for deg = -90, 90, 15 do
					for _, t in { { 0, 0, 0 }, { 1, hull.height, -hull.length }, { -1, -hull.height, hull.length } } do
						local x, y, z = SkyCarCameraMath.chase(hull, t[1], t[2], t[3], zoom, math.rad(deg), cfg)
						assert(x == t[1], "the camera left the look point's line across the car")
						for _, m in leans do
							assert(
								y >= topOf(hull, m),
								string.format("under or inside the top: zoom %g pitch %d", zoom, deg)
							)
						end
						assert(z > hull.length, string.format("not behind the hull: zoom %g pitch %d", zoom, deg))
						assert(
							z >= 2 * hull.length + cfg.BehindHull - EPS,
							"closer than the half-length and BehindHull behind it"
						)
					end
				end
			end
		end
	end
end)

test("where nothing is in the way the chase keeps the zoom at the pitch", function()
	local cfg, hull = CONFIGS[1], HULLS[1]
	local zoom, pitch = 200, math.rad(30)
	local _, y, z = SkyCarCameraMath.chase(hull, 0, 0, 0, zoom, pitch, cfg)
	assert(math.abs(math.sqrt(y * y + z * z) - zoom) < 1e-9, "the zoom wasn't kept")
	assert(math.abs(math.atan2(y, z) - pitch) < 1e-9, "the pitch wasn't kept")
	-- a pitch past the limit is held at it
	local _, y2, z2 = SkyCarCameraMath.chase(hull, 0, 0, 0, zoom, math.rad(85), cfg)
	assert(math.abs(math.atan2(y2, z2) - math.rad(cfg.LookDownMax)) < 1e-9, "the pitch wasn't held at LookDownMax")
end)

test("the seat view is the zoom's innermost: under SeatZoom", function()
	for _, cfg in CONFIGS do
		assert(SkyCarCameraMath.seat(0, cfg) and SkyCarCameraMath.seat(cfg.SeatZoom / 2, cfg), "no seat view zoomed in")
		assert(not SkyCarCameraMath.seat(cfg.SeatZoom, cfg), "a seat view at SeatZoom")
		assert(not SkyCarCameraMath.seat(cfg.SeatZoom * 10, cfg), "a seat view zoomed out")
	end
end)

test("the chase heading faces the pilot's way on either bench, so behind is away from it", function()
	for _, yaw in { 0, 0.6, -1.9, 3 } do
		-- Root's look for the yaw: CFrame.Angles(0, yaw, 0)'s
		local lx, lz = -math.sin(yaw), -math.cos(yaw)
		for _, sign in { 1, -1 } do
			local h = SkyCarCameraMath.heading(lx, lz, sign)
			-- the frame's look (-Z) is the pilot's facing, sign times Root's look
			assert(math.abs(-math.sin(h) - sign * lx) < EPS, "the facing's x, bench " .. sign)
			assert(math.abs(-math.cos(h) - sign * lz) < EPS, "the facing's z, bench " .. sign)
		end
	end
end)

test("the heading eases the short way round the half turn, never past its target, and snaps with no ease", function()
	local from, to = 3, -3
	local h = from
	for _ = 1, 600 do
		local before = h
		h = SkyCarCameraMath.ease(h, to, 1 / 60, 0.3)
		assert(h >= before - EPS, "it turned the long way round")
	end
	-- -3 is 2 pi - 3 the short way from 3
	assert(math.abs(h - (2 * math.pi - 3)) < 1e-6, "it didn't reach the target the short way: " .. h)
	assert(math.abs(SkyCarCameraMath.ease(1, 2, 1 / 60, 0) - 2) < EPS, "no ease didn't snap")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_camera_math: " .. table.concat(failed, ", "))
end
