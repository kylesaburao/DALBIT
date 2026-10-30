-- What a seat's fixed surroundings give, found once (NpcWalk.floorBy's floor points): one table per server, as Claims
-- is, so the house's NPCs, ClubLife's and the pedestrians share it. Pure Luau: no Roblox API, so it runs in the offline
-- tests.
--
-- A value is kept per seat, per cfg (a caller's values table) and per key (one offset's text), nil included. A seat's
-- values hold while its CFrame and Size are what they were when the first of them was found; once either differs they
-- are all found again. Seats are weak keys, so a swapped-out Building's seats go with it; its replacement's seats are
-- new instances, found afresh, with nothing to clear.
--
--   SeatMemo.new()                           -- an empty memo
--   SeatMemo.get(memo, seat, cfg, key, find) -- find()'s value for seat, cfg and key: found on the first call and again
--                                            -- after seat moved or was resized, kept otherwise; second result true
--                                            -- when it was kept
-- Mirror of studio/npc/SeatMemo.luau in the project folder.
local SeatMemo = {}

local WEAK = { __mode = "k" }

-- the stand-in for a kept nil
local NONE = false

function SeatMemo.new()
	return setmetatable({}, WEAK)
end

function SeatMemo.get(memo, seat, cfg, key, find)
	local cf, size = seat.CFrame, seat.Size
	local entry = memo[seat]
	if not entry or entry.cf ~= cf or entry.size ~= size then
		entry = { cf = cf, size = size, byCfg = setmetatable({}, WEAK) }
		memo[seat] = entry
	end
	local values = entry.byCfg[cfg]
	if not values then
		values = {}
		entry.byCfg[cfg] = values
	end
	local v = values[key]
	if v ~= nil then
		if v == NONE then
			return nil, true
		end
		return v, true
	end
	v = find()
	values[key] = if v == nil then NONE else v
	return v, false
end

return SeatMemo
