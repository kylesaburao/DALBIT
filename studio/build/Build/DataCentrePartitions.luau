--!strict
-- Edit-only NARAE screens, including their own doors and service cassettes.
-- Keep the stock local to one pass, before the Building's final frame move.
local N = require("./DataCentreNative")
local Layout = require("./DataCentrePartitionLayout")
local Wall = require("./DataCentrePartitionWall")
local Ends = require("./DataCentrePartitionEnds")
local Inner = require("./DataCentrePartitionInner")
local Holes = require("./DataCentrePartitionServiceLayout")
local Doors = require("./DataCentrePartitionDoors")
local Services = require("./DataCentrePartitionServices")

local function build(parent: Instance)
	local walls = N.model(parent, "Walls")
	local stock: { [string]: BasePart } = {}
	for _, run in Layout.runs do
		Wall.build(walls, run, Holes.cuts(run), stock)
	end
	for _, die in stock do
		die:Destroy()
	end
	Ends.build(parent)
	Inner.build(parent)
	local doors = N.model(parent, "Doors")
	Doors.build(doors)
	Doors.extensions(doors)
	Services.build(parent)
end

return table.freeze({ build = build })
