--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_core.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Walls.luau studio/build/Build/ResidenceCore.luau
-- Reproject the built leaves into the house landing. Check against the
-- passenger geometry, including the clear cab envelope below the sill.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, wallsSrc, coreSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local House = require("../../lifts/LiftGeometry")
local Frame = require("../BuildingFrame")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local walls = Mock.load(wallsSrc, "Walls", { Kit = Kit, BuildNames = require("../BuildNames") })
local core = Mock.load(coreSrc, "ResidenceCore", { ResidenceNative = N, Walls = walls })
local root = Mock.new("Folder")
core.build(root)

local plan, lifts, layout = Kit.Plan, Kit.Lifts, N.Plan
local C, scale = layout.Core, N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL
local doors = House.doors(plan)
local lobby = assert(root:FindFirstChild("LiftLobby"))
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
local spans: { Box } = {}
local parts: { [BasePart]: Box } = {}
local count, leaves, seams, panels = 0, 0, 0, 0
for _, p in lobby:GetDescendants() do
	if not p:IsA("BasePart") then
		continue
	end
	count += 1
	local b = bounds(p)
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
	elseif p.Name == "PortalStile" then
		assert(near(b.x1, aisle[1]) or near(b.x0, aisle[3]), "portal edge offset")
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
