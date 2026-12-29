--!strict
-- Run from the root:
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_frame.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentreFrame.luau
local kitSrc, facadeSrc, commonSrc, nativeSrc, frameSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local BuildingFrame = require("../BuildingFrame")
local LiftTowers = require("../../lifts/LiftTowers")
local Layout = require("../Build/DataCentreLayout")
local Deck = require("../Build/DataCentreDeckLayout")
local DeckKit = require("../Build/DataCentreKitDecks")
local Details = require("../Build/DataCentreKitFrame")
local Suspension = require("../Build/DataCentreKitSuspension")
local Rooms = require("../Build/DataCentreKitRooms")
local Tower = require("../../context/SeoulPlanTowers4")
local Kit = Mock.kit(kitSrc)
local facade = Mock.load(facadeSrc, "Facade", { Kit = Kit })
local common = Mock.load(commonSrc, "Common", { ["../Kit"] = Kit, Facade = facade })
local native = Mock.load(
	nativeSrc,
	"Native",
	{ ["../Kit"] = Kit, ["../BuildingFrame"] = BuildingFrame, Common = common, DataCentreLayout = Layout }
)
local frame = Mock.load(frameSrc, "Frame", {
	DataCentreNative = native,
	DataCentreKitFrame = Details,
	DataCentreKitSuspension = Suspension,
	DataCentreKitRooms = Rooms,
})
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

-- Measure the actual R stop pocket against the bank's moving envelope,
-- including the whole brass sill. Sample both cut edges of every seam.
local function checkShuttle()
	local bank, data = Kit.Lifts.Shuttle, Kit.DataCentre
	local shaft = LiftTowers.shafts(bank, LiftTowers.doors(bank), Kit.Lifts)[1]
	local unit, level = data.MetresPerStud, data.MachineY
	local back = (shaft.back - Kit.Building.siteX) * unit
	local front = (shaft.front - Kit.Building.siteX) * unit
	local south = (shaft.y0 - Kit.Building.siteY) * unit
	local north = (shaft.y1 - Kit.Building.siteY) * unit
	local bed = parts.ShuttleBed[1]
	local x, y, h = upper(bed)
	local w, d = bed.Size.X * unit / 2, bed.Size.Z * unit / 2
	assert(near(x - w, back) and near(x + w, front) and near(y - d, south) and near(y + d, north), "car footprint")
	assert(bed.CanCollide and near((level - h + bed.Size.Y / 2) * unit, Details.AccessDepth), "continuous soffit")
	assert(near(level - h - bed.Size.Y / 2, Kit.Lifts.CarFloorT + Kit.Detail.COPLANAR_SET), "car underside clearance")
	local landing = false
	for _, p in parts.MachineFloor do
		local u, v, z = upper(p)
		local du, dv = p.Size.X * unit / 2, p.Size.Z * unit / 2
		if not p:IsA("WedgePart") then
			local along = math.min(front, u + du) - math.max(back, u - du)
			local across = math.min(north, v + dv) - math.max(south, v - dv)
			assert(math.min(along, across) <= Kit.Detail.JOINT_TOL * unit, "stone inside parked car")
			if near(u - du, front) and near(v - dv, south) and near(v + dv, north) then
				landing = p.CanCollide and near(z + p.Size.Y / 2, level) and u + du >= data.LocalApron[1]
			end
		end
	end
	assert(landing, "no level landing to sill")
	for axis, list in { parts.JointU, parts.JointV } do
		local other = 3 - axis
		local clipped = 0
		local r = data.LocalShaft
		for _, p in list do
			local u, v = upper(p)
			local line, mid = if axis == 1 then u else v, if axis == 1 then v else u
			local half, radius = p.Size.X * unit / 2, p.Size.Y * unit / 2
			if line + radius > r[axis] and line - radius < r[axis + 2] then
				assert(near(mid + half, r[other]) or near(mid - half, r[other + 2]), "joint through R")
				clipped += 1
			end
		end
		local lines = math.floor(r[axis + 2] / Details.TilePitch) - math.ceil(r[axis] / Details.TilePitch) + 1
		assert(clipped == 2 * lines, "lost access-panel seam")
	end
	print("PASS R floor", back, front, south, north, "bed thickness", bed.Size.Y * unit)
end
checkShuttle()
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

local function contains(name: string, u: number, v: number, z: number): boolean
	local point = native.cf(u, v, z).Position
	for _, beam in parts[name] do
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
local function hasSeat(u: number, v: number): boolean
	return contains("Channel", u, v, Layout.heights.trusses[1] + Details.PinSeat)
end
local edges = Deck.edges(Layout.walkwayDecks, { Layout.landing, Layout.room, Kit.DataCentre.LocalShaft })
local inset = (Layout.landing[3] - Layout.landing[1] - Layout.walkwayLevels.net) / 4
for _, p in Layout.walkwayPins do
	assert(hasSeat(p[1], p[2]), "walkway pin misses roof")
	local u, v = Deck.pinPosition(edges, p[1], p[2], inset, DeckKit.Nut)
	assert(hasSeat(u, v), "adjusted walkway pin misses roof")
