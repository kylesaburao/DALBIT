--!strict
-- The forward over RigClub and RigSession (ECLIPSE's one show rig session, their headers the contract): the same start, idle
-- and stop and the same Venue, Deps and Session types. It holds no state and no logic.
--   RaveRigSession.start(deps) -> Session    RigClub.start
--   RaveRigSession.idle() -> Session         RigSession.idle
--   RaveRigSession.stop(session)             RigSession.stop
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigSession. Mirror of studio/club/client/RaveRigSession.luau in the
-- project folder.
local RigClub = require("./RigClub")
local RigSession = require("./RigSession")

export type Venue = RigSession.Venue
export type Deps = RigClub.Deps
export type Session = RigSession.Session

local RaveRigSession = {
	start = RigClub.start,
	idle = RigSession.idle,
	stop = RigSession.stop,
}

return table.freeze(RaveRigSession)
