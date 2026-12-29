--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_partition_ends.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentrePartitionEnds.luau studio/build/Build/DataCentreFrame.luau
-- Test the two built end bays in GUST axes against the liner and the
-- unfused shop stock of the cabinets on either side of each seam.
local kitSrc, nativeSrc, endSrc, frameSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local A = require("../Build/DataCentreLayout")
local R = require("../Build/DataCentreKitRacks")
local F = require("../Build/DataCentreKitFrame")
local W = require("../Build/DataCentrePartitionWallLayout")
local L = require("../Build/DataCentrePartitionLayout")
local K = Mock.kit(kitSrc)
local N = Mock.load(nativeSrc, "Native", {
	["../Kit"] = K,
	["../BuildingFrame"] = require("../BuildingFrame"),
	Common = {},
	DataCentreLayout = A,
})
local ends = Mock.load(endSrc, "Ends", {
	DataCentreNative = N,
	DataCentrePartitionLayout = L,
	DataCentrePartitionWallLayout = W,
	DataCentreKitFrame = F,
	DataCentreKitRacks = R,
})
local frame = Mock.load(frameSrc, "Frame", {
	DataCentreNative = N,
	DataCentreKitFrame = F,
	DataCentreKitRooms = require("../Build/DataCentreKitRooms"),
	DataCentreKitSuspension = require("../Build/DataCentreKitSuspension"),
})
local root, structure = Mock.new("Folder"), Mock.new("Folder")
ends.build(root)
frame.build(structure)
local origin, scale = N.cf(0, 0, 0), N.MetresPerStud
local tol = K.Detail.JOINT_TOL * scale
local function near(x: number, y: number): boolean
	return math.abs(x - y) <= tol
end
type Box = { u: number, v: number, h: number, x: number, y: number, z: number, name: string }
local function bounds(p: BasePart): Box
	local q = origin:PointToObjectSpace(p.Position) * scale
	local s = p.Size * scale / 2
	return { u = q.X - s.X, v = -q.Z - s.Z, h = q.Y - s.Y, x = q.X + s.X, y = -q.Z + s.Z, z = q.Y + s.Y, name = p.Name }
end
local function clear(a: Box, b: Box)
	if math.min(a.x, b.x) - math.max(a.u, b.u) > tol and math.min(a.y, b.y) - math.max(a.v, b.v) > tol then
		assert(
			math.min(a.z, b.z) - math.max(a.h, b.h) <= tol,
			a.name .. " through " .. b.name .. " at " .. a.v .. " / " .. a.h
		)
	end
end
local shells: { Box } = {}
local solids: { Box } = {}
for _, p in root:GetDescendants() do
	if p:IsA("BasePart") then
		assert(p.Locked and p.Anchored and p:GetAttribute(K.STRUCTURAL), "unlocked terminal")
		local b = bounds(p)
		assert(b.h >= -tol and b.z <= L.Top + tol, "terminal height")
		assert(math.min(b.x - b.u, b.y - b.v, b.z - b.h) >= W.Minimum - tol, "undersize " .. p.Name)
		for _, a in shells do
			clear(a, b)
		end
		table.insert(shells, b)
		if p.CanCollide then
			table.insert(solids, b)
		end
	end
end
-- The stock check above excludes overlaps. Both faces must also cover
-- the full backing, including every rib joint and horizontal belt.
for _, web in solids do
	if web.name == "Web" then
		for _, side in { -1, 1 } do
			local area = 0
			for _, skin in shells do
				if if side < 0 then near(skin.x, web.u) else near(skin.u, web.x) then
					local length = math.max(0, math.min(web.y, skin.y) - math.max(web.v, skin.v))
					local height = math.max(0, math.min(web.z, skin.z) - math.max(web.h, skin.h))
					area += length * height
				end
			end
			assert(near(area, (web.y - web.v) * (web.z - web.h)), "open joint on terminal face")
		end
	end
end
-- The central sections are parallel to U. Their long dimension is local X,
-- including the frame's mitred runs (fromMatrix in this mock drops rotation).
local courses = table.freeze({
	Skirt = true,
	Liner = true,
	Transom = true,
	Header = true,
	BaffleBed = true,
	Louvre = true,
	Rib = true,
})
local contacts = 0
local bearing: { [number]: { [string]: boolean } } = { [-1] = {}, [1] = {} }
for _, p in structure:GetDescendants() do
	if p:IsA("BasePart") and courses[p.Name] then
		local a = bounds(p)
		if math.min(math.abs(a.y), math.abs(a.v)) < math.abs(W.SouthReturn) then
			continue
		end
		for _, b in shells do
			clear(a, b)
			if
				(p.Name == "Skirt" or p.Name == "Liner")
				and b.u > a.u
				and b.x < a.x
				and math.min(a.z, b.z) > math.max(a.h, b.h)
				and (near(b.v, a.y) or near(b.y, a.v))
			then
				contacts += 1
				bearing[math.sign(a.v)][a.name] = true
			end
		end
	end
