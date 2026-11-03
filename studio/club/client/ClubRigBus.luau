--!strict
-- ECLIPSE's light rig: the one seam where ClubRig finds the rave bus it renders (RaveBus, README "ECLIPSE rave"), so
-- the bus a rig reads can change here without touching Build.
--   ClubRigBus.of(rig) -> Bus  -- the bus for the rig model rig: ClubRave.bus, the club's one bus, for every rig
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigBus. Mirror of studio/club/client/ClubRigBus.luau in the project
-- folder.
local ClubRave = require("./ClubRave")

export type Bus = ClubRave.Bus

local ClubRigBus = {}

function ClubRigBus.of(_rig: Instance): Bus
	return ClubRave.bus
end

return table.freeze(ClubRigBus)
