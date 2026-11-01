--!strict
-- The players' meals and open orders (part of the food loop, Food.server). A meal is a player's sitting at a grill
-- table, from their first sit there to Kit.Food.Place.Hold after they last sat there (their place's hold;
-- Table.SittingGrace at a tablet place, which holds no place, or the place's hold while orders are open there:
-- FoodFollow.holdFor); seated at any grill, the meal is their place's table
-- (Setting.placeOf), so it stays there while they sit in another table's chair on an offer or after KEEP, and follows a
-- SWITCH (brief 22 item 38). A meal at a tablet place (no place) with orders open there follows the player to the
-- table they sit at next (FoodFollow.follows; the move is the follow hook's, FoodMoves.followFromTablet) instead of
-- ending. When it ends it drops the player's open tickets at its table and closes their panel, and fires MealComplete
-- (player, mealId, { items, bites, checked, chef, left }; left: when it ended, the server clock's seconds) if it had a served ticket and a bite or sip (FoodRules.mealComplete;
-- a bite or sip is a change of the character's SipAt). A meal whose hold runs out while the player carries a food or
-- drink tool from it (a Tool in their Backpack or character with Kit.Food.Tools.ToolAttr.MealKey its key, or carried
-- entries in ServerStorage.<CarriedFolder>/<UserId> waiting for a respawn's Tools) is kept (MealMoon.keeps, brief 37
-- answers 79, 80): its table side ends on time and the hold is not lengthened (MealComplete's `left` is then), its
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
--       world: FoodWorld's; st: FoodState's (its meals)
--   step(t) -> says             one pass over the players: meals begun, kept, ended, their orders and gifts sent;
--       returns key -> { onItsWay, checked } over the meals seated now (FoodTablets.notes)
--   endMeal(player)             ends the player's meal and its kept meal, if any (leaving)
--   openAt(player, key, tables?) -> { player, table, seated }   the open items at the table `key` (MenuData's Open;
--       brief 22 item 46): what the table holds, the items of every player's orders there still in progress plus the
--       delivered items on it not yet finished or cleared (TableHolds.count over Tables/<key>'s entries), the player's
--       (their orders, the entries carrying their Owner) and the table's; and its seated diners, at an Open table
--       Kit.Food.Open.CapDiners (so its TABLE cap is one diner's); `tables` caches the table's count per key within
--       one pass
--   joined(player)              watches the player's characters' SipAt for the meal's bites and sips
--   served(tray)                a player's delivered tray counts toward their meal wherever it was laid
--   noteChef(actor, grilled, burnt) -> boolean   CHEF (brief 22 item 43, interfaces C7): `grilled` pieces taken off
--       a grill done and `burnt` pieces burnt count for the player whose UserId `actor` is (a grill piece's actor, the
--       last to place or flip it: GrillPiece.Actor), in their meal; FoodGrill calls it once per piece, at the moment
--       the piece's outcome is settled (grilled 1 when a Done piece is taken off the grill, burnt 1 on its Burn). An
--       NPC's key or nobody counts for no meal (false, quietly); a player with no meal, or counts that are not whole
--       numbers, warns once until their next meal. MealComplete's `chef` is the meal's { grilled, burnt } (MealMoon)
--   setFollow(fn)               the follow from a tablet place: fn(player, fromKey, toKey, toSeat?) moves the meal to
--       toKey (FoodMoves.followFromTablet); unset, such a meal ends as any other. An error in it warns, and the meal
--       ends unless it had moved
--   noteSpill(player) -> number?   SPILL (item 43, C7): one more spill in the player's meal; fires the Spill event
--       ServerStorage.<Eat.ServerFolder>.<Table.SpillEvent> (player, mealId, count) and returns the count, or nil with
--       a warning (once until their next meal) when they have no meal. The profile decides the debit
--       (ProfileRules.spill)
-- The Spill event is made fresh here, beside MealComplete. Each meal's MOON record (MealMoon) is kept beside the meal
-- and dropped with it.
-- Values: Kit.Food.Table (SittingGrace, SpillEvent), Kit.Food.Place.Hold, Kit.Food.Eat.SipAtAttribute, Kit.Food.Menu,
-- Kit.Food.Tools (CarriedFolder, ToolAttr: Id, MealKey).
local FoodState = require("./FoodState")
local FoodFollow = require("./FoodFollow")
local MealMoon = require("./MealMoon")
local TableHolds = require("./TableHolds")
local FoodNames = require("./FoodNames")
local EatNames = require("./EatNames")

-- the shared state's types (FoodState's)
type State = FoodState.State
type Meal = FoodState.Meal

-- Players and characters, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only
-- real problems
type Inst = any

-- the class names a carried tool is found by
local CLASS = table.freeze({ Tool = "Tool", Backpack = "Backpack" })

-- an ended meal kept for its carried tools (MealMoon.keeps), with its MOON record
type Kept = { meal: Meal, rec: MealMoon.Record?, left: number }

export type Open = { player: number, table: number, seated: number }
export type Follow = (player: Inst, fromKey: string, toKey: string, toSeat: Inst?) -> ()

export type FoodMeals = {
	step: (t: number) -> { [string]: { onItsWay: boolean, checked: boolean } },
	endMeal: (player: Inst) -> (),
	openAt: (player: Inst, key: string, tables: { [string]: number }?) -> Open,
	joined: (player: Inst) -> (),
	served: (tray: any) -> (),
	noteChef: (actor: any, grilled: number, burnt: number) -> boolean,
	noteSpill: (player: Inst) -> number?,
	setFollow: (fn: Follow) -> (),
}

local FoodMealsModule = {}

function FoodMealsModule.new(m: any, world: any, st: State): FoodMeals
	local Kit, Tables, Setting, FoodRules, MenuServer, FoodBus, Kitchen =
		m.Kit, m.Tables, m.Setting, m.FoodRules, m.MenuServer, m.FoodBus, m.Kitchen
	local T, E = Kit.Food.Table, Kit.Food.Eat
	local Players = game:GetService("Players")
	local meals, menuItems = st.meals, world.menuItems

	-- each meal's MOON record (MealMoon), made with the meal and dropped with it; `warned` holds the players warned of
	-- a CHEF or spill note with no meal, cleared when their next meal begins
	local moon: { [Inst]: MealMoon.Record } = {}
	local warned: { [Inst]: boolean } = {}
	-- each player's ended meal kept for the tools they carry from it (one at most, and only while they have no meal)
	local kept: { [Inst]: Kept } = {}
	local TA = Kit.Food.Tools.ToolAttr
	local ServerStorage = game:GetService("ServerStorage")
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

	-- the food and drink Tools under `holder` (ToolAttr.Id set): how many, their meal keys added to `keys`
	local function toolsIn(holder: Inst?, keys: { string }): number
		if holder == nil then
			return 0
		end
		local n = 0
		for _, child in holder:GetChildren() do
			if child:IsA(CLASS.Tool) and child:GetAttribute(TA.Id) ~= nil then
				n += 1
				local key = child:GetAttribute(TA.MealKey)
				if type(key) == "string" then
					table.insert(keys, key)
				end
			end
		end
		return n
	end

	-- the meal keys of the player's carried tools, and whether a reissue is pending (more carried entries than Tools)
	local function carried(player: Inst): ({ string }, boolean)
		local keys = {}
		local tools = toolsIn(player:FindFirstChildOfClass(CLASS.Backpack), keys) + toolsIn(player.Character, keys)
		local root = ServerStorage:FindFirstChild(Kit.Food.Tools.CarriedFolder)
		local mine = if root ~= nil then root:FindFirstChild(tostring(player.UserId)) else nil
		return keys, #m.TableItems.entries(mine) > tools
	end

	-- MealComplete for an ended meal, when it earned one; `left`: when its table side ended
	local function complete(player: Inst, meal: Meal, rec: MealMoon.Record?, left: number)
		if FoodRules.mealComplete(meal) then
			world.mealEvent:Fire(player, FoodRules.mealId(meal.key, player.UserId, meal.startMs), {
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

	-- ends the player's meal: its tickets and panel at once, its MealComplete now or, `mayKeep` and a tool carried from
	-- it, when the kept meal ends (MealMoon.keeps)
	local function closeMeal(player: Inst, mayKeep: boolean)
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
		if mayKeep and MealMoon.keeps(meal.key, carried(player)) then
			kept[player] = { meal = meal, rec = rec, left = left }
		else
			complete(player, meal, rec, left)
		end
		if FoodBus.kitchen then
			-- only the meal's table's: food orders left at another table by a move of their place are that table's
			-- (item 38)
			Kitchen.drop(FoodBus.kitchen, player, meal.key)
		end
		if player.Parent then
			MenuServer.showMenu(player, nil)
		end
	end

	local function endMeal(player: Inst)
		closeMeal(player, false)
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
	local function openItems(player: Inst, key: string): number
		local n = 0
		if FoodBus.kitchen then
			for _, ticket in Kitchen.of(FoodBus.kitchen, player) do
				local payload = ticket.payload
				if
					ticket.key == key
					and type(payload) == "table"
					and type(payload.basket) == "table"
					and FoodRules.stateWord(ticket.state, T, ticket.chefPlate)
				then
					for _, count in FoodRules.basketOf(payload.basket, menuItems, ticket.items, T) do
						n += count
					end
				end
			end
		end
		return n
	end

	-- what one delivered item lays beside itself without being an item (a drink's bottle), and the entries one item lays
	-- (banchan: a pair a round), for TableHolds
	local holdsCfg = {
		free = { [EatNames.KIND.Bottle] = true },
		per = { [FoodNames.KIND.Banchan] = T.BanchanPer },
	}
	-- the delivered items on the table `key` (item 46): the player's and every one
	local function heldAt(player: Inst, key: string): (number, number)
		local A, levels = Kit.Food.Detail.Attr, Kit.Food.Models.Levels
		local held = {}
		for _, entry in m.TableItems.entries(world.tablesRoot:FindFirstChild(key)) do
			local item, kind, owner =
				entry:GetAttribute(A.FoodItem), entry:GetAttribute(A.FoodKind), entry:GetAttribute(A.Owner)
			table.insert(held, {
				item = if type(item) == "string" then item else nil,
				kind = if type(kind) == "string" then kind else nil,
				owner = if type(owner) == "number" then owner else nil,
				finished = FoodRules.finished(
					entry:GetAttribute(A.Level),
					entry:GetAttribute(A.Fill),
					entry:GetAttribute(A.Pieces),
					levels
				),
			})
		end
		return TableHolds.count(held, player.UserId, holdsCfg)
	end

	local function openAt(player: Inst, key: string, tables: { [string]: number }?): Open
		local heldMine, heldAll = heldAt(player, key)
		local mine = openItems(player, key) + heldMine
		local all = if tables ~= nil then tables[key] else nil
		if all == nil then
			-- every player's orders at the table, wherever their meal is (a standing diner at an Open table has none)
			local ordered = 0
			for _, other in Players:GetPlayers() do
				ordered += openItems(other, key)
			end
			local total = ordered + heldAll
			all = total
			if tables ~= nil then
				tables[key] = total
			end
		end
		local seated = if Tables.classOf(key) == Kit.Food.Table.Class.Open
			then Kit.Food.Open.CapDiners
			else #world.occupiedSeats(key)
		return { player = mine, table = all :: number, seated = seated }
	end

	-- Sends the player's open orders at their table (whether the check was asked for, and the open items `open`) when
	-- they changed; returns whether any is on its way to the table.
	local function openOrders(player: Inst, meal: Meal, open: Open): boolean
		local onItsWay = false
		local list, sig = {}, {}
		if FoodBus.kitchen then
			for _, ticket in Kitchen.of(FoodBus.kitchen, player) do
				local payload = ticket.payload
				if ticket.key == meal.key and type(payload) == "table" and type(payload.basket) == "table" then
					local word = FoodRules.stateWord(ticket.state, T, ticket.chefPlate)
					if word then
						table.insert(list, {
							id = ticket.id,
							items = FoodRules.basketOf(payload.basket, menuItems, ticket.items, T),
							state = word,
						})
						table.insert(sig, ticket.id .. word)
						onItsWay = onItsWay or word == Kit.Food.Menu.TabletNoteState
					end
				end
			end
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
	-- lists every grill { key, seated, number }.
	local function openGifts(player: Inst, meal: Meal, rows: { any })
		local on = FoodBus.giftRule ~= nil
		local targets = if on then FoodRules.giftTargets(rows, meal.key, Kit.Food.Menu) else {}
		local signature = FoodRules.giftSignature(on, targets)
		if signature ~= meal.giftSent then
			meal.giftSent = signature
			MenuServer.showGifts(player, on, targets)
		end
	end

	-- every grill's { key, seated (the diners on its seats), number (its plate's: Setting.numberOf) }, for the gift
	-- lists
	local function grillRows(): { any }
		local rows = {}
		for _, key in Tables.all() do
			table.insert(rows, { key = key, seated = #world.occupiedSeats(key), number = Setting.numberOf(key) })
		end
		return rows
	end

	-- a meal at a tablet place with orders open there follows the player to `key` (FoodFollow.follows) through the
	-- follow hook; true when the meal is at `key` now. toSeat: the seat they sit on there, else their place's seat
	local function followed(player: Inst, meal: Meal, key: string, seatKey: string?, seat: Inst?): boolean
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
		end, player, fromKey, key, toSeat)
		return meal.key == key
	end

	local function step(t: number): { [string]: { onItsWay: boolean, checked: boolean } }
		local says, rows, tables = {}, nil, {}
		for _, player in Players:GetPlayers() do
			-- at a grill the meal is the player's place's (Setting.placeOf), so it follows a SWITCH and stays at their
			-- table while they sit in another's chair on an offer or after KEEP (item 38); a tablet place keeps the
			-- seated rule
			local seatKey, seat = world.seatOf(player)
			local key = if seatKey and not Tables.placeOf(seatKey) then Setting.placeOf(player) or seatKey else seatKey
			local meal: Meal? = meals[player]
			if key and meal and meal.key ~= key and not followed(player, meal, key, seatKey, seat) then
				endMeal(player)
				meal = nil
			end
			if key and not meal then
				endKept(player)
				meal = FoodState.newMeal(key, t)
				meals[player] = meal
				moon[player] = MealMoon.new()
				warned[player] = nil
			end
			if meal then
				if key == meal.key then
					meal.lastAt = t
					local onItsWay = openOrders(player, meal, openAt(player, key, tables))
					rows = rows or grillRows()
					openGifts(player, meal, rows :: { any })
					local say = says[key] or { onItsWay = false, checked = false }
					say.onItsWay, say.checked = say.onItsWay or onItsWay, say.checked or meal.checked
					says[key] = say
				else
					-- the meal lasts while their place holds; a tablet place holds none, but its open orders hold the
					-- meal as a place would, so it can follow the player to the table they walk to (FoodFollow.holdFor)
					local isPlace = Tables.placeOf(meal.key) ~= nil
					local open = if isPlace then openItems(player, meal.key) else 0
					if t - meal.lastAt >= FoodFollow.holdFor(isPlace, open, T.SittingGrace, Kit.Food.Place.Hold) then
						closeMeal(player, true)
					end
				end
			end
			local k = kept[player]
			if k ~= nil and not MealMoon.keeps(k.meal.key, carried(player)) then
				endKept(player)
			end
		end
		return says
	end

	-- a CHEF, spill or bite note for the player that is lost (`why`), warned once until their next meal
	local function lost(player: Inst, why: string)
		if not warned[player] then
			warned[player] = true
			warn("FoodMeals: " .. why .. " for " .. player.Name .. ": not counted")
		end
	end

	-- a bite or sip: the character's SipAt changes (the Eat slice and the tools' Use set it), counted on the eater's
	-- meal (creditMeal); the connection goes with the character
	local function watch(player: Inst, character: Inst)
		character:GetAttributeChangedSignal(E.SipAtAttribute):Connect(function()
			local meal = creditMeal(player)
			if meal ~= nil then
				meal.bites += 1
			else
				lost(player, "a bite or sip outside a meal")
			end
		end)
	end
	-- the connection goes with the player
	local function joined(player: Inst)
		if player.Character then
			watch(player, player.Character)
		end
		player.CharacterAdded:Connect(function(c)
			watch(player, c)
		end)
	end

	local function served(tray: any)
		local player = tray.owner
		local meal = if player ~= nil then meals[player] else nil -- a gift owner ("Gift:...") or nil has no meal
		if meal then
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
			lost(player, "a CHEF piece outside a meal")
			return false
		end
		if not MealMoon.addChef(rec, grilled, burnt) then
			lost(player, "a CHEF note with counts that are not whole numbers")
			return false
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
		spillEvent:Fire(player, FoodRules.mealId(meal.key, player.UserId, meal.startMs), count)
		return count
	end

	return {
		step = step,
		endMeal = endMeal,
		openAt = openAt,
		joined = joined,
		served = served,
		noteChef = noteChef,
		noteSpill = noteSpill,
		setFollow = function(fn: Follow)
			follow = fn
		end,
	}
end

return table.freeze(FoodMealsModule)
