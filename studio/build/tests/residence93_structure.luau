--!strict
-- Run from the root:
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_structure.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/Surfaces.luau studio/build/Build/ResidenceFrame.luau studio/build/Build/ResidenceShellSkin.luau studio/build/Build/Residence93StructureBasins.luau studio/build/Build/Residence93Structure.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, surfaceSrc, frameSrc, skinSrc, basinSrc, structureSrc =
	...
local Mock = require("../../context/tests/seoul_mock")
local Fixture = require("./residence_fixture")
local Plan = require("../Build/Residence93StructurePlan")
local Rooms = require("../Build/ResidenceRooms")
local Floors = require("../Build/ResidenceFloorsPlan")
local Kit, N = Fixture.load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form, operations = require("./residence_form_fixture").load(formSrc, N)
local L, M, J = N.Plan, N.MetresPerStud, Kit.Joint
local tol = Kit.Detail.JOINT_TOL * M
local origin = N.cf(0, 0, 0)

type Rect = Plan.Rect
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= tol
end

local function vector(v: Vector3): { number }
	return { v.X, -v.Z, v.Y }
end

-- fromMatrix and lookAt keep just their positions in the fixture. Restore
-- the planner's axes and the horizontal pipe directions for joint checks.
local native = table.clone(N)
native.Kit = table.clone(Kit)
local axes: { [BasePart]: { { number } } } = {}
native.Kit.run = function(parent, name, points, section, finish, options)
	local parts = Kit.run(parent, name, points, section, finish, options)
	for i, spec in J.plan(points, section, options) do
		axes[parts[i]] = { spec.x, spec.y, spec.z }
	end
	return parts
end
native.tube = function(parent, name, u, v, h, x, y, z, radius, finish, opts)
	local part = N.tube(parent, name, u, v, h, x, y, z, radius, finish, opts)
	assert(near(h, z), "unexpected inclined pipe")
	local frame = N.cf(u, v, h, math.deg(math.atan2(y - v, x - u)))
	axes[part] = { vector(frame.RightVector), vector(frame.UpVector), vector(frame.LookVector * -1) }
	return part
end

local deps = {
	ResidenceNative = native,
	Residence93Form = Form,
	Surfaces = Mock.load(surfaceSrc, "Surfaces", { Kit = Kit }),
	ResidenceRooms = Rooms,
	ResidenceShellPlan = require("../Build/ResidenceShellPlan"),
	Residence93StructurePlan = Plan,
	ResidenceFloorsPlan = Floors,
}
local Frame = Mock.load(frameSrc, "ResidenceFrame", deps)
local Skin = Mock.load(skinSrc, "ResidenceShellSkin", deps)
deps.Residence93StructureBasins = Mock.load(basinSrc, "Residence93StructureBasins", deps)
local Structure = Mock.load(structureSrc, "Residence93Structure", deps)

