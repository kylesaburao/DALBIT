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
--       1 when unnamed). `all` is every counted item; `mine` those whose owner is userId. A gift's entry (gift, with no
--       owner) is left out: gifts hold no slot of the table's open items (F1-02).
--   TableHolds.gifts(held, cfg) -> number
--       the table's unfinished gifts on it: its gift entries (gift, with no owner) as items, counted as `count` counts.
--   TableHolds.giftsInFlight(tickets, key, prefix) -> number
--       the gifts on their way to the table `key`: the distinct owners, strings starting with `prefix` (a gift ticket's
--       owner, FoodNames.GIFT.OwnerPrefix), of the kitchen's tickets ({ owner, key }) at that key; one gift however
--       many tickets its items split into.
-- ModuleScript at ServerScriptService.DalbitFood.TableHolds. Mirror of
-- studio/services/ServerScriptService/DalbitFood/TableHolds.luau in the project folder.
local TableHolds = {}

export type Held = { item: string?, kind: string?, owner: number?, gift: boolean?, finished: boolean }
export type Cfg = { free: { [string]: boolean }, per: { [string]: number } }
export type Ticket = { owner: any, key: any }

-- whether the entry is a gift's (laid from a gift, no orderer's)
local function isGift(h: Held): boolean
	return h.gift == true and h.owner == nil
end

-- the items of the held entries `wanted` keeps: every item and those whose owner is userId
local function countItems(held: { Held }, userId: number?, cfg: Cfg, wanted: (Held) -> boolean): (number, number)
	-- entries per (item, kind, owner), and that group's kind and owner
	local groups: { [string]: { n: number, kind: string, owner: number? } } = {}
	for _, h in held do
		local kind = if h.kind ~= nil then h.kind else ""
		if h.item ~= nil and not h.finished and cfg.free[kind] ~= true and wanted(h) then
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

local function notGift(h: Held): boolean
	return not isGift(h)
end

function TableHolds.count(held: { Held }, userId: number?, cfg: Cfg): (number, number)
	return countItems(held, userId, cfg, notGift)
end

function TableHolds.gifts(held: { Held }, cfg: Cfg): number
	local _, all = countItems(held, nil, cfg, isGift)
	return all
end

function TableHolds.giftsInFlight(tickets: { Ticket }, key: string, prefix: string): number
	local owners: { [string]: boolean } = {}
	local n = 0
	for _, t in tickets do
		local owner = t.owner
		if
			t.key == key
			and type(owner) == "string"
			and string.sub(owner, 1, #prefix) == prefix
			and owners[owner] == nil
		then
			owners[owner] = true
			n += 1
		end
	end
	return n
end

return table.freeze(TableHolds)
