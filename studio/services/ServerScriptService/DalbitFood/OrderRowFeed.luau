--!strict
-- The order row's server feed (brief 71; docs/detail-notes/71/order-row-design.md sections 1 to 5 and 7): what each
-- ordering tablet's row says, from the kitchen's tickets. Pure Luau: no Roblox services; the clocks, the Kit values and
-- every lookup are passed in, so tests/order_row_feed.luau drives it offline. FoodOrderRow owns the Instances (reading
-- positions, writing each tablet Model's attribute) and calls this once per food tick.
--
-- A ticket becomes one Entry per menu item (OrderRowRules.Entry's shape: id "<ticket>:<item>", item, count, phase,
-- start, length, done), in row order: oldest ticket first (born, then id), then item key. The client merges one icon
-- per item across tickets. The phase comes from the panel's own word for the ticket (deps.stateWord is
-- FoodRules.stateWord), so YOUR ORDERS and the row never disagree about a ticket being listed or sent:
--   word nil (served, unknown)  no entry
--   Sent (Held, Rail)           Waiting: start the ticket's born, no length
--   the plate not yet made      Cooking: start the cook's start, length cookTime + plateTime (the slowest class's
--                               seconds, as the ticket carries them); the kitchen's queue waits can run past it
--   plated, no pickup yet       Cooking with done: the ring stands full at rest
--   plated and picked up        Carrying: start the pickup, length the carry's estimate (carrySeconds)
--   delivered                   Landed: start the delivery; the entry stays LandedFlash + FadeSeconds, then goes
-- A ticket that leaves the kitchen with no delivery (its party left) drops from the row one step later, so a ticket
-- whose Delivered lands just after the kitchen removes it shows no gap.
-- The pickup is deps.pickup(id): { at, trays } with at in the kitchen's clock, the latest trayFor call; one earlier than the ticket's
-- plate is another Building's and is ignored. Once seen it is kept, so the phase does not step back when the trays go.
-- With no pickup source (deps.pickup nil) the first step that sees a ticket in one of deps.fallbackStates starts its
-- carry, warned once, for cfg.CarryFallback seconds.
--
-- Stamps are server time (workspace:GetServerTimeNow() terms). Each is converted from the kitchen's os.clock once, when
-- first needed, and kept in the ticket's record: published values do not move between phase changes, so a tablet's
-- attribute is rewritten only when something happened.
--
-- API
--   OrderRowFeed.newBook() -> Book                 the feed's state: per-ticket records and the landed entries
--   OrderRowFeed.reset(book)                       forgets everything (a new Building: ticket ids restart)
--   OrderRowFeed.step(book, tickets, now, cfg, deps) -> { [key]: { Entry } }
--       every ticket's entries by table key, tickets from the kitchen's list as they are; also drops the landed
--       entries past their time and the records of gone tickets
--   OrderRowFeed.delivered(book, tray, now, cfg, deps)   a delivered tray (FoodBus.Delivered's payload) becomes Landed
--   OrderRowFeed.carrySeconds(legs, cfg) -> number?   the carry's seconds from its straight-line studs: direct, or
--       toLift and fromLift with ride (seconds); nil when a needed leg is missing
--   OrderRowFeed.toServer(t, osNow, serverNow) -> number   a kitchen stamp in server time
-- Values: Kit.Food.OrderRow (ClassItem, LandedFlash, FadeSeconds, Detour, CarryFallback), Kit.Npc.WalkSpeed.

local OrderRowFeed = {}

-- the shared rules' type names, from their fixed place (a type only, never run from here)
type Phases = typeof(require("../../ReplicatedStorage/DalbitFood/OrderRowRules").PHASE)
export type Phase = typeof(require("../../ReplicatedStorage/DalbitFood/OrderRowRules").PHASE.Waiting)

-- OrderRowRules.Entry's shape: the array's records are encoded by OrderRowRules.encode
export type Entry = {
	id: string,
	item: string,
	count: number,
	phase: Phase,
	start: number,
	length: number,
	done: boolean,
}

-- a kitchen ticket's fields the feed reads (Kitchen.Ticket's)
export type Ticket = {
	id: number,
	key: any,
	born: number,
	state: string,
	chefPlate: boolean?,
	times: { [string]: number },
	items: { [string]: number },
	payload: any,
	cookTime: number?,
	plateTime: number,
	lift: boolean,
	floor: string?,
}

-- a delivered tray's fields the feed reads (Kitchen's trayOf, FoodBus.Delivered)
export type Tray = {
	ticket: number,
	key: any,
	born: number,
	items: { [string]: number },
	payload: any,
}

