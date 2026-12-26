--!strict
-- Moving and ending a place (part of the food loop, Food.server; brief 22 items 38 and 41). Moving a place to another
-- table (Setting.onMoved): the meal, the held glass or bottle, the player's own drinks (Owner theirs, a
-- Table.PersonalClasses class) and their open drink orders follow (FoodBus.move: a ticket holding other classes too is
-- split); when the old table is left with nobody seated or held and nobody else sits at the new one (FoodRules.shared),
-- all its open orders, its grill pieces (as many as the new grill holds, the rest onto the player's plate) and its
-- table food follow, and the old table resets to its empty setting. Otherwise the shared things stay and clear as
-- usual. One diner's place ending while the table stays sat (Setting.onEnded): the pieces on their plate go with it.
-- Leaving a tablet place (FoodFollow: the meal or tab there had open orders, and the player sat at another table): the
-- record at fromKey (FoodState.mealAt: their meal, or their tab beside a held grill place) and the MENU panel follow, their own drinks' tickets follow (as a move whose shared things stay), and the player is
-- told what followed and what stayed (FoodNotice, m.notice). A ticket that could not move is told and warned in either
-- move.
--
--   FoodMoves.new(m, world, st, lay, grill, tablets) -> FoodMoves   m: { Kit, Tables, Setting, FoodRules, MenuServer,
--       FoodBus, Grill, TableItems, notice (FoodNotice's) }; world: FoodWorld's; st: FoodState's; lay: FoodLay's;
--       grill: FoodGrill's; tablets: FoodTablets'
--   connect()                   registers placeMoved with Setting.onMoved and placeEnded with Setting.onEnded (when
--       Setting has it), each in a pcall that warns
--   placeMoved(player, fromKey, toKey, toSeat, info)   / placeEnded(diner, key, seat?)
--   followFromTablet(player, fromKey, toKey, toSeat?, selecting)   the follow from a tablet place (FoodMeals calls it when
--       FoodFollow.follows); toSeat the seat at toKey the player sits on or holds
-- Values: Kit.Food.Table, Kit.Food.Eat (HeldName, Piece), Kit.Food.Detail (Attr, SeatRef).
local FoodNames = require("./FoodNames")
local FoodState = require("./FoodState")
local FoodFollow = require("./FoodFollow")
local FoodNotice = require("./FoodNotice")

-- the shared state's types (FoodState's)
type State = FoodState.State

local KIND = FoodNames.KIND

-- Players, Seats and entries, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports
-- only real problems
type Inst = any

export type FoodMoves = {
	connect: () -> (),
	placeMoved: (player: Inst, fromKey: string, toKey: string, toSeat: Inst, info: any) -> (),
	placeEnded: (diner: Inst, key: string, seat: Inst?) -> (),
	followFromTablet: (player: Inst, fromKey: string, toKey: string, toSeat: Inst?, selecting: boolean) -> (),
}

local FoodMovesModule = {}

function FoodMovesModule.new(m: any, world: any, st: State, lay: any, grill: any, tablets: any): FoodMoves
	local Kit, Tables, Setting, FoodRules, MenuServer, FoodBus, Grill, TableItems =
		m.Kit, m.Tables, m.Setting, m.FoodRules, m.MenuServer, m.FoodBus, m.Grill, m.TableItems
	local T, E, A = Kit.Food.Table, Kit.Food.Eat, Kit.Food.Detail.Attr
	local tablesRoot, menuItems = world.tablesRoot, world.menuItems
	local notice: FoodNotice.Notice = m.notice

	-- the player's open orders at fromKey: their own drinks, or every one when the shared things follow
	-- (FoodRules.ticketMove, FoodBus.move). Returns the tickets moved, the ones that should have moved and could not,
	-- and the player's own that stay at fromKey whole or in part (including booth service)
	local function moveOrders(
		player: Inst,
		fromKey: string,
		toKey: string,
		toSeat: Inst,
		shared: boolean
	): (number, number, number)
		local moved, failed, stayed = 0, 0, 0
		local k = FoodBus.kitchen
		if k ~= nil and FoodBus.move ~= nil then
			local place = tablets.placeOf(toKey)
			local tablet = Tables.placeOf(toKey) ~= nil
			local destination = if tablet then world.destination(player, toKey) else nil
			local tower = world.menuItem(Kit.Bars.Tower.Item)
			local tickets: { { key: string, owner: any } } = k.tickets
			for _, ticket in table.clone(tickets) do
				if ticket.key == fromKey then
					local how, classes = FoodRules.ticketMove(ticket, player, shared, T, tower, place)
					if
						how ~= nil
						and (not tablet or destination ~= nil)
						and FoodBus.move(ticket, classes, toKey, toSeat, place, destination) ~= nil
					then
						moved += 1
					elseif how ~= nil then
						failed += 1
					end
					-- a split leaves the rest of the ticket (its classes are the part that moved)
					if ticket.owner == player and (how == nil or classes ~= nil) then
						stayed += 1
					end
				end
			end
		end
		return moved, failed, stayed
	end

	-- tickets that should have moved and did not: the server is warned (the player is told by the caller)
	local function warnLost(player: Inst, fromKey: string, toKey: string, failed: number)
		if failed > 0 then
			warn(
				"FoodMoves: "
					.. failed
					.. " of "
					.. tostring(player)
					.. "'s orders stay at "
					.. fromKey
					.. ": FoodBus.move found no way to "
					.. toKey
			)
		end
	end

	-- what is in their hand: a glass or bottle from the old table's food goes with them (the place glass went with the
	-- setting); the held copy names the table its entry is at now
	local function moveHeld(player: Inst, fromKey: string, toKey: string)
		local character = player.Character
		local copy = character and character:FindFirstChild(E.HeldName)
		local heldId = copy and copy:GetAttribute(A.ItemId)
		if heldId then
			local fromFolder = tablesRoot:FindFirstChild(fromKey)
			local entry = fromFolder and fromFolder:FindFirstChild(heldId)
			if entry then
				lay.relayEntry(entry, toKey)
			end
			entry = TableItems.find(toKey, heldId)
			if entry then
				copy:SetAttribute(A.TableKey, toKey)
			end
		end
	end

	-- the old grill's pieces: Grill.adopt at a free place of the new grate while it has room, the rest onto the player's
	-- plate as taken pieces
	local function moveGrill(fromKey: string, toKey: string, toSeat: Inst)
		local fromRec, toRec = Tables.grillOf(fromKey), Tables.grillOf(toKey)
		if fromRec and toRec then
			local t = world.now()
			local ids = {}
			for _, piece in fromRec.pieces do
				table.insert(ids, piece.id)
			end
			table.sort(ids)
			for _, id in ids do
				local piece = Grill.take(fromRec, id, t)
				grill.forget(fromKey, id)
				local at = if piece ~= nil then grill.freeAt(toKey, piece.cls, piece.len) else nil
				local adopted = if at ~= nil then Grill.adopt(toRec, piece, t, nil, at) else nil
				if adopted then
					grill.mirrorPlace(toKey, adopted)
				elseif piece then
					grill.onPlate(toKey, piece, toSeat)
				end
			end
		end
	end

	-- Setting.onMoved: the player's place went from table fromKey to toSeat at table toKey (Setting moved the setting
	-- and the pieces on their plate). Their meal follows; what is in their hand and their own drinks
	-- (FoodRules.personal) go to the new table; their open drink orders follow. When the old table's shared things
	-- follow too (FoodRules.shared): every open order there, the grill's pieces, and the table's food at the new
	-- table's spots (banchan only where it has no dishes); then the old table resets to its empty setting.
	local function placeMoved(player: Inst, fromKey: string, toKey: string, toSeat: Inst, info: any)
		local meal = FoodState.mealAt(st, player, fromKey)
		if meal ~= nil then
			meal.key = toKey
			meal.sent, meal.giftSent = nil, nil
		end
		-- a panel open at the old table goes on at the new one, so its orders and CHECK reach this meal
		MenuServer.follow(player, fromKey, toKey)
		local shared = FoodRules.shared(info, Setting.held(fromKey))
		local _, failed = moveOrders(player, fromKey, toKey, toSeat, shared)
		warnLost(player, fromKey, toKey, failed)
		if failed > 0 then
			notice.tell(player, FoodNotice.REASON.NotFollowed)
		end
		moveHeld(player, fromKey, toKey)
		-- their own drinks (not in another diner's hand)
		for _, entry in TableItems.entries(tablesRoot:FindFirstChild(fromKey)) do
			if
				entry:GetAttribute(A.Held) ~= true
				and FoodRules.personal(entry:GetAttributes(), player.UserId, menuItems, T, A)
			then
				lay.relayEntry(entry, toKey)
			end
		end
		if not shared then
			return
		end
		moveGrill(fromKey, toKey, toSeat)
		local hasDishes = #lay.banchanOf(toKey) > 0
		for _, entry in TableItems.entries(tablesRoot:FindFirstChild(fromKey)) do
			local kind = entry:GetAttribute(A.FoodKind)
			if entry:GetAttribute(A.Held) ~= true and kind ~= E.Piece and not (kind == KIND.Banchan and hasDishes) then
				lay.relayEntry(entry, toKey)
			end
		end
		FoodState.stateOf(st, fromKey).sat = false
		Setting.clear(fromKey)
		grill.clearTable(fromKey)
	end

	-- one diner's place ended while the table stays sat (item 41's stand after a CHECK, a diner leaving): the pieces on
	-- their plate go with it, as their setting returns to the empty one
	local function placeEnded(_diner: Inst, key: string, seat: Inst?)
		for _, entry in TableItems.entries(tablesRoot:FindFirstChild(key)) do
			if
				seat
				and entry:GetAttribute(A.FoodKind) == E.Piece
				and entry:GetAttribute(A.Held) ~= true
				and TableItems.read(entry)[Kit.Food.Detail.SeatRef] == seat
			then
				TableItems.remove(entry)
			end
		end
	end

	-- FoodFollow's move (FoodMeals.step, when the player sits at toKey with orders open at the tablet place fromKey):
	-- the meal goes to toKey, the panel follows, their own drinks' tickets follow (a tablet place shares nothing, so
	-- nothing else follows), and the player is told what followed and what stayed
	local function followFromTablet(player: Inst, fromKey: string, toKey: string, toSeat: Inst?, selecting: boolean)
		local meal = FoodState.mealAt(st, player, fromKey)
		if meal ~= nil then
			meal.key = toKey
			meal.sent, meal.giftSent = nil, nil
		end
		-- Explicit MENU opens the new panel itself. A second OpenMenu would toggle it shut.
		if not selecting then
			MenuServer.follow(player, fromKey, toKey)
		end
		local moved, failed, stayed = moveOrders(player, fromKey, toKey, toSeat, false)
		warnLost(player, fromKey, toKey, failed)
		for _, reason in FoodFollow.notices(moved, failed, stayed, FoodNotice.REASON) do
			notice.tell(player, reason)
		end
	end

	local function connect()
		-- a place's end leaves its plate when Setting has no onEnded
		if Setting.onEnded then
			Setting.onEnded(function(diner, key, seat)
				xpcall(placeEnded, function(err: any)
					warn("FoodMoves: ending a place at " .. tostring(key) .. ": " .. tostring(err))
				end, diner, key, seat)
			end)
		end
		Setting.onMoved(function(player, fromKey, toKey, toSeat, info)
			xpcall(placeMoved, function(err: any)
				warn(
					"FoodMoves: moving "
						.. tostring(player)
						.. "'s place from "
						.. tostring(fromKey)
						.. " to "
						.. tostring(toKey)
						.. ": "
						.. tostring(err)
				)
			end, player, fromKey, toKey, toSeat, info)
		end)
	end

	return {
		connect = connect,
		placeMoved = placeMoved,
		placeEnded = placeEnded,
		followFromTablet = followFromTablet,
	}
end

return table.freeze(FoodMovesModule)
