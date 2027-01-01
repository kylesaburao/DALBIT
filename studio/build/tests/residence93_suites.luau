--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_suites.luau studio/services/ReplicatedStorage/DalbitShared/Residence93Sight.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/Residence93Relief.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93SuitesFit.luau studio/build/Build/Residence93EastDetails.luau studio/build/Build/Residence93EastCabinets.luau studio/build/Build/Residence93Bath.luau studio/build/Build/Residence93SuitesDetails.luau studio/build/Build/Residence93SuitesDrapery.luau studio/build/Build/Residence93SuitesWest.luau studio/build/Build/Residence93Laundry.luau studio/build/Build/Residence93SuitesPrimary.luau studio/build/Build/Surfaces.luau studio/build/Build/Residence93StructureBasins.luau studio/build/Build/Residence93Structure.luau studio/build/Build/Residence93Suites.luau
-- Build the actual suites and project their panels into upper GUST.
-- Check both elevations independently and use the whole fitted solid,
-- including non-colliding decorative channels on the backs of sofas.
local sightSrc = ...
local sources: { string } = { select(2, ...) }
local formSrc = sources[6]
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(sources[1], sources[2], sources[3], sources[4], sources[5])
local Form = require("./residence_form_fixture").load(formSrc, N)
local Plan = require("../Build/Residence93Plan")
local Upper = require("../Build/Residence93StructurePlan")
local Door = require("../ResidenceDoor")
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
	Residence93Reel = require("../Build/Residence93Reel"),
	ResidenceNative = record,
	Residence93Form = Form,
	Residence93FinishesCut = require("../Build/Residence93FinishesCut"),
	Kit = Kit,
	Residence93Names = Names,
	ResidenceRooms = Rooms,
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidencePrivatePlan = require("../Build/ResidencePrivatePlan"),
	Residence93StructurePlan = Upper,
	Residence93Plan = Plan,
}
for i, name in
	{
		"Residence93Relief",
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
		"Residence93Laundry",
		"Residence93SuitesPrimary",
		"Surfaces",
		"Residence93StructureBasins",
	}
do
	modules[name] = Mock.load(sources[6 + i], name, modules)
end
local Decor: typeof(require("../Build/ResidenceSocialDecor")) =
	modules.ResidenceSocialDecor :: typeof(require("../Build/ResidenceSocialDecor"))
