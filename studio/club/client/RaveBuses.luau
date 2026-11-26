--!strict
-- The rave's buses by show venue (brief 41 item 21, docs/detail-notes/show-control/venues.md section 4): one cones' bus
-- per venue, so each venue's RaveRig session writes and its ClubRig reads only its own. The bus's shape and its
-- fields' meaning are RaveBus's (studio/club/client/RaveBus.luau, whose header is the bus's contract).
--   RaveBuses.new() -> Bus        a bus at its defaults (inactive, no heads or pars, the shares at their full values,
--                                 the room's fields nil, ROLE and LED the shared name tables)
--   RaveBuses.of(venueId) -> Bus  the venue's bus: made by new() on the venue's first ask, the same table after
-- State: the registry (venue id to bus) is this module's one state, and this module its one owner: nothing else
-- creates or replaces an entry. A bus's fields are written by its venue's RaveRig session alone. The default venue's
-- bus (VenueNames.Default) is the table RaveBus returns, so ClubRave.bus and every reader of RaveBus read ECLIPSE's.
-- Pure Luau, no Roblox API (the Bus type names BasePart and Vector3 for its keys and aims).
-- Test: studio/club/tests/show/venues.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveBuses. Mirror of studio/club/client/RaveBuses.luau.
-- the colour roles (ROLE's values)
export type Roles = { White: string, Accent: string, Blue: string, Wash: string }
-- the LED groups' keys in led (LED's values)
export type LedGroups = { Wall: string, Face: string, Glass: string, Leak: string }
export type Wash = { from: string, to: string, mix: number }
export type Haze = { pit: number, field: number, patch: number, mist: number, role: string, burst: number? }
-- the pattern slot's lamps of one layer (RaveBus's lamps): by the layer's index each lamp's level 0..1, colour role (a
-- LaserNames.Colour), whether it is in a fire and the beat that fire began
export type LampLayer = {
	count: number,
	level: { number },
	colour: { string },
	fire: { boolean },
	fireBeat: { number },
}
-- the pattern slot's lamps (RaveBus's lamps): the active layers by CoordNames.Layer, the track's colour pair (its hero
-- and accent room accents) and the landing light's base brightness (nil: the Kit default)
export type Lamps = {
	layers: { [string]: LampLayer },
	pair: { hero: string, accent: string },
	landing: number?,
}
export type Bus = {
	active: boolean,
	heads: { [number]: number },
	aim: { [number]: Vector3 },
	headWhite: { [number]: boolean },
	headRole: { [number]: string },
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
	strobe: boolean?, -- nil: ClubRig uses its own; written by RoomStrobe (RoomBus)
	wash: Wash?, -- nil: ClubRig uses its own; written by RoomWash (RoomBus)
	led: { [string]: { number } }?, -- nil: ClubRig uses its own; written by RoomLed (RoomBus)
	vip: { number }?, -- nil: ClubRig uses its own; written by RoomVip (RoomBus)
	haze: Haze?, -- nil: ClubRig uses its own; written by RoomHaze
	lamps: Lamps?, -- nil: no pattern plays; written by CoordVenueLamps
	-- true while the pattern slot's Heads layer holds the heads (heads, headRole and aim are the layer's, on the session's
	-- frame and its rest path alike); nil: the session's own. Written by the rig session's resolve and its rest path (CoordVenue.slotHeads, restHeads)
	slotHeads: boolean?,
	-- the names the room's families use (constants, never written)
	ROLE: Roles,
	LED: LedGroups,
}

-- the colour roles every bus carries as ROLE (RaveBus's header)
local ROLE: Roles = table.freeze({ White = "White", Accent = "Accent", Blue = "Blue", Wash = "Wash" })
-- the LED groups every bus carries as LED: the walls' keys are their rig models' names (ClubRig's LED walls)
local LED: LedGroups = table.freeze({ Wall = "LedWall", Face = "LedFace", Glass = "GlassLines", Leak = "DoorLeak" })

local RaveBuses = {}

-- venue id to its bus (the module's one state; see the header)
local registry: { [string]: Bus } = {}

function RaveBuses.new(): Bus
	return {
		active = false,
		heads = {},
		aim = {},
		headWhite = {},
		headRole = {},
		pars = {},
		parWhite = {},
		shaft = 0,
		speed = 1,
		open = 1,
		openRange = 1,
		ROLE = ROLE,
		LED = LED,
	}
end

function RaveBuses.of(venueId: string): Bus
	local bus = registry[venueId]
	if bus == nil then
		bus = RaveBuses.new()
		registry[venueId] = bus
	end
	return bus
end

return table.freeze(RaveBuses)
