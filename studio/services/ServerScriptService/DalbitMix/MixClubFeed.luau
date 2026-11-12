--!strict
-- MixClubFeed: ECLIPSE's DJ line feed on the server (brief 61 items 146.3 and 192.2): the line is closed (paused, still joinable)
-- while the club's event is on or a guest set is on, read off the club event's folder (ServerStorage.<Kit.ClubLife.Event.folder>)
-- by its owners' names: Kit.ClubLife.Event.event (the staff's event mode, which ClubLife reads) and GuestSetFlag.Attr (ClubLife's
-- guest set). Pure Luau, no Roblox API: the folder's attribute reader comes in, so the offline test
-- (tests/mix_line_venue.luau) drives it. Mix.server's closedFeeds entry for ECLIPSE is its one caller. Owns no module state.
--   MixClubFeed.closed(get, names) -> boolean
--       get: the folder's attribute reader, nil while the folder is missing (ClubLife is not running: open); names: the two
--       attributes' names, guest nil when DalbitClub's GuestSetFlag was not found (a guest set then never closes the line). True
--       when either attribute is true; a missing attribute is off. Nothing else is read, so Hina missing from the booth closes
--       nothing
-- Types: Get, Names.
local MixClubFeed = {}

export type Get = (name: string) -> unknown
export type Names = { event: string, guest: string? }

function MixClubFeed.closed(get: Get?, names: Names): boolean
	if get == nil then
		return false
	end
	local guest = names.guest
	return get(names.event) == true or (guest ~= nil and get(guest) == true)
end

return table.freeze(MixClubFeed)