export type Clock = { os: number, server: number }
-- a pickup: when (the kitchen's clock) and the trays (Instances) its trayFor filled
export type Pick = { at: number, trays: { any } }
export type Legs = { direct: number?, toLift: number?, fromLift: number?, ride: number? }

export type Cfg = {
	Phase: Phases,
	ClassItem: { [string]: string },
	LandedFlash: number,
	FadeSeconds: number,
	Detour: number,
	CarryFallback: number,
	WalkSpeed: number,
}

export type Deps = {
	stateWord: (state: string, chefPlate: boolean?) -> string?, -- FoodRules.stateWord over Kit.Food
	sentWord: string, -- the word of a ticket still waiting (the word of the Held state)
	basketOf: (basket: { [string]: number }, classes: { [string]: number }) -> { [string]: number },
	known: (item: string) -> boolean, -- a menu item exists
	pickup: ((id: number) -> Pick?)?, -- the trays' pickup source; nil where none is wired
	fallbackStates: { [string]: boolean }, -- the ticket states that start a carry when there is no pickup source
	carry: (ticket: Ticket, pick: Pick) -> number?, -- the carry's seconds, nil while it can't be measured yet
	warn: (id: string, why: string) -> (), -- rate-limited by the caller, once per id
}

-- one ticket's record: its stamps in server time, kept once taken, and the pickup they follow
type Seen = {
	rail: boolean, -- seen waiting (Sent): its cook starts when it is first seen cooking
	waitAt: number?,
	cookAt: number?,
	pickAt: number?, -- the pickup (kitchen clock) the carry was measured for
	carryAt: number?,
	carryLength: number?,
}
-- one ticket's entries, in the order the row sorts them
type Group = { id: number, key: string, born: number, entries: { Entry } }
type Landed = { group: Group, expires: number }

export type Book = {
	seen: { [number]: Seen },
	landed: { [number]: Landed },
	last: { [number]: Group }, -- the live tickets' groups of the last step
}

function OrderRowFeed.newBook(): Book
	return { seen = {}, landed = {}, last = {} }
end

function OrderRowFeed.reset(book: Book)
	table.clear(book.seen)
	table.clear(book.landed)
	table.clear(book.last)
end

function OrderRowFeed.toServer(t: number, osNow: number, serverNow: number): number
	return serverNow + (t - osNow)
end

function OrderRowFeed.carrySeconds(legs: Legs, cfg: { Detour: number, WalkSpeed: number }): number?
	local ride, toLift, fromLift, direct = legs.ride, legs.toLift, legs.fromLift, legs.direct
	local studs: number
	if ride ~= nil then
		if toLift == nil or fromLift == nil then
			return nil
		end
		studs = toLift + fromLift
	elseif direct ~= nil then
		studs = direct
	else
		return nil
	end
	return studs * cfg.Detour / cfg.WalkSpeed + (if ride ~= nil then ride else 0)
end

-- the ticket's menu items and counts: its order's basket share, else (an NPC party's ticket has no basket) each
-- kitchen class as the menu item that stands for it
local function itemsOf(
	source: { key: any, items: { [string]: number }, payload: any },
	cfg: Cfg,
	deps: Deps
): { [string]: number }
	local payload = source.payload
	if type(payload) == "table" and type(payload.basket) == "table" then
		return deps.basketOf(payload.basket, source.items)
	end
	local out: { [string]: number } = {}
	for class, n in source.items do
		local item = cfg.ClassItem[class]
		if item == nil then
			deps.warn("class " .. class, "OrderRowFeed: no Kit.Food.OrderRow.ClassItem for the class " .. class)
		elseif not deps.known(item) then
			deps.warn("item " .. item, "OrderRowFeed: the menu has no item " .. item .. "; its icon is left out")
		else
			out[item] = (out[item] or 0) + n
		end
	end
	return out
end

local function sortedItems(items: { [string]: number }): { string }
	local names: { string } = {}
	for item in items do
		table.insert(names, item)
	end
	table.sort(names)
	return names
end

local function entriesOf(
	ticket: number,
	items: { [string]: number },
	phase: Phase,
	start: number,
	length: number,
	done: boolean
): { Entry }
	local out: { Entry } = {}
	for _, item in sortedItems(items) do
		table.insert(out, {
			id = ticket .. ":" .. item,
			item = item,
			count = items[item],
			phase = phase,
			start = start,
			length = length,
			done = done,
		})
	end
	return out
end

local function stamp(held: number?, t: number, now: Clock): number
	return if held ~= nil then held else OrderRowFeed.toServer(t, now.os, now.server)
end

-- the carry's start and length once the ticket is plated: latched from the latest pickup, or (no pickup source) from the
-- first step in a fallback state
local function latchCarry(seen: Seen, t: Ticket, plated: number, now: Clock, cfg: Cfg, deps: Deps)
	local source = deps.pickup
	if source == nil then
		if seen.carryAt == nil and deps.fallbackStates[t.state] == true then
			seen.carryAt, seen.carryLength = now.server, cfg.CarryFallback
			deps.warn(
				"pickup " .. t.id,
				"OrderRowFeed: no trayFor pickup source; ticket "
					.. t.id
					.. "'s carry starts when it is first seen carried"
			)
		end
		return
	end
	local pick = source(t.id)
	if pick == nil or pick.at < plated or pick.at == seen.pickAt then
		return
	end
	local seconds = deps.carry(t, pick)
	if seconds ~= nil then
		seen.pickAt = pick.at
		seen.carryAt = OrderRowFeed.toServer(pick.at, now.os, now.server)
		seen.carryLength = seconds
	end
end

-- one live ticket's group, or nil when it is not listed or has no items
local function groupOf(book: Book, t: Ticket, now: Clock, cfg: Cfg, deps: Deps): Group?
	local word = deps.stateWord(t.state, t.chefPlate)
	if word == nil or type(t.key) ~= "string" then
		return nil
	end
	local items = itemsOf(t, cfg, deps)
	if next(items) == nil then
		return nil
	end
	local seen = book.seen[t.id]
	if seen == nil then
		seen = { rail = false }
		book.seen[t.id] = seen
	end
	local P = cfg.Phase
	local entries: { Entry }
	if word == deps.sentWord then
		local waitAt = stamp(seen.waitAt, t.born, now)
		seen.rail, seen.waitAt = true, waitAt
		entries = entriesOf(t.id, items, P.Waiting, waitAt, 0, false)
	else
		-- a ticket first seen already past Sent has been cooking since its release; one seen waiting since this step
		local cookFrom = if seen.rail then now.os else (if t.times.released ~= nil then t.times.released else t.born)
		local cookAt = stamp(seen.cookAt, cookFrom, now)
		seen.cookAt = cookAt
		local plated = t.times.plated
		if plated ~= nil then
			latchCarry(seen, t, plated, now, cfg, deps)
		end
		local carryAt, carryLength = seen.carryAt, seen.carryLength
		if carryAt ~= nil and carryLength ~= nil then
			entries = entriesOf(t.id, items, P.Carrying, carryAt, carryLength, false)
		else
			local length = (if t.cookTime ~= nil then t.cookTime else 0) + t.plateTime
			entries = entriesOf(t.id, items, P.Cooking, cookAt, length, plated ~= nil)
		end
	end
	return { id = t.id, key = t.key, born = t.born, entries = entries }
end

local function byBorn(a: Group, b: Group): boolean
	if a.born ~= b.born then
		return a.born < b.born
	end
	return a.id < b.id
end

function OrderRowFeed.step(book: Book, tickets: { Ticket }, now: Clock, cfg: Cfg, deps: Deps): { [string]: { Entry } }
	local groups: { Group } = {}
	local alive: { [number]: boolean } = {}
	local live: { [number]: Group } = {}
	for _, t in tickets do
		alive[t.id] = true
		local group = groupOf(book, t, now, cfg, deps)
		if group ~= nil then
			live[t.id] = group
			table.insert(groups, group)
		end
	end
	-- a ticket that left the kitchen since the last step stays one more step, unless it landed
	for id, group in book.last do
		if not alive[id] and book.landed[id] == nil then
			table.insert(groups, group)
		end
	end
	book.last = live
	for id in book.seen do
		if not alive[id] then
			book.seen[id] = nil
		end
	end
	for id, landed in book.landed do
		if now.server >= landed.expires then
			book.landed[id] = nil
		else
			table.insert(groups, landed.group)
		end
	end
	table.sort(groups, byBorn)
	local out: { [string]: { Entry } } = {}
	for _, group in groups do
		local list = out[group.key]
		if list == nil then
			list = {}
			out[group.key] = list
		end
		table.move(group.entries, 1, #group.entries, #list + 1, list)
	end
	return out
end

function OrderRowFeed.delivered(book: Book, tray: Tray, now: Clock, cfg: Cfg, deps: Deps)
	if type(tray.key) ~= "string" or type(tray.ticket) ~= "number" then
		return
	end
	local items = itemsOf(tray, cfg, deps)
	if next(items) == nil then
		return
	end
	local entries = entriesOf(tray.ticket, items, cfg.Phase.Landed, now.server, 0, true)
	book.landed[tray.ticket] = {
		group = { id = tray.ticket, key = tray.key, born = tray.born, entries = entries },
		expires = now.server + cfg.LandedFlash + cfg.FadeSeconds,
	}
	book.last[tray.ticket] = nil
end

return table.freeze(OrderRowFeed)
