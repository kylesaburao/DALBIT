--!strict
-- The venue show session's names (brief 41 items 16, 20 and 21): its module names for warnings and the room output's
-- has* flags it checks, in one frozen table. Pure Luau, no Roblox API.
--   VenueShowNames.Module.Session, .Track  -- the modules' names, as their warnings start
--   VenueShowNames.Flag                    -- the RoomShow output flags a row should set (RoomShow.RoomOutput's fields)
--   VenueShowNames.Flags                   -- the same flags in check order
-- Test: studio/club/tests/show/venue_show.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueShowNames. Mirror of studio/club/client/VenueShowNames.luau.

export type Flag = "hasLasers" | "hasArch" | "hasWash" | "hasAtmosphere"

local FLAG: { Lasers: Flag, Arch: Flag, Wash: Flag, Atmosphere: Flag } = table.freeze({
	Lasers = "hasLasers" :: Flag,
	Arch = "hasArch" :: Flag,
	Wash = "hasWash" :: Flag,
	Atmosphere = "hasAtmosphere" :: Flag,
})

local NAMES = {
	Module = table.freeze({ Session = "VenueShow", Track = "VenueTrack" }),
	Flag = FLAG,
	Flags = table.freeze({ FLAG.Lasers, FLAG.Arch, FLAG.Wash, FLAG.Atmosphere }) :: { Flag },
}

return table.freeze(NAMES)
