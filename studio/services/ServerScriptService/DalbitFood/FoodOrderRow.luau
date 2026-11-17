--!strict
-- The order row's publisher (part of the food loop, FoodTablets; brief 71; docs/detail-notes/71/order-row-design.md
-- sections 2 to 5): each ordering tablet's open items, as the row the clients draw over it. The one owner of the
-- tablet Model's OrderRowRules.ATTR.Row attribute: a JSON string (OrderRowRules.encode) of the table's entries, oldest
-- ticket first, written only when it differs from what that Model last got (nothing per frame). The attribute is unset
-- until the tablet first has an entry; once it has had one, an empty row is "[]". Every grill tablet and every tablet
-- place's tablet is covered, NPC parties' tickets included (the kitchen's own ticket list is read, by ticket.key); a
-- table with no tablet Model (an NPC seat group, a place with no tablet) has no row. All the logic is OrderRowFeed's
-- (phases from FoodRules.stateWord, the panel's mapping; stamps in workspace:GetServerTimeNow() terms); this module reads
-- what the feed cannot: the tablets in FoodState, the carry's route and the Delivered event.
--
--   FoodOrderRow.new(m, world, st) -> FoodOrderRow   m: { Kit, FoodRules, MenuServer, FoodBus, Kitchen, Tables, shared
--       (ReplicatedStorage.DalbitFood) }; world: FoodWorld's (now, menuItem); st: FoodState's
--   step()                  one pass: every tablet's row written when it changed; connects FoodBus.Delivered the first
--       time the bus has a kitchen (its entries then Land and stay LandedFlash + FadeSeconds)
--   usePickups(pickup)      the carry's start: FoodTray.pickup (a ticket's latest trayFor). Until it is set, a ticket's
--       carry starts when it is first seen Loading or Carried, warned once
--   reset()                 forgets every ticket and warning (a new Building: ticket ids restart)
-- The carry's length (once per pickup, from the trays' position then): the straight line from the tray to the tablet
-- times Kit.Food.OrderRow.Detour at Kit.Npc.WalkSpeed; a lift tray adds the legs to the service lift's main-floor stand
-- and from its stand on the tablet's floor, and Kitchen.ride's seconds between. Without a position or the lift module
-- it is Kit.Food.OrderRow.CarryFallback, warned once. Every warning is once per cause.
-- Values: Kit.Food.OrderRow, Kit.Food.Table (TicketState), Kit.Npc.WalkSpeed, Kit.Lifts.MAIN.
local FoodState = require("./FoodState")
local OrderRowFeed = require("./OrderRowFeed")

type State = FoodState.State

-- the shared rules and the lift's module, from their fixed places (types only, never run from here)
type Rules = typeof(require(game.ReplicatedStorage.DalbitFood.OrderRowRules))
type ServiceLift = typeof(require(game.ServerScriptService.DalbitLifts.ServiceLift))

-- the modules found here that FoodNames does not name
local NAMES = table.freeze({ Rules = "OrderRowRules", Lifts = "DalbitLifts", ServiceLift = "ServiceLift" })

-- Instances and CFrames, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only
-- real problems
type Inst = any

export type Pick = OrderRowFeed.Pick

export type FoodOrderRow = {
	step: () -> (),
	usePickups: (pickup: (id: number) -> Pick?) -> (),
	reset: () -> (),
}

local FoodOrderRowModule = {}

