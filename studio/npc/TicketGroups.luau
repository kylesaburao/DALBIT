--!strict
-- Keeping LifeState's ticketGroup (a player's ticket id -> its table's seat group) to the tickets the kitchen still
-- holds: a ticket that leaves the kitchen without a delivery (Kitchen.drop, a player's meal closed) takes its entry
-- with it. LifeFood.kitchenStep prunes after each kitchen update. Pure: the kitchen's tickets are passed in.
--
--   TicketGroups.prune(groups, tickets) -- drop each entry of groups (ticket id -> anything) whose id is no ticket's in
--                                       -- tickets (records with an id); the number dropped
local TicketGroups = {}

function TicketGroups.prune<G>(groups: { [number]: G }, tickets: { { id: number } }): number
	local live: { [number]: boolean } = {}
	for _, t in tickets do
		live[t.id] = true
	end
	local dropped = 0
	-- clearing a field during the traversal is allowed (no field is added)
	for id in groups do
		if live[id] == nil then
			groups[id] = nil
			dropped += 1
		end
	end
	return dropped
end

return table.freeze(TicketGroups)
