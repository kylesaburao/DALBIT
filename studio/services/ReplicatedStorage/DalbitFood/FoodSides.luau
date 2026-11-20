--!strict
-- The food models' 6b3-F dishes and sides (brief 31 F1; brief 22 items 43 and 48): the garlic dish, the scrap dish, the
-- king oyster mushroom slice and plate, the lettuce leaf and its wrap, and a plated dish. Built with FoodDishes' bowl and
-- pile; FoodModels re-exports every function here.
--
--   FoodSides.garlicDish(parent, x, y, z, yaw, opts?)    a banchan dish of sliced garlic (a GRILL item), full (setLevel)
--   FoodSides.scrapDish(parent, x, y, z, yaw)            the small stainless scrap dish, empty; .floor
--   FoodSides.scrapFloor()                               its floor over its foot: where a scrap stands
--   FoodSides.mushroom(parent, x, y, z, yaw, name?)      one king oyster slice (a grill side)
--   FoodSides.mushroomPlate(parent, x, y, z, yaw)        Kit.Food.Models.Mushroom.Count slices (Piece1..) on grey stone;
--                                                        mushroomPlateSize(), mushroomAt(i) its layout
--   FoodSides.lettuceLeaf(parent, x, y, z, yaw, opts?)   a lettuce leaf; opts.wrap the folded wrap
--   FoodSides.plated(parent, x, y, z, yaw, item?, opts?) the house plate with a menu item's food (Kit.Food.Models.Plated)
--   FoodSides.morsel(parent, x, y, z, yaw, opts?)        one morsel off a dish on its own (a laid Morsel): a piece of its
--                                                        banchan (opts.food, a Kit.Finish.Banchan index), else of its
--                                                        plated dish's food (opts.item)
--   FoodSides.side(parent, x, y, z, yaw, class?, opts?)  one grill side on its own (a laid Side) by its grill class
--                                                        (Kit.Food.Table.SideGrillClass's): a mushroom slice, a garlic
--                                                        slice, else a morsel of its banchan (the kimchi's opts.food)
--   FoodSides.NAME, FoodSides.KIND                       the models' names; the piece kinds it adds to FoodDishes
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodSides. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodSides.luau in the project folder.
local K = require("./FoodModelKit")
local FoodDishes = require("./FoodDishes")

local Kit = K.Kit
local S = K.state
local PART = K.PART
local props, newModel, seal, rot, block, boxIn, with, fin, keep =
	K.props, K.newModel, K.seal, K.rot, K.block, K.boxIn, K.with, K.fin, K.keep

local FoodSides = {}

-- the piece kinds this module adds (Kit.Food.Models.Pieces' keys)
FoodSides.KIND = table.freeze({ Garlic = "garlic", Round = "round" })
local KIND = FoodSides.KIND

-- The model names the new constructors give, and FoodRecipes' recipe names (Kit.Food.Table.SideRecipe, Kit.Food.Detail
-- .Simple and the generated FoodMeshes' selectors use the same words)
FoodSides.NAME = table.freeze({
	GarlicDish = "GarlicDish",
	ScrapDish = "ScrapDish",
	MushroomPlate = "MushroomPlate",
	Mushroom = "Mushroom",
	Leaf = "Leaf",
	Wrap = "Wrap",
	Plate = "Plate",
	Morsel = "Morsel",
	Side = "Side",
	Banchan = "Banchan",
	SojuGlass = "SojuGlass",
	BeerGlass = "BeerGlass",
	SojuBottle = "SojuBottle",
	MeatPlate = "MeatPlate",
	StewPot = "StewPot",
	BrownBottle = "BrownBottle",
	WaterBottle = "WaterBottle",
	GiftCard = "GiftCard",
	KitchenCard = "KitchenCard",
	Piece = "Piece",
})
local NAME = FoodSides.NAME

-- the finishes (Kit.Food.Models.Finish's names) more than one model here takes
local FINISH = table.freeze({ Garlic = "Garlic" })

-- sliced garlic, a grill side's round or a plated dish's round piece: a thin disc tipped a little, a paler core on it
local function slice(ctx: any, px: number, py: number, pz: number, k: number)
	local c, rng = ctx.pc, ctx.rng
	local r = c.R * (c.Size[1] + (c.Size[2] - c.Size[1]) * rng:NextNumber())
	local frame = CFrame.new(Kit.world(px, py, pz))
		* Kit.yaw(rng:NextNumber() * 360)
		* CFrame.Angles(math.rad((rng:NextNumber() - 0.5) * 2 * c.Tilt), 0, 0)
	local step = ctx.jit()
	keep(K.discIn(ctx.m, "Food", frame, 0, 0, 0, r, c.T, with(ctx.food, ctx.tone(step))), k)
	keep(
		K.discIn(
			ctx.m,
			"FoodCore",
			frame,
			0,
			0,
			c.T,
			r * c.Core,
			S.D.COPLANAR_SET,
			with(ctx.food, ctx.tone(step + c.CoreStep))
		),
		k
	)
end
FoodDishes.definePiece(KIND.Garlic, slice)
FoodDishes.definePiece(KIND.Round, slice)

-- The garlic dish (a GRILL item, brief 22 item 43): a banchan dish of sliced garlic, full; setLevel empties it.
function FoodSides.garlicDish(parent: Instance, x: number, y: number, z: number, yaw: number, options: any?): any
	local opts: any = options or {}
	local v = S.V.Banchan
	local m = newModel(parent, NAME.GarlicDish, x, y, z, yaw)
	local zfl, zl = FoodDishes.bowl(m, x, y, z, v, fin("Ceramic"))
	FoodDishes.pile(
		m,
		x,
		y,
		zfl,
		v.R - v.WallT,
		fin(FINISH.Garlic),
		KIND.Garlic,
		Random.new(if opts.seed ~= nil then opts.seed else 1)
	)
	seal(m, x, y, z, yaw)
	FoodDishes.setLevel(m, S.V.Levels[1])
	return { model = m, z = zl }
end

-- The scrap dish (item 43: burnt pieces and lettuce stems go in it; a server empties it): a small low stainless bowl,
-- empty. Returns .floor, where a scrap lands.
function FoodSides.scrapDish(parent: Instance, x: number, y: number, z: number, yaw: number): any
	local v = S.V.ScrapDish
	local m = newModel(parent, NAME.ScrapDish, x, y, z, yaw)
	local zfl, zl = FoodDishes.bowl(m, x, y, z, v, fin("Steel"))
	seal(m, x, y, z, yaw)
	return { model = m, z = zl, floor = zfl }
end

-- The scrap dish's floor over its foot (scrapDish's .floor less its z)
function FoodSides.scrapFloor(): number
	local v = S.V.ScrapDish
	return v.FootH + v.FloorT
end

-- One king oyster mushroom slice (cut lengthwise; a grill side): the cream slab along yaw, its brown cap end at +x, the
-- scored cross-hatch on its top. Standing on z at (x, y); `name` for a plate's Piece i.
function FoodSides.mushroom(parent: Instance, x: number, y: number, z: number, yaw: number, name: string?): any
	local v = S.V.Mushroom
	local m = newModel(parent, if name ~= nil then name else NAME.Mushroom, x, y, z, yaw)
	local frame = K.frame(x, y, z, yaw)
	local stemL = v.L - v.CapL
	boxIn(m, "Flesh", frame, -v.CapL / 2, 0, v.T / 2, stemL, v.W, v.T, 0, fin("Mushroom"))
	boxIn(m, "Cap", frame, stemL / 2, 0, v.T * v.CapT / 2, v.CapL, v.W * v.CapW, v.T * v.CapT, 0, fin("MushroomCap"))
	for i = 1, v.Scores do
		local lx = -v.CapL / 2 + ((i - 0.5) / v.Scores - 0.5) * stemL
		for _, s in { -1, 1 } do
			boxIn(
				m,
				"Score",
				frame,
				lx,
				0,
				v.T + v.ScoreT / 2,
				v.ScoreW,
				v.W * v.ScoreSpan,
				v.ScoreT,
				s * v.ScoreYaw,
				fin("MushroomScore")
			)
		end
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = z + v.T * v.CapT }
end

-- The mushroom plate's stone slab size (slices in rows of Mushroom.Cols, StonePlate's margins and gaps) and slice i's
-- place on it (along, across; before the plate's yaw).
function FoodSides.mushroomPlateSize(): (number, number)
	local V = S.V
	local v, sv = V.StonePlate, V.Mushroom
	local rows = math.ceil(sv.Count / sv.Cols)
	return sv.Cols * sv.L + (sv.Cols - 1) * v.Gap + 2 * v.Margin,
		rows * sv.W * sv.CapW + (rows - 1) * v.Gap + 2 * v.Margin
end
function FoodSides.mushroomAt(i: number): (number, number)
	local V = S.V
	local v, sv = V.StonePlate, V.Mushroom
	local rows = math.ceil(sv.Count / sv.Cols)
	local col, row = (i - 1) % sv.Cols, math.floor((i - 1) / sv.Cols)
	return (col - (sv.Cols - 1) / 2) * (sv.L + v.Gap), (row - (rows - 1) / 2) * (sv.W * sv.CapW + v.Gap)
end

-- The king oyster mushroom plate (a GRILL item, item 43: a plate of 6 slices): the grey stone plate (decision 40, raw on
-- grey stone) with Mushroom.Count slices named Piece1.. (as a meat plate's, so a client trims them alike). .pieces.
function FoodSides.mushroomPlate(parent: Instance, x: number, y: number, z: number, yaw: number): any
	local V = S.V
	local v = V.StonePlate
	local L, W = FoodSides.mushroomPlateSize()
	local m = newModel(parent, NAME.MushroomPlate, x, y, z, yaw)
	local stone = fin("Stone")
	local zs = block(m, "Slab", x, y, z, L, W, v.T, yaw, stone)
	local zt = block(m, "Inset", x, y, zs, L - 2 * v.Inset, W - 2 * v.Inset, v.TopT, yaw, stone)
	local pieces = {}
	for i = 1, V.Mushroom.Count do
		local dx, dy = FoodSides.mushroomAt(i)
		local ox, oy = rot(dx, dy, yaw)
		pieces[i] = FoodSides.mushroom(m, x + ox, y + oy, zt, yaw, PART.Piece .. i)
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zt, pieces = pieces, length = L, width = W }
end

-- A lettuce leaf (item 43): flat, a ruffled blade along yaw (its stem at -x) of a middle blade and Lobes side lobes each
-- side fanning out, a pale rib and stem; with opts.wrap, folded into a wrap: a roll of leaf round the meat, which
-- shows at its open end. opts.seed.
function FoodSides.lettuceLeaf(parent: Instance, x: number, y: number, z: number, yaw: number, options: any?): any
	local opts: any = options or {}
	local v = S.V.Leaf
	local rng = Random.new(if opts.seed ~= nil then opts.seed else 1)
	local leafy, rib = fin("Lettuce"), fin("LettuceRib")
	local m = newModel(parent, if opts.wrap == true then NAME.Wrap else NAME.Leaf, x, y, z, yaw)
	local frame = K.frame(x, y, z, yaw)
	local top
	if opts.wrap == true then
		local w = v.Wrap
		-- the roll: Sides blades round its axis (along x), each a chord of the roll, toned a little apart
		local axis = frame * CFrame.new(0, w.R, 0)
		local chord = 2 * w.R * math.tan(math.pi / w.Sides) + v.T
		for k = 0, w.Sides - 1 do
			local a = 2 * math.pi * k / w.Sides
			local cf = axis * CFrame.Angles(a, 0, 0) * CFrame.new(0, w.R - v.T / 2, 0)
			local p = Kit.boxAt(
				m,
				"Food",
				0,
				0,
				0,
				w.L,
				chord,
				v.T,
				0,
				with(leafy, Kit.tone(leafy[2], rng:NextInteger(-v.Jitter, v.Jitter))),
				props()
			)
			p.CFrame = cf
		end
		-- the meat at the open end, and the rib along the outside
		K.coin(
			m,
			"FoodFill",
			axis * CFrame.new(w.L / 2 - S.D.COPLANAR_SET, 0, 0),
			S.D.COPLANAR_SET,
			w.R * w.Fill,
			fin("WrapFill")
		)
		boxIn(m, "FoodRib", frame, 0, 0, 2 * w.R + v.RibT / 2, w.L, v.RibW, v.RibT, 0, rib)
		top = z + 2 * w.R + v.RibT
	else
		boxIn(m, "Food", frame, 0, 0, v.T / 2, v.L, v.W * (1 - v.LobeShare / 2), v.T, 0, leafy)
		for side = -1, 1, 2 do
			for i = 1, v.Lobes do
				local along = ((i - 0.5) / v.Lobes - 0.5) * v.L * v.LobeSpan
				local turn = side * v.LobeTurn * (1 - (i - 1) / v.Lobes)
				local lobe = frame
					* CFrame.new(along, v.T * (1 + i / v.Lobes) / 2, side * v.W / 4)
					* CFrame.Angles(math.rad(side * v.Ruffle * rng:NextNumber()), math.rad(turn), 0)
				K.boxIn(
					m,
					"Food",
					lobe,
					0,
					0,
					0,
					v.L * v.LobeShare / v.Lobes * v.LobeLength,
					v.W * v.LobeShare / 2,
					v.T,
					0,
					with(leafy, Kit.tone(leafy[2], rng:NextInteger(-v.Jitter, v.Jitter)))
				)
			end
		end
		boxIn(m, "FoodRib", frame, -v.StemL / 2, 0, v.T + v.RibT / 2, v.L + v.StemL, v.RibW, v.RibT, 0, rib)
		top = z + 2 * v.T + v.RibT
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = top }
end

-- A plated dish (brief 22 item 48): the house plate with a menu item's food piled on its well, by
-- Kit.Food.Models.Plated[item] (else its Default), full; setLevel empties it. opts.seed.
function FoodSides.plated(
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	item: string?,
	options: any?
): any
	local opts: any = options or {}
	local V = S.V
	local look = if item ~= nil and V.Plated[item] ~= nil then V.Plated[item] else V.Plated.Default
	local built = FoodDishes.plate(parent, x, y, z, yaw)
	local m = built.model
	local v = V.Plate
	FoodDishes.pile(
		m,
		x,
		y,
		built.well,
		v.R * v.WellR,
		with(look.Food),
		look.Kind,
		Random.new(if opts.seed ~= nil then opts.seed else 1)
	)
	seal(m, x, y, z, yaw)
	FoodDishes.setLevel(m, V.Levels[1])
	return { model = m, z = built.z, well = built.well }
end

-- One morsel off a dish on its own (a laid entry's Morsel): a piece of its banchan (opts.food, a Kit.Finish.Banchan index,
-- the piece kind Banchan.Kind's), else of its plated dish's food (Kit.Food.Models.Plated[opts.item], else its Default).
-- opts.seed.
function FoodSides.morsel(parent: Instance, x: number, y: number, z: number, yaw: number, options: any?): any
	local opts: any = options or {}
	local V = S.V
	if opts.food ~= nil then
		local banchan = Kit.Finish.Banchan[opts.food]
		if banchan ~= nil then
			return FoodDishes.piece(parent, x, y, z, yaw, banchan, V.Banchan.Kind[banchan], NAME.Morsel, opts)
		end
		warn("FoodSides: no banchan food " .. tostring(opts.food) .. "; the morsel is drawn as a plated dish's")
	end
	local look = if opts.item ~= nil and V.Plated[opts.item] ~= nil then V.Plated[opts.item] else V.Plated.Default
	return FoodDishes.piece(parent, x, y, z, yaw, with(look.Food), look.Kind, NAME.Morsel, opts)
end

-- One grill side on its own (a laid entry's Side), by its grill class (Kit.Food.Table.SideGrillClass's values): a king
-- oyster slice, a garlic slice, else a morsel of its banchan (the kimchi's: opts.food). opts.seed.
function FoodSides.side(
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	class: string?,
	options: any?
): any
	local classes = Kit.Food.Table.SideGrillClass
	if class == classes[NAME.MushroomPlate] then
		return FoodSides.mushroom(parent, x, y, z, yaw, NAME.Side)
	elseif class == classes[NAME.GarlicDish] then
		return FoodDishes.piece(parent, x, y, z, yaw, fin(FINISH.Garlic), KIND.Garlic, NAME.Side, options)
	end
	return FoodSides.morsel(parent, x, y, z, yaw, options)
end

return FoodSides
