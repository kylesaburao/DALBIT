--!strict
-- The players' meals and open orders (part of the food loop, Food.server). A meal is a player's sitting at a grill
-- table, from their first sit there until standing after CHECK without reordering, otherwise to Kit.Food.Place.Hold after they last sat there (their place's hold;
-- Table.SittingGrace at a tablet place, which holds no place, or the place's hold while orders are open there:
-- FoodFollow.holdFor); seated at any grill, the meal is their place's table
-- (Setting.placeOf), so it stays there while they sit in another table's chair on an offer or after KEEP, and follows a
-- SWITCH (brief 22 item 38). A meal at a tablet place (no place) with orders open there follows the player to the
-- table they sit at next (FoodFollow.follows; the move is the follow hook's, FoodMoves.followFromTablet) instead of
-- ending. A player whose grill place holds and who sits at a tablet place opens a tab there beside the grill meal (bug 1,
-- the user's decision B: FoodFollow.plan, State.tabs): the grill meal and its tickets stay, served at the grill, and
-- last the place's hold; the tab has its own orders and CHECK (FoodHooks finds the record at the table by
-- FoodState.mealAt), and the MENU's orders are the table's the player sits at, the tab's there and the grill meal's
-- back at the grill. Back at the grill with orders open at the tab, the tab follows them (as a tablet place's meal
-- does: FoodMoves.followFromTablet) and joins the grill meal (FoodState.fold); otherwise it lasts its own hold, then
-- drops its tickets and joins the meal. When the grill meal ends first (its place released or run out), the tab becomes
-- the meal. MOON: the meal alone earns it; a tab's served trays count toward the tab and join the meal with it, and
-- every bite, sip, spill and CHEF note goes to the meal (creditMeal), so a tab beside a meal never completes one.
-- When a meal ends it drops the player's open tickets at its table and closes their panel, and fires MealComplete
-- (player, mealId, { items, bites, checked, chef, left }; left: when it ended, the server clock's seconds) if it had a served ticket and a bite or sip (FoodRules.mealComplete;
-- a bite or sip is a change of the character's SipAt). A meal whose hold runs out while the player carries a food or
-- drink tool from it (a matching ToolStore entry, including one awaiting reissue) is kept (brief 37
-- answers 79, 80): its table side ends on time and the hold is not lengthened (MealComplete's left is then), its
-- MealComplete waits until no such
-- tool is left, the player begins another meal, or they leave. A bite or sip, spill or CHEF note goes to the eater's
-- open meal, else their kept meal (MealMoon.creditOf; a taken drop's bites are the eater's, answer 132); a bite with
-- neither warns once until their next meal. So bites of the meal's tools eaten at another table count toward the meal
-- there. Each seated player's tickets at their table go
-- to the panel (MenuServer.showOrders) when a state changes (FoodRules.stateWord), with whether the check was asked for
-- and the open items (openAt); the gift state goes with them (MenuServer.showGifts: whether FoodBus.giftRule is set,
-- and the tables a gift may go to, FoodRules.giftTargets).
--
--   FoodMeals.new(m, world, st) -> FoodMeals   m: { Kit, Tables, Setting, FoodRules, MenuServer, FoodBus, Kitchen };
--       world: FoodWorld's; st: FoodState's (its meals and tabs)
--   selectAt(player, key)       begin the authorized tablet visit before opening MENU or counting an order
--   step(t) -> Says             settle visits, then publish panels: meals and tabs begun, kept, ended, the orders and gifts of
--       the table each sits at sent; returns key -> { onItsWay, checked } over the records seated now
--       (FoodTablets.notes)
--   endMeal(player)             ends the player's tab, meal and kept meal, if any (leaving)
--   mealIdOf(player) -> string?  the MealComplete id of the player's meal once a ticket of it has been served, else nil
--       (no meal, or nothing served yet): the profile pays a toast's MOON only during such a meal (ToastDone's meals)
--   openAt(player, key) -> { player, table, seated }   the open items at the table `key` (MenuData's Open;
--       brief 22 item 46): what the table holds, the items of every player's orders there still in progress plus the
--       delivered items on it not yet finished or cleared (TableHolds.totals over Tables/<key>'s entries; a gift's,
--       GiftFrom set, left out), the player's (their orders, the entries carrying their Owner) and the table's; and its
--       diners: those seated there and the
--       players whose place there holds while they are away from it (Setting.placeOf), at an Open table
--       Kit.Food.Open.CapDiners (so its TABLE cap is one diner's). An admission check always reads the current tickets.
--   giftsAt(key) -> number      the table's unfinished gifts (F1-02): its gift tickets in the kitchen
--       (TableHolds.giftsInFlight) and its laid gift entries not finished (TableHolds.gifts); FoodHooks.sendGift holds
--       a table to Kit.Food.Menu.GiftMaxOpen of them
--   bite(player, source)        one bite or sip, before the source entry leaves the hand
--   originAt(player, key)       the active meal or tab a new carried entry comes from
--   setCarries(fn)              ToolActs' lookup of matching entries, including those awaiting reissue
--   served(tray)                a player's delivered tray counts toward their tab when laid at its table, else their
--       meal wherever it was laid
--   noteChef(actor, grilled, burnt) -> boolean   CHEF (brief 22 item 43, interfaces C7): `grilled` pieces taken off
--       a grill done and `burnt` pieces burnt count for the player whose UserId `actor` is (a grill piece's actor, the
--       last to place it: GrillPiece.Actor), in their meal; FoodGrill calls it once per piece, at the moment
--       the piece's outcome is settled (grilled 1 when a Done piece is taken off the grill, burnt 1 on its Burn). An
--       NPC's key or nobody counts for no meal (false, quietly); a player with no meal, or counts that are not whole
--       numbers, warns once until their next meal. MealComplete's `chef` is the meal's { grilled, burnt } (MealMoon)
--   setOnShift(fn)              fn(player) -> boolean: whether the player is on shift (DalbitWork's); a staff actor's CHEF note
--       with no meal is then skipped with no warning (MealMoon.staffSkips). Unset, no one is on shift
--   setFollow(fn)               the follow from a tablet place: fn(player, fromKey, toKey, toSeat?, selecting) moves the meal to
--       toKey (FoodMoves.followFromTablet); unset, such a meal ends as any other. An error in it warns, and the meal
--       ends unless it had moved
--   noteSpill(player) -> number?   SPILL (item 43, C7): one more spill in the player's meal; fires the Spill event
--       ServerStorage.<Eat.ServerFolder>.<Table.SpillEvent> (player, mealId, count) and returns the count, or nil with
--       a warning (once until their next meal) when they have no meal. The profile decides the debit
--       (ProfileRules.spill)
--   notePerfect(player) -> string?   one more PERFECT piece in the eater's meal (brief 74 item 3; MealMoon.perfectBite): the
--       grant id's tail "<mealId>:<n>" (n the piece's number in the meal), or nil, with a warning once until the next meal
--       when they have no meal, and quietly at Kit.Profile.Perfect.Cap
-- A meal's bite that takes its count to Kit.Food.Eat.Full.Bites (MealMoon.fullness) sets the player's attribute
-- EatDepthNames.ATTR.MealFullAt to the server clock; a meal begun afresh clears it (a tab promoted to the meal keeps its
-- bites, so its mark).
-- The Spill event is made fresh here, beside MealComplete. Each meal's MOON record (MealMoon) is kept beside the meal
-- and dropped with it.
-- noteChef also fires world.perfectEvent (ServerStorage.DalbitFood.PerfectPiece, player) once per grilled piece of a
-- player seated with an open meal (MealMoon.perfectPieces): a perfectly grilled piece, the profile's GRILL MASTER count.
-- Values: Kit.Food.Table (SittingGrace, SpillEvent), Kit.Food.Place.Hold, Kit.Food.Eat (SipAtAttribute, Full.Bites), Kit.Profile.Perfect.Cap, Kit.Food.Menu,
-- ToolActs.carries owns the carried entry lookup.
local FoodState = require("./FoodState")
local FoodFollow = require("./FoodFollow")
local MealMoon = require("./MealMoon")
local TableHolds = require("./TableHolds")
local FoodNames = require("./FoodNames")
local EatNames = require("./EatNames")
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")

-- the shared state's types (FoodState's)
type State = FoodState.State
type Meal = FoodState.Meal

-- Players and characters, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only
-- real problems
type Inst = any

-- an ended meal kept for its carried tools (MealMoon.keeps), with its MOON record
type Kept = { meal: Meal, rec: MealMoon.Record?, left: number }

export type Open = { player: number, table: number, seated: number }
-- what step returns: key -> { onItsWay, checked } over the records seated now
export type Say = { onItsWay: boolean, checked: boolean }
export type Says = { [string]: Say }
-- Panels are read together only once transfers and cancellations have settled.
type Pass = { selecting: boolean?, says: Says, panels: { [Inst]: Meal } }
type Facts = { held: TableHolds.Totals, seated: number, isOpen: boolean }
type ByKey = { [string]: Facts }
export type Follow = (player: Inst, fromKey: string, toKey: string, toSeat: Inst?, selecting: boolean) -> ()

export type Carries = (player: Inst, origin: FoodState.Origin, source: Inst?) -> boolean
export type FoodMeals = {
	selectAt: (player: Inst, key: string) -> boolean,
	step: (t: number) -> Says,
	endMeal: (player: Inst) -> (),
	openAt: (player: Inst, key: string) -> Open,
	giftsAt: (key: string) -> number,
	bite: (player: Inst, source: Inst) -> (),
	originAt: (player: Inst, key: string) -> FoodState.Origin?,
	setCarries: (fn: Carries) -> (),
	served: (tray: any) -> (),
	noteChef: (actor: any, grilled: number, burnt: number) -> boolean,
	noteSpill: (player: Inst) -> number?,
	notePerfect: (player: Inst) -> string?,
	setFollow: (fn: Follow) -> (),
	setOnShift: (fn: ((player: Inst) -> boolean)?) -> (),
	mealIdOf: (player: Inst) -> string?,
}

local FoodMealsModule = {}

function FoodMealsModule.new(m: any, world: any, st: State): FoodMeals
	local Kit, Tables, Setting, FoodRules, MenuServer, FoodBus, Kitchen =
		m.Kit, m.Tables, m.Setting, m.FoodRules, m.MenuServer, m.FoodBus, m.Kitchen
	local T, E = Kit.Food.Table, Kit.Food.Eat
	local Players = game:GetService("Players")
	local meals, tabs, menuItems = st.meals, st.tabs, world.menuItems
	local SLOT = FoodFollow.SLOT

	-- each meal's MOON record (MealMoon), made with the meal and dropped with it; `warned` holds the players warned of
	-- a CHEF or spill note with no meal, cleared when their next meal begins
	local moon: { [Inst]: MealMoon.Record } = {}
	local warned: { [Inst]: boolean } = {}
	-- each player's ended meal kept for the tools they carry from it (one at most, and only while they have no meal)
	local kept: { [Inst]: Kept } = {}
	local carries: Carries = function(_player, _origin, _source)
		return false
	end
	-- whether a player is on shift (setOnShift: DalbitWork's), false until the runtime sets it
	local onShiftFn: ((player: Inst) -> boolean)? = nil
	local function onShift(player: Inst): boolean
		local fn = onShiftFn
		return fn ~= nil and fn(player) == true
	end
	-- the follow from a tablet place (setFollow), nil until the runtime sets it
	local follow: Follow? = nil

	-- the Spill event (C7), made fresh beside MealComplete
	local spillEvent: Inst
	do
		local parent = world.mealEvent.Parent
		local old = parent:FindFirstChild(T.SpillEvent)
		if old ~= nil then
			old:Destroy()
		end
		spillEvent = Instance.new("BindableEvent")
		spillEvent.Name = T.SpillEvent
		spillEvent.Parent = parent
	end

	-- MealComplete for an ended meal, when it earned one; `left`: when its table side ended
	local function complete(player: Inst, meal: Meal, rec: MealMoon.Record?, left: number)
		if FoodRules.mealComplete(meal) then
			world.mealEvent:Fire(player, meal.origin.id, {
				items = meal.items,
				bites = meal.bites,
				checked = meal.checked,
				chef = MealMoon.chef(rec),
				left = left,
			})
		end
	end

	-- the player's kept meal, if any, completes
	local function endKept(player: Inst)
		local k = kept[player]
		if k ~= nil then
			kept[player] = nil
			complete(player, k.meal, k.rec, k.left)
		end
	end

	-- ends the player's meal: its tickets and (unless keepPanel: the panel is their tab's) panel at once, its
	-- MealComplete now or, `mayKeep` and a tool carried from it, when the kept meal ends (MealMoon.keeps)
	local function closeMeal(player: Inst, mayKeep: boolean, keepPanel: boolean)
		local meal = meals[player]
		if meal == nil then
			return
		end
		meals[player] = nil
		local rec = moon[player]
		moon[player] = nil
		warned[player] = nil
		endKept(player)
		local left = world.now()
		if mayKeep and carries(player, meal.origin, nil) then
			kept[player] = { meal = meal, rec = rec, left = left }
		else
			complete(player, meal, rec, left)
		end
		if FoodBus.kitchen then
			-- only the meal's table's: food orders left at another table by a move of their place are that table's
			-- (item 38)
			Kitchen.drop(FoodBus.kitchen, player, meal.key)
		end
		if player.Parent and not keepPanel then
			MenuServer.showMenu(player, nil)
		end
	end

	-- ends the player's tab: its tickets at its table and, unless keepPanel (the panel is their meal's), the panel; its
	-- tally joins their meal (FoodState.fold)
	local function closeTab(player: Inst, keepPanel: boolean)
		local tab = tabs[player]
		if tab == nil then
			return
		end
		tabs[player] = nil
		local meal = meals[player]
		if meal ~= nil then
			FoodState.fold(meal, tab)
		end
		if FoodBus.kitchen then
			Kitchen.drop(FoodBus.kitchen, player, tab.key)
		end
		if player.Parent and not keepPanel then
			MenuServer.showMenu(player, nil)
		end
	end

	local function endRecords(player: Inst)
		closeTab(player, false)
		closeMeal(player, false, false)
		endKept(player)
	end

	-- the eater's meal and MOON record a bite, spill or CHEF note goes to (MealMoon.creditOf), or nil
	local function creditMeal(player: Inst): (Meal?, MealMoon.Record?)
		local k = kept[player]
		local credit = MealMoon.creditOf(meals[player] ~= nil, k ~= nil)
		if credit == MealMoon.CREDIT.Open then
			return meals[player], moon[player]
		elseif credit == MealMoon.CREDIT.Kept and k ~= nil then
			return k.meal, k.rec
		end
		return nil, nil
	end

	-- The items a player has open at the table `key` (brief 22 item 30): over their tickets there that the panel lists
	-- (a state word: sent, cooking, chef's plate or on its way), each ticket's share of its order's basket; a delivered
	-- ticket has no state word and frees its items. A gift's ticket is not the player's (its owner is the gift's), so
	-- it is not counted.
	local function orderRow(ticket: TableHolds.Order): TableHolds.Row?
		local payload = ticket.payload
		if type(payload) ~= "table" or type(payload.basket) ~= "table" then
			return nil
		end
		local word = FoodRules.stateWord(ticket.state, T, ticket.chefPlate)
		if word == nil then
			return nil
		end
		return { id = ticket.id, items = FoodRules.basketOf(payload.basket, menuItems, ticket.items, T), state = word }
	end

	local function orders(): TableHolds.Orders
		local kitchen = FoodBus.kitchen
		return if kitchen ~= nil then TableHolds.orders(kitchen.tickets, orderRow) else {}
	end

	-- A transfer or an expiring place needs this answer before the pass has settled.
	local function openItems(player: Inst, key: string): number
		local kitchen = FoodBus.kitchen
		if kitchen == nil then
			return 0
		end
		local total = TableHolds.orders(Kitchen.of(kitchen, player), orderRow)[key]
		return if total ~= nil then total.count else 0
	end

	-- what one delivered item lays beside itself without being an item (a drink's bottle), and the entries one item lays
	-- (banchan: a pair a round), for TableHolds
	local holdsCfg = {
		free = { [EatNames.KIND.Bottle] = true },
		per = { [FoodNames.KIND.Banchan] = T.BanchanPer },
	}
	-- the delivered entries on the table `key` as TableHolds records (a gift's: GiftFrom set)
	local function heldOf(key: string): { TableHolds.Held }
		local A, levels = Kit.Food.Detail.Attr, Kit.Food.Models.Levels
		local held = {}
		for _, entry in m.TableItems.entries(world.tablesRoot:FindFirstChild(key)) do
			local item, kind, owner =
				entry:GetAttribute(A.FoodItem), entry:GetAttribute(A.FoodKind), entry:GetAttribute(A.Owner)
			table.insert(held, {
				item = if type(item) == "string" then item else nil,
				kind = if type(kind) == "string" then kind else nil,
				owner = if type(owner) == "number" then owner else nil,
				gift = entry:GetAttribute(A.GiftFrom) ~= nil,
				finished = FoodRules.finished(
					entry:GetAttribute(A.Level),
					entry:GetAttribute(A.Fill),
					entry:GetAttribute(A.Pieces),
					levels
				),
			})
		end
		return held
	end

	-- the table's unfinished gifts: on their way (the kitchen's gift tickets there) and laid, not finished
	local function giftsAt(key: string): number
		local kitchen = FoodBus.kitchen
		local inFlight = if kitchen ~= nil
			then TableHolds.giftsInFlight(kitchen.tickets, key, FoodNames.GIFT.OwnerPrefix)
			else 0
		return inFlight + TableHolds.gifts(heldOf(key), holdsCfg)
	end

	local function factsAt(key: string): Facts
		local isOpen = Tables.classOf(key) == T.Class.Open
		return {
			held = TableHolds.totals(heldOf(key), holdsCfg),
			seated = if isOpen then Kit.Food.Open.CapDiners else #world.occupiedSeats(key),
			isOpen = isOpen,
		}
	end

	-- Count a held place once beside occupied seats when its owner stands or sits elsewhere.
	local function addAway(byKey: ByKey)
		for _, other in Players:GetPlayers() do
			local key = Setting.placeOf(other)
			local facts = if key ~= nil then byKey[key] else nil
			if facts ~= nil and not facts.isOpen and world.seatOf(other) ~= key then
				facts.seated += 1
			end
		end
	end

	local function counts(player: Inst, key: string, tally: TableHolds.Orders, facts: Facts): (Open, { TableHolds.Row })
		local heldMine = facts.held.byOwner[player.UserId] or 0
		local total = tally[key]
		local personal = if total ~= nil then total.byOwner[player] else nil
		local mine = heldMine + (if personal ~= nil then personal.count else 0)
		local all = facts.held.all + (if total ~= nil then total.count else 0)
		return { player = mine, table = all, seated = facts.seated }, if personal ~= nil then personal.rows else {}
	end

	local function openAt(player: Inst, key: string): Open
		local tally = orders()
		local facts = factsAt(key)
		if not facts.isOpen then
			addAway({ [key] = facts })
		end
		return (counts(player, key, tally, facts))
	end

	-- Sends the player's open orders at their table (whether the check was asked for, and the open items `open`) when
	-- they changed; returns whether any is on its way to the table.
	local function openOrders(player: Inst, meal: Meal, tally: TableHolds.Orders, facts: Facts): boolean
		local open, list = counts(player, meal.key, tally, facts)
		local onItsWay = false
		local sig = {}
		for _, row in list do
			table.insert(sig, row.id .. row.state)
			onItsWay = onItsWay or row.state == Kit.Food.Menu.TabletNoteState
		end
		table.insert(sig, tostring(meal.checked))
		table.insert(sig, open.player .. "/" .. open.table .. "/" .. open.seated)
		local signature = table.concat(sig, ",")
		if signature ~= meal.sent then
			meal.sent = signature
			MenuServer.showOrders(player, meal.key, list, meal.checked, open)
		end
		return onItsWay
	end

	-- Sends the player the gift state: whether gifts are on and the tables a gift may go to, when it changed. `rows`
	-- lists sorted occupied grills { key, seated, number }.
	local function openGifts(player: Inst, meal: Meal, rows: { any })
		local on = FoodBus.giftRule ~= nil
		local targets = if on then FoodRules.selectGifts(rows, meal.key, Kit.Food.Menu) else {}
		local signature = FoodRules.giftSignature(on, targets)
		if signature ~= meal.giftSent then
			meal.giftSent = signature
			MenuServer.showGifts(player, on, targets)
		end
	end

	-- every grill's { key, seated (the diners on its seats), number (its plate's: Setting.numberOf) }, for the gift
	-- lists
	local function giftCandidates(): { any }
		local rows = {}
		for _, key in Tables.all() do
			table.insert(rows, { key = key, seated = #world.occupiedSeats(key), number = Setting.numberOf(key) })
		end
		return if FoodBus.giftRule ~= nil then FoodRules.giftCandidates(rows) else {}
	end

	-- a meal at a tablet place with orders open there follows the player to `key` (FoodFollow.follows) through the
	-- follow hook; true when the meal is at `key` now. toSeat: the seat they sit on there, else their place's seat
	local function followed(player: Inst, meal: Meal, key: string, seatKey: string?, seat: Inst?, pass: Pass): boolean
		local fromKey = meal.key
		if
			follow == nil
			or not FoodFollow.follows(fromKey, key, Tables.placeOf(fromKey) ~= nil, openItems(player, fromKey))
		then
			return false
		end
		local toSeat = if seatKey == key then seat else select(2, Setting.placeOf(player))
		xpcall(follow :: Follow, function(err: any)
			warn(
				"FoodMeals: "
					.. player.Name
					.. "'s meal at "
					.. fromKey
					.. " did not follow to "
					.. key
					.. ": "
					.. tostring(err)
			)
		end, player, fromKey, key, toSeat, pass.selecting == true)
		return meal.key == key
	end

	-- whether the table `key` is a tablet place (Tables' places: no setting, no place held)
	local function isPlace(key: string?): boolean
		return key ~= nil and Tables.placeOf(key) ~= nil
	end

	-- whether the player's meal or tab at a table they are away from has run out: a place's hold; a tablet place's
	-- grace, or the hold while their orders are open there, so it can follow them to the table they walk to
	-- (FoodFollow.holdFor)
	local function runOut(player: Inst, rec: Meal, t: number): boolean
		local atPlace = isPlace(rec.key)
		local open = if atPlace then openItems(player, rec.key) else 0
		return t - rec.lastAt >= FoodFollow.holdFor(atPlace, open, T.SittingGrace, Kit.Food.Place.Hold)
	end

	-- the record at the table the player sits at: its orders and gifts go to their panel, and its tablet's note
	local function here(player: Inst, rec: Meal, t: number, pass: Pass)
		rec.lastAt = t
		pass.panels[player] = rec
	end

	-- Only the synchronous publication shares these derived counts. Admission always reads afresh.
	local function publish(pass: Pass)
		local tally = orders()
		local byKey: ByKey = {}
		local needsAway = false
		for _, rec in pass.panels do
			if byKey[rec.key] == nil then
				local facts = factsAt(rec.key)
				byKey[rec.key] = facts
				needsAway = needsAway or not facts.isOpen
			end
		end
		if needsAway then
			addAway(byKey)
		end
		local candidates: { any }? = nil
		for player, rec in pass.panels do
			local onItsWay = openOrders(player, rec, tally, byKey[rec.key])
			local rows = if candidates ~= nil then candidates else giftCandidates()
			candidates = rows
			openGifts(player, rec, rows)
			local was = pass.says[rec.key]
			local say: Say = if was ~= nil then was else { onItsWay = false, checked = false }
			say.onItsWay, say.checked = say.onItsWay or onItsWay, say.checked or rec.checked
			pass.says[rec.key] = say
		end
	end

	-- a meal begun at the table `key`
	local function beginMeal(player: Inst, key: string, t: number): Meal
		endKept(player)
		local meal = FoodState.newMeal(key, t, player.UserId)
		meals[player] = meal
		moon[player] = MealMoon.new()
		warned[player] = nil
		player:SetAttribute(EatDepthNames.ATTR.MealFullAt, nil) -- a new meal is not yet full
		return meal
	end

	-- the tab becomes the player's meal (FoodFollow.plan's promote): the meal beside it, if any, ends first as a seat
	-- at another table ends it; a new meal begins, so a kept meal completes
	local function promote(player: Inst, at: string?)
		local tab = tabs[player]
		if tab == nil then
			return
		end
		tabs[player] = nil
		closeMeal(player, false, at == tab.key)
		endKept(player)
		tab.sent, tab.giftSent = nil, nil
		meals[player] = tab
		moon[player] = MealMoon.new()
		warned[player] = nil
	end

	-- the tab follows the player back to their meal's table `at` when its orders are open (FoodFollow.follows; the
	-- drinks' tickets move with it) and joins the meal; otherwise it waits on its own hold
	local function returnTab(player: Inst, at: string, seatKey: string?, seat: Inst?, pass: Pass)
		local tab, meal = tabs[player], meals[player]
		if tab ~= nil and meal ~= nil and followed(player, tab, at, seatKey, seat, pass) then
			tabs[player] = nil
			FoodState.fold(meal, tab)
		end
	end

	-- the one-meal rule at the table `at` (FoodFollow.plan's Meal slot): the meal is there, follows the player there
	-- from a tablet place, or ends and a new one begins; away, it lasts its hold. A tab beside it waits on its own hold
	local function visitMeal(player: Inst, at: string?, seatKey: string?, seat: Inst?, t: number, pass: Pass)
		local meal: Meal? = meals[player]
		if at ~= nil and meal ~= nil and meal.key ~= at and not followed(player, meal, at, seatKey, seat, pass) then
			endRecords(player)
			meal = nil
		end
		if at ~= nil and meal == nil then
			meal = beginMeal(player, at, t)
		end
		if meal ~= nil then
			if at == meal.key then
				here(player, meal, t, pass)
			elseif runOut(player, meal, t) then
				closeMeal(player, true, tabs[player] ~= nil)
			end
		end
		local tab = tabs[player]
		if tab ~= nil then
			-- its orders go to the panel again when the player is back at its table
			tab.sent, tab.giftSent = nil, nil
			if runOut(player, tab, t) then
				closeTab(player, at ~= nil)
			end
		end
	end

	-- the tab at the tablet place `at` (FoodFollow.plan's Tab slot), beside the grill meal while its place holds: the
	-- tab there, followed there from another tablet place, or begun; the grill meal keeps its tickets, served at the
	-- grill, and lasts its hold
	local function visitTab(player: Inst, at: string, seatKey: string?, seat: Inst?, t: number, pass: Pass)
		local was = tabs[player]
		if was ~= nil and was.key ~= at and not followed(player, was, at, seatKey, seat, pass) then
			closeTab(player, false)
		end
		local tab = tabs[player]
		if tab == nil then
			tab = FoodState.newMeal(at, t, player.UserId)
			tabs[player] = tab
		end
		here(player, tab, t, pass)
		local meal = meals[player]
		if meal ~= nil then
			-- its orders go to the panel again when the player is back at the grill
			meal.sent, meal.giftSent = nil, nil
			if runOut(player, meal, t) then
				closeMeal(player, true, true)
			end
		end
	end

	-- Revalidate the exact standing surface on each visit pass.
	local function standingAt(player: Inst, seatKey: string?, seat: Inst?): string?
		local selected = st.standing[player]
		if selected ~= nil then
			local dest = world.destination(player, selected.key)
			if seat == nil and dest ~= nil and FoodState.selected(st, player, dest) then
				return selected.key
			else
				st.standing[player] = nil
				local record = FoodState.mealAt(st, player, selected.key)
				-- An automatic transfer carries the open MENU. Otherwise close it now,
				-- even when a held grill will keep the tab for a little longer.
				if player.Parent ~= nil and seatKey ~= selected.key and record ~= nil then
					if seatKey == nil and record.checked then
						return nil
					end
					if seatKey ~= nil and not record.checked and openItems(player, selected.key) > 0 then
						return nil
					end
					MenuServer.showMenu(player, nil)
				end
			end
		end
		return nil
	end

	local function stepPlayer(player: Inst, t: number, pass: Pass)
		local seatKey, seat = world.seatOf(player)
		local placeKey = Setting.placeOf(player)
		local standing = standingAt(player, seatKey, seat)
		local active = if seatKey ~= nil then seatKey else standing
		local at = FoodFollow.tableAt(seatKey, isPlace(seatKey), placeKey, standing)
		-- End a checked visit before the same key can be reused or a tab promoted.
		local tab = tabs[player]
		if tab ~= nil and FoodFollow.endsChecked(tab.checked, tab.key, active) then
			closeTab(player, at ~= nil)
		end
		local meal: Meal? = meals[player]
		if meal ~= nil and FoodFollow.endsChecked(meal.checked, meal.key, active) then
			closeMeal(player, true, at ~= nil)
			meal = nil
		end
		local plan = FoodFollow.plan({
			at = at,
			atIsPlace = isPlace(at),
			placeKey = placeKey,
			mealKey = if meal ~= nil then meal.key else nil,
			mealIsPlace = meal ~= nil and isPlace(meal.key),
			hasTab = tabs[player] ~= nil,
		})
		if plan.slot == SLOT.Tab and at ~= nil then
			visitTab(player, at, active, seat, t, pass)
		else
			if plan.promote then
				promote(player, at)
			elseif plan.tabReturns and at ~= nil then
				returnTab(player, at, active, seat, pass)
			end
			visitMeal(player, at, active, seat, t, pass)
		end
		local k = kept[player]
		if k ~= nil and not carries(player, k.meal.origin, nil) then
			endKept(player)
		end
	end

	-- Resolve only the explicitly requested tablet. The same pass as the regular visit tick
	-- reconciles holds and transfers before the kitchen can accept the order.
	local function selectAt(player: Inst, key: string): boolean
		local dest = world.destination(player, key)
		if dest == nil then
			return false
		end
		local selected = st.standing[player]
		if
			selected ~= nil
			and selected.key == key
			and dest.seat == nil
			and not FoodState.selected(st, player, dest)
		then
			return false
		end
		if dest.seat == nil then
			st.standing[player] = { key = key, anchor = dest.anchor, surface = dest.surface }
		else
			st.standing[player] = nil
		end
		stepPlayer(player, world.now(), { selecting = true, says = {}, panels = {} })
		return FoodState.mealAt(st, player, key) ~= nil
	end

	local function step(t: number): Says
		local pass: Pass = { says = {}, panels = {} }
		for _, player in Players:GetPlayers() do
			stepPlayer(player, t, pass)
		end
		if next(pass.panels) ~= nil then
			publish(pass)
		end
		return pass.says
	end

	-- a CHEF, spill or bite note for the player that is lost (`why`), warned once until their next meal
	local function lost(player: Inst, why: string)
		if not warned[player] then
			warned[player] = true
			warn("FoodMeals: " .. why .. " for " .. player.Name .. ": not counted")
		end
	end

	-- An open meal counts the eater's bites. After departure only a bite from the retained meal qualifies.
	local function bite(player: Inst, source: Inst)
		local meal = creditMeal(player)
		if meal == nil then
			lost(player, "a bite or sip outside a meal")
			return
		end
		if meals[player] == nil and (source == nil or not carries(player, meal.origin, source)) then
			lost(player, "a bite or sip unrelated to the kept meal")
			return
		end
		local before = meal.bites
		meal.bites += 1
		if MealMoon.fullness(before, meal.bites, E.Full.Bites) then
			player:SetAttribute(EatDepthNames.ATTR.MealFullAt, world.now())
		end
	end

	local function served(tray: any)
		local player = tray.owner
		if player == nil then
			return -- nobody's tray
		end
		-- the record at the tray's table (their tab's at a tablet place), else their meal; a gift owner ("Gift:...")
		-- has neither
		local meal = if type(tray.key) == "string" then FoodState.mealAt(st, player, tray.key) else nil
		if meal == nil then
			meal = meals[player]
		end
		if meal ~= nil then
			meal.served += 1
			if type(tray.payload) == "table" and type(tray.payload.basket) == "table" then
				for itemKey, n in FoodRules.basketOf(tray.payload.basket, menuItems, tray.items, T) do
					meal.items[itemKey] = (meal.items[itemKey] or 0) + n
				end
			end
		end
	end

	local function noteChef(actor: any, grilled: number, burnt: number): boolean
		local userId = MealMoon.userIdOf(actor)
		if userId == nil then
			return false -- an NPC's key or nobody: no player's meal
		end
		local player = Players:GetPlayerByUserId(userId)
		if player == nil then
			return false -- the player has left: their meal ended with them
		end
		local _, rec = creditMeal(player)
		if rec == nil then
			if MealMoon.staffSkips(false, onShift(player)) then
				return false -- a staff actor's piece: no meal, no warning
			end
			lost(player, "a CHEF piece outside a meal")
			return false
		end
		if not MealMoon.addChef(rec, grilled, burnt) then
			lost(player, "a CHEF note with counts that are not whole numbers")
			return false
		end
		for _ = 1, MealMoon.perfectPieces(meals[player] ~= nil, (world.seatOf(player)) ~= nil, grilled) do
			world.perfectEvent:Fire(player)
		end
		return true
	end

	local function noteSpill(player: Inst): number?
		local meal, rec = creditMeal(player)
		if meal == nil or rec == nil then
			lost(player, "a spill outside a meal")
			return nil
		end
		local count = MealMoon.addSpill(rec)
		spillEvent:Fire(player, meal.origin.id, count)
		return count
	end

	-- one more PERFECT piece for the eater's meal (MealMoon.perfectBite): "<mealId>:<n>", the n-th of the meal, or nil with
	-- no meal (warned once until the next) or at Kit.Profile.Perfect.Cap
	local function notePerfect(player: Inst): string?
		local meal, rec = creditMeal(player)
		if meal == nil or rec == nil then
			lost(player, "a PERFECT piece outside a meal")
			return nil
		end
		if not MealMoon.perfectBite(rec, Kit.Profile.Perfect.Cap) then
			return nil
		end
		return meal.origin.id .. ":" .. tostring(rec.perfect)
	end

	return {
		selectAt = selectAt,
		step = step,
		endMeal = function(player: Inst)
			st.standing[player] = nil
			endRecords(player)
		end,
		openAt = openAt,
		giftsAt = giftsAt,
		bite = bite,
		setCarries = function(fn: Carries)
			carries = fn
		end,
		originAt = function(player: Inst, key: string): FoodState.Origin?
			local meal = FoodState.mealAt(st, player, key)
			return if meal ~= nil then meal.origin else nil
		end,
		served = served,
		noteChef = noteChef,
		noteSpill = noteSpill,
		notePerfect = notePerfect,
		setOnShift = function(fn: ((player: Inst) -> boolean)?)
			onShiftFn = fn
		end,
		setFollow = function(fn: Follow)
			follow = fn
		end,
		mealIdOf = function(player: Inst): string?
			local meal = meals[player]
			if meal == nil or meal.served < 1 then
				return nil
			end
			return meal.origin.id
		end,
	}
end

return table.freeze(FoodMealsModule)
