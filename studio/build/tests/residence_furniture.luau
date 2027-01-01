--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_furniture.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furnitureSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form, ops, service = require("./residence_form_fixture").load(formSrc, N)
local F: typeof(require("../Build/ResidenceFurniture")) =
	Mock.load(furnitureSrc, "ResidenceFurniture", { ResidenceNative = N, Residence93Form = Form })
local root = Mock.new("Folder")
local S, tol = N.MetresPerStud, Kit.Detail.JOINT_TOL
local u, v = N.Plan.Pool.u0, N.Plan.Pool.v0
local yaw = 45 -- dining chamfer
local frame = N.cf(u, v, 0, yaw)
local function check(model: Model, seats: number, base: number, top: number?)
	local low, high, count = math.huge, -math.huge, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local size = part.Size
			assert(part.Anchored and math.min(size.X, size.Y, size.Z) > 0, part:GetFullName())
			local y = frame:PointToObjectSpace(part.Position).Y
			local dy = (
				math.abs(part.CFrame.RightVector.Y) * size.X
				+ math.abs(part.CFrame.UpVector.Y) * size.Y
				+ math.abs(part.CFrame.LookVector.Y) * size.Z
			) / 2
			low = math.min(low, y - dy)
			high = math.max(high, y + dy)
			if part:IsA("Seat") then
				assert(part.CanTouch and part.CanCollide and part.CFrame.LookVector == frame.LookVector, "working seat")
				count += 1
			end
		end
	end
	assert(math.abs(low - base / S) < tol, model.Name .. " floor")
	if top ~= nil then
		assert(math.abs(high - top / S) < tol, model.Name .. " finish")
	end
	assert(count == seats, model.Name .. " seats")
end
local w, d, z = Kit.Plan.CHAIR_W * S, Kit.Plan.CHAIR_DEPTH * S, Kit.Plan.TABLE_TOP_Z * S
local width = 4 * w
check(F.chair(root, u, v, yaw), 1, 0, nil)
check(F.sofa(root, u, v, yaw, width, 2 * d, 3), 3, 0, nil)
check(F.bench(root, u, v, yaw, width, d, 4), 4, 0, Kit.Plan.SEAT_Z * S)
check(F.stool(root, u, v, yaw, w, d, z), 1, 0, z)
check(F.desk(root, u, v, yaw, width, d, z), 0, 0, z)
check(F.cabinet(root, u, v, yaw, width, d, z), 0, 0, z)
check(F.shelf(root, u, v, yaw, width, d, 3 * z), 0, 0, 3 * z)
check(F.planter(root, u, v, yaw, w / 2, 2 * z), 0, 0, 2 * z)
check(F.lamp(root, u, v, yaw, z, z), 0, z, 2 * z)
local surface = F.surface(root, u, v, yaw, w, d, 0, z, N.P.Oak)
assert(not surface.CanCollide and surface.Anchored, "decorative surface")
local x, y = F.offset(u, v, -90, 0, d)
assert(math.abs(x - u - d) < tol and y == v, "east-facing cabinet")
print("PASS residence furniture floor support, finish heights and oriented Seat pads")

-- Check the carving itself. The geometric fixture carries the uncut
-- stock bounds, with no assertion about Studio's triangulation.
local types = Mock.load("return { v=Vector3, cf=CFrame }", "types", {})
local signs = { -1, 1 }
local function corners(size: Vector3, visit: (Vector3) -> ())
	for _, i in signs do
		for _, j in signs do
			for _, k in signs do
				visit(types.v.new(i * size.X, j * size.Y, k * size.Z) / 2)
			end
		end
	end
end

