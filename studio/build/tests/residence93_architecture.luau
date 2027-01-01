--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_architecture.luau kit \
--     studio/build/Build/Facade.luau studio/build/Build/Common.luau \
--     studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau \
--     studio/build/Build/ResidenceFurniture.luau studio/build/Build/Residence93.luau \
--     studio/build/Build/Residence93Architecture.luau studio/build/Build/Residence93Doors.luau
-- Project each leaf part onto its sensor. The swept box must fit between
-- the actual cheeks, under the lintel, and disappear beyond the opening.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, furniture, binding, architecture, doors = ...
local Mock = require("../../context/tests/seoul_mock")
local K, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Plan = require("../Build/Residence93Plan")
local Door = require("../ResidenceDoor")
local Names = require("../Build/Residence93Names")
local Motion = require("../Build/ResidenceDoorsPlan")
local Floors = require("../Build/ResidenceFloorsPlan")
local modules: { [string]: unknown } = {
	ResidenceNative = N,
	Residence93Plan = Plan,
	Residence93Names = Names,
	ResidenceDoorsPlan = Motion,
	ResidenceFloorsPlan = Floors,
	["../ResidenceDoor"] = Door,
}
modules.ResidenceFurniture = Mock.load(furniture, "ResidenceFurniture", modules)
modules.Residence93 = Mock.load(binding, "Residence93", modules)
local walls = Mock.new("Folder")
local moving = Mock.new("Folder")
Mock.load(architecture, "Residence93Architecture", modules).build(walls)
Mock.load(doors, "Residence93Doors", modules).build(moving)
local scale, tol = N.MetresPerStud, K.Detail.JOINT_TOL
local leafCount, portalCount, partCount, attenuated = 0, 0, 0, 0
local function checkLeaf(sensor: BasePart, leaf: Model, parts: { Instance }, expected: Motion.Leaf)
	local pivot = assert(leaf.PrimaryPart, leaf.Name)
	local closed = leaf:GetAttribute(Door.Closed)
	local travel = leaf:GetAttribute(Door.Travel)
	assert(closed == sensor.CFrame:ToObjectSpace(pivot.CFrame), leaf.Name .. " closed pivot")
	assert(type(travel) == "number" and math.abs(travel * scale - expected.travel) < tol, leaf.Name .. " travel")
	for _, p in leaf:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		assert(not p.CanCollide and not p.Locked and p.Anchored, p:GetFullName())
		local pos = sensor.CFrame:PointToObjectSpace(p.Position)
		local size = p.Size / 2
		assert(math.abs(pos.X + travel) - size.X >= sensor.Size.X / 2 - tol, p:GetFullName() .. " open clearance")
		for _, panel in parts do
			if not panel:IsA("BasePart") then
				continue
			end
			local q = sensor.CFrame:PointToObjectSpace(panel.Position)
			local limit = (panel.Size + p.Size) / 2
			local dx = math.abs(pos.X + travel / 2 - q.X) - math.abs(travel / 2)
			assert(
				dx >= limit.X - tol or math.abs(pos.Z - q.Z) >= limit.Z - tol or math.abs(pos.Y - q.Y) >= limit.Y - tol,
				p:GetFullName() .. " sweeps " .. panel:GetFullName()
			)
		end
		partCount += 1
	end
end
local function check(w: Plan.Wall, d: Plan.Door, parts: { Instance })
	local portal = moving:FindFirstChild(d.name)
	if d.leaves == 0 then
		assert(portal == nil, d.name .. " permanent opening")
		return
	end
	assert(portal and portal:IsA("Model") and portal:HasTag(Door.Tag), d.name)
	local sensor: BasePart = assert(portal.PrimaryPart, d.name)
	assert(tostring(portal.ModelStreamingMode) == "Enum.ModelStreamingMode.Atomic", d.name)
	assert(not sensor.CanCollide and not sensor.CanQuery and sensor.Anchored, d.name .. " sensor")
	local u, v = if w.alongV then w.at else d.centre, if w.alongV then d.centre else w.at
	local frame = N.cf(u, v, w.base + d.head / 2, if w.alongV then 90 else 0)
	assert(
		(sensor.Position - frame.Position).Magnitude <= tol
			and (sensor.CFrame.RightVector - frame.RightVector).Magnitude <= tol,
		d.name .. " placement"
	)
	assert(
		math.abs(sensor.Size.X * scale - d.width) < tol and math.abs(sensor.Size.Y * scale - d.head) < tol,
		d.name .. " aperture"
	)
	assert(math.abs(sensor.Size.Z - Door.Depth) < tol, d.name .. " approach")
	if d.sound ~= nil then
		assert(sensor:HasTag(Names.Tag.Door) and sensor:GetAttribute(Names.Attr.Room) ~= nil, d.name .. " audio")
		attenuated += 1
	end
	local lo, hi = Plan.recess(d)
	local panels = Motion.leaves(d.width, d.centre - d.width / 2 - lo, hi - d.centre - d.width / 2)
	local count = 0
	for _, child in portal:GetChildren() do
		if child:IsA("Model") then
			count += 1
			checkLeaf(sensor, child, parts, panels[count])
		end
	end
	assert(count == d.leaves, d.name .. " missing leaf")
	leafCount += count
	portalCount += 1
end
local total = 0
for _, w in Plan.walls do
	local panel: Model = assert(walls:FindFirstChild(w.name), w.name)
	local parts = panel:GetChildren()
	for _, p in parts do
		assert(p:IsA("BasePart") and p.Locked and p:GetAttribute(K.STRUCTURAL) == true and p.Anchored, p:GetFullName())
	end
	total += #parts
	for _, d in w.doors do
		check(w, d, parts)
	end
end
assert(#moving:GetChildren() == portalCount and #walls:GetChildren() == #Plan.walls, "extra assembly")
assert(attenuated == 4, "music room attenuation")
print(
	"PASS residence93 architecture",
	total,
	"fixed parts",
	portalCount,
	"portals",
	leafCount,
	"leaves",
	partCount,
	"moving parts"
)