local root, direct = Mock.new("Folder"), Mock.new("Folder")
Frame.build93(root)
Skin.build93(root)
local structure = Mock.new("Folder")
Structure.build(structure)
structure.Parent = root
local floor, ceiling = Frame.floor(direct), Skin.ceiling(direct)
for _, group in { floor, ceiling } do
	local parent = if group == floor then root else root:FindFirstChild("Envelope")
	local saved = assert(parent:FindFirstChild(group.Name), "no fresh counterpart")
	local parts = saved:GetChildren()
	assert(#parts == #group:GetChildren(), group.Name .. " install count")
	for i, p in group:GetChildren() do
		local q = parts[i]
		assert(p.Name == q.Name and p.CFrame == q.CFrame and p.Size == q.Size, "direct geometry")
		assert(p.Color == q.Color and p.Material == q.Material and p.Locked == q.Locked, "direct finish")
	end
end

type Record = {
	path: string,
	shape: string,
	pos: { number },
	axes: { { number } },
	size: { number },
	key: string,
	structural: boolean,
}
local function record(p: BasePart): Record
	local cf, d, c = p.CFrame, p.Size, p.Color
	local shape = if p:IsA("WedgePart")
		then "Wedge"
		elseif p:IsA("Part") and tostring(p.Shape) == "Enum.PartType.Cylinder" then "Cylinder"
		else "Block"
	return {
		path = p:GetFullName(),
		shape = shape,
		pos = vector(cf.Position),
		axes = axes[p] or { vector(cf.RightVector), vector(cf.UpVector), vector(cf.LookVector * -1) },
		size = { d.X, d.Y, d.Z },
		key = table.concat({ tostring(p.Material), tostring(c.R), tostring(c.G), tostring(c.B) }, "/"),
		structural = true,
	}
end

local records: { Record } = {}
local new = 0
local parts: { [string]: { BasePart } } = {}
for _, p in root:GetDescendants() do
	if p:IsA("BasePart") then
		assert(p.Anchored and p.Locked and p:GetAttribute(Kit.STRUCTURAL) and p.CanCollide, p:GetFullName())
		assert(math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0, p.Name .. " empty")
		if p:IsDescendantOf(structure) then
			new += 1
		end
		local list = parts[p.Name] or {}
		table.insert(list, p)
		parts[p.Name] = list
		table.insert(records, record(p))
	end
end
local audit, faces = J.audit(records), J.coplanar(records)
for _, bad in audit.offenders do
	print(bad.kind, bad.a, bad.b, bad.gap, bad.plane, bad.height)
end
for _, bad in faces.overlaps do
	print("overlap", bad.a, bad.b, bad.area)
end
assert(#audit.offenders == 0 and #faces.overlaps == 0, "visible joints")

local function measure(list: { BasePart }, bottom: number?, top: number?): number
	local area = 0
	for _, p in list do
		local size = p.Size * M
		local h = origin:PointToObjectSpace(p.Position).Y * M
		local wedge = p:IsA("WedgePart")
		local t = if wedge then size.X else size.Y
		assert(bottom == nil or near(h - t / 2, bottom), p.Name .. " bottom")
		assert(top == nil or near(h + t / 2, top), p.Name .. " top")
		area += (if wedge then size.Y / 2 else size.X) * size.Z
	end
	return area
end

local function polygon(path: { { number } }): number
	local sum = 0
	for i, p in path do
		local q = path[i % #path + 1]
		sum += p[1] * q[2] - q[1] * p[2]
	end
	return math.abs(sum) / 2
end

local function area(r: Rect): number
	return (r[3] - r[1]) * (r[4] - r[2])
end

local finish = Kit.Detail.FINISH_T * M
local depth = L.Arrival - L.Ring.bottom
local roof = measure(parts.RoofPlate, Plan.roof, Kit.Residence.ShellTop)
assert(near(roof, polygon(Rooms.innerGlass) - polygon(L.Hall)), "roof altered")
local gallery = measure(parts.GalleryCeiling, Rooms.galleryCeiling, Plan.roof)
local deck = 0
for _, course in { parts.Walk, parts.Border, parts.String, parts.Joint } do
	deck += measure(course, Plan.level - finish, Plan.level)
end
local soffit = measure(parts.Soffit, Plan.level - depth, nil)
local cut, gross = polygon(Rooms.byId.W01.poly), area(Plan.study)
for id, r in Plan.cuts do
	cut += area(r)
	gross += area(Plan.decks[id])
end
assert(near(gallery + cut, roof), "ceiling coverage")
assert(near(deck, gross - area(Plan.void)) and near(soffit, deck), "stairwell closure")

local function occupied(list: { BasePart }, u: number, v: number, h: number): boolean
	local pos = { N.xyz(u, v, h) }
	for _, p in list do
		if J.distTo(record(p), pos) <= Kit.Detail.JOINT_TOL then
			return true
		end
	end
	return false
end

-- Axis-aligned envelopes include wedges. The six-metre east axis and the
-- walk-through stair volumes must clear even the stringer corners.
local function along(r: Record, axis: { number }): (number, number)
	local function extent(i: number)
		local x = r.axes[i]
		return (x[1] * axis[1] + x[2] * axis[2] + x[3] * axis[3]) * r.size[i] * M / 2
	end
	local x, y, z = math.abs(extent(1)), extent(2), extent(3)
	if r.shape == "Wedge" then
		return math.min(y + z, -y + z, -y - z) - x, math.max(y + z, -y + z, -y - z) + x
	end
	local half = x + math.abs(y) + math.abs(z)
	return -half, half
end

local east, north = vector(origin.RightVector), vector(origin.LookVector)
type Bounds = { r: Rect, lo: number, hi: number, path: string }
local bounds: { Bounds } = {}
for _, piece in records do
	local d = piece.pos
	local p = origin:PointToObjectSpace(Kit.world(d[1], d[2], d[3])) * M
	local x0, x1 = along(piece, east)
	local y0, y1 = along(piece, north)
	local h0, h1 = along(piece, J.UP)
	table.insert(
		bounds,
		{ r = { p.X + x0, -p.Z + y0, p.X + x1, -p.Z + y1 }, lo = p.Y + h0, hi = p.Y + h1, path = piece.path }
	)
end

local function clear(r: Rect, lo: number, hi: number)
	for _, p in bounds do
		local a = p.r
		assert(
			p.hi <= lo + tol
				or p.lo >= hi - tol
				or a[1] >= r[3] - tol
				or a[3] <= r[1] + tol
				or a[2] >= r[4] - tol
				or a[4] <= r[2] + tol,
			`blocked {p.path} at {r[1]},{r[2]} from {lo} to {hi}`
		)
	end
end

local width = Kit.Plan.CLEAR_AISLE * M
local head = Kit.Plan.AVATAR_H * M
local half = L.AxisWidth / 2
local bridge = Plan.decks.garden
clear({ bridge[1], -half, bridge[3], half }, Floors.top, Plan.level - depth)
clear(
	{ bridge[1] + Plan.guard, bridge[2] + Plan.guard, bridge[3] - Plan.guard, bridge[4] - Plan.guard },
	Plan.level,
	Plan.roof
)
clear(Plan.landing, Plan.flights.outward.high + L.Ring.guardTop - L.Arrival, Plan.roof)
local turn = Plan.landing
clear({ turn[1] + Plan.guard, turn[2], turn[3] - Plan.guard, turn[4] }, Plan.flights.outward.high, Plan.roof)
local arrival = Plan.decks.retreat
clear(
	{ arrival[1] + Plan.guard, arrival[2] + Plan.guard, Plan.void[3], Plan.void[2] - Plan.guard },
	Plan.level,
	Plan.roof
)
clear(
	{ arrival[1] + Plan.width / 2 - width / 2, arrival[2] + Plan.guard, Plan.void[3], Plan.void[2] },
	Floors.top,
	Plan.level - depth
)
local door = Plan.reading
clear({ -door.half, door.v - door.depth / 2, door.half, door.v + door.depth / 2 }, Plan.level, Plan.roof)

local guard = L.Ring.guardTop - L.Arrival
local inset = Plan.guard / 2
local function rail(u: number, v: number, h: number)
	local top = h + guard
	assert(occupied(parts.Handrail, u, v, top) or occupied(parts.Grip, u, v, top), "missing guard cap")
end
local library = Plan.decks.library
-- The transparent rakes, including both plumb cuts, stop in front of
-- the opaque landing returns. None reaches the reading deck.
local readingDeck = assert(structure:FindFirstChild(Structure.library.name), "missing library gallery")
local stack = assert(readingDeck:FindFirstChild("StackStair"), "missing library stair")
local clearRakes = 0
for _, p in stack:GetChildren() do
	if p:IsA("BasePart") and p.Transparency > 0 then
		local _, endV = along(record(p), north)
		local v = -origin:PointToObjectSpace(p.Position).Z * M
		assert(v + endV <= library[2] - 2 * Plan.going + tol, "transparent stair corner at deck")
		clearRakes += 1
	end
end
assert(clearRakes > 0, "missing transparent stair guards")
for _, x in { bridge[1] + inset, bridge[3] - inset } do
	rail(x, 0, Plan.level)
end
for _, v in { bridge[2] + inset, bridge[4] - inset } do
	rail((bridge[1] + bridge[3]) / 2, v, Plan.level)
end
rail(library[3] - inset, (library[2] + door.v) / 2, Plan.level)
for _, x in { library[1] + inset, library[3] - inset } do
	assert(occupied(parts.ReadingPane, x, (door.v + library[4]) / 2, Plan.level + guard), "reading side panel")
end
local function study()
	local projected = Plan.study
	assert(near(projected[4], library[2]) and area(projected) > area(library) / 2, "short study")
	assert(near(projected[3] + Plan.guard, Plan.flights.library.u - Plan.width / 2), "stair inlay recess")
	local edge = projected[3] + inset
	assert(occupied(parts.ReadingCorner, edge, library[2] + inset, Plan.level + guard / 2), "open landing edge")
	assert(occupied(parts.Newel, edge + Plan.guard, library[2] + inset, Plan.level + guard / 2), "open newel")
	assert(Plan.inReading(0, projected[2] + width) and Plan.inReading(0, door.v + width), "private rooms")
	assert(Plan.inReading(-door.half - width, library[2] + width), "private return")
	assert(not Plan.inReading(Plan.flights.library.u, library[2] + width), "public landing")
	assert(not Plan.inReading(0, projected[2] - width), "open void")
	clear({ -half, projected[2], half, projected[4] }, Floors.top, Floors.top + head)
	clear(
		{ projected[1] + Plan.guard, projected[4] - width, -door.half - Plan.guard, door.v + door.depth / 2 },
		Plan.level,
		Plan.roof
	)
	local group = assert(readingDeck:FindFirstChild(Structure.library.projection))
	local piers = 0
	for _, p in group:GetChildren() do
		assert(p:IsA("BasePart") and p.Transparency == 0, "exposed study " .. p.Name)
		if p.Name == "PierShoe" then
			local xyz = origin:PointToObjectSpace(p.Position) * M
			local x, y = xyz.X, -xyz.Z
			assert(occupied(parts.Bearer, x, y, Plan.level - depth), "pier misses bearer")
			assert(occupied(parts.Bearing, x, y, Plan.level - depth - Kit.Detail.SHOE_H * M), "unsupported beam")
			piers += 1
		end
	end
	assert(piers == 2 and #parts.Coffer == 20 and #parts.BeamBead == #parts.Beam, "incomplete soffit")
	for _, y in { projected[2] + inset, projected[4] + inset } do
		assert(occupied(parts.ReadingPane, 0, y, Plan.level + guard), "missing study enclosure")
	end
end
study()
rail((library[3] + Plan.flights.library.u + Plan.width / 2) / 2, library[2] + inset, Plan.level)
local mid = (arrival[1] + arrival[3]) / 2
rail(mid, arrival[2] + inset, Plan.level)
rail(mid, arrival[4] - inset, Plan.level)
rail(arrival[3] - inset, (arrival[2] + arrival[4]) / 2, Plan.level)
rail(Plan.flights.outward.u, Plan.void[2] - inset, Plan.level)
rail(Plan.void[3] + inset, (Plan.void[2] + Plan.void[4]) / 2, Plan.level)
rail(Plan.flights.outward.u, Plan.void[4] + inset, Plan.level)
rail(Plan.flights.outward.u, Plan.void[4] + inset, Plan.flights.outward.high)

local treads = 0
for _, f in Plan.flights do
	local rise = (f.high - f.low) / f.rises
	assert(rise <= Kit.Plan.STAIR_RISER * M and Plan.roof - f.high >= head, "flight section")
	local u, v = f.u, f.v
	for i = 1, f.rises - 1 do
		local h = f.low + i * rise
		local x, y = u + f.du * Plan.going, v + f.dv * Plan.going
		local du, dv = math.abs(f.dv) * width / 2, math.abs(f.du) * width / 2
		clear({ math.min(u, x) - du, math.min(v, y) - dv, math.max(u, x) + du, math.max(v, y) + dv }, h, Plan.roof)
		assert(occupied(parts.Nosing, u, v, h) and occupied(parts.Tread, x, y, h), "disconnected step")
		local level = f.low + (f.high - f.low) * (i - 0.5) / (f.rises - 1)
		for _, side in { -1, 1 } do
			local offset = side * (Plan.width / 2 - inset)
			local a, b = (x + u) / 2 - f.dv * offset, (v + y) / 2 + f.du * offset
			rail(a, b, level)
			assert(occupied(parts.Stringer, a, b, level), "unsupported balustrade")
		end
		u, v = x, y
		treads += 1
	end
	assert(occupied(parts.Border, u, v, f.high) or occupied(parts.Rest, u, v, f.high), "missing last riser")
end
assert(#parts.Nosing == treads and #parts.Tread == treads, "tread count")
assert(#parts.Traction == treads and #parts.Rebate == treads, "step profiles")
assert(#parts.Column == 23 and #parts.Ferrule == #parts.Column and #parts.Collar == #parts.Column, "column hardware")
assert(#parts.PaneGasket == 2 * #parts.Stile and #parts.GlassHead == #parts.HeadBead, "reading seals")
assert(#parts.MosaicJoint == #parts.Drip and #parts.WaterNose == #parts.Drip, "pool courses")
local mineral, slate = 0, 0
for _, tile in parts.Waterline do
	if tile.Parent and tile.Parent.Name == "LapBasin" then
		assert(tile.Material == N.P.Stone[1] or tile.Material == N.P.BlackStone[1], "mineral waterline")
		mineral += 1
		slate += if tile.Material == N.P.BlackStone[1] then 1 else 0
	end
end
assert(mineral == 196 and slate > 0 and slate < mineral / 2, "limestone with inset slate")
local screens = 0
for _, op in operations do
	if op.output.Name == "Grate" then
		assert(op.subtract and #op.others >= 5, "unperforated drain")
		screens += 1
	end
end
assert(screens == 4 and #parts.Grate == screens, "drain count")
local apertures = 0
for _, op in operations do
	if op.output.Name == "LiftOutGrate" and op.subtract then
		local lifts, slots = 0, 0
		for _, opening in op.others do
			if opening.Name == "FingerLift" then
				lifts += 1
			elseif opening.Name == "Slot" then
				slots += 1
			end
			assert(opening.Size.Y > op.stock.Size.Y, "blind grille cut")
		end
		assert(lifts == 2 and slots > 12, "grip and drainage openings")
		apertures += 1
	end
end
assert(apertures == 1 and #parts.ChannelBed == 4 and #parts.LiftOutGrate == 58, "lap-only removable covers")
local covers = measure(parts.LiftOutGrate, nil, Floors.top)
assert(near(covers, measure(parts.ChannelBed, nil, nil)), "grates span channel")

local slab, field, tank = 0, 0, 0
local gap, edge = math.huge, math.huge
for _, b in Plan.basins do
	local wet, rim, bed = Plan.bounds(b, 0), Plan.rim(b), Plan.bounds(b, depth)
	clear(wet, -b.depth, 0)
	assert(occupied(parts.BasinBed, (b.u0 + b.u1) / 2, (b.v0 + b.v1) / 2, -b.depth - depth), "short bearing")
	slab += area(Plan.bounds(b, finish))
	field += area(rim)
	tank += area(wet)
	for _, pier in L.Piers do
		local function distance(r: Rect): number
			local x = pier.u - math.clamp(pier.u, r[1], r[3])
			local y = pier.v - math.clamp(pier.v, r[2], r[4])
			return math.sqrt(x * x + y * y) - pier.r
		end
		gap = math.min(gap, distance(bed))
		edge = math.min(edge, distance(rim))
	end
end
assert(gap > 0 and edge >= width, "pier clearance")
assert(near(measure(parts.FloorSlab, nil, -finish) + slab, polygon(L.Plate)), "structural plate")
assert(near(measure(parts.StoneField, -finish, 0) + field, polygon(L.Plate)), "oak plate")
assert(
	near(measure(parts.HonedStone, nil, Floors.top) + measure(parts.CopingEdge, nil, Floors.top) + covers + tank, field),
	"flush coping"
)
local infill = L.WestInfill
assert(
	occupied(parts.StoneField, (infill.u0 + infill.u1) / 2, (infill.v0 + infill.v1) / 2, 0),
	"west bearing uncovered"
)
assert(
	occupied(parts.StoneField, (L.Pool.u0 + L.Pool.u1) / 2, (L.Pool.v0 + Plan.basins.lap.v0) / 2, 0),
	"infill south of lap basin"
)
print(
	"PASS residence93 clearances",
	treads,
	"treads",
	width,
	"clear",
	Plan.roof - Plan.level,
	"head",
	edge,
	"rim to pier",
	gap,
	"bed to pier"
)
print(
	"PASS residence93_structure",
	new,
	"new upper and wet parts",
	#records,
	"structural incl floor, shell, grid, hall"
)
