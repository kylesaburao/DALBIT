--!strict
-- What a table holds, as the order limits count it (brief 22 item 46; docs/detail-notes/6b/interfaces.md "6b3" C8): a
-- delivered item counts from its delivery until it is finished (emptied: FoodRules.finished) or cleared, so food on the
-- table keeps its slot. Pure Luau with no Roblox API and no requires; FoodMeals.openAt reads the table's TableItems
-- entries into plain records and adds the result to the orders still in progress. Driven by the offline test
-- (tests/tableholds.luau).
--
--   TableHolds.count(held, userId?, cfg) -> (mine, all)
--       held: { Held }, one record a delivered entry; userId: the player's (nil counts none as theirs); cfg: Cfg.
--       An entry counts when it names its menu item, is not finished and its kind is not in cfg.free (what an item
--       brings along without being one: a drink's bottle). Entries of one item, kind and owner count as
--       ceil(n / cfg.per[kind]) items (cfg.per: the entries one item lays, Kit.Food.Table.BanchanPer for banchan;
--       1 when unnamed). `all` is every counted item; `mine` those whose owner is userId.
-- ModuleScript at ServerScriptService.DalbitFood.TableHolds. Mirror of
-- studio/services/ServerScriptService/DalbitFood/TableHolds.luau in the project folder.
local TableHolds = {}

export type Held = { item: string?, kind: string?, owner: number?, finished: boolean }
export type Cfg = { free: { [string]: boolean }, per: { [string]: number } }

function TableHolds.count(held: { Held }, userId: number?, cfg: Cfg): (number, number)
	-- entries per (item, kind, owner), and that group's kind and owner
	local groups: { [string]: { n: number, kind: string, owner: number? } } = {}
	for _, h in held do
		local kind = if h.kind ~= nil then h.kind else ""
		if h.item ~= nil and not h.finished and cfg.free[kind] ~= true then
			local id = h.item .. "\0" .. kind .. "\0" .. tostring(h.owner)
			local g = groups[id]
			if g == nil then
				g = { n = 0, kind = kind, owner = h.owner }
				groups[id] = g
			end
			g.n += 1
		end
	end
	local mine, all = 0, 0
	for _, g in groups do
		local per = cfg.per[g.kind]
		local items = math.ceil(g.n / (if per ~= nil and per > 0 then per else 1))
		all += items
		if userId ~= nil and g.owner == userId then
			mine += items
		end
	end
	return mine, all
end

return table.freeze(TableHolds)
