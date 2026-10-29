-- Prop templates (F11): tableware, cookware, food, bar ware, books and DJ gear from plain blocks and cylinders
-- (no CSG), every dimension from Kit.Detail; a grill table's setting; placement helpers.
-- Every prop is decor (CanCollide and CanTouch off) and casts no shadow. Each template builds
-- into the model it is given, standing on z at plan (x, y), and returns the z of its top; the
-- caller chunks one object per model. Elongated props lie along plan x at yaw 0 (plan degrees,
-- as Kit.boxAt takes them).
-- Mirror of studio/build/Build/Props.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local P, D = Kit.Palette, Kit.Detail

local Props = {}

local PROP = { decor = true, CastShadow = false }

-- ---------------------------------------------------------------- placement
-- Plan offset (dx, dy) of distance d along plan yaw `yaw`.
local function toward(yaw, d)
	local r = math.rad(yaw)
	return math.cos(r) * d, math.sin(r) * d
end

-- Centres of n equal cells spanning a0..a1.
function Props.spread(a0, a1, n)
	local out, w = {}, (a1 - a0) / n
	for i = 1, n do
		table.insert(out, a0 + (i - 1) * w + w / 2)
	end
	return out
end

-- n equal cells along the long axis of plan rect r: their centres {x, y} on r's centreline,
-- and the yaw of that axis (0 along plan x, 90 along plan y).
function Props.row(r, n)
	local out = {}
	if r[3] - r[1] >= r[4] - r[2] then
		for _, x in Props.spread(r[1], r[3], n) do
			table.insert(out, { x, (r[2] + r[4]) / 2 })
		end
		return out, 0
	end
	for _, y in Props.spread(r[2], r[4], n) do
		table.insert(out, { (r[1] + r[3]) / 2, y })
	end
	return out, 90
end

-- Plan rect sx by sy centred on (x, y).
function Props.rect(x, y, sx, sy)
	return { x - sx / 2, y - sy / 2, x + sx / 2, y + sy / 2 }
end

-- Alternately -1 and +1 for i = 1, 2, ...: turns and finishes that alternate along a row.
local function alternate(i)
	return i % 2 == 0 and 1 or -1
end
Props.alternate = alternate

-- ---------------------------------------------------------------- primitives
-- Cylinder of radius r and height h.
function Props.disc(m, name, x, y, z, r, h, finish)
	Kit.cylinder(m, name, x, y, z, z + h, r, finish, PROP)
	return z + h
end

-- Block sx long (along plan x at yaw 0) by sy, h high, turned by plan yaw `yaw`.
function Props.block(m, name, x, y, z, sx, sy, h, yaw, finish)
	Kit.boxAt(m, name, x, y, z + h / 2, sx, sy, h, yaw, finish, PROP)
	return z + h
end

-- Dish of radius r and height h on a foot ring FOOT_INSET smaller in radius and FOOT_H high,
-- so stacked dishes show their layers.
function Props.footed(m, name, x, y, z, r, h, finish)
	local zf = Props.disc(m, name .. "Foot", x, y, z, r - D.FOOT_INSET, D.FOOT_H, finish)
	return Props.disc(m, name, x, y, zf, r, h, finish)
end

-- n of build(z), each standing on the one before, from z; returns the top.
function Props.stack(n, z, build)
	for _ = 1, n do
		z = build(z)
	end
	return z
end

-- ---------------------------------------------------------------- tableware
function Props.plate(m, x, y, z)
	return Props.disc(m, "Plate", x, y, z, D.PLATE_R, D.PLATE_T, P.Ceramic)
end

-- PLATE_STACK footed plates.
function Props.plateStack(m, x, y, z)
	return Props.stack(D.PLATE_STACK, z, function(zb)
		return Props.footed(m, "Plate", x, y, zb, D.PLATE_R, D.PLATE_T, P.Ceramic)
	end)
end

-- BOWL_STACK footed bowls.
function Props.bowlStack(m, x, y, z)
	return Props.stack(D.BOWL_STACK, z, function(zb)
		return Props.footed(m, "Bowl", x, y, zb, D.BOWL_R, D.BOWL_H, P.Ceramic)
	end)
end

