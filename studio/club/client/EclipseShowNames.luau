--!strict
-- ECLIPSE's names in the show core's manifest (brief 41 item 11): the venue id, the units' name, the fixture id
-- prefixes, the zone ids, the tags and the heads' Instance name prefix, each written here once. EclipseManifest builds
-- the manifest from them; the adapter and its tests read them from here. Pure Luau, no Roblox API; requires only the
-- show core's names (Show/ShowNames).
--   EclipseShowNames.Venue        -- the manifest's venueId
--   EclipseShowNames.Unit         -- the manifest's length unit's name, ShowNames.Unit (every venue's; Kit.ClubLife.Show
--                                 -- .MetersPerStud is its size)
--   EclipseShowNames.Fixture.<g>  -- a fixture id's prefix per group: the outer ring's heads, the inner ring's, the
--                                 -- floods; the id is <prefix><Sep><its angle round its ring, degrees>
--   EclipseShowNames.Zone.<z>     -- the zones' ids: each halo ring and the pit; a VIP head's ledge zone is
--                                 -- Zone.VipLedge<Sep><the head's fixture id>
--   EclipseShowNames.Tag.Vip      -- the tag on the heads that sweep the VIP ledge (the Build's heads with VipBox and
--                                 -- VipSize)
--   EclipseShowNames.HeadPrefix   -- a built head's Instance name is HeadPrefix .. N, N its build order (Club.halo's
--                                 -- "Head_" .. nHead; BuildNames.Rig names no head prefix, so this mirrors that literal)
--   EclipseShowNames.Sep          -- joins a prefix and its suffix in an id
--   EclipseShowNames.Attr.NoData  -- a Play check's Workspace attribute (set in Edit before Play): the one track key
--                                 -- RaveRigCones withholds from Show/TrackData at start (EclipseShow.withhold), so
--                                 -- that track runs as one with no data; clearing it undoes it
-- ModuleScript at ReplicatedStorage.DalbitClub.EclipseShowNames. Mirror of studio/club/client/EclipseShowNames.luau.
local ShowNames = require("./Show/ShowNames")

export type EclipseShowNames = {
	Venue: string,
	Unit: string,
	Fixture: { Outer: string, Inner: string, Flood: string },
	Zone: { Outer: string, Inner: string, Pit: string, VipLedge: string },
	Tag: { Vip: string },
	HeadPrefix: string,
	Sep: string,
	Attr: { NoData: string },
}

local NAMES: EclipseShowNames = {
	Venue = "eclipse",
	Unit = ShowNames.Unit,
	Fixture = table.freeze({ Outer = "outer", Inner = "inner", Flood = "flood" }),
	Zone = table.freeze({ Outer = "halo_outer", Inner = "halo_inner", Pit = "pit", VipLedge = "vip_ledge" }),
	Tag = table.freeze({ Vip = "vip" }),
	HeadPrefix = "Head_",
	Sep = "_",
	Attr = table.freeze({ NoData = "ShowNoData" }),
}

return table.freeze(NAMES)
