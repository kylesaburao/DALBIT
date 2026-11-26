--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the cones' bus, the one table of shared state between the rave's two client
-- scripts. Its writer is RaveRig (ReplicatedStorage.DalbitClub.RaveRig); its reader is ClubRig's rave hook on the same
-- client. ClubRave re-exports it as ClubRave.bus (the same table).
-- The cones' values this frame, from RaveRig to ClubRig's hook (one table for both): active while RaveRig drives them
-- (ClubRig reads them only while it answers RaveRig's ask); by head number the heads' levels, aims and whether each is
-- white (else the room's colour) and, while a coordination pattern's Heads layer holds it (brief 85, CoordVenue.busHeads its
-- one writer), its colour role (headRole, a LaserNames.Colour shown in the lasers' colours, over headWhite), by lens the
-- pars' levels and whether each is white; shaft the beams' share of a
-- head's level, speed the heads' share of their pan and tilt caps, open and openRange their cones' opening (0 the wash
-- .. 1 the burst cone), each nil while ClubRig uses its own (RaveRig's cones with Aim off); through a special moment and its ease (ClubRave.moment) accel the heads' acceleration limit in
-- radians a second a second (ClubRig moves them by ClubRave.slew), and blend the share of each head's aim that is the
-- bus's (the rest ClubRig's own scan target; nil: all the bus's); headDown true while the heads' own drop flash or beat
-- flash runs (under Kit.ClubLife.Show.Heads, on the heads' own cue list: ClubRig then flashes the heads on it in place
-- of its own drops and RaveRig's beat flashes, its strobes and wash cut keeping its own), nil while ClubRig uses its
-- own; headBoost the level's FlashBoost while headDown comes from a beat flash alone (nil: a drop flash, or none)
-- The room's families (brief 41 item 20; docs/detail-notes/show-control/eclipse-room.md). The rig session
-- is their only writer, each frame from the venue session's frame and only while active: strobe, wash, led and vip
-- through RigSession's RoomBus (RoomStrobe, RoomWash, RoomLed, RoomVip), haze through RigClub's RoomHaze. Each is nil while
-- ClubRig uses its own, and ClubRig reads them only while it answers RaveRig's
-- ask and the local player's reduce motion is off. Colours come as roles (ROLE), which ClubRig maps to its own colours:
-- White its white, Blue the wash's blue (WashB), Accent the room's accent (the rig's RaveAccent and RaveAccentLens; with
-- none set, ClubRig's own), Wash the wash's colour as ClubRig shows it this frame. No RGB rides the bus.
--   strobe  true while the strobes flash now (already past the room's flash guard); ClubRig's flash gate, which
--           the heads share, still caps it, and the "Strobe" cue still flashes them
--   wash    the wash's colour: from role `from` to role `to` by `mix` (0..1, eased by the writer), in place of ClubRig's
--           own phrase logic; ClubRig still publishes what it shows as ClubLife's StickWashAttribute (the glowsticks,
--           the confetti). A role ClubRig can't map this frame (Accent with no accent) leaves the wash its own
--   led     by LED group (LED's keys) a level 0..1 per panel or strip, shown by the rig's LED rule Transparency =
--           Dim * (1 - level), never a colour: the walls (LED.Wall, LED.Face) by panel (row - 1) * Cols + Col, the north
--           glass (LED.Glass) by its line's Order, the door's leak (LED.Leak) at 1 (its light follows the level); a
--           missing group or entry is ClubRig's own, and the walls' backing lights stay ClubRig's
--   vip     the VIP inlay's tiles' levels 0..1, by the tile's Build order (InlayTiles.index of its position: plan x
--           columns, then plan y rows); a missing entry
--           is the inlay's own glow. Its own flash gate caps them: a rise steeper than a flash gap's ramp is a
--           flash, at most one a flash gap across the inlay, and a rise it holds back ramps over a flash gap instead
--   haze    the haze by zone, each a multiple of its build rate: pit (the pit's own emitters), field and patch (the
--           silhouette field and the accent's patches, of the pit's whole build rate), mist (the white mist's); role its
--           colour (Accent the accent toned as ClubRig's haze tones it); burst (0..1, nil ClubRig's own) the burst's
--           lift. Read only while ClubLife carries the RaveHaze_ values
--   lamps   while a coordination pattern plays (brief 85, CoordVenueLamps its one writer; nil with none, so ClubRig keeps
--           its own): its active lamp layers by CoordNames.Layer (Strobes, Wash, Led), each lamp by its index (CoordSites':
--           strobe n is the rig's Strobe_n, par n its Par_n, Led its eight elements) with its level, colour role
--           (LaserNames.Colour: hero and accent name the pair's room accents, which ClubRig shows in the lasers' colours),
--           fire and fire beat; the pair; and the landing light's base. Read whenever set, with or without the cones
--           and under reduce motion too (no flashes: the strobes stay dark by ClubRig's own rule)
--   slotHeads  true while the pattern slot's Heads layer holds the heads (brief 85; the rig session's resolve, both on
--           its frame and on its rest path, as under reduce motion): heads, headRole and aim are the layer's level,
--           colour role and planned aim (an aim the layer gives none of is nil, ClubRig's own), and ClubRig reads the
--           bus as its cones whether or not it answers RaveRig's ask; nil with no Heads layer playing
-- This table is ECLIPSE's (VenueNames.Default) entry in RaveBuses (studio/club/client/RaveBuses.luau), the per-venue
-- registry of buses that owns the Bus type, its field types and the defaults (ROLE and LED included); another venue's
-- bus is RaveBuses.of(its venue id).
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveBus. Mirror of studio/club/client/RaveBus.luau in the project folder.
local RaveBuses = require("./RaveBuses")
local VenueNames = require("./VenueNames")

export type Roles = RaveBuses.Roles
export type LedGroups = RaveBuses.LedGroups
export type Wash = RaveBuses.Wash
export type Haze = RaveBuses.Haze
export type Bus = RaveBuses.Bus

-- ECLIPSE's bus: the default venue's entry in RaveBuses' registry (its defaults RaveBuses.new's)
local bus: Bus = RaveBuses.of(VenueNames.Default)

return bus
