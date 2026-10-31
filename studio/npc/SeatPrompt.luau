-- Sit on any seat (phase 5q): the rules SeatPrompts goes by, over seats as plain values (Occupant, Disabled, Parent,
-- ClassName, Position), so the offline tests drive them. Reservations are read from the shared Claims, the one table
-- Life and ClubLife write; a player sitting is never a claim (Claims' header).
--
--   SeatPrompt.eligible(inst)            -- whether inst takes a prompt: a Seat (a VehicleSeat or a Part named "Seat"
--                                        -- does not)
--   SeatPrompt.shown(seat)               -- whether its prompt shows: no Occupant, not Disabled, in the place and free in
--                                        -- Claims (a prompt-sit's slide holds its seats there)
--   SeatPrompt.furniture(seat, boundaries) -- the seat's own furniture: its topmost Model ancestor (a chair's table
--                                        -- group, a booth, a stool row), stopping below a boundary (a set: the
--                                        -- roots, the Workspace) or any non-Model; the seat itself when its parent is
--                                        -- no Model
--   SeatPrompt.ignore(seat, bodies, boundaries) -- what a press's line of sight to the seat leaves out: bodies (a
--                                        -- list: every character and NPC folder) and the seat's furniture
--   SeatPrompt.within(from, to, limit)   -- whether two points (X, Y, Z) are at most limit apart
--   SeatPrompt.pathFree(path, humanoid)  -- whether a bench slide along path (SeatGroups.bench's, from the open end to
--                                        -- the seat) passes no one: every seat on it empty or humanoid's and free in
--                                        -- Claims
-- Mirror of studio/npc/SeatPrompt.luau in the project folder.
local SeatPrompt = {}

-- the shared claims: by instance in the place, by path in the offline tests
local Claims = require(if script then script.Parent.Claims else "./Claims")

function SeatPrompt.eligible(inst): boolean
	return inst.ClassName == "Seat"
end

function SeatPrompt.shown(seat): boolean
	return seat.Occupant == nil and not seat.Disabled and seat.Parent ~= nil and Claims.owner(seat) == nil
end

function SeatPrompt.furniture(seat, boundaries: { [any]: boolean })
	local node = seat
	while node.Parent and node.Parent.ClassName == "Model" and not boundaries[node.Parent] do
		node = node.Parent
	end
	return node
end

function SeatPrompt.ignore(seat, bodies: { any }, boundaries: { [any]: boolean }): { any }
	local out = table.clone(bodies)
	table.insert(out, SeatPrompt.furniture(seat, boundaries))
	return out
end

function SeatPrompt.within(from, to, limit: number): boolean
	local dx, dy, dz = from.X - to.X, from.Y - to.Y, from.Z - to.Z
	return dx * dx + dy * dy + dz * dz <= limit * limit
end

function SeatPrompt.pathFree(path: { any }, humanoid: any): boolean
	for _, s in path do
		if (s.Occupant ~= nil and s.Occupant ~= humanoid) or Claims.owner(s) ~= nil then
			return false
		end
	end
	return true
end

return SeatPrompt
