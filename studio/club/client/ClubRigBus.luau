--!strict
-- ECLIPSE's light rig: the one seam where ClubRig finds the rave bus it renders (RaveBus, README "ECLIPSE rave"), so
-- the bus a rig reads can change here without touching Build.
--   ClubRigBus.of(rig) -> Bus  -- the bus of the rig model rig's venue (docs/detail-notes/show-control/venues.md
--                              -- section 4): RaveBuses.of its VenueNames.Attr.Venue, nil read as VenueNames.Default
--                              -- (ECLIPSE's bus, ClubRave.bus); a venue attribute that isn't a string warns and reads
--                              -- a bus of the rig's own that no RaveRig session writes (ClubRig's own show)
-- ClubRig reads it once at start, so a rig's venue is the one it carries when its script starts.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigBus. Mirror of studio/club/client/ClubRigBus.luau in the project
-- folder.
local ClubRave = require("./ClubRave")
local RaveBuses = require("./RaveBuses")
local VenueNames = require("./VenueNames")

export type Bus = ClubRave.Bus

local MODULE = "ClubRigBus"

local ClubRigBus = {}

function ClubRigBus.of(rig: Instance): Bus
	local venue = rig:GetAttribute(VenueNames.Attr.Venue)
	if venue == nil then
		return RaveBuses.of(VenueNames.Default)
	end
	if type(venue) ~= "string" then
		warn(
			string.format(
				"%s: %s's %s is a %s, not a venue id; it keeps its own show",
				MODULE,
				rig:GetFullName(),
				VenueNames.Attr.Venue,
				typeof(venue)
			)
		)
		return RaveBuses.new()
	end
	return RaveBuses.of(venue)
end

return table.freeze(ClubRigBus)
