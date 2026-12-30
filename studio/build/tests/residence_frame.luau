--!strict
-- Run from the root:
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_frame.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Surfaces.luau studio/build/Build/ResidenceFrame.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, surfaceSrc, frameSrc = ...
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
-- planner's axes for the joint and coplanarity checks on all hall courses.
local records = {}
local kit = table.clone(Kit)
kit.run = function(parent, name, points, section, finish, opts)
	for _, s in Kit.Joint.plan(points, section, opts) do
		table.insert(records, {
			path = name,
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
local Frame = Mock.load(frameSrc, "ResidenceFrame", {
	ResidenceNative = native,
	Surfaces = Mock.load(surfaceSrc, "Surfaces", { Kit = Kit }),
})
local root = Mock.new("Folder")
Frame.build(root)
local parts: { [string]: { BasePart } } = {}
local count = 0
for _, p in root:GetDescendants() do
	if p:IsA("BasePart") then
		assert(p.Anchored and p.Locked and p:GetAttribute(Kit.STRUCTURAL), p.Name .. " unlocked")
		assert(p.CanCollide and math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0, p.Name .. " not solid")
		local list = parts[p.Name] or {}
		table.insert(list, p)
		parts[p.Name] = list
		count += 1
	end
end

local function position(p: BasePart): (number, number, number)
	local c = origin:PointToObjectSpace(p.Position) * scale
	return c.X, -c.Z, c.Y
end

-- Check the actual wedge hypotenuse and inward right angle on both plates.
local function area(name: string, outline: { { number } }, top: number): number
	local total = 0
	local chamfer = outline[2][1] - outline[2][2]
	for _, part in parts[name] do
		local u, v, h = position(part)
		local size = part.Size * scale
		if part:IsA("WedgePart") then
			local basis = origin:ToObjectSpace(part.CFrame)
			assert(near(math.abs(u) + math.abs(v), chamfer), name .. " slope off perimeter")
			assert(
				near(basis.UpVector.X, math.sign(u)) and near(basis.LookVector.Z, -math.sign(v)),
				name .. " reversed corner"
			)
			assert(near(size.Y, size.Z) and near(h + size.X / 2, top), name .. " wedge section")
			total += size.Y * size.Z / 2
		else
			assert(near(h + size.Y / 2, top), name .. " level")
			total += size.X * size.Z
		end
	end
	return total
end

local function opening(r: typeof(L.Pool), bottom: number): number
	for _, p in root:FindFirstChild("Floor"):GetDescendants() do
		if p:IsA("BasePart") and not p:IsA("WedgePart") then
			local u, v, h = position(p)
			local d = p.Size * scale / 2
			assert(
				h + d.Y <= bottom + tolerance
					or u + d.X <= r.u0 + tolerance
					or u - d.X >= r.u1 - tolerance
					or v + d.Z <= r.v0 + tolerance
					or v - d.Z >= r.v1 - tolerance,
				"blocked opening " .. p.Name
			)
		end
	end
	return (r.u1 - r.u0) * (r.v1 - r.v0)
end

local holes = opening(L.Pool, -L.PoolDepth)
-- Independent R031 survey areas from plan_geometry.json, including basin and core.
local floor = area("StoneField", L.Plate, 0) + holes
local roof = area("HallRoof", L.Hall, L.RoofTop) + 4 * L.Core.halfU * L.Core.halfV
assert(near(floor, 10368) and near(roof, 1600), "plate area")
assert(near(area("FloorSlab", L.Plate, -Kit.Detail.FINISH_T * scale) + holes, floor), "floor support")
-- Sample the centre of each axial passage between the hall and its gallery.
-- Check the entire finish, including each wedge, separately from the slab.
local function passage(u: number, v: number): boolean
	local centre = N.cf(u, v, 0).Position
	for _, part in parts.StoneField do
		local p = part.CFrame:PointToObjectSpace(centre)
		if
			part:IsA("Part")
			and math.abs(p.X) <= part.Size.X / 2
			and math.abs(p.Z) <= part.Size.Z / 2
			and near(p.Y, part.Size.Y / 2)
		then
			return true
		end
	end
	return false
end
for _, part in parts.StoneField do
	assert(part.Material == Kit.Palette.Oak[1] and part.Color == Kit.Palette.Oak[2], "hall floor finish")
end
for _, part in parts.FloorSlab do
	assert(part.Material == Kit.Palette.Concrete[1] and part.Color == Kit.Palette.Concrete[2], "hall slab")
end
for _, side in { -1, 1 } do
	assert(passage(side * (L.Hall[3][1] + L.Gallery[3][1]) / 2, 0), "east/west passage")
	assert(passage(0, side * (L.Hall[5][2] + L.Gallery[5][2]) / 2), "north/south passage")
end
local bed = parts.BasinBed[1]
local _, _, bedH = position(bed)
assert(near(bedH + bed.Size.Y * scale / 2, -L.PoolDepth), "basin clear depth")

for _, pier in L.Piers do
	local model = assert(root:FindFirstChild("Columns"):FindFirstChild(pier.name))
	local bottom = (Kit.DataCentre.MachineY - L.GroundY) * scale + L.DeckheadOffset
	for _, name in { "TransferPier", "Plinth", "FootRing", "Pier", "HeadRing", "Capital" } do
		local p = assert(model:FindFirstChild(name))
		local u, v, h = position(p)
		assert(near(u, pier.u) and near(v, pier.v), "off grid " .. pier.name)
		assert(near(h - p.Size.X * scale / 2, bottom), "bearing " .. name)
		local r = p.Size.Y * scale / 2
		assert(r <= pier.r + tolerance and (name == "Pier" or near(r, pier.r)), "collar " .. name)
		local du = u - math.clamp(u, L.Pool.u0, L.Pool.u1)
		local dv = v - math.clamp(v, L.Pool.v0, L.Pool.v1)
		assert(du * du + dv * dv > r * r, "pier in basin")
		bottom = h + p.Size.X * scale / 2
		if name == "TransferPier" then
			assert(near(bottom, L.SlabBottom), "underside seat")
			bottom = 0
		end
	end
	assert(near(bottom, L.Ceiling), "capital level")
end

local jambs = parts.PortalReturn
assert(#jambs == 8, "four open crossings")
for _, p in jambs do
	local u, v, h = position(p)
	assert(near(math.min(math.abs(u), math.abs(v)) - p.Size.X * scale / 2, L.AxisWidth / 2), "axis width")
	assert(near(h * 2, L.AxisHead) and near(p.Size.Y * scale, L.AxisHead), "axis head")
end
local joints = Kit.Joint.audit(records)
local faces = Kit.Joint.coplanar(records)
assert(joints.joints.corner > 0 and #joints.offenders == 0, "hall mitres")
assert(#faces.overlaps == 0, "overlapping hall faces")

-- Take the two new courses out of the fixture and check that the released
-- installation reproduces them in place under a translated, turned frame.
local r = L.WestInfill
local u, v = (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2
local bearing = parts.PitBed[1]
local deck = assert(bearing.Parent, "missing floor")
local before = #deck:GetChildren()
local expected: { [string]: BasePart } = {}
local level = L.SlabBottom + L.Arrival - L.Ring.bottom
for _, name in { "FloorSlab", "StoneField" } do
	for _, part in parts[name] do
		local x, y, h = position(part)
		if near(x, u) and near(y, v) then
			local size = part.Size * scale
			assert(not expected[name] and near(size.X, r.u1 - r.u0) and near(size.Z, r.v1 - r.v0), "west coverage")
			assert(near(h - size.Y / 2, level), "west bearing gap")
			level = h + size.Y / 2
			expected[name] = part
			part.Parent = nil
		end
	end
end
assert(near(level, 0) and #deck:GetChildren() == before - 2, "west floor not flush")
local frame = N.cf(u, v, 0, 45)
assert(not pcall(Frame.infill, deck, frame), "accepted displaced floor")
for _, part in deck:GetChildren() do
	assert(part:IsA("BasePart"), "unexpected floor group")
	part.CFrame = frame * part.CFrame
end
local install = Frame.infill(deck, frame)
assert(#deck:GetChildren() == before - 2, "preflight changed floor")
install()
local installed = deck:GetChildren()
assert(#installed == before and not pcall(Frame.infill, deck, frame), "duplicate west infill")
for i = before - 1, before do
	local part = installed[i]
	local ref = assert(expected[part.Name], "unexpected west course")
	local pose = frame * ref.CFrame
	assert(part:IsA("BasePart") and part.Anchored and part.Locked and part.CanCollide, "west collision")
	assert(
		part:GetAttribute(Kit.STRUCTURAL) and part.Material == ref.Material and part.Color == ref.Color,
		"west finish"
	)
	assert(
		(part.Size - ref.Size).Magnitude <= tolerance and (part.Position - pose.Position).Magnitude <= tolerance,
		"west fit"
	)
	assert((part.CFrame.RightVector - pose.RightVector).Magnitude <= tolerance, "west heading")
	expected[part.Name] = nil
end
print("PASS residence_frame", count, "structural parts", floor, "plate", roof, "hall", joints.joints.corner, "mitres")
