--!strict
-- MixNames: the names MIX (the DJ's timing game on the ECLIPSE and hall decks) shares between its rules, its server and
-- its HUD, in frozen tables. Pure Luau, no Roblox API.
--   MixNames.Tap      -- a tap's grade: On, Close, Miss
--   MixNames.Drop     -- the drop's grade: Clean, Near, Missed
--   MixNames.Rating   -- a set's rating: Good, Great, Legendary (a set under Good has none: nil)
--   MixNames.Reject   -- why a client report is refused: Shape, Duplicate, TooMany, OutOfRange
--   MixNames.Field    -- the keys of a client report: TrackStart, OffsetsMs
-- ModuleScript at ReplicatedStorage.DalbitMix.MixNames. Mirror of studio/services/ReplicatedStorage/DalbitMix/MixNames.luau.
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix.luau.

export type TapGrade = "ON" | "CLOSE" | "MISS"
export type DropGrade = "CLEAN" | "NEAR" | "MISSED"
export type Rating = "GOOD" | "GREAT" | "LEGENDARY"
export type RejectReason = "shape" | "duplicate" | "tooMany" | "outOfRange"

export type MixNames = {
	Tap: { On: "ON", Close: "CLOSE", Miss: "MISS" },
	Drop: { Clean: "CLEAN", Near: "NEAR", Missed: "MISSED" },
	Rating: { Good: "GOOD", Great: "GREAT", Legendary: "LEGENDARY" },
	Reject: { Shape: "shape", Duplicate: "duplicate", TooMany: "tooMany", OutOfRange: "outOfRange" },
	Field: { TrackStart: "trackStart", OffsetsMs: "offsetsMs" },
}

local Tap: { On: "ON", Close: "CLOSE", Miss: "MISS" } = { On = "ON", Close = "CLOSE", Miss = "MISS" }
local Drop: { Clean: "CLEAN", Near: "NEAR", Missed: "MISSED" } = { Clean = "CLEAN", Near = "NEAR", Missed = "MISSED" }
local Rating: { Good: "GOOD", Great: "GREAT", Legendary: "LEGENDARY" } =
	{ Good = "GOOD", Great = "GREAT", Legendary = "LEGENDARY" }
local Reject: { Shape: "shape", Duplicate: "duplicate", TooMany: "tooMany", OutOfRange: "outOfRange" } =
	{ Shape = "shape", Duplicate = "duplicate", TooMany = "tooMany", OutOfRange = "outOfRange" }
local Field: { TrackStart: "trackStart", OffsetsMs: "offsetsMs" } =
	{ TrackStart = "trackStart", OffsetsMs = "offsetsMs" }

local MixNames: MixNames = {
	Tap = table.freeze(Tap),
	Drop = table.freeze(Drop),
	Rating = table.freeze(Rating),
	Reject = table.freeze(Reject),
	Field = table.freeze(Field),
}

return table.freeze(MixNames)
