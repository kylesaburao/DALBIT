--!strict
-- The room composer's colour roles as the bus's (brief 41 item 20): a Show/RoomTypes.ColourRole, which the room's
-- families (RoomHaze, RoomWash) sample, named as one of the bus's colour roles (RaveBus's header: ROLE), which ClubRig
-- maps to its own colours. Pure Luau, no Roblox API and no Kit; no state.
--   RoomRoles.of(roles, role) -> string
--     roles' name for role: base Wash, accent Accent, impact_white White, ambient Blue
-- Test: studio/club/tests/show/room_strobewash.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RoomRoles. Mirror of studio/club/client/RoomRoles.luau.
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")
local RaveBuses = require("./RaveBuses")

type ColourRole = RoomTypes.ColourRole

-- the colour roles, typed as their union
local COLOUR: { Base: ColourRole, Accent: ColourRole, ImpactWhite: ColourRole, Ambient: ColourRole } =
	RoomNames.ColourRole

local RoomRoles = {}

function RoomRoles.of(roles: RaveBuses.Roles, role: ColourRole): string
	if role == COLOUR.Accent then
		return roles.Accent
	elseif role == COLOUR.ImpactWhite then
		return roles.White
	elseif role == COLOUR.Ambient then
		return roles.Blue
	end
	return roles.Wash
end

return table.freeze(RoomRoles)
