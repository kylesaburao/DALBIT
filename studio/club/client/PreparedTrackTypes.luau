--!strict
-- Versioned, data-only venue track contract. InputVersion changes when runtime compiler inputs change.
local ShowTypes = require("./Show/ShowTypes")
local PreparedShow = require("./Show/PreparedShow")
local RoomShow = require("./Show/RoomShow")
local RoomTypes = require("./Show/RoomTypes")
export type RoomVariant = {
	policy: ShowTypes.ComfortPolicy,
	room: RoomShow.PreparedRoom?,
	onsetTimes: { number },
	refused: { boolean },
}
export type PreparedTrack = {
	schemaVersion: number,
	inputVersion: number,
	venueId: string,
	trackKey: string,
	duration: number,
	heads: PreparedShow.PreparedShow,
	clock: RoomTypes.BeatClock?,
	roomVariants: { RoomVariant },
	forced: { [ShowTypes.SceneId]: { RoomVariant } },
}
return table.freeze({ SchemaVersion = 1, InputVersion = 1 })
