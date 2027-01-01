--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_receiving.luau kit \
--     studio/build/Build/Facade.luau studio/build/Build/Common.luau \
--     studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau \
--     studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau \
--     studio/build/Build/ResidencePlumbing.luau studio/build/Build/ResidenceServicesWellness.luau \
--     studio/build/Build/ResidenceServices.luau studio/build/Build/ResidenceSocialDecor.luau \
--     studio/build/Build/ResidenceUtility.luau studio/build/Build/Residence93Receiving.luau

local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furniture, plumbing, wellness, services, decor, utility, receiving =
	...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form, operations = require("./residence_form_fixture").load(formSrc, N)
local Rooms = require("../Build/ResidenceRooms")
local Snapshot = require("../Snapshot")
local modules: { [string]: unknown } = {
	ResidenceNative = N,
	Residence93Form = Form,
	ResidenceRooms = Rooms,
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidenceUtilityPlan = require("../Build/ResidenceUtilityPlan"),
}
modules.ResidenceFurniture = Mock.load(furniture, "ResidenceFurniture", modules)
modules.ResidencePlumbing = Mock.load(plumbing, "ResidencePlumbing", modules)
modules.ResidenceServicesWellness = Mock.load(wellness, "ResidenceServicesWellness", modules)
modules.ResidenceSocialDecor = Mock.load(decor, "ResidenceSocialDecor", modules)
local Services: typeof(require("../Build/ResidenceServices")) = Mock.load(services, "ResidenceServices", modules)
local Utility: typeof(require("../Build/ResidenceUtility")) = Mock.load(utility, "ResidenceUtility", modules)
modules.ResidenceServices = Services
modules.ResidenceUtility = Utility
local root = Mock.new("Folder")
local retained = Kit.folder(root, "Services")
local goods = Kit.folder(Kit.folder(root, "Detail"), retained.Name)
Services.hoist(retained)
Utility.hoist(goods)
local origin = N.cf(0, 0, 0)
local S = N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * S

local Receiving: typeof(require("../Build/Residence93Receiving")) =
	Mock.load(receiving, "Residence93Receiving", modules)
local names = Receiving.names
local Plan = require("../Build/Residence93Plan")
local room = Rooms.byId.H01
local function bounds(part: BasePart)
	local cf = origin:ToObjectSpace(part.CFrame)
	local d = part.Size * (S / 2)
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local function reach(x: number, y: number, z: number)
		return math.abs(x) * d.X + math.abs(y) * d.Y + math.abs(z) * d.Z
	end
	local dx, dv, dy = reach(r.X, u.X, l.X), reach(r.Z, u.Z, l.Z), reach(r.Y, u.Y, l.Y)
	local c = cf.Position * S
	return { u0 = c.X - dx, u1 = c.X + dx, v0 = -c.Z - dv, v1 = -c.Z + dv, lo = c.Y - dy, hi = c.Y + dy }
end

local function find(parent: Instance, name: string): Instance
	for _, child in parent:GetDescendants() do
		if child.Name == name then
			return child
		end
	end
	error(name)
end
local function part(parent: Instance, name: string): BasePart
	local item = find(parent, name)
	assert(item:IsA("BasePart"), name)
	return item
end
local function opening()
	for _, wall in Plan.walls do
		if wall.name == "HoistSouth" then
			return wall, wall.doors[1]
		end
	end
	error("no receiving wall")
end

local wall, door = opening()
local reserve = bounds(part(retained, "BlindReturn"))
local incoming = find(retained, names.incoming)
local returns = find(retained, names.returns)
local mouth = bounds(part(incoming, names.board)).v0
local aisle = bounds(part(returns, names.board)).u0
local apron = bounds(part(retained, names.top)).v0
local diffuser = part(retained, names.diffuser)
local housing = bounds(part(retained, "Housing"))
local original, stock, fixtures = Snapshot.take(root), Snapshot.take(goods), Snapshot.take(retained)
local pulls: { BasePart } = {}
local prior = root:GetDescendants()
local owner: { [Instance]: Instance } = {}
local locks, lights = 0, 0
for _, v in prior do
	owner[v] = assert(v.Parent, v.Name)
	if v:IsA("BasePart") then
		if v.Locked then
			locks += 1
		end
		if v.Name == names.pull then
			table.insert(pulls, v)
		end
	elseif v:IsA("Light") then
		assert(v.Parent == diffuser, v.Name)
		lights += 1
	end
