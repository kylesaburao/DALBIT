--!strict
-- What the server accepts from the MENU panel's remotes (phase 6b1; Kit.Food.Menu): pure Luau on plain values, driven by
-- the offline tests (studio/services/ReplicatedStorage/DalbitFood/tests/menu.luau). Nothing a client sends is trusted:
-- a table's key must be a short string, a basket must name known items with whole counts inside the limits, the
-- table's place and what the player has unlocked (an item's `unlock` names a player attribute that must be true; see
-- MenuData), an order must fit the open-items caps (the player's and the table's open items, MenuData.full), and each
-- player's orders, checks, gifts and REQUEST GRILL presses are rate-limited. The open orders sent to the panel carry each one's step (the word
-- its line shows while cooking: MenuData.step).
-- It needs no game access and requires nothing: MenuRules.new takes ReplicatedStorage.DalbitFood.MenuData (`data`), the
-- item list the server publishes (`items`) and `V`, Kit.Food.Menu's values by name (MaxPerItem, MaxLines, MaxPerOrder,
-- MaxOpenPerPlayer, MaxOpenPerDiner, MaxKeyLength, the <Kind>Gap seconds, States, Steps, Pace).
-- Who may order at which table is not decided here (Menu's mayOrderAt).
-- ModuleScript at ServerScriptService.DalbitFood.MenuRules. Mirror of
-- studio/services/ServerScriptService/DalbitFood/MenuRules.luau in the project folder.
local MenuRules = {}

-- why a request is refused, beyond MenuData.Reason's (NotATable, UnknownItem, BadCount)
MenuRules.Reason = {
	BadKey = "BadKey", -- a table's key that is not a short, non-empty string
	Empty = "Empty", -- a basket with nothing in it
	TooMany = "TooMany", -- more of one item than its limit, or more items than MaxPerOrder
	TooManyLines = "TooManyLines", -- more different items than MaxLines
	WrongPlace = "WrongPlace", -- an item that is not served at the table's place
	Locked = "Locked", -- an item whose unlock attribute the player does not have (or no attribute reader was given)
	BadOrders = "BadOrders", -- an orders list that is not { id, items, state } entries
	PlayerFull = "PlayerFull", -- the player's open items would pass MaxOpenPerPlayer (MenuData.Reason's)
	TableFull = "TableFull", -- the table's open items would pass MaxOpenPerDiner times its seated diners (MenuData.Reason's)
	TooSoon = "TooSoon", -- a request inside its kind's gap of the player's last (the limiter)
	NotAGift = "NotAGift", -- a free refill sent as a gift (MenuServer's Gift)
	NoRule = "NoRule", -- a gift while the runtime has set no gift rule (MenuServer's default onGift)
	NotHere = "NotHere", -- a table the player may not order at or ask the check of (MenuServer's mayOrderAt, mayCheckAt)
}
local Reason = MenuRules.Reason

-- the kinds of request the limiter rates, each held to V[kind .. "Gap"]
MenuRules.KIND = table.freeze({ Order = "Order", Check = "Check", Gift = "Gift", Grill = "Grill" })

-- MenuData's type (a type only, never run: MenuRules.new takes the module)
type MenuDataT = typeof(require(game.ReplicatedStorage.DalbitFood.MenuData))
-- Kit.Food.Menu's values MenuRules reads, by name; the <Kind>Gap seconds by the indexer
export type Values = {
	States: string,
	MaxKeyLength: number,
	MaxLines: number,
	MaxPerItem: number,
	MaxPerOrder: number,
	[string]: any,
}

export type Limiter = {
	allow: (player: any, kind: string, now: number) -> boolean,
	forget: (player: any) -> (),
}
export type Rules = {
	tableKey: (key: any) -> (string?, string?),
	basket: (
		basket: any,
		place: string?,
		attribute: ((name: string) -> any)?,
		open: any?
	) -> ({ [string]: number }?, string?),
	unlocked: (item: any, attribute: ((name: string) -> any)?) -> boolean,
	orders: (list: any) -> ({ any }?, string?),
	limiter: () -> Limiter,
}

-- seconds until a request may go on: none once `gap` has passed since the last allowed at `last` (the settings'
-- SettingsRules.wait)
function MenuRules.wait(last: number, now: number, gap: number): number
	return math.max(0, last + gap - now)
end

function MenuRules.new(data: MenuDataT, items: { any }, V: Values): Rules
	local rules = {} :: Rules
	local states = {}
	for _, state in string.split(V.States, ",") do
		states[state] = true
	end

	-- A table's key as sent: the string itself, or nil and BadKey.
	function rules.tableKey(key: any): (string?, string?)
		if type(key) ~= "string" or key == "" or #key > V.MaxKeyLength then
			return nil, Reason.BadKey
		end
		return key, nil
	end

	-- Whether `item` is open to the player whose attributes `attribute` reads (name -> value): it has no `unlock`, or
	-- that attribute is true. Without a reader only an item with no lock is open, so a caller that forgets it is refused
	-- rather than let through.
	rules.unlocked = data.unlocked

	-- A basket as sent, as a clean copy, or nil and why: known items with whole counts (MenuData.basket), something in
	-- it, no item over its limit, no more than MaxLines different items and MaxPerOrder in all, when `place` is
	-- given every item served there, every item (and its category's tab) unlocked for the player `attribute` reads
	-- (Locked otherwise), and when `open` is given ({ player, table, seated }: the open items now, MenuData) its items
	-- within the open-items caps (MenuData.full: PlayerFull, TableFull).
	function rules.basket(
		basket: any,
		place: string?,
		attribute: ((name: string) -> any)?,
		open: any?
	): ({ [string]: number }?, string?)
		local clean, reason = data.basket(items, basket)
		if not clean then
			return nil, reason
		end
		if next(clean) == nil then
			return nil, Reason.Empty
		end
		if data.lines(clean) > V.MaxLines then
			return nil, Reason.TooManyLines
		end
		for key, count in clean do
			if count > data.itemLimit(key, V.MaxPerItem) then
				return nil, Reason.TooMany
			end
			local item = data.find(items, key)
			if item == nil then
				return nil, data.Reason.UnknownItem -- data.basket keeps known items only
			end
			if place ~= nil and not table.find(item.places, place) then
				return nil, Reason.WrongPlace
			end
			local tab = data.tabs[item.category]
			if not rules.unlocked(item, attribute) or (tab ~= nil and not rules.unlocked(tab, attribute)) then
				return nil, Reason.Locked
			end
		end
		if data.total(clean) > V.MaxPerOrder then
			return nil, Reason.TooMany
		end
		if open ~= nil then
			local counts = data.open(open)
			assert(counts, "MenuRules.basket: open is not { player, table, seated }")
			local full = data.full(data.total(clean), counts, V)
			if full then
				return nil, full
			end
		end
		return clean, nil
	end

	-- A table's open orders, as the server sends them to the panel: a list of { id (a whole number), items (a basket of
	-- the menu's items), state (one of V.States) }, as clean copies each with its step (MenuData.step: the word its line
	-- shows in V.StepState; nil for an order with no items); nil and BadOrders when one is not.
	function rules.orders(list: any): ({ any }?, string?)
		if type(list) ~= "table" then
			return nil, Reason.BadOrders
		end
		local clean = {}
		for _, order in list do
			if type(order) ~= "table" or type(order.id) ~= "number" or order.id % 1 ~= 0 or not states[order.state] then
				return nil, Reason.BadOrders
			end
			local held = data.basket(items, order.items)
			if not held then
				return nil, Reason.BadOrders
			end
			table.insert(clean, { id = order.id, items = held, state = order.state, step = data.step(items, held, V) })
		end
		return clean, nil
	end

	-- A rate limiter, one per server: allow(player, kind, now) is true (and counts) when `now` is at least V[kind .. "Gap"]
	-- seconds after the player's last allowed request of that kind ("Order", "Check", "Gift" or "Grill"), false otherwise;
	-- forget(player) drops the player's record (leaving). A refused request does not move the player's last.
	function rules.limiter(): Limiter
		local last = {} -- player -> kind -> now
		local limiter = {} :: Limiter
		function limiter.allow(player: any, kind: string, now: number): boolean
			local gap = V[kind .. "Gap"]
			assert(type(gap) == "number", "MenuRules: no rate for " .. tostring(kind))
			local mine = last[player]
			if not mine then
				mine = {}
				last[player] = mine
			end
			if MenuRules.wait(mine[kind] or -math.huge, now, gap) > 0 then
				return false
			end
			mine[kind] = now
			return true
		end
		function limiter.forget(player: any)
			last[player] = nil
		end
		return limiter
	end

	return rules
end

return MenuRules
