--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_east.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93EastDetails.luau studio/build/Build/Residence93EastCabinets.luau studio/build/Build/Residence93SuitesFit.luau
-- Check fitted furniture and bindings in the offline construction frame.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, furnitureSrc, decorSrc, actionSrc, detailSrc, caseSrc, fitSrc =
	...
local Mock = require("../../context/tests/seoul_mock")
local Names = require("../Build/Residence93Names")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local modules: { [string]: unknown } = {
	ResidenceNative = N,
	Residence93Names = Names,
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
}
local function load(name: string, src: string)
	local m = Mock.load(src, name, modules)
	modules[name] = m
	return m
end
load("ResidenceFurniture", furnitureSrc)
load("ResidenceSocialDecor", decorSrc)
load("Residence93", actionSrc)
load("Residence93SuitesFit", fitSrc)
local A: typeof(require("../Build/Residence93EastDetails")) = load("Residence93EastDetails", detailSrc)
local C: typeof(require("../Build/Residence93EastCabinets")) = load("Residence93EastCabinets", caseSrc)
local function target(p: BasePart): Instance
	local ref = p:FindFirstChild(Names.Ref.Target)
	assert(ref and ref:IsA("ObjectValue") and ref.Value, p:GetFullName())
	return ref.Value
end
local function checkCase(kind: string, h: number)
	local test = Mock.new("Folder")
	local bay = C.case(test, 0, 0, -90, 2.4, 0.62, h, kind)
	local buttons = 0
	for _, p in bay:GetDescendants() do
		if p:IsA("BasePart") then
			assert(p.Anchored and math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0, p:GetFullName())
			local up = N.cf(0, 0, 0):PointToObjectSpace(p.Position).Y
			assert(up <= h / N.MetresPerStud + Kit.Detail.JOINT_TOL, p:GetFullName())
			if p:HasTag(Names.Tag.Button) then
				buttons += 1
				assert(p:IsDescendantOf(target(p)), "handle and leaf must move together")
				local travel = p:GetAttribute(Names.Attr.Travel) :: Vector3
				assert(travel.X > 0 and math.abs(travel.Z) < Kit.Detail.JOINT_TOL, "slide within tracks")
			end
		end
	end
	assert(buttons > 0, "no sliding front for " .. kind)
end
for _, stock in C.Stock do
	assert(type(stock) == "string", "stock type")
	checkCase(stock, if stock == C.Stock.Coats then 2.15 else 0.88)
end
local group = A.sofa(Mock.new("Folder"), 0, 0, 45, 3.4, 1.3, 3, N.P.OatmealLinen)
local paired = 0
for _, p in group:GetChildren() do
	if p:IsA("Seat") then
		assert(p:HasTag(Names.Tag.Seat))
		local partner = p:FindFirstChild(Names.Ref.Partner)
		if partner and partner:IsA("ObjectValue") then
			paired += 1
			local mate = partner.Value
			assert(mate and mate:IsA("Seat") and mate ~= p, "partner reference")
			local side = p:GetAttribute(Names.Attr.Side)
			assert(
				type(side) == "number" and side * p.CFrame:PointToObjectSpace(mate.Position).X < 0,
				"left-right order"
			)
		end
	end
end
assert(paired == 2, "one pair and a single")
print("PASS residence east cabinetry, orientation and seating")
