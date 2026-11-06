--!strict
-- A venue rig's colours on ECLIPSE's rules (brief 46 item 7), for a rig with no ClubRig script (StadiumRig,
-- VenueRigSession): one frame's wash, each head's colour and each laser ray's. It carries over ClubRigLook.wash and
-- busWash, ClubRigHook.roleColor, RaveShow's head rule and RaveRigLasers.writeRoom's ray rule. Pure Luau, no Roblox API:
-- the colours (Vec3, linear RGB), the bus's role names and the warn are passed in.
--   VenueColours.new(colours, roles, warn) -> Colours
--     colours.white and colours.blue the rig's white and the wash's blue, colours.accents each room accent's colour
--     (RoomSettings.Accents' pairing, the caller's); roles the bus's colour roles (its ROLE); warn prints one warning
--     line, each reason said once. Before the first frame the accent and the wash are white
--   VenueColours.frame(c, accent, wash, lasersTakeAccent)
--     this frame's colours: accent the frame's room accent (an accent colours doesn't hold keeps the last, warned), wash
--     the bus's wash (from role, to role, mix; nil: the accent alone), lasersTakeAccent whether the level's fixtures
--     take the accent on the lasers. The wash's colour is the accent, or with a wash the lerp from `from` to `to` by mix
--     (held to 0..1), each role's colour White white, Blue blue, Accent the accent, Wash the accent; a role that names
--     none of them leaves the accent alone, warned
--   VenueColours.head(c, white, intentColor) -> Vec3
--     a head's colour: white with intentColor white (RaveShow.isWhite), or with intentColor nil and white true (the
--     bus's headWhite for the head); otherwise this frame's wash colour
--   VenueColours.ray(c, role) -> Vec3
--     a laser ray's colour: the accent when the role is the accent's (RoomLights.isAccent) and the lasers take it;
--     otherwise white. Always one of the tables colours gave, so a caller may key on it
-- Each Vec3 returned is read-only and good until the next frame. Allocation per frame: none. State: each handle's own;
-- the module holds none. Test: studio/club/tests/show/venue_colours.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueColours. Mirror of studio/club/client/VenueColours.luau.
local ClubWarn = require("./ClubWarn")
local RaveBuses = require("./RaveBuses")
local RaveShow = require("./RaveShow")
local RoomLights = require("./RoomLights")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")

type Vec3 = ShowTypes.Vec3
type RoomAccent = RoomTypes.RoomAccent
type ColourRole = RoomTypes.ColourRole

local MODULE = "VenueColours"
local NO_ACCENT = "the frame's accent has no colour; the last accent stays"
local NO_ROLE = "an unknown colour role on the wash leaves the accent alone"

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
	lasersTakeAccent: boolean,
}

local VenueColours = {}

function VenueColours.new(colours: Palette, roles: RaveBuses.Roles, warn: (message: string) -> ()): Colours
	return {
		palette = colours,
		roles = roles,
		warnOnce = ClubWarn.new(MODULE, warn),
		accent = colours.white,
		wash = colours.white,
		mixed = { x = 0, y = 0, z = 0 },
		lasersTakeAccent = true,
	}
end

-- a bus colour role's colour this frame (the accent is the wash's own), or nil, warned
local function roleColour(c: Colours, role: string): Vec3?
	local roles = c.roles
	if role == roles.White then
		return c.palette.white
	elseif role == roles.Blue then
		return c.palette.blue
	elseif role == roles.Accent or role == roles.Wash then
		return c.accent
	end
	c.warnOnce(NO_ROLE, role)
	return nil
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
	local from, to = roleColour(c, wash.from), roleColour(c, wash.to)
	if from == nil or to == nil then
		return
	end
	local m, out = math.clamp(wash.mix, 0, 1), c.mixed
	out.x, out.y, out.z = from.x + (to.x - from.x) * m, from.y + (to.y - from.y) * m, from.z + (to.z - from.z) * m
	c.wash = out
end

function VenueColours.head(c: Colours, white: boolean, intentColor: Vec3?): Vec3
	local isWhite = if intentColor ~= nil then RaveShow.isWhite(intentColor) else white
	return if isWhite then c.palette.white else c.wash
end

function VenueColours.ray(c: Colours, role: ColourRole): Vec3
	return if c.lasersTakeAccent and RoomLights.isAccent(role) then c.accent else c.palette.white
end

return table.freeze(VenueColours)
