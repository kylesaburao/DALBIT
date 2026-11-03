--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the cones' bus, the one table of shared state between the rave's two client
-- scripts. Its writer is RaveRig (ReplicatedStorage.DalbitClub.RaveRig); its reader is ClubRig's rave hook on the same
-- client. ClubRave re-exports it as ClubRave.bus (the same table).
-- The cones' values this frame, from RaveRig to ClubRig's hook (one table for both): active while RaveRig drives them
-- (ClubRig reads them only while it answers RaveRig's ask); by head number the heads' levels, aims and whether each is
-- white (else the room's colour), by lens the pars' levels and whether each is white; shaft the beams' share of a
-- head's level, speed the heads' share of their pan and tilt caps, open and openRange their cones' opening (0 the wash
-- .. 1 the burst cone), each nil while ClubRig uses its own (RaveRig's cones with Aim off); through a special moment and its ease (ClubRave.moment) accel the heads' acceleration limit in
-- radians a second a second (ClubRig moves them by ClubRave.slew), and blend the share of each head's aim that is the
-- bus's (the rest ClubRig's own scan target; nil: all the bus's)
-- This table is ECLIPSE's (VenueNames.Default) entry in RaveBuses (studio/club/client/RaveBuses.luau), the per-venue
-- registry of buses that owns the Bus type and the defaults; another venue's bus is RaveBuses.of(its venue id).
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveBus. Mirror of studio/club/client/RaveBus.luau in the project folder.
local RaveBuses = require("./RaveBuses")
local VenueNames = require("./VenueNames")

export type Bus = RaveBuses.Bus

-- ECLIPSE's bus: the default venue's entry in RaveBuses' registry (its defaults RaveBuses.new's)
local bus: Bus = RaveBuses.of(VenueNames.Default)

return bus
