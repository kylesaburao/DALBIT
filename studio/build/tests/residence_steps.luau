--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_steps.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/ResidenceSteps.luau
-- Build the actual ring and flights. The mock retains positions only for
-- fromMatrix, so use the Kit joint planner's axes for those pieces.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, stepsSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local J = Kit.Joint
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
local root = Mock.new("Folder")
Mock.load(stepsSrc, "ResidenceSteps", { ResidenceNative = native }).build(root)
local L, M = N.Plan, N.MetresPerStud
local S, C, R = L.Stair, L.Core, L.Ring
local origin = N.cf(0, 0, 0)
local tol = Kit.Detail.JOINT_TOL * M
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= tol
end

local function vector(v: Vector3): { number }
	return { v.X, -v.Z, v.Y }
end

local function record(p: BasePart)
	local cf, d, c = p.CFrame, p.Size, p.Color
	return {
		path = p:GetFullName(),
		shape = if p:IsA("WedgePart") then "Wedge" else "Block",
		pos = vector(cf.Position),
		axes = axes[p] or { vector(cf.RightVector), vector(cf.UpVector), vector(cf.LookVector * -1) },
		size = { d.X, d.Y, d.Z },
		key = table.concat({ tostring(p.Material), tostring(c.R), tostring(c.G), tostring(c.B) }, "/"),
	}
end

type Piece = { u: number, finish: number, h: number, base: number, name: string }
local stairs: { [number]: { Piece } } = { [-1] = {}, [1] = {} }
local records = {}
local area = 0
local west = R.halfU - Kit.Detail.SHOE_D * M / 2
local south = R.halfV - Kit.Detail.SHOE_D * M / 2
local continuous: { [string]: boolean } =
	{ Channel = false, Smoke = false, Diffuser = false, CapRail = false, SoffitWash = false }
for _, p in root:GetDescendants() do
	if not p:IsA("BasePart") then
		continue
	end
	assert(p.Anchored and p.Locked and p:GetAttribute(Kit.STRUCTURAL), p.Name .. " unlocked")
	local rec = record(p)
	table.insert(records, rec)
	local pos, size = origin:PointToObjectSpace(p.Position) * M, p.Size * M
	local u, v, h = pos.X, -pos.Z, pos.Y
	local width, depth = size.X, size.Z
	-- Kit.run puts the length along local X. A single full-length course
	-- leaves the west newel and carries through the south corner.
	if continuous[p.Name] ~= nil and near(u, -west) and v < -S.halfV then
		assert(not continuous[p.Name] and p.CanCollide, "duplicate or loose " .. p.Name)
		assert(near(v + width / 2, -S.halfV), "open newel " .. p.Name)
		assert(near(v - width / 2, -south - depth / 2), "open west guard " .. p.Name)
		continuous[p.Name] = true
	end
	if p.Name == "Walk" then
		assert(p.CanCollide and near(h + size.Y / 2, L.Arrival), "balcony level")
		local innerU, innerV = math.abs(u) - width / 2, math.abs(v) - depth / 2
		assert(near(innerU, C.halfU) or near(innerV, C.halfV), "balcony meets core")
		assert(math.abs(u) + width / 2 <= R.halfU + tol and math.abs(v) + depth / 2 <= R.halfV + tol, "ring perimeter")
		area += width * depth
	elseif p.Name == "Tread" or p.Name == "Nosing" or p.Name == "Rest" then
		assert(p.CanCollide and near(v, 0) and width > 0 and depth + tol >= Kit.Plan.CLEAR_PRIMARY * M, "clear flight")
		table.insert(stairs[math.sign(u)], {
			u = math.abs(u) - width / 2,
			finish = math.abs(u) + width / 2,
			h = h + size.Y / 2,
			base = h - size.Y / 2,
			name = p.Name :: string,
		})
	end
end
assert(near(area, 4 * (R.halfU * R.halfV - C.halfU * C.halfV)), "full ring area")
for name, found in continuous do
	assert(found, "missing west guard " .. name)
end
local function supported(u: number, h: number)
	local pt = { N.xyz(u, 0, h) }
	for _, rec in records do
		if J.distTo(rec, pt) <= Kit.Detail.JOINT_TOL then
			return
		end
	end
	error("no bearing at " .. u .. ", " .. h)
end
for sign, pieces in stairs do
	table.sort(pieces, function(a, b)
		return a.u < b.u
	end)
	local u, height = R.halfU, L.Arrival
	local reached = false
	for _, piece in pieces do
		assert(near(piece.u, u), "open tread joint")
		assert(piece.h <= height + tol and height - piece.h <= Kit.Plan.STAIR_RISER * M + tol, "riser")
		if piece.name == "Rest" then
			assert(
				near(u, S.landingStartU) and near(piece.finish, S.landingEndU) and near(piece.h, S.landingH),
				"landing"
			)
			reached = true
			local pier = sign * (S.pierStartU + S.pierEndU) / 2
			for _, level in { 0, S.pierTop / 2, S.pierTop, piece.base } do
				supported(pier, level)
			end
		end
		u, height = piece.finish, piece.h
	end
	assert(reached and near(u, S.footU) and height <= Kit.Plan.STAIR_RISER * M, "ground connection")
end
local audit = J.audit(records)
local coplanar = J.coplanar(records)
for _, bad in audit.offenders do
	print(bad.kind, bad.a, bad.b, bad.gap, bad.plane, bad.height)
end
for _, bad in coplanar.overlaps do
	print("overlap", bad.a, bad.b, bad.area)
end
assert(#audit.offenders == 0 and #coplanar.overlaps == 0, "check visible joints")
print("PASS residence steps", #records, "locked parts", area, "m² ring, supported flights, continuous west guard")
