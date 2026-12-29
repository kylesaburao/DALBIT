--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_lift_detail.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/Walls.luau studio/build/Build/DataCentreLifts.luau
-- Check the stationary lift trim against the reservations in LiftBuild.doorFittings.
-- Inspect the shuttle in its unturned bank coordinates, before the final pivot.
local kitSrc, nativeSrc, wallsSrc, liftsSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit = Mock.kit(kitSrc)
local L = Kit.Lifts
local bank = L.Shuttle
local d = bank.doors
local native = Mock.load(nativeSrc, "Native", {
	["../Kit"] = Kit,
	["../BuildingFrame"] = require("../BuildingFrame"),
	Common = {},
	DataCentreLayout = require("../Build/DataCentreLayout"),
})
local walls = Mock.load(wallsSrc, "Walls", { Kit = Kit, BuildNames = require("../BuildNames") })
local root = Mock.new("Folder")
local chunk = Kit.chunk
-- The lightweight mock has no model pivots or unary Vector3 operator.
local vectors = assert(getmetatable(Kit.world(0, 0, 0)))
vectors.__unm = function(v: Vector3)
	return v * -1
end
Kit.chunk = function(name: string)
	local model, flush = chunk(name)
	model.GetPivot = function()
		return Kit.yaw(0)
	end
	model.PivotTo = function() end
	return model, flush
end
local signs: { [string]: string } = {}
local function sign(
	parent: Instance,
	name: string,
	_axis: string,
	_at: number,
	_c: number,
	_out: number,
	_z: number,
	_w: number,
	text: string
)
	signs[parent.Name .. name] = text
end

local fixtures = { Cove = "Cove" }
local builder = Mock.load(liftsSrc, "Lifts", {
	DataCentreNative = native,
	DataCentreLight = { Fixture = fixtures },
	Walls = walls,
	Core = { floor = function() end },
	Circulation = { lobby = function() end, sign = sign },
})
builder.build(root)
local tol = Kit.Detail.JOINT_TOL
local doors = 0
for key, floor in bank.floors do
	local portal = root:FindFirstChild(key)
	local mid = d.a0 + d.size / 2
	local signText = signs[key .. "ShuttleAccess"]
	assert(string.find(signText, floor.en) and string.find(signText, floor.ko), "bilingual local landing")
	local jambs, header = 0, 0
	for _, p in portal:GetChildren() do
		local center = -p.Position.Z
		if p.Name == L.DoorName or p.Name == L.Seam.name then
			assert(not p.Locked and not p:GetAttribute(Kit.STRUCTURAL), "working leaves remain editable")
			assert(p.CanCollide == (p.Name == L.DoorName), "seam remains decorative")
			if p.Name == L.DoorName then
				doors += 1
			end
		elseif p.Name == "ShuttleCasing" then
			assert(not p.CanCollide, "trim outside collision")
			-- Kit.trimRun's long dimension is always local Z. The mock
			-- preserves member centres but omits lookAt's rotation.
			if math.abs(center - mid) > tol then
				local inner = math.abs(center - mid) - p.Size.X / 2
				assert(inner + tol >= d.door / 2 + L.HeldStrip.w, "jamb covers held strip")
				assert(math.abs(d.panel - center) > (L.CallPanel.w + p.Size.X) / 2, "jamb covers call panel")
				jambs += 1
			else
				assert(p.Position.Y - p.Size.X / 2 > floor.z + L.Display.z0 + L.Display.h, "display behind frame")
				header += 1
			end
		elseif p.Name == "HeadPanel" or p.Name == "HeadRib" then
			assert(p.Position.Y - p.Size.Y / 2 > floor.z + L.Display.z0 + L.Display.h, "display hidden")
		end
	end
	assert(jambs == 2 and header == 1, "complete trim")
end
local coves = 0
local front = root:FindFirstChild("LiftFront")
for _, p in front:GetChildren() do
	if p.Name == fixtures.Cove then
		assert(not p.CanCollide and not p.Locked, "editable cove")
		coves += 1
	elseif p.Name == "DoorReturn" or p.Name == "Inlay" then
		local a, b = p.Position.X - p.Size.X / 2, p.Position.X + p.Size.X / 2
		assert(b <= Kit.Plan.CORE_DOOR[1] + tol or a >= Kit.Plan.CORE_DOOR[2] - tol, "house return in opening")
	end
end
assert(coves == 2 and string.find(signs.LiftFrontWalkAccess, L.Narae), "both fasciae and house direction")
assert(doors == 4, "paired leaves at each shuttle landing")
print("PASS", doors, "editable shuttle leaves, clear controls and", coves, "house coves")
