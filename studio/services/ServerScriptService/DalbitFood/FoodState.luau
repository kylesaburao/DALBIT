--!strict
-- Food's shared state (part of the food loop; its owner is Food.server, which makes the one State and hands it to its
-- modules): each table's record, a grill's or a tablet place's, and each player's meal and tab. Pure Luau.
--
--   FoodState.new() -> State
--   State.tables[key]           the raw record or nil (a read that makes nothing: the served place, the tablet sync)
--   FoodState.stateOf(st, key)  the key's record, made empty when it has none
--   FoodState.drop(st, key)     forgets the key's record (a tablet place built again or gone)
--   FoodState.reset(st)         forgets every table's record (a new Building); meals stay
--   State.standing[player]      one explicitly selected tablet surface, revalidated and cleared by FoodMeals
--   State.meals[player]         the player's meal (FoodMeals makes and ends it; FoodHooks and FoodMoves read it)
--   State.tabs[player]          the player's tab at a tablet place beside their grill meal while its place holds (bug 1,
--                               decision B: FoodFollow.plan); a Meal record with its own orders, check and panel. Only
--                               with a meal beside it. FoodMeals makes, folds, promotes and ends it; FoodHooks and
--                               FoodMoves reach it by mealAt
--   FoodState.newMeal(key, t, userId)   a meal (or a tab) begun at time t (seconds) at the table `key`
--   FoodState.mealAt(st, player, key) -> Meal?   the player's record at the table `key`: their meal, else their tab
--   FoodState.heldKeys(st) -> { string }, Members   the keys of the tables a meal or a tab is at now, each once: seated there or held
--                               away from it within the place's hold (the tables whose bond and summary are still live)
--   FoodState.fold(meal, tab)   the tab's served trays, items and bites join the meal (a tab that followed the player
--                               back to the meal's table, or ended beside it); the meal's panel signatures go, so its
--                               orders and gifts are sent again
-- Types: TableState, Meal, State.
local FoodRules = require("./FoodRules")
local FoodState = {}

-- a slab Part, a tablet Model, a note handle: Instances, typed as any so the offline luau-analyze, which has no Roblox
-- type definitions, reports only real problems
type Inst = any

-- a table's record: whether it is sat and when it last was, its occupied seat count, its grill pieces' slabs (id ->
-- Part), when an NPC next places a piece, and its tablet: nil until
-- tried, false when tried and none was built, else the tablet Model, with its note (FoodModels.note's) and the
-- note's text shown now
-- FoodSittings remembers the last observed vacancy so arrivals cannot inherit expired entries.
export type Vacancy = { entries: { Inst }, origins: { [Origin]: boolean } }
export type TableState = {
	vacancy: Vacancy?,
	sat: boolean,
	lastSat: number,
	occupied: number,
	pieces: { [number]: Inst },
	nextPlace: number,
	tablet: Inst?,
	note: Inst?,
	noteText: string?,
}

-- a player's meal at a table: its key, when it began (ms), what was served (itemKey -> n), bites and sips, trays served,
-- whether the check was asked for and a server asked to bring it (billed), when they last sat there, and the
-- signatures of the orders and the gift state last sent to their panel
-- The id includes the original key and eligible diner. Only a folded tab points to its parent,
-- so carrying its food keeps the alias alive without retaining a history of tabs on the meal.
export type Origin = { id: string, paid: boolean, parent: Origin? }
export type Meal = {
	origin: Origin,
	foldedServed: number,
	key: string,
	startMs: number,
	items: { [string]: number },
	bites: number,
	served: number,
	checked: boolean,
	billed: boolean,
	lastAt: number,
	sent: string?,
	giftSent: string?,
}

export type Standing = { key: string, surface: string, anchor: Attachment }
export type State = {
	standing: { [Inst]: Standing },
	tables: { [string]: TableState },
	meals: { [Inst]: Meal },
	tabs: { [Inst]: Meal },
}

function FoodState.new(): State
	return { standing = {}, tables = {}, meals = {}, tabs = {} }
end

function FoodState.stateOf(st: State, key: string): TableState
	local s = st.tables[key]
	if s == nil then
		local fresh: TableState = {
			sat = false,
			lastSat = 0,
			occupied = 0,
			pieces = {},
			nextPlace = 0,
			tablet = nil,
			note = nil,
			noteText = nil,
		}
		st.tables[key] = fresh
		return fresh
	end
	return s
end

function FoodState.drop(st: State, key: string)
	st.tables[key] = nil
end

function FoodState.reset(st: State)
	table.clear(st.tables)
end

-- a meal begun now at the table `key` (t in seconds)
function FoodState.newMeal(key: string, t: number, userId: number): Meal
	local startMs = math.floor(t * 1000)
	return {
		origin = { id = FoodRules.mealId(key, userId, startMs), paid = false },
		foldedServed = 0,
		key = key,
		startMs = startMs,
		items = {},
		bites = 0,
		served = 0,
		checked = false,
		billed = false,
		lastAt = t,
		sent = nil,
	}
end

function FoodState.selected(st: State, player: Inst, dest: Standing): boolean
	local selected = st.standing[player]
	return selected ~= nil
		and selected.key == dest.key
		and selected.anchor == dest.anchor
		and selected.surface == dest.surface
end

function FoodState.mealAt(st: State, player: Inst, key: string): Meal?
	local meal = st.meals[player]
	if meal ~= nil and meal.key == key then
		return meal
	end
	local tab = st.tabs[player]
	if tab ~= nil and tab.key == key then
		return tab
	end
	return nil
end

export type Members = { [string]: { [Origin]: boolean } }
function FoodState.heldKeys(st: State): ({ string }, Members)
	local seen: Members = {}
	local keys: { string } = {}
	for _, records in { st.meals, st.tabs } do
		for _, meal in records do
			if seen[meal.key] == nil then
				seen[meal.key] = {}
				table.insert(keys, meal.key)
			end
			seen[meal.key][meal.origin] = true
		end
	end
	return keys, seen
end

function FoodState.fold(meal: Meal, tab: Meal)
	tab.origin.parent = meal.origin
	meal.foldedServed += tab.served
	meal.served += tab.served
	meal.bites += tab.bites
	for itemKey, n in tab.items do
		meal.items[itemKey] = (meal.items[itemKey] or 0) + n
	end
	meal.sent, meal.giftSent = nil, nil
end

return table.freeze(FoodState)
