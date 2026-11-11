--!strict
-- MixNames: the names MIX (the DJ's timing game on the ECLIPSE and hall decks) shares between its rules, its server and
-- its HUD, in frozen tables. Pure Luau, no Roblox API.
--   MixNames.Tap      -- a tap's grade: On, Close, Miss
--   MixNames.Drop     -- the drop's grade: Clean, Near, Missed
--   MixNames.Rating   -- a set's rating: Good, Great, Legendary (a set under Good has none: nil)
--   MixNames.Reject   -- why a client report is refused: Shape, Duplicate, TooMany, OutOfRange
--   MixNames.Field    -- the keys of a client report: TrackStart, OffsetsMs, DropMs; and of a rated-set message: Zone, Words, Own
--   MixNames.Remote   -- the RemoteEvents under ReplicatedStorage.DalbitMix: Report (client to server), Rated (server to client)
--   MixNames.Bus      -- the BindableEvent a rated set is published on, under ServerStorage.<Folder>: Folder, SetRated
--   MixNames.Pad      -- the deck pad the drop is pressed on: Riser (WorkConfig.Decks.Pads' spelling)
--   MixNames.Path     -- the dotted paths (from a service) of the other systems' modules MIX finds when they appear: DeckHooks,
--                        ProfileApi, ClubBeat, ClubBeatPlace, TrackData
--   MixNames.Slot     -- the name of the Frame under the DECKS plate that MIX's strip mounts in (the DECKS HUD makes it)
--   MixNames.Stat     -- the profile counter a GREAT or LEGENDARY set adds to: GreatSets (Kit.Profile.Counters' spelling)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixNames. Mirror of studio/services/ReplicatedStorage/DalbitMix/MixNames.luau.
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix.luau.

export type TapGrade = "ON" | "CLOSE" | "MISS"
export type DropGrade = "CLEAN" | "NEAR" | "MISSED"
export type Rating = "GOOD" | "GREAT" | "LEGENDARY"
export type RejectReason = "shape" | "duplicate" | "tooMany" | "outOfRange" | "stale"

export type MixNames = {
	Tap: { On: "ON", Close: "CLOSE", Miss: "MISS" },
	Drop: { Clean: "CLEAN", Near: "NEAR", Missed: "MISSED" },
	Rating: { Good: "GOOD", Great: "GREAT", Legendary: "LEGENDARY" },
	Reject: { Shape: "shape", Duplicate: "duplicate", TooMany: "tooMany", OutOfRange: "outOfRange", Stale: "stale" },
	Field: {
		TrackStart: "trackStart",
		OffsetsMs: "offsetsMs",
		DropMs: "dropMs",
		Zone: "zone",
		Words: "words",
		Own: "own",
	},
	Remote: { Report: "MixReport", Rated: "MixRated" },
	Bus: { Folder: "DalbitMix", SetRated: "SetRated" },
	Pad: { Riser: "Riser" },
	Slot: "MixSlot",
	Stat: { GreatSets: "greatSets" },
	Path: {
		DeckHooks: string,
		ProfileApi: string,
		ClubBeat: string,
		ClubBeatPlace: string,
		TrackData: string,
	},
}

local Tap: { On: "ON", Close: "CLOSE", Miss: "MISS" } = { On = "ON", Close = "CLOSE", Miss = "MISS" }
local Drop: { Clean: "CLEAN", Near: "NEAR", Missed: "MISSED" } = { Clean = "CLEAN", Near = "NEAR", Missed = "MISSED" }
local Rating: { Good: "GOOD", Great: "GREAT", Legendary: "LEGENDARY" } =
	{ Good = "GOOD", Great = "GREAT", Legendary = "LEGENDARY" }
local Reject: {
	Shape: "shape",
	Duplicate: "duplicate",
	TooMany: "tooMany",
	OutOfRange: "outOfRange",
	Stale: "stale",
} =
	{ Shape = "shape", Duplicate = "duplicate", TooMany = "tooMany", OutOfRange = "outOfRange", Stale = "stale" }
local Field: {
	TrackStart: "trackStart",
	OffsetsMs: "offsetsMs",
	DropMs: "dropMs",
	Zone: "zone",
	Words: "words",
	Own: "own",
} =
	{
		TrackStart = "trackStart",
		OffsetsMs = "offsetsMs",
		DropMs = "dropMs",
		Zone = "zone",
		Words = "words",
		Own = "own",
	}
local Remote: { Report: "MixReport", Rated: "MixRated" } = { Report = "MixReport", Rated = "MixRated" }
local Bus: { Folder: "DalbitMix", SetRated: "SetRated" } = { Folder = "DalbitMix", SetRated = "SetRated" }
local Pad: { Riser: "Riser" } = { Riser = "Riser" }
local Stat: { GreatSets: "greatSets" } = { GreatSets = "greatSets" }
local Path = {
	DeckHooks = "ServerScriptService.DalbitWork.DeckHooks",
	ProfileApi = "ServerScriptService.DalbitProfile.ProfileApi",
	ClubBeat = "ReplicatedStorage.DalbitClub.ClubBeat",
	ClubBeatPlace = "ReplicatedStorage.DalbitClub.ClubBeatPlace",
	TrackData = "ReplicatedStorage.DalbitClub.Show.TrackData",
}

local MixNames: MixNames = {
	Tap = table.freeze(Tap),
	Drop = table.freeze(Drop),
	Rating = table.freeze(Rating),
	Reject = table.freeze(Reject),
	Field = table.freeze(Field),
	Remote = table.freeze(Remote),
	Bus = table.freeze(Bus),
	Pad = table.freeze(Pad),
	Slot = "MixSlot",
	Stat = table.freeze(Stat),
	Path = table.freeze(Path),
}

table.freeze(MixNames)

return MixNames