-- Side dish (banchan), one low cylinder in the colour of its food.
function Props.banchan(m, x, y, z, food)
	return Props.disc(m, "Banchan", x, y, z, D.BANCHAN_R, D.BANCHAN_H, food)
end

-- Stainless chopstick pair, one block.
function Props.chopsticks(m, x, y, z, yaw)
	return Props.block(m, "Chopsticks", x, y, z, D.CHOPSTICK_L, D.CHOPSTICK_W, D.CHOPSTICK_T, yaw, P.Stainless)
end

-- Bottle in `glass` (SojuGlass or BrownGlass): body and neck.
function Props.bottle(m, x, y, z, glass)
	local zn = Props.disc(m, "Bottle", x, y, z, D.BOTTLE_R, D.BOTTLE_H, glass)
	return Props.disc(m, "BottleNeck", x, y, zn, D.NECK_R, D.NECK_H, glass)
end

-- Glass tumbler.
function Props.tumbler(m, x, y, z)
	return Props.disc(m, "Tumbler", x, y, z, D.TUMBLER_R, D.TUMBLER_H, P.Glass)
end

-- Stainless cocktail shaker: body and a narrower cap.
function Props.shaker(m, x, y, z)
	local zc = Props.disc(m, "Shaker", x, y, z, D.SHAKER_R, D.SHAKER_H, P.Stainless)
	return Props.disc(m, "ShakerCap", x, y, zc, D.SHAKER_CAP_R, D.SHAKER_CAP_H, P.Stainless)
end

-- Book standing upright, BOOK_W thick along plan x at yaw 0, BOOK_D deep and h high.
function Props.book(m, x, y, z, h, yaw, finish)
	return Props.block(m, "Book", x, y, z, D.BOOK_W, D.BOOK_D, h, yaw, finish)
end

-- Oak-bound menus stacked MENUS high, every other one turned MENU_YAW.
function Props.menus(m, x, y, z)
	for i = 1, D.MENUS do
		z = Props.block(m, "Menu", x, y, z, D.MENU_L, D.MENU_W, D.MENU_T, (alternate(i) + 1) / 2 * D.MENU_YAW, P.Oak)
	end
	return z
end

-- ---------------------------------------------------------------- kitchen
-- Frying pan in Grate with its handle out from the rim along plan yaw `yaw`, flush with the
-- rim's top.
function Props.pan(m, x, y, z, yaw)
	local top = Props.disc(m, "Pan", x, y, z, D.PAN_R, D.PAN_H, P.Grate)
	local dx, dy = toward(yaw, D.PAN_R + D.PAN_HANDLE_L / 2)
	Props.block(m, "PanHandle", x + dx, y + dy, top - D.PAN_HANDLE_T, D.PAN_HANDLE_L, D.PAN_HANDLE_W, D.PAN_HANDLE_T,
		yaw, P.Grate)
	return top
end

-- Thin slice of meat (Beef or Pork).
function Props.slice(m, x, y, z, yaw, meat)
	return Props.block(m, "Slice", x, y, z, D.SLICE_L, D.SLICE_W, D.SLICE_T, yaw, meat)
end

-- Cut of meat or chopped food, one block in the colour of the food.
function Props.cut(m, x, y, z, yaw, food)
	return Props.block(m, "Cut", x, y, z, D.CUT_L, D.CUT_W, D.CUT_H, yaw, food)
end

-- Oak cutting board.
function Props.board(m, x, y, z, yaw)
	return Props.block(m, "Board", x, y, z, D.BOARD_L, D.BOARD_W, D.BOARD_T, yaw, P.Oak)
end

-- Knife centred on (x, y), its stainless blade toward plan yaw `yaw` and its black handle behind.
function Props.knife(m, x, y, z, yaw)
	local l = D.KNIFE_L + D.KNIFE_HANDLE_L
	local bx, by = toward(yaw, (l - D.KNIFE_L) / 2)
	local top = Props.block(m, "Blade", x + bx, y + by, z, D.KNIFE_L, D.KNIFE_W, D.KNIFE_T, yaw, P.Stainless)
	local hx, hy = toward(yaw, -(l - D.KNIFE_HANDLE_L) / 2)
	return math.max(top, Props.block(m, "KnifeHandle", x + hx, y + hy, z, D.KNIFE_HANDLE_L, D.KNIFE_HANDLE_W,
		D.KNIFE_HANDLE_T, yaw, P.Hood))
