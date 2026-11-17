--!strict
-- The grill at the grill tables (part of the food loop, Food.server): the table's Grill record (Tables.grillOf) is the
-- truth; each piece is one server Part, its slab (FoodModels.slab: the cut's L by W by Kit.Food.Detail.SlabT),
-- Workspace.<folder>.Grills.<GrillKey>.Piece_<id> on a free spot of the cooking plane, carrying Grill.encode's
-- attributes and MeatClass: the clicks' target and the far look (near clients build the meat on it). A flip turns the
-- slab over about its long axis; a take removes it and lays the piece, frozen, as a Piece entry on the taker's plate
-- (Setting.plateOf's entry). Grill time is World.now().
--
--   FoodGrill.new(m, world, st) -> FoodGrill   m: { Kit, Tables, Setting, Grill, FoodModels,
--       TableItems }; puts its hand acts in EatGrill (EatHand's grill); world:
--       FoodWorld's; st: FoodState's
--   act.place(key, entryId) / act.flip(key, pieceId) / act.take(key, pieceId, seat?) -> piece?   the grill's three acts
--       (FoodNames.GRILL_ACT), on its record and its mirrors: place takes a piece off the MeatPlate entry entryId
--   onRemote(player, action, key, arg)   a player's Grill remote act: seated at that table (anyone seated there, any
--       piece; a take is credited as a hand's lift is: CHEF and a perfect piece for the piece's actor), Kit.Food.Eat.Gaps.grill apart; forgetPlayer(player) drops their rate record
--   npcGrill(key, rng) -> { action }   an NPC diner's turn (FoodBus.npcGrill): a strip placed when one fits the grill
--       and Table.NpcPlaceGap has passed, then Grill.npcStep's flips, takes (onto the plate of an
--       occupied seat that has one, FoodGrill.takerSeat; with none, the piece stays on the grill) and burns
--   help(key) -> action?        a passing server's flip (FoodBus.help, Grill.helpStep)
--   load(key) -> (pieces, plates)   what there is to grill: the pieces on the grill, the MeatPlates with meat left on the table
--   visit(key) -> number        an NPC server's tableside visit (FoodBus.visit, Grill.visitStep): neglected pieces turned, done
--       pieces taken onto the plate of an occupied seat that has one, at most Kit.Food.Grill.VisitPieces; the pieces
--       taken. No CHEF credit
--   turn(key, id, actor) -> piece?   a staff actor's turn: Grill.flip with the actor (a player's UserId), the slab turned
--   takeCredited(key, id, seat) -> piece?   a take onto seat's plate credited as the Grill remote's is (a Done piece's CHEF and a
--       perfect piece for the piece's actor); the staff visit's take
--   onClear(fn)                 fn(key) when clearTable ends a table's sitting
--   freeAt(key, cls, len) -> Pos?   a free place on the grate (GrillLay) for a piece of class cls that is len of its cut
--       long, nil when none: callers pass it as the piece's point, so a piece is never put where one lies
--   mirrorPlace(key, piece), forget(key, id), onPlate(key, piece, seat?)   a piece's slab placed, a slab gone, a taken
--       piece on a seat's plate (FoodMoves moves a grill's pieces with them)
--   clearTable(key)             every piece off the grill and every entry off the table (a sitting's end)
--   FoodGrill.takerSeat(seats, hasPlate, pick) -> seat?   pure: the seat an NPC's take lands at, drawn by pick(n) -> 1..n
--       among the seats where hasPlate(seat) (Setting.plateOf: never a placeless diner on another diner's held place);
--       nil when none has a plate
--   reset()                     forgets the grates' shapes (a new Building)
--   step(t)                     Grill v2's clock (C4), once a Table.Tick: Grill.step's flare-ups and SwapGrate on every
--       grill, the grill Part's flare and grate (Grill.encodeGrill), each piece's boost re-encoded, a burn's CHEF count
--       once per piece, and SwapGrate handed to onSwapGrate's fn
--   onSwapGrate(fn)             fn(key) when a grill's grate is due a swap (Food.server's wiring, FoodWire.grateSwap,
--       posts C6's SwapGrate job at the table's Grill spot)
--   swapGrate(key) -> boolean   the SwapGrate job's end (FoodBus.JobDone, FoodWire.grateSwap): Grill.swapGrate on key's
--       grill at server time, its Part re-encoded so the grate look cleans; false when key has no grill
--   setChef(fn)                 fn(actor, grilled, burnt) -> boolean, the CHEF tally (FoodMeals.noteChef): a Done
--       piece lifted off the grill counts (actor, 1, 0), a piece's burn (actor, 0, 1) once; sides never count
--   hand                        the hand's grill acts (6b3-B2, C2; FoodGrillHand's; EatHand reads them from EatGrill):
--       facts(key, pieceId) -> { side, needsCut, done }?, lift(key, pieceId, actor) -> piece? (Grill.take, its slab
--       gone), land(key, piece, at?, flip, actor) -> ok (Grill.adopt at the hand's point on the plane, turned over when
--       flip), placeStrip(key, platter, at?, actor) -> ok (a strip off a MeatPlate entry: Kit.Food.Hand.StripPieces of
--       its Pieces), placeSide(key, dish, cls, at?, actor) -> ok (a side: a mushroom plate's slice, a garlic dish's or
--       a kimchi morsel), cut(key, pieceId, at, actor) -> ok (Grill.cut; at 0..1 along the strip), room(key, slots) ->
--       boolean (Grill.fits), capacity(key) -> slots, douse(key) -> boolean (Grill.douse: water on a flare)
-- Every piece lies at a point on the plane: the hand's, else a free place on the grate (freeAt, GrillLay); a cut bite's
-- slab is its share of the strip's length long (FoodModels.slab).
-- Values: Kit.Food.Table (CutKind, GrillGap, NpcPlaceGap), Kit.Food.Eat (Piece, Gaps), Kit.Food.Grill,
-- Kit.Food.Models (Cuts, Plate), Kit.Food.Detail (Attr, SlabT).
local FoodNames = require("./FoodNames")
local FoodState = require("./FoodState")
local FoodGrillHand = require("./FoodGrillHand")
local EatGrill = require("./EatGrill")
local GrillLay = require("./GrillLay")