end
local function filled(u: number, v: number, h: number): boolean
	for _, b in solids do
		if
			u >= b.u - tol
			and u <= b.x + tol
			and v >= b.v - tol
			and v <= b.y + tol
			and h >= b.h - tol
			and h <= b.z + tol
		then
			return true
		end
	end
	return false
end

-- Axis projections of every original box and swept cylindrical fitting.
local function stock(groups: { R.Group }, x: number, y: number)
	for _, g in groups do
		for _, piece in g.parts do
			local len = math.sqrt(piece.du ^ 2 + piece.dv ^ 2 + piece.dh ^ 2)
			local function extent(c: number, d: number): (number, number)
				if piece.r == nil then
					return c - d / 2, c + d / 2
				end
				local r = piece.r * math.sqrt(math.max(0, 1 - (d / len) ^ 2))
				return math.min(c, c + d) - r, math.max(c, c + d) + r
			end
			local u, a = extent(x + piece.u, piece.du)
			local v, b = extent(y + piece.v, piece.dv)
			local h, c = extent(piece.h, piece.dh)
			local box = { u = u, v = v, h = h, x = a, y = b, z = c, name = g.name }
			for _, wall in shells do
				if wall.h < A.heights.rows[2] and wall.u < a and wall.x > u then
					clear(wall, box)
				end
			end
		end
	end
end
local top = A.heights.rows[2]
local common, station = R.common(top), R.station(top)
-- Approach each adjacent cabinet obliquely from the clear side of the
-- seam. Keep a full aisle disc and an unobstructed view to the centre.
local function approach(seam: number, face: number, centre: number, side: number)
	local radius = K.Plan.CLEAR_AISLE * scale / 2
	local u = seam + math.sign(centre - seam) * (L.HalfDepth + radius)
	local v = face + side * radius
	for _, b in shells do
		if b.h < R.Height then
			local dx, dy = math.clamp(u, b.u, b.x) - u, math.clamp(v, b.v, b.y) - v
			assert(math.sqrt(dx * dx + dy * dy) >= radius - tol, "blocked cabinet approach")
			assert(
				b.x <= math.min(u, centre)
					or b.u >= math.max(u, centre)
					or b.y <= math.min(v, face)
					or b.v >= math.max(v, face),
				"covered cabinet centre"
			)
		end
	end
end
local function check(run: L.Run, index: number)
	local side = math.sign(run.lo)
	local start = if side > 0 then W.NorthReturn else W.SouthReturn
	local post = if side > 0 then run.hi else run.lo
	local exterior = if side > 0 then A.perimeter[5][2] else A.perimeter[1][2]
	local rect = A.rows[index]
	local row = R.run(rect, A.counts[index])
	local bay = math.round((run.line - row.start) / R.Pitch)
	local seam = row.start + bay * R.Pitch
	assert(bearing[side].Skirt and bearing[side].Liner, "missing contact with actual frame")
	assert(filled(run.line, start, 0) and filled(run.line, post, L.Top), "return misses standard")
	assert(filled(seam, exterior, 0) and filled(run.line, exterior, L.Top), "missing liner seat")
	assert(filled(run.line, post - side * W.Post / 2, L.Soffit), "unsupported standard")
	assert(filled(seam, rect[2], 0) and filled(seam, rect[4], 0), "open seam")
	assert(filled(seam, row.middle, top) and filled(run.line, row.middle, L.Top), "open header")
	if bay % R.Station == 0 then
		stock(station, seam, row.middle)
	end
	for _, face in { -1, 1 } do
		local centre = seam + face * R.Pitch / 2
		approach(seam, rect[2], centre, -1)
		approach(seam, rect[4], centre, 1)
		stock(common, centre, row.middle)
		for _, family in R.Kinds do
			stock(R.front(family), centre, row.middle)
		end
	end
	print("PASS", R.id(index), "seam", seam, "to liner", exterior)
end
for _, run in L.runs do
	if not run.alongU then
		for i, r in A.rows do
			if r[1] < run.line and r[3] > run.line and (if run.lo > 0 then r[2] > run.hi else r[4] < run.lo) then
				check(run, i)
			end
		end
	end
end
print("PASS terminal stock", #shells, "solid", #solids, "liner contacts", contacts)
