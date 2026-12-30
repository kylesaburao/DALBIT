--!strict
-- Run from the root:
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_shell.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/ResidenceShellSkin.luau studio/build/Build/ResidenceShell.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, skinSrc, shellSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Fixture = require("./residence_fixture")
local Kit, N = Fixture.load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local L, scale = N.Plan, N.MetresPerStud
local origin = N.cf(0, 0, 0)
local tolerance = Kit.Detail.JOINT_TOL * scale

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= tolerance
end

-- Kit.run uses fromMatrix, whose mock preserves position only. Keep the actual
-- planner's axes for the joint and coplanarity checks on the wall and roof courses.
local records = {}
local kit = table.clone(Kit)
kit.run = function(parent, name, points, section, finish, opts)
	for _, s in Kit.Joint.plan(points, section, opts) do
		table.insert(records, {
			path = name .. tostring(#records + 1),
			shape = s.shape,
			pos = s.centre,
			axes = { s.x, s.y, s.z },
			size = s.size,
			key = tostring(finish),
			structural = true,
		})
	end
	return Kit.run(parent, name, points, section, finish, opts)
end
local native = table.clone(N)
native.Kit = kit
local Rooms = require("../Build/ResidenceRooms")
local Plan = require("../Build/ResidenceShellPlan")
local modules = { ResidenceNative = native, ResidenceRooms = Rooms, ResidenceShellPlan = Plan }
local skin = Mock.load(skinSrc, "ResidenceShellSkin", modules)
local shell = Mock.load(
	shellSrc,
	"ResidenceShell",
	{ ResidenceNative = native, ResidenceRooms = Rooms, ResidenceShellPlan = Plan, ResidenceShellSkin = skin }
)
local root = Mock.new("Folder")
shell.build(root)

local function area(points: Rooms.Polygon): number
	local twice = 0
	for i, p in points do
		local q = points[i % #points + 1]
		twice += p[1] * q[2] - q[1] * p[2]
	end
	return math.abs(twice) / 2
end

local function planVector(v: Vector3): { number }
	return { v.X, -v.Z, v.Y }
end

local lintels: { Vector3 } = {}
local sheets: { [string]: number } = {}
local envelope = assert(root:FindFirstChild("Envelope"), "missing envelope")
-- The perimeter hall runs outside the main plate. Sample the exposed
-- centre lines between it and the surveyed glass, clear of the trim.
local west = Rooms.byId.Q05
local north = (Rooms.innerGlass[5][2] + L.Plate[5][2]) / 2
local probes = {
	N.cf((Rooms.byId.P08.u0 + Rooms.byId.P08.u1) / 2, north, 0).Position,
	N.cf((Rooms.byId.H03.u0 + Rooms.byId.H03.u1) / 2, -north, 0).Position,
	N.cf((Rooms.innerGlass[7][1] + west.u0) / 2, (west.v0 + west.v1) / 2, 0).Position,
}
local openings, frames, count = 0, 0, 0
for _, part in root:GetDescendants() do
	if not part:IsA("BasePart") then
		continue
	end
	count += 1
	assert(part.Locked and part:GetAttribute(Kit.STRUCTURAL) and part.Anchored and part.CanCollide, part:GetFullName())
	local cf, size = part.CFrame, part.Size
	assert(math.min(size.X, size.Y, size.Z) > 0, "zero thickness")
	if part.Name == "GlazingBar" then
		frames += 1
	elseif part.Name == "BronzeHead" then
		openings += 1
		table.insert(lintels, origin:PointToObjectSpace(cf.Position) * scale)
		assert(near((origin:PointToObjectSpace(cf.Position).Y - size.Y / 2) * scale, Rooms.doorHead), "door head")
	end
	if not part:IsDescendantOf(envelope) then
		continue
	end
	local isWedge = part:IsA("WedgePart")
	table.insert(records, {
		path = part:GetFullName(),
		shape = if isWedge then "Wedge" else "Block",
		pos = planVector(cf.Position),
		axes = { planVector(cf.RightVector), planVector(cf.UpVector), planVector(cf.LookVector * -1) },
		size = { size.X, size.Y, size.Z },
		key = part.Material.Name,
		structural = true,
	})
	local thickness = if isWedge then size.X else size.Y
	local bottom = (origin:PointToObjectSpace(cf.Position).Y - thickness / 2) * scale
	local surface = (if isWedge then size.Y / 2 else size.X) * size.Z * scale * scale
	local key = if part.Name == "Ceiling" then part.Parent.Name else part.Name
	if key == "RevealFloor" then
		assert(part.Material == Kit.Palette.Oak[1] and part.Color == Kit.Palette.Oak[2], "perimeter floor finish")
		assert(near(bottom, Kit.Residence.ShellBottom) and near(bottom + thickness * scale, 0), "reveal section")
		for i = #probes, 1, -1 do
			local p = cf:PointToObjectSpace(probes[i])
			if
				not isWedge
				and math.abs(p.X) <= size.X / 2
				and math.abs(p.Z) <= size.Z / 2
				and near(p.Y, size.Y / 2)
			then
				table.remove(probes, i)
			end
		end
	end
	local room = Rooms.byId[key]
	if room ~= nil then
		assert(near(bottom, room.ceiling), "room soffit " .. key)
	end
	sheets[key] = (sheets[key] or 0) + surface
end
assert(#probes == 0, "uncovered outer gallery")
local total = area(Rooms.innerGlass)
assert(near(sheets.RevealFloor, total - area(L.Plate)), "floor ring")
assert(near(sheets.RoofPlate, total - area(L.Hall)), "hall cutout")
assert(near(sheets.GalleryCeiling, sheets.RoofPlate - area(Rooms.byId.W01.poly)), "pool clear to high roof")
for _, room in Rooms.list do
	if not room.subspace and room.ceiling < Rooms.galleryCeiling then
		assert(near(sheets[room.id], area(Plan.envelope(room))), "ceiling coverage " .. room.id)
	end
end
-- Sweep the full clear rectangle in station space. The mock retains each
-- part's centre and the run length on local X, including diagonal members.
local glazing = assert(root:FindFirstChild("ViewFrames"))
local schedule = shell.views()
local glass = Rooms.innerGlass
local halfWall = Rooms.wall / 2
local houseAisle = Kit.Plan.CLEAR_AISLE * scale
local lines = Plan.make()
local function checkAisle(axis: CFrame, lo: number, hi: number)
	for _, group in { lines.h, lines.v } do
		for _, line in group do
			local function position(x: number): Vector3
				local h = line.axis == "h"
				local cf = N.cf(if h then x else line.at, if h then line.at else x, 0)
				return axis:PointToObjectSpace(cf.Position) * scale
			end
			for _, span in line.spans do
				local a, b = position(span.lo), position(span.hi)
				if math.max(a.X, b.X) + halfWall > lo and math.min(a.X, b.X) - halfWall < hi then
					-- Inward is -Z on the counterclockwise wall frame.
					assert(
						-math.max(a.Z, b.Z) - Rooms.wall >= houseAisle - tolerance,
						`partition {line.axis} {line.at} in gallery opening`
					)
				end
			end
		end
	end
end

local gallery = 0
for _, w in schedule do
	local a, b = glass[w.face], glass[w.face % #glass + 1]
	local heading = math.deg(math.atan2(b[2] - a[2], b[1] - a[1]))
	local mid = N.cf((a[1] + b[1]) / 2, (a[2] + b[2]) / 2, 0, heading)
	local axis = mid * (origin:ToObjectSpace(N.cf(0, halfWall, 0)))
	local start, stop = false, false
	for _, part in glazing:GetChildren() do
		assert(part:IsA("BasePart"))
		local pos = axis:PointToObjectSpace(part.Position) * scale
		if not near(pos.Z, 0) then
			continue
		end
		local half = part.Size * (scale / 2)
		local lo, hi = pos.X - half.X, pos.X + half.X
		if part.Name == "GlazingBar" and near(pos.Y - half.Y, w.sill) and near(pos.Y + half.Y, w.head) then
			start = start or near(hi, w.lo)
			stop = stop or near(lo, w.hi)
		end
		assert(
			lo >= w.hi - tolerance
				or hi <= w.lo + tolerance
				or pos.Y - half.Y >= w.head - tolerance
				or pos.Y + half.Y <= w.sill + tolerance,
			`{part.Name} obstructs face {w.face} at {pos.X}`
		)
	end
	assert(start and stop, `missing glazing bars on face {w.face} at {w.lo}..{w.hi}`)
	local isGallery = w.face == 1
		or (w.face == 5 and math.abs(w.lo) > Kit.Residence.StudioOuter)
		or (w.face == 7 and w.sill == Kit.Residence.NorthSill)
	if isGallery then
		assert(w.sill == Kit.Residence.NorthSill and w.head == Kit.Residence.ViewHead, "gallery profile")
		checkAisle(axis, w.lo - shell.jamb, w.hi + shell.jamb)
		gallery += 1
	end
end
assert(gallery == 13 and #schedule - gallery == 11 and frames == 2 * #schedule, "R031 and gallery apertures")
local joints = Kit.Joint.audit(records)
local faces = Kit.Joint.coplanar(records)
assert(#joints.offenders == 0, "unresolved shell joint")
assert(#faces.overlaps == 0, "coplanar shell faces")

-- Follow the door graph through actual lintel centres. An opening leading
-- into another named space reaches the gallery only if that space does.
local R = Rooms.byId
local function contains(poly: Rooms.Polygon, u: number, v: number): boolean
	local inside = false
	for i, p in poly do
		local q = poly[i % #poly + 1]
		if (p[2] > v) ~= (q[2] > v) and u < p[1] + (v - p[2]) * (q[1] - p[1]) / (q[2] - p[2]) then
			inside = not inside
		end
	end
	return inside
end
local function roomAt(u: number, v: number): string
	for _, r in Rooms.list do
		if not r.subspace and contains(r.poly, u, v) then
			return r.id
		end
	end
	return "Gallery"
end
local links: { [string]: { string } } = {}
local function join(a: string, b: string)
	links[a] = links[a] or {}
	links[b] = links[b] or {}
	table.insert(links[a], b)
	table.insert(links[b], a)
end
-- Open edges drawn without doors.
join(R.A06.id, "Gallery")
join(R.H08.id, "Gallery")
join(R.P03.id, R.P04.id)

local function framed(u: number, v: number): boolean
	for i, p in lintels do
		if near(p.X, u) and near(-p.Z, v) then
			table.remove(lintels, i)
			return true
		end
	end
	return false
end
local seen = 0
local minimum = math.huge
for _, group in { lines.h, lines.v } do
	for _, line in group do
		local h = line.axis == "h"
		for _, d in line.doors do
			local c = (d.lo + d.hi) / 2
			local u, v = if h then c else line.at, if h then line.at else c
			local du, dv = if h then 0 else Rooms.wall, if h then Rooms.wall else 0
			assert(framed(u, v), `missing lintel {u} {v}`)
			local key = roomAt(u - du, v - dv)
			local other = roomAt(u + du, v + dv)
			join(key, other)
			minimum = math.min(minimum, d.hi - d.lo)
			seen += 1
		end
	end
end
local chamber = Plan.chamber()
for _, pair in { { chamber.a, chamber.b }, { chamber.c, chamber.d }, { chamber.e, chamber.f } } do
	local a, b = pair[1], pair[2]
	assert(framed((a[1] + b[1]) / 2, (a[2] + b[2]) / 2), "unframed sleeping chamber opening")
	seen += 1
end
assert(openings == seen and #lintels == 0, "framed doors including the ensuite")
local queue = { "Gallery" }
local reached: { [string]: boolean } = { Gallery = true }
local function visit(i: number)
	for _, nextId in links[queue[i]] do
		if reached[nextId] ~= true then
			reached[nextId] = true
			table.insert(queue, nextId)
		end
	end
end
for i = 1, #Rooms.list + 1 do
	if queue[i] == nil then
		break
	end
	visit(i)
end
for _, r in Rooms.list do
	assert(r.subspace or reached[r.id], "disconnected allocation " .. r.id)
end
-- Finished passage widths after both partition skins have been applied.
local passage = R.H08.v1 - R.H08.v0 - Rooms.wall
local dry = R.H08.u0 - R.W01.u1 - Rooms.wall
local private = R.P10.u0 - R.P08.u1 - Rooms.wall
assert(math.min(passage, dry, private) >= houseAisle, "pinched aisle")
print(
	"PASS residence_shell",
	count,
	"locked",
	openings,
	"openings",
	#schedule,
	"views",
	#queue - 1,
	"connected allocations",
	minimum,
	"minimum door",
	passage,
	dry,
	private,
	"clear aisles"
)