function FoodOrderRowModule.new(m: any, world: any, st: State): FoodOrderRow
	local Kit, FoodRules, MenuServer, FoodBus, Kitchen, Tables =
		m.Kit, m.FoodRules, m.MenuServer, m.FoodBus, m.Kitchen, m.Tables
	local CFG, T = Kit.Food.OrderRow, Kit.Food.Table
	local ServerScriptService = game:GetService("ServerScriptService")
	local rules = require(m.shared:WaitForChild(NAMES.Rules)) :: Rules
	local book = OrderRowFeed.newBook()
	local warned: { [string]: boolean } = {}
	local delivered: Inst? = nil -- FoodBus.Delivered's connection, once there is a kitchen

	local function warnOnce(id: string, why: string)
		if warned[id] == nil then
			warned[id] = true
			warn(why)
		end
	end

	local liftModule: ServiceLift? = nil
	local liftTried = false
	-- the service lift's module, found as Life finds it, or nil (warned once)
	local function serviceLift(): ServiceLift?
		if not liftTried then
			liftTried = true
			local lifts = ServerScriptService:FindFirstChild(NAMES.Lifts)
			local module = if lifts ~= nil then lifts:FindFirstChild(NAMES.ServiceLift) else nil
			local ok, lift = false, nil
			if module ~= nil then
				ok, lift = pcall(require, module)
			end
			if ok and lift ~= nil then
				liftModule = lift :: ServiceLift
			else
				warnOnce(
					"lift",
					"FoodOrderRow: no ServiceLift module; a lower-floor tray's carry is its fallback length"
				)
			end
		end
		return liftModule
	end

	local function flat(a: Vector3, b: Vector3): number
		return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
	end

	-- where a lift's stand is on a floor, or nil
	local function standAt(lift: ServiceLift, floor: string?): Vector3?
		if floor == nil then
			return nil
		end
		local ok, at = pcall(lift.stand, floor)
		return if ok then (at :: CFrame).Position else nil
	end

	-- the straight-line legs of the carry from where its tray is now to the tablet at `to`
	local function legsOf(ticket: OrderRowFeed.Ticket, from: Vector3, to: Vector3): OrderRowFeed.Legs
		if not ticket.lift then
			return { direct = flat(from, to) }
		end
		local lift = serviceLift()
		local main = if lift ~= nil then standAt(lift, Kit.Lifts.MAIN) else nil
		local floor = if lift ~= nil then standAt(lift, ticket.floor) else nil
		local ride = Kitchen.ride(FoodBus.kitchen.cfg, ticket.floor)
		return {
			toLift = if main ~= nil then flat(from, main) else nil,
			fromLift = if floor ~= nil then flat(floor, to) else nil,
			ride = ride,
		}
	end

	local cfg: OrderRowFeed.Cfg = {
		Phase = rules.PHASE,
		ClassItem = CFG.ClassItem,
		LandedFlash = CFG.LandedFlash,
		FadeSeconds = CFG.FadeSeconds,
		Detour = CFG.Detour,
		CarryFallback = CFG.CarryFallback,
		WalkSpeed = Kit.Npc.WalkSpeed,
	}

	-- the carry's seconds for a ticket whose trays were just taken: nil while its tray is not on the server's body yet
	-- (the feed asks again next step), the fallback when the route can't be known
	local function carry(ticket: OrderRowFeed.Ticket, pick: OrderRowFeed.Pick): number?
		local tray: Inst = nil
		for _, candidate in pick.trays do
			if candidate:IsDescendantOf(workspace) then
				tray = candidate
				break
			end
		end
		local s = if type(ticket.key) == "string" then st.tables[ticket.key] else nil
		local tablet: Inst = if s ~= nil then s.tablet else nil
		if tray == nil then
			return nil
		elseif tablet == nil or tablet == false then
			warnOnce(
				"route " .. ticket.id,
				"FoodOrderRow: ticket " .. ticket.id .. "'s table has no tablet; the fallback length"
			)
			return cfg.CarryFallback
		end
		local legs = legsOf(ticket, tray:GetPivot().Position, tablet:GetPivot().Position)
		local seconds = OrderRowFeed.carrySeconds(legs, cfg)
		if seconds == nil then
			warnOnce(
				"route " .. ticket.id,
				"FoodOrderRow: ticket " .. ticket.id .. "'s carry route is unknown; the fallback length"
			)
			return cfg.CarryFallback
		end
		return seconds
	end

	local deps: OrderRowFeed.Deps = {
		stateWord = function(state: string, chefPlate: boolean?): string?
			return FoodRules.stateWord(state, T, chefPlate)
		end,
		sentWord = T.TicketState[Kitchen.STATE.Held],
		basketOf = function(basket: { [string]: number }, classes: { [string]: number }): { [string]: number }
			return FoodRules.basketOf(basket, MenuServer.items, classes, T)
		end,
		known = function(item: string): boolean
			return world.menuItem(item) ~= nil
		end,
		pickup = nil,
		fallbackStates = { [Kitchen.STATE.Loading] = true, [Kitchen.STATE.Carried] = true },
		carry = carry,
		warn = warnOnce,
	}

	local function clock(): OrderRowFeed.Clock
		return { os = os.clock(), server = world.now() }
	end

	-- a tray FoodBus.Delivered hands on lands its entries
	local function onDelivered(tray: OrderRowFeed.Tray)
		OrderRowFeed.delivered(book, tray, clock(), cfg, deps)
	end

	local function publish(model: Inst, entries: { OrderRowFeed.Entry }?)
		local list = if entries ~= nil then entries else {}
		-- what this Model last got is its own attribute: a rebuilt tablet is a new Model with none
		local last = model:GetAttribute(rules.ATTR.Row)
		if last == nil and #list == 0 then
			return
		end
		local encoded = rules.encode(list)
		if encoded ~= last then
			model:SetAttribute(rules.ATTR.Row, encoded)
		end
	end

	-- a ticket's table with no tablet Model is silent where none is expected: an NPC seat group, a place with no tablet
	local function warnNoTablet(key: string)
		if Tables.grillOf(key) ~= nil or (Tables.placeOf(key) ~= nil and Tables.hasTablet(key)) then
			warnOnce("tablet " .. key, "FoodOrderRow: " .. key .. " has orders but no tablet to show them on")
		end
	end

	local function step()
		local kitchen = FoodBus.kitchen
		if kitchen == nil then
			return
		end
		if delivered == nil and FoodBus.Delivered ~= nil then
			-- lasts as long as this script, as FoodTablets' JobDone connection does
			delivered = FoodBus.Delivered.Event:Connect(onDelivered)
		end
		local byKey = OrderRowFeed.step(book, kitchen.tickets, clock(), cfg, deps)
		for key, s in st.tables do
			local tablet: Inst = s.tablet
			if typeof(tablet) == "Instance" then
				publish(tablet, byKey[key])
			end
		end
		for key in byKey do
			local s = st.tables[key]
			if s == nil or typeof(s.tablet) ~= "Instance" then
				warnNoTablet(key)
			end
		end
	end

	return {
		step = step,
		usePickups = function(pickup: (id: number) -> OrderRowFeed.Pick?)
			deps.pickup = pickup
		end,
		reset = function()
			OrderRowFeed.reset(book)
			table.clear(warned)
		end,
	}
end

return table.freeze(FoodOrderRowModule)
