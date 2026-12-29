--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_joinery.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentreJoinery.luau studio/build/Build/DataCentreRounded.luau
-- Native unions retain the first operand's frame. Reconstruct each member's
-- position after cloning so a displaced origin cannot hide behind a mock box.
local kitSrc, nativeSrc, joinerySrc, roundedSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local K = require("../Build/DataCentreKitRooms")
local A = require("../Build/DataCentreLayout")
local Kit = Mock.kit(kitSrc)
local N = Mock.load(nativeSrc, "Native", {
	["../Kit"] = Kit,
	["../BuildingFrame"] = require("../BuildingFrame"),
	Common = {},
	DataCentreLayout = A,
})
local operands: { [BasePart]: { BasePart } } = {}
local function proxy(parts: { BasePart }): BasePart
	local union = Mock.new("UnionOperation")
	local first = parts[1]
	union.CFrame, union.Size, union.Name = first.CFrame, first.Size, first.Name
	union.Clone = function()
		return proxy(parts)
	end
	operands[union] = parts
	return union
end
local U = { join = proxy }
local identity = "local CFrame = setmetatable({identity = CFrame.new(0, 0, 0)}, {__index = CFrame})\n"
local rounded = Mock.load(identity .. roundedSrc, "Rounded", {
	DataCentreNative = N,
	DataCentreKitSuspension = require("../Build/DataCentreKitSuspension"),
	DataCentreUnion = U,
})
local J = Mock.load(joinerySrc, "Joinery", {
	DataCentreNative = N,
	DataCentreKitRooms = K,
	DataCentreRounded = rounded,
	DataCentreUnion = U,
})
local stock = J.new(Mock.new("Folder"))
local scale = N.MetresPerStud
local tolerance = Kit.Detail.JOINT_TOL * scale
local base = N.cf(0, 0, 0)
local function centre(part: BasePart, index: number, ratio: number): Vector3
	local pieces = operands[part]
	local localPoint = pieces[1].CFrame:PointToObjectSpace(pieces[index].Position)
	return part.CFrame * (localPoint * ratio)
end
local top = Kit.Plan.COUNTER_Z * scale
local count = 0
for _, side in { -1, 1 } do
	local model = Mock.new("Model")
	J.counter(model, stock, side * K.BarX, top)
	for _, part in model:GetChildren() do
		if part.Name == "BarFascia" then
			local lo = centre(part, 1, 1)
			local hi = centre(part, K.BarFlutes, 1)
			local midpoint = base:PointToObjectSpace((lo + hi) / 2) * scale
			assert(math.abs(midpoint.X - side * K.BarX) < tolerance, "off-centre W2 slats")
			assert(
				math.abs(math.abs(-midpoint.Z - K.BarY) - (K.BarBaseDepth + K.BarRib) / 2) < tolerance,
				"W2 front or rear face"
			)
			count += 1
		end
	end
end
assert(count == 4, "both faces of both counters")
for index, bay in A.cafes do
	local diameter = (0.35 + 0.03 * index)
	local model = Mock.new("Model")
	local globe =
		N.boxAt(model, "Globe", bay.anchor[1], bay.anchor[2], K.Canopy, diameter, diameter, diameter, bay.yaw, N.P.Glow)
	J.binding(model, stock, globe)
	local bands = model:FindFirstChild("Binding")
	assert(#operands[bands] == K.LampBands, "rib count")
	local ratio = bands.Size.X / stock.bands.Size.X
	assert(math.abs(ratio - globe.Size.X / 2) < Kit.Detail.JOINT_TOL, "binding scale")
	local low, high = math.huge, -math.huge
	for i in operands[bands] do
		local p = globe.CFrame:PointToObjectSpace(centre(bands, i, ratio)) * scale
		assert(math.abs(p.X) < tolerance and math.abs(p.Z) < tolerance, "binding axis")
		low, high = math.min(low, p.Y), math.max(high, p.Y)
	end
	assert(low < 0 and high > 0 and math.abs(high + low) < tolerance, "off-centre shade ribs")
end
print("PASS", count, "W2 fluted faces and shade axes at", #A.cafes, "bay transforms")
