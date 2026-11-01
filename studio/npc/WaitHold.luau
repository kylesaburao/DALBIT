--!strict
-- When a leaving party starts its gather in its floor's lift hall (LifeLeave), as a pure rule over counts, so the
-- offline tests drive it. No Roblox API.
--
--   WaitHold.ready(free, n, total, waited, hold) -> boolean -- whether a party of n gathers now: the hall has a free
--                         -- waiting spot for each guest (free of its total spots; a party larger than the hall needs
--                         -- them all), or it has waited hold seconds (Kit.Npc.Waiting.Hold) and gathers on what is free
--
-- The hall's spots are few (one row flanking each lift door, out of the middle walking line: ten on 151, eleven on 150);
-- a party ahead holds its spots until its lift comes, so two parties leaving at once would leave the second's last
-- guests standing at their table while the rest gather. It stays there, seated, until there is room.
-- Mirror of studio/npc/WaitHold.luau in the project folder.
local WaitHold = {}

function WaitHold.ready(free: number, n: number, total: number, waited: number, hold: number): boolean
	return free >= math.min(n, total) or waited >= hold
end

return table.freeze(WaitHold)