end
assert(#pulls == 7 and lights == 1 and locks == 2, "retained service inventory")

local assembled = Receiving.build(root)
assert(assembled.Parent == root and #assembled:GetChildren() == 8, "eight trim groups")
assert(not pcall(Receiving.build, root) and not pcall(Receiving.build, Mock.game), "detached single owner")
local count: { [string]: number } = {}
local total, csg = 0, 0
local west, east, south, north, low, high = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
for _, v in assembled:GetDescendants() do
	assert(next(v:GetTags()) == nil and next(v:GetAttributes()) == nil, "no bindings")
	if v:IsA("Model") then
		continue
	end
	local path = v:GetFullName()
	assert(v:IsA("BasePart") and v.Anchored and not v.Locked and not v.CastShadow, path)
	assert(not v.CanQuery and not v.CanTouch and not v.CanCollide, path)
	total += 1
	if v:IsA("UnionOperation") then
		csg += 1
	end
	count[v.Name] = (count[v.Name] or 0) + 1
	local box = bounds(v)
	west, east = math.min(west, box.u0), math.max(east, box.u1)
	south, north = math.min(south, box.v0), math.max(north, box.v1)
	low, high = math.min(low, box.lo), math.max(high, box.hi)
	assert(box.u0 >= room.u0 - tol and box.u1 <= room.u1 + tol and box.v1 <= room.v1 + tol, path)
	assert(box.lo >= -tol and box.hi <= room.ceiling + tol, path)
	assert(box.u0 >= reserve.u1 - tol or box.v0 >= reserve.v1 - tol, path .. " hoist")
	assert(box.v0 >= wall.at + wall.depth / 2 - tol, path .. " pocket")
	assert(
		box.lo >= door.head - tol
			or box.v0 >= apron - tol
			or box.u1 <= door.centre - door.width / 2 + tol
			or box.u0 >= door.centre + door.width / 2 - tol,
		path .. " doorway"
	)
	local group = assert(v.Parent, v.Name).Name
	if group == names.incoming or group == names.supplies then
		assert(box.v0 >= mouth - tol, path .. " incoming slot")
	elseif group == names.returns then
		assert(box.u0 >= aisle - tol, path .. " returns aisle")
	elseif group == names.shade then
		assert(
			box.u0 >= housing.u0 - tol
				and box.u1 <= housing.u1 + tol
				and box.v0 >= housing.v0 - tol
				and box.v1 <= housing.v1 + tol
				and box.hi <= housing.lo + tol,
			path .. " lamp body"
		)
	else
		assert(box.v0 >= apron - tol, path .. " cabinet front")
	end
	if v.Name == names.escutcheon then
		assert(v:IsA("UnionOperation"), path)
		local paired = false
		for i, p in pulls do
			local d = p.CFrame:PointToObjectSpace(v.Position)
			if math.abs(d.X) * S <= tol and math.abs(d.Y) * S <= tol then
				assert(d.Z > 0 and (d.Z + (v.Size.Y - p.Size.Z) / 2) * S <= tol, "bezel ahead of grip")
				assert(v.Size.X > p.Size.X and v.Size.Z > p.Size.Y, "grip clearance")
				paired = true
				table.remove(pulls, i)
				break
			end
		end
		assert(paired, path)
	end
end
assert(#pulls == 0 and count[names.escutcheon] == 7, "paired pulls")
assert(count[names.keeper] == 16 and count[names.basket] == 8, "shelf banks")
assert(count[names.handle] == 12 and count[names.card] == 6 and count[names.piping] == 6, "bin details")
assert(count[names.band] == 2 and count[names.chase] == 4, "parcels")
local shield = part(assembled, names.lens)
assert(shield:IsA("UnionOperation") and (shield.Position - diffuser.Position).Magnitude * S <= tol, "fixture centre")
local aperture = false
for _, operation in operations do
	if operation.subtract then
		local outer = operation.stock.Size
		local scale = shield.Size.X / outer.X
		if math.abs(outer.Z * scale - shield.Size.Z) * S <= tol then
			for _, cut in operation.others do
				local d = cut.Size * scale
				if d.X > diffuser.Size.X and d.Z > diffuser.Size.Z and cut.Size.Y > outer.Y then
					aperture = true
				end
			end
		end
	end
end
assert(aperture, "through-cut clearing diffuser")
assert(stock == Snapshot.take(goods) and fixtures == Snapshot.take(retained), "unchanged service and stock")
for _, item in prior do
	assert(item.Parent == owner[item], item.Name)
end
local stage = Mock.new("Folder")
local second = Receiving.build(stage)
assert(#stage:GetChildren() == 1 and Snapshot.take(second) == Snapshot.take(assembled), "duplicate in detached stage")
assembled.Parent = nil
assert(Snapshot.take(root) == original and #root:GetDescendants() == #prior, "reversible addition")
print(Snapshot.rows(assembled, true))
print(
	string.format(
		"PASS residence93 receiving %d parts %d unions U %.4f..%.4f V %.4f..%.4f H %.4f..%.4f slot %.4f",
		total,
		csg,
		west,
		east,
		south,
		north,
		low,
		high,
		mouth - reserve.v1
	)
)
