--!strict
-- Run from the root:
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_frame.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentreFrame.luau
local kitSrc, facadeSrc, commonSrc, nativeSrc, frameSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local BuildingFrame = require("../BuildingFrame")
local Layout = require("../Build/DataCentreLayout")
local Details = require("../Build/DataCentreKitFrame")
local Tower = require("../../context/SeoulPlanTowers4")
local Kit = Mock.kit(kitSrc)
local facade = Mock.load(facadeSrc, "Facade", { Kit = Kit })
local common = Mock.load(commonSrc, "Common", { ["../Kit"] = Kit, Facade = facade })
local native = Mock.load(
	nativeSrc,
	"Native",
	{ ["../Kit"] = Kit, ["../BuildingFrame"] = BuildingFrame, Common = common, DataCentreLayout = Layout }
)
local frame = Mock.load(frameSrc, "Frame", { DataCentreNative = native, DataCentreKitFrame = Details })
local root = Mock.new("Folder")
frame.build(root)
local parts = {}
local count = 0
for _, part in root:GetDescendants() do
	if part:IsA("BasePart") then
		assert(part.Anchored and part.Locked and part:GetAttribute(Kit.STRUCTURAL), part.Name .. " missing lock")
		assert(math.min(part.Size.X, part.Size.Y, part.Size.Z) > 0, part.Name .. " degenerate")
		count += 1
		local list = parts[part.Name] or {}
		table.insert(list, part)
		parts[part.Name] = list
	end
