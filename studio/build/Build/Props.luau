--!strict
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

-- A plan rect {x0, y0, x1, y1}.
export type Rect = { number }
-- A palette entry {material, color, Transparency?, Reflectance?} (Kit.Palette).
export type Finish = { [number]: Enum.Material | Color3, Transparency: number?, Reflectance: number? }
-- A place on a table (Furniture.tableGeometry's places): a along the axis from the centre, its side's sign across.
export type Place = { a: number, sign: number }
-- The places of a table or a counter (Props.places): its centre, the unit {ux, uy} of its axis, its depth, its top.
export type PlaceGeometry = {
	cx: number,
	cy: number,
	along: { number },
	depth: number,
	zTop: number,
	places: { Place },
}
-- A grill table's geometry (Furniture.tableGeometry) as its setting reads it: its places' and the top's length and
-- the grill's radius.
export type TableGeometry = {
	cx: number,
	cy: number,
	along: { number },
	depth: number,
	zTop: number,
	length: number,
	grillR: number,
	places: { Place },
}
-- Props.tableSetting's options: spread, the full setting.
export type SettingOpts = { spread: boolean? }
-- Props.bottleService's finishes.
export type BottleServiceFinishes = {
	tray: Finish,
	rim: Finish,
	bucket: Finish,
	ice: Finish,
	glass: Finish,
	foil: Finish,
	tip: Finish,
	flute: Finish,
}
-- Props.gramophone's finishes.
export type GramophoneFinishes = { body: Finish, trim: Finish, record: Finish }
-- Props.frame's finishes.
export type FrameFinishes = { frame: Finish, canvas: Finish }
-- An item in a row across the table (rowAcross): its width w across the table and what builds it at (a, c), none
-- for an empty slot.
type RowItem = { w: number, build: ((a: number, c: number) -> ())? }

local PROP = { decor = true, CastShadow = false }

-- ---------------------------------------------------------------- placement
-- Plan offset (dx, dy) of distance d along plan yaw `yaw`.
local function toward(yaw: number, d: number): (number, number)
	local r = math.rad(yaw)
	return math.cos(r) * d, math.sin(r) * d
end

-- Centres of n equal cells spanning a0..a1.
function Props.spread(a0: number, a1: number, n: number): { number }
	local out: { number }, w = {}, (a1 - a0) / n
	for i = 1, n do
		table.insert(out, a0 + (i - 1) * w + w / 2)
	end
	return out
end

-- n equal cells along the long axis of plan rect r: their centres {x, y} on r's centreline,
-- and the yaw of that axis (0 along plan x, 90 along plan y).
function Props.row(r: Rect, n: number): ({ { number } }, number)
	local out: { { number } } = {}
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
function Props.rect(x: number, y: number, sx: number, sy: number): Rect
	return { x - sx / 2, y - sy / 2, x + sx / 2, y + sy / 2 }
end

-- Alternately -1 and +1 for i = 1, 2, ...: turns and finishes that alternate along a row.
local function alternate(i: number): number
	return if i % 2 == 0 then 1 else -1
end
Props.alternate = alternate

-- A box's eight corners, as signs of its half-size
local CORNERS = {}
for _, sx in { -1, 1 } do
	for _, sy in { -1, 1 } do
		for _, sz in { -1, 1 } do
			table.insert(CORNERS, Vector3.new(sx, sy, sz))
		end
	end
end

-- A prop never stands on a place's footprint: item(scratch) builds one prop into a scratch Model, whose pieces move
-- into m unless a part of it reaches into the square 2 h wide centred on the place `at` (its world CFrame, or nil for
-- none) in its own frame. Returns whether the prop was kept. Its places: a tablet place (offTablet) and a VIP booth
-- table's champagne tower (Kit.Bars.Tower.Footprint); build_mock_test checks the runtime's built tablet and tower
-- against every part.
function Props.offFootprint(m: Instance, at: CFrame?, h: number, item: (Model) -> ()): boolean
	local scratch = Instance.new("Model")
	item(scratch)
	local clear = true
	local descendants: { Instance } = if at ~= nil then scratch:GetDescendants() else {}
	for _, d in descendants do
		if at ~= nil and d:IsA("BasePart") then
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for _, c in CORNERS do
				local q = at:PointToObjectSpace(d.CFrame * (d.Size / 2 * c))
				x0, x1, z0, z1 = math.min(x0, q.X), math.max(x1, q.X), math.min(z0, q.Z), math.max(z1, q.Z)
			end
			if x0 < h and x1 > -h and z0 < h and z1 > -h then
				clear = false
				break
			end
		end
	end
	if clear then
		for _, piece in scratch:GetChildren() do
			piece.Parent = m
		end
	end
	scratch:Destroy()
	return clear
end

-- A counter prop never stands on a tablet place's footprint (Props.offFootprint): the square of the tablet's slab
-- width (Kit.Food.Models.Tablet.W), which holds the tablet's foot and its leaning slab.
function Props.offTablet(m: Instance, at: CFrame?, item: (Model) -> ()): boolean
	return Props.offFootprint(m, at, Kit.Food.Models.Tablet.W / 2, item)
end

-- ---------------------------------------------------------------- primitives
-- Cylinder of radius r and height h.
function Props.disc(
	m: Instance,
	name: string,
	x: number,
	y: number,
	z: number,
	r: number,
	h: number,
	finish: Finish
): number
	Kit.cylinder(m, name, x, y, z, z + h, r, finish, PROP)
	return z + h
end

-- Block sx long (along plan x at yaw 0) by sy, h high, turned by plan yaw `yaw`.
function Props.block(
	m: Instance,
	name: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	h: number,
	yaw: number,
	finish: Finish
): number
	Kit.boxAt(m, name, x, y, z + h / 2, sx, sy, h, yaw, finish, PROP)
	return z + h
end

-- Dish of radius r and height h on a foot ring FOOT_INSET smaller in radius and FOOT_H high,
-- so stacked dishes show their layers.
function Props.footed(
	m: Instance,
	name: string,
	x: number,
	y: number,
	z: number,
	r: number,
	h: number,
	finish: Finish
): number
	local zf = Props.disc(m, name .. "Foot", x, y, z, r - D.FOOT_INSET, D.FOOT_H, finish)
	return Props.disc(m, name, x, y, zf, r, h, finish)
end

-- n of build(z), each standing on the one before, from z; returns the top.
function Props.stack(n: number, z: number, build: (number) -> number): number
	for _ = 1, n do
		z = build(z)
	end
	return z
end

-- ---------------------------------------------------------------- tableware
function Props.plate(m: Instance, x: number, y: number, z: number): number
	return Props.disc(m, "Plate", x, y, z, D.PLATE_R, D.PLATE_T, P.Ceramic)
end

-- PLATE_STACK footed plates.
function Props.plateStack(m: Instance, x: number, y: number, z: number): number
	return Props.stack(D.PLATE_STACK, z, function(zb)
		return Props.footed(m, "Plate", x, y, zb, D.PLATE_R, D.PLATE_T, P.Ceramic)
	end)
end

-- BOWL_STACK footed bowls.
function Props.bowlStack(m: Instance, x: number, y: number, z: number): number
	return Props.stack(D.BOWL_STACK, z, function(zb)
		return Props.footed(m, "Bowl", x, y, zb, D.BOWL_R, D.BOWL_H, P.Ceramic)
	end)
end

-- Side dish (banchan), one low cylinder in the colour of its food.
function Props.banchan(m: Instance, x: number, y: number, z: number, food: Finish): number
	return Props.disc(m, "Banchan", x, y, z, D.BANCHAN_R, D.BANCHAN_H, food)
end

-- Stainless chopstick pair, one block.
function Props.chopsticks(m: Instance, x: number, y: number, z: number, yaw: number): number
	return Props.block(m, "Chopsticks", x, y, z, D.CHOPSTICK_L, D.CHOPSTICK_W, D.CHOPSTICK_T, yaw, P.Stainless)
end

-- Bottle in `glass` (SojuGlass or BrownGlass): body and neck.
function Props.bottle(m: Instance, x: number, y: number, z: number, glass: Finish): number
	local zn = Props.disc(m, "Bottle", x, y, z, D.BOTTLE_R, D.BOTTLE_H, glass)
	return Props.disc(m, "BottleNeck", x, y, zn, D.NECK_R, D.NECK_H, glass)
end

-- Glass tumbler.
function Props.tumbler(m: Instance, x: number, y: number, z: number): number
	return Props.disc(m, "Tumbler", x, y, z, D.TUMBLER_R, D.TUMBLER_H, P.Glass)
end

-- Stainless cocktail shaker: body and a narrower cap.
function Props.shaker(m: Instance, x: number, y: number, z: number): number
	local zc = Props.disc(m, "Shaker", x, y, z, D.SHAKER_R, D.SHAKER_H, P.Stainless)
	return Props.disc(m, "ShakerCap", x, y, zc, D.SHAKER_CAP_R, D.SHAKER_CAP_H, P.Stainless)
end

-- Book standing upright, BOOK_W thick along plan x at yaw 0, BOOK_D deep and h high.
function Props.book(m: Instance, x: number, y: number, z: number, h: number, yaw: number, finish: Finish): number
	return Props.block(m, "Book", x, y, z, D.BOOK_W, D.BOOK_D, h, yaw, finish)
end

-- Oak-bound menus stacked MENUS high, every other one turned MENU_YAW.
function Props.menus(m: Instance, x: number, y: number, z: number): number
	for i = 1, D.MENUS do
		z = Props.block(m, "Menu", x, y, z, D.MENU_L, D.MENU_W, D.MENU_T, (alternate(i) + 1) / 2 * D.MENU_YAW, P.Oak)
	end
	return z
end

-- ---------------------------------------------------------------- kitchen
-- Frying pan in Grate with its handle out from the rim along plan yaw `yaw`, flush with the
-- rim's top.
function Props.pan(m: Instance, x: number, y: number, z: number, yaw: number): number
	local top = Props.disc(m, "Pan", x, y, z, D.PAN_R, D.PAN_H, P.Grate)
	local dx, dy = toward(yaw, D.PAN_R + D.PAN_HANDLE_L / 2)
	Props.block(
		m,
		"PanHandle",
		x + dx,
		y + dy,
		top - D.PAN_HANDLE_T,
		D.PAN_HANDLE_L,
		D.PAN_HANDLE_W,
		D.PAN_HANDLE_T,
		yaw,
		P.Grate
	)
	return top
end

-- Thin slice of meat (Beef or Pork).
function Props.slice(m: Instance, x: number, y: number, z: number, yaw: number, meat: Finish): number
	return Props.block(m, "Slice", x, y, z, D.SLICE_L, D.SLICE_W, D.SLICE_T, yaw, meat)
end

-- Cut of meat or chopped food, one block in the colour of the food.
function Props.cut(m: Instance, x: number, y: number, z: number, yaw: number, food: Finish): number
	return Props.block(m, "Cut", x, y, z, D.CUT_L, D.CUT_W, D.CUT_H, yaw, food)
end

-- Oak cutting board (the district's noodle bar, Shops.luau).
function Props.board(m: Instance, x: number, y: number, z: number, yaw: number): number
	return Props.block(m, "Board", x, y, z, D.BOARD_L, D.BOARD_W, D.BOARD_T, yaw, P.Oak)
end

-- Knife centred on (x, y), its stainless blade toward plan yaw `yaw` and its black handle behind.
function Props.knife(m: Instance, x: number, y: number, z: number, yaw: number): number
	local l = D.KNIFE_L + D.KNIFE_HANDLE_L
	local bx, by = toward(yaw, (l - D.KNIFE_L) / 2)
	local top = Props.block(m, "Blade", x + bx, y + by, z, D.KNIFE_L, D.KNIFE_W, D.KNIFE_T, yaw, P.Stainless)
	local hx, hy = toward(yaw, -(l - D.KNIFE_HANDLE_L) / 2)
	return math.max(
		top,
		Props.block(
			m,
			"KnifeHandle",
			x + hx,
			y + hy,
			z,
			D.KNIFE_HANDLE_L,
			D.KNIFE_HANDLE_W,
			D.KNIFE_HANDLE_T,
			yaw,
			P.Hood
		)
	)
end

-- Stainless gastronorm tray with `food` heaped in it, GN_LIP in from its edges.
function Props.gastronorm(m: Instance, x: number, y: number, z: number, yaw: number, food: Finish): number
	local top = Props.block(m, "Gastronorm", x, y, z, D.GN_L, D.GN_W, D.GN_H, yaw, P.Stainless)
	local l = 2 * D.GN_LIP
	return Props.block(m, "Food", x, y, top, D.GN_L - l, D.GN_W - l, D.FOOD_H, yaw, food)
end

-- Stainless tray sx long by sy, TRAY_T thick, for meat cuts.
function Props.tray(m: Instance, x: number, y: number, z: number, sx: number, sy: number, yaw: number): number
	return Props.block(m, "Tray", x, y, z, sx, sy, D.TRAY_T, yaw, P.Stainless)
end

-- Stainless utensil crock with UTENSILS oak handles standing on it in a row across it.
function Props.crock(m: Instance, x: number, y: number, z: number): number
	local top = Props.disc(m, "Crock", x, y, z, D.CROCK_R, D.CROCK_H, P.Stainless)
	for _, ux in Props.spread(x - D.CROCK_R, x + D.CROCK_R, D.UTENSILS) do
		Props.block(m, "Utensil", ux, y, top, D.UTENSIL_W, D.UTENSIL_W, D.UTENSIL_H, 0, P.Oak)
	end
	return top + D.UTENSIL_H
end

-- Stainless seasoning tin.
function Props.tin(m: Instance, x: number, y: number, z: number): number
	return Props.disc(m, "Tin", x, y, z, D.TIN_R, D.TIN_H, P.Stainless)
end

-- Stainless tongs lying along plan yaw `yaw`.
function Props.tongs(m: Instance, x: number, y: number, z: number, yaw: number): number
	return Props.block(m, "Tongs", x, y, z, D.TONGS_L, D.TONGS_W, D.TONGS_T, yaw, P.Stainless)
end

-- ---------------------------------------------------------------- DJ gear
-- Deck: a matte black body with a stainless platter, its width along plan yaw `yaw` (default 0).
function Props.deck(m: Instance, x: number, y: number, z: number, yaw: number?): number
	local top = Props.block(m, "Deck", x, y, z, D.DECK_W, D.DECK_D, D.DECK_H, if yaw ~= nil then yaw else 0, P.Hood)
	return Props.disc(m, "Platter", x, y, top, D.PLATTER_R, D.PLATTER_T, P.Stainless)
end

-- Mixer: a matte black body, its width along plan yaw `yaw` (default 0), with a brass fader strip
-- running across it.
function Props.mixer(m: Instance, x: number, y: number, z: number, yaw: number?): number
	local turn = if yaw ~= nil then yaw else 0
	local top = Props.block(m, "Mixer", x, y, z, D.MIXER_W, D.DECK_D, D.MIXER_H, turn, P.Hood)
	return Props.block(m, "Fader", x, y, top, D.FADER_W, D.FADER_L, D.FADER_T, turn, P.Brass)
end

-- Two decks either side of a mixer centred on (x, y), along plan yaw `yaw` (default 0, plan x).
function Props.djGear(m: Instance, x: number, y: number, z: number, yaw: number?): Instance
	local turn = if yaw ~= nil then yaw else 0
	Props.mixer(m, x, y, z, turn)
	local at = D.MIXER_W / 2 + D.DECK_GAP + D.DECK_W / 2
	for _, s in { -1, 1 } do
		local dx, dy = toward(turn, s * at)
		Props.deck(m, x + dx, y + dy, z, turn)
	end
	return m
end

-- ---------------------------------------------------------------- bar ware and bottle service (phase 5c1)
-- Champagne flute: a foot, a stem and the bowl, in `glass`.
function Props.flute(m: Instance, x: number, y: number, z: number, glass: Finish): number
	local zs = Props.disc(m, "FluteFoot", x, y, z, D.FLUTE_FOOT_R, D.FLUTE_FOOT_T, glass)
	local zb = Props.disc(m, "FluteStem", x, y, zs, D.FLUTE_STEM_R, D.FLUTE_STEM_H, glass)
	return Props.disc(m, "Flute", x, y, zb, D.FLUTE_GLASS_R, D.FLUTE_GLASS_H, glass)
end

-- Champagne bottle in `glass`: body, a narrower shoulder, the neck and a `foil` capsule over its top.
function Props.champagne(m: Instance, x: number, y: number, z: number, glass: Finish, foil: Finish): number
	local zs = Props.disc(m, "Champagne", x, y, z, D.CHAMP_R, D.CHAMP_H, glass)
	local zn = Props.disc(m, "ChampagneShoulder", x, y, zs, (D.CHAMP_R + D.NECK_R) / 2, D.CHAMP_SHOULDER_H, glass)
	local zf = Props.disc(m, "ChampagneNeck", x, y, zn, D.NECK_R, D.NECK_H - D.CHAMP_FOIL_H, glass)
	return Props.disc(m, "ChampagneFoil", x, y, zf, D.NECK_R + D.FOOT_H / 2, D.CHAMP_FOIL_H, foil)
end

-- Sparkler bottle: a champagne bottle with a sparkler stick in its neck and a bright `tip` on it.
function Props.sparkler(m: Instance, x: number, y: number, z: number, glass: Finish, foil: Finish, tip: Finish): number
	local zt =
		Props.disc(m, "SparklerStick", x, y, Props.champagne(m, x, y, z, glass, foil), D.SPARKLER_R, D.SPARKLER_L, foil)
	return Props.disc(m, "SparklerTip", x, y, zt, D.SPARK_R, 2 * D.SPARK_R, tip)
end

-- Square spirit bottle in `glass`: a square body, the neck and a `cap`.
function Props.spirit(m: Instance, x: number, y: number, z: number, glass: Finish, cap: Finish): number
	local zn = Props.block(m, "Spirit", x, y, z, D.SPIRIT_W, D.SPIRIT_W, D.SPIRIT_H, 0, glass)
	local zc = Props.disc(m, "SpiritNeck", x, y, zn, D.NECK_R, D.NECK_H - D.CAP_H, glass)
	return Props.disc(m, "SpiritCap", x, y, zc, D.NECK_R + D.FOOT_H / 2, D.CAP_H, cap)
end

-- Ice bucket in `finish` with a `rim` band round its top and two handles, `ice` heaped FOOD_H over it, and
-- BUCKET_BOTTLES champagne bottles (`glass`, `foil`) standing in the ice side by side along plan x.
function Props.iceBucket(
	m: Instance,
	x: number,
	y: number,
	z: number,
	finish: Finish,
	rim: Finish,
	ice: Finish,
	glass: Finish,
	foil: Finish
): number
	local top = Props.disc(m, "Bucket", x, y, z, D.BUCKET_R, D.BUCKET_H, finish)
	Props.disc(m, "BucketRim", x, y, top - D.HANDLE_H, D.BUCKET_R + D.FOOT_H, D.HANDLE_H, rim)
	Props.disc(m, "Ice", x, y, top, D.BUCKET_R - D.FOOT_H, D.FOOD_H, ice)
	for _, s in { -1, 1 } do
		Props.block(
			m,
			"BucketHandle",
			x,
			y + s * (D.BUCKET_R + D.HANDLE_H / 2),
			top - 2 * D.HANDLE_H,
			D.HANDLE_H * 2,
			D.HANDLE_H,
			D.HANDLE_H,
			0,
			rim
		)
	end
	-- the bottles stand on the bucket's floor in equal cells across it
	for _, s in Props.spread(x - D.BUCKET_R, x + D.BUCKET_R, D.BUCKET_BOTTLES) do
		Props.champagne(m, s, y, z + D.FOOT_H, glass, foil)
	end
	return top
end

-- Presenter tray sx by sy turned by plan yaw `yaw`, TRAY_T thick in `finish`, on a `rim` band TRAY_RIM proud of
-- its edge, under the tray's top.
function Props.presenter(
	m: Instance,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	yaw: number,
	finish: Finish,
	rim: Finish
): number
	local r = 2 * D.TRAY_RIM
	Props.block(m, "TrayRim", x, y, z, sx + r, sy + r, D.TRAY_T - D.TRAY_RIM, yaw, rim)
	return Props.block(m, "PresenterTray", x, y, z, sx, sy, D.TRAY_T, yaw, finish)
end

-- A booth table's bottle service centred on (x, y) at z, along plan yaw 0: on a presenter tray, an ice bucket
-- with its bottles in the middle, a sparkler bottle at each end, and a set of FLUTES flutes in a row in front
-- (plan -y) and behind; finishes f: tray, rim, bucket, ice, glass (bottles), foil, tip (the sparkler), flute.
function Props.bottleService(m: Instance, x: number, y: number, z: number, f: BottleServiceFinishes): Instance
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
function Props.teaLight(
	m: Instance,
	x: number,
	y: number,
	z: number,
	holder: Finish,
	wax: Finish,
	flame: Finish
): number
	Props.disc(m, "TeaLightHolder", x, y, z, D.TEALIGHT_R, D.TEALIGHT_H, holder)
	local zw = Props.disc(m, "TeaLight", x, y, z + D.FOOT_H, D.TEALIGHT_R - D.FOOT_H, D.TEALIGHT_H / 2, wax)
	return Props.disc(m, "Flame", x, y, zw, D.FLAME_R, D.FLAME_H, flame)
end

-- Jigger: two cups end to end, in `finish`.
function Props.jigger(m: Instance, x: number, y: number, z: number, finish: Finish): number
	local zc = Props.disc(m, "Jigger", x, y, z, D.JIGGER_R, D.JIGGER_H, finish)
	return Props.disc(m, "Jigger", x, y, zc, D.JIGGER_R / 2 + D.FOOT_H, D.JIGGER_H, finish)
end

-- ---------------------------------------------------------------- Korean table and lounge pieces (phase 5c2)
-- Spoon lying along plan yaw `yaw` (its bowl toward yaw): a SPOON_BOWL_R bowl and a handle, in `finish`
-- (default Stainless).
function Props.spoon(m: Instance, x: number, y: number, z: number, yaw: number, finish: Finish?): number
	local f: Finish = if finish ~= nil then finish else P.Stainless
	local bx, by = toward(yaw, (D.SPOON_L - 2 * D.SPOON_BOWL_R) / 2)
	Props.disc(m, "SpoonBowl", x + bx, y + by, z, D.SPOON_BOWL_R, D.SPOON_T, f)
	local hx, hy = toward(yaw, -D.SPOON_BOWL_R)
	return Props.block(m, "Spoon", x + hx, y + hy, z, D.SPOON_L - 2 * D.SPOON_BOWL_R, D.SPOON_W, D.SPOON_T, yaw, f)
end

-- Chopstick rest, a small ceramic block lying along plan yaw `yaw`.
function Props.chopstickRest(m: Instance, x: number, y: number, z: number, yaw: number): number
	return Props.block(m, "ChopstickRest", x, y, z, D.REST_L, D.REST_W, D.REST_H, yaw, P.Ceramic)
end

-- Rice bowl (a stainless gonggi) on its foot ring.
function Props.riceBowl(m: Instance, x: number, y: number, z: number): number
	return Props.footed(m, "RiceBowl", x, y, z, D.RICE_BOWL_R, D.RICE_BOWL_H, P.Stainless)
end

-- Stainless water cup.
function Props.waterCup(m: Instance, x: number, y: number, z: number): number
	return Props.disc(m, "WaterCup", x, y, z, D.CUP_R, D.CUP_H, P.Stainless)
end

-- Ssam: a walnut basket with LETTUCE_LEAVES lettuce leaves laid in it, turned in a fan.
function Props.ssam(m: Instance, x: number, y: number, z: number): number
	local top = Props.disc(m, "SsamBasket", x, y, z, D.BASKET_R, D.BASKET_H, P.Walnut)
	for i = 1, D.LETTUCE_LEAVES do
		Props.block(
			m,
			"Leaf",
			x,
			y,
			top + (i - 1) * D.LETTUCE_T,
			D.LETTUCE_L,
			D.LETTUCE_W,
			D.LETTUCE_T,
			i * D.LETTUCE_FAN,
			P.Greens
		)
	end
	return top + D.LETTUCE_LEAVES * D.LETTUCE_T
end

-- Sauce trio: three ceramic dishes SAUCE_PITCH apart along plan yaw `yaw`, each with its sauce (Kit.Finish.Sauces
-- in turn) a foot's inset in from its rim.
function Props.sauceTrio(m: Instance, x: number, y: number, z: number, yaw: number): number
	local top = z
	for i, sauce in Kit.Finish.Sauces do
		local dx, dy = toward(yaw, (i - (#Kit.Finish.Sauces + 1) / 2) * D.SAUCE_PITCH)
		local zt = Props.disc(m, "SauceDish", x + dx, y + dy, z, D.SAUCE_R, D.SAUCE_H, P.Ceramic)
		top = Props.disc(m, "Sauce", x + dx, y + dy, zt - D.FOOT_H, D.SAUCE_R - D.FOOT_INSET / 2, D.FOOT_H, sauce)
	end
	return top
end

-- Meat platter along plan yaw `yaw`: a black-stone board PLATTER_L by PLATTER_W with PLATTER_SLICES slices fanned
-- along it, beef and pork in turn, each turned CUT_YAW either way and laid on the one before.
function Props.meatPlatter(m: Instance, x: number, y: number, z: number, yaw: number): number
	local top = Props.block(m, "Platter", x, y, z, D.PLATTER_L, D.PLATTER_W, D.PLATTER_T, yaw, P.BlackStone)
	local n = D.PLATTER_SLICES
	for i = 1, n do
		local dx, dy = toward(yaw, (i - (n + 1) / 2) * (D.PLATTER_L - D.SLICE_W) / n)
		Props.slice(
			m,
			x + dx,
			y + dy,
			top + (i - 1) * D.SLICE_T,
			yaw + 90 + alternate(i) * D.CUT_YAW,
			if i % 2 == 1 then P.Beef else P.Pork
		)
	end
	return top + n * D.SLICE_T
end

-- Kitchen scissors lying along plan yaw `yaw`: two stainless blades crossed SCISSORS_OPEN degrees.
function Props.scissors(m: Instance, x: number, y: number, z: number, yaw: number): number
	for _, s in { -1, 1 } do
		Props.block(
			m,
			"Scissors",
			x,
			y,
			z + (s + 1) / 2 * D.SCISSORS_T,
			D.SCISSORS_L,
			D.SCISSORS_W,
			D.SCISSORS_T,
			yaw + s * D.SCISSORS_OPEN / 2,
			P.Stainless
		)
	end
	return z + 2 * D.SCISSORS_T
end

-- Call button (B5): a matte black base with a brass button.
function Props.callButton(m: Instance, x: number, y: number, z: number): number
	local zt = Props.disc(m, "CallButtonBase", x, y, z, D.CALL_R, D.CALL_H, P.Hood)
	return Props.disc(m, "CallButton", x, y, zt, D.CALL_R / 2, D.CALL_H / 2, P.Brass)
end

-- Napkin box (B7) along plan yaw `yaw`: a walnut box with a tissue standing out of its slot.
function Props.napkinBox(m: Instance, x: number, y: number, z: number, yaw: number): number
	local zt = Props.block(m, "NapkinBox", x, y, z, D.NAPKIN_L, D.NAPKIN_W, D.NAPKIN_H, yaw, P.Walnut)
	return Props.block(m, "Napkin", x, y, zt, D.NAPKIN_L / 2, D.NAPKIN_W / 2, D.NAPKIN_TUFT, yaw, P.Ceramic)
end

-- Utensil box (B8, a sujeo box) along plan yaw `yaw`: a walnut box with spoon handles and chopsticks standing in
-- it, side by side along it.
function Props.utensilBox(m: Instance, x: number, y: number, z: number, yaw: number): number
	local zt = Props.block(m, "UtensilBox", x, y, z, D.UTENSIL_BOX_L, D.UTENSIL_BOX_W, D.UTENSIL_BOX_H, yaw, P.Walnut)
	for _, s in { -1, 1 } do
		local dx, dy = toward(yaw, s * D.UTENSIL_BOX_L / 2 / 2)
		Props.block(
			m,
			if s < 0 then "Spoons" else "Chopsticks",
			x + dx,
			y + dy,
			zt,
			D.UTENSIL_BOX_L / 2 - D.UTENSIL_W,
			D.UTENSIL_BOX_W - D.UTENSIL_W,
			D.UTENSIL_H / 2,
			yaw,
			P.Stainless
		)
	end
	return zt + D.UTENSIL_H / 2
end

-- Menu card (B6): an oak card standing in a slotted walnut base, its face toward plan yaw `yaw`.
function Props.menuCard(m: Instance, x: number, y: number, z: number, yaw: number): number
	local zb = Props.block(
		m,
		"MenuCardBase",
		x,
		y,
		z,
		D.MENU_CARD_W,
		D.MENU_CARD_BASE,
		D.MENU_CARD_BASE / 2,
		yaw + 90,
		P.Walnut
	)
	return Props.block(m, "MenuCard", x, y, zb, D.MENU_CARD_W, D.MENU_CARD_T, D.MENU_CARD_H, yaw + 90, P.Oak)
end

-- Table number (L2) on a brass stand: a disc base, a stem and a plate, its face toward plan yaw `yaw`.
function Props.tableNumber(m: Instance, x: number, y: number, z: number, yaw: number): number
	local zs = Props.disc(m, "NumberBase", x, y, z, D.NUMBER_BASE_R, D.NUMBER_BASE_T, P.Brass)
	local zp = Props.disc(m, "NumberStem", x, y, zs, D.NUMBER_STEM_R, D.NUMBER_STEM_H, P.Brass)
	return Props.block(
		m,
		"NumberPlate",
		x,
		y,
		zp,
		D.NUMBER_PLATE_W,
		D.NUMBER_PLATE_T,
		D.NUMBER_PLATE_H,
		yaw + 90,
		P.Brass
	)
end

-- Onggi jar r round and h high in `finish` (default Kit.Finish.Onggi): a body over its lower half, a shoulder
-- ONGGI_SHOULDER as wide up to ONGGI_LID_H under the top, and a lid ONGGI_LID as wide.
function Props.onggi(m: Instance, x: number, y: number, z: number, r: number, h: number, finish: Finish?): number
	local f: Finish = if finish ~= nil then finish else Kit.Finish.Onggi
	local zs = Props.disc(m, "Onggi", x, y, z, r, h / 2, f)
	local zl = Props.disc(m, "OnggiShoulder", x, y, zs, r * D.ONGGI_SHOULDER, h / 2 - D.ONGGI_LID_H, f)
	return Props.disc(m, "OnggiLid", x, y, zl, r * D.ONGGI_LID, D.ONGGI_LID_H, f)
end

-- Decanter in `glass` (opaque behind Glass: BarBrown): a square body, the neck and a stopper.
function Props.decanter(m: Instance, x: number, y: number, z: number, glass: Finish): number
	local zn = Props.block(m, "Decanter", x, y, z, D.DECANTER_W, D.DECANTER_W, D.DECANTER_H, 0, glass)
	local zs = Props.disc(m, "DecanterNeck", x, y, zn, D.NECK_R, D.NECK_H, glass)
	return Props.disc(m, "DecanterStopper", x, y, zs, D.STOPPER_R, D.STOPPER_H, glass)
end

-- Cigar box along plan yaw `yaw`: a walnut box with a `band` (Gold or Brass) round it, half way up.
function Props.cigarBox(m: Instance, x: number, y: number, z: number, yaw: number, band: Finish): number
	local zt = Props.block(m, "CigarBox", x, y, z, D.CIGAR_L, D.CIGAR_W, D.CIGAR_H, yaw, P.Walnut)
	Props.block(
		m,
		"CigarBand",
		x,
		y,
		z + D.CIGAR_H / 2 - D.BRASS_LINE / 2,
		D.CIGAR_L + 2 * D.BRASS_LINE_D,
		D.CIGAR_W + 2 * D.BRASS_LINE_D,
		D.BRASS_LINE,
		yaw,
		band
	)
	return zt
end

-- Playing cards: a deck and a card dealt off it, turned CUT_YAW.
function Props.cards(m: Instance, x: number, y: number, z: number, yaw: number): number
	local zt = Props.block(m, "Deck", x, y, z, D.CARD_L, D.CARD_W, D.CARD_DECK_H, yaw, P.Ceramic)
	local dx, dy = toward(yaw, D.CARD_L)
	Props.block(m, "Card", x + dx, y + dy, z, D.CARD_L, D.CARD_W, D.CARD_T, yaw + D.CUT_YAW, P.Ceramic)
	return zt
end

-- Chips: a stack in each finish of `finishes`, side by side along plan yaw `yaw`, CHIP_STEP shorter in turn.
function Props.chips(m: Instance, x: number, y: number, z: number, yaw: number, finishes: { Finish }): number
	local top = z
	for i, f in finishes do
		local dx, dy = toward(yaw, (i - (#finishes + 1) / 2) * 2 * (D.CHIP_R + D.FOOT_H))
		top = math.max(top, Props.disc(m, "Chips", x + dx, y + dy, z, D.CHIP_R, D.CHIP_H - (i - 1) * D.CHIP_STEP, f))
	end
	return top
end

-- Gramophone facing plan yaw `yaw`, finishes f {body, trim, record}: a body, a turntable with its record and
-- label, a winding crank on the body's side, a tone arm, and a horn of GRAMOPHONE_HORN tubes widening up and back
-- from the arm's foot, ending in a bell.
function Props.gramophone(m: Instance, x: number, y: number, z: number, yaw: number, f: GramophoneFinishes): number
	local zt = Props.block(m, "Gramophone", x, y, z, D.GRAMO_W, D.GRAMO_W, D.GRAMO_H, yaw, f.body)
	local zr = Props.disc(m, "Turntable", x, y, zt, D.GRAMO_PLATTER_R, D.PLATTER_T, f.trim)
	zr = Props.disc(m, "Record", x, y, zr, D.GRAMO_PLATTER_R - D.FOOT_INSET / 2, D.PLATTER_T, f.record)
	Props.disc(m, "RecordLabel", x, y, zr, D.GRAMO_PLATTER_R / 2 / 2, D.FOOT_H / 2, f.body)
	local cx, cy = toward(yaw + 90, D.GRAMO_W / 2 + D.GRAMO_CRANK / 2)
	Props.block(
		m,
		"Crank",
		x + cx,
		y + cy,
		z + D.GRAMO_H / 2,
		D.GRAMO_CRANK,
		D.UTENSIL_W,
		D.UTENSIL_W,
		yaw + 90,
		f.trim
	)
	-- the arm's foot at the back corner, the arm across the record
	local fx, fy = toward(yaw, -D.GRAMO_W / 2 + D.GRAMO_PLATTER_R / 2 / 2)
	Kit.tube(
		m,
		"ToneArm",
		x + fx,
		y + fy,
		zr + D.UTENSIL_W,
		x,
		y,
		zr + D.UTENSIL_W,
		D.UTENSIL_W / 2,
		f.trim,
		{ decor = true, CastShadow = false }
	)
	local px, py, pz, r = x + fx, y + fy, zr, D.UTENSIL_W
	local bx, by = toward(yaw, -D.GRAMO_HORN_L)
	for i = 1, D.GRAMO_HORN do
		local qx, qy, qz = px + bx / D.GRAMO_HORN, py + by / D.GRAMO_HORN, pz + D.GRAMO_HORN_L / D.GRAMO_HORN
		local rr = r + i * (D.GRAMO_BELL_R - r) / D.GRAMO_HORN
		Kit.tube(m, "Horn", px, py, pz, qx, qy, qz, rr, f.trim, { decor = true, CastShadow = false })
		px, py, pz = qx, qy, qz
	end
	return pz
end

-- Framed picture (F5) on a wall face at c across plan `axis` ("x" or "y"), from a0 to a1 along it and z0 to z1,
-- standing out in direction `out` (+1/-1): a frame of FRAME_W members FRAME_D deep from the shared corners
-- (Kit.trimFrame, the joint rule) and a canvas set FRAME_D / 2 back in it. Finishes f: frame, canvas.
function Props.frame(
	m: Instance,
	axis: string,
	a0: number,
	a1: number,
	c: number,
	out: number,
	z0: number,
	z1: number,
	f: FrameFinishes
): number
	local d = D.FRAME_D
	Kit.trimFrame(m, "Frame", axis, a0, a1, c + out * d / 2, z0, z1, D.FRAME_W, d, f.frame, PROP)
	local w = D.FRAME_W
	local b0, b1, c0, c1 = a0 + w, a1 - w, c, c + out * d / 2
	if axis == "x" then
		Kit.box(m, "Canvas", b0, math.min(c0, c1), z0 + w, b1, math.max(c0, c1), z1 - w, f.canvas, PROP)
	else
		Kit.box(m, "Canvas", math.min(c0, c1), b0, z0 + w, math.max(c0, c1), b1, z1 - w, f.canvas, PROP)
	end
	return z1
end

-- Steam off a disc (Props.disc, a Kit.cylinder: its local X is up, so it rises off the Right face): a ParticleEmitter
-- "Steam" in Kit.Motion.SteamTexture (the engine's smoke), built off and tagged Kit.Motion.SteamTag; the client motion
-- script gives it the Kit.Motion steam values and starts it on each client. No light. Returns the emitter.
function Props.steam(disc: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Steam"
	e.Texture = Kit.Motion.SteamTexture
	e.EmissionDirection = Enum.NormalId.Right
	e.Enabled = false
	e:AddTag(Kit.Motion.SteamTag)
	e.Parent = disc
	return e
end

-- Dolsot (a stone pot) on a walnut trivet: the pot, a rim band, and the stew in Kit.Finish.Stew a foot below its
-- rim, steaming (Props.steam).
function Props.dolsot(m: Instance, x: number, y: number, z: number): number
	local zp = Props.block(m, "Trivet", x, y, z, D.TRIVET, D.TRIVET, D.TRIVET_T, 0, P.Walnut)
	local zt = Props.disc(m, "Dolsot", x, y, zp, D.DOLSOT_R, D.DOLSOT_H, P.BlackStone)
	Props.disc(m, "DolsotRim", x, y, zt - D.HANDLE_H, D.DOLSOT_R + D.FOOT_H, D.HANDLE_H, P.BlackStone)
	local zs = zt - D.FOOT_H
	Props.steam(Kit.cylinder(m, "Stew", x, y, zs, zs + D.FOOT_H / 2, D.DOLSOT_R - D.FOOT_INSET, Kit.Finish.Stew, PROP))
	return zt
end

-- Tasting flight (E4) along plan yaw `yaw`: a walnut board FLIGHT_T thick with FLIGHT_CUPS ceramic cups (opaque, so it
-- draws behind Glass) FLIGHT_CUP_R round in a row on it, SETTING_GAP apart and from its edges.
function Props.flight(m: Instance, x: number, y: number, z: number, yaw: number): number
	local n, r, gap = D.FLIGHT_CUPS, D.FLIGHT_CUP_R, D.SETTING_GAP
	local len = n * 2 * r + (n + 1) * gap
	local zt = Props.block(m, "FlightBoard", x, y, z, len, 2 * r + 2 * gap, D.FLIGHT_T, yaw, P.Walnut)
	for i = 1, n do
		local dx, dy = toward(yaw, (i - (n + 1) / 2) * (2 * r + gap))
		Props.disc(m, "FlightCup", x + dx, y + dy, zt, r, D.SHOT_H, P.Ceramic)
	end
	return zt + D.SHOT_H
end

-- ---------------------------------------------------------------- table setting
-- The plan yaw of direction (dx, dy).
local function yawOf(dx: number, dy: number): number
	return math.deg(math.atan2(dy, dx))
end

-- n items (RowItem: its width w across the table, build(a, c) or none) side by side across the table at a, SETTING_GAP
-- apart, the row centred on the table's axis; an item with no build is an empty slot w wide.
local function rowAcross(a: number, items: { RowItem })
	local total = (#items - 1) * D.SETTING_GAP
	for _, it in items do
		total += it.w
	end
	local c = -total / 2
	for _, it in items do
		local build = it.build
		if build ~= nil then
			build(a, c + it.w / 2)
		end
		c += it.w + D.SETTING_GAP
	end
end

-- A place's pieces along the table's axis from the plate's centre: the chopsticks (beside), the spoon (spoonAt) and
-- the water cup (cupAt) on the diner's right, the rice bowl (bowlAt) on the left; and the place's reach each way, to
-- the rice bowl's rim (left) and the cup's (right).
local function placeOffsets()
	local beside = D.PLATE_R + D.CHOPSTICK_GAP + D.CHOPSTICK_W / 2
	local spoonAt = beside + D.CHOPSTICK_W / 2 + D.CHOPSTICK_GAP + D.SPOON_BOWL_R
	local cupAt = spoonAt + D.SPOON_BOWL_R + D.CHOPSTICK_GAP + D.CUP_R
	local bowlAt = D.PLATE_R + D.CHOPSTICK_GAP + D.RICE_BOWL_R
	return {
		beside = beside,
		spoonAt = spoonAt,
		cupAt = cupAt,
		bowlAt = bowlAt,
		left = bowlAt + D.RICE_BOWL_R,
		right = cupAt + D.CUP_R,
	}
end

-- How far a place (Props.places) reaches along the table's axis from its plate's centre: {left, right}, to the
-- diner's left and right.
function Props.placeReach(): { left: number, right: number }
	local o = placeOffsets()
	return { left = o.left, right = o.right }
end

-- The places of a table with geometry g (cx, cy, along, depth, zTop, places {a, sign}: Furniture.tableGeometry's, or
-- any counter's), at points a along its axis from its centre and c across it. At each place: the plate PLATE_EDGE in
-- from the long edge, the chopsticks across the table on a rest under their inner ends and the spoon beside them on
-- the diner's right, the rice bowl on the left, the water cup past the spoon and an empty shot glass beside the cup
-- toward the diner (brief 31 F3: "every place's empty setting has its own shot glass beside the water cup").
function Props.places(m: Instance, g: PlaceGeometry): Instance
	local cx, cy, ux, uy = g.cx, g.cy, g.along[1], g.along[2]
	local z = g.zTop
	local function at(a: number, c: number): (number, number)
		return cx + ux * a + uy * c, cy + uy * a + ux * c
	end
	local alongYaw = if ux ~= 0 then 0 else 90
	local acrossYaw = if ux ~= 0 then 90 else 0
	local across = g.depth / 2 - D.PLATE_EDGE - D.PLATE_R
	local flip = uy * uy - ux * ux
	local o = placeOffsets()
	for _, p in g.places do
		local r = p.sign * flip -- the diner's right hand, along the axis
		local c = p.sign * across
		local x, y = at(p.a, c)
		Props.plate(m, x, y, z)
		x, y = at(p.a + r * o.beside, c - p.sign * (D.CHOPSTICK_L / 2 - D.REST_W))
		local zr = Props.chopstickRest(m, x, y, z, alongYaw)
		x, y = at(p.a + r * o.beside, c)
		Props.chopsticks(m, x, y, zr, acrossYaw)
		x, y = at(p.a + r * o.spoonAt, c)
		Props.spoon(m, x, y, z, yawOf(-p.sign * uy, -p.sign * ux))
		x, y = at(p.a - r * o.bowlAt, c)
		Props.riceBowl(m, x, y, z)
		x, y = at(p.a + r * o.cupAt, c)
		Props.waterCup(m, x, y, z)
		-- the place's empty shot glass beside the cup, toward the diner (inside the place's reach along the axis)
		x, y = at(p.a + r * o.cupAt, c + p.sign * (D.CUP_R + D.CHOPSTICK_GAP + D.SHOT_R))
		Props.disc(m, "Shot", x, y, z, D.SHOT_R, D.SHOT_H, P.Glass)
	end
	return m
end

-- The full setting of a grill table with geometry g (an empty table: its cutlery set, no food or drink; the diners'
-- centre and their orders bring those), at points a along its axis from its centre and c across it: its places
-- (Props.places). Across each end, past a banchan pair's room beyond the grill's rim (BANCHAN_CLEAR, two rows of
-- BANCHAN_R dishes BANCHAN_GAP apart: the space by the grill kept clear), a row: across the high end two empty shot
-- glasses either side of an empty slot a soju bottle wide, an empty slot the ssam basket's width, the napkin box and the
-- table number (the empty slots keep the number where seat 1 is counted from, Kit.Food.Table.NumberPlate); across the
-- low end the utensil box, an empty slot the sauce trio's width, the call button and the menu card facing the table.
function Props.spreadSetting(m: Instance, g: TableGeometry): Instance
	local cx, cy, ux, uy = g.cx, g.cy, g.along[1], g.along[2]
	local z = g.zTop
	local function at(a: number, c: number): (number, number)
		return cx + ux * a + uy * c, cy + uy * a + ux * c
	end
	local alongYaw = if ux ~= 0 then 0 else 90
	Props.places(m, g)
	-- the ends past the banchan pair's room
	local a2 = g.grillR + D.BANCHAN_CLEAR + 4 * D.BANCHAN_R + D.BANCHAN_GAP
	local ae = (a2 + g.length / 2) / 2
	local faceIn = yawOf(-ux, -uy)
	local function shot(a: number, c: number)
		local x, y = at(a, c)
		Props.disc(m, "Shot", x, y, z, D.SHOT_R, D.SHOT_H, P.Glass)
	end
	rowAcross(ae, {
		{ w = 2 * D.SHOT_R, build = shot },
		{ w = 2 * D.BOTTLE_R },
		{ w = 2 * D.SHOT_R, build = shot },
		{ w = 2 * D.BASKET_R },
		{
			w = D.NAPKIN_W,
			build = function(a: number, c: number)
				local x, y = at(a, c)
				Props.napkinBox(m, x, y, z, alongYaw)
			end,
		},
		{
			w = 2 * D.NUMBER_BASE_R,
			build = function(a: number, c: number)
				local x, y = at(a, c)
				Props.tableNumber(m, x, y, z, faceIn)
			end,
		},
	})
	rowAcross(-ae, {
		{
			w = D.UTENSIL_BOX_W,
			build = function(a: number, c: number)
				local x, y = at(a, c)
				Props.utensilBox(m, x, y, z, alongYaw)
			end,
		},
		{ w = (#Kit.Finish.Sauces - 1) * D.SAUCE_PITCH + 2 * D.SAUCE_R },
		{
			w = 2 * D.CALL_R,
			build = function(a: number, c: number)
				local x, y = at(a, c)
				Props.callButton(m, x, y, z)
			end,
		},
		{
			w = D.MENU_CARD_W,
			build = function(a: number, c: number)
				local x, y = at(a, c)
				Props.menuCard(m, x, y, z, yawOf(ux, uy))
			end,
		},
	})
	return m
end

-- The setting of a grill table with geometry g (Build.Furniture.tableGeometry): at each place a
-- plate PLATE_EDGE in from the long edge in front of the seat, and the chopsticks across the
-- table CHOPSTICK_GAP beside the plate on the diner's right.
-- opts.spread (phase 5c2; B1, B4, B6, B7, B8): the full setting (spreadSetting above) instead.
function Props.tableSetting(m: Instance, g: TableGeometry, opts: SettingOpts?): Instance
	if opts ~= nil and opts.spread then
		return Props.spreadSetting(m, g)
	end
	local cx, cy, ux, uy = g.cx, g.cy, g.along[1], g.along[2]
	local z = g.zTop
	local across = g.depth / 2 - D.PLATE_EDGE - D.PLATE_R
	local beside = D.PLATE_R + D.CHOPSTICK_GAP + D.CHOPSTICK_W / 2
	-- a diner on side sign faces -sign across; their right hand lies sign * right along the axis
	local right = uy * uy - ux * ux
	local yaw = if ux ~= 0 then 90 else 0 -- across the table
	for _, p in g.places do
		local px, py = cx + ux * p.a + uy * p.sign * across, cy + uy * p.a + ux * p.sign * across
		Props.plate(m, px, py, z)
		local b = p.sign * right * beside
		Props.chopsticks(m, px + ux * b, py + uy * b, z, yaw)
	end
	return m
end

return Props
