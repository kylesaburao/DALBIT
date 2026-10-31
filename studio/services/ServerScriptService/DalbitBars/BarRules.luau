-- The lower bars' and the tablet places' pure rules (phase 6b2, decisions 19, 24, 34, 73; Kit.Bars): what a delivered
-- tray lays at a seat, where on the top in front of the seat it lays it, and the champagne tower's coupes. Plain Luau on
-- plan numbers (x east, y north, z up, Kit.world's), no game access, so the offline tests drive it
-- (studio/services/ServerScriptService/DalbitBars/tests).
--
--   BarRules.items(lines, T, L, towerItem) -> { piece }, towers
--       lines { { item, class, n } }: the tray's menu items (item key, MenuData class, count), or for an NPC party's
--       tray its kitchen classes with item = class. T: Kit.Food.Table; L: Kit.Bars.Lay; towerItem: Kit.Bars.Tower.Item.
--       A piece { recipe, kind (FoodKind), item, fill? } per thing to lay, in order: per drink a glass, with a bottle for
--       every T.GlassesPerBottle drinks of an item (before its glasses); a plate or dessert a Plate; a stew a StewPot.
--       Raw meat and banchan are the grill tables' (none). towers: how many of towerItem the tray brought (laid apart)
--   BarRules.top(seat, cast, L) -> z, d0, d1 or nil
--       the top a diner at `seat` eats at: seat { x, y, z (its top), lx, ly (the way the sitter faces, a unit plan
--       vector) }; cast(x, y) -> the z of the first surface straight down from seat.z + L.Over at (x, y), or nil. It
--       looks every L.Step out to L.Reach along the facing, and takes the highest surface above the seat's top: its z
--       and the run d0..d1 along the facing it covers
--   BarRules.spots(seat, radii, cast, taken, L) -> { { x, y, z, yaw } | false }
--       a place on that top per item (footprint radius radii[i]): along the facing past the top's near edge by the
--       item's width (2 r), at most at the run's middle; the first of L.Slots places side by side (0, +w, -w, +2w, ...,
--       w the item's width) that is on the same top and clear of everything in `taken` ({ x, y, r }, which grows with
--       each place given); false where none is. yaw: the seat's facing (Kit.yaw's degrees, a FACE_* yaw)
--   BarRules.beside(at, radii, taken, L) -> { { x, y, z, yaw } | false }
--       the fallback where a seat has no top: places beside a tablet place's tablet, at { x, y, z (the counter's top),
--       lx, ly (the way its diners face) }, one, two, ... item widths either side along the counter (L.Slots tries),
--       clear of `taken` as spots' are; turned as the tablet
--   BarRules.yawOf(lx, ly) -> degrees: the plan yaw (0 north, 90 west) of a facing
--   BarRules.tower(C, Tiers, Gap) -> { coupes = { { x, y, z } }, trayR, height }
--       the tower's coupes from the top down (so a pour takes the top ones first), relative to the tray's top at its
--       centre: square tiers Tiers, Tiers - 1, ... 1 coupes a side, each a coupe's height over the one below (its foot
--       on the rims), its coupes 2 BowlR + Gap apart and over the gaps below; trayR reaches the foot tier's corner
--       coupes' rims; C: Kit.Bars.Coupe
local BarRules = {}

function BarRules.items(lines, T, L, towerItem: string)
	local out, towers = {}, 0
	for _, line in lines do
		local class = T.KitchenClass[line.class] or line.class
		if line.item == towerItem then
			towers += line.n
		elseif class == "Drink" then
			local b = L.Bottle
			for _ = 1, math.ceil(line.n / T.GlassesPerBottle) do
				table.insert(out, { recipe = b.recipe, kind = b.kind, item = line.item, fill = b.fill })
			end
			local g = L.Recipes.Drink
			for _ = 1, line.n do
				table.insert(out, { recipe = g.recipe, kind = g.kind, item = line.item, fill = g.fill })
			end
		elseif L.Recipes[class] then
			local r = L.Recipes[class]
			for _ = 1, line.n do
				table.insert(out, { recipe = r.recipe, kind = r.kind, item = line.item, fill = r.fill })
			end
		end
	end
	return out, towers