local root = Mock.new("Folder")
Mock.load(sources[#sources - 1], "Residence93Structure", modules).build(root)
Mock.load(sources[#sources], "Residence93Suites", modules).build(root)
local suites = assert(root:FindFirstChild("Suites"))
require("./residence93_drawers").check(suites, sightSrc, Kit.Seats.Distance)
local scale = N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * scale
local ground = N.cf(0, 0, 0)
local Room, A, Tag = Names.Room, Names.Attr, Names.Tag
local function box(p: BasePart): Bounds
	if tubes[p] ~= nil then
		-- A finished tree can move as one piece after its branches are cut.
		local b = table.clone(tubes[p])
		local u = ground:PointToObjectSpace(p.Position).X * scale
		local delta = u - (b.u0 + b.u1) / 2
		b.u0, b.u1 = b.u0 + delta, b.u1 + delta
		return b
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
local function fittedPart(m: Instance, name: string): BasePart
	for _, p in m:GetDescendants() do
		if p.Name == name and p:IsA("BasePart") then
			return p
		end
	end
	error(m.Name .. " missing " .. name)
end
local function checkRoom(room: string, bath: string)
	local m = assert(suites:FindFirstChild(room), room)
	local wet = assert(m:FindFirstChild(bath), bath)
	local primary = room == Room.Primary
	local places = if primary then 2 else 1
	local pose = Names.Pose
	local cover = fittedPart(m, "Coverlet")
	assert(cover.Material == N.P.OatmealLinen[1] and cover.Transparency == 0, room .. " throw")
	if room == Room.Suite02 then
		assert(cover.Color == N.P.Brass[2], "amber")
	elseif room == Room.Suite03 then
		assert(cover.Color == N.P.Celadon[2], "sage")
		local day = fittedPart(m, "DayCushion")
		assert(day:IsA("Seat") and day:GetAttribute(A.Kind) == pose.Lie and day.Size.Z >= Kit.Plan.AVATAR_H, "daybed")
		local pad = box(day)
		assert(pad.u1 - pad.u0 > pad.v1 - pad.v0, "lie along window")
	end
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
	assert(count(wet, Tag.Seat, pose.WC) == 1, bath .. " WC")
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
-- At rest the visible cushion must carry the body on the same plane as
-- the seat. Match each occupant to its own pad along the local X axis.
local support: { [string]: string } = { Divan = "QuiltedPad", Rest = "Duvet", DayCushion = "DayPad" }
local function cushion(seat: BasePart, name: string): BasePart
	for _, p in assert(seat.Parent, "rest support"):GetChildren() do
		if p.Name == name and p:IsA("BasePart") and math.abs(seat.CFrame:PointToObjectSpace(p.Position).X) < tol then
			assert(p:IsA("UnionOperation"), name .. " shaped surface")
			return p
		end
	end
	error("missing " .. name)
end
local halfHeight = Kit.Plan.AVATAR_H * scale / 2
local headroom, footroom = math.huge, math.huge
for _, seat in suites:GetDescendants() do
	if not seat:IsA("Seat") then
		continue
	end
	local face = support[seat.Name]
	if not face then
		continue
	end
	local pad = box(cushion(seat, face))
	assert(seat.Transparency == 1 and math.abs(pad.hi - box(seat).hi) < tol, seat:GetFullName())
	if seat:IsDescendantOf(retreat) then
		local roll = box(cushion(seat, "Roll"))
		local u = ground:PointToObjectSpace(seat.Position).X * scale
		assert(ground:ToObjectSpace(seat.CFrame).LookVector.X >= 1 - tol, "divan faces east")
		headroom = math.min(headroom, u - roll.u1)
		footroom = math.min(footroom, pad.u1 - u)
	end
end
assert(headroom < math.huge and math.min(headroom, footroom) >= halfHeight, "clear lying surface")
local eastClear = math.huge
for _, piece in retreat:GetDescendants() do
	if piece:IsA("BasePart") then
		eastClear = math.min(eastClear, Upper.decks.retreat[3] - Upper.guard - box(piece).u1)
	end
end
assert(eastClear >= Rooms.doorMin - tol, "east approach")
print("PASS divan", headroom, "head", footroom, "foot", eastClear, "east")
-- Include the actual column and its shoe beyond the landing, even if a
-- new support changes the projection. Reserve that width for the whole run.
local rearU, rearV = -math.huge, -math.huge
for _, p in assert(root:FindFirstChild("PrivateRetreat")):GetDescendants() do
	if p:IsA("BasePart") and (p.Name == "Column" or p.Name == "PierShoe") then
		local b = box(p)
		if math.abs(b.u0 - Upper.void[3]) < tol and math.abs(b.v0 - Upper.void[4]) < tol then
			rearU, rearV = math.max(rearU, b.u1), math.max(rearV, b.v1)
		end
	end
end
assert(rearU > Upper.void[3] and rearV > Upper.void[4], "rear stair support")
local function wall(name: string): Plan.Wall
	for _, w in Plan.walls do
		if w.name == name then
			return w
		end
	end
	error("Missing partition " .. name)
end
local annex = wall("Outer02")
local fern = annex.doors[1]
local sensor = Door.Depth * scale / 2
local lamp = math.huge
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
	if intersects(b, Upper.void[3], Upper.void[2], 56, rearV) then
		stair = math.min(stair, b.u0)
	end
	if intersects(b, fern.centre, annex.at - sensor, Plan.rooms.Fern.u1, annex.at + sensor) then
		lamp = math.min(lamp, b.u0 - fern.centre - fern.width / 2)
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
local half = Plan.typical / 2
local width = Rooms.doorMin
local walk = wall("Dressing04").doors[1]
local turn = south - southEdge
local bay = north - (Plan.rooms.Writing.v0 + half)
local ward = walk.centre - walk.width / 2 - chairEdge
local stairGap = stair - rearU
assert(lamp >= -tol and lamp < math.huge, "02 lamp table past garden sensor")
assert(turn >= width - tol and west - Plan.rooms.Suite02.u0 >= width - tol and fern.width >= width, "02 approach")
assert(bay >= width - tol and ward >= width - tol, "03 writing bay and 04 wardrobe")
assert(stairGap >= 1.84 - tol and stairGap < math.huge, "stair support to winged sofa")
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
		assert(pleat:IsA("UnionOperation") and not pleat.CanCollide, "curtain pleat")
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
	lamp,
	"02 lamp beyond sensor",
	bay,
	"03 bay",
	ward,
	"04 wardrobe",
	stairGap,
	"primary stair support"
)

local FIXTURE = table.freeze({
	shower = "RainEnclosure",
	wc = "ElectronicBidet",
	tub = "Jacuzzi",
	entry = "PrimaryWet",
	screen = "PrimaryReturn",
})

-- Project the full travel of every moving fitting, including its grip.
-- Leave room at each occupied seat for the torso, head and seated thighs.
local function occupied(bath: Instance): { Bounds }
	local rig = Kit.Profile.Display.Rig
	local reach = math.max(rig.UpperTorso.X / 2, rig.Head.X / 2, rig.LeftUpperLeg.Y) * scale
	local moves: { [Instance]: Vector3? } = {}
	local parts = bath:GetDescendants()
	for _, p in parts do
		local travel = p:GetAttribute(A.Travel) :: Vector3?
		if p:IsA("BasePart") and travel ~= nil then
			local ref = assert(p:FindFirstChild(Names.Ref.Target))
			assert(ref:IsA("ObjectValue") and ref.Value and ref.Value:IsDescendantOf(bath), p:GetFullName())
			local stroke = ground:VectorToObjectSpace(p.CFrame:VectorToWorldSpace(travel)) * scale
			for _, member in ref.Value:GetDescendants() do
				moves[member] = stroke
			end
		end
	end
	local solids: { Bounds } = {}
	for _, p in parts do
		if not p:IsA("BasePart") then
			continue
		end
		local b = box(p)
		if b.hi <= Decor.rugTop + tol or b.lo >= Kit.Plan.AVATAR_H * scale then
			continue
		end
		local delta = moves[p]
		if delta ~= nil then
			b.u0 += math.min(0, delta.X)
			b.u1 += math.max(0, delta.X)
			b.v0 += math.min(0, -delta.Z)
			b.v1 += math.max(0, -delta.Z)
		elseif p:IsA("Seat") then
			local u, v = (b.u0 + b.u1) / 2, (b.v0 + b.v1) / 2
			b.u0, b.u1 = math.min(b.u0, u - reach), math.max(b.u1, u + reach)
			b.v0, b.v1 = math.min(b.v0, v - reach), math.max(b.v1, v + reach)
		end
		table.insert(solids, b)
	end
	return solids
end

-- Reserve a two-metre body length perpendicular to the glazing, starting
-- at the straight binding between the two rounded carpet corners.
local function windowRug()
	local room = assert(suites:FindFirstChild(Room.Suite01))
	local front, edge, endV = -math.huge, math.huge, 0
	local console, pots = math.huge, {}
	for _, group in room:GetChildren() do
		local left = math.huge
		for _, p in group:GetDescendants() do
			if not p:IsA("BasePart") then
				continue
			end
			local b = box(p)
			-- Measure the pot lip. The mock omits the lookAt rotation
			-- of the stems used to lay out the decorative sprays.
			if group.Name ~= "Planter" or p.Name == "Lip" then
				left = math.min(left, b.u0)
			end
			if p.Name == "Pleat" then
				front = math.max(front, b.u1)
			elseif p.Name == "BoundEdge" and b.u0 < edge then
				edge, endV = b.u0, b.v1
			end
		end
		if group.Name == "Tea" then
			console = left
		elseif group.Name == "Planter" then
			table.insert(pots, left)
		end
	end
	assert(#pots == 2 and edge > front and edge - front < 0.1, "curtain and binding")
	for _, u in { console, pots[1], pots[2] } do
		print("Window face, loose edge", front, u)
		assert(u > front and u - front < 0.15, "window grouping")
	end
	local v, radius, length = 13.35, 0.36, 2
	assert(v + radius <= endV - 0.38, "straight edge before the rounded corner")
	for _, b in occupied(room) do
		assert(not intersects(b, edge, v - radius, edge + length, v + radius), b.p:GetFullName())
	end
	print("PASS Suite01 rug edge, curtain gap, perpendicular length and width", edge, edge - front, length, 2 * radius)
end
windowRug()

-- Project the occupied bed and both nightstands through full drawer
-- travel. The complete footprint stays on the wall side of the jamb.
local function standard(room: string, id: string)
	local group = assert(suites:FindFirstChild(room), room)
	local bed = assert(group:FindFirstChild("King"), "bed")
	local tv = assert(group:FindFirstChild("MediaSpine"), "media wall")
	local basin = wall("Basin" .. id)
	local door = basin.doors[1]
	local edge = if id == "01" then door.centre - door.width / 2 else door.centre + door.width / 2
	local front = -math.huge
	local clear = math.huge
	local garden = math.huge
	for _, b in occupied(bed) do
		if id == "02" then
			-- The route swings past the end of the glass wall. A clear
			-- sensor alone does not clear the turn around the headboard.
			local du = math.max(0, b.u0 - (fern.centre - fern.width / 2))
			local dv = math.max(0, annex.at - annex.depth / 2 - b.v1)
			garden = math.min(garden, math.sqrt(du * du + dv * dv))
		end
		if id == "03" then
			clear = math.min(clear, basin.at + basin.depth / 2 - b.u1)
			front = math.max(front, b.v1)
		else
			clear = math.min(clear, if id == "01" then edge - b.v1 else b.v0 - edge)
			front = math.max(front, b.u1)
		end
	end
	assert(clear > tol, room .. " lamp tables project into washroom approach")
	if id == "02" then
		assert(garden >= width - tol, "02 turn into planted study " .. garden)
		print("PASS 02 clear diagonal at study jamb", garden)
	end
	assert(count(bed, Tag.Button, Names.Slide.Drawer) == 2, room .. " bedside drawers")
	assert(count(bed, Tag.Button, Names.Control.Scene) == 2, room .. " bedside scenes")
	assert(count(bed, Tag.Button, Names.Control.Brightness) == 2, room .. " bedside dimmers")
	local back = fittedPart(bed, "Backboard")
	for _, seat in bed:GetChildren() do
		if not seat:IsA("Seat") then
			continue
		end
		local behind = seat.CFrame:PointToObjectSpace(back.Position).Z - back.Size.Z / 2
		assert(behind > Kit.Plan.AVATAR_H / 2, room .. " headboard clearance")
		local keys = 0
		for _, key in bed:GetDescendants() do
			if
				key:IsA("BasePart")
				and key.Name == "Touch"
				and (key.Position - seat.Position).Magnitude <= Kit.Seats.Distance
			then
				keys += 1
			end
		end
		assert(keys >= 2, room .. " reachable bedside keys")
	end
	local passage = math.huge
	if id == "04" then
		local bench = assert(group:FindFirstChild("Bench"), "foot bench")
		for _, b in occupied(bench) do
			assert(box(b.p).u0 >= front - tol, "foot bench touches the king")
			passage = math.min(passage, basin.at - basin.depth / 2 - b.u1)
		end
	else
		for _, b in occupied(tv) do
			passage = math.min(passage, (if id == "03" then b.v0 else b.u0) - front)
		end
	end
	assert(passage >= width - tol, room .. " foot turn " .. passage)
	print("PASS", room, "washroom setback", clear, "foot turn", passage)
end
standard(Room.Suite01, "01")
standard(Room.Suite02, "02")
standard(Room.Suite03, "03")
standard(Room.Suite04, "04")

local function towelRoute(bath: Instance)
	local entry, screen, side = wall(FIXTURE.entry), wall(FIXTURE.screen), wall("PrimaryEast")
	local opening = entry.doors[1]
	local east = side.at - side.depth / 2
	local shower = assert(bath:FindFirstChild(FIXTURE.shower))
	local wc = assert(bath:FindFirstChild(FIXTURE.wc))
	local tub = box(fittedPart(assert(bath:FindFirstChild(FIXTURE.tub)), "Liner"))
	local vanity = assert(bath:FindFirstChild("LitVanity"))
	local cabinets = modules.Residence93EastCabinets :: typeof(require("../Build/Residence93EastCabinets"))
	local bank = assert(bath:FindFirstChild(cabinets.Stock.Towels))
	assert(count(bank, Tag.Button, Names.Slide.Cabinet) > 0, "operable towel bank")
	local solids = occupied(bath)
	local dry, bend, westEdge, front = math.huge, -math.huge, -math.huge, -math.huge
	for _, b in solids do
		if b.p:IsDescendantOf(vanity) then
			dry = math.min(dry, b.v0)
		elseif b.p:IsDescendantOf(wc) then
			bend = math.max(bend, b.v1)
		elseif b.p:IsDescendantOf(shower) then
			westEdge = math.max(westEdge, b.u1)
		elseif b.p:IsDescendantOf(bank) and b.p:GetAttribute(A.Kind) == Names.Slide.Cabinet then
			front = math.max(front, b.v0)
		end
	end
	local function aisle(u0: number, v0: number, u1: number, v1: number)
		assert(u1 - u0 >= width - tol and v1 - v0 >= width - tol, `narrow towel route U{u0}…{u1} V{v0}…{v1}`)
		for _, b in solids do
			assert(not intersects(b, u0, v0, u1, v1), "primary towel route blocked by " .. b.p:GetFullName())
		end
	end
	-- Overlap each turn by the entire aisle width, from the door to every bay.
	local jamb = opening.centre - opening.width / 2
	assert(dry < screen.at and bend > screen.at + screen.depth / 2, "turns must clear the opaque return")
	aisle(jamb, entry.at + entry.depth / 2, jamb + opening.width, dry)
	aisle(jamb, dry - width, east, dry)
	aisle(screen.hi, dry - width, east, bend + width)
	aisle(westEdge, bend, east, bend + width)
	aisle(westEdge, bend, tub.u0, front)
	local northEdge = math.max(box(fittedPart(shower, "Tray")).v1, tub.v1)
	aisle(screen.lo, northEdge, east, front)
	local sight = jamb + opening.width + (tub.u1 - jamb - opening.width) * (screen.at - entry.at) / (tub.v0 - entry.at)
	assert(sight <= screen.hi, "jacuzzi corner exposed at return")
	print("PASS primary towel aisle", tub.u0 - westEdge, "cross-aisle", front - northEdge, "tub ray U", sight)
end
towelRoute(assert(primary:FindFirstChild(Room.PrimaryBath)))

-- Each return separates the dry and wet sides. Project the full opening
-- against every footprint corner, then unfold each reflected view across
-- the actual mirror plane. Opposite jambs bound the direct sight cone.
local function privacy(room: string, wet: string, entry: string, screen: string)
	local group = assert(suites:FindFirstChild(room))
	local bath = assert(group:FindFirstChild(wet))
	local door, shield = wall(entry), wall(screen)
	local d = door.doors[1]
	local mirrors: { Bounds } = {}
	for _, p in bath:GetDescendants() do
		if p:IsA("BasePart") and p:HasTag(Tag.Mirror) then
			table.insert(mirrors, box(p))
		end
	end
	local function shielded(u: number, v: number, x: number, y: number): boolean
		local face = shield.at + math.sign(v - shield.at) * shield.depth / 2
		local across = u + (x - u) * (face - v) / (y - v)
		return across >= shield.lo - tol and across <= shield.hi + tol
	end
	local function verify(u: number, v: number, x: number, y: number, fixture: string)
		assert(shielded(u, v, x, y), fixture .. " visible directly through " .. entry)
		if not door.alongV then
			-- Both primary mirrors face south on the opaque return.
			for _, b in mirrors do
				assert(
					b.v1 <= shield.at - shield.depth / 2 + tol and b.u0 >= shield.lo and b.u1 <= shield.hi,
					room .. " unbacked mirror"
				)
			end
			return
		end
		for _, b in mirrors do
			local glass = if door.at < b.u0 then b.u0 else b.u1
			if (glass - u) * (glass - x) <= 0 then
				continue
			end
			local bounce = v + (y - v) * (glass - u) / (2 * glass - u - x)
			if (y < shield.at and bounce >= b.v0) or (y > shield.at and bounce <= b.v1) then
				error(fixture .. " reaches " .. entry .. " via mirror at " .. bounce)
			end
		end
	end
	for _, m in bath:GetChildren() do
		if not (m.Name == FIXTURE.shower or m.Name == FIXTURE.wc or m.Name == "Bath" or m.Name == FIXTURE.tub) then
			continue
		end
		for _, p in m:GetDescendants() do
			if not p:IsA("BasePart") then
				continue
			end
			local b = box(p)
			for _, sign in { -1, 1 } do
				local at = d.centre + sign * d.width / 2
				for _, x in { b.u0, b.u1 } do
					for _, y in { b.v0, b.v1 } do
						if door.alongV then
							verify(door.at + math.sign(x - door.at) * door.depth / 2, at, x, y, p:GetFullName())
						else
							verify(at, door.at + math.sign(y - door.at) * door.depth / 2, x, y, p:GetFullName())
						end
					end
				end
			end
		end
	end
end
privacy(Room.Suite01, Room.Suite01Bath, "Basin01", "Return01")
privacy(Room.Suite02, Room.Suite02Bath, "Basin02", "Return02")
privacy(Room.Suite03, Room.Suite03Bath, "Basin03", "Return03")
privacy(Room.Suite04, Room.Suite04Bath, "Basin04", "Return04")
privacy(Room.Primary, Room.PrimaryBath, FIXTURE.entry, FIXTURE.screen)
print("PASS five opaque returns, direct jambs and reflected corner sightlines")
