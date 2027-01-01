--!strict
-- Run from root:
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_services.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/ResidenceServicesWellness.luau studio/build/Build/ResidenceServices.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furniture, plumbing, wellness, services = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local Rooms = require("../Build/ResidenceRooms")
local R = Rooms.byId
local modules: { [string]: unknown } = {
	ResidenceNative = N,
	Residence93Form = Form,
	ResidenceRooms = Rooms,
	ResidenceFurniture = Mock.load(furniture, "ResidenceFurniture", { ResidenceNative = N, Residence93Form = Form }),
	ResidencePlumbing = Mock.load(plumbing, "ResidencePlumbing", { ResidenceNative = N, Residence93Form = Form }),
}
modules.ResidenceServicesWellness = Mock.load(wellness, "ResidenceServicesWellness", modules)
local Services: typeof(require("../Build/ResidenceServices")) = Mock.load(services, "ResidenceServices", modules)
local root = Mock.new("Folder")
Services.build(root)
local origin = N.cf(0, 0, 0)
local S = N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * S
local parts, seats = 0, 0
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= tol
end

-- In the mock lookAt remembers position alone. Check the route against all
-- solid pieces with their projected extents, including the seat pads.
local function check(part: BasePart, r: Rooms.Room)
	local size = part.Size * S
	assert(part.Anchored and math.min(size.X, size.Y, size.Z) > 0, part:GetFullName())
	local frame = origin:ToObjectSpace(part.CFrame)
	local function radius(a: number, b: number, c: number)
		return (math.abs(a) * size.X + math.abs(b) * size.Y + math.abs(c) * size.Z) / 2
	end
	local centre = origin:PointToObjectSpace(part.Position) * S
	local u, v, h = centre.X, -centre.Z, centre.Y
	local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
	local x, y, z = radius(right.X, up.X, look.X), radius(right.Z, up.Z, look.Z), radius(right.Y, up.Y, look.Y)
	assert(h + z <= r.ceiling + tol, part:GetFullName() .. " above ceiling")
	if part:IsA("Seat") then
		assert(part.CanCollide and part.CanTouch, part:GetFullName())
		seats += 1
	end
	if not part.CanCollide then
		return
	end
	assert(h - z >= -tol or r == R.W01, part:GetFullName() .. " below floor")
	local function clear(u0: number, v0: number, u1: number, v1: number, region: string)
		assert(
			u + x <= u0 + tol or u - x >= u1 - tol or v + y <= v0 + tol or v - y >= v1 - tol,
			part:GetFullName() .. " in " .. region
		)
	end
	clear(R.W01.u1, R.H07.v1, R.W06.u0, R.W04.v0, "dry connector")
	clear(R.H08.u0, R.H08.v0, R.H08.u1, R.H08.v1, "service gallery")
	clear(R.H10.u0, R.H10.v1, R.H10.u1, R.H08.v0, "escape approach")
	clear(-58.5, -21.5, -52.5, -17.5, "movement bay")
	clear(R.H09.u0, R.H09.v0, R.H09.u1, R.H09.v1, "north reserve")
	clear(R.H10.u0, R.H10.v0, R.H10.u1, R.H10.v1, "south reserve")
	for _, pier in N.Plan.Piers do
		local du = math.max(math.abs(u - pier.u) - x, 0)
		local dv = math.max(math.abs(v - pier.v) - y, 0)
		assert(du * du + dv * dv >= pier.r * pier.r, part:GetFullName() .. " in " .. pier.name)
	end
end

for _, id in
	{
		"W01",
		"W02",
		"W03",
		"W04",
		"W05",
		"W06",
		"H01",
		"H02",
		"H03",
		"H04",
		"H05",
		"H06",
		"H06B",
		"H07",
		"H08",
		"H09",
		"H10",
	}
do
	local folder = assert(root:FindFirstChild(id), id)
	local count = parts
	for _, p in folder:GetDescendants() do
		assert(p.Name ~= "Legend" and not p:IsA("SurfaceGui") and not p:IsA("TextLabel"), p:GetFullName())
		if p:IsA("BasePart") then
			check(p, R[id])
			parts += 1
		end
	end
	assert(folder:IsA("Folder") and parts > count, id .. " missing")
end
local FITOUT = "Fitout"
local hoist = assert(root:FindFirstChild(R.H01.id):FindFirstChild(FITOUT):FindFirstChild("HoistReserve"))
for _, name in { "BlindReturn", "BlindFront" } do
	local wall = assert(hoist:FindFirstChild(name))
	assert(wall.Locked and wall.CanCollide, wall:GetFullName())
end
for _, r in { R.H09, R.H10 } do
	local reserve = assert(root:FindFirstChild(r.id):FindFirstChild(FITOUT))
	local edges, ends, lights = 0, 0, 0
	for _, piece in reserve:GetDescendants() do
		if piece.Name == "ReserveEdge" then
			edges += 1
		elseif piece.Name == "ReserveEnd" then
			ends += 1
		elseif piece:IsA("Light") then
			lights += 1
		end
	end
	assert(edges == 2 and ends == 2 and lights == 2, r.id .. " reserve border or lighting")
end
local water =
	assert(root:FindFirstChild(R.W01.id):FindFirstChild(FITOUT):FindFirstChild("LapPool"):FindFirstChild("Water"))
local p = N.Plan.Pool
local centre = origin:PointToObjectSpace(water.Position) * S
assert(near(2 * centre.X, p.u0 + p.u1) and near(-2 * centre.Z, p.v0 + p.v1), "pool location")
assert(near(water.Size.X * S, p.u1 - p.u0) and near(water.Size.Z * S, p.v1 - p.v0), "pool size")
assert(near(water.Size.Y * S, N.Plan.PoolDepth) and near(centre.Y * 2, -N.Plan.PoolDepth), "depth")
assert(not water.CanCollide and water.Transparency > 0 and water.Transparency < 1, "pool cover")
print("PASS residence_services", parts, "parts", seats, "seats", "sign-free reserves")
