--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_vacuum_docks.luau kit \
--     studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau \
--     studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau \
--     studio/build/Build/ResidenceFurniture.luau studio/build/Build/Residence93VacuumDocks.luau \
--     studio/services/ReplicatedStorage/DalbitShared/ResidenceVacuumModel.luau

-- Measure the contacts and rails against the underside of an actual cleaner
-- and keep every charging shoe outside the full-width circulation strip.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furnitureSrc, dockSrc, shellSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Drive = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuum")
local Plan = require("../Build/Residence93Plan")
local modules: { [string]: unknown } = {
	Kit = Kit,
	ResidenceNative = N,
	Residence93Form = require("./residence_form_fixture").load(formSrc, N),
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidenceVacuum = Drive,
	["../KitForward"] = {
		shared = function(name: string)
			return name
		end,
	},
}
modules.ResidenceFurniture = Mock.load(furnitureSrc, "ResidenceFurniture", modules)
local pads = Mock.load(dockSrc, "VacuumDocks", modules) :: typeof(require("../Build/Residence93VacuumDocks"))
local shells =
	Mock.load(shellSrc, "VacuumModel", modules) :: typeof(require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuumModel"))
local parent = Mock.new("Folder")
pads.build(parent)
local rack = assert(parent:FindFirstChild(Drive.Docks))
assert(#rack:GetChildren() == #Drive.Routes, "charging shoe count")
local scale = N.MetresPerStud
for _, route in Drive.Routes do
	local d = route.dock
	local slot = assert(rack:FindFirstChild(route.name))
	local body = shells.build(route).body
	local skirt, wheel = body:FindFirstChild("Skirt"), body:FindFirstChild("Tread")
	assert(skirt and skirt:IsA("BasePart") and wheel and wheel:IsA("BasePart"), "undercarriage")
	local line = N.cf(route.u, route.v, 0, math.deg(route.yaw))
	local c, s = math.cos(route.yaw), math.sin(route.yaw)
	local pose = N.cf(route.u + d.x * c - d.y * s, route.v + d.x * s + d.y * c, 0, math.deg(route.yaw + d.yaw))
	-- The full rotating disc bounds every tuft, including a stop at
	-- any brush angle. Its centre stays fixed relative to the shell.
	local bx, bz = Drive.BrushForward, Drive.BrushLeft
	assert(math.abs(math.sqrt(bx * bx + bz * bz) - Drive.BrushOffset) < 1e-10, "brush moved off sweep radius")
	local tread = (wheel.Position.X + wheel.Size.X / 2) * scale
	local tireGap = bx - Drive.Brush - tread
	local rotor = d.y + bx * math.sin(d.yaw) + bz * math.cos(d.yaw)
	local walkGap = math.min(d.y - Drive.Body, rotor - Drive.Brush) - Plan.ringWidth / 2
	local wallGap = Drive.DockBack - Drive.Body
	assert(math.min(tireGap, walkGap, wallGap) > Kit.Detail.JOINT_TOL * scale, "parked clearance")
	print(route.name, "wall / rotor to walk / tire (m)", wallGap, walkGap, tireGap)
	local contacts = 0
	for _, p in slot:GetChildren() do
		assert(p:IsA("BasePart") and p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery, p.Name)
		local rel = line:ToObjectSpace(p.CFrame)
		local depth = (math.abs(rel.RightVector.Z) * p.Size.X + math.abs(rel.LookVector.Z) * p.Size.Z) / 2
		assert((-rel.Position.Z - depth) * scale > Plan.ringWidth / 2, route.name .. " intrudes on walk")
		local pos = pose:PointToObjectSpace(p.Position)
		assert((pos.X + p.Size.X / 2) * scale < bx - Drive.Brush, "guide clips rotating brush")
		local h = pos.Y + p.Size.Y / 2
		local treadFront = wheel.Position.X - wheel.Size.X / 2
		if pos.X + p.Size.X / 2 > treadFront then
			local delta = math.abs(math.abs(pos.Z) - math.abs(wheel.Position.Z))
			assert(delta > (p.Size.Z + wheel.Size.Z) / 2, "guide blocks wheel track")
		end
		if p.Name == pads.contact then
			local x, z = math.abs(pos.X) + p.Size.X / 2, math.abs(pos.Z) + p.Size.Z / 2
			assert(x * x + z * z < (skirt.Size.Y / 2) ^ 2, "contact misses skirt")
			assert(math.abs(h - skirt.Position.Y + skirt.Size.X / 2) < Kit.Detail.JOINT_TOL, "charging gap")
			contacts += 1
		end
	end
	assert(contacts == 2, "two charging contacts")
end
print("PASS vacuum docks, contact alignment, wheel tracks and circulation", #rack:GetDescendants())
