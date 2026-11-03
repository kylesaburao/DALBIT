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
-- bus's (the rest ClubRig's own scan target; nil: all the bus's); headDown true while the heads' own drop flash or beat
-- flash runs (under Kit.ClubLife.Show.Heads, on the heads' own cue list: ClubRig then flashes the heads on it in place
-- of its own drops and RaveRig's beat flashes, its strobes and wash cut keeping its own), nil while ClubRig uses its
-- own; headBoost the level's FlashBoost while headDown comes from a beat flash alone (nil: a drop flash, or none)
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveBus. Mirror of studio/club/client/RaveBus.luau in the project folder.
export type Bus = {
	active: boolean,
	heads: { [number]: number },
	aim: { [number]: Vector3 },
	headWhite: { [number]: boolean },
	pars: { [BasePart]: number },
	parWhite: { [BasePart]: boolean },
	shaft: number,
	speed: number?, -- nil: ClubRig uses its own
	open: number?, -- nil: ClubRig uses its own
	openRange: number?, -- nil: ClubRig uses its own
	accel: number?,
	blend: number?,
	headDown: boolean?, -- nil: ClubRig uses its own
	headBoost: number?,
}

local bus: Bus = {
	active = false,
	heads = {},
	aim = {},
	headWhite = {},
	pars = {},
	parWhite = {},
	shaft = 0,
	speed = 1,
	open = 1,
	openRange = 1,
}

return bus
