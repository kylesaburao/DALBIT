--!strict
-- The hand's grill acts (part of FoodGrill; phase 6b3-B2, brief 31; contracts C2 and C4): what a diner's hand does on a
-- grill, on the table's Grill record (Tables.grillOf) and its slabs (FoodGrill's mirrors). EatHand calls these through
-- Eat.useGrill; FoodGrill.new builds them and registers them. Points come in as world positions the server already holds
-- (a spot's landing, clamped into the Grill spot's area) and go onto the grill's plane (Tables.plane) as Grill v2's
-- pos; a strip lies along the plane's right vector.
--
--   FoodGrillHand.new(m, world, mirrors) -> Hand   m: FoodGrill's modules; world: FoodWorld's (now, rng); mirrors:
--       { freeAt, mirrorPlace, mirrorUpdate, forget, log } (FoodGrill's); freeAt(key, cls, len) is a free place on the
--       grate for a piece with no point of its own (a refused place when none)
--   hand.facts(key, pieceId) -> GrillFacts?         HandRules.grillLift's facts of a piece on the grill
--   hand.at(key, pieceId) -> Vector3?                where a piece on the grill lies (its pos on the plane), or nil
--   hand.lift(key, pieceId, actor) -> Piece?         the piece off the grill (Grill.take, frozen), its slab gone; a Done
--                                                    meat piece counts its CHEF grilled (noteChef)
--   hand.land(key, piece, at?, actor) -> ok, full?   the held piece back on (Grill.adopt) at `at`, else where it lay
--   hand.placeStrip(key, platter, at?, actor) -> ok, full?  a strip off a MeatPlate entry (Kit.Food.Hand.StripPieces
--                                                    of its Pieces; the platter goes at none left)
--   hand.placeSlice(key, item, cls, at?, actor, left?) -> ok, full? a slice already taken from its dish
--   hand.placeSide(key, dish, cls, at?, actor) -> ok, full? a side (cls a Kit.Food.Grill.Classes key); a dish with
--                                                    Pieces (the mushroom plate) gives one
--   hand.cut(key, pieceId, at, actor) -> ok, full?   Grill.cut at a 0..1 fraction along the strip; both pieces re-shown
--   hand.room(key, slots) -> boolean, hand.capacity(key) -> number   Grill.fits and the record's slots
--   hand.douse(key) -> boolean                        Grill.douse: water puts out the live flare (the Part's
--                                                    flare attributes rewritten at once)
--   hand.noteTaken(piece, wasDone)                    CHEF for a Done piece taken off the grill (lift's rule, shared with
--                                                    FoodGrill's credited take)
--   hand.step(t), hand.setChef(fn), hand.onSwapGrate(fn), hand.swapGrate(key)   FoodGrill's step, setChef, onSwapGrate
--                                                    and swapGrate (its header)
--   FoodGrillHand.onPlane(plane, pos) -> Vector3       a plane point as a world point
-- A refused act returns false and whether the grill was full (true) or the grill, piece or meat is gone (false).
-- Values: Kit.Food.Grill, Kit.Food.Detail.Attr, Kit.Food.Hand.StripPieces.
-- ModuleScript at ServerScriptService.DalbitFood.FoodGrillHand. Mirror of
-- studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau.

local FoodGrillHand = {}

-- Instances, anys and Grill records, typed as any so the offline luau-analyze, which has no Roblox type
-- definitions, reports only real problems
type Inst = any
type Piece = any

export type GrillFacts = { side: boolean, done: boolean }
export type Mirrors = {
	freeAt: (key: string, cls: string, len: number) -> { x: number, z: number }?,
	mirrorPlace: (key: string, piece: Piece) -> (),
	mirrorUpdate: (key: string, piece: Piece) -> (),
	forget: (key: string, id: number) -> (),
	log: (message: string) -> (),
}
export type Chef = (actor: any, grilled: number, burnt: number) -> boolean

-- a point on the grill's plane (Grill v2's pos) as a world point: the plane's own X and Z axes from its centre
function FoodGrillHand.onPlane(plane: any, pos: { x: number, z: number }): any
	return plane.Position + plane.XVector * pos.x + plane.ZVector * pos.z
end

function FoodGrillHand.new(m: any, world: any, mirrors: Mirrors): { [string]: any }
	local Kit, Tables, Grill, TableItems = m.Kit, m.Tables, m.Grill, m.TableItems
	local G, A = Kit.Food.Grill, Kit.Food.Detail.Attr
	local now, rng, log = world.now, world.rng, mirrors.log
	-- the second result of a refused act: FULL (no room on the grill) or GONE (no grill, piece or meat)
	local FULL, GONE = true, false

	-- a world point as a point on the grill's plane (Grill v2's pos), or nil
	local function posOf(key: string, at: any?): { x: number, z: number }?
		local plane = Tables.plane(key)
		if at == nil or plane == nil then
			return nil
		end
		-- the plane's own frame: X across, Z along
		local p = plane:PointToObjectSpace(at)
		return { x = p.X, z = p.Z }
	end

	local chef: Chef? = nil
	local swapDue: ((key: string) -> ())? = nil
	local warnedSwap = false
	local function noteChef(piece: Piece, grilled: number, burnt: number): boolean
		local fn = chef
		if fn == nil or piece.actor == nil or Grill.isSide(piece, G) then
			return false
		end
		local ok, accepted = pcall(fn, piece.actor, grilled, burnt)
		if not ok then
			log("FoodGrillHand: the CHEF tally: " .. tostring(accepted))
		end
		return ok and accepted == true
	end

	local hand = {}

	function hand.setChef(fn: Chef?)
		chef = fn
	end
	function hand.onSwapGrate(fn: ((key: string) -> ())?)
		swapDue = fn
	end

	-- a piece lifted off the grill: a Done one, cut or not, counts for CHEF (and a perfect piece, FoodMeals.noteChef)
	-- for the piece's actor; wasDone is whether it was Done when it was lifted
	function hand.noteTaken(piece: Piece, wasDone: boolean)
		if wasDone and piece.grilled ~= true then
			piece.grilled = noteChef(piece, 1, 0)
		end
	end

	local function swapGrate(key: string)
		local fn = swapDue
		if fn == nil then
			if not warnedSwap then
				warnedSwap = true
				log(
					"FoodGrillHand: a grate is due a swap at "
						.. key
						.. " but nothing posts the job (onSwapGrate unset)"
				)
			end
			return
		end
		xpcall(fn, function(err: any)
			log("FoodGrillHand: SwapGrate at " .. key .. ": " .. tostring(err))
		end, key)
	end

	-- the grill Part's flare and grate attributes (Grill.encodeGrill) at t
	local function encode(key: string, rec: any, t: number)
		local part = Tables.partOf(key)
		if part ~= nil then
			for k, v in Grill.encodeGrill(rec, t) do
				part:SetAttribute(k, v)
			end
		end
	end

	-- a clean grate at key's grill (C6 SwapGrate's end): Grill.swapGrate at server time, the Part re-encoded so the
	-- grate look cleans at once; false when key has no grill
	function hand.swapGrate(key: string): boolean
		local rec = Tables.grillOf(key)
		if rec == nil then
			return false
		end
		local t = now()
		Grill.swapGrate(rec, t)
		encode(key, rec, t)
		return true
	end

	-- Grill v2's clock on every grill: flare-ups and the grate (Grill.step), the grill Part's attributes, each piece
	-- re-encoded (its boost), a burn's CHEF once per piece
	function hand.step(t: number)
		for _, key in Tables.all() do
			local rec = Tables.grillOf(key)
			if rec ~= nil then
				for _, e in Grill.step(rec, t, rng) do
					if e.kind == Grill.EVENT.SwapGrate then
						swapGrate(key)
					end
				end
				encode(key, rec, t)
				for _, piece in rec.pieces do
					mirrors.mirrorUpdate(key, piece)
					if piece.burned ~= true and Grill.state(piece, t, G) == Grill.STATE.Burnt then
						piece.burned = noteChef(piece, 0, 1)
					end
				end
			end
		end
	end

	function hand.facts(key: string, pieceId: number): GrillFacts?
		local rec = Tables.grillOf(key)
		local piece = if rec ~= nil then Grill.find(rec, pieceId) else nil
		if piece == nil then
			return nil
		end
		local state = Grill.state(piece, now(), G)
		return {
			side = Grill.isSide(piece, G),
			done = state == Grill.STATE.Done or state == Grill.STATE.Burnt,
		}
	end

	function hand.at(key: string, pieceId: number): any
		local rec, plane = Tables.grillOf(key), Tables.plane(key)
		local piece = if rec ~= nil then Grill.find(rec, pieceId) else nil
		local pos = if piece ~= nil then piece.pos else nil
		if pos == nil or plane == nil then
			return nil
		end
		return FoodGrillHand.onPlane(plane, pos)
	end

	function hand.lift(key: string, pieceId: number, _actor: any): Piece?
		local rec = Tables.grillOf(key)
		local t = now()
		local before = if rec ~= nil then Grill.find(rec, pieceId) else nil
		local wasDone = before ~= nil and Grill.state(before, t, G) == Grill.STATE.Done
		local piece = if rec ~= nil then Grill.take(rec, pieceId, t) else nil
		if piece == nil then
			return nil
		end
		mirrors.forget(key, piece.id)
		hand.noteTaken(piece, wasDone)
		return piece
	end

	function hand.land(key: string, piece: Piece, at: any?, actor: any): (boolean, boolean?)
		local rec = Tables.grillOf(key)
		if rec == nil then
			return false, GONE
		end
		local pos = posOf(key, at)
		if pos == nil then
			pos = if piece.pos ~= nil then piece.pos else mirrors.freeAt(key, piece.cls, piece.len)
		end
		local adopted = if pos ~= nil then Grill.adopt(rec, piece, now(), actor, pos) else nil
		if adopted == nil then
			return false, FULL
		end
		mirrors.mirrorPlace(key, adopted)
		return true, nil
	end

	function hand.placeStrip(key: string, platter: Inst, at: any?, actor: any): (boolean, boolean?)
		local rec = Tables.grillOf(key)
		local left = platter:GetAttribute(A.Pieces) or 0
		local cls = platter:GetAttribute(A.Class)
		if rec == nil or left <= 0 or G.Classes[cls] == nil then
			return false, GONE
		end
		local pos = posOf(key, at)
		if pos == nil then
			pos = mirrors.freeAt(key, cls, 1)
		end
		-- a strip lies along the plane's X, its cut's length long, so a cut splits it into parts that lie along it
		local length = Kit.Food.Models.Cuts[Kit.Food.Table.CutKind[cls]].L
		local piece = if pos ~= nil
			then Grill.placeStrip(
				rec,
				platter:GetAttribute(A.FoodItem) or "",
				cls,
				now(),
				actor,
				pos,
				{ x = 1, z = 0, length = length }
			)
			else nil
		if piece == nil then
			return false, FULL
		end
		local after = left - math.min(left, Kit.Food.Hand.StripPieces)
		if after <= 0 then
			TableItems.remove(platter)
		else
			TableItems.set(platter, { [A.Pieces] = after })
		end
		mirrors.mirrorPlace(key, piece)
		return true, nil
	end

	function hand.placeSlice(
		key: string,
		item: string,
		cls: string,
		at: any?,
		actor: any,
		left: number?
	): (boolean, boolean?)
		local rec = Tables.grillOf(key)
		if rec == nil or G.Classes[cls] == nil or G.Classes[cls].Kind ~= Grill.KIND.Side then
			return false, GONE
		end
		local pos = posOf(key, at)
		if pos == nil then
			pos = mirrors.freeAt(key, cls, 1)
		end
		local piece = if pos ~= nil then Grill.place(rec, item, cls, now(), actor, pos) else nil
		if piece == nil then
			return false, FULL
		end
		piece.sideBites = left
		mirrors.mirrorPlace(key, piece)
		return true, nil
	end

	function hand.placeSide(key: string, dish: Inst, cls: string, at: any?, actor: any): (boolean, boolean?)
		local pieces = dish:GetAttribute(A.Pieces)
		if pieces ~= nil and pieces <= 0 then
			return false, GONE
		end
		local ok, full = hand.placeSlice(key, dish:GetAttribute(A.FoodItem) or cls, cls, at, actor, nil)
		if ok and pieces ~= nil then
			TableItems.set(dish, { [A.Pieces] = pieces - 1 })
		end
		return ok, full
	end

	function hand.cut(key: string, pieceId: number, at: number, actor: any): (boolean, boolean?)
		local rec = Tables.grillOf(key)
		local piece = if rec ~= nil then Grill.find(rec, pieceId) else nil
		if piece == nil then
			return false, GONE
		end
		local other = Grill.cut(rec, pieceId, math.clamp(at, 0, 1), now(), actor)
		if other == nil then
			return false, FULL
		end
		mirrors.mirrorUpdate(key, piece)
		mirrors.mirrorPlace(key, other)
		return true, nil
	end

	function hand.room(key: string, slots: number): boolean
		local rec = Tables.grillOf(key)
		return rec ~= nil and Grill.fits(rec, slots)
	end

	function hand.capacity(key: string): number
		local rec = Tables.grillOf(key)
		return if rec ~= nil then rec.cap else 0
	end

	-- water on the grill: the live flare goes out, and the grill Part shows it at once
	function hand.douse(key: string): boolean
		local rec = Tables.grillOf(key)
		local t = now()
		if rec == nil or Grill.douse(rec, t) ~= true then
			return false
		end
		local part = Tables.partOf(key)
		if part ~= nil then
			for k, v in Grill.encodeGrill(rec, t) do
				part:SetAttribute(k, v)
			end
		end
		return true
	end

	return hand
end

return table.freeze(FoodGrillHand)
