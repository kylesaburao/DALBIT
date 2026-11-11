--!strict
-- GoalsFriends: whether any of the other players at a table is the diner's friend (WITH FRIENDS), and the friendship
-- check itself. Pure Luau, no Roblox API: FriendCache (studio/npc), the clock and the Roblox ask are passed in.
-- ModuleScript at ServerScriptService.DalbitGoals.GoalsFriends.
--
--   GoalsFriends.anyFriend(others, isFriend, say) -> boolean   true when isFriend answers true for one of the others, asked
--                                  in order and stopping at the first yes. A check that raises counts as no for that one and
--                                  is said once, so a lookup outage pays nothing and never raises here
--   GoalsFriends.checker(cache, friendCache, deps) -> (a, b) -> boolean   a friendship check that may yield: the pair's
--                                  cached answer, else one ask (deps.ask, in a pcall, may yield) answered into the cache. A
--                                  check for a pair whose ask is out waits for it and shares its answer (two diners' meals
--                                  ending together), so no meal is lost to the cache's "asking" state. A failed ask answers
--                                  no (asked again after deps.retry seconds) and raises to its own caller only
--   GoalsFriends.reasons           the warning reasons
-- Types: Asker, Deps (idOf: a player's UserId).
local GoalsFriends = {}

GoalsFriends.reasons = table.freeze({ Check = "GoalsFriends.check" })

local PAIR_SEPARATOR = "|"

function GoalsFriends.anyFriend<W>(
	others: { W },
	isFriend: (other: W) -> boolean,
	say: (reason: string, message: string) -> ()
): boolean
	for _, other in others do
		local ok, yes = pcall(isFriend, other)
		if not ok then
			say(
				GoalsFriends.reasons.Check,
				"DalbitGoals.GoalsFriends: a friendship check failed, WITH FRIENDS pays nothing for that player"
			)
		elseif yes == true then
			return true
		end
	end
	return false
end

export type Asker<C> = {
	read: (cache: C, a: number, b: number, now: number, retry: number) -> (boolean, boolean),
	answer: (cache: C, a: number, b: number, yes: boolean, now: number) -> (),
}
export type Deps<W> = { ask: (a: W, b: W) -> boolean, idOf: (who: W) -> number, now: () -> number, retry: number }

function GoalsFriends.checker<C, W>(cache: C, friendCache: Asker<C>, deps: Deps<W>): (a: W, b: W) -> boolean
	local waiting: { [string]: { thread } } = {}
	return function(a: W, b: W): boolean
		local idA, idB = deps.idOf(a), deps.idOf(b)
		local pair = math.min(idA, idB) .. PAIR_SEPARATOR .. math.max(idA, idB)
		local value, ask = friendCache.read(cache, idA, idB, deps.now(), deps.retry)
		if ask then
			waiting[pair] = {}
			local ok, yes = pcall(deps.ask, a, b)
			local result = ok and yes == true
			friendCache.answer(cache, idA, idB, result, deps.now())
			local threads = waiting[pair]
			waiting[pair] = nil
			for _, thread in threads do
				coroutine.resume(thread, result)
			end
			if not ok then
				error(yes, 0)
			end
			return result
		end
		local others = waiting[pair]
		if not value and others ~= nil then
			table.insert(others, coroutine.running())
			return coroutine.yield() == true
		end
		return value
	end
end

return table.freeze(GoalsFriends)
