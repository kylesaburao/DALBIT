--!strict
-- MixVenuePresence: the one venue each player is in, computed once per tick for every venue's DJ line (brief 61 items 147 and 148:
-- only players in a venue vote on its DJ, are invited back to back there and stay in its line). Pure Luau, no Roblox API; requires
-- MixVenueNames (types). MixVenueProbe is the glue that tests a player against each venue (the hall by its music rooms, a show venue
-- by its show plan's zone); this module keeps the answer and says when it changes.
--   MixVenuePresence.venueAt(order, inside) -> VenueId?   the first venue in `order` (the built venues, MixVenues' order) whose
--       test holds (inside(venue)), nil in none
--   MixVenuePresence.new() -> Presence<P>   the players' venues, keyed by P (a Player at run time):
--     set(player, venue)   this tick's venue (nil: in none); when it differs from the last, every listener hears
--                          changed(player, from, to) once, so leaving a music area is one event (from ~= nil), however the player
--                          left and whichever venue it was; a stay fires nothing
--     of(player) -> VenueId?   the venue last set
--     forget(player)       a player who left the server: dropped without an event (their seat ends as SeatEnd.Left on its own)
--     connect(changed) -> () -> ()   adds a listener; the call returned removes it
-- Types: Presence, Changed. ModuleScript at ServerScriptService.DalbitMix.MixVenuePresence. Tested by
-- tests/mix_venue_presence.luau.
local MixVenueNames = require("../../ReplicatedStorage/DalbitMix/MixVenueNames")

type VenueId = MixVenueNames.VenueId
export type Changed<P> = (player: P, from: VenueId?, to: VenueId?) -> ()
export type Presence<P> = {
	set: (player: P, venue: VenueId?) -> (),
	of: (player: P) -> VenueId?,
	forget: (player: P) -> (),
	connect: (changed: Changed<P>) -> () -> (),
}

local MixVenuePresence = {}

function MixVenuePresence.venueAt(order: { VenueId }, inside: (venue: VenueId) -> boolean): VenueId?
	for _, venue in order do
		if inside(venue) then
			return venue
		end
	end
	return nil
end

function MixVenuePresence.new<P>(): Presence<P>
	local venues: { [P]: VenueId } = {}
	local listeners: { Changed<P> } = {}
	return {
		set = function(player: P, venue: VenueId?)
			local from = venues[player]
			if from == venue then
				return
			end
			if venue ~= nil then
				venues[player] = venue
			else
				venues[player] = nil
			end
			for _, changed in table.clone(listeners) do
				changed(player, from, venue)
			end
		end,
		of = function(player: P): VenueId?
			return venues[player]
		end,
		forget = function(player: P)
			venues[player] = nil
		end,
		connect = function(changed: Changed<P>): () -> ()
			table.insert(listeners, changed)
			return function()
				local index = table.find(listeners, changed)
				if index ~= nil then
					table.remove(listeners, index)
				end
			end
		end,
	}
end

return table.freeze(MixVenuePresence)
