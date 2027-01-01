--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_plumbing.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidencePlumbing.luau
-- Check the shared fittings turn into the room, stand at their mounting
-- level and leave the wall behind the shower clear.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, plumbingSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local plumbing = Mock.load(plumbingSrc, "ResidencePlumbing", { ResidenceNative = N, Residence93Form = Form })
local root = Mock.new("Folder")
local scale, tol = N.MetresPerStud, Kit.Detail.JOINT_TOL
local function part(model: Model, key: string): BasePart
	local item = assert(model:FindFirstChild(key), key)
	assert(item:IsA("BasePart") and item.Anchored, key)
	return item
end
for _, yaw in { 0, 90, -90, 180 } do
	local u, v = N.Plan.Pool.u0, N.Plan.Pool.v0
	local frame = N.cf(u, v, 0, yaw)
	local height = N.Plan.Core.baseTop
	local bowl = plumbing.basin(root, u, v, height, yaw)
	local base = part(bowl, "Porcelain")
	assert(
		math.abs(frame:PointToObjectSpace(base.Position).Y - base.Size.Y / 2 - height / scale) < tol,
		"basin on worktop"
	)
	assert(frame:PointToObjectSpace(part(bowl, "Mixer").Position).Z > base.Size.Z / 2, "mixer behind basin")
	local wc = plumbing.WC(root, u, v, yaw)
	assert(frame:PointToObjectSpace(part(wc, "Lid").Position).Z < 0, "WC faces out")
	local shower = plumbing.shower(root, u, v, yaw)
	local plate = part(shower, "Backplate")
	assert(math.abs(frame:PointToObjectSpace(plate.Position).Z + plate.Size.Z / 2) < tol, "plate against wall")
	assert(frame:PointToObjectSpace(part(shower, "RainHead").Position).Z < 0, "shower projects into room")
end
print("PASS residence plumbing, wet fittings on all four wall orientations")