end

-- Stainless gastronorm tray with `food` heaped in it, GN_LIP in from its edges.
function Props.gastronorm(m, x, y, z, yaw, food)
	local top = Props.block(m, "Gastronorm", x, y, z, D.GN_L, D.GN_W, D.GN_H, yaw, P.Stainless)
	local l = 2 * D.GN_LIP
	return Props.block(m, "Food", x, y, top, D.GN_L - l, D.GN_W - l, D.FOOD_H, yaw, food)
end

-- Stainless tray sx long by sy, TRAY_T thick, for meat cuts.
function Props.tray(m, x, y, z, sx, sy, yaw)
	return Props.block(m, "Tray", x, y, z, sx, sy, D.TRAY_T, yaw, P.Stainless)
end

-- Stainless utensil crock with UTENSILS oak handles standing on it in a row across it.
function Props.crock(m, x, y, z)
	local top = Props.disc(m, "Crock", x, y, z, D.CROCK_R, D.CROCK_H, P.Stainless)
	for _, ux in Props.spread(x - D.CROCK_R, x + D.CROCK_R, D.UTENSILS) do
		Props.block(m, "Utensil", ux, y, top, D.UTENSIL_W, D.UTENSIL_W, D.UTENSIL_H, 0, P.Oak)
	end
	return top + D.UTENSIL_H
end

-- Stainless seasoning tin.
function Props.tin(m, x, y, z)
	return Props.disc(m, "Tin", x, y, z, D.TIN_R, D.TIN_H, P.Stainless)
end

-- Stainless tongs lying along plan yaw `yaw`.
function Props.tongs(m, x, y, z, yaw)
	return Props.block(m, "Tongs", x, y, z, D.TONGS_L, D.TONGS_W, D.TONGS_T, yaw, P.Stainless)
end

-- ---------------------------------------------------------------- DJ gear
-- Deck: a matte black body with a stainless platter, its width along plan yaw `yaw` (default 0).
function Props.deck(m, x, y, z, yaw)
	local top = Props.block(m, "Deck", x, y, z, D.DECK_W, D.DECK_D, D.DECK_H, yaw or 0, P.Hood)
	return Props.disc(m, "Platter", x, y, top, D.PLATTER_R, D.PLATTER_T, P.Stainless)
end

-- Mixer: a matte black body, its width along plan yaw `yaw` (default 0), with a brass fader strip
-- running across it.
function Props.mixer(m, x, y, z, yaw)
	yaw = yaw or 0
	local top = Props.block(m, "Mixer", x, y, z, D.MIXER_W, D.DECK_D, D.MIXER_H, yaw, P.Hood)
	return Props.block(m, "Fader", x, y, top, D.FADER_W, D.FADER_L, D.FADER_T, yaw, P.Brass)
end

-- Two decks either side of a mixer centred on (x, y), along plan yaw `yaw` (default 0, plan x).
function Props.djGear(m, x, y, z, yaw)
	yaw = yaw or 0
	Props.mixer(m, x, y, z, yaw)
	local at = D.MIXER_W / 2 + D.DECK_GAP + D.DECK_W / 2
	for _, s in { -1, 1 } do
		local dx, dy = toward(yaw, s * at)
		Props.deck(m, x + dx, y + dy, z, yaw)
	end
	return m
end

-- ---------------------------------------------------------------- bar ware and bottle service (phase 5c1)
-- Champagne flute: a foot, a stem and the bowl, in `glass`.
function Props.flute(m, x, y, z, glass)
	local zs = Props.disc(m, "FluteFoot", x, y, z, D.FLUTE_FOOT_R, D.FLUTE_FOOT_T, glass)
	local zb = Props.disc(m, "FluteStem", x, y, zs, D.FLUTE_STEM_R, D.FLUTE_STEM_H, glass)
	return Props.disc(m, "Flute", x, y, zb, D.FLUTE_GLASS_R, D.FLUTE_GLASS_H, glass)
end