end

function BarRules.yawOf(lx: number, ly: number): number
	return math.deg(math.atan2(-lx, ly))
end

local EPS = 1e-3 -- two casts this close in z hit the same top

function BarRules.top(seat, cast, L): (number?, number?, number?)
	local best, d0, d1
	local n = math.floor(L.Reach / L.Step + EPS)
	for k = 1, n do
		local d = k * L.Step
		local z = cast(seat.x + seat.lx * d, seat.y + seat.ly * d)
		if z and z > seat.z + EPS then
			if best == nil or z > best + EPS then
				best, d0, d1 = z, d, d
			elseif math.abs(z - best) <= EPS and d1 and math.abs(d - (d1 + L.Step)) <= EPS then
				d1 = d
			end
		end
	end
	return best, d0, d1
end

function BarRules.spots(seat, radii: { number }, cast, taken, L)
	local out = {}
	local z, d0, d1 = BarRules.top(seat, cast, L)
	local yaw = BarRules.yawOf(seat.lx, seat.ly)
	local rx, ry = seat.ly, -seat.lx -- the sitter's right
	for i, r in radii do
		out[i] = false
		if not z then
			continue
		end
		local d = math.min(d0 + 2 * r, (d0 + d1) / 2)
		local bx, by = seat.x + seat.lx * d, seat.y + seat.ly * d
		for k = 0, L.Slots - 1 do
			-- 0, +1, -1, +2, -2, ... widths along the top
			local m = math.ceil(k / 2) * (if k % 2 == 1 then 1 else -1)
			local x, y = bx + rx * m * 2 * r, by + ry * m * 2 * r
			local zz = cast(x, y)
			local clear = zz ~= nil and math.abs(zz - z) <= EPS
			for _, t in taken do
				if clear and (t.x - x) ^ 2 + (t.y - y) ^ 2 < (t.r + r) ^ 2 then
					clear = false
				end
			end
			if clear then
				out[i] = { x = x, y = y, z = z, yaw = yaw }
				table.insert(taken, { x = x, y = y, r = r })
				break
			end
		end
	end
	return out
end

function BarRules.beside(at, radii: { number }, taken, L)
	local out = {}
	local yaw = BarRules.yawOf(at.lx, at.ly)
	local rx, ry = at.ly, -at.lx
	for i, r in radii do
		out[i] = false
		for k = 1, L.Slots do
			local m = math.ceil(k / 2) * (if k % 2 == 1 then 1 else -1)
			local x, y = at.x + rx * m * 2 * r, at.y + ry * m * 2 * r
			local clear = true
			for _, t in taken do
				if (t.x - x) ^ 2 + (t.y - y) ^ 2 < (t.r + r) ^ 2 then
					clear = false
				end
			end
			if clear then
				out[i] = { x = x, y = y, z = at.z, yaw = yaw }
				table.insert(taken, { x = x, y = y, r = r })
				break
			end
		end
	end
	return out
end

function BarRules.tower(C, tiers: number, gap: number)
	local pitch = 2 * C.BowlR + gap
	local h = C.FootH + C.StemH + C.BowlH
	local coupes = {}
	for k = tiers - 1, 0, -1 do
		local n = tiers - k
		for i = 1, n do
			for j = 1, n do
				table.insert(coupes, { x = (i - (n + 1) / 2) * pitch, y = (j - (n + 1) / 2) * pitch, z = k * h })
			end
		end
	end
	local corner = (tiers - 1) * pitch / 2 * math.sqrt(2)
	return { coupes = coupes, trayR = corner + C.BowlR, height = tiers * h, pitch = pitch }
end

return BarRules