end
print("Frame parts", count)
assert(#parts.Pier == #Layout.grid.U * #Layout.grid.V, "pier count")
assert(#parts.HeadSeat == #Kit.Plan.COLS + 1, "BBQ bearings including cruciform")
assert(#parts.EquipmentBearing == #Layout.rows, "equipment seats")
assert(#parts.HangerSeat == #Layout.hangers, "room suspension")
assert(#parts.Outlook == #Layout.windows, "outlook count")

-- Existing lower post tops, independent of the new bearing table. Compare in
-- world coordinates. Each shoe centre must bear on a distinct square post.
local Context = require("../../context/ContextPlan")
local posts = {}
for _, row in Tower.Rows.Parts do
	if
		row[5] == Details.PostWidth
		and row[6] == Details.PostWidth
		and row[4] + row[7] / 2 + Context.GROUND_Z == Details.CapPostHead
	then
		table.insert(posts, row)
	end
end
assert(#parts.PostShoe == #Details.postHeads(), "post shoe count")
for _, p in parts.PostShoe do
	local x, y, z = BuildingFrame.plateToWorld(Kit.Building, p.Position.X, -p.Position.Z, p.Position.Y)
	local match: number? = nil
	for i, row in posts do
		if math.abs(x - row[2]) < row[5] / 2 and math.abs(z + row[3]) < row[6] / 2 then
			match = i
			break
		end
	end
	assert(match ~= nil, "unsupported post")
	assert(y - p.Size.Y / 2 == Details.CapPostHead, "post shoe bottom")
	table.remove(posts, match)
end
local function upper(p: BasePart): (number, number, number)
	local x, y, z = BuildingFrame.plateToWorld(Kit.Building, p.Position.X, -p.Position.Z, p.Position.Y)
	local u, v = BuildingFrame.worldToPlate(Kit.GroundHall, x, y, z)
	return (u - Kit.GroundHall.plateX) * native.MetresPerStud, (v - Kit.GroundHall.plateY) * native.MetresPerStud, y
end
local function near(x: number, y: number): boolean
	return math.abs(x - y) < Kit.Detail.JOINT_TOL * native.MetresPerStud
end
for i, p in parts.Outlook do
	local w = Layout.windows[i]
	local u, v, h = upper(p)
	local d = Details.Glass / 2
	local a, b = w.opening[1], w.opening[2]
	assert(
		near(u, (a[1] + b[1]) / 2 - d * (b[2] - a[2]) / w.width)
			and near(v, (a[2] + b[2]) / 2 + d * (b[1] - a[1]) / w.width),
		"liner position"
	)
	assert(near(p.Size.X * native.MetresPerStud, w.width), "outlook width")
	assert(near((h - p.Size.Y / 2 - Kit.DataCentre.MachineY) * native.MetresPerStud, w.clear[1]), "sill")
	assert(near((h + p.Size.Y / 2 - Kit.DataCentre.MachineY) * native.MetresPerStud, w.clear[2]), "head")
	assert(p.CanCollide and p.Transparency == 1, "outlook collision behind tower glass")
end
for _, p in parts.Pier do
	local u, v = upper(p)
	assert(near(p.Size.Y / 2, Kit.Plan.COL_R), "pier radius")
	local match = false
	for _, circle in Layout.circles do
		if circle[4] == p.Parent.Name then
			match = near(u, circle[1] :: number) and near(v, circle[2] :: number)
		end
	end
	assert(match, "pier grid " .. p.Parent.Name)
end
print("PASS frame on existing tower posts, full pier grid and outlooks")

local function hasSeat(u: number, v: number): boolean
	local point = native.cf(u, v, Layout.heights.trusses[1] + Details.PinSeat).Position
	for _, beam in parts.Channel do
		local p = beam.CFrame:PointToObjectSpace(point)
		if
			math.abs(p.X) <= beam.Size.X / 2
			and math.abs(p.Z) <= beam.Size.Z / 2
			and math.abs(p.Y) <= beam.Size.Y / 2 + Kit.Detail.JOINT_TOL
		then
			return true
		end
	end
	return false
end
for _, p in Layout.walkwayPins do
	assert(hasSeat(p[1], p[2]), "walkway pin misses roof")
end
local apron = Kit.DataCentre.LocalApron
assert(hasSeat(apron[1], apron[4]) and hasSeat(apron[3], apron[4]), "lift apron pick-ups")
print("PASS suspension coverage")

-- All transfer steel is buried between the existing slab faces. Height is
-- along local X for the mitre wedges and cylindrical bearings, Y for beams.
local function ends(p: BasePart): (number, number)
	local axis = if p:IsA("WedgePart") or (p:IsA("Part") and p.Shape == parts.Pier[1].Shape) then p.Size.X else p.Size.Y
	local y = p.Position.Y + Kit.Building.y0
	return y - axis / 2, y + axis / 2
end
local underside = Kit.Plan.Z_DECK_TOP + Kit.Building.y0
for _, name in { "Spreader", "TransferRing", "TransferRingCorner", "TransferGirder", "ShaftTrim" } do
	for _, p in parts[name] do
		local low, high = ends(p)
		assert(
			low > underside + Kit.Detail.COPLANAR_TOL and high < Details.UpperSlab - Kit.Detail.COPLANAR_TOL,
			name .. " exposed at slab face"
		)
	end
end
local shoeLevel = ends(parts.Spreader[1])
for _, name in { "PostShoe", "HeadSeat" } do
	for _, p in parts[name] do
		local _, high = ends(p)
		assert(near(high, shoeLevel), name .. " misses spreader")
	end
end
local function bearsOn(name: string, support: string)
	local bearing = -math.huge
	for _, p in parts[support] do
		local _, high = ends(p)
		bearing = math.max(bearing, high)
	end
	for _, p in parts[name] do
		assert(near(ends(p), bearing), name .. " misses " .. support)
	end
end
bearsOn("Plinth", "TransferGirder")
bearsOn("EdgeBearing", "TransferRing")
print("PASS recessed transfer steel and bearing contacts")

local function checkMark(plate: BasePart, pier: BasePart)
	local u, v, h = upper(plate)
	local x, y = upper(pier)
	local scale = Kit.DataCentre.MetresPerStud
	assert(near(u, x) and near(v - plate.Size.Z * scale / 2, y - Details.IdFace), "address tangent")
	assert(near((h - Kit.DataCentre.MachineY) * scale, Details.IdHeight), "address height")
	local gui = plate:GetChildren()[1] :: SurfaceGui
	local label = gui:GetChildren()[1] :: TextLabel
	assert(
		gui.Face.Name == "Enum.NormalId.Back" and label.Text == assert(pier.Parent, "pier parent").Name,
		"south-facing grid address"
	)
end
assert(#parts.Address == #Layout.circles, "one address per grid point")
for _, pier in parts.Pier do
	local n = 0
	for _, part in pier.Parent:GetChildren() do
		if part.Name == "Flute" then
			n += 1
			local lo, hi = ends(part)
			assert(
				near((lo - Kit.DataCentre.MachineY) * native.MetresPerStud, Details.FluteStart)
					and near((hi - Kit.DataCentre.MachineY) * native.MetresPerStud, Details.FluteEnd),
				"flute extent"
			)
		end
	end
	assert(n == Details.FluteCount, "shaft fluting")
	checkMark(pier.Parent:FindFirstChild("Address"), pier)
end
assert(#parts.WindowRail == #Layout.windows and #parts.GuardGlass == #Layout.windows, "guard count")
for i, w in Layout.windows do
	local pane = parts.GuardGlass[i]
	local rail = parts.WindowRail[i]
	local u, v, h = upper(rail)
	local scale = native.MetresPerStud
	assert(
		pane.CanCollide and near(pane.Size.X * scale, w.width) and near(rail.Size.X * scale, w.width),
		"full-width guard"
	)
	assert(near((h - Kit.DataCentre.MachineY) * scale, Details.RailHeight), "guard rail height")
	local anchor = Layout.cafes[i].anchor
	local function along(x: number): number
		return x - math.sign(x) * Details.GuardInset
	end
	if w.opening[1][1] == w.opening[2][1] then
		assert(near(u, along(anchor[1])) and near(v, w.target[2]), "side guard")
	else
		assert(near(v, along(anchor[2])) and near(u, w.target[1]), "end guard")
	end
end
print("PASS pier addresses, flutes and overlook guards")
