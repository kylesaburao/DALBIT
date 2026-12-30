--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_layout.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau
local Mock = require("../../context/tests/seoul_mock")
local Frame = require("../BuildingFrame")
local Lifts = require("../../lifts/LiftGeometry")
local Survey = require("../Build/DataCentreLayout")
local Layout = require("../Build/ResidenceLayout")
local Kit, N = require("./residence_fixture").load(...)
local plan, scale = Kit.Plan, Kit.DataCentre.MetresPerStud
local layout = N.Plan
local core, ring, stair = layout.Core, layout.Ring, layout.Stair

local function near(a: number, b: number, label: string)
	-- Compare in metres to the drawing's precision.
	assert(math.round(a * 10000) == math.round(b * 10000), label .. " " .. a .. " vs " .. b)
end

local function area(points: { { number } }): number
	local total = 0
	local a = points[#points]
	for _, b in points do
		total += a[1] * b[2] - a[2] * b[1]
		a = b
	end
	return total / 2
end

-- Independent approved dimensions and surveyed areas from R031 plan_geometry.json
-- and brief 92 item 8.
near(area(layout.Plate), 10368, "working area")
near(area(layout.Hall), 1600, "hall area")
near(2 * core.halfU, 15.5, "core length")
near(2 * core.halfV, 13.5, "core depth")
near(ring.halfU - core.halfU, 2, "end walk")
near(ring.halfV - core.halfV, 2, "side walk")
near(stair.footU - ring.halfU, 7.8, "stair projection")
assert(stair.landingStartU > ring.halfU and stair.landingEndU < stair.footU, "stair landing")
assert(stair.clearHalfV * 2 >= plan.CLEAR_PRIMARY * scale and stair.clearHalfV < stair.halfV, "primary stair")
local joint = layout.WestInfill
assert(joint.u1 < -ring.halfU and joint.v1 < -stair.halfV, "west floor joint crosses the balcony or stairs")
local pool = layout.Pool
near((pool.u1 - pool.u0) * (pool.v1 - pool.v0) * layout.PoolDepth, 87.5, "pool volume")
assert(#layout.Piers == #Survey.grid.U * #Survey.grid.V, "pier count")
for _, pier in layout.Piers do
	local dx = math.max(pool.u0 - pier.u, 0, pier.u - pool.u1)
	local dy = math.max(pool.v0 - pier.v, 0, pier.v - pool.v1)
	assert(dx * dx + dy * dy > pier.r * pier.r, "pool clips " .. pier.name)
end
for _, reserve in { layout.Service, layout.Escape1, layout.Escape2 } do
	assert(
		reserve.u1 <= -layout.AxisWidth / 2
			and (reserve.v1 <= -layout.AxisWidth / 2 or reserve.v0 >= layout.AxisWidth / 2),
		"reserve crosses principal axis"
	)
end

-- Compare every shaft with the actual house car, including its running gaps.
local doors = Lifts.doors(plan)
assert(#doors == #core.bankU * #core.bankV, "bank size")
for index, door in doors do
	local u = core.bankU[(index - 1) % #core.bankU + 1]
	local v = core.bankV[if door.inward > 0 then 2 else 1]
	local shaft = Lifts.shaft(plan, door, Kit.Lifts)
	near((door.mid - core.originY) * scale, u, "door centre")
	near((core.originX - door.face) * scale, door.inward * core.corridorHalfV, "door face")
	near((shaft.y0 - core.originY) * scale, u - core.liftHalfU, "shaft left")
	near((shaft.y1 - core.originY) * scale, u + core.liftHalfU, "shaft right")
	near(
		math.abs(shaft.front - core.originX) * scale,
		math.abs(v) - core.liftHalfV + Kit.Lifts.CarGap * scale,
		"car front"
	)
	near(
		math.abs(shaft.back - core.originX) * scale,
		math.abs(v) + core.liftHalfV - Kit.Lifts.CarGap * scale,
		"car back"
	)
	assert(
		math.abs(v) + core.liftHalfV < core.halfV and math.abs(u) + core.liftHalfU < core.portalInnerU,
		"shaft enclosure"
	)
end

-- The upper grid must survive Build.onFrame, including the ground datum.
local function checkFrame(x: number, y: number, z: number, u: number, v: number, h: number)
	local wx, wy, wz = Frame.plateToWorld(Kit.Building, x, y, z)
	local gu, gv = Frame.worldToPlate(Kit.GroundHall, wx, wy, wz)
	near((gu - Kit.GroundHall.plateX) * scale, u, "upper U")
	near((gv - Kit.GroundHall.plateY) * scale, v, "upper V")
	near((wy - layout.GroundY) * scale, h, "residence elevation")
end
local x, y, z = N.xyz(0, 0, 0)
checkFrame(x, y, z, 0, 0, 0)
local model = N.model(Mock.new("Folder"), "Arrival")
local u, v, h = core.halfU, core.halfV, layout.Arrival
local finish = Kit.Finish.LiftFrame
local parts = {
	N.boxAt(model, "Centre", u, v, h / 2, u, v, h, 0, finish),
	N.box(model, "Box", 0, 0, 0, 2 * u, 2 * v, h, finish),
	N.cylinder(model, "Pier", u, v, 0, h, layout.Piers[1].r, finish),
	N.tube(model, "Rail", 0, 0, 0, 2 * u, 2 * v, h, stair.stringDepth, finish),
	N.segment(model, "String", 0, 0, 0, 2 * u, 2 * v, h, stair.stringDepth, finish),
}
for _, part in parts do
	local p = part.Position
	checkFrame(p.X, -p.Z, p.Y - Kit.Y0, u, v, h / 2)
end
assert(parts[1].CFrame == N.cf(u, v, h / 2), "centre frame")
local wider = table.clone(plan)
wider.CLEAR_PRIMARY = 2 * stair.halfV / scale
local other = Layout.make(wider, scale, Kit.Residence)
near(other.Stair.clearHalfV, stair.halfV, "independent house clearance")
assert(stair.clearHalfV < other.Stair.clearHalfV, "layout isolation")
print("PASS residence survey, reserves, house lift alignment and upper frame")