local function carving()
	local die, sheet, spray = ops[#ops - 2], ops[#ops - 1], ops[#ops]
	assert(die.subtract and #die.others == 1 and sheet.subtract and #sheet.others == 4, "arched blade cutters")
	local drill = die.others[1]
	assert(
		drill:IsA("Part") and drill.Size.X > die.stock.Size.X and tostring(drill.Shape) == "Enum.PartType.Cylinder",
		"through die"
	)
	local bore = sheet.others[4]
	assert(bore.Size.Y < drill.Size.Y and bore.Size.X > sheet.stock.Size.Z, "hollow underside")
	assert(not spray.subtract and #spray.others == 2 and spray.stock == sheet.output, "three joined blades")
	assert(spray.others[1].Position.Z * spray.others[2].Position.Z < 0, "divergent blades")
	local base = spray.stock.CFrame:PointToObjectSpace(types.v.new())
	local joint = types.v.new(
		base.X * sheet.stock.Size.X / spray.stock.Size.X,
		base.Y * sheet.stock.Size.Y / spray.stock.Size.Y,
		base.Z * sheet.stock.Size.Z / spray.stock.Size.Z
	)
	for i, tool in sheet.others do
		local p = tool.CFrame:PointToObjectSpace(joint)
		local distance = math.sqrt(p.Y * p.Y + p.Z * p.Z)
		if tool == bore then
			assert(distance > bore.Size.Y / 2, "attachment cut through by bore")
		else
			assert(distance < drill.Size.Y / 2, "attachment outside blade")
			corners(sheet.stock.Size, function(c)
				local q = tool.CFrame:PointToObjectSpace(c)
				assert(
					math.abs(q.X) < tool.Size.X / 2
						and math.abs(q.Y) < tool.Size.Y / 2
						and math.abs(q.Z) < tool.Size.Z / 2,
					"untrimmed stock beyond die " .. i
				)
			end)
		end
	end
end

local function foliage(radius: number, height: number)
	local plant = F.fitted.planter(root, u, v, yaw, radius, height)
	local original: { BasePart } = {}
	local lower, upper, area = height, 0, 0
	local materials: { [Enum.Material]: boolean } = {}
	for _, p in plant:GetChildren() do
		assert(p:IsA("BasePart"), p.Name)
		if p.Name == F.fitted.tree.leaf then
			assert(p:IsA("UnionOperation") and p.UsePartColor and p.Transparency == 0, "formed blade")
			assert(
				p.Anchored and not p.Locked and not p.CanCollide and not p.CanTouch and p.CanQuery ~= false,
				"foliage"
			)
			table.insert(original, p)
			materials[p.Material] = true
			area += p.Size.X * p.Size.Z * S ^ 2
			local cf = frame:ToObjectSpace(p.CFrame)
			corners(p.Size, function(c)
				local q = (cf * c) * S
				assert(q.X ^ 2 + q.Z ^ 2 <= radius ^ 2 and q.Y <= height, "outside planter")
				lower, upper = math.min(lower, q.Y), math.max(upper, q.Y)
			end)
		end
	end
	assert(#original == 20 and area > 10 * radius ^ 2, "full crown")
	assert(lower > 0 and lower < height / 2 and upper > height * 0.95, "layered crown")
	assert(materials[N.P.Foliage[1]] and materials[N.P.Lawn[1]] and materials[N.P.Greens[1]], "shaded and new growth")
	carving()

	-- Recreate the leaves alone after changing the base height and bearing.
	local move = N.cf(u, v, z, -yaw) * frame:Inverse()
	local saved: { [BasePart]: CFrame } = {}
	for _, p in plant:GetChildren() do
		assert(p:IsA("BasePart"), p.Name)
		p.CFrame = move * p.CFrame
		saved[p] = p.CFrame
	end
	local rebuilt, copied = Mock.new("Folder"), Mock.new("Folder")
	local count = #ops
	local sample = F.fitted.canopy(rebuilt, plant, nil)
	assert(F.fitted.canopy(copied, plant, sample) == sample and #ops == count + 3, "reuse one carving")
	local n = 0
	for p, cf in saved do
		assert(p.Parent == plant and p.CFrame == cf, "source changed")
		n += 1
	end
	assert(#plant:GetChildren() == n, "unexpected planter insert")
	for _, container in { rebuilt, copied } do
		local leaves = container:GetChildren()
		assert(#leaves == #original, "replacement count")
		for i, old in original do
			local p = leaves[i]
			assert(p:IsA("UnionOperation") and p.Name == old.Name and p.Material == old.Material, "replacement stock")
			assert((p.Position - old.Position).Magnitude < tol and (p.Size - old.Size).Magnitude < tol, "raised crown")
			assert((p.CFrame.RightVector - old.CFrame.RightVector).Magnitude < tol, "bearing")
			assert((p.CFrame.UpVector - old.CFrame.UpVector).Magnitude < tol, "roll")
		end
	end
end

foliage(w / 2, 2 * z)
foliage(w, 2 * z)

-- Displace the raw compound pivot without moving its material. Resizing
-- each individual spray must still leave its visible box in the same place.
local plant = F.fitted.planter(root, u, v, yaw, w, 3 * z)
local shifted, centred = Mock.new("Folder"), Mock.new("Folder")
F.fitted.canopy(centred, plant, nil)
local union = service.UnionAsync
service.UnionAsync = function(...)
	local output = union(...)
	local p = output[1]
	p.CFrame *= types.cf.new(p.Size.X / 3, -p.Size.Y / 2, 0)
	return output
end
F.fitted.canopy(shifted, plant, nil)
service.UnionAsync = union
local reference = centred:GetChildren()
for i, p in shifted:GetChildren() do
	local box = reference[i]
	assert(p:IsA("UnionOperation") and box:IsA("UnionOperation"), "leaf cluster")
	local centre = p.CFrame * types.v.new(-p.Size.X / 3, p.Size.Y / 2, 0)
	assert((centre - box.Position).Magnitude < tol and (p.Size - box.Size).Magnitude < tol, "spray pivot")
end
print("PASS fitted planter blade cuts, crown bounds and detached replacement")

-- The pot moulds are warm. Only the detached spray should require CSG
-- during each build, even when a room fails after placing its planters.
local function batch(fail: boolean): BasePart
	local count, releases = #ops, 0
	local failure = "room failed"
	local ok, result = pcall(F.fitted.withPlanterStock, function()
		carving()
		local stock = ops[#ops].output
		local cf, size, destroy = stock.CFrame, stock.Size, stock.Destroy
		assert(type(stock) == "table", "mock stock")
		rawset(stock, "Destroy", function(self: BasePart)
			releases += 1
			destroy(self)
		end)
		for _ = 1, 2 do
			local tree = F.fitted.planter(root, u, v, yaw, w, 3 * z)
			local n = 0
			for _, p in tree:GetChildren() do
				if p.Name == F.fitted.tree.leaf then
					n += 1
					local old = reference[n]
					assert(p:IsA("UnionOperation") and old:IsA("UnionOperation") and p ~= stock, "independent spray")
					assert(p.Size == old.Size and p.CFrame == old.CFrame, "spray pose")
					assert(p.Material == old.Material and p.Color == old.Color and p.UsePartColor, "spray finish")
				end
			end
			assert(n == #reference and releases == 0, "complete crown before release")
			assert(stock.Parent == nil and stock.CFrame == cf and stock.Size == size, "detached spray changed")
		end
		if fail then
			error(failure, 0)
		end
		return stock
	end)
	assert(if fail then not ok and result == failure else ok and result == ops[#ops].output, tostring(result))
	assert(releases == 1 and #ops == count + 3, "one carving and one release per build")
	return ops[#ops].output
end
local failed = batch(true)
local completed = batch(false)
assert(completed ~= failed, "new build reused disposed stock")
local standalone = F.fitted.planter(root, u, v, yaw, w, 3 * z)
assert(ops[#ops].output.Parent == standalone, "build stock escaped its scope")
print("PASS fitted planter shared carving, pose, finish and cleanup on success and failure")
