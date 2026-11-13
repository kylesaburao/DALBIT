-- Sit on any seat (phase 5q): the rules SeatPrompts goes by, over seats as plain values (Occupant, Disabled, Parent,
-- ClassName, Position), so the offline tests drive them. Reservations are read from the shared Claims, the one table
-- Life and ClubLife write; a player sitting is never a claim (Claims' header).
--
--   SeatPrompt.eligible(inst)            -- whether inst takes a prompt: a Seat (a VehicleSeat or a Part named "Seat"
--                                        -- does not)
--   SeatPrompt.shown(seat, open?)        -- whether its prompt shows: no Occupant, not Disabled, in the place and free in
--                                        -- Claims (a prompt-sit's slide holds its seats there), or held by an owner
--                                        -- open(owner) passes (SeatPrompts passes HostRules.isPlayerHold: a table held
--                                        -- for players, brief 29, still shows every player its Sit)
--   SeatPrompt.furniture(seat, boundaries) -- the seat's own furniture: its topmost Model ancestor (a chair's table
--                                        -- group, a booth, a stool row), stopping below a boundary (a set: the
--                                        -- roots, the Workspace) or any non-Model; the seat itself when its parent is
--                                        -- no Model
--   SeatPrompt.ignore(seat, bodies, boundaries) -- what a press's line of sight to the seat leaves out: bodies (a
--                                        -- list: every character and NPC folder) and the seat's furniture
--   SeatPrompt.within(from, to, limit)   -- whether two points (X, Y, Z) are at most limit apart
--   SeatPrompt.pathFree(path, humanoid, open?) -- whether a bench slide along path (SeatGroups.bench's, from the open
--                                        -- end to the seat) passes no one: every seat on it empty or humanoid's and
--                                        -- free in Claims, or held by an owner open(owner) passes (a player hold)
--   SeatPrompt.sitFrom(seat, bench, humanoid, open?) -- the seat a press sits humanoid on: the bench's from (its open end,
--                                        -- SeatGroups.bench's; a U booth's inner seat its group's end) when bench is
--                                        -- given and pathFree, to slide in from there; else seat itself
--   SeatPrompt.nearCall(point, calls, clear) -- whether a seat's prompt point is within clear (Kit.Seats.CallClear) of
--                                        -- any lift call prompt's point in calls (a list), so the call keeps its key
--   SeatPrompt.offered(seat, point, calls, clear, open?) -- whether a seat's prompt is enabled and a press on it is
--                                        -- taken: shown (with open), and its prompt point not nearCall
--   SeatPrompt.benchCfg(npc)             -- the bench slide's NpcWalk cfg: a copy of npc (Kit.Npc, so it carries every
--                                        -- field NpcWalk.approaches, NpcWalk.slide and SeatGroups.bench read) with an
--                                        -- empty FloorExclude
-- Mirror of studio/npc/SeatPrompt.luau in the project folder.
local SeatPrompt = {}

-- the shared claims: by instance in the place, by path in the offline tests
local Claims = require(if script then script.Parent.Claims else "./Claims")

function SeatPrompt.eligible(inst): boolean
	return inst.ClassName == "Seat"
end

function SeatPrompt.shown(seat, open: ((any) -> boolean)?): boolean
	local owner = Claims.owner(seat)
	return seat.Occupant == nil
		and not seat.Disabled
		and seat.Parent ~= nil
		and (owner == nil or (open ~= nil and open(owner)))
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

function SeatPrompt.pathFree(path: { any }, humanoid: any, open: ((any) -> boolean)?): boolean
	for _, s in path do
		local owner = Claims.owner(s)
		if (s.Occupant ~= nil and s.Occupant ~= humanoid) or (owner ~= nil and not (open ~= nil and open(owner))) then
			return false
		end
	end
	return true
end

function SeatPrompt.sitFrom(seat, bench, humanoid: any, open: ((any) -> boolean)?)
	if bench ~= nil and SeatPrompt.pathFree(bench.path, humanoid, open) then
		return bench.from
	end
	return seat
end

function SeatPrompt.nearCall(point, calls: { any }, clear: number): boolean
	for _, c in calls do
		if SeatPrompt.within(point, c, clear) then
			return true
		end
	end
	return false
end

function SeatPrompt.offered(seat, point, calls: { any }, clear: number, open: ((any) -> boolean)?): boolean
	return SeatPrompt.shown(seat, open) and not SeatPrompt.nearCall(point, calls, clear)
end

function SeatPrompt.benchCfg(npc: { [string]: any }): { [string]: any }
	local cfg = table.clone(npc)
	cfg.FloorExclude = {}
	return cfg
end

return SeatPrompt
