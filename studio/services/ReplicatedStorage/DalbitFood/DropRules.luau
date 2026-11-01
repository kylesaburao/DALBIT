--!strict
-- The dropped food and drink items' rules (brief 37): how many one player may have lying around, when one is tidied
-- away, and whether a TAKE succeeds. Pure Luau with no Roblox API and no clock: the caller passes the time and the
-- limits (Kit.Food.Tools), so the server's drop code and the offline tests share one set of rules.
--
--   DropRules.add(drops, drop, max) -> kept, removed   a player's drops with one more: at most `max` (answer 67), the
--       oldest removed first; both lists oldest first, the inputs untouched
--   DropRules.isExpired(drop, now, seconds) -> boolean  a drop left alone `seconds` or longer is tidied away (answer 12)
--   DropRules.expired(drops, now, seconds) -> { Drop }  every drop of the list that has expired, in the list's order
--   DropRules.take(count, max) -> ok, reason?           a TAKE beside `count` carried tools: refused HandsFull at max
--       (answer 60); the prompt still shows, so the refusal is the HANDS FULL toast (ToolRules.mayTake)
-- Types: Drop.
-- Values: Kit.Food.Tools.DropMax (max), DropSeconds (seconds), Max (take's max).
-- ModuleScript at ReplicatedStorage.DalbitFood.DropRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/DropRules.luau.

local Hand = require("./Hand")
local ToolRules = require("./ToolRules")

local DropRules = {}

-- one dropped item: its id and the server time it was dropped
export type Drop = { id: string, at: number }

local function oldestFirst(a: Drop, b: Drop): boolean
	return a.at < b.at
end

function DropRules.add(drops: { Drop }, drop: Drop, max: number): ({ Drop }, { Drop })
	local all = table.clone(drops)
	table.insert(all, drop)
	table.sort(all, oldestFirst)
	local over = #all - math.max(max, 0)
	local removed: { Drop } = {}
	local kept: { Drop } = {}
	for i, d in all do
		if i <= over then
			table.insert(removed, d)
		else
			table.insert(kept, d)
		end
	end
	return kept, removed
end

function DropRules.isExpired(drop: Drop, now: number, seconds: number): boolean
	return now - drop.at >= seconds
end

function DropRules.expired(drops: { Drop }, now: number, seconds: number): { Drop }
	local out: { Drop } = {}
	for _, d in drops do
		if DropRules.isExpired(d, now, seconds) then
			table.insert(out, d)
		end
	end
	return out
end

function DropRules.take(count: number, max: number): (boolean, Hand.Reason?)
	return ToolRules.mayTake(count, max)
end

return table.freeze(DropRules)
