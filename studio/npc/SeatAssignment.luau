--!strict
-- A table assignment while its party walks. HostDesk's reservation may postdate the physical claims.
-- taken checks the whole group (including joined tables). current guards a seat want across yields.
-- release hands seats directly to active bookings after the party's wants have been cancelled.
-- python3 studio/gates/luau_bundle.py studio/npc/tests/hostdesk_runtime.luau studio/npc/HostDesk.luau
local Claims = require("./Claims")
local Machine = require("./Machine")
local Seating = require("./Seating")

type Booking = (any) -> any
local SeatAssignment = {}

function SeatAssignment.taken(party: any, booking: Booking?): boolean
	local seats = nil
	for _, seat in party.group.seats do
		if Claims.owner(seat) ~= party or (booking and booking(seat) ~= nil) then
			return true
		end
		if seat.Occupant ~= nil then
			seats = seats or {}
			table.insert(seats, { occupant = seat.Occupant, owner = party })
		end
	end
	if not seats then
		return false
	end
	local mine = {}
	for _, member in party.members do
		if member.npc then
			mine[member.npc.humanoid] = true
		end
	end
	return Seating.taken(seats, party, function(h: any)
		return mine[h] == true
	end)
end

function SeatAssignment.current(member: any, want: any, booking: Booking?): boolean
	local party = member.party
	if member.want ~= want or member.dead or Claims.owner(want.seat) ~= party then
		return false
	end
	if Machine.seated(party) then
		return true
	end
	if party.state ~= Machine.STATE.ToSeats or party.group == nil or want.epoch ~= party.epoch then
		return false
	end
	return not SeatAssignment.taken(party, booking)
end

function SeatAssignment.release(party: any, booking: Booking?)
	local successors = {}
	if booking then
		for _, seat in party.group.seats do
			successors[seat] = booking(seat)
		end
	end
	Claims.releaseAll(party, successors)
end

return table.freeze(SeatAssignment)
