--!strict
-- A leaving party's lift-car spots keyed by member (pure; LifeLeave). callLift gives the member at index k the
-- ticket's spot k; the member list is compacted as members are pruned, so a later reader must find a member's spot
-- through the member, never through its present index.
--
--   BoardSpots.assign(members, spots) -- { [member] = spot } for the members that have a spot, by their positions now
-- Mirror of studio/npc/BoardSpots.luau in the project folder.
local BoardSpots = {}

function BoardSpots.assign<M, S>(members: { M }, spots: { S }): { [M]: S }
	local out: { [M]: S } = {}
	for k, m in members do
		local spot = spots[k]
		if spot ~= nil then
			out[m] = spot
		end
	end
	return out
end

return BoardSpots