-- Champagne bottle in `glass`: body, a narrower shoulder, the neck and a `foil` capsule over its top.
function Props.champagne(m, x, y, z, glass, foil)
	local zs = Props.disc(m, "Champagne", x, y, z, D.CHAMP_R, D.CHAMP_H, glass)
	local zn = Props.disc(m, "ChampagneShoulder", x, y, zs, (D.CHAMP_R + D.NECK_R) / 2, D.CHAMP_SHOULDER_H, glass)
	local zf = Props.disc(m, "ChampagneNeck", x, y, zn, D.NECK_R, D.NECK_H - D.CHAMP_FOIL_H, glass)
	return Props.disc(m, "ChampagneFoil", x, y, zf, D.NECK_R + D.FOOT_H / 2, D.CHAMP_FOIL_H, foil)
end

-- Sparkler bottle: a champagne bottle with a sparkler stick in its neck and a bright `tip` on it.
function Props.sparkler(m, x, y, z, glass, foil, tip)
	local zt = Props.disc(m, "SparklerStick", x, y, Props.champagne(m, x, y, z, glass, foil), D.SPARKLER_R, D.SPARKLER_L,
		foil)
	return Props.disc(m, "SparklerTip", x, y, zt, D.SPARK_R, 2 * D.SPARK_R, tip)
end

-- Square spirit bottle in `glass`: a square body, the neck and a `cap`.
function Props.spirit(m, x, y, z, glass, cap)
	local zn = Props.block(m, "Spirit", x, y, z, D.SPIRIT_W, D.SPIRIT_W, D.SPIRIT_H, 0, glass)
	local zc = Props.disc(m, "SpiritNeck", x, y, zn, D.NECK_R, D.NECK_H - D.CAP_H, glass)
	return Props.disc(m, "SpiritCap", x, y, zc, D.NECK_R + D.FOOT_H / 2, D.CAP_H, cap)
end

-- Ice bucket in `finish` with a `rim` band round its top and two handles, `ice` heaped FOOD_H over it, and
-- BUCKET_BOTTLES champagne bottles (`glass`, `foil`) standing in the ice side by side along plan x.
function Props.iceBucket(m, x, y, z, finish, rim, ice, glass, foil)
	local top = Props.disc(m, "Bucket", x, y, z, D.BUCKET_R, D.BUCKET_H, finish)
	Props.disc(m, "BucketRim", x, y, top - D.HANDLE_H, D.BUCKET_R + D.FOOT_H, D.HANDLE_H, rim)
	Props.disc(m, "Ice", x, y, top, D.BUCKET_R - D.FOOT_H, D.FOOD_H, ice)
	for _, s in { -1, 1 } do
		Props.block(m, "BucketHandle", x, y + s * (D.BUCKET_R + D.HANDLE_H / 2), top - 2 * D.HANDLE_H, D.HANDLE_H * 2,
			D.HANDLE_H, D.HANDLE_H, 0, rim)
	end
	-- the bottles stand on the bucket's floor in equal cells across it
	for _, s in Props.spread(x - D.BUCKET_R, x + D.BUCKET_R, D.BUCKET_BOTTLES) do
		Props.champagne(m, s, y, z + D.FOOT_H, glass, foil)
	end
	return top
end

-- Presenter tray sx by sy turned by plan yaw `yaw`, TRAY_T thick in `finish`, on a `rim` band TRAY_RIM proud of
-- its edge, under the tray's top.
function Props.presenter(m, x, y, z, sx, sy, yaw, finish, rim)
	local r = 2 * D.TRAY_RIM
	Props.block(m, "TrayRim", x, y, z, sx + r, sy + r, D.TRAY_T - D.TRAY_RIM, yaw, rim)
	return Props.block(m, "PresenterTray", x, y, z, sx, sy, D.TRAY_T, yaw, finish)
end

