--!strict
-- Fixed residential fit-out in upper GUST coordinates. The room assemblies
-- carry physical controls and their in-room targets through Build.onFrame.
-- The structural gallery, doors, finishes and H01 stay with the shell.
local N = require("./ResidenceNative")
local Hall = require("./Residence93EastHall")
local Kitchen = require("./Residence93EastKitchen")
local Social = require("./Residence93EastSocial")
local Garden = require("./Residence93EastGarden")
local Library = require("./Residence93EastLibrary")

local function build(parent: Instance)
	local function group(name: string, place: (Instance) -> ())
		local m, flush = N.Kit.chunk(name)
		place(m)
		flush(parent)
	end
	group("HallCorners", Hall.build)
	group("CookAndServe", Kitchen.build)
	group("EastRooms", Social.build)
	group("Conservatory", Garden.build)
	group("NorthRooms", Library.build)
end
return table.freeze({ build = build })
