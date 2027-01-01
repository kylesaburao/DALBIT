--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_furniture.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furnitureSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local F: typeof(require("../Build/ResidenceFurniture")) =
	Mock.load(furnitureSrc, "ResidenceFurniture", { ResidenceNative = N, Residence93Form = Form })
local root = Mock.new("Folder")
local S, tol = N.MetresPerStud, Kit.Detail.JOINT_TOL
local u, v = N.Plan.Pool.u0, N.Plan.Pool.v0
local yaw = 45 -- dining chamfer
local frame = N.cf(u, v, 0, yaw)
local function check(model: Model, seats: number, base: number, top: number?)
	local low, high, count = math.huge, -math.huge, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local size = part.Size
			assert(part.Anchored and math.min(size.X, size.Y, size.Z) > 0, part:GetFullName())
			local y = frame:PointToObjectSpace(part.Position).Y
			local dy = (
				math.abs(part.CFrame.RightVector.Y) * size.X
				+ math.abs(part.CFrame.UpVector.Y) * size.Y
				+ math.abs(part.CFrame.LookVector.Y) * size.Z
			) / 2
			low = math.min(low, y - dy)
			high = math.max(high, y + dy)
			if part:IsA("Seat") then
				assert(part.CanTouch and part.CanCollide and part.CFrame.LookVector == frame.LookVector, "working seat")
				count += 1
			end
		end
	end
	assert(math.abs(low - base / S) < tol, model.Name .. " floor")
	if top ~= nil then
		assert(math.abs(high - top / S) < tol, model.Name .. " finish")
	end
	assert(count == seats, model.Name .. " seats")
end
local w, d, z = Kit.Plan.CHAIR_W * S, Kit.Plan.CHAIR_DEPTH * S, Kit.Plan.TABLE_TOP_Z * S
local width = 4 * w
check(F.chair(root, u, v, yaw), 1, 0, nil)
check(F.sofa(root, u, v, yaw, width, 2 * d, 3), 3, 0, nil)
check(F.bench(root, u, v, yaw, width, d, 4), 4, 0, Kit.Plan.SEAT_Z * S)
check(F.stool(root, u, v, yaw, w, d, z), 1, 0, z)
check(F.desk(root, u, v, yaw, width, d, z), 0, 0, z)
check(F.cabinet(root, u, v, yaw, width, d, z), 0, 0, z)
check(F.shelf(root, u, v, yaw, width, d, 3 * z), 0, 0, 3 * z)
check(F.planter(root, u, v, yaw, w / 2, 2 * z), 0, 0, 2 * z)
check(F.lamp(root, u, v, yaw, z, z), 0, z, 2 * z)
local surface = F.surface(root, u, v, yaw, w, d, 0, z, N.P.Oak)
assert(not surface.CanCollide and surface.Anchored, "decorative surface")
local x, y = F.offset(u, v, -90, 0, d)
assert(math.abs(x - u - d) < tol and y == v, "east-facing cabinet")
print("PASS residence furniture floor support, finish heights and oriented Seat pads")
