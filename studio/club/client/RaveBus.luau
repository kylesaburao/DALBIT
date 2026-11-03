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
-- The room's families (brief 41 item 20; docs/detail-notes/show-control/eclipse-room.md). RaveRig is their only writer,
-- and only while active; each is nil while ClubRig uses its own, and ClubRig reads them only while it answers RaveRig's
-- ask and the local player's reduce motion is off. Colours come as roles (ROLE), which ClubRig maps to its own colours:
-- White its white, Blue the wash's blue (WashB), Accent the room's accent (the rig's RaveAccent and RaveAccentLens; with
-- none set, ClubRig's own), Wash the wash's colour as ClubRig shows it this frame. No RGB rides the bus.
--   strobe  true while the strobes flash now (already past the room's flash guard); ClubRig's FlashMaxRate gate, which
--           the heads share, still caps it, and the "Strobe" cue still flashes them
--   wash    the wash's colour: from role `from` to role `to` by `mix` (0..1, eased by the writer), in place of ClubRig's
--           own phrase logic; ClubRig still publishes what it shows as ClubLife's StickWashAttribute (the glowsticks,
--           the confetti). A role ClubRig can't map this frame (Accent with no accent) leaves the wash its own
--   led     by LED group (LED's keys) a level 0..1 per panel or strip, shown by the rig's LED rule Transparency =
--           Dim * (1 - level), never a colour: the walls (LED.Wall, LED.Face) by panel (row - 1) * Cols + Col, the north
--           glass (LED.Glass) by its line's Order, the door's leak (LED.Leak) at 1 (its light follows the level); a
--           missing group or entry is ClubRig's own, and the walls' backing lights stay ClubRig's
--   vip     the VIP inlay's tiles' levels 0..1, by the tile's place among the inlay's DanceTile children; a missing entry
--           is the inlay's own glow. Its own FlashMaxRate gate caps them: a rise steeper than a flash gap's ramp is a
--           flash, at most one a flash gap across the inlay, and a rise it holds back ramps over a flash gap instead
--   haze    the haze by zone, each a multiple of its build rate: pit (the pit's own emitters), field and patch (the
--           silhouette field and the accent's patches, of the pit's whole build rate), mist (the white mist's); role its
--           colour (Accent the accent toned as ClubRig's haze tones it); burst (0..1, nil ClubRig's own) the burst's
--           lift. Read only while ClubLife carries the RaveHaze_ values
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveBus. Mirror of studio/club/client/RaveBus.luau in the project folder.
-- the colour roles (ROLE's values)
export type Roles = { White: string, Accent: string, Blue: string, Wash: string }
-- the LED groups' keys in led (LED's values)
export type LedGroups = { Wall: string, Face: string, Glass: string, Leak: string }
export type Wash = { from: string, to: string, mix: number }
export type Haze = { pit: number, field: number, patch: number, mist: number, role: string, burst: number? }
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
	strobe: boolean?, -- nil: ClubRig uses its own
	wash: Wash?, -- nil: ClubRig uses its own
	led: { [string]: { number } }?, -- nil: ClubRig uses its own
	vip: { number }?, -- nil: ClubRig uses its own
	haze: Haze?, -- nil: ClubRig uses its own
	-- the names the room's families use (constants, never written)
	ROLE: Roles,
	LED: LedGroups,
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
	ROLE = table.freeze({ White = "White", Accent = "Accent", Blue = "Blue", Wash = "Wash" }),
	-- the walls' keys are their rig models' names (ClubRig's LED walls)
	LED = table.freeze({ Wall = "LedWall", Face = "LedFace", Glass = "GlassLines", Leak = "DoorLeak" }),
}

return bus
