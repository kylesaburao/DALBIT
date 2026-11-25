--!strict
-- CoordVenueSites: the sites hook a venue's CoordVenue takes (CoordVenue.Deps.sites; brief 85 items 2 and 5): the venue's
-- CoordSites over the laser rig's emitters, ECLIPSE's from the house Plan and the heads' manifest, the stadium's from its
-- SeoulShowPlan rows, the manifest and the main DJ set's front (LaserVenueInput.stageFront).
--   CoordVenueSites.hook(venueId, eclipseId, stadiumId, plan, manifest, warn) -> Hook?
--     the hook for the venue venueId, ECLIPSE when it is eclipseId and the stadium when stadiumId (Kit.ShowVenues' Ids); nil for a venue with no sites (warned), or a stadium plan with no main
--     DJ set (LaserVenueInput.stageFront warns)
--   Hook = (emitters) -> Outcome<CoordSites.VenueSites>
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_sites.luau (CoordSites itself).
-- ModuleScript at ReplicatedStorage.DalbitClub.CoordVenueSites. Mirror of studio/club/client/CoordVenueSites.luau.
local CoordSites = require("./Show/Coord/CoordSites")
local LaserVenueInput = require("./Show/Laser/LaserVenueInput")
local RigTypes = require("./RigTypes")
local ShowTypes = require("./Show/ShowTypes")

export type Hook = (emitters: { RigTypes.Emitter }) -> ShowTypes.Outcome<CoordSites.VenueSites>

local NO_SITES = "the venue has no fixture sites; its layers are addressed as one group of all"

local CoordVenueSites = {}

function CoordVenueSites.hook(
	venueId: string,
	eclipseId: string,
	stadiumId: string,
	plan: any,
	manifest: ShowTypes.Manifest,
	warn: (message: string) -> ()
): Hook?
	if venueId == eclipseId then
		return function(emitters)
			return CoordSites.eclipse(plan, emitters, manifest)
		end
	end
	if venueId == stadiumId then
		local front = LaserVenueInput.stageFront(plan, warn)
		if front == nil then
			return nil
		end
		return function(emitters)
			return CoordSites.stadium(plan, emitters, manifest, front)
		end
	end
	warn("CoordVenueSites: " .. NO_SITES .. " (" .. venueId .. ")")
	return nil
end

return table.freeze(CoordVenueSites)