-- A booth table's bottle service centred on (x, y) at z, along plan yaw 0: on a presenter tray, an ice bucket
-- with its bottles in the middle, a sparkler bottle at each end, and a set of FLUTES flutes in a row in front
-- (plan -y) and behind; finishes f: tray, rim, bucket, ice, glass (bottles), foil, tip (the sparkler), flute.
function Props.bottleService(m, x, y, z, f)
	local zt = Props.presenter(m, x, y, z, D.TRAY_L, D.TRAY_W, 0, f.tray, f.rim)
	Props.iceBucket(m, x, y, zt, f.bucket, f.rim, f.ice, f.glass, f.foil)
	local e = D.TRAY_L / 2 - D.CHAMP_R - D.TRAY_RIM
	for _, s in { -1, 1 } do
		Props.sparkler(m, x + s * e, y, zt, f.glass, f.foil, f.tip)
	end
	local row = D.TRAY_W / 2 - D.FLUTE_FOOT_R - D.TRAY_RIM
	for i, fx in Props.spread(x - e, x + e, D.FLUTES) do
		Props.flute(m, fx, y + alternate(i) * row, zt, f.flute)
	end
	return m
end

-- Tea light: a `holder`, its candle (`wax`) and the LED `flame`.
function Props.teaLight(m, x, y, z, holder, wax, flame)
	Props.disc(m, "TeaLightHolder", x, y, z, D.TEALIGHT_R, D.TEALIGHT_H, holder)
	local zw = Props.disc(m, "TeaLight", x, y, z + D.FOOT_H, D.TEALIGHT_R - D.FOOT_H, D.TEALIGHT_H / 2, wax)
	return Props.disc(m, "Flame", x, y, zw, D.FLAME_R, D.FLAME_H, flame)
end

-- Cordless table lamp: a `base` disc and stem, a glowing `shade`, a cap disc on it.
function Props.cordlessLamp(m, x, y, z, base, shade)
	local h, sh = D.CORDLESS_H, D.CORDLESS_SHADE_H
	local zs = Props.disc(m, "LampFoot", x, y, z, D.CORDLESS_R, D.FOOT_H, base)
	local zt = Props.disc(m, "LampStem", x, y, zs, D.CORDLESS_STEM_R, h - sh - D.FOOT_H - D.FOOT_H, base)
	local zc = Props.disc(m, "LampShade", x, y, zt, D.CORDLESS_R, sh, shade)
	return Props.disc(m, "LampCap", x, y, zc, D.CORDLESS_R, D.FOOT_H, base)
end

-- Jigger: two cups end to end, in `finish`.
function Props.jigger(m, x, y, z, finish)
	local zc = Props.disc(m, "Jigger", x, y, z, D.JIGGER_R, D.JIGGER_H, finish)
	return Props.disc(m, "Jigger", x, y, zc, D.JIGGER_R / 2 + D.FOOT_H, D.JIGGER_H, finish)
end

-- ---------------------------------------------------------------- table setting
-- The setting of a grill table with geometry g (Build.Furniture.tableGeometry): at each place a
-- plate PLATE_EDGE in from the long edge in front of the seat, and the chopsticks across the
-- table CHOPSTICK_GAP beside the plate on the diner's right; on the centreline three banchan,
-- one on the low side of the grill and two on its high side, the nearest BANCHAN_CLEAR beyond
-- the rim (clear of a terrace vent's posts, and under the vent).
function Props.tableSetting(m, g)
	local cx, cy, ux, uy = g.cx, g.cy, g.along[1], g.along[2]
	local z = g.zTop
	local across = g.depth / 2 - D.PLATE_EDGE - D.PLATE_R
	local beside = D.PLATE_R + D.CHOPSTICK_GAP + D.CHOPSTICK_W / 2
	-- a diner on side sign faces -sign across; their right hand lies sign * right along the axis
	local right = uy * uy - ux * ux
	local yaw = ux ~= 0 and 90 or 0 -- across the table
	for _, p in g.places do
		local px, py = cx + ux * p.a + uy * p.sign * across, cy + uy * p.a + ux * p.sign * across
		Props.plate(m, px, py, z)
		local b = p.sign * right * beside
		Props.chopsticks(m, px + ux * b, py + uy * b, z, yaw)
	end
	local a = g.grillR + D.BANCHAN_CLEAR + D.BANCHAN_R
	local pitch = 2 * D.BANCHAN_R + D.BANCHAN_GAP
	for _, d in { { -a, P.Kimchi }, { a, P.Greens }, { a + pitch, P.Ceramic } } do
		Props.banchan(m, cx + ux * d[1], cy + uy * d[1], z, d[2])
	end
	return m
end

return Props
