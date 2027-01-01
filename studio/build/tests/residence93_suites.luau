--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_suites.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93SuitesFit.luau studio/build/Build/Residence93EastDetails.luau studio/build/Build/Residence93EastCabinets.luau studio/build/Build/Residence93Bath.luau studio/build/Build/Residence93SuitesDetails.luau studio/build/Build/Residence93SuitesDrapery.luau studio/build/Build/Residence93SuitesWest.luau studio/build/Build/Residence93SuitesPrimary.luau studio/build/Build/Residence93Suites.luau
-- Build the actual suites and project their panels into upper GUST.
-- Check both elevations independently and use the whole fitted solid,
-- including non-colliding decorative channels on the backs of sofas.
local sources: { string } = { ... }
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(sources[1], sources[2], sources[3], sources[4], sources[5])
local Plan = require("../Build/Residence93Plan")
local Upper = require("../Build/Residence93StructurePlan")
local Names = require("../Build/Residence93Names")
local Rooms = require("../Build/ResidenceRooms")
local Tower = require("../Build/DataCentreLayout")
-- The mock preserves the centre of CFrame.lookAt but omits its rotation.
-- Record actual tube extents at the native boundary for clearance checks.
type Bounds = { p: BasePart, u0: number, u1: number, v0: number, v1: number, lo: number, hi: number }
local tubes: { [BasePart]: Bounds } = {}
local record = table.clone(N)
local capture: typeof(N.tube) = function(parent, name, x, y, z, u, v, h, r, finish, opts)
	local part = N.tube(parent, name, x, y, z, u, v, h, r, finish, opts)
	local span = math.sqrt((x - u) ^ 2 + (y - v) ^ 2 + (z - h) ^ 2)
	local function pad(gap: number): number
		return r * math.sqrt(1 - (gap / span) ^ 2)
	end
	local a, b, c = pad(x - u), pad(y - v), pad(z - h)
	tubes[part] = {
		p = part,
		u0 = math.min(x, u) - a,
		u1 = math.max(x, u) + a,
		v0 = math.min(y, v) - b,
		v1 = math.max(y, v) + b,
		lo = math.min(z, h) - c,
		hi = math.max(z, h) + c,
	}
	return part
end
record.tube = capture
local modules: { [string]: unknown } = {
	ResidenceNative = record,
	Residence93Names = Names,
	ResidenceRooms = Rooms,
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidencePrivatePlan = require("../Build/ResidencePrivatePlan"),
	Residence93StructurePlan = Upper,
	Residence93Plan = Plan,
}
for i, name in
	{
		"ResidenceFurniture",
		"ResidenceSocialDecor",
		"ResidencePlumbing",
		"Residence93",
		"Residence93SuitesFit",
		"Residence93EastDetails",
		"Residence93EastCabinets",
		"Residence93Bath",
		"Residence93SuitesDetails",
		"Residence93SuitesDrapery",
		"Residence93SuitesWest",
		"Residence93SuitesPrimary",
	}
do
	modules[name] = Mock.load(sources[5 + i], name, modules)
end
local Decor: typeof(require("../Build/ResidenceSocialDecor")) =
	modules.ResidenceSocialDecor :: typeof(require("../Build/ResidenceSocialDecor"))
