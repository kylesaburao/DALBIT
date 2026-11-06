--!strict
-- The forward over RigClub (ECLIPSE's one show rig session, its header the contract): the same start, idle and stop and
-- the same Venue, Deps and Session types, for RaveRig's runner and VenueRigSession. It holds no state and no logic.
--   RaveRigSession.start(deps) -> Session    RigClub.start
--   RaveRigSession.idle() -> Session         RigClub.idle
--   RaveRigSession.stop(session)             RigClub.stop
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigSession. Mirror of studio/club/client/RaveRigSession.luau in the
-- project folder.
local RigClub = require("./RigClub")

export type Venue = RigClub.Venue
export type Deps = RigClub.Deps
export type Session = RigClub.Session

local RaveRigSession = {
	start = RigClub.start,
	idle = RigClub.idle,
	stop = RigClub.stop,
}

return table.freeze(RaveRigSession)
