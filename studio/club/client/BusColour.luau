--!strict
-- The rave bus's colour roles (RaveBuses' ROLE) as a venue's colours, and the bus's wash between two of them: the one
-- rule every rig that reads a bus shares (ClubRigHook for ECLIPSE, VenueColours for a rig with no ClubRig script).
-- RoomRoles goes the other way (the room composer's roles named as the bus's). Pure Luau, no Roblox API and no state: the
-- colour type, the venue's colours and the blend are the caller's.
--   BusColour.pick(roles, role, white, blue, accent, own) -> (colour?, known)
--     role as one of the venue's colours: roles.White white, roles.Blue blue, roles.Accent accent, roles.Wash own (the
--     venue's own wash: ECLIPSE's room wash; a rig with no wash of its own passes its accent). A given colour that is nil
--     is nil, known. A role that names none of them is nil, not known; the caller warns
--   BusColour.wash(roles, wash, white, blue, accent, own, blend) -> (colour?, unknownFrom?, unknownTo?)
--     the bus's wash (from role, to role, mix): blend(from's colour, to's colour, mix held to 0..1), both ends picked as
--     pick does. nil when either end has no colour; unknownFrom and unknownTo each the end's role when it names none
--     (both ends are always picked, so both are reported), for the caller's warning
-- Allocation: none of its own (blend's is the caller's). Test: studio/club/tests/show/bus_colour.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.BusColour. Mirror of studio/club/client/BusColour.luau.
local RaveBuses = require("./RaveBuses")

type Roles = RaveBuses.Roles

local BusColour = {}

function BusColour.pick<T>(roles: Roles, role: string, white: T?, blue: T?, accent: T?, own: T?): (T?, boolean)
	if role == roles.White then
		return white, true
	elseif role == roles.Blue then
		return blue, true
	elseif role == roles.Accent then
		return accent, true
	elseif role == roles.Wash then
		return own, true
	end
	return nil, false
end

function BusColour.wash<T>(
	roles: Roles,
	wash: RaveBuses.Wash,
	white: T?,
	blue: T?,
	accent: T?,
	own: T?,
	blend: (from: T, to: T, mix: number) -> T
): (T?, string?, string?)
	local from, fromKnown = BusColour.pick(roles, wash.from, white, blue, accent, own)
	local to, toKnown = BusColour.pick(roles, wash.to, white, blue, accent, own)
	local unknownFrom = if fromKnown then nil else wash.from
	local unknownTo = if toKnown then nil else wash.to
	if from == nil or to == nil then
		return nil, unknownFrom, unknownTo
	end
	return blend(from, to, math.clamp(wash.mix, 0, 1)), unknownFrom, unknownTo
end

return table.freeze(BusColour)
