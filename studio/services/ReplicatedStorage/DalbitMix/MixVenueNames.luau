--!strict
-- MixVenueNames: the names the per-venue player DJ adds (brief 61 items 140 and 146 to 148; docs/detail-notes/61/venue-dj-prep.md
-- section 2.3). The hall's own names stay where they are (MixNames, MixLineNames, MixAudioRules); MixVenues points its hall entry
-- at them. Pure Luau, no Roblox API; requires nothing.
--   Id         the venue ids: Hall, Hanmadang, Eclipse (its MixVenues entry is off). Kit.DjLine.MusicAreaAttribute's value is one
--   Word       each venue's screen word
--   PanelTitle the DECKS panel's title of a venue other than the hall (the hall's is MixNames.Words.PanelTitle)
--   DjWord     the DJ shift's word a venue other than the hall shows on the player's State as its seat ends (the hall's is its
--              chip's word, WorkConfig's HALL DJ)
--   Attr       the attributes a venue publishes for its show to follow. On the decks' state Configuration (MixVenue, a venue
--              whose MixVenues entry has showDeck): ShowDeck (the deck the show follows, a MixNames.Deck id; nil for none) and
--              ShowAt (the server time the switch lands: until then the other deck stays lit, MixShowDeck.litAt). On the
--              venue's show Configuration (Kit.ShowVenues' Names.Config, beside Kit.ShowVenueAttr's DjSet and DjStand):
--              ShowStands (the stands lit for the player who holds the decks, their indexes joined by Encoding.StandSeparator,
--              such as "2,3"; nil while nobody does)
--              On each Player: LineVenue (the id of the venue whose DJ line holds the player: waiting, called, on its
--              decks or seated, MixVenueLine.holds; nil otherwise), written by that venue's line publisher (MixLinePublish)
--   Encoding   StandSeparator (ShowStands' separator)
--   Presence   how a venue's presence is tested: Room (the Building's MusicRooms, DalbitSound's RoomAt) or ShowVenue (the venue's
--              show plan's Zone, DalbitClub's VenueAt)
--   Analysis   which beat analysis a venue's decks read: Hall (DalbitClub.HallTrackData) or Show (DalbitClub.Show.TrackData)
--   Hanmadang  the stadium's own instance names: State (the decks' Configuration), Line (the line's strip Configuration), Audio
--              (the client's chain folder under SoundService), Console (the JOIN prompt's folder under Workspace)
--   Eclipse    the club's own instance names, the same four as Hanmadang's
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
	Eclipse = "ECLIPSE",
})
local PanelTitle = table.freeze({
	Hanmadang = "HANMADANG DECKS",
	Eclipse = "ECLIPSE DECKS",
})
local DjWord = table.freeze({
	Hanmadang = "HANMADANG DJ",
	Eclipse = "ECLIPSE DJ",
})
local Attr =
	table.freeze({ ShowDeck = "ShowDeck", ShowAt = "ShowAt", ShowStands = "ShowStands", LineVenue = "LineVenue" })
local Encoding = table.freeze({ StandSeparator = "," })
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
local Eclipse = table.freeze({
	State = "EclipseMix",
	Line = "EclipseMixLine",
	Audio = "EclipseMixAudio",
	Console = "EclipseMixConsole",
})

return table.freeze({
	Id = Id,
	Word = Word,
	PanelTitle = PanelTitle,
	DjWord = DjWord,
	Attr = Attr,
	Encoding = Encoding,
	Presence = Presence,
	Analysis = Analysis,
	Hanmadang = Hanmadang,
	Eclipse = Eclipse,
})
