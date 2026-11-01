--!strict
-- The host desk's friend answers (HostDesk's friends: whether two players are friends, asked of Roblox in the
-- background): one entry per pair of players in the server, so a pair is asked again only after a no and a retry
-- gap, and a player's pairs go when they leave. Pure: the time and the answer are passed in; HostDesk asks.
--
--   FriendCache.new()                          -- an empty cache (FriendCache.Cache)
--   FriendCache.read(cache, a, b, now, retry)  -- the pair's answer so far (false until a yes), and whether to ask now:
--                                              -- none asked yet, or a no older than retry seconds, and none being
--                                              -- asked; asking marks the pair asked
--   FriendCache.answer(cache, a, b, yes, now)  -- the asked pair's answer; dropped when the pair was forgotten meanwhile
--   FriendCache.forget(cache, id)              -- every pair with player id in it (they left); the number dropped
-- a and b are UserIds, in either order.
local FriendCache = {}

-- a pair's entry: its UserIds (lo < hi), its answer, when it was had, and whether an ask is out
export type Entry = { lo: number, hi: number, value: boolean, at: number, asking: boolean }
export type Cache = { [string]: Entry }

-- the key's separator between a pair's UserIds
local SEP = "|"

local function keyOf(a: number, b: number): (string, number, number)
	local lo, hi = math.min(a, b), math.max(a, b)
	return lo .. SEP .. hi, lo, hi
end

function FriendCache.new(): Cache
	return {}
end

function FriendCache.read(cache: Cache, a: number, b: number, now: number, retry: number): (boolean, boolean)
	local k, lo, hi = keyOf(a, b)
	local c = cache[k]
	if c ~= nil and (c.value or c.asking or now - c.at < retry) then
		return c.value, false
	end
	cache[k] = { lo = lo, hi = hi, value = false, at = now, asking = true }
	return false, true
end

function FriendCache.answer(cache: Cache, a: number, b: number, yes: boolean, now: number)
	local k, lo, hi = keyOf(a, b)
	if cache[k] ~= nil then
		cache[k] = { lo = lo, hi = hi, value = yes, at = now, asking = false }
	end
end

function FriendCache.forget(cache: Cache, id: number): number
	local dropped = 0
	-- clearing a field during the traversal is allowed (no field is added)
	for k, c in cache do
		if c.lo == id or c.hi == id then
			cache[k] = nil
			dropped += 1
		end
	end
	return dropped
end

return table.freeze(FriendCache)
