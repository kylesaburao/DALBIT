--!strict
-- What a table holds, as the order limits count it (brief 22 item 46; docs/detail-notes/6b/interfaces.md "6b3" C8): a
-- delivered item counts from its delivery until it is finished (emptied: FoodRules.finished) or cleared, so food on the
-- table keeps its slot. Pure Luau with no Roblox API and no requires; FoodMeals.openAt reads the table's TableItems
-- entries into plain records and adds the result to the orders still in progress. Driven by the offline test
-- (tests/tableholds.luau).
--
--   TableHolds.orders(tickets, row) -> Orders  one pass over the kitchen's live tickets. The caller supplies
--       the panel row or nil for an unlisted ticket. Personal owners are Players, gifts use string ids.
--   TableHolds.totals(held, cfg) -> Totals   all counted items and each numeric owner's share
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
export type Totals = { all: number, byOwner: { [number]: number } }
export type Cfg = { free: { [string]: boolean }, per: { [string]: number } }
export type Ticket = { owner: any, key: any }

export type Row = { id: number, items: { [string]: number }, state: string }
export type Personal = { count: number, rows: { Row } }
export type Orders = { [string]: { count: number, byOwner: { [any]: Personal } } }
export type Order = {
	owner: any,
	key: string,
	isPlayer: boolean,
	id: number,
	payload: any,
	state: string,
	chefPlate: boolean?,
	items: { [string]: number },
}

function TableHolds.orders(tickets: { Order }, row: (Order) -> Row?): Orders
	local out: Orders = {}
	for _, ticket in tickets do
		local owner, key = ticket.owner, ticket.key
		if ticket.isPlayer and owner ~= nil and type(owner) ~= "string" then
			local listed = row(ticket)
			if listed ~= nil then
				local total = out[key]
				if total == nil then
					total = { count = 0, byOwner = {} }
					out[key] = total
				end
				local mine = total.byOwner[owner]
				if mine == nil then
					mine = { count = 0, rows = {} }
					total.byOwner[owner] = mine
				end
				table.insert(mine.rows, listed)
				for _, count in listed.items do
					mine.count += count
					total.count += count
				end
			end
		end
	end
	return out
end

-- whether the entry is a gift's (laid from a gift, no orderer's)
local function isGift(h: Held): boolean
	return h.gift == true and h.owner == nil
end

-- the items of the held entries `wanted` keeps: total and optionally each owner’s share
local function countItems(held: { Held }, cfg: Cfg, wanted: (Held) -> boolean, byOwner: { [number]: number }?): number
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
	local all = 0
	for _, g in groups do
		local per = cfg.per[g.kind]
		local items = math.ceil(g.n / (if per ~= nil and per > 0 then per else 1))
		all += items
		if byOwner ~= nil and g.owner ~= nil then
			byOwner[g.owner] = (byOwner[g.owner] or 0) + items
		end
	end
	return all
end

local function notGift(h: Held): boolean
	return not isGift(h)
end

function TableHolds.totals(held: { Held }, cfg: Cfg): Totals
	local byOwner: { [number]: number } = {}
	local all = countItems(held, cfg, notGift, byOwner)
	return { all = all, byOwner = byOwner }
end

function TableHolds.count(held: { Held }, userId: number?, cfg: Cfg): (number, number)
	local totals = TableHolds.totals(held, cfg)
	return if userId ~= nil then totals.byOwner[userId] or 0 else 0, totals.all
end

function TableHolds.gifts(held: { Held }, cfg: Cfg): number
	return countItems(held, cfg, isGift, nil)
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
