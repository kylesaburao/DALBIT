--!strict
-- Offline tests for the seated arm's rules (ReplicatedStorage/DalbitFood/HandArmRules.luau): the arm's length, the
-- lean it needs and reach or not, the rest point on each side, the cone and length clamp, the eased blend, the pole and a tap's hold. Run from
-- the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hand_arm_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tuning below is
-- the tests' own (Kit.Food.Hand.Seated's shape, not its numbers).
local HandArmRules = require("../HandArmRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local result = table.pack(pcall(fn))
	local ok, err = result[1], result[2]
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local EPS = 1e-6
local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end
local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

local T: HandArmRules.Tuning = {
	RestAhead = 1,
	RestIn = 0.5,
	RestLift = 0.5,
	ReachEase = 0.2,
	RestEase = 0.4,
	EaseLeft = 0.05,
	ConeAngle = 60,
	ConeDip = 30,
	ArmLength = 1,
	LeanMax = 60,
	PoleOut = 2,
	PoleDown = 1,
	TapHold = 0.5,
}
-- a shoulder 2 over the table top at the origin, facing -z
local S: HandArmRules.Shoulder = { x = 0, y = 2, z = 0, fx = 0, fz = -1 }
local REACH = 3
-- an arm of REACH, the shoulder 1 over the waist
local BODY: HandArmRules.Body = { arm = REACH, lift = 1 }
local function dist(ax: number, ay: number, az: number, bx: number, by: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2 + (az - bz) ^ 2)
end

local function angleFromAxis(x: number, y: number, z: number): number
	local dx, dy, dz = x - S.x, y - S.y, z - S.z
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	local dip = math.rad(T.ConeDip)
	local ax, ay, az = S.fx * math.cos(dip), -math.sin(dip), S.fz * math.cos(dip)
	return math.deg(math.acos(math.clamp((dx * ax + dy * ay + dz * az) / len, -1, 1)))
end

test("armLength: the chain times ArmLength", function()
	near(HandArmRules.armLength(2, T), 2 * T.ArmLength)
end)

test("leaned: none keeps the shoulder; the full lean turns it LeanMax about the waist, ahead and down", function()
	local x, y, z = HandArmRules.leaned(S, BODY, 0, T)
	near(x, S.x)
	near(y, S.y)
	near(z, S.z)
	x, y, z = HandArmRules.leaned(S, BODY, 1, T)
	local a = math.rad(T.LeanMax)
	near(z, S.z - BODY.lift * math.sin(a), "ahead (-z)")
	near(y, S.y - BODY.lift * (1 - math.cos(a)), "lower")
	near(dist(x, y, z, S.x, S.y - BODY.lift, S.z), BODY.lift, "on the waist's circle")
end)

test("leanFor: no lean within the arm, the least lean past it, none reaches past the full lean", function()
	local share, ok = HandArmRules.leanFor(S, BODY, 0, 1, -2, T)
	near(share, 0)
	truthy(ok, "within the arm")
	share, ok = HandArmRules.leanFor(S, BODY, 0, 0, -3.3, T)
	truthy(ok and share > 0 and share < 1, "a little past the arm leans part way")
	local x, y, z = HandArmRules.leaned(S, BODY, share, T)
	truthy(dist(x, y, z, 0, 0, -3.3) <= REACH, "and that lean reaches it")
	share, ok = HandArmRules.leanFor(S, BODY, 0, 0, -9, T)
	near(share, 1)
	truthy(not ok, "too far for any lean")
end)

test("rest: ahead of the shoulder, toward the middle on either side, low over the top", function()
	local x, y, z = HandArmRules.rest(S, 1, T)
	near(x, -T.RestIn, "a right hand rests left of its shoulder")
	near(y, T.RestLift)
	near(z, -T.RestAhead)
	local lx = HandArmRules.rest(S, -1, T)
	near(lx, T.RestIn, "a left hand rests right of its shoulder")
end)

test("clamp: a point inside the cone and reach is kept", function()
	local x, y, z = HandArmRules.clamp(S, 0.3, 1, -1.5, REACH, T)
	near(x, 0.3)
	near(y, 1)
	near(z, -1.5)
end)

test("clamp: past the reach comes back to the reach, same way", function()
	local x, y, z = HandArmRules.clamp(S, 0, 0, -6, REACH, T)
	local dx, dy, dz = x - S.x, y - S.y, z - S.z
	near(math.sqrt(dx * dx + dy * dy + dz * dz), REACH)
	near(dx, 0)
	truthy(dz < 0 and dy < 0, "still ahead and down")
end)

test("clamp: behind the shoulder turns onto the cone's edge, never backwards", function()
	local x, y, z = HandArmRules.clamp(S, 0, 2, 2, REACH, T)
	near(angleFromAxis(x, y, z), T.ConeAngle, "on the edge")
	truthy(z < S.z, "ahead of the shoulder")
	local bx, by, bz = HandArmRules.clamp(S, 3, 2, 1, REACH, T)
	near(angleFromAxis(bx, by, bz), T.ConeAngle, "a far-side point too")
	truthy(bz < S.z and bx > 0, "ahead, on its own side")
end)

test("clamp: the point straight opposite the axis takes the axis", function()
	local dip = math.rad(T.ConeDip)
	local x, y, z = HandArmRules.clamp(S, 0, 2 + math.sin(dip), math.cos(dip), REACH, T)
	near(angleFromAxis(x, y, z), 0)
end)

test("ease: toward 1 while usable over ReachEase, back toward 0 over RestEase, never a snap", function()
	near(HandArmRules.ease(0, true, T.ReachEase, T), 1 - T.EaseLeft, "EaseLeft of the gap left after ReachEase")
	near(HandArmRules.ease(1, false, T.RestEase, T), T.EaseLeft, "and back after RestEase")
	local b = HandArmRules.ease(0, true, 1 / 60, T)
	truthy(b > 0 and b < 0.5, "one frame moves a little")
	near(HandArmRules.ease(0.4, true, 0, T), 0.4, "no time, no move")
end)

test("point: blend 0 is the rest, blend 1 the aim, both clamped", function()
	local aim = { x = 0.5, y = 0.3, z = -1.5 }
	local rx, ry, rz = HandArmRules.rest(S, 1, T)
	local x, y, z = HandArmRules.point(S, BODY, 1, aim, 0, T)
	near(x, rx)
	near(y, ry)
	near(z, rz)
	x, y, z = HandArmRules.point(S, BODY, 1, aim, 1, T)
	near(x, aim.x)
	near(y, aim.y)
	near(z, aim.z)
	local far = { x = 0, y = 0, z = -9 }
	local lean
	x, y, z, lean = HandArmRules.point(S, BODY, 1, far, 1, T)
	near(lean, 1, "a far aim leans all the way")
	local lx, ly, lz = HandArmRules.leaned(S, BODY, 1, T)
	near(dist(x, y, z, lx, ly, lz), REACH, "and stops at the arm's length from the leant shoulder")
end)

test("pole: out to the arm's side and down", function()
	local x, y, z = HandArmRules.pole(1, T)
	near(x, T.PoleOut)
	near(y, -T.PoleDown)
	near(z, 0)
	near((HandArmRules.pole(-1, T)), -T.PoleOut)
end)

test("tapHolds: a phone's tap holds the reach TapHold seconds, then rests; no tap, no reach", function()
	truthy(HandArmRules.tapHolds(10, 10 - T.TapHold / 2, T), "within the hold")
	truthy(not HandArmRules.tapHolds(10, 10 - T.TapHold * 2, T), "past it")
	truthy(not HandArmRules.tapHolds(10, nil, T), "no tap yet")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hand_arm_rules: " .. table.concat(failed, ", "))
end
