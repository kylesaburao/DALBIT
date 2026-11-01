--!strict
-- Moving and ending a place (part of the food loop, Food.server; brief 22 items 38 and 41). Moving a place to another
-- table (Setting.onMoved): the meal, the held glass or bottle, the player's own drinks (Owner theirs, a
-- Table.PersonalClasses class) and their open drink orders follow (FoodBus.move: a ticket holding other classes too is
-- split); when the old table is left with nobody seated or held and nobody else sits at the new one (FoodRules.shared),
-- all its open orders, its grill pieces (as many as the new grill holds, the rest onto the player's plate) and its
-- table food follow, and the old table resets to its empty setting. Otherwise the shared things stay and clear as
-- usual. One diner's place ending while the table stays sat (Setting.onEnded): the pieces on their plate go with it.
--
--   FoodMoves.new(m, world, st, lay, grill, tablets) -> FoodMoves   m: { Kit, Tables, Setting, FoodRules, MenuServer,
--       FoodBus, Grill, TableItems }; world: FoodWorld's; st: FoodState's; lay: FoodLay's; grill: FoodGrill's;
--       tablets: FoodTablets'
--   connect()                   registers placeMoved with Setting.onMoved and placeEnded with Setting.onEnded (when
--       Setting has it), each in a pcall that warns
--   placeMoved(player, fromKey, toKey, toSeat, info)   / placeEnded(diner, key, seat?)
-- Values: Kit.Food.Table, Kit.Food.Eat (HeldName, Piece), Kit.Food.Detail (Attr, SeatRef).
local FoodNames = (require(if script then script.Parent.FoodNames else "./FoodNames") :: any) :: typeof(require(
	"./FoodNames"
))
local FoodState = (require(if script then script.Parent.FoodState else "./FoodState") :: any) :: typeof(require(
	"./FoodState"
))

-- the shared state's types (FoodState's; a module's exported types reach only a plain require, which the place's
-- sibling require is not)
type State = typeof(FoodState.new())

local KIND = FoodNames.KIND

-- Players, Seats and entries, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports
-- only real problems
type Inst = any

export type FoodMoves = {
	connect: () -> (),
	placeMoved: (player: Inst, fromKey: string, toKey: string, toSeat: Inst, info: any) -> (),
	placeEnded: (diner: Inst, key: string, seat: Inst?) -> (),
}

local FoodMovesModule = {}

function FoodMovesModule.new(m: any, world: any, st: State, lay: any, grill: any, tablets: any): FoodMoves
	local Kit, Tables, Setting, FoodRules, MenuServer, FoodBus, Grill, TableItems =
		m.Kit, m.Tables, m.Setting, m.FoodRules, m.MenuServer, m.FoodBus, m.Grill, m.TableItems
	local T, E, A = Kit.Food.Table, Kit.Food.Eat, Kit.Food.Detail.Attr
	local tablesRoot, menuItems = world.tablesRoot, world.menuItems

	-- the player's open orders at fromKey: their own drinks, or every one when the shared things follow
	-- (FoodRules.ticketMove, FoodBus.move)
	local function moveOrders(player: Inst, fromKey: string, toKey: string, toSeat: Inst, shared: boolean)
		local k = FoodBus.kitchen
		if k and FoodBus.move then
			local place = tablets.placeOf(toKey)
			for _, ticket in table.clone(k.tickets) do
				if ticket.key == fromKey then
					local how, classes = FoodRules.ticketMove(ticket, player, shared, T)
					if how then
						(FoodBus.move :: any)(ticket, classes, toKey, toSeat, place)
					end
				end
			end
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

	-- the old grill's pieces: Grill.adopt while the new grill has room, the rest onto the player's plate as taken pieces
	local function moveGrill(fromKey: string, toKey: string, toSeat: Inst)
		local fromRec, toRec = Tables.grillOf(fromKey), Tables.grillOf(toKey)
		if fromRec and toRec then
			grill.spotsOf(toKey) -- the new grill's cap: no more pieces than its spots
			local t = world.now()
			local ids = {}
			for _, piece in fromRec.pieces do
				table.insert(ids, piece.id)
			end
			table.sort(ids)
			for _, id in ids do
				local piece = Grill.take(fromRec, id, t)
				grill.forget(fromKey, id)
				local adopted = piece and Grill.adopt(toRec, piece, t)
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
		local meal = st.meals[player]
		if meal and meal.key == fromKey then
			meal.key = toKey
			meal.sent, meal.giftSent = nil, nil
		end
		-- a panel open at the old table goes on at the new one, so its orders and CHECK reach this meal
		MenuServer.follow(player, fromKey, toKey)
		local shared = FoodRules.shared(info, Setting.held(fromKey))
		moveOrders(player, fromKey, toKey, toSeat, shared)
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

	local function connect()
		-- a place's end leaves its plate when Setting has no onEnded
		if Setting.onEnded then
			(Setting.onEnded :: any)(function(diner, key, seat)
				local ok, err = pcall(placeEnded, diner, key, seat)
				if not ok then
					warn("FoodMoves: ending a place at " .. tostring(key) .. ": " .. tostring(err))
				end
			end)
		end
		Setting.onMoved(function(player, fromKey, toKey, toSeat, info)
			local ok, err = pcall(placeMoved, player, fromKey, toKey, toSeat, info)
			if not ok then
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
			end
		end)
	end

	return {
		connect = connect,
		placeMoved = placeMoved,
		placeEnded = placeEnded,
	}
end

return table.freeze(FoodMovesModule)
