--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_bath.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93SuitesFit.luau studio/build/Build/Residence93Bath.luau studio/services/ReplicatedStorage/DalbitShared/Residence93Effects.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furnitureSrc, plumbingSrc, bindingSrc, fitSrc, bathSrc, effectsSrc =
	...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local Names = require("../Build/Residence93Names")
local deps = {
	ResidenceNative = N,
	Residence93Form = Form,
	Residence93Names = Names,
	ResidenceRooms = require("../Build/ResidenceRooms"),
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidencePrivatePlan = require("../Build/ResidencePrivatePlan"),
}
deps.ResidenceFurniture = Mock.load(furnitureSrc, "ResidenceFurniture", deps)
deps.ResidencePlumbing = Mock.load(plumbingSrc, "ResidencePlumbing", deps)
deps.Residence93 = Mock.load(bindingSrc, "Residence93", deps)
deps.Residence93SuitesFit = Mock.load(fitSrc, "Residence93SuitesFit", deps)
local Bath = Mock.load(bathSrc, "Residence93Bath", deps)
local root = Mock.new("Folder")
local T, A = Names.Tag, Names.Attr
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
local Effects = Mock.load(effectsSrc, "Residence93Effects", {
	Kit = Kit,
	Scope = Scope,
	Residence93Names = Names,
	Residence93Rules = require("../../services/ReplicatedStorage/DalbitShared/Residence93Rules"),
})
local tol = Kit.Detail.JOINT_TOL
local function fitting(parent: Instance, name: string): BasePart
	local p = assert(parent:FindFirstChild(name), name)
	assert(p:IsA("BasePart"), name)
	return p
end