-- the shared state's types (FoodState's)
type State = FoodState.State
type TableState = FoodState.TableState

local KIND, RECIPE, PREFIX, GRILL_ACT, DONE =
	FoodNames.KIND, FoodNames.RECIPE, FoodNames.PREFIX, FoodNames.GRILL_ACT, FoodNames.DONE

local SIZE_TOLERANCE = 1e-4 -- studs: a slab whose length is within this of its piece's is not resized

-- Instances, Vector3s and Grill records, typed as any so the offline luau-analyze, which has no Roblox type
-- definitions, reports only real problems
type Inst = any
type Piece = any

export type Acts = {
	place: (key: string, id: any, seat: Inst?) -> Piece?,
	flip: (key: string, id: any, seat: Inst?) -> Piece?,
	take: (key: string, id: any, seat: Inst?) -> Piece?,
}

export type FoodGrill = {
	act: Acts,
	onRemote: (player: Inst, action: any, key: any, arg: any) -> (),
	forgetPlayer: (player: Inst) -> (),
	npcGrill: (key: string, r: any) -> { any },
	help: (key: string) -> any?,
	load: (key: string) -> (number, number),
	visit: (key: string) -> number,
	turn: (key: string, id: any, actor: any) -> Piece?,
	takeCredited: (key: string, id: any, seat: Inst?) -> Piece?,
	onClear: (fn: ((key: string) -> ())?) -> (),
	freeAt: (key: string, cls: string, len: number) -> GrillLay.Pos?,
	mirrorPlace: (key: string, piece: Piece) -> (),
	forget: (key: string, id: number) -> (),
	onPlate: (key: string, piece: Piece, seat: Inst?) -> (),
	clearTable: (key: string) -> (),
	reset: () -> (),
	step: (t: number) -> (),
	setChef: (fn: ((actor: any, grilled: number, burnt: number) -> boolean)?) -> (),
	onSwapGrate: (fn: ((key: string) -> ())?) -> (),
	swapGrate: (key: string) -> boolean,
	hand: { [string]: any },
}

