--!strict
-- Primary bedchamber only. Replace the surveyed wall unit and its applied
-- rear panels together. The room, bed, switch plates and Craft parent stay
-- in place. Compare detached world rows and pages before install(backup).
local K = require("../Kit")
local Frame = require("../BuildingFrame")
local OnFrame = require("./OnFrame")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local Detail = require("./Residence93DetailSwap")
local Primary = require("./Residence93SuitesPrimary")
local Suites = require("./Residence93CraftSuites")
local C = require("./Residence93CraftKit")
local Craft = require("./Residence93Craft")
local N = require("./Residence93Names")
local OLED = require("./Residence93Reel").name
local NAME = Primary.name
local SUITES = "Suites"
local DISPLAY = "GalleryDisplay"

local function chamber(root: Instance): Instance
	local suite = C.one(C.one(C.one(root, Survey.names.group), SUITES), SUITES)
	return C.one(C.one(suite, N.Room.Primary), NAME.chamber)
end

local function linked(button: BasePart, output: BasePart, kind: N.Device)
	local ref = C.one(button, N.Ref.Target)
	assert(ref:IsA("ObjectValue") and ref.Value == output, "Residence93Bedroom: wrong target")
	assert(button:HasTag(N.Tag.Button) and output:HasTag(N.Tag.Device), "Residence93Bedroom: missing tag")
	for _, item in { button, output } do
		assert(
			item:GetAttribute(N.Attr.Kind) == kind and item:GetAttribute(N.Attr.Room) == N.Room.Primary,
			"Residence93Bedroom: unexpected circuit " .. item.Name
		)
	end
end

-- Desk tenons and divan caps also carry Peg. Accept only the two veneer
-- pairs inside this board's own perimeter and on its reverse.
local function panels(board: BasePart, craft: Instance): { BasePart }
	local result: { BasePart } = {}
	local expected: { [string]: number } = { Surround = 1, Veneer = 2, Peg = 4 }
	local half = board.Size / 2
	for _, item in craft:GetChildren() do
		local count = expected[item.Name]
		if count == nil or not item:IsA("BasePart") then
			continue
		end
		local pos = board.CFrame:PointToObjectSpace(item.Position)
		if math.abs(pos.X) < half.X and math.abs(pos.Y) < half.Y and pos.Z > half.Z and pos.Z < board.Size.Z then
			assert(#item:GetChildren() == 0 and #item:GetTags() == 0, "Residence93Bedroom: altered trim")
			table.insert(result, item)
			expected[item.Name] = count - 1
		end
	end
	for name, count in expected do
		assert(count == 0, "Residence93Bedroom: unexpected " .. name)
	end
	return result
end

local function originals(room: Instance, craft: Instance): { Instance }
	assert(room:FindFirstChild(OLED.unit) == nil, "Residence93Bedroom: OLED already fitted")
	local old = C.one(room, NAME.hearth)
	assert(old:IsA("Model") and #old:GetChildren() == 41, "Residence93Bedroom: unexpected hearth inventory")
	C.part(old, "MediaFrame")
	linked(C.part(old, OLED.power), C.part(old, DISPLAY), N.Device.TV)
	linked(C.part(old, NAME.key), C.part(old, NAME.ember), N.Device.Fire)
	local result: { Instance } = { old }
	for _, item in panels(C.part(old, NAME.back), craft) do
		table.insert(result, item)
	end
	return result
end

local function plan(root: Instance): Detail.Plan
	local room = chamber(root)
	local craft = C.one(C.one(C.one(root, Craft.root), SUITES), N.Room.Primary)
	local removed = originals(room, craft)
	local fresh = Instance.new("Model")
	local fire = Primary.hearth(fresh)
	local display = Primary.oled(fresh, C.one(room, N.Bed), Frame.cframe(K.Building, K.Y0))
	local board = C.part(fire, NAME.back)
	Suites.panelling(fresh, board, board.CFrame)
	OnFrame.set(fresh, K.Building, K.Y0)
	local added: { Swap.Addition } = {}
	for _, item in fresh:GetChildren() do
		item.Parent = nil
		table.insert(added, { item = item, home = if item == fire or item == display then room else craft })
	end
	fresh:Destroy()
	local function validate()
		local current = originals(room, craft)
		for _, item in removed do
			assert(table.find(current, item) ~= nil, "Residence93Bedroom: moved original " .. item.Name)
		end
		linked(C.part(fire, NAME.key), C.part(fire, NAME.ember), N.Device.Fire)
		local panel = C.part(display, OLED.panel)
		assert(display.ModelStreamingMode == Enum.ModelStreamingMode.Atomic and panel:HasTag(N.Tag.Fabric), "OLED feed")
		local buttons = C.parts(display, OLED.power)
		assert(#buttons == 2, "Residence93Bedroom: missing TV control")
		for _, button in buttons do
			linked(button, panel, N.Device.TV)
		end
		local key = C.part(display, OLED.movie)
		local ref = C.one(key, N.Ref.Target)
		assert(
			key:HasTag(N.Tag.Button)
				and key:GetAttribute(N.Attr.Kind) == N.Movie
				and key:GetAttribute(N.Attr.Room) == N.Room.Primary
				and ref:IsA("ObjectValue")
				and ref.Value == panel,
			"Residence93Bedroom: broken cinema setting"
		)
	end
	return { target = root, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, plan)
end

local function restore(root: Instance, backup: Folder): string
	assert(Swap.replaces(backup, chamber(root)), "Residence93Bedroom: wrong journal")
	return Detail.restore(root, backup, root)
end

return table.freeze({ prepare = prepare, restore = restore, chamber = chamber, linked = linked, panels = panels })