-- Project the entire visible emitter, including both edges of a drop.
-- Each fitted stream must meet an actual port, even on a turned pair.
local function checkWater(plate: BasePart, trayY: number)
	local inserts: { BasePart } = {}
	for _, p in assert(plate.Parent, "shower mount"):GetChildren() do
		if p:IsA("BasePart") and p.Name == deps.ResidencePlumbing.fitted.insert then
			table.insert(inserts, p)
		end
	end
	local bottom = plate.Position.Y - plate.Size.X / 2
	local radius = math.min(plate.Size.Y, plate.Size.Z) / 2
	local visible, beams = 0, 0
	for _, p in plate:GetDescendants() do
		if p:IsA("Beam") then
			local start = plate.CFrame * assert(p.Attachment0, "beam source").CFrame
			local finish = plate.CFrame * assert(p.Attachment1, "beam endpoint").CFrame
			assert(
				p.Enabled and start.Position.Y <= bottom + tol and math.abs(finish.Position.Y - trayY) < tol,
				"stream endpoints"
			)
			beams += 1
		elseif p:IsA("ParticleEmitter") then
			local source = assert(p.Parent, "drop source")
			assert(
				source:IsA("Attachment") and p.Enabled and tostring(p.EmissionDirection) == "Enum.NormalId.Left",
				"downward spray"
			)
			local center = plate.CFrame * source.CFrame
			local half = p.Size.Keypoints[1].Value / 2
			local top = center.Position.Y + half
			local endY = center.Position.Y - p.Speed.Max * p.Lifetime.Max - half
			local delta = center.Position - plate.Position
			assert(center.RightVector.Y > 1 - tol and top <= bottom + tol, "no spray above plate")
			assert(math.abs(endY - trayY) < tol, "no drop through tray")
			assert(math.sqrt(delta.X ^ 2 + delta.Z ^ 2) + half < radius, "inside round plate")
			if #inserts > 0 then
				local match = false
				for _, port in inserts do
					local d = center.Position - port.Position
					if math.sqrt(d.X ^ 2 + d.Z ^ 2) + half <= port.Size.Y / 2 then
						assert(math.abs(top - port.Position.Y + port.Size.X / 2) < tol, "start at nozzle")
						match = true
					end
				end
				assert(match, "visible jet aligned to insert")
			end
			visible += 1
		end
	end
	assert(visible > 0 and beams == visible and (#inserts == 0 or visible == #inserts), "all shower ports")
end

local function runWater(plate: BasePart, trayY: number)
	local saved = #plate:GetDescendants()
	local fixture: any = plate
	local callback = function()
		error("missing power binding")
	end
	fixture.GetAttributeChangedSignal = function(_, attr)
		assert(attr == A.Active, "watch power")
		return {
			Connect = function(_, fn)
				callback = fn
				return { Disconnect = function() end }
			end,
		}
	end
	local scope = Scope.new()
	Effects.device(plate, scope, function(_, part: BasePart, near: (boolean) -> ())
		assert(part == plate, "watch plate")
		near(true)
	end)
	for _, active in { true, false, true, false } do
		plate:SetAttribute(A.Active, active)
		callback()
		if active then
			checkWater(plate, trayY)
		else
			assert(#plate:GetDescendants() == saved, "dry when off")
		end
	end
	scope:clean()
end
local function tagged(model: Model, tag: string, kind: string?): { Instance }
	local list = {}
	for _, p in model:GetDescendants() do
		if p:HasTag(tag) and (kind == nil or p:GetAttribute(A.Kind) == kind) then
			table.insert(list, p)
		end
	end
	return list
end
for i, yaw in { 0, 90, 180, -90 } do
	local count = 1 + i % 2
	local room = Names.Room.PrimaryBath
	local wc = Bath.wc(root, room, 0, 0, yaw)
	assert(
		fitting(wc, "HeatedRing"):IsA("UnionOperation") and fitting(wc, "HeatedSeat").Transparency == 1,
		"open seat ring"
	)
	assert(
		#tagged(wc, T.Seat, Names.Pose.WC) == 1 and #tagged(wc, T.Device) == 0 and #tagged(wc, T.Button) == 0,
		"WC seating only"
	)
	local vanity = Bath.vanity(root, room, 0, 0, yaw, count * 1.7)
	assert(
		fitting(assert(vanity:FindFirstChild("WashBasin"), "basin"), "RolledRim"):IsA("UnionOperation"),
		"open basin rim"
	)
	assert(#tagged(vanity, T.Mirror) == count and #tagged(vanity, T.Light) == count, "lit dressing mirrors")
	assert(#tagged(vanity, T.Button, Names.Slide.Drawer) == count, "operable linen drawers")
	local tub = Bath.bath(root, room, 0, 0, yaw, 2.8, 1.8, count)
	assert(#tagged(tub, T.Water) == 1 and #tagged(tub, T.Seat, Names.Pose.Soak) == count, "immersed seats")
	assert(#tagged(tub, T.Device, Names.Device.Jet) == (if count == 2 then 4 else 0), "primary jacuzzi outlets")
	local shower = Bath.shower(root, room, 0, 0, yaw, 3.2, 2.3, count)
	local heads = tagged(shower, T.Device, Names.Device.Shower)
	assert(#heads == count, "rain controls")
	local tray = fitting(shower, "Tray")
	for _, plate in heads do
		assert(plate:IsA("BasePart") and #plate:GetChildren() > 0, "spray ports")
		runWater(plate, tray.Position.Y + tray.Size.Y / 2)
	end
	local buttons = tagged(shower, T.Button, Names.Slide.ShowerDoor)
	local button = buttons[1]
	assert(#buttons == 1 and button:IsA("BasePart"), "one pull per leaf")
	local ref = assert(button:FindFirstChild(Names.Ref.Target))
	assert(ref:IsA("ObjectValue") and ref.Value ~= nil and ref.Value:IsDescendantOf(shower), "door stays in enclosure")
	local leaf = assert(ref.Value:FindFirstChild("Leaf"))
	local fixed = assert(shower:FindFirstChild("Fixed"))
	assert(leaf:IsA("BasePart") and fixed:IsA("BasePart"), "both shower panes")
	local travel = button.CFrame:VectorToWorldSpace(button:GetAttribute(A.Travel) :: Vector3)
	local offset = leaf.CFrame:VectorToObjectSpace(fixed.Position - leaf.Position - travel)
	assert(
		math.abs(offset.X) < Kit.Detail.JOINT_TOL and math.abs(offset.Z) > leaf.Size.Z,
		"leaf stacks clear of fixed pane"
	)
end
local plain = fitting(deps.ResidencePlumbing.shower(root, 0, 0, 0), "SprayPlate")
-- A saved plate is already in the world frame. The mock constructors
-- above still use the building's local ground elevation.
local lift = Mock.load("return CFrame.new", "Lift", {})
plain.CFrame = lift(0, Kit.Residence.GroundY - N.cf(0, 0, 0).Position.Y, 0) * plain.CFrame
plain:SetAttribute(A.Kind, Names.Device.Shower)
runWater(plain, Kit.Residence.GroundY + Names.ShowerTray / N.MetresPerStud)
print("PASS residence93 bath: WC seats, mirrors, rain from insert to tray, power cycling, sliding leaves and immersion")