local root = Mock.new("Folder")
Mock.load(sources[#sources], "Residence93Suites", modules).build(root)
local suites = assert(root:FindFirstChild("Suites"))
local scale = N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * scale
local ground = N.cf(0, 0, 0)
local Room, A, Tag = Names.Room, Names.Attr, Names.Tag
local function box(p: BasePart): Bounds
	if tubes[p] ~= nil then
		return tubes[p]
	end
	local cf = ground:ToObjectSpace(p.CFrame)
	local r, l, h = cf.RightVector, cf.LookVector, cf.UpVector
	local d = p.Size * scale / 2
	local x = math.abs(r.X) * d.X + math.abs(h.X) * d.Y + math.abs(l.X) * d.Z
	local y = math.abs(r.Y) * d.X + math.abs(h.Y) * d.Y + math.abs(l.Y) * d.Z
	local z = math.abs(r.Z) * d.X + math.abs(h.Z) * d.Y + math.abs(l.Z) * d.Z
	local a = cf.Position * scale
	return { p = p, u0 = a.X - x, u1 = a.X + x, v0 = -a.Z - z, v1 = -a.Z + z, lo = a.Y - y, hi = a.Y + y }
end
local function intersects(b: Bounds, u0: number, v0: number, u1: number, v1: number): boolean
	return b.u1 > u0 + tol and b.v1 > v0 + tol and b.u0 < u1 - tol and b.v0 < v1 - tol
end
local function count(m: Instance, tag: string, kind: string?): number
	local n = 0
	for _, p in m:GetDescendants() do
		if p:HasTag(tag) and (kind == nil or p:GetAttribute(A.Kind) == kind) then
			n += 1
		end
	end
	return n
end
local function checkRoom(room: string, bath: string)
	local m = assert(suites:FindFirstChild(room), room)
	local wet = assert(m:FindFirstChild(bath), bath)
	local primary = room == Room.Primary
	local places = if primary then 2 else 1
	local pose = Names.Pose
	assert(count(m, Tag.Seat, pose.Sleep) == 2 and count(m, Tag.Seat, pose.Sit) > 0, room .. " seats")
	assert(count(m, Tag.Device, Names.Device.TV) == 1, room .. " TV")
	assert(count(m, Tag.Mirror) >= places + 1, room .. " dressing and vanity")
	assert(
		count(m, Tag.Button, Names.Slide.Wardrobe) > 0 and count(m, Tag.Button, Names.Slide.Drawer) > 0,
		room .. " storage"
	)
	assert(
		count(m, Tag.Button, Names.Slide.Sheer) > 0 and count(m, Tag.Button, Names.Slide.Blackout) > 0,
		room .. " curtains"
	)
	assert(count(wet, Tag.Water) == 1 and count(wet, Tag.Seat, pose.Soak) == places, bath .. " bath")
	assert(count(wet, Tag.Device, Names.Device.Bidet) == 1 and count(wet, Tag.Seat, pose.WC) == 1, bath .. " WC")
	assert(
		count(wet, Tag.Device, Names.Device.Shower) == places and count(wet, Tag.Button, Names.Slide.ShowerDoor) == 1,
		bath .. " shower"
	)
end
checkRoom(Room.Suite01, Room.Suite01Bath)
checkRoom(Room.Suite02, Room.Suite02Bath)
checkRoom(Room.Suite03, Room.Suite03Bath)
checkRoom(Room.Suite04, Room.Suite04Bath)
checkRoom(Room.Primary, Room.PrimaryBath)
local primary = assert(suites:FindFirstChild(Room.Primary))
assert(count(primary, Tag.Device, Names.Device.Fire) == 1, "hearth")
assert(count(primary, Tag.Device, Names.Device.Laundry) == 2, "washer and dryer")
assert(count(primary, Tag.Device, Names.Device.Jet) == 4, "jacuzzi")
local retreat = assert(primary:FindFirstChild("Retreat"))
assert(count(retreat, Tag.Seat, Names.Pose.Lie) == 2, "upper divan")
local total, lights, seats, actions = 0, 0, 0, 0
local gap, west, south, north, stair = math.huge, math.huge, math.huge, math.huge, math.huge
local southEdge, chairEdge = -math.huge, -math.huge
local function check(b: Bounds)
	local p = b.p
	local upper = p:IsDescendantOf(retreat)
	if upper then
		local deck = Upper.decks.retreat
		local hole = Upper.void
		assert(b.lo >= Upper.level - tol and b.hi <= Upper.roof + tol, p:GetFullName())
		assert(b.u0 >= deck[1] + Upper.guard - tol and b.u1 <= deck[3] - Upper.guard + tol, p:GetFullName())
		assert(b.v0 >= deck[2] + Upper.guard - tol and b.v1 <= deck[4] - Upper.guard + tol, p:GetFullName())
		assert(not intersects(b, hole[1], hole[2], hole[3], hole[4]), "over stair " .. p:GetFullName())
		return
	end
	assert(b.lo >= -tol and b.hi <= Rooms.galleryCeiling + tol, p:GetFullName())
	for _, w in Plan.walls do
		local h = w.depth / 2
		local hit = if w.alongV
			then intersects(b, w.at - h, w.lo, w.at + h, w.hi)
			else intersects(b, w.lo, w.at - h, w.hi, w.at + h)
		if hit and b.hi > w.base + tol and b.lo < w.top - tol then
			error(w.name .. " intersects " .. p:GetFullName())
		end
	end
	for _, pier in Tower.circles do
		local u, v, r = pier[1], pier[2], pier[3]
		assert(type(u) == "number" and type(v) == "number" and type(r) == "number", "pier values")
		local x = math.max(0, b.u0 - u, u - b.u1)
		local y = math.max(0, b.v0 - v, v - b.v1)
		local clear = math.sqrt(x * x + y * y) - r
		assert(clear >= Rooms.doorMin - tol, p:GetFullName() .. " beside " .. tostring(pier[4]) .. " " .. clear)
		gap = math.min(clear, gap)
	end
	if b.hi <= Decor.rugTop + tol or b.lo >= Kit.Plan.AVATAR_H * scale then
		return
	end
	if intersects(b, -60, 19.5, -55.2, 24.5) then
		southEdge = math.max(southEdge, b.v1)
	end
	if intersects(b, -60, 24.5, -55.2, 28.9) then
		south = math.min(south, b.v0)
		west = math.min(west, b.u0)
	end
	if intersects(b, -47.42, 40.7, -41.75, 44.4) then
		north = math.min(north, b.v0)
	end
	if intersects(b, -26, 42.5, -20.3, 44.3) then
		chairEdge = math.max(chairEdge, b.u1)
	end
	if intersects(b, Upper.void[3], Upper.void[2], 56, Upper.void[4]) then
		stair = math.min(stair, b.u0)
	end
end
for _, p in suites:GetDescendants() do
	if p:IsA("BasePart") then
		assert(p.Anchored and math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0, p:GetFullName())
		total += 1
		check(box(p))
		if p:IsA("Seat") then
			assert(p:HasTag(Tag.Seat) and p.CanTouch and p.CanCollide, p:GetFullName())
			seats += 1
		end
		if p:HasTag(Tag.Button) then
			actions += 1
		end
	elseif p:IsA("Light") then
		assert(p:HasTag(Tag.Light), p:GetFullName())
		lights += 1
	end
end
local function wall(name: string): Plan.Wall
	for _, w in Plan.walls do
		if w.name == name then
			return w
		end
	end
	error("Missing partition " .. name)
end
local half = Plan.typical / 2
local width = Rooms.doorMin
local fern = wall("Outer02").doors[1]
local walk = wall("Dressing04").doors[1]
local turn = south - southEdge
local bay = north - (Plan.rooms.Writing.v0 + half)
local ward = walk.centre - walk.width / 2 - chairEdge
local stairGap = stair - Upper.void[3]
assert(turn >= width - tol and west - Plan.rooms.Suite02.u0 >= width - tol and fern.width >= width, "02 approach")
assert(bay >= width - tol and ward >= width - tol, "03 writing bay and 04 wardrobe")
assert(stairGap >= 1.84 - tol, "stair to winged sofa")
assert(Plan.rooms.Reading.v0 - Plan.rooms.StudioA.v1 - 2 * half >= width - tol, "snug passage")
local upright = Names.Slide
for _, p in suites:GetDescendants() do
	if not p:IsA("BasePart") or not p:HasTag(Tag.Button) then
		continue
	end
	local kind = p:GetAttribute(A.Kind)
	if kind ~= upright.Sheer and kind ~= upright.Blackout then
		continue
	end
	local ref = assert(p:FindFirstChild(Names.Ref.Target))
	assert(ref:IsA("ObjectValue") and ref.Value ~= nil and ref.Value:IsA("Model"), "curtain link")
	local span = 0
	for _, pleat in ref.Value:GetChildren() do
		assert(pleat:IsA("BasePart") and not pleat.CanCollide, "curtain pleat")
		span += pleat.Size.X
	end
	local stroke = p:GetAttribute(A.Travel) :: Vector3
	assert(math.abs(span - math.abs(stroke.X) * Names.CurtainStack) < tol, "curtain stack")
end
print("PASS residence93 suites", total, "parts", lights, "lights", seats, "seats", actions, "controls")
print(
	"PASS fitted clearances",
	gap,
	"pier",
	turn,
	"02 turn",
	west - Plan.rooms.Suite02.u0,
	"02 west",
	bay,
	"03 bay",
	ward,
	"04 wardrobe",
	stairGap,
	"primary stair"
)
