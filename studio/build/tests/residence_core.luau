--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_core.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Walls.luau studio/build/Build/ResidenceCore.luau
-- Reproject the built leaves into the house landing. Check against the
-- passenger geometry, including the clear cab envelope below the sill.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, wallsSrc, coreSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local House = require("../../lifts/LiftGeometry")
local Frame = require("../BuildingFrame")
local Door = require("../ResidenceDoor")
local Motion = require("../Build/ResidenceDoorsPlan")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local walls = Mock.load(wallsSrc, "Walls", { Kit = Kit, BuildNames = require("../BuildNames") })
local core = Mock.load(coreSrc, "ResidenceCore", {
	ResidenceNative = N,
	Walls = walls,
	ResidenceDoorsPlan = Motion,
	["../ResidenceDoor"] = Door,
})
local root = Mock.new("Folder")
core.build(root)

local plan, lifts, layout = Kit.Plan, Kit.Lifts, N.Plan
local C, scale = layout.Core, N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL
local doors = House.doors(plan)
local lobby = assert(root:FindFirstChild(Kit.Residence.Lobby))
local shell = assert(lobby:FindFirstChild("CoreShell"))
local frame: Frame.Frame = table.clone(Kit.GroundHall)
frame.plateX, frame.plateY = C.originX, C.originY
frame.yaw -= 90 -- The upper-grid U axis points along house +y.
frame.y0 = layout.GroundY + layout.Arrival / scale
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= tol
end

type Box = { x0: number, x1: number, y0: number, y1: number, z0: number, z1: number }
local function bounds(p: BasePart): Box
	local wx, wy, wz = Frame.plateToWorld(Kit.Building, p.Position.X, -p.Position.Z, p.Position.Y - Kit.Y0)
	local x, y, z = Frame.worldToPlate(frame, wx, wy, wz)
	local dx, dy, dz = p.Size.Z / 2, p.Size.X / 2, p.Size.Y / 2
	-- seoul_mock keeps centres only for lookAt. A Kit.trimRun member's
	-- long axis is local Z, vertical on the jamb and along U on the head.
	if p.Name == "LiftCasing" then
		dx = p.Size.Y / 2
		if p.Size.Z > plan.LIFT_DOOR + tol then
			dz = p.Size.Z / 2
		else
			dy, dz = p.Size.Z / 2, p.Size.X / 2
		end
	end
	return { x0 = x - dx, x1 = x + dx, y0 = y - dy, y1 = y + dy, z0 = z - dz, z1 = z + dz }
end

local function crosses(b: Box, r: { number }, low: number, high: number): boolean
	return b.x1 > r[1] + tol
		and b.x0 < r[3] - tol
		and b.y1 > r[2] + tol
		and b.y0 < r[4] - tol
		and b.z0 < high - tol
		and b.z1 > low + tol
end

local opening = C.portalHalfV / scale
local aisle = { C.originX - opening, C.originY - C.halfU / scale, C.originX + opening, C.originY + C.halfU / scale }
local moving = assert(lobby:FindFirstChild(core.portals))
local sensors: { [BasePart]: boolean } = {}
local travel: { [BasePart]: number } = {}
local ends: { [number]: boolean } = {}
local atomic = Mock.load("return Enum.ModelStreamingMode.Atomic", "Atomic", {})
local origin = N.cf(0, 0, layout.Arrival)
local height = (C.portalTop - layout.Arrival) / scale
local outer, inner = C.portalLeafOuterU / scale, C.portalLeafInnerU / scale
for _, portal in moving:GetChildren() do
	assert(portal:IsA("Model") and portal:HasTag(Door.Tag) and portal.ModelStreamingMode == atomic, portal.Name)
	local sensor = assert(portal.PrimaryPart, "missing sensor")
	sensors[sensor] = true
	assert(not sensor.CanQuery and sensor.Transparency == 1, sensor.Name)
	assert(
		near(sensor.Size.X, 2 * opening) and near(sensor.Size.Y, height) and near(sensor.Size.Z, Door.Depth),
		"sensor aperture"
	)
	local offset = origin:ToObjectSpace(sensor.CFrame)
	local centre = offset.Position
	assert(
		near(math.abs(centre.X), (inner + outer) / 2) and near(centre.Y, height / 2) and near(centre.Z, 0),
		"sensor position"
	)
	assert(near(offset.RightVector.Z, -1) and near(offset.UpVector.Y, 1), "sensor X must follow V")
	local hand = math.sign(centre.X)
	assert(not ends[hand], "duplicate corridor end")
	ends[hand] = true
	local sides: { [number]: boolean } = {}
	for _, leaf in portal:GetChildren() do
		if not leaf:IsA("Model") then
			continue
		end
		local rootPart = assert(leaf.PrimaryPart, "missing leaf pivot")
		local stroke = leaf:GetAttribute(Door.Travel)
		local relative = sensor.CFrame:ToObjectSpace(rootPart.CFrame)
		assert(leaf:GetAttribute(Door.Closed) == relative and type(stroke) == "number", "client leaf contract")
		local side = math.sign(relative.Position.X)
		assert(not sides[side] and near(stroke, side * opening), "opposed full stroke")
		sides[side] = true
		local first, last = math.huge, -math.huge
		local bosses: { [number]: boolean } = {}
		for _, p in leaf:GetDescendants() do
			assert(p:IsA("BasePart"), "portal hardware only")
			local b = bounds(p)
			local a, z = side * (C.originX - b.x1), side * (C.originX - b.x0)
			first, last = math.min(first, a, z), math.max(last, a, z)
			local u = hand * ((b.y0 + b.y1) / 2 - C.originY)
			local half = (b.y1 - b.y0) / 2
			assert(u - half >= inner - tol and u + half <= outer + tol, p.Name .. " outside pocket section")
			assert(b.z0 > 0 and b.z1 < height, p.Name .. " hits track or threshold")
			if p.Name == core.stile then
				assert(near(2 * half, outer - inner), "lost thick meeting stile")
			elseif p.Name == "Boss" then
				bosses[math.sign(u - (inner + outer) / 2)] = true
			end
			travel[p] = stroke
		end
		assert(bosses[-1] and bosses[1], "both faces finished")
		assert(near(first, 0) and near(last, opening - Motion.gap / scale), "closed seal or pocket stop")
	end
	assert(sides[-1] and sides[1], "paired leaves")
