--!strict
-- Shared apartment fit-out in construction coordinates. Each owner gets
-- one empty folder, including both halves of the automatic partition kit.
local N = require("./ResidenceNative")
local Survey = require("./Residence93FitoutSurvey")
local Architecture = require("./Residence93Architecture")
local Doors = require("./Residence93Doors")
local Structure = require("./Residence93Structure")
local Finishes = require("./Residence93Finishes")
local Suites = require("./Residence93Suites")
local South = require("./Residence93South")
local Wellness = require("./Residence93Wellness")
local East = require("./Residence93East")
local K = N.Kit
local NAME = Survey.names
local function build(parent: Instance): Folder
	assert(not parent:FindFirstChild(NAME.group), "Residence93: already fitted")
	local interior = K.folder(parent, NAME.group)
	local function group(name: string, place: (Instance) -> ())
		local owner = K.folder(interior, name)
		place(owner)
		assert(Survey.inventory(owner) > 0, "Residence93: missing " .. name)
	end
	group("Architecture", Architecture.build)
	group(NAME.doors, Doors.build)
	group("Structure", Structure.build)
	group("Finishes", Finishes.build)
	group("Suites", Suites.build)
	group("South", South.build)
	group("Wellness", Wellness.build)
	group("East", East.build)
	return interior
end
return table.freeze({ build = build })
