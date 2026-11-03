--!strict
-- The show venues' names (brief 41 item 21, docs/detail-notes/show-control/venues.md section 2): the attribute and the
-- CollectionService tag a show rig carries, the venue a rig with no venue attribute belongs to, and the rig's children
-- and attributes the venue runner reads, in one frozen table. Pure Luau, no Roblox API.
--   VenueNames.Attr.Venue  -- the attribute on a rig model naming its venue id (a Kit.ShowVenues key)
--   VenueNames.Tag.Rig     -- the CollectionService tag on every show rig model
--   VenueNames.Tag.Fixture -- the CollectionService tag on a show fixture run that stands outside its rig model (venues.md
--                          -- v1.3: the rig session takes it by tag as it streams in); it carries Attr.Venue and Attr.Run
--   VenueNames.Attr.Run    -- the attribute on such a run naming its stable run id (the id its venue's Room builder keys
--                          -- the run's domain by)
--   VenueNames.Default     -- the venue of a rig with no venue attribute: ECLIPSE (EclipseShowNames.Venue, the id
--                          -- ECLIPSE's manifest carries; Kit.ShowVenues' ECLIPSE key, which the venues test checks)
--   VenueNames.Rig.Music   -- the rig's ObjectValue pointing at its zone's AudioPlayer (RaveRigNames.Rig.Music)
-- The music player's Track attribute (the playing Kit.Sound.Assets key) is the sound system's SoundNames.Attr.Track
-- (ReplicatedStorage.DalbitSound.SoundNames), which the runner requires itself: that folder is a runtime path no
-- offline test reaches, so this table doesn't re-export it.
-- Tests: studio/club/tests/show/venuenames.luau, studio/club/tests/show/venues.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueNames. Mirror of studio/club/client/VenueNames.luau.
local EclipseShowNames = require("./EclipseShowNames")
local RaveRigNames = require("./RaveRigNames")

export type VenueNames = {
	Attr: { Venue: string, Run: string },
	Tag: { Rig: string, Fixture: string },
	Default: string,
	Rig: { Music: string },
}

local NAMES: VenueNames = {
	Attr = table.freeze({ Venue = "ShowVenue", Run = "ShowRun" }),
	Tag = table.freeze({ Rig = "ShowRig", Fixture = "ShowFixture" }),
	Default = EclipseShowNames.Venue,
	Rig = table.freeze({ Music = RaveRigNames.Rig.Music }),
}

return table.freeze(NAMES)
