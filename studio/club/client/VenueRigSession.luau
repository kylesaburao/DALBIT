--!strict
-- The forward over RigStadium (a show rig's session for a rig with no ClubRig script, its header the contract): the same
-- start and the same Deps type. It holds no state and no logic.
--   VenueRigSession.start(deps) -> RigSession.Session    RigStadium.start
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueRigSession. Mirror of studio/club/client/VenueRigSession.luau.
local RigStadium = require("./RigStadium")

export type Deps = RigStadium.Deps

local VenueRigSession = {
	start = RigStadium.start,
}

return table.freeze(VenueRigSession)
