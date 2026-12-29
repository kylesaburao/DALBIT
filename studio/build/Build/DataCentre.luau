--!strict
-- The GUST system in Building. Each package builds into its own folder in
-- construction space. The Building's final OnFrame pass moves them together.
local Kit = require("../Kit")
local Frame = require("./DataCentreFrame")
local Decks = require("./DataCentreDecks")
local Rooms = require("./DataCentreRooms")
local Racks = require("./DataCentreRacks")
local Lifts = require("./DataCentreLifts")

local function build(parent: Instance)
	Frame.build(Kit.folder(parent, "Frame"))
	Decks.build(Kit.folder(parent, "Decks"))
	Rooms.build(Kit.folder(parent, "Rooms"))
	Lifts.build(Kit.folder(parent, Kit.DataCentre.Lifts))
	Racks.build(Kit.folder(parent, "Racks"))
end

return table.freeze({ systems = table.freeze({ [Kit.DataCentre.Root] = build }) })
