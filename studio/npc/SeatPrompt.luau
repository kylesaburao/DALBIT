-- Sit on any seat (phase 5q): the rules SeatPrompts goes by, over seats as plain values (Occupant, Disabled, Parent,
-- ClassName, Position), so the offline tests drive them. Reservations are read from the shared Claims, the one table
-- Life and ClubLife write; a player sitting is never a claim (Claims' header).
--
--   SeatPrompt.eligible(inst)            -- whether inst takes a prompt: a Seat (a VehicleSeat or a Part named "Seat"
--                                        -- does not)
--   SeatPrompt.shown(seat, heading)      -- whether its prompt shows: no Occupant, not Disabled, in the place, free in
--                                        -- Claims, and no prompt-sit heading for it (heading: a set of seats, or nil)
--   SeatPrompt.within(from, to, limit)   -- whether two points (X, Y, Z) are at most limit apart
--   SeatPrompt.pathFree(path, humanoid, heading) -- whether a bench slide along path (SeatGroups.bench's, from the
--                                        -- open end to the seat) passes no one: every seat on it empty or humanoid's,
--                                        -- free in Claims and not heading's
-- Mirror of studio/npc/SeatPrompt.luau in the project folder.
local SeatPrompt = {}

-- the shared claims: by instance in the place, by path in the offline tests
local Claims = require(if script then script.Parent.Claims else "./Claims")

function SeatPrompt.eligible(inst): boolean
	return inst.ClassName == "Seat"
end

function SeatPrompt.shown(seat, heading: { [any]: any }?): boolean
	return seat.Occupant == nil
		and not seat.Disabled
		and seat.Parent ~= nil
		and Claims.owner(seat) == nil
		and not (heading and heading[seat])
end

function SeatPrompt.within(from, to, limit: number): boolean
	local dx, dy, dz = from.X - to.X, from.Y - to.Y, from.Z - to.Z
	return dx * dx + dy * dy + dz * dz <= limit * limit
end

function SeatPrompt.pathFree(path: { any }, humanoid: any, heading: { [any]: any }?): boolean
	for _, s in path do
		if (s.Occupant ~= nil and s.Occupant ~= humanoid) or Claims.owner(s) ~= nil or (heading and heading[s]) then
			return false
		end
	end
	return true
end

return SeatPrompt
