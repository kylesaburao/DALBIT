-- The food loop's pure rules at the grill tables (phase 6b1; docs/detail-notes/6b/interfaces.md): what the runtime
-- (ServerScriptService.DalbitFood.Food, Tables) decides from plain values. No Roblox API and no requires, so the
-- offline tests (tests/food.luau) drive it; every number and map comes in as `T`, Kit.Food.Table (layPieces takes
-- the whole Kit).
--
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
--                                                -- Pieces T.PlatePieces, MeatClass when the item names one), per stew a
--                                                -- StewPot, per plate or dessert a Plate (both at the first Level), per
--                                                -- T.GlassesPerBottle drinks a SojuBottle then per drink a SojuGlass
--                                                -- (Fill 1), per banchan item T.BanchanPer Banchan dishes (Food cycling
--                                                -- Kit.Finish.Banchan, the first Level) when the table has none yet.
--                                                -- refill: true when the table's banchan dishes fill again (a refill
--                                                -- item, or banchan where dishes are already laid; no new dishes then).
--                                                -- A gift's marks (GiftFrom, GiftName, its GiftCard) are Food's.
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
--   FoodRules.giftTargets(rows, ownKey, M)       -- the tables a gift may go to from rows { key, seated, number? }: seated,
--                                                -- not ownKey, numbered tables by number then the rest by key, at most
--                                                -- M.GiftMaxTargets, each { key, name, seated }
--   FoodRules.giftSignature(on, targets)         -- text that changes when the panel's gift state does
--   FoodRules.giftRefusal(ownKey, toKey)         -- why a gift from the table ownKey (nil: not seated) to toKey is refused
--   FoodRules.finished(level, fill, pieces, levels) -- a delivered dish, glass or plate with nothing left (levels: the
--                                                -- dish levels, the last the empty one)
--   FoodRules.tabletNote(onItsWay, checked, M)   -- the lines a table's tablet shows, nil for none
--   FoodRules.tabletPlace(attrs, T, M)           -- a tablet place's { key, place } from its Attachment's attributes
--                                                -- (T: Kit.Food.Table's names; M: Kit.Food.Menu), or nil and why
--                                                -- ("BadPlace": not one of M.Places; "BadKey": not a non-empty string
--                                                -- of at most M.MaxKeyLength characters, the longest MENU accepts)
-- Mirror of studio/services/ServerScriptService/DalbitFood/FoodRules.luau in the project folder.
local FoodRules = {}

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

function FoodRules.giftTargets(rows: { { key: string, seated: number, number: number? } }, ownKey: string?, M)
	local list = {}
	for _, row in rows do
		if row.seated > 0 and row.key ~= ownKey then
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
	local out = {}
	for i = 1, math.min(#list, M.GiftMaxTargets) do
		local row = list[i]
		out[i] = { key = row.key, name = FoodRules.tableName(row.number, row.key, M), seated = row.seated }
	end
	return out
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

function FoodRules.tabletPlace(attrs: { [string]: any }, T, M): ({ key: string, place: string }?, string?)
	local place, key = attrs[T.TabletPlaceAttribute], attrs[T.TabletPlaceKeyAttribute]
	if type(place) ~= "string" or not table.find(string.split(M.Places, ","), place) then
		return nil, "BadPlace"
	end
	if type(key) ~= "string" or key == "" or #key > M.MaxKeyLength then
		return nil, "BadKey"
	end
	return { key = key, place = place }, nil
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
	local function piece(recipe: string, kind: string, item: string, foodKind: string, attrs, cutKind: string?,
		count: number?)
		attrs[A.FoodItem], attrs[A.FoodKind] = item, foodKind
		table.insert(pieces, { recipe = recipe, kind = kind, cutKind = cutKind, count = count, attrs = attrs })
	end
	local LAY = {}
	function LAY.MeatSet(item: string, n: number, grillClass: string?, meatClass: string?)
		for _ = 1, n do
			local class = grillClass or pick(T.NpcCuts)
			piece("MeatPlate", "MeatPlate", item, "Meat", { [A.Class] = class, [A.Pieces] = T.PlatePieces,
				[A.MeatClass] = meatClass }, T.CutKind[class], T.PlatePieces)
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
	function LAY.Drink(item: string, n: number)
		for _ = 1, math.ceil(n / T.GlassesPerBottle) do
			piece("SojuBottle", "SojuBottle", item, "Bottle", { [A.Fill] = 1 })
		end
		for _ = 1, n do
			piece("SojuGlass", "SojuGlass", item, "Glass", { [A.Fill] = 1 })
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

function FoodRules.grillSpots(round: boolean, r: number, hx: number, hz: number, L: number, W: number): { { x: number, z: number } }
	local function fits(x: number, z: number): boolean
		local ax, az = math.abs(x) + L / 2, math.abs(z) + W / 2
		if round then
			return ax * ax + az * az <= r * r
		end
		return ax <= hx and az <= hz
	end
	local rx, rz = if round then r else hx, if round then r else hz
	local best = {}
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
			if #out > #best then
				best = out
			end
		end
	end
	table.sort(best, function(a, b)
		local da, db = a.x * a.x + a.z * a.z, b.x * b.x + b.z * b.z
		if da ~= db then
			return da < db
		end
		return if a.x ~= b.x then a.x < b.x else a.z < b.z
	end)
	return best
end

return FoodRules
