--!strict
-- The GUST system in Building. Each package builds into its own folder in
-- construction space. The Building's final OnFrame pass moves them together.
local Kit = require("../Kit")
local Frame = require("./DataCentreFrame")
local Decks = require("./DataCentreDecks")
local Rooms = require("./DataCentreRooms")
local Racks = require("./DataCentreRacks")
local Network = require("./DataCentreNetwork")
local Lifts = require("./DataCentreLifts")
local Light = require("./DataCentreLight")
local Partitions = require("./DataCentrePartitions")

local function build(parent: Instance)
	Frame.build(Kit.folder(parent, "Frame"))
	Decks.build(Kit.folder(parent, "Decks"))
	local rooms = Kit.folder(parent, "Rooms")
	local lifts = Kit.folder(parent, Kit.DataCentre.Lifts)
	Rooms.build(rooms)
	Lifts.build(lifts)
	Racks.build(Kit.folder(parent, "Racks"))
	Network.build(Kit.folder(parent, "Network"))
	Light.build(Kit.folder(parent, "Lights"), rooms, lifts)
	Partitions.build(Kit.folder(parent, "Partitions"))
end

return table.freeze({ systems = table.freeze({ [Kit.DataCentre.Root] = build }) })
