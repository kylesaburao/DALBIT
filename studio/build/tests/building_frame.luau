--!strict
-- Offline test of the building frame's number conversions (studio/build/BuildingFrame.luau): at the identity frame
-- every conversion gives Kit.world's numbers exactly (x, z, -y; a direction likewise) and round-trips exactly; at the
-- move's frame (plate (68, 134) on site (1460.116, 231.491), yaw -30.928, raised to 12) the anchor stands where it
-- should, a plate step keeps its length, points and directions round-trip within float error, and the yaw comes back
-- off an Orientation's Y without turning 180 into -180. The Vector3 and CFrame builders (toWorld, toWorldVector,
-- toPlate, cframe, setModel's move) need Roblox's types: studio/build/tests/on_frame.luau checks them on the build mock
-- (setModel at the identity is checked here: it touches nothing). Run from the repo root:
--   luau studio/build/tests/building_frame.luau
-- Prints one line per check and "ALL PASS"; errors on a failure.
local BuildingFrame = require("../BuildingFrame")

type Frame = BuildingFrame.Frame

local IDENTITY: Frame = table.freeze({ plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 })
local MOVE: Frame =
	table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
local TOL = 1e-9 -- studs or degrees: double rounding on values of a few thousand
local POINTS = {
	{ 0, 0, 0 },
	{ 68, 134, 0 },
	{ 240, 240, 24.5 },
	{ -12.25, 300.125, -3.75 },
	{ 1e-3, -7, 91 },
	{ 123.456, 78.9, 0.001 },
}

local passed = 0
local function check(ok: boolean, what: string)
	if not ok then
		error("FAIL " .. what, 2)
	end
	print("ok    " .. what)
	passed += 1
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= TOL
end

local exact, back = true, true
for _, p in POINTS do
	local x, y, z = p[1], p[2], p[3]
	local wx, wy, wz = BuildingFrame.plateToWorld(IDENTITY, x, y, z)
	exact = exact and wx == x and wy == z and wz == -y
	local vx, vy, vz = BuildingFrame.plateVectorToWorld(IDENTITY, x, y, z)
	exact = exact and vx == x and vy == z and vz == -y
	local px, py, pz = BuildingFrame.worldToPlate(IDENTITY, wx, wy, wz)
	local dx, dy, dz = BuildingFrame.worldVectorToPlate(IDENTITY, vx, vy, vz)
	back = back and px == x and py == y and pz == z and dx == x and dy == y and dz == z
end
check(exact, "identity: plate to world is Kit.world's (x, z, -y), points and directions, exactly")
check(back, "identity: world to plate gives every point and direction back exactly")
check(BuildingFrame.isIdentity(IDENTITY) and not BuildingFrame.isIdentity(MOVE), "isIdentity")
local yawsSame = true
for _, deg in { -180, -179.5, -90, -0, 0, 45.25, 180 } do
	yawsSame = yawsSame and BuildingFrame.worldYawToPlate(IDENTITY, deg) == deg
end
check(yawsSame, "identity: an Orientation's Y comes back as it is, -180 and 180 included")
-- The column probe casts along a plan diagonal from its transformed midpoint.
for _, frame in { IDENTITY, MOVE } do
	local p, q = POINTS[2], POINTS[4]
	local x, y, z = BuildingFrame.plateToWorld(frame, p[1], p[2], 0)
	local u, v, w = BuildingFrame.plateToWorld(frame, q[1], q[2], 0)
	local dx, dy, dz = BuildingFrame.plateVectorToWorld(frame, q[1] - p[1], q[2] - p[2], 0)
	check(near(dx, u - x) and near(dy, v - y) and near(dz, w - z), "diagonal ray follows the transformed endpoints")
end

-- a stand-in model that fails on any move (a plain table: no Roblox types offline)
local untouched = {
	PivotTo = function()
		error("FAIL identity: setModel moved the model")
	end,
	GetPivot = function()
		error("FAIL identity: setModel read the pivot")
	end,
}
BuildingFrame.setModel(IDENTITY, 0, untouched :: any)
check(true, "identity: setModel touches nothing")

local wx, wy, wz = BuildingFrame.plateToWorld(MOVE, 68, 134, 0)
check(
	near(wx, 1460.116) and near(wy, 12) and near(wz, -231.491),
	"move: the anchor (68, 134, 0) stands at world (1460.116, 12, -231.491)"
)
local roundTrip, lengths = true, true
for _, p in POINTS do
	local x, y, z = p[1], p[2], p[3]
	local px, py, pz = BuildingFrame.worldToPlate(MOVE, BuildingFrame.plateToWorld(MOVE, x, y, z))
	local dx, dy, dz = BuildingFrame.worldVectorToPlate(MOVE, BuildingFrame.plateVectorToWorld(MOVE, x, y, z))
	roundTrip = roundTrip
		and near(px, x)
		and near(py, y)
		and near(pz, z)
		and near(dx, x)
		and near(dy, y)
		and near(dz, z)
	local vx, vy, vz = BuildingFrame.plateVectorToWorld(MOVE, x, y, z)
	lengths = lengths and near(vx * vx + vy * vy + vz * vz, x * x + y * y + z * z)
end
check(roundTrip, "move: points and directions round-trip")
check(lengths, "move: a direction keeps its length")
local ax, _, az = BuildingFrame.plateVectorToWorld(MOVE, 1, 0, 0)
check(near(math.deg(math.atan2(-az, ax)), MOVE.yaw), "move: plan +x turns by the yaw, counter-clockwise in plan")
check(near(BuildingFrame.yawRadians(MOVE), math.rad(MOVE.yaw)), "yawRadians")
check(near(BuildingFrame.worldYawToPlate(MOVE, -30.928 + 10), 10), "move: the yaw comes off an Orientation's Y")
check(near(BuildingFrame.worldYawToPlate(MOVE, 160), 160 - MOVE.yaw - 360), "move: past 180 it comes back by a turn")
check(BuildingFrame.worldYawToPlate(MOVE, -180 + MOVE.yaw) == -180, "move: -180 stays -180, not 180")
check(near(BuildingFrame.worldYawToPlate(MOVE, 180 + MOVE.yaw), 180), "move: 180 stays 180, not -180")

print(string.format("ALL PASS (%d checks)", passed))
