--!strict
-- Offline tests for the sky car camera's rotation (ReplicatedStorage.DalbitSkyCar.SkyCarCameraMath). They catch a jump
-- at the sit (the rotation not taken from that moment), a turn composed the wrong way round (the sit's rotation not
-- taken off first), a REDUCE MOTION rotation that keeps the car's bank or pitch or loses or flips its heading, a nose-up
-- or nose-down car with no heading, and a rotation that is not a rotation. Matrices come from the test's own angle
-- builders (Roblox's CFrame.Angles conventions), as plain numbers. Run from the repo root:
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_camera_math: " .. table.concat(failed, ", "))
end
