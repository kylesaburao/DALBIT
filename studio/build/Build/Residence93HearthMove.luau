--!strict
-- Edit-only relocation of the installed bedroom fire and its applied
-- panelling. Retain the SeatKeys targets and every earlier journal member.
local Frame = require("../BuildingFrame")
local N = require("./ResidenceNative")
local C = require("./Residence93CraftKit")
local Craft = require("./Residence93Craft")
local Names = require("./Residence93Names")
local Primary = require("./Residence93SuitesPrimary")
local Bedroom = require("./Residence93BedroomSwap")
local Keys = require("./Residence93SeatKeys")
local OLED = require("./Residence93Reel").name
local Journal = require("./Residence93PoseJournal")
local Survey = require("./Residence93FitoutSurvey")
local K, NAME = N.Kit, Primary.name
local OWNER = "LoungeHearth"
-- Fixed survey datum of the installed, sofa-facing fire on the parquet.
local SOURCE = table.freeze({ u = 47.135, v = 33.82 })

local function links(root: Instance, members: { [Instance]: boolean })
	local saved: { [ObjectValue]: { target: Instance, parent: Instance } } = {}
	for _, host in { root, game:GetService("ServerStorage") } do
		for _, ref in host:GetDescendants() do
			if ref:IsA("ObjectValue") and ref.Value and members[ref.Value] then
				saved[ref] = { target = ref.Value, parent = assert(ref.Parent, "Hearth: detached reference") }
			end
		end
	end
	return function()
		for ref, record in saved do
			assert(ref.Parent == record.parent and ref.Value == record.target, "Hearth: changed link " .. ref.Name)
		end
	end
end

local function prepare(root: Instance, before: string)
	Survey.edit(root)
	local room = Bedroom.chamber(root)
	local fire = C.one(room, NAME.hearth)
	local back, stone, ember = C.part(fire, NAME.back), C.part(fire, NAME.base), C.part(fire, NAME.ember)
	local craft = C.one(C.one(C.one(root, Craft.root), "Suites"), Names.Room.Primary)
	local keys = C.one(root, Keys.root)
	local remotes = C.one(keys, Names.Room.Primary)
	local display = C.one(room, OLED.unit)
	local panel = C.part(display, OLED.panel)
	local frame = Frame.cframe(K.Building, K.Y0)
	local sofa, at = Primary.sofa, Primary.hearthAt
	local yaw = math.deg(math.atan2(SOURCE.u - sofa.u, sofa.v - SOURCE.v))
	local from = frame * N.cf(SOURCE.u, SOURCE.v, 0, yaw)
	local to = frame * N.cf(at.u, at.v, 0)
	local members: { [Instance]: boolean } = { [fire] = true, [keys] = true, [display] = true, [panel] = true }
	local changes: { Journal.Change } = {}
	local function move(p: BasePart)
		members[p] = true
		table.insert(changes, { part = p, cf = to * from:ToObjectSpace(p.CFrame) })
	end
	assert(fire:IsA("Model") and #fire:GetChildren() == 27, "Hearth: unexpected inventory")
	for _, p in fire:GetChildren() do
		assert(p:IsA("BasePart"), "Hearth: unexpected member")
		move(p)
	end
	for _, p in Bedroom.panels(back, craft) do
		move(p)
	end
	local check = links(root, members)
	local function validate(installed: boolean)
		check()
		local axis = (if installed then to else from):ToObjectSpace(stone.CFrame)
		local tol = K.Detail.JOINT_TOL
		assert(
			math.abs(axis.Position.X) < tol and math.abs(axis.Position.Z) < tol and axis.LookVector.Z < -1 + tol,
			"Hearth: site"
		)
		assert(fire.Parent == room and C.part(fire, NAME.ember) == ember, "Hearth: altered owner")
		for _, p in Bedroom.panels(back, craft) do
			assert(members[p], "Hearth: altered panelling")
		end
		Bedroom.linked(C.part(fire, NAME.key), ember, Names.Device.Fire)
		local count = 0
		for _, unit in remotes:GetChildren() do
			Bedroom.linked(C.part(unit, NAME.key), ember, Names.Device.Fire)
			count += 1
		end
		assert(count == 2, "Hearth: missing table stations")
		assert(display.Parent == room and panel:HasTag(Names.Tag.Fabric), "Hearth: missing ceiling display")
	end
	return Journal.prepare(root, before, OWNER, changes, validate)
end

local function restore(root: Instance, backup: Folder): string
	return Journal.restore(root, backup, OWNER)
end

return table.freeze({ prepare = prepare, restore = restore })
