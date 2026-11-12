--!strict
-- MixVenueNames: the names the per-venue player DJ adds (brief 61 items 140 and 146 to 148; docs/detail-notes/61/venue-dj-prep.md
-- section 2.3). The hall's own names stay where they are (MixNames, MixLineNames, MixAudioRules); MixVenues points its hall entry
-- at them. Pure Luau, no Roblox API; requires nothing.
--   Id         the venue ids: Hall, Hanmadang, Eclipse (reserved: no entry yet). Kit.DjLine.MusicAreaAttribute's value is one
--   Word       each venue's screen word
--   Attr       the state attributes a venue publishes for its show to follow (a later task writes them): ShowDeck (the deck
--              the show follows, a MixNames.Deck) and ShowAt (the server time it switched)
--   Presence   how a venue's presence is tested: Room (the Building's MusicRooms, DalbitSound's RoomAt) or ShowVenue (the venue's
--              show plan's Zone, DalbitClub's VenueAt)
--   Analysis   which beat analysis a venue's decks read: Hall (DalbitClub.HallTrackData) or Show (DalbitClub.Show.TrackData)
--   Hanmadang  the stadium's own instance names: State (the decks' Configuration), Line (the line's strip Configuration), Audio
--              (the client's chain folder under SoundService), Console (the JOIN prompt's folder under Workspace)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixVenueNames. Tested through tests/mix_venues.luau.
-- a venue id (an Id value), a presence kind (a Presence value) and an analysis kind (an Analysis value)
export type VenueId = string
export type PresenceKind = string
export type AnalysisKind = string

local Id = table.freeze({
	Hall = "Hall",
	Hanmadang = "Hanmadang",
	Eclipse = "Eclipse",
})
local Word = table.freeze({
	Hall = "HALL",
	Hanmadang = "HANMADANG",
})
local Attr = table.freeze({ ShowDeck = "ShowDeck", ShowAt = "ShowAt" })
local Presence = table.freeze({
	Room = "Room",
	ShowVenue = "ShowVenue",
})
local Analysis = table.freeze({
	Hall = "Hall",
	Show = "Show",
})
local Hanmadang = table.freeze({
	State = "HanmadangMix",
	Line = "HanmadangMixLine",
	Audio = "HanmadangMixAudio",
	Console = "HanmadangMixConsole",
})

return table.freeze({
	Id = Id,
	Word = Word,
	Attr = Attr,
	Presence = Presence,
	Analysis = Analysis,
	Hanmadang = Hanmadang,
})
