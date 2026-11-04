--!strict
-- The venue show sessions by show venue (brief 41 item 21, docs/detail-notes/show-control/venues.md section 4): each
-- venue's VenueShow session, so a client script outside the rig session (ClubBlastsWire, RoomBlasts' event source)
-- reads the session its venue's rig session runs, and nothing compiles a venue's show twice.
--   VenueShows.set(venueId, session)
--     the venue's session, set by the rig session that runs it as it starts (a later rig session of the same venue
--     takes the entry over)
--   VenueShows.clear(venueId, session) -> boolean
--     drops the venue's entry when it is session (the rig session's own, as it stops); false, the entry kept, when it
--     is another session's or none
--   VenueShows.of(venueId) -> Session?
--     the venue's session, nil while no rig session of the venue runs one (a dormant venue, a rig not streamed in)
-- State: the registry (venue id to session) is this module's one state. Its one writer is the rig session
-- (RaveRigSession: set at start, clear at stop); every other module only reads it through of. Pure Luau, no Roblox API.
-- Test: studio/club/tests/show/venue_wire.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueShows. Mirror of studio/club/client/VenueShows.luau.
local VenueShow = require("./VenueShow")

export type Session = VenueShow.Session

local VenueShows = {}

-- venue id to its session (the module's one state; see the header)
local registry: { [string]: Session } = {}

function VenueShows.set(venueId: string, session: Session)
	registry[venueId] = session
end

function VenueShows.clear(venueId: string, session: Session): boolean
	if registry[venueId] ~= session then
		return false
	end
	registry[venueId] = nil
	return true
end

function VenueShows.of(venueId: string): Session?
	return registry[venueId]
end

return table.freeze(VenueShows)
