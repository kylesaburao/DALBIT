--!strict
-- Run from the root:
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Surfaces.luau studio/build/Build/Walls.luau studio/build/Build/ResidenceFrame.luau studio/build/Build/ResidenceCore.luau studio/build/Build/ResidenceSteps.luau studio/build/Build/Residence.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, surfaces, walls, frame, core, steps, residence = ...
local Mock = require("../../context/tests/seoul_mock")
local BuildingFrame = require("../BuildingFrame")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Residence = Mock.load(residence, "Residence", {
	["../Kit"] = Kit,
	ResidenceFrame = Mock.load(frame, "ResidenceFrame", {
		ResidenceNative = N,
		Surfaces = Mock.load(surfaces, "Surfaces", { Kit = Kit }),
	}),
	ResidenceCore = Mock.load(core, "ResidenceCore", {
		ResidenceNative = N,
		Walls = Mock.load(walls, "Walls", { Kit = Kit, BuildNames = require("../BuildNames") }),
	}),
	ResidenceSteps = Mock.load(steps, "ResidenceSteps", { ResidenceNative = N }),
})
local stage = Mock.new("Folder")
local root: Folder = Residence.build(stage)
assert(root.Name == "Residence" and root:IsA("Folder") and root.Parent == stage, "isolated residence")
assert(#stage:GetChildren() == 1 and #root:GetChildren() == 3, "unexpected build output")
for _, name in { "Frame", "Core", "Steps" } do
	local group = root:FindFirstChild(name)
	assert(group ~= nil and group:IsA("Folder") and #group:GetChildren() > 0, name .. " missing")
end

-- Sweep the grid-aligned walk surfaces and obstructions through both portals
-- and flights. Cut at each box edge so a gap cannot hide between samples.
-- The mock omits fromMatrix rotations on mitres and sloped stringers.
local plan, scale = N.Plan, N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * scale
local aisle = plan.Core.portalHalfV
assert(2 * aisle >= Kit.Plan.CLEAR_AISLE * scale, "portal narrower than house aisle")
local head = Kit.Plan.AVATAR_H * scale
local endU = plan.Stair.footU + Kit.Plan.CLEAR_PRIMARY * scale
local origin = N.cf(0, 0, 0)
type Span = { part: BasePart, bottom: number, top: number, supports: boolean }
type Edge = { u: number, span: Span, enters: boolean }
local edges: { Edge } = {}

local function project(part: BasePart)
	local p = part.Position
	local x, y, z = BuildingFrame.plateToWorld(Kit.Building, p.X, -p.Z, p.Y - Kit.Y0)
	local gu, gv = BuildingFrame.worldToPlate(Kit.GroundHall, x, y, z)
	local u = (gu - Kit.GroundHall.plateX) * scale
	local v = (gv - Kit.GroundHall.plateY) * scale
	local h = (y - plan.GroundY) * scale
	if part.CFrame.RightVector ~= origin.RightVector or part.CFrame.UpVector ~= origin.UpVector then
		return
	end
	local d = part.Size * (scale / 2)
	local du, dv, dh = d.X, d.Z, d.Y
	local a, b = math.max(-endU, u - du), math.min(endU, u + du)
	if b <= a or math.abs(v) - dv >= aisle - tol or h + dh < -tol or h - dh > plan.Arrival + head then
		return
	end
	local span = {
		part = part,
		bottom = h - dh,
		top = h + dh,
		supports = dv - math.abs(v) >= aisle - tol,
	}
	table.insert(edges, { u = a, span = span, enters = true })
	table.insert(edges, { u = b, span = span, enters = false })
end

local parts, locks = 0, 0
for _, part in root:GetDescendants() do
	if part:IsA("BasePart") then
		local structural = part:GetAttribute(Kit.STRUCTURAL) == true
		assert(part.Anchored and part.Locked == structural, part:GetFullName())
		parts += 1
		if structural then
			locks += 1
		end
		if part.CanCollide and part:IsA("Part") then
			project(part)
		end
	else
		assert(part:IsA("Folder") or part:IsA("Model"), part:GetFullName())
	end
end
assert(locks > 0, "no structure")
print("PASS residence", parts, "parts", locks, "locked")

local active: { [Span]: boolean? } = {}
local function floorAt(u: number): number
	local floor = -math.huge
	for span in active do
		if span.supports and span.top <= plan.Arrival + tol then
			floor = math.max(floor, span.top)
		end
	end
	assert(floor >= -tol, "missing floor at U " .. u)
	for span in active do
		if span.bottom < floor + head - tol and span.top > floor + tol then
			error(span.part:GetFullName() .. " obstructs aisle at U " .. u)
		end
	end
	local distance = math.abs(u)
	if distance < plan.Ring.halfU then
		assert(math.abs(floor - plan.Arrival) <= tol, "arrival joint at U " .. u)
	elseif distance > plan.Stair.footU then
		assert(math.abs(floor) <= tol, "hall joint at U " .. u)
	elseif distance > plan.Stair.landingStartU and distance < plan.Stair.landingEndU then
		assert(math.abs(floor - plan.Stair.landingH) <= tol, "landing at U " .. u)
	end
	return floor
end

table.sort(edges, function(a, b)
	return a.u < b.u
end)
local previous, height = -endU, 0
for _, edge in edges do
	if edge.u - previous > tol then
		local floor = floorAt((previous + edge.u) / 2)
		assert(math.abs(floor - height) <= Kit.Plan.STAIR_RISER * scale + tol, "riser at U " .. previous)
		height = floor
	end
	active[edge.span] = if edge.enters then true else nil
	previous = edge.u
end
assert(math.abs(previous - endU) <= tol and math.abs(height) <= tol, "east foot")
print("PASS continuous hall, stairs, balcony and arrival aisle")
