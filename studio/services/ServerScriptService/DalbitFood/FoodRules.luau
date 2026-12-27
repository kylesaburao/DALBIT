-- The food loop's pure rules at the grill tables (phase 6b1; docs/detail-notes/6b/interfaces.md): what the runtime
-- (ServerScriptService.DalbitFood.Food, Tables) decides from plain values. No Roblox API and no requires, so the
-- offline tests (tests/food.luau) drive it; every number and map comes in as `T`, Kit.Food.Table (layPieces takes
-- the whole Kit).
--
--   FoodRules.KIND                               -- the FoodKind values only layPieces names (Side)
--   FoodRules.sizeOf(seats, T)                   -- a grill table's GrillSize (a Kit.Food.Grill.Capacity key) by its seats
--   FoodRules.settingName(modelName, T)          -- the empty setting chunk's name for a grill table's model, or nil when
--                                                -- its name carries no <x>_<y> (a singleton: matched by distance)
--   FoodRules.classes(basket, items, T)          -- a basket { [itemKey] = n } as the kitchen's { [class] = n }
--   FoodRules.basketOf(basket, items, classes, T) -- the part of a basket whose items fall in classes (a ticket's lane)
--   FoodRules.layPieces(tray, items, Kit, hasBanchan, pick) -> pieces, refill, unknown (the item keys or classes
--                                                -- with no laying rule, for the caller to warn about)
--                                                -- what a delivered tray lays (the one rule; Food lays a grill table's
--                                                -- on its table, 6b2 a tablet place's at the seat): tray { items
--                                                -- ({ [class] = n }), payload? ({ basket }: a player's, else a party's
--                                                -- by its classes) }; items the menu's (MenuData); hasBanchan whether
--                                                -- the table has banchan dishes already (the setting's or laid ones);
--                                                -- pick(weights) -> key, a weighted pick (an NPC party's meat cut from
--                                                -- T.NpcCuts). pieces, in order (the basket's items, then its classes,
--                                                -- by key): { recipe, kind, cutKind?, count?, attrs }, laid as one
--                                                -- TableItems entry each (recipe its Recipe; kind, cutKind and count
--                                                -- FoodModels.footprint's; attrs by Kit.Food.Detail.Attr's names, with
--                                                -- FoodItem and FoodKind, no Seed): per meat item a MeatPlate (Class,
--                                                -- Pieces T.PlatePieces, MeatClass when the item names one), per grill
--                                                -- side (an item with `grill`, before its Set class) its dish
--                                                -- T.SideRecipe[grill] (FoodKind FoodRules.KIND.Side; the mushroom
--                                                -- plate with Kit.Food.Models.Mushroom.Count Pieces, any other at the
--                                                -- first Level), per stew a
--                                                -- StewPot, per plate or dessert a Plate (both at the first Level), per
--                                                -- T.GlassesPerBottle drinks a bottle (none where the lay names no
--                                                -- Bottle: a poured drink) then per drink a glass, by
--                                                -- T.DrinkLay[item] (else its Default; Fill 1; a bottle's FoodItem the lay's BottleItems
--                                                -- entry for its recipe where there is one), per banchan item T.BanchanPer Banchan dishes (Food cycling
--                                                -- Kit.Finish.Banchan, the first Level) when the table has none yet.
--                                                -- refill: true when the table's banchan dishes fill again (a refill
--                                                -- item, or banchan where dishes are already laid; no new dishes then).
--                                                -- A gift's marks (GiftFrom, GiftName, its GiftCard) are Food's.
--   FoodRules.grillFits(round, r, hx, hz, at, L, W) -- a piece L by W centred at at lies wholly on the cooking area
--   FoodRules.grillLattices(round, r, hx, hz, L, W) -- the four offset lattices of such spots, the densest first
--   FoodRules.grillSpots(round, r, hx, hz, L, W) -- the spots for pieces L by W (L along the plane's X) wholly on a
--                                                -- cooking area: the pan's circle of radius r (round) or the
--                                                -- rectangle of half extents hx, hz; a lattice L by W apart, shifted
--                                                -- by half a cell where that fits more; { {x, z} } in the plane's
--                                                -- frame, nearest the centre first
--   FoodRules.stateWord(state, T, chefPlate?)    -- a ticket's state as the MENU panel's ("Sent", "Cooking", "OnItsWay");
--                                                -- T.ChefPlateState for a plate the chef claimed (Kitchen.claimPlate)
--   FoodRules.mealId(key, userId, startMs)       -- "<tableKey>:<userId>:<sitting start server ms>"
--   FoodRules.mealComplete(meal)                 -- a sitting that ended is a meal: a served ticket and a bite or sip
--   FoodRules.tableName(number, key, M)          -- a gift list's name for a table: M.TableFormat with its number, else its key
--   FoodRules.giftCandidates(rows)              -- seated tables sorted for every sender in the pass
--   FoodRules.selectGifts(list, ownKey, M)      -- named rows from those candidates, excluding own before the cap
--   FoodRules.giftTargets(rows, ownKey, M)       -- the tables a gift may go to from rows { key, seated, number? }: seated,
--                                                -- not ownKey, numbered tables by number then the rest by key, at most
--                                                -- M.GiftMaxTargets, each { key, name, seated }
--   FoodRules.giftSignature(on, targets)         -- text that changes when the panel's gift state does
--   FoodRules.giftRefusal(ownKey, toKey)         -- why a gift from the table ownKey (nil: not seated) to toKey is refused
--   FoodRules.finished(level, fill, pieces, levels) -- a delivered dish, glass or plate with nothing left (levels: the
--                                                -- dish levels, the last the empty one)
--   FoodRules.tabletNote(onItsWay, checked, M)   -- the lines a table's tablet shows, nil for none
--   FoodRules.tabletPlace(attrs, T, M)           -- a tablet place's { key, place, name?, tablet } from its Attachment's
--                                                -- attributes (T: Kit.Food.Table's names; M: Kit.Food.Menu), or nil
--                                                -- and why ("BadPlace": not one of M.Places; "BadKey": not a non-empty
--                                                -- string of at most M.MaxKeyLength characters, the longest MENU
--                                                -- accepts; "BadName": a T.TabletPlaceTitleAttribute that is not a
--                                                -- non-empty string of at most M.WhereNameMax characters); tablet is
--                                                -- false only for T.TabletPlaceTabletAttribute = false
--   FoodRules.tabletKey(key, places, reach?)     -- the key whose tablet serves key's pieces with no top: key itself when
--                                                -- it has a tablet, else the first by name of the other keys of its
--                                                -- place that have one, else nil (places: key -> { place, tablet, d? });
--                                                -- with reach, only a tablet within reach of the seat counts (d: its
--                                                -- distance from the seat, none when nil): key's own, else the nearest
--                                                -- of its place's (the first by name on a tie)
--   FoodRules.where(name, place, seats, seat, M) -- OpenMenu's `where` at a tablet place: { name (its own, else
--                                                -- M.PlaceNames[place]), seat (the seat's index in seats, or nil) }
--   FoodRules.handFirst(pieces, A)               -- the index of the first piece with FoodKind "Glass" (A: Kit.Food.
--                                                -- Detail.Attr), or nil: the one handed to a diner with no top
--   FoodRules.seatSpots(seat, radii, cast, taken, cfg, topZ?) -> spots, topZ? (SeatServe's rule; cfg Kit.Food.Table.
--                                                -- SeatTop): seat { x, y, floor (the floor's height under it), lx?, ly?
--                                                -- (the way its diner faces) }; cast(x, y) -> the height of what a
--                                                -- straight cast down there meets (the runtime's exclusions done), or
--                                                -- nil; the top is the nearest cast within Reach at least Min over the
--                                                -- floor (or topZ when given); the top's own face is the lattice points
--                                                -- (Step apart) within Tol of it joined to the nearest one through such
--                                                -- points, so another top at its height nearby (the next lounger's side
--                                                -- table) is not on it; each radius, the biggest first (a plate before
--                                                -- the drinks; by index on a tie), gets the nearest Fine lattice point
--                                                -- on that face (its nearest Step point on it, its own cast within Tol
--                                                -- of the top) whose four footprint edges cast within Tol of the top and
--                                                -- lie within a Step of the face's extent, clear of taken ({ x, y, r })
--                                                -- and of the spots taken before it: spots[i] { x, y, z, yaw (facing the
--                                                -- seat) } or none;
--                                                -- no top: {};
--                                                -- a top it found where no piece has a spot is no top ({}, nil), so the
--                                                -- pieces go on as with none (topZ given: the spots it has)
-- Moving a place to another table (brief 22 item 38; Food's Setting.onMoved handler applies these):
--   FoodRules.shared(info, oldHeld)              -- whether the old table's shared things follow the mover: Setting's
--                                                -- info.shared (the old table left with nobody seated, the new one with
--                                                -- nobody else) and no other player's place still held at the old table
--                                                -- (oldHeld: Setting.held after the move), so an away diner's place stays
--   FoodRules.personal(attrs, userId, items, T, A) -- whether a table entry (its attributes) is the mover's own: laid
--                                                -- from their order (A.Owner is their UserId) and of a T.PersonalClasses
--                                                -- kitchen class (its FoodItem's menu class through T.KitchenClass)
--   FoodRules.ticketMove(ticket, mover, shared, T, tower, place) -> "all" | "split" | nil, classes?: what of an open ticket at the old
--                                                -- table goes to the new one: on shared every player's or gift's ticket
--                                                -- (isPlayer) whole; else only the mover's own, whole when every class
--                                                -- it holds is personal, split (classes: its personal ones) when some
--                                                -- are, nil when none are; an NPC party's never. A tower holds its
--                                                -- drink class at the booth unless the new place serves it.
--   FoodRules.footprintOf(attrs, T, A)           -- kind, cutKind?, count?: a laid entry's FoodModels.footprint arguments
--                                                -- (its Recipe; a MeatPlate's cut by its Class, T.PlatePieces), as
--                                                -- layPieces gives them, for Setting.spot at the new table
-- Mirror of studio/services/ServerScriptService/DalbitFood/FoodRules.luau in the project folder.
local FoodRules = {}

-- the FoodKind values layPieces gives that no other table names: Side, a grill side's dish
FoodRules.KIND = table.freeze({
	Side = "Side",
})

function FoodRules.sizeOf(seats: number, T): string
	return if seats >= T.LargeSeats then "Large" else "Small"
end

function FoodRules.settingName(modelName: string, T): string?
	local xy = string.match(modelName, "_(%-?[%d%.]+_%-?[%d%.]+)$")
	return if xy then T.SettingPrefix .. xy else nil
end

local function itemOf(items, key)
	for _, item in items do
		if item.key == key then
			return item
		end
	end
	return nil
end

function FoodRules.classes(basket: { [string]: number }, items, T): { [string]: number }
	local out = {}
	for key, n in basket do
		local item = itemOf(items, key)
		local class = item and T.KitchenClass[item.class]
		assert(class, "FoodRules.classes: no kitchen class for " .. tostring(key))
		out[class] = (out[class] or 0) + n
	end
	return out
end

function FoodRules.basketOf(basket: { [string]: number }, items, classes: { [string]: any }, T): { [string]: number }
	local out = {}
	for key, n in basket do
		local item = itemOf(items, key)
		if item and classes[T.KitchenClass[item.class]] then
			out[key] = n
		end
	end
	return out
end

function FoodRules.stateWord(state: string, T, chefPlate: boolean?): string?
	local word = T.TicketState[state]
	if chefPlate and word ~= nil then
		return T.ChefPlateState
	end
	return word
end

function FoodRules.mealId(key: string, userId: number, startMs: number): string
	return string.format("%s:%d:%d", key, userId, startMs)
end

function FoodRules.mealComplete(meal: { served: number, bites: number }): boolean
	return meal.served >= 1 and meal.bites >= 1
end

function FoodRules.tableName(number: number?, key: string, M): string
	if number ~= nil then
		return string.format(M.TableFormat, tostring(number))
	end
	return string.upper((string.gsub(key, "_", " ")))
end

export type GiftCandidate = { key: string, seated: number, number: number? }
export type GiftTarget = { key: string, seated: number, name: string }
type GiftMenu = { GiftMaxTargets: number, TableFormat: string }

function FoodRules.giftCandidates(rows: { GiftCandidate }): { GiftCandidate }
	local list = {}
	for _, row in rows do
		if row.seated > 0 then
			table.insert(list, row)
		end
	end
	table.sort(list, function(a, b)
		if (a.number ~= nil) ~= (b.number ~= nil) then
			return a.number ~= nil
		end
		if a.number ~= b.number then
			return a.number < b.number
		end
		return a.key < b.key
	end)
	return list
end

function FoodRules.selectGifts(list: { GiftCandidate }, ownKey: string?, M: GiftMenu): { GiftTarget }
	local out = {}
	for _, row in list do
		if #out >= M.GiftMaxTargets then
			break
		end
		if row.key ~= ownKey then
			table.insert(
				out,
				{ key = row.key, name = FoodRules.tableName(row.number, row.key, M), seated = row.seated }
			)
		end
	end
	return out
end

function FoodRules.giftTargets(rows: { GiftCandidate }, ownKey: string?, M: GiftMenu): { GiftTarget }
	return FoodRules.selectGifts(FoodRules.giftCandidates(rows), ownKey, M)
end

function FoodRules.giftSignature(on: boolean, targets: { { key: string, seated: number } }): string
	local parts = { if on then "on" else "off" }
	for _, t in targets do
		table.insert(parts, t.key .. "=" .. t.seated)
	end
	return table.concat(parts, ",")
end

function FoodRules.giftRefusal(ownKey: string?, toKey: string): string?
	if ownKey == nil then
		return "NotSeated"
	elseif ownKey == toKey then
		return "OwnTable"
	end
	return nil
end

function FoodRules.finished(level: string?, fill: number?, pieces: number?, levels: { string }): boolean
	return (level ~= nil and level == levels[#levels]) or (fill ~= nil and fill <= 0) or (pieces ~= nil and pieces <= 0)
end

function FoodRules.tabletNote(onItsWay: boolean, checked: boolean, M): { string }?
	if checked then
		return { M.CheckThanks, M.CheckTotal }
	elseif onItsWay then
		return { M.TabletOnItsWay }
	end
	return nil
end

function FoodRules.tabletPlace(
	attrs: { [string]: any },
	T,
	M
): ({ key: string, place: string, name: string?, tablet: boolean }?, string?)
	local place, key = attrs[T.TabletPlaceAttribute], attrs[T.TabletPlaceKeyAttribute]
	if type(place) ~= "string" or not table.find(string.split(M.Places, ","), place) then
		return nil, "BadPlace"
	end
	if type(key) ~= "string" or key == "" or #key > M.MaxKeyLength then
		return nil, "BadKey"
	end
	local name = T.TabletPlaceTitleAttribute and attrs[T.TabletPlaceTitleAttribute]
	if name ~= nil and (type(name) ~= "string" or name == "" or (M.WhereNameMax and #name > M.WhereNameMax)) then
		return nil, "BadName"
	end
	local tablet = not (T.TabletPlaceTabletAttribute and attrs[T.TabletPlaceTabletAttribute] == false)
	return { key = key, place = place, name = name, tablet = tablet }, nil
end

function FoodRules.tabletKey(
	key: string,
	places: { [string]: { place: string, tablet: boolean, d: number? } },
	reach: number?
): string?
	local own = places[key]
	if not own then
		return nil
	end
	local function near(p): boolean
		return reach == nil or (p.d ~= nil and p.d <= reach)
	end
	if own.tablet and near(own) then
		return key
	end
	local best = nil
	for other, p in places do
		if other ~= key and p.tablet and p.place == own.place and near(p) then
			local b = best and places[best]
			if b == nil or (if reach and p.d ~= b.d then p.d < b.d else other < best) then
				best = other
			end
		end
	end
	return best
end

function FoodRules.where(name: string?, place: string, seats: { any }, seat: any, M): { name: string, seat: number? }
	return { name = name or M.PlaceNames[place], seat = table.find(seats, seat) }
end

function FoodRules.handFirst(pieces, A): number?
	for i, piece in pieces do
		if piece.attrs[A.FoodKind] == "Glass" then
			return i
		end
	end
	return nil
end

-- the lattice steps from a point to its four neighbours, by lattice index
local NEIGHBOURS = table.freeze({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } })

-- seatSpots' order of lattice points: nearest the seat first, then the one most in front of the diner, then by x and
-- y, so the order is the same every time
local function nearerFirst(a, b): boolean
	if a.d ~= b.d then
		return a.d < b.d
	elseif a.f ~= b.f then
		return a.f < b.f
	elseif a.x ~= b.x then
		return a.x < b.x
	end
	return a.y < b.y
end

-- a lattice point step * (i, j) off the seat ({ i, j, k (the index as a key), x, y, d (its distance), f (its lean away
-- from the diner's front, seat.lx and seat.ly) })
local function latticePoint(seat, i: number, j: number, step: number)
	local dx, dy = i * step, j * step
	return {
		i = i,
		j = j,
		k = i .. "," .. j,
		x = seat.x + dx,
		y = seat.y + dy,
		d = math.sqrt(dx * dx + dy * dy),
		f = -(dx * (seat.lx or 0) + dy * (seat.ly or 0)),
	}
end

-- seatSpots' cast points: a Step lattice round the seat within Reach, nearerFirst
local function seatLattice(seat, cfg): { any }
	local pts = {}
	local n = math.floor(cfg.Reach / cfg.Step)
	for i = -n, n do
		for j = -n, n do
			local p = latticePoint(seat, i, j, cfg.Step)
			if p.d <= cfg.Reach then
				table.insert(pts, p)
			end
		end
	end
	table.sort(pts, nearerFirst)
	return pts
end

-- the spots a piece may take on a top's own face: the Fine lattice points within Reach and a Step of the face's extent
-- whose nearest Step lattice point is on the face, nearerFirst
local function faceLattice(seat, face: { [string]: boolean }, ext, cfg): { any }
	local pts = {}
	local fine, step = cfg.Fine, cfg.Step
	for i = math.ceil((ext.x0 - step - seat.x) / fine), math.floor((ext.x1 + step - seat.x) / fine) do
		for j = math.ceil((ext.y0 - step - seat.y) / fine), math.floor((ext.y1 + step - seat.y) / fine) do
			local p = latticePoint(seat, i, j, fine)
			local near = math.floor(i * fine / step + 0.5) .. "," .. math.floor(j * fine / step + 0.5)
			if p.d <= cfg.Reach and face[near] == true then
				table.insert(pts, p)
			end
		end
	end
	table.sort(pts, nearerFirst)
	return pts
end

-- the indices of radii, the biggest footprint first (by index on a tie), so a plate takes its room before the drinks
local function biggestFirst(radii: { number }): { number }
	local order = {}
	for i in radii do
		table.insert(order, i)
	end
	table.sort(order, function(a, b)
		if radii[a] ~= radii[b] then
			return radii[a] > radii[b]
		end
		return a < b
	end)
	return order
end

-- a top's own face: the lattice points level(x, y) says are on the top, joined to seed through such neighbours, as the
-- set of their keys and their extent { x0, y0, x1, y1 }
local function topFace(pts: { any }, seed, level: (number, number) -> boolean): ({ [string]: boolean }, any)
	local byKey = {}
	for _, p in pts do
		byKey[p.k] = p
	end
	local face = { [seed.k] = true }
	local ext = { x0 = seed.x, y0 = seed.y, x1 = seed.x, y1 = seed.y }
	local queue, head = { seed }, 1
	while head <= #queue do
		local p = queue[head]
		head += 1
		for _, step in NEIGHBOURS do
			local q = byKey[(p.i + step[1]) .. "," .. (p.j + step[2])]
			if q ~= nil and face[q.k] == nil and level(q.x, q.y) then
				face[q.k] = true
				ext.x0, ext.x1 = math.min(ext.x0, q.x), math.max(ext.x1, q.x)
				ext.y0, ext.y1 = math.min(ext.y0, q.y), math.max(ext.y1, q.y)
				table.insert(queue, q)
			end
		end
	end
	return face, ext
end

-- whether a footprint of radius r at p is clear of every { x, y, r } in used
local function clearOf(used: { any }, p, r: number): boolean
	for _, t in used do
		if (p.x - t.x) ^ 2 + (p.y - t.y) ^ 2 < (r + t.r) ^ 2 then
			return false
		end
	end
	return true
end

function FoodRules.seatSpots(seat, radii: { number }, cast: (number, number) -> number?, taken, cfg, topZ: number?)
	local pts = seatLattice(seat, cfg)
	local heights = {}
	local function height(x: number, y: number): number?
		local k = x .. "," .. y
		if heights[k] == nil then
			heights[k] = cast(x, y) or false
		end
		return heights[k] or nil
	end
	-- the nearest point on the top: the first at least Min over the floor, or within Tol of a given top
	local found = topZ == nil
	local seed = nil
	for _, p in pts do
		local z = height(p.x, p.y)
		if z ~= nil and (if topZ == nil then z - seat.floor >= cfg.Min else math.abs(z - topZ) <= cfg.Tol) then
			seed = p
			topZ = if topZ == nil then z else topZ
			break
		end
	end
	if seed == nil or topZ == nil then
		return {}, if found then nil else topZ
	end
	local top: number = topZ
	local function level(x: number, y: number): boolean
		local z = height(x, y)
		return z ~= nil and math.abs(z - top) <= cfg.Tol
	end
	local face, ext = topFace(pts, seed, level)
	-- a footprint edge: on the top's height, and short of the next lattice point past the face's extent
	local function on(x: number, y: number): boolean
		return level(x, y)
			and x > ext.x0 - cfg.Step
			and x < ext.x1 + cfg.Step
			and y > ext.y0 - cfg.Step
			and y < ext.y1 + cfg.Step
	end
	local used = table.clone(taken)
	local out = {}
	local spots = faceLattice(seat, face, ext, cfg)
	for _, i in biggestFirst(radii) do
		local r = radii[i]
		for _, p in spots do
			local fits = level(p.x, p.y)
				and on(p.x + r, p.y)
				and on(p.x - r, p.y)
				and on(p.x, p.y + r)
				and on(p.x, p.y - r)
			if fits and clearOf(used, p, r) then
				-- turned to face the seat (a plan yaw of 0 faces +y)
				out[i] = { x = p.x, y = p.y, z = top, yaw = math.deg(math.atan2(-(seat.x - p.x), seat.y - p.y)) }
				table.insert(used, { x = p.x, y = p.y, r = r })
				break
			end
		end
	end
	if found and next(out) == nil then
		return {}, nil
	end
	return out, top
end

local function sortedKeys(map: { [string]: any }): { string }
	local keys = {}
	for k in map do
		table.insert(keys, k)
	end
	table.sort(keys)
	return keys
end

function FoodRules.layPieces(tray, items, Kit, hasBanchan: boolean, pick: ({ [string]: number }) -> string)
	local T, A, levels = Kit.Food.Table, Kit.Food.Detail.Attr, Kit.Food.Models.Levels
	local foods = #Kit.Finish.Banchan
	local pieces, refill, unknown = {}, false, {}
	local function piece(
		recipe: string,
		kind: string,
		item: string,
		foodKind: string,
		attrs,
		cutKind: string?,
		count: number?
	)
		attrs[A.FoodItem], attrs[A.FoodKind] = item, foodKind
		table.insert(pieces, { recipe = recipe, kind = kind, cutKind = cutKind, count = count, attrs = attrs })
	end
	local LAY = {}
	function LAY.MeatSet(item: string, n: number, grillClass: string?, meatClass: string?)
		for _ = 1, n do
			local class = grillClass or pick(T.NpcCuts)
			piece(
				"MeatPlate",
				"MeatPlate",
				item,
				"Meat",
				{ [A.Class] = class, [A.Pieces] = T.PlatePieces, [A.MeatClass] = meatClass },
				T.CutKind[class],
				T.PlatePieces
			)
		end
	end
	function LAY.Stew(item: string, n: number)
		for _ = 1, n do
			piece("StewPot", "StewPot", item, "Stew", { [A.Level] = levels[1] })
		end
	end
	function LAY.Plate(item: string, n: number)
		for _ = 1, n do
			piece("Plate", "Plate", item, "Plate", { [A.Level] = levels[1] })
		end
	end
	-- a drink: its bottle and glasses by T.DrinkLay (a beer's brown bottle and beer glasses; Default the soju bottle and
	-- shot glasses), a bottle (each of its Bottles list) for every GlassesPerBottle glasses, its FoodItem the lay's
	-- BottleItems[bottle] where it names one, else the ordered item; a lay with no Bottle serves its glasses poured, one for
	-- each
	function LAY.Drink(item: string, n: number)
		local lay = T.DrinkLay[item] or T.DrinkLay.Default
		local bottles: { string } = lay.Bottles or (if lay.Bottle ~= nil then { lay.Bottle } else {})
		local bottleItems: { [string]: string }? = lay.BottleItems
		for _, bottle in bottles do
			for _ = 1, math.ceil(n / T.GlassesPerBottle) do
				piece(
					bottle,
					bottle,
					if bottleItems ~= nil and bottleItems[bottle] ~= nil then bottleItems[bottle] else item,
					"Bottle",
					{ [A.Fill] = 1 }
				)
			end
		end
		for _ = 1, n do
			piece(lay.Glass, lay.Glass, item, "Glass", { [A.Fill] = 1 })
		end
	end
	-- a grill side (MenuData's `grill`): its side dish T.SideRecipe[grill], full: the mushroom plate with all its
	-- slices (Kit.Food.Models.Mushroom.Count Pieces), any other side's dish at the first Level; a side with no recipe
	-- is unknown
	function LAY.Side(item: string, n: number, grill: string)
		local recipe: string? = T.SideRecipe[grill]
		if recipe == nil then
			table.insert(unknown, item)
			return
		end
		local slices = recipe == T.SideRecipe.Mushroom
		for _ = 1, n do
			local attrs = if slices then { [A.Pieces] = Kit.Food.Models.Mushroom.Count } else { [A.Level] = levels[1] }
			piece(recipe, recipe, item, FoodRules.KIND.Side, attrs)
		end
	end
	-- banchan: the table's dishes full again where it has some (laid by this tray too), else new ones
	function LAY.Banchan(item: string, n: number)
		if hasBanchan then
			refill = true
			return
		end
		for i = 1, n * T.BanchanPer do
			piece("Banchan", "Banchan", item, "Banchan", { [A.Food] = (i - 1) % foods + 1, [A.Level] = levels[1] })
		end
		hasBanchan = true
	end

	local payload = tray.payload
	if type(payload) == "table" and type(payload.basket) == "table" then
		local basket = FoodRules.basketOf(payload.basket, items, tray.items, T)
		for _, key in sortedKeys(basket) do
			local item = itemOf(items, key)
			local n = basket[key]
			local class = T.KitchenClass[item.class]
			if item.refill then
				refill = true
			elseif item.grill ~= nil then
				LAY.Side(key, n, item.grill)
			elseif class == "MeatSet" then
				LAY.MeatSet(key, n, T.GrillClass[item.class], item.meat)
			elseif LAY[class] then
				LAY[class](key, n)
			else
				table.insert(unknown, key)
			end
		end
		return pieces, refill, unknown
	end
	for _, class in sortedKeys(tray.items) do
		if LAY[class] then
			LAY[class](class, tray.items[class])
		else
			table.insert(unknown, class)
		end
	end
	return pieces, refill, unknown
end

function FoodRules.shared(info: { shared: boolean? }?, oldHeld: boolean): boolean
	return info ~= nil and info.shared == true and not oldHeld
end

function FoodRules.personal(attrs: { [string]: any }, userId: number, items, T, A): boolean
	if attrs[A.Owner] ~= userId then
		return false
	end
	local item = itemOf(items, attrs[A.FoodItem])
	return item ~= nil and T.PersonalClasses[T.KitchenClass[item.class]] == true
end

function FoodRules.ticketMove(
	ticket: {
		owner: any,
		items: { [string]: number },
		isPlayer: boolean?,
		payload: { basket: { [string]: number }? }?,
	},
	mover: any,
	shared: boolean,
	T,
	tower: { key: string, places: { string } }?,
	place: string?
): (string?, { [string]: number }?)
	if not ticket.isPlayer or (not shared and ticket.owner ~= mover) then
		return nil, nil
	end
	-- Kitchen splits by class, so other drinks on the same ticket stay with a booth-only tower.
	local basket = if ticket.payload ~= nil then ticket.payload.basket else nil
	local holdDrinks = tower ~= nil
		and basket ~= nil
		and basket[tower.key] ~= nil
		and (place == nil or table.find(tower.places, place) == nil)
	local mine, other = {}, false
	for class, n in ticket.items do
		if (shared or T.PersonalClasses[class]) and not (holdDrinks and class == T.KitchenClass.Drink) then
			mine[class] = n
		else
			other = true
		end
	end
	if next(mine) == nil then
		return nil, nil
	end
	return if other then "split" else "all", if other then mine else nil
end

function FoodRules.footprintOf(attrs: { [string]: any }, T, A): (string, string?, number?)
	local kind = attrs[A.Recipe]
	local cutKind = T.CutKind[attrs[A.Class]]
	if cutKind then
		return kind, cutKind, T.PlatePieces -- the stone plate is built for a full plate, whatever is left on it
	end
	return kind, nil, nil
end

function FoodRules.grillFits(
	round: boolean,
	r: number,
	hx: number,
	hz: number,
	at: { x: number, z: number },
	L: number,
	W: number
): boolean
	local ax, az = math.abs(at.x) + L / 2, math.abs(at.z) + W / 2
	if round then
		return ax * ax + az * az <= r * r
	end
	return ax <= hx and az <= hz
end

-- the lattices of L by W cells (the grate's centre, then each half-cell offset along either axis) whose cells lie wholly
-- on the pan's circle or the section's rectangle, each nearest the centre first, the densest first
function FoodRules.grillLattices(
	round: boolean,
	r: number,
	hx: number,
	hz: number,
	L: number,
	W: number
): { { { x: number, z: number } } }
	local function fits(x: number, z: number): boolean
		return FoodRules.grillFits(round, r, hx, hz, { x = x, z = z }, L, W)
	end
	local rx, rz = if round then r else hx, if round then r else hz
	local all, order = {}, {}
	for _, ox in { 0, L / 2 } do
		for _, oz in { 0, W / 2 } do
			local out = {}
			local ni, nj = math.ceil(rx / L) + 1, math.ceil(rz / W) + 1
			for i = -ni, ni do
				for j = -nj, nj do
					local x, z = ox + i * L, oz + j * W
					if fits(x, z) then
						table.insert(out, { x = x, z = z })
					end
				end
			end
			table.sort(out, function(a, b)
				local da, db = a.x * a.x + a.z * a.z, b.x * b.x + b.z * b.z
				if da ~= db then
					return da < db
				end
				return if a.x ~= b.x then a.x < b.x else a.z < b.z
			end)
			table.insert(all, out)
			order[out] = #all
		end
	end
	table.sort(all, function(a, b)
		return if #a ~= #b then #a > #b else order[a] < order[b]
	end)
	return all
end

function FoodRules.grillSpots(
	round: boolean,
	r: number,
	hx: number,
	hz: number,
	L: number,
	W: number
): { { x: number, z: number } }
	return FoodRules.grillLattices(round, r, hx, hz, L, W)[1]
end

return FoodRules
