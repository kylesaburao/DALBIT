--!strict
-- The servers' tidy (brief 37 answers 29 and 81): which table an idle server goes to for the empty glasses and cups
-- left there, and the collection once it acts. Pure Luau, no Roblox API and no Kit, so the offline tests drive it
-- (studio/npc/tests/tidyrules.luau); LifeTidy is its runtime.
--
-- An entry is one empty vessel: the item (the runtime's TableItems Configuration), the key of the table or place it
-- sits at, and where it is (the runtime reads its Pivot attribute's position). Entries group by key, so one trip
-- collects every vessel at that table.
--
--   TidyRules.entry(item, key, at?) -> (Entry?, why?)  -- the vessel's entry from its key attribute's value (any type)
--                                                      -- and its place (nil when its Pivot is missing or not a
--                                                      -- CFrame); nil and WHY.NoKey when key is not a string, nil and
--                                                      -- WHY.NoPivot when at is nil (the vessel is left out)
--   TidyRules.group(entries) -> { [key]: { Entry } }   -- the entries by key, each list in the order given
--   TidyRules.nearest(groups, from, skip) -> key?      -- the key whose nearest entry is closest to from (straight
--                                                      -- distance), passing over the keys skip(key) is true for (one
--                                                      -- already claimed, or out of the server's reach); a tie goes to
--                                                      -- the key first in string order; nil when none is left
--   TidyRules.stale(open, groups) -> { key }           -- of the keys with an open job (open), those with no entry left,
--                                                      -- in the order given: their jobs are dropped
--   TidyRules.collect(items, collect?) -> Outcome      -- collect(item) for every item: removed counts the true answers,
--                                                      -- skipped the false ones (gone or already taken) and the
--                                                      -- errors; why is WHY.NoCollect with no collect (nothing is
--                                                      -- tried), WHY.Failed when any call errored (err its message)
--   TidyRules.WHY                                      -- the reasons, by name
-- Mirror of studio/npc/TidyRules.luau in the project folder.
local TidyRules = {}

export type Point = { x: number, y: number, z: number }
export type Entry<T> = { item: T, key: string, at: Point }
export type Outcome = { removed: number, skipped: number, why: string?, err: string? }

TidyRules.WHY = table.freeze({ NoCollect = "NoCollect", Failed = "Failed", NoKey = "NoKey", NoPivot = "NoPivot" })

function TidyRules.entry<T>(item: T, key: unknown, at: Point?): (Entry<T>?, string?)
	if type(key) ~= "string" then
		return nil, TidyRules.WHY.NoKey
	end
	if at == nil then
		return nil, TidyRules.WHY.NoPivot
	end
	return { item = item, key = key, at = at }, nil
end

function TidyRules.group<T>(entries: { Entry<T> }): { [string]: { Entry<T> } }
	local out: { [string]: { Entry<T> } } = {}
	for _, e in entries do
		local list = out[e.key]
		if list == nil then
			list = {}
			out[e.key] = list
		end
		table.insert(list, e)
	end
	return out
end

local function distance(a: Point, b: Point): number
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function TidyRules.nearest<T>(groups: { [string]: { Entry<T> } }, from: Point, skip: (string) -> boolean): string?
	local best: string? = nil
	local bestD = math.huge
	for key, list in groups do
		if not skip(key) then
			for _, e in list do
				local d = distance(e.at, from)
				if d < bestD or (d == bestD and best ~= nil and key < best) then
					best, bestD = key, d
				end
			end
		end
	end
	return best
end

function TidyRules.stale<T>(open: { string }, groups: { [string]: { Entry<T> } }): { string }
	local out: { string } = {}
	for _, key in open do
		if groups[key] == nil then
			table.insert(out, key)
		end
	end
	return out
end

function TidyRules.collect<T>(items: { T }, collect: ((T) -> boolean)?): Outcome
	if collect == nil then
		return { removed = 0, skipped = #items, why = TidyRules.WHY.NoCollect }
	end
	local out: Outcome = { removed = 0, skipped = 0 }
	for _, item in items do
		local ok, got = pcall(collect, item)
		if ok and got == true then
			out.removed += 1
		else
			out.skipped += 1
			if not ok then
				out.why, out.err = TidyRules.WHY.Failed, tostring(got)
			end
		end
	end
	return out
end

return table.freeze(TidyRules)