end
assert(ends[-1] and ends[1], "two automatic ends")
local spans: { Box } = {}
local parts: { [BasePart]: Box } = {}
local count, leaves, seams, panels = 0, 0, 0, 0
for _, p in lobby:GetDescendants() do
	if not p:IsA("BasePart") then
		continue
	end
	count += 1
	if p:IsDescendantOf(moving) then
		assert(p.Anchored and not p.Locked and not p.CanCollide and not p.CanTouch, p.Name)
		if sensors[p] then
			continue -- the invisible trigger spans the approach on each side
		end
	end
	local b = bounds(p)
	local stroke = travel[p]
	if stroke ~= nil then
		-- The housing and landing are convex along the whole stroke.
		-- Reproject the fully open position onto the house's -V axis.
		b.x0 -= stroke
		b.x1 -= stroke
	end
	parts[p] = b
	local fixed = p:IsDescendantOf(shell)
	assert(p.Anchored and p.Locked == fixed and (p:GetAttribute(Kit.STRUCTURAL) == true) == fixed, p.Name .. " lock")
	assert(b.x1 > b.x0 and b.y1 > b.y0 and b.z1 > b.z0, p.Name .. " degenerate")
	assert(b.x0 >= C.originX - C.halfV / scale - tol and b.x1 <= C.originX + C.halfV / scale + tol, p.Name .. " V")
	assert(b.y0 >= aisle[2] - tol and b.y1 <= aisle[4] + tol, p.Name .. " U")
	assert(
		b.z0 >= -layout.Arrival / scale - tol and b.z1 <= (layout.RoofTop - layout.Arrival) / scale + tol,
		p.Name .. " height"
	)
	assert(not crosses(b, aisle, 0, (C.portalTop - layout.Arrival) / scale), p.Name .. " blocks axial passage")
	if p.CanCollide and near(b.z1, 0) and b.x0 <= aisle[1] + tol and b.x1 >= aisle[3] - tol then
		table.insert(spans, b)
	end
	if p.Name == lifts.DoorName then
		assert(p.CanCollide and not fixed, "landing leaf solidity")
		leaves += 1
	elseif p.Name == lifts.Seam.name then
		assert(not p.CanCollide and not fixed, "decorative seam")
		seams += 1
	elseif p.Name == core.stile then
		local gasket = Motion.gap / scale
		assert(near(b.x1, aisle[1] - gasket) or near(b.x0, aisle[3] + gasket), "portal edge offset")
		panels += 1
	end
end

table.sort(spans, function(a, b)
	return a.y0 < b.y0
end)
local last = aisle[2]
for _, b in spans do
	assert(near(b.y0, last), "threshold gap or overlap")
	last = b.y1
end
assert(near(last, aisle[4]) and panels == 4, "two paired openings through to balcony")
assert(seams == #doors and leaves == 2 * #doors, "house landing pair count")

for i, door in doors do
	local shaft = House.shaft(plan, door, lifts)
	local left, right, seam = 0, 0, 0
	local center = assert(door.x, "landing door plane")
	local wall = plan.LOBBY_WALL / 2
	local gap = { center - wall, door.a0, center + wall, door.a1 }
	for p, b in parts do
		assert(
			not crosses(b, shaft.outer, -lifts.CarFloorT, lifts.CarH + lifts.CarCeilingT),
			p.Name .. " inside cab " .. i
		)
		if not crosses(b, gap, 0, plan.LIFT_DOOR_H) then
			continue
		end
		assert(near(b.z0, 0) and near(b.z1, plan.LIFT_DOOR_H), "landing head " .. i)
		assert(near((b.x0 + b.x1) / 2, center), "wrong wall plane " .. i)
		if p.Name == lifts.Seam.name then
			assert(near(b.y0, door.mid - lifts.Seam.w) and near(b.y1, door.mid), "seam drift " .. i)
			seam += 1
		else
			assert(p.Name == lifts.DoorName, p.Name .. " in opening " .. i)
			if near(b.y0, door.a0) and near(b.y1, door.mid - lifts.Seam.w) then
				left += 1
			elseif near(b.y0, door.mid) and near(b.y1, door.a1) then
				right += 1
			end
		end
	end
	assert(left == 1 and right == 1 and seam == 1, "leaf pair or seam " .. i)
end
print("PASS residence core", count, "parts", #doors, "house openings, clear wells and axial passage")
print("PASS automatic portals", #moving:GetDescendants(), "descendants", panels, "thick leaves")
