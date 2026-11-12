--!strict
-- MixBind: which venue this client's player DJ parts follow (brief 61 items 140 and 146 to 148): the DJ panel, the decks' audio,
-- the line's HUD and the DJ LINE panel all bind to one venue, by the rule the server routes the player's requests by
-- (MixVenueLine.venueOf: the venue whose line holds the player, else the one they stand in, else the first, the hall), except
-- that out of every venue the binding stays put. Pure Luau, no Roblox API; requires MixVenueLine and MixVenueNames (types).
--   MixBind.choose(order, seen) -> VenueId?   order: the enabled venues (MixVenues' order); seen: what the client sees of the
--       player. A venue holds the player when they own a deck in its state (on its decks, a back to back guest, or handing
--       over), or when the player's MixVenueNames.Attr.LineVenue names it (its line holds them: waiting, called, on its decks
--       or seated; any value other than an enabled venue's id reads as none). Else the venue Kit.DjLine.MusicAreaAttribute
--       names (any other value reads as none); with none named, the venue bound now (out of every venue the binding stays
--       where it was: the server clears the attribute while a player is on the decks and sets it again only on its next
--       tick, so a turn's end never flaps the binding to the hall and back), else the first. nil only with no venue enabled
-- Types: Seen. ModuleScript at ReplicatedStorage.DalbitMix.MixBind. Tested by tests/mix_bind.luau.
local MixVenueLine = require("./MixVenueLine")
local MixVenueNames = require("./MixVenueNames")

type VenueId = MixVenueNames.VenueId
-- owns: the venues whose state names the player a deck's owner; lineVenue: the player's MixVenueNames.Attr.LineVenue value as
-- read; area: the Kit.DjLine.MusicAreaAttribute value as read; bound: the venue bound now (nil before the first choice)
export type Seen = { owns: { [VenueId]: boolean }, lineVenue: unknown, area: unknown, bound: VenueId? }

local MixBind = {}

function MixBind.choose(order: { VenueId }, seen: Seen): VenueId?
	local area = if type(seen.area) == "string" then seen.area else seen.bound
	return MixVenueLine.venueOf(order, function(venue: VenueId): boolean
		return seen.owns[venue] == true or venue == seen.lineVenue
	end, area)
end

return table.freeze(MixBind)
