--!strict
-- A venue rig's colours for a rig with no ClubRig script (StadiumRig, RigStadium, brief 46 items 7 and 49): one frame's
-- wash, each head's colour, each laser ray's and the LED strips' tint. The wash is the bus's colour rule's (BusColour,
-- which ClubRigHook shares) with the accent as the venue's own wash, and the ray carries over LaserAims.writeRoom's ray
-- rule; the heads and strips are mostly colour with white on hits (the user: "Mostly colour, like the lasers"), which
-- only this rig has. Pure Luau, no Roblox API: the colours (Vec3, linear RGB), the bus's role names and the warn are
-- passed in.
--   VenueColours.new(colours, roles, warn) -> Colours
--     colours.white and colours.blue the rig's white and the wash's blue, colours.accents each room accent's colour
--     (RoomSettings.Accents' pairing, the caller's); roles the bus's colour roles (its ROLE); warn prints one warning
--     line, each reason said once. Before the first frame the accent and the wash are white
--   VenueColours.frame(c, accent, wash, lasersTakeAccent)
--     this frame's colours: accent the frame's room accent (an accent colours doesn't hold keeps the last, warned), wash
--     the bus's wash (from role, to role, mix; nil: the accent alone), lasersTakeAccent whether the level's fixtures
--     take the accent on the lasers. The wash's colour is the accent, or with a wash BusColour.wash's lerp from `from` to
--     `to` by mix (held to 0..1), each role's colour White white, Blue blue, Accent the accent, Wash the accent (this
--     rig's own wash); a role that names none of them leaves the accent alone, warned
--   VenueColours.hits(c, lasers, flash)
--     this frame's hits, after frame. lasers the room's laser frames (nil: none): a lit ray of role impact_white is the
--     heads' hit, so they go white on the frames the lasers do, an accepted stab or heartbeat. flash the room's strobe
--     strength (RoomShow's output.strobe, ArchFields.strobe: strobeBeats after an accepted arch onset): over 0 is the
--     strips' hit. A frame with no room row (BASELINE) has neither. Reduced motion accepts no onset, so has neither
--   VenueColours.engineHits(c, laserFlash, flash)
--     this frame's hits when the laser engine drives the lasers (the stadium, brief 51), after frame: laserFlash whether
--     any lit engine beam is in an accepted flash (LaserEngine's BeamOut.flash) is the heads' hit; flash as hits'
--   VenueColours.laser(c, role, pair) -> Vec3
--     an engine beam's colour (items 24 and 47): role a LaserNames.Colour, pair the track's LaserNames.ColourPair (room
--     accents). Hero the pair's hero accent's colour, Accent its accent's, White the palette's white. A pair nil, or an
--     accent colours doesn't hold, takes the frame's accent, warned. Always one of the tables colours gave
--   VenueColours.head(c) -> Vec3
--     every head's colour: white on the heads' hit, otherwise this frame's wash colour (the accent, or toward blue on an
--     ambient wash), whatever the bus's headWhite or an intent's colour says
--   VenueColours.stripTint(c, accent) -> string
--     the colour key every strip, bar, reveal, tower line and underside line tints toward (StepTint) this frame:
--     VenueColours.HitTint on the strips' hit, otherwise accent, the frame's room accent
--   VenueColours.HitTint: the key the caller's StepTint colours hold the palette's white under
--   VenueColours.ray(c, role) -> Vec3
--     a laser ray's colour: the accent when the role is the accent's (RoomLights.isAccent) and the lasers take it;
--     otherwise white. Always one of the tables colours gave, so a caller may key on it
-- Each Vec3 returned is read-only and good until the next frame. Allocation per frame: none. State: each handle's own;
-- the module holds none. Test: studio/club/tests/show/venue_colours.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueColours. Mirror of studio/club/client/VenueColours.luau.
local BusColour = require("./BusColour")
local ClubWarn = require("./ClubWarn")
local LaserNames = require("./Show/Laser/LaserNames")
local RaveBuses = require("./RaveBuses")
local RoomLights = require("./RoomLights")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")

type Vec3 = ShowTypes.Vec3
type RoomAccent = RoomTypes.RoomAccent
type ColourRole = RoomTypes.ColourRole

local MODULE = "VenueColours"
local NO_ACCENT = "the frame's accent has no colour; the last accent stays"
local NO_ROLE = "an unknown colour role on the wash leaves the accent alone"
local NO_PAIR = "an engine beam's colour pair is missing or names no accent; it takes the frame's accent"
local LASER_COLOUR = LaserNames.Colour
-- a hit's role, typed as the role union
local IMPACT_WHITE: ColourRole = RoomNames.ColourRole.ImpactWhite
-- the strips' colour key for a hit's white: no room accent's name
local HIT_TINT = "impact_white"

export type Palette = {
	white: Vec3,
	blue: Vec3,
	accents: { [string]: Vec3 },
}

export type Colours = {
	palette: Palette,
	roles: RaveBuses.Roles,
	warnOnce: ClubWarn.Warner,
	accent: Vec3,
	-- this frame's wash colour: the accent's table, or mixed
	wash: Vec3,
	-- the lerped wash's one record, refilled
	mixed: Vec3,
	-- BusColour.wash's blend: the lerp into mixed
	blend: (from: Vec3, to: Vec3, mix: number) -> Vec3,
	lasersTakeAccent: boolean,
	headHit: boolean,
	stripHit: boolean,
}

local VenueColours = {}

VenueColours.HitTint = HIT_TINT

function VenueColours.new(colours: Palette, roles: RaveBuses.Roles, warn: (message: string) -> ()): Colours
	local mixed: Vec3 = { x = 0, y = 0, z = 0 }
	local function blend(from: Vec3, to: Vec3, m: number): Vec3
		mixed.x, mixed.y, mixed.z =
			from.x + (to.x - from.x) * m, from.y + (to.y - from.y) * m, from.z + (to.z - from.z) * m
		return mixed
	end
	return {
		palette = colours,
		roles = roles,
		warnOnce = ClubWarn.new(MODULE, warn),
		accent = colours.white,
		wash = colours.white,
		mixed = mixed,
		blend = blend,
		lasersTakeAccent = true,
		headHit = false,
		stripHit = false,
	}
end

function VenueColours.frame(c: Colours, accent: RoomAccent, wash: RaveBuses.Wash?, lasersTakeAccent: boolean)
	local own = c.palette.accents[accent]
	if own ~= nil then
		c.accent = own
	else
		c.warnOnce(NO_ACCENT, accent)
	end
	c.lasersTakeAccent = lasersTakeAccent
	c.wash = c.accent
	if wash == nil then
		return
	end
	local p = c.palette
	local mixed, unknownFrom, unknownTo = BusColour.wash(c.roles, wash, p.white, p.blue, c.accent, c.accent, c.blend)
	if unknownFrom ~= nil then
		c.warnOnce(NO_ROLE, unknownFrom)
	end
	if unknownTo ~= nil then
		c.warnOnce(NO_ROLE, unknownTo)
	end
	if mixed ~= nil then
		c.wash = mixed
	end
end

-- whether a lit ray of these frames is on a hit
local function laserHit(lasers: { RoomTypes.LaserFrame }): boolean
	for _, f in lasers do
		for _, ray in f.rays do
			if ray.role == IMPACT_WHITE and ray.intensity > 0 then
				return true
			end
		end
	end
	return false
end

function VenueColours.hits(c: Colours, lasers: { RoomTypes.LaserFrame }?, flash: number)
	c.headHit = lasers ~= nil and laserHit(lasers)
	c.stripHit = flash > 0
end

function VenueColours.engineHits(c: Colours, laserFlash: boolean, flash: number)
	c.headHit = laserFlash
	c.stripHit = flash > 0
end

function VenueColours.laser(c: Colours, role: LaserNames.Colour, pair: LaserNames.ColourPair?): Vec3
	if role == LASER_COLOUR.White then
		return c.palette.white
	end
	local name = if pair == nil then nil elseif role == LASER_COLOUR.Hero then pair.hero else pair.accent
	local own = if name ~= nil then c.palette.accents[name] else nil
	if own == nil then
		c.warnOnce(NO_PAIR, if name ~= nil then name else role)
		return c.accent
	end
	return own
end

function VenueColours.head(c: Colours): Vec3
	return if c.headHit then c.palette.white else c.wash
end

function VenueColours.stripTint(c: Colours, accent: string): string
	return if c.stripHit then HIT_TINT else accent
end

function VenueColours.ray(c: Colours, role: ColourRole): Vec3
	return if c.lasersTakeAccent and RoomLights.isAccent(role) then c.accent else c.palette.white
end

return table.freeze(VenueColours)
