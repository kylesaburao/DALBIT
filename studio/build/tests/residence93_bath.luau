--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_bath.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93SuitesFit.luau studio/build/Build/Residence93Bath.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furnitureSrc, plumbingSrc, bindingSrc, fitSrc, bathSrc =
	...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local Names = require("../Build/Residence93Names")
local deps = {
	ResidenceNative = N,
	Residence93Form = Form,
	Residence93Names = Names,
	ResidenceRooms = require("../Build/ResidenceRooms"),
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidencePrivatePlan = require("../Build/ResidencePrivatePlan"),
}
deps.ResidenceFurniture = Mock.load(furnitureSrc, "ResidenceFurniture", deps)
deps.ResidencePlumbing = Mock.load(plumbingSrc, "ResidencePlumbing", deps)
deps.Residence93 = Mock.load(bindingSrc, "Residence93", deps)
deps.Residence93SuitesFit = Mock.load(fitSrc, "Residence93SuitesFit", deps)
local Bath = Mock.load(bathSrc, "Residence93Bath", deps)
local root = Mock.new("Folder")
local T, A = Names.Tag, Names.Attr
local function tagged(model: Model, tag: string, kind: string?): { Instance }
	local list = {}
	for _, p in model:GetDescendants() do
		if p:HasTag(tag) and (kind == nil or p:GetAttribute(A.Kind) == kind) then
			table.insert(list, p)
		end
	end
	return list
end
for i, yaw in { 0, 90, 180, -90 } do
	local count = 1 + i % 2
	local room = Names.Room.PrimaryBath
	local wc = Bath.wc(root, room, 0, 0, yaw)
	assert(
		#tagged(wc, T.Seat, Names.Pose.WC) == 1 and #tagged(wc, T.Device) == 0 and #tagged(wc, T.Button) == 0,
		"WC seating only"
	)
	local vanity = Bath.vanity(root, room, 0, 0, yaw, count * 1.7)
	assert(#tagged(vanity, T.Mirror) == count and #tagged(vanity, T.Light) == count, "lit dressing mirrors")
	assert(#tagged(vanity, T.Button, Names.Slide.Drawer) == count, "operable linen drawers")
	local tub = Bath.bath(root, room, 0, 0, yaw, 2.8, 1.8, count)
	assert(#tagged(tub, T.Water) == 1 and #tagged(tub, T.Seat, Names.Pose.Soak) == count, "immersed seats")
	assert(#tagged(tub, T.Device, Names.Device.Jet) == (if count == 2 then 4 else 0), "primary jacuzzi outlets")
	local shower = Bath.shower(root, room, 0, 0, yaw, 3.2, 2.3, count)
	assert(#tagged(shower, T.Device, Names.Device.Shower) == count, "rain controls")
	local buttons = tagged(shower, T.Button, Names.Slide.ShowerDoor)
	local button = buttons[1]
	assert(#buttons == 1 and button:IsA("BasePart"), "one pull per leaf")
	local ref = assert(button:FindFirstChild(Names.Ref.Target))
	assert(ref:IsA("ObjectValue") and ref.Value ~= nil and ref.Value:IsDescendantOf(shower), "door stays in enclosure")
	local leaf = assert(ref.Value:FindFirstChild("Leaf"))
	local fixed = assert(shower:FindFirstChild("Fixed"))
	assert(leaf:IsA("BasePart") and fixed:IsA("BasePart"), "both shower panes")
	local travel = button.CFrame:VectorToWorldSpace(button:GetAttribute(A.Travel) :: Vector3)
	local offset = leaf.CFrame:VectorToObjectSpace(fixed.Position - leaf.Position - travel)
	assert(
		math.abs(offset.X) < Kit.Detail.JOINT_TOL and math.abs(offset.Z) > leaf.Size.Z,
		"leaf stacks clear of fixed pane"
	)
end
print("PASS residence93 bath: WC seats, mirrors, enclosed rain controls, sliding leaves and immersion")
