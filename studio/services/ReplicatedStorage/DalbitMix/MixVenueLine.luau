--!strict
-- MixVenueLine: the rules across the venues' DJ lines (brief 61 items 147 and 148; the user: one DJ line at a time across venues).
-- Pure Luau, no Roblox API; requires MixLineDisc, MixLineNames and MixVenueNames (types). Each venue's own line is MixLine's; this
-- decides only which venue a player's request goes to and what joining one line does to the others.
--   MixVenueLine.venueOf(order, holds, at) -> VenueId?   the venue a player's request goes to: the first venue in `order` (the
--       built venues, MixVenues' order) whose line holds the player (holds(id): queued, called up, on its decks or seated), else
--       the venue they stand in (`at`, when it is built), else the first venue: a request from outside every venue reaches it as
--       it always has (the hall's line refuses or drops it by its own rules). nil only with no venue built
--   MixVenueLine.join(target, others) -> Join   one DJ line at a time: joining `target`'s line is refused while the player holds a
--       turn at another venue (on its decks, MixLineDisc.onDecks, or seated there, a SeatPhase other than Off), the first such
--       venue in `others`' order named in `refusedBy`; else every other venue whose line has the player waiting or called up is
--       left first (`leave`, in order). others: each other venue's Status for the player
--   MixVenueLine.holds(status) -> boolean   the line holds the player: any line state, or a seat that is not Off
-- Types: Status, Join. ModuleScript at ReplicatedStorage.DalbitMix.MixVenueLine. Tested by tests/mix_venue_line.luau.
local MixLineDisc = require("./MixLineDisc")
local MixLineNames = require("./MixLineNames")
local MixVenueNames = require("./MixVenueNames")

type VenueId = MixVenueNames.VenueId
-- a player at one venue's line: their MixNames.LineState name (nil: a stranger) and their seat's MixLineNames.SeatPhase
export type Status = { venue: VenueId, state: string?, phase: string }
export type Join = { refusedBy: VenueId?, leave: { VenueId } }

local Off = MixLineNames.SeatPhase.Off

local MixVenueLine = {}

function MixVenueLine.holds(status: Status): boolean
	return status.state ~= nil or status.phase ~= Off
end

function MixVenueLine.venueOf(order: { VenueId }, holds: (venue: VenueId) -> boolean, at: VenueId?): VenueId?
	for _, venue in order do
		if holds(venue) then
			return venue
		end
	end
	if at ~= nil and table.find(order, at) ~= nil then
		return at
	end
	return order[1]
end

function MixVenueLine.join(target: VenueId, others: { Status }): Join
	local leave: { VenueId } = {}
	for _, status in others do
		if status.venue ~= target then
			if MixLineDisc.onDecks(status.state) or status.phase ~= Off then
				return { refusedBy = status.venue, leave = {} }
			end
			if status.state ~= nil then
				table.insert(leave, status.venue)
			end
		end
	end
	return { refusedBy = nil, leave = leave }
end

return table.freeze(MixVenueLine)