local FoodGrillModule = {}

function FoodGrillModule.takerSeat(seats: { Inst }, hasPlate: (Inst) -> boolean, pick: (n: number) -> number): Inst?
	local plated = {}
	for _, seat in seats do
		if hasPlate(seat) then
			table.insert(plated, seat)
		end
	end
	if #plated == 0 then
		return nil
	end
	return plated[pick(#plated)]
end

function FoodGrillModule.new(m: any, world: any, st: State): FoodGrill
	local Kit, Tables, Setting, Grill, FoodModels, TableItems =
		m.Kit, m.Tables, m.Setting, m.Grill, m.FoodModels, m.TableItems
	local T, E, G, MODELS, A = Kit.Food.Table, Kit.Food.Eat, Kit.Food.Grill, Kit.Food.Models, Kit.Food.Detail.Attr
	local ACTION = Grill.ACTION
	local now, planOf, rng = world.now, world.planOf, world.rng

	local function stateOf(key: string): TableState
		return FoodState.stateOf(st, key)
	end
	local function log(message: string)
		warn(message)
	end

	-- ------------------------------------------------------------ the grill's mirrors
	-- a grill's cooking area (GrillLay's Shape) by key, kept until reset (a new Building)
	local shapeCache: { [string]: GrillLay.Shape } = {}
	local function shapeOf(key: string): GrillLay.Shape
		local shape = shapeCache[key]
		if shape == nil then
			local _, r, half, round = Tables.plane(key)
			shape = { round = round == true, r = r, hx = half.X, hz = half.Y }
			shapeCache[key] = shape
		end
		return shape
	end
	-- the largest cut's footprint: the grate's cell (GrillLay)
	local cell = { L = 0, W = 0 }
	for _, cut in MODELS.Cuts do
		cell.L, cell.W = math.max(cell.L, cut.L), math.max(cell.W, cut.W)
	end

	local function encode(inst: Inst, piece: Piece)
		for k, v in Grill.encode(piece) do
			inst:SetAttribute(k, v)
		end
	end

	-- the meat's tone class of a piece: its menu item's (MenuData's `meat`) when it names one, else its cut's
	local function meatClassOf(piece: Piece): string
		local item = world.menuItem(piece.cut)
		return (item and item.meat) or MODELS.Cuts[T.CutKind[piece.cls]].Class
	end

	-- the piece's slab, side 1 down, its foot at plan (x, y, z) turned by yaw
	local function buildPiece(parent: Inst, piece: Piece, x: number, y: number, z: number, yaw: number): Inst
		local cutKind = T.CutKind[piece.cls]
		local class = meatClassOf(piece)
		local cf = TableItems.pivot(x, y, z, yaw) * CFrame.new(0, Kit.Food.Detail.SlabT[cutKind] / 2, 0)
		local slab = FoodModels.slab(parent, PREFIX.Piece .. piece.id, cutKind, class, cf, piece.len)
		slab:SetAttribute(A.MeatClass, class)
		encode(slab, piece)
		return slab
	end

	-- the footprints of the pieces lying on a grill, for GrillLay
	local function takenOn(rec: any): { GrillLay.Rect }
		local out: { GrillLay.Rect } = {}
		for _, p in rec.pieces do
			if p.pos ~= nil then
				table.insert(out, GrillLay.rectOf(p.pos, p.len, MODELS.Cuts[T.CutKind[p.cls]]))
			end
		end
		return out
	end

	-- a free place on key's grate for a whole piece of class cls and share len of its cut (GrillLay), nil when none
	local function freeAt(key: string, cls: string, len: number): GrillLay.Pos?
		local rec = Tables.grillOf(key)
		if rec == nil then
			return nil
		end
		return GrillLay.free(shapeOf(key), len, MODELS.Cuts[T.CutKind[cls]], takenOn(rec), T.GrillGap, cell)
	end

	local function mirrorPlace(key: string, piece: Piece)
		local s = stateOf(key)
		local plane = Tables.plane(key)
		if piece.pos == nil then
			log("FoodGrill: piece " .. piece.id .. " has no place on " .. key .. "'s grate: it goes to the middle")
			Grill.lie(piece, { x = 0, z = 0 }, nil)
		end
		local x, y, z = planOf(FoodGrillHand.onPlane(plane, piece.pos))
		s.pieces[piece.id] = buildPiece(world.grillFolder(key), piece, x, y, z, world.bearing(plane.RightVector))
		s.shownDown[piece.id] = piece.down
	end

	-- a cut shortens a piece: its slab is that long about its new centre
	local function reshape(key: string, piece: Piece, slab: Inst)
		local length = FoodModels.slabLength(T.CutKind[piece.cls], piece.len)
		if math.abs(slab.Size.X - length) <= SIZE_TOLERANCE then
			return
		end
		slab.Size = Vector3.new(length, slab.Size.Y, slab.Size.Z)
		local plane = Tables.plane(key)
		if piece.pos ~= nil and plane ~= nil then
			local at = FoodGrillHand.onPlane(plane, piece.pos)
			slab.CFrame = CFrame.new(at.X, slab.Position.Y, at.Z) * (slab.CFrame - slab.Position)
		end
	end

	local function mirrorUpdate(key: string, piece: Piece)
		local s = stateOf(key)
		local slab = s.pieces[piece.id]
		if not slab then
			return
		end
		reshape(key, piece, slab)
		encode(slab, piece)
		if s.shownDown[piece.id] ~= piece.down then
			slab.CFrame *= CFrame.Angles(math.pi, 0, 0) -- over about its long axis, through its middle
			s.shownDown[piece.id] = piece.down
		end
	end

	local function forget(key: string, id: number)
		local s = stateOf(key)
		if s.pieces[id] then
			s.pieces[id]:Destroy()
		end
		s.pieces[id], s.shownDown[id] = nil, nil
	end

	-- a taken piece on the taker's plate, frozen: a Piece entry at the plate's well, its Down side down; nowhere, with a
	-- warning, when the seat has no plate (a player's take is Gaps.grill apart; an NPC's only goes to a plate)
	local function onPlate(key: string, piece: Piece, seat: Inst?)
		local plate = seat and Setting.plateOf(key, seat)
		local pivot = plate and plate:GetAttribute(A.Pivot)
		if typeof(pivot) ~= "CFrame" then
			log("FoodGrill: a piece taken at " .. key .. " has no plate at the taker's seat; it is not laid")
			return
		end
		local v = MODELS.Plate
		local x, y, z = planOf(pivot.Position)
		local attrs = Grill.encode(piece)
		attrs[A.FoodKind], attrs[A.FoodItem], attrs[A.MeatClass] = E.Piece, piece.cut, meatClassOf(piece)
		attrs[A.Seed] = piece.id
		local entry = TableItems.add(
			world.tableFolder(key),
			RECIPE.Piece,
			TableItems.pivot(x, y, z + v.FootH + v.WellT, rng:NextNumber() * 360),
			attrs
		)
		TableItems.seat(entry, seat) -- whose plate it is on: it goes when that diner's place ends (FoodMoves)
	end

	-- ------------------------------------------------------------ the grill's three acts
	local function place(key: string, id: any): Piece?
		local rec = Tables.grillOf(key)
		local f = world.tablesRoot:FindFirstChild(key)
		local source = rec and f and type(id) == "string" and f:FindFirstChild(id)
		if not source or source:GetAttribute(A.FoodKind) ~= KIND.Meat then
			return nil
		end
		local left = source:GetAttribute(A.Pieces) or 0
		local cls = source:GetAttribute(A.Class)
		if left <= 0 or not G.Classes[cls] then
			return nil
		end
		local at = freeAt(key, cls, 1)
		local piece = if at ~= nil
			then Grill.place(rec, source:GetAttribute(A.FoodItem) or "", cls, now(), nil, at)
			else nil
		if not piece then
			return nil -- the grill is full
		end
		if left <= 1 then
			TableItems.remove(source)
		else
			TableItems.set(source, { [A.Pieces] = left - 1 })
		end
		mirrorPlace(key, piece)
		return piece
	end
	local function flip(key: string, id: any): Piece?
		local rec = Tables.grillOf(key)
		local piece = rec and type(id) == "number" and Grill.flip(rec, id, now())
		if piece then
			mirrorUpdate(key, piece)
		end
		return piece or nil
	end
	-- a take of a piece onto a seat's plate; credited, a Done piece counts for CHEF and a perfect piece as a hand's lift does
	-- (FoodGrillHand.noteTaken: the piece's actor, FoodMeals.noteChef); an NPC's take is not
	local noteTaken: (piece: Piece, wasDone: boolean) -> () = function(_piece: Piece, _wasDone: boolean) end
	local function takeOnto(key: string, id: any, seat: Inst?, credited: boolean): Piece?
		local rec = Tables.grillOf(key)
		local t = now()
		local before = if rec ~= nil and type(id) == "number" then Grill.find(rec, id) else nil
		local wasDone = before ~= nil and Grill.state(before, t, G) == Grill.STATE.Done
		local piece = rec and type(id) == "number" and Grill.take(rec, id, t)
		if piece then
			forget(key, piece.id)
			onPlate(key, piece, seat)
			if credited then
				noteTaken(piece, wasDone)
			end
		end
		return piece or nil
	end
	local function take(key: string, id: any, seat: Inst?): Piece?
		return takeOnto(key, id, seat, false)
	end
	local function takeCredited(key: string, id: any, seat: Inst?): Piece?
		return takeOnto(key, id, seat, true)
	end
	local act: Acts = { place = place, flip = flip, take = take }
	-- the acts by name, as the player's remote names them: a seated diner's take is credited
	local acts: { [string]: (key: string, id: any, seat: Inst?) -> Piece? } =
		{ [GRILL_ACT.place] = place, [GRILL_ACT.flip] = flip, [GRILL_ACT.take] = takeCredited }

	-- a player's grill act: seated at that table (the contract: anyone seated there, any piece)
	local lastGrill: { [Inst]: number } = {}
	local function onRemote(player: Inst, action: any, key: any, arg: any)
		if type(action) ~= "string" or not acts[action] or type(key) ~= "string" then
			return
		end
		local t = os.clock()
		if t - (lastGrill[player] or -math.huge) < E.Gaps.grill then
			return
		end
		lastGrill[player] = t
		local seatKey, seat = world.seatOf(player)
		if seatKey ~= key then
			return
		end
		local ok, err = pcall(acts[action], key, arg, seat)
		if not ok then
			log("FoodGrill: grill " .. action .. " at " .. key .. ": " .. tostring(err))
		end
	end

	-- ------------------------------------------------------------ the hand's grill acts, Grill v2's clock and CHEF
	local hand = FoodGrillHand.new(m, world, {
		freeAt = freeAt,
		mirrorPlace = mirrorPlace,
		mirrorUpdate = mirrorUpdate,
		forget = forget,
		log = log,
	})
	EatGrill.set(hand)
	noteTaken = hand.noteTaken

	-- ------------------------------------------------------------ NPC diners and staff at the grill (Life calls these)
	local function meatPlate(key: string): Inst?
		for _, entry in TableItems.entries(world.tablesRoot:FindFirstChild(key)) do
			if entry:GetAttribute(A.FoodKind) == KIND.Meat and (entry:GetAttribute(A.Pieces) or 0) > 0 then
				return entry
			end
		end
		return nil
	end

	local function npcGrill(key: string, r: any): { any }
		local rec = Tables.grillOf(key)
		if not rec then
			return {}
		end
		local s, t, done = stateOf(key), now(), {}
		if t >= s.nextPlace and Grill.fits(rec, G.Strip.Pieces) then
			local source = meatPlate(key)
			if source and hand.placeStrip(key, source, nil, nil) then
				table.insert(done, { kind = DONE.place })
				s.nextPlace = t + r:NextNumber(T.NpcPlaceGap[1], T.NpcPlaceGap[2])
			end
		end
		for _, a in Grill.npcStep(rec, t, r, G) do
			local cut = a.kind == ACTION.Cut and hand.cut(key, a.id, a.at or G.Strip.NpcCutAt, nil)
			if (a.kind == ACTION.Flip and act.flip(key, a.id)) or a.kind == ACTION.Burn or cut then
				table.insert(done, a)
			elseif a.kind == ACTION.Take then
				local seat = FoodGrillModule.takerSeat(world.occupiedSeats(key), function(other: Inst): boolean
					return Setting.plateOf(key, other) ~= nil
				end, function(n: number): number
					return r:NextInteger(1, n)
				end)
				if seat ~= nil and act.take(key, a.id, seat) then
					table.insert(done, a)
				end
			end
		end
		return done
	end

	local function help(key: string): any?
		local rec = Tables.grillOf(key)
		local a = rec and Grill.helpStep(rec, now(), G)
		if a and act.flip(key, a.id) then
			return a
		end
		return nil
	end

	-- what there is to grill at key: the pieces on its grill and the MeatPlate entries with pieces left on its table
	local function load(key: string): (number, number)
		local rec = Tables.grillOf(key)
		local plates = 0
		for _, entry in TableItems.entries(world.tablesRoot:FindFirstChild(key)) do
			if entry:GetAttribute(A.FoodKind) == KIND.Meat and (entry:GetAttribute(A.Pieces) or 0) > 0 then
				plates += 1
			end
		end
		return if rec ~= nil then #rec.pieces else 0, plates
	end

	-- a staff actor's turn of a piece (a player on shift: the actor is their UserId): Grill.flip with the actor, the slab turned
	local function turn(key: string, id: any, actor: any): Piece?
		local rec = Tables.grillOf(key)
		local piece = rec and type(id) == "number" and Grill.flip(rec, id, now(), actor)
		if piece then
			mirrorUpdate(key, piece)
		end
		return piece or nil
	end

	-- one NPC server's tableside visit (FoodBus.visit, Grill.visitStep): neglected pieces turned, done pieces taken onto a
	-- seated diner's plate, at most Kit.Food.Grill.VisitPieces of them (a piece with no plate to go to stays); nobody is
	-- credited with CHEF. The pieces taken
	local function visit(key: string): number
		local rec = Tables.grillOf(key)
		if rec == nil then
			return 0
		end
		local taken = 0
		for _, a in Grill.visitStep(rec, now(), G) do
			if a.kind == ACTION.Flip then
				act.flip(key, a.id)
			elseif a.kind == ACTION.Take then
				local seat = FoodGrillModule.takerSeat(world.occupiedSeats(key), function(other: Inst): boolean
					return Setting.plateOf(key, other) ~= nil
				end, function(n: number): number
					return rng:NextInteger(1, n)
				end)
				if seat ~= nil and act.take(key, a.id, seat) then
					taken += 1
				end
			end
		end
		return taken
	end

	-- a sitting's end (clearTable) tells onClear's fn, so a request for the table closes with it
	local cleared: ((key: string) -> ())? = nil

	-- ------------------------------------------------------------ a sitting's end
	local function clearTable(key: string)
		local rec = Tables.grillOf(key)
		if rec then
			local pieces: { { id: number } } = rec.pieces
			for _, p in table.clone(pieces) do
				Grill.take(rec, p.id, now())
			end
		end
		local s = stateOf(key)
		for id in table.clone(s.pieces) do
			forget(key, id)
		end
		for _, entry in TableItems.entries(world.tablesRoot:FindFirstChild(key)) do
			TableItems.remove(entry)
		end
		local fn = cleared
		if fn ~= nil then
			fn(key)
		end
	end

	return {
		act = act,
		onRemote = onRemote,
		forgetPlayer = function(player: Inst)
			lastGrill[player] = nil
		end,
		npcGrill = npcGrill,
		help = help,
		load = load,
		visit = visit,
		turn = turn,
		takeCredited = takeCredited,
		onClear = function(fn: ((key: string) -> ())?)
			cleared = fn
		end,
		freeAt = freeAt,
		mirrorPlace = mirrorPlace,
		forget = forget,
		onPlate = onPlate,
		clearTable = clearTable,
		reset = function()
			table.clear(shapeCache)
		end,
		step = hand.step,
		setChef = hand.setChef,
		onSwapGrate = hand.onSwapGrate,
		swapGrate = hand.swapGrate,
		hand = hand,
	}
end

return table.freeze(FoodGrillModule)
