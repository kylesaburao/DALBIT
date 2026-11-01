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
--   DropRules.promptText(word, name) -> string          the TAKE prompt's action: the word, a space, the item's name in
--       capitals (TAKE SOMAEK, answer 48); the word alone when the name is empty
--   DropRules.tableAt(tops, reach, band) -> key?       the table a point is at (a spill's, answers 50, 133): of the table
--       tops whose flat extent lies within `reach` of the point and whose top lies within `band` above or below it, the
--       nearest (a tie to the lower key); nil when none. Each Top is the point in that top's own frame (dx, dy, dz from
--       its centre, y up) and the top's width and depth
-- Types: Drop, Top.
-- Values: Kit.Food.Tools.DropMax (max), DropSeconds (seconds), Max (take's max), TakeWord (word), TableBand (band);
-- Kit.Food.Eat.Reach (reach).
-- ModuleScript at ReplicatedStorage.DalbitFood.DropRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/DropRules.luau.

local Hand = require("./Hand")
local ToolRules = require("./ToolRules")

local DropRules = {}

-- one dropped item: its id and the server time it was dropped
export type Drop = { id: string, at: number }

-- a table top as a point sees it: the point in the top's frame and the top's width (x) and depth (z)
export type Top = { key: string, dx: number, dy: number, dz: number, sizeX: number, sizeZ: number }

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

function DropRules.promptText(word: string, name: string): string
	if name == "" then
		return word
	end
	return word .. " " .. string.upper(name)
end

-- the flat distance from a point to a top's rectangle: 0 inside it
local function gap(top: Top): number
	local x = math.max(math.abs(top.dx) - top.sizeX / 2, 0)
	local z = math.max(math.abs(top.dz) - top.sizeZ / 2, 0)
	return math.sqrt(x * x + z * z)
end

function DropRules.tableAt(tops: { Top }, reach: number, band: number): string?
	local best: string?, bestGap = nil, math.huge
	for _, top in tops do
		local g = gap(top)
		local nearer = g < bestGap or (g == bestGap and best ~= nil and top.key < best)
		if g <= reach and math.abs(top.dy) <= band and nearer then
			best, bestGap = top.key, g
		end
	end
	return best
end

return table.freeze(DropRules)