end
local apron = Kit.DataCentre.LocalApron
assert(hasSeat(apron[1], apron[4]) and hasSeat(apron[3], apron[4]), "lift apron pick-ups")
print("PASS suspension coverage")
local rods = 0
for i, cafe in Layout.cafes do
	local yaw = math.rad(cafe.yaw)
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, raft in Rooms.Rafts[i] do
		for _, pin in Rooms.canopyPins(raft) do
			local u = cafe.anchor[1] + pin.x * c - pin.y * s
			local v = cafe.anchor[2] + pin.x * s + pin.y * c
			assert(contains("RaftBearer", u, v, Layout.heights.trusses[1]), "canopy rod misses bearing in W" .. i)
			rods += 1
		end
	end
end
print("PASS canopy bearing contacts", rods)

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

local scale = native.MetresPerStud
assert(#parts.GalleryAddress == #parts.Pier and #parts.DrumSeam == #parts.Pier, "pier gallery markers")
for _, plate in parts.GalleryAddress do
	local u, v, z = upper(plate)
	local pier = plate.Parent:FindFirstChild("Pier")
	local x, y = upper(pier)
	local side = Details.walkFace(Layout.walkwayDecks, x, y)
	local gui = plate:GetChildren()[1]
	assert(gui:GetChildren()[1].Text == plate.Parent.Name, "gallery label")
	assert(gui.Face.Name == (if side > 0 then "Enum.NormalId.Front" else "Enum.NormalId.Back"), "label direction")
	assert(near(u, x) and (v - y) * side > 0, "label side")
	assert(near((z - Kit.DataCentre.WalkY) * scale, Details.IdHeight), "label height")
end
for i, shoe in parts.GlassShoe do
	local _, top = ends(shoe)
	assert(near(ends(parts.GuardPost[i]), top), "guard bearing")
	assert(shoe.Size.X > parts.GuardGlass[i].Size.X and near(shoe.Size.X, parts.Valance[i].Size.X), "glazing rebate")
end
assert(#parts.GlassClamp == #Layout.windows * 2, "paired glass clamps")
assert(#parts.Casing == 2 * #Layout.windows and #parts.RevealLight == #Layout.windows, "lit oak reveals")
for i, light in parts.RevealLight do
	local w = Layout.windows[i]
	local lo, hi = ends(light)
	local head = Kit.DataCentre.MachineY + w.clear[2] / scale
	assert(lo < head and hi >= head and near(light.Size.X * scale, w.width), "inset head strip")
end
assert(#parts.Louvre == #parts.BaffleBed * Details.BladeCount, "louvre levels on every panel")
for _, p in parts.Louvre do
	local lo, hi = ends(p)
	assert((lo - Kit.DataCentre.MachineY) * scale >= Details.SkirtTop, "blade below register")
	assert((hi - Kit.DataCentre.MachineY) * scale <= Details.SkirtTop + Details.BaffleHeight, "blade above register")
	assert(not p.CanCollide, "acoustic trim must not narrow walkable space")
end

-- Measure fork ends independently of the truss layout from the pinned
-- hanger stock. Each tip must be inside the actual transverse girder.
for _, r in Layout.hangers do
	local u, v = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	assert(contains("HangerSeat", u, v, Suspension.CrossheadLift), "header misses hanger")
	assert(contains("HangerSeat", u / 2, v, Suspension.CrossheadLift), "header misses span")
	for _, offset in { -Suspension.ForkInward, Suspension.ForkOutward } do
		assert(contains("LowerChord", u + math.sign(u) * offset, v, Suspension.ForkTop), "fork misses pickup")
	end
end
assert(#parts.Saddle == #parts.CrossPin, "missing truss pins")
for _, web in parts.Web do
	assert(near(web.Size.X * scale, Details.Diagonal) and near(web.Size.Y, web.Size.X), "square web")
end
print("PASS paired header and fork seats, truss web count", #parts.Web, "pinned saddles", #parts.Saddle)

-- Full hall Blender collection 28, including the six split runs.
assert(#parts.Diffuser == 29 and #parts.GlareShield == #parts.Diffuser * 2, "shielded roof slots")
for i, housing in parts.Housing do
	local u, v, h = upper(housing)
	local w = housing.Size.X * scale / 2
	local west, east = Details.coreCut(Layout.corePolygon, v)
	if west < east then
		assert(u + w <= west or u - w >= east, "housing inside rotated core")
	end
	assert(near((h - Kit.DataCentre.MachineY) * scale, Details.HousingHeight), "rail height")
	assert(near(v, math.round(v / Details.DiffuserPitch) * Details.DiffuserPitch), "roof V pitch")
	local lens = parts.Diffuser[i]
	assert(near(lens.Size.Z * scale, Details.Aperture) and lens.Size.X < housing.Size.X, "recessed lens")
end
print("PASS pier returns, glazed rebate contacts and shielded U slots")
