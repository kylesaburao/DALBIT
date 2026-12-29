--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_joinery.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentreJoinery.luau studio/build/Build/DataCentreRounded.luau studio/build/Build/DataCentreAppliances.luau
-- Native unions retain the first operand's frame. Reconstruct each member's
-- position after cloning so a displaced origin cannot hide behind a mock box.
local kitSrc, nativeSrc, joinerySrc, roundedSrc, applianceSrc = ...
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
	for _, piece in parts do
		piece.Parent = nil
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
local seat = Mock.new("Model")
J.wrap(seat, 0)
for _, name in { "Bentwood", "Saddle" } do
	local arc = operands[seat:FindFirstChild(name)]
	assert(#arc >= K.PerchFacets, "missing stool chords")
	local first = base:PointToObjectSpace(arc[1].Position)
	local last = base:PointToObjectSpace(arc[K.PerchFacets].Position)
	local mid = base:PointToObjectSpace(arc[K.PerchFacets / 2].Position)
	assert(first.X * last.X < 0 and mid.Z < first.Z and first.Z < 0, "wrap direction")
end
local desk = Mock.new("Model")
J.library(desk, stock, 0, 0, Kit.Plan.TABLE_TOP_Z * scale)
local surface, blotter = desk:FindFirstChild("Worktop"), desk:FindFirstChild("Blotter")
assert(#operands[surface] == 6 and #operands[blotter] == 6, "two radiused layers")
assert(surface.Size.X > blotter.Size.X and surface.Size.Z > blotter.Size.Z, "blotter overhang")
assert(
	math.abs((blotter.Position.Y - surface.Position.Y) - (blotter.Size.Y + surface.Size.Y) / 2) < Kit.Detail.JOINT_TOL,
	"unseated blotter"
)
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

-- Check both handed shells against the chord plane. Inside and outside
-- finishes should touch opposite faces and stay under the cap.
for _, at in K.Lounges[1].crescents do
	local m = Mock.new("Model")
	local rear, core = K.CrescentRadius + 0.35, 0.095 - 2 * K.FluteDepth
	local deck = (Kit.Plan.SEAT_Z - Kit.Detail.CUSHION_T) * scale
	J.clad(m, at, rear, core, deck)
	local staves = operands[m:FindFirstChild("BoothStave")]
	local pads = operands[m:FindFirstChild("BentBack")]
	assert(#staves == K.CrescentCount * K.FlutesPerSeat and #pads == 2 * K.CrescentCount, "missing staves or pads")
	for i, pad in pads do
		local angle = math.rad(90 + (1.5 - i) * K.CrescentPitch / 2)
		local mid = rear * math.cos(math.rad(K.CrescentPitch / 4))
		local function face(p: BasePart, sign: number)
			local pos = base:PointToObjectSpace(p.Position) * scale
			local x, y = (pos.X - at.x) * math.sign(at.x), -pos.Z - at.y
			local r = x * math.cos(angle) + y * math.sin(angle)
			local d = (r - mid) * sign
			assert(math.abs(d - p.Size.Z * scale / 2 - core / 2) < tolerance, "unseated booth trim")
			assert(d + p.Size.Z * scale / 2 < 0.11 / 2, "outside cap")
		end
		face(pad, -1)
		local countPerFacet = K.FlutesPerSeat / 2
		for j = 1, countPerFacet do
			face(staves[(i - 1) * countPerFacet + j], 1)
		end
	end
end
print("PASS", #K.Lounges[1].crescents, "clad shells")

-- Inspect the local assembly before its final pivot into each lounge.
local native = table.clone(N)
native.model = function(parent: Instance, name: string)
	local m = N.model(parent, name)
	m.PivotTo = function() end
	return m
end
local legends, rearLegends = 0, 0
local appliances = Mock.load(applianceSrc, "Appliances", {
	DataCentreNative = native,
	DataCentreLight = require("../Build/DataCentreLightLayout"),
	DataCentreKitRooms = K,
	Circulation = {
		sign = function(parent, name, _axis, _at, _c, _out, _z, _w, _text, _line, opts)
			assert(parent.Name == "Dispenser" and name == "Legend", "machine sign owner")
			assert(opts.light == K.PlateLightInfluence, "machine lettering")
			legends += 1
			if opts.plate == N.P.Fin then
				rearLegends += 1
			end
			return Mock.new("Part")
		end,
	},
	DataCentreUnion = U,
	DataCentreJoinery = J,
})
for i in K.Lounges do
	legends, rearLegends = 0, 0
	local root = Mock.new("Model")
	appliances.build(root, i, stock)
	assert(legends == 5 and rearLegends == 1, "four front plates and a rear sign per machine")
	local dispenser = root:FindFirstChild("Dispenser")
	local flap = dispenser:FindFirstChild("Bin")
	if i == 1 then
		local hopper = operands[dispenser:FindFirstChild("Hopper")]
		assert(#hopper == K.Station.HopperSteps + 1 and hopper[1].Size.Y < hopper[#hopper].Size.Y, "hopper taper")
		assert(#operands[dispenser:FindFirstChild("Knurl")] == K.Station.HopperFins, "drum rim")
	end
	local front = -base:PointToObjectSpace(flap.Position).Z + flap.Size.Z / 2
	assert(flap.Color == N.P.Hood[2] and front * scale < K.MachineDepth / 2, "dark recessed return")
	local rails = 0
	for _, part in dispenser:GetChildren() do
		if part.Name == "ReturnTrim" then
			local y = -base:PointToObjectSpace(part.Position).Z
			assert(
				part.Color == N.P.Brass[2] and math.abs(y - part.Size.Y / 2 - front) < Kit.Detail.JOINT_TOL,
				"unseated brass lip"
			)
			assert(
				math.abs((y + part.Size.Y / 2) * scale - K.MachineDepth / 2) < tolerance,
				"return trim projects into queue"
			)
			rails += 1
		end
	end
	assert(rails == 4, "open return frame")
end
print("PASS", #K.Lounges, "recessed cup returns")
