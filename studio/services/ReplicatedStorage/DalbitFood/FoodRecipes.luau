--!strict
-- The food's recipes for TableDetail (brief 22 items 22 and 25; docs/detail-notes/6b/interfaces.md, "Item 22:
-- TableDetail"): how each client builds a food entry (TableItems) in full near and simple far, and how the server builds
-- a held item's copy (the same full). Sizes and finishes are Kit.Food.Models' (full) and Kit.Food.Detail.Simple's (far).
--
--   Plate       full: FoodModels.plate, or its FlairId's Plate flair in its place. simple: one disc
--   Banchan     full: FoodModels.banchan of Kit.Finish.Banchan[Food], Seed, at its Level and DishLeft (its share
--               left, stepping it within the Level). simple: one disc
--   SojuGlass   full: FoodModels.sojuGlass at its Fill; with a FlairId the Cup flair stands in for the glass round the
--               soju. simple: one cylinder
--   BeerGlass   full: FoodModels.beerGlass at its Fill. simple: one cylinder
--   SojuBottle  full: FoodModels.sojuBottle, Seed, at its Fill. simple: one cylinder
--   BrownBottle full: FoodModels.brownBottle (a beer order's bottle), Seed, at its Fill. simple: one cylinder
--   the vessels (FoodModels.VESSEL: BrassKettle, BrassBowl, Teapot, TeaCup, HighballGlass, Coupe, StemGlass, TallGlass,
--               RocksGlass; brief 72 item 18)  full: its FoodModels constructor at its Fill, holding its FoodItem (the
--               liquid's finish, the ice or glow stick). simple: one cylinder
--   Spill       full: FoodModels.spill (Kit.Food.Pour.SpillRecipe), Seed. simple: nothing
--   MeatPlate   full: FoodModels.meatPlate of Kit.Food.Table.PlatePieces pieces of its Class's cut (MeatClass the
--               meat's tones, Seed), showing its Pieces left. simple: one slab and one slab per piece left
--   StewPot     full: FoodModels.stewPot, Seed. simple: one cylinder
--   GiftCard    full: FoodModels.giftCard reading FROM <GiftName>. simple: nothing
--   KitchenCard full: the same card reading FROM THE KITCHEN over <GiftName> (a player cook's or bartender's, TEAM). simple: nothing
--   Plate with a FoodItem (a delivered dish, brief 22 item 48): full: FoodModels.plated, the item's food on the plate at
--               its Level and DishLeft (Kit.Food.Models.Plated). simple: one disc
--   BeerGlass   its FoodItem Somaek fills it paler (FoodModels.DRINK)
--   WaterBottle full: FoodModels.waterBottle at its Fill. simple: one cylinder
--   ScrapDish   full: FoodModels.scrapDish. simple: one cylinder
--   GarlicDish  full: FoodModels.garlicDish, Seed, at its Level and DishLeft. simple: one disc
--   MushroomPlate  full: FoodModels.mushroomPlate showing its Pieces left. simple: one slab
--   Leaf        full: FoodModels.lettuceLeaf, Seed. simple: nothing
--   Piece       a grill piece taken onto a plate (Grill.encode's attributes, Frozen): full: FoodModels.meat cooked as
--               it was taken, its Down side down. simple: one slab in its up side's tone
--   Morsel      a morsel laid off a dish (the hand's Place): full: FoodModels.morsel, a piece of its banchan (Food) or of
--               its plated dish's food (FoodItem), Seed. simple: nothing
--   Side        a side laid off its dish: full: FoodModels.side by its grill Class (a mushroom or garlic slice, else the
--               kimchi's banchan piece by Food), Seed. simple: nothing
--   Wrap        a wrap laid on a plate: full: FoodModels.lettuceLeaf folded (opts.wrap), Seed. simple: nothing
-- Updates on a full model: Level and DishLeft (Banchan, GarlicDish, a delivered Plate), Fill (the glasses and the
-- bottle), Pieces (MeatPlate, MushroomPlate);
-- any other change rebuilds it.
-- Meshes (brief 72, docs/detail-notes/72/runtime-switch.md section 2.1): every full is dressed right after its
-- constructor (FoodMeshModels.dress by its recipe name and the entry's attributes; a parts model where no mesh is ready)
-- and every update restages it (FoodMeshModels.restage) after its level or trim and before its fill. A worn Plate flair
-- replaces only the vessel (FoodMeshModels.isVessel); a meshed Piece is coloured through FoodMeshModels.paint. The recipe
-- names are FoodSides.NAME's (FoodModels.NAME), as the generated FoodMeshes' selectors name them.
--   FoodRecipes.register(TableDetail)      defines them
--   FoodRecipes.onSlab(parent, slab) -> Model?   a grill piece's near meat (FoodModels.meat, its PieceLen share of the
--                                          cut's length long) on its slab, carrying the slab's MeatClass; dressed
--                                          as Kit.Food.Mesh.SlabRecipe on the slab's attributes, its meshes shortened
--                                          to that share (FoodMeshModels.shorten);
--                                          FoodRecipes.follow(model, slab) moves it with the slab
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodRecipes. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodRecipes.luau in the project folder.
local FoodModelKit = require("./FoodModelKit")
local FoodModels = require("./FoodModels")
local TableItems = require("./TableItems")
local Grill = require("./Grill")
local FoodActRules = require("./FoodActRules")
local FoodMeshModels = require("./FoodMeshModels")

local Kit = FoodModelKit.Kit

-- an entry's attributes (TableItems), as TableDetail hands them to a recipe
type Attrs = { [string]: any }
-- a recipe's builders (TableDetail.define's): the full and far models, and whether a changed attribute was applied
export type Recipe = {
	full: (parent: Instance, attrs: Attrs) -> Model?,
	simple: ((parent: Instance, attrs: Attrs) -> Model?)?,
	update: ((model: Model, attrs: Attrs, name: string) -> boolean)?,
}
-- a far look's size and finish (Kit.Food.Detail.Simple's entries)
type Simple = { R: number, H: number, Finish: any }
type SimpleSlab = { T: number, Finish: any }
type Piece = Grill.Piece

local FoodRecipes = {}

local D, M, T = Kit.Food.Detail, Kit.Food.Models, Kit.Food.Table
local A, S = D.Attr, D.Simple
local PROP = { decor = true, CastShadow = false }
local NAME = FoodModels.NAME
local VESSEL = FoodModels.VESSEL
local MESH = Kit.Food.Mesh
-- Roblox's class name read here
local BASE_PART = "BasePart"

-- ---------------------------------------------------------------- the simple parts
local function holder(parent: Instance, name: string, pivot: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = pivot
	m.Parent = parent
	return m
end

-- a vertical cylinder of radius r and height h standing on the pivot, in a Model of its own
local function cylinder(parent: Instance, name: string, pivot: CFrame, s: Simple): Model
	local m = holder(parent, name, pivot)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(s.H, 2 * s.R, 2 * s.R)
	p.CFrame = pivot * CFrame.new(0, s.H / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	Kit.finish(p, FoodModels.resolve(s.Finish), PROP)
	p.Parent = m
	return m
end

-- a stone plate's far look: one slab L by W, `s.T` thick, standing on the pivot, in a Model of its own
local function stoneSlab(parent: Instance, name: string, pivot: CFrame, L: number, W: number, s: SimpleSlab): Model
	local m = holder(parent, name, pivot)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(L, s.T, W)
	p.CFrame = pivot * CFrame.new(0, s.T / 2, 0)
	Kit.finish(p, FoodModels.resolve(s.Finish), PROP)
	p.Parent = m
	return m
end

-- ---------------------------------------------------------------- pieces
-- the side tables of FoodModels.meat: its bottom and its top
local FACES = table.freeze({ "bottom", "top" })

-- a meshed meat's tinted parts (FoodSide and FoodRole) painted at one stage of its class
local function tintMeshed(model: Model, class: string, stage: string, fraction: number)
	local tones = FoodModels.tones()
	for _, d in model:GetDescendants() do
		local role = d:GetAttribute(M.RoleAttribute)
		if type(role) == "string" and d:GetAttribute(M.SideAttribute) ~= nil and d:IsA(BASE_PART) then
			local colour, material, transparency = FoodModelKit.FoodTone.part(tones, class, role, stage, fraction)
			FoodMeshModels.paint(d :: BasePart, colour, Enum.Material:FromName(material), transparency)
		end
	end
end

-- a frozen piece's meat coloured as it was taken, both faces at its one stage
local function cooked(built: any, piece: Piece)
	local stage, fraction = Grill.stage(piece, piece.since, Kit.Food.Grill)
	if built.model:GetAttribute(MESH.ItemAttribute) ~= nil then
		tintMeshed(built.model, built.class, stage, fraction)
		return
	end
	for _, face in FACES do
		FoodModels.recolour(built, face, stage, fraction)
	end
end

-- a slab coloured as the piece's stage
local function slabOf(m: Instance, name: string, cutKind: string, class: string?, cf: CFrame, piece: Piece?)
	local p = FoodModels.slab(m, name, cutKind, class, cf, if piece ~= nil then piece.len else nil)
	if piece then
		local stage, fraction = Grill.stage(piece, piece.since, Kit.Food.Grill)
		local color, material = FoodModels.tone(cutKind, stage, fraction, class)
		p.Color = color
		local mat = Enum.Material:FromName(material)
		if mat ~= nil then
			p.Material = mat
		else
			warn("FoodRecipes: the meat tone names no material " .. material .. "; the slab keeps its own")
		end
	end
	return p
end

function FoodRecipes.follow(model: Model, slab: BasePart)
	model:PivotTo(slab.CFrame * CFrame.new(0, -slab.Size.Y / 2, 0))
end

function FoodRecipes.onSlab(parent: Instance, slab: BasePart): Model?
	local piece = Grill.decode(slab:GetAttributes())
	if piece == nil then
		return nil
	end
	local cutKind = T.CutKind[piece.cls]
	if cutKind == nil then
		return nil
	end
	local opts = { name = slab.Name, seed = piece.id, class = slab:GetAttribute(A.MeatClass), share = piece.len }
	local built = FoodModels.meat(parent, 0, 0, 0, 0, cutKind, opts)
	built.model:SetAttribute(A.MeatClass, built.class)
	if FoodMeshModels.dress(built.model, MESH.SlabRecipe, slab:GetAttributes()) then
		FoodMeshModels.shorten(built.model, piece.len)
	end
	FoodRecipes.follow(built.model, slab)
	return built.model
end

-- a plate's raw pieces (Piece1..Piece<count>) past `left` go (the last laid first, as the grill takes them); a meshed
-- plate shows its stage for attrs
local function trimTo(model: Model, left: number, count: number, attrs: Attrs)
	for i = left + 1, count do
		local p = model:FindFirstChild(FoodModels.PART.Piece .. i)
		if p then
			p:Destroy()
		end
	end
	FoodMeshModels.restage(model, attrs)
end
-- the meat plate's
local function trim(model: Model, left: number, attrs: Attrs)
	trimTo(model, left, T.PlatePieces, attrs)
end

-- a dish's contents at its Level, stepped within it by its share left (DishLeft); false with no Level
local function showLevel(model: Model, attrs: Attrs): boolean
	local level = attrs[A.Level]
	if level == nil then
		return false
	end
	FoodModels.setLevel(model, level, FoodActRules.stepAt(M.Levels, level, attrs[A.DishLeft]))
	FoodMeshModels.restage(model, attrs)
	return true
end

-- a constructor's model dressed with its recipe's meshes where they are ready (else its parts stay)
local function dressed(model: Model, recipe: string, attrs: Attrs): Model
	FoodMeshModels.dress(model, recipe, attrs)
	return model
end

-- ---------------------------------------------------------------- the recipes
local function recipes(TableDetail: any): { [string]: Recipe }
	local R: { [string]: Recipe } = {}

	R[NAME.Plate] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			if attrs[A.FoodItem] ~= nil then
				-- a delivered dish (item 48): the plate with its item's food, at its level
				local plated = FoodModels.plated(parent, x, y, z, yaw, attrs[A.FoodItem], { seed = attrs[A.Seed] })
				local model = dressed(plated.model, NAME.Plate, attrs)
				showLevel(model, attrs)
				local flair = TableDetail.wear(D.PlateSlot, attrs[A.FlairId], attrs)
				if flair then
					-- the flair stands in for the plate (its vessel mesh); the food stays (setLevel or the stages show it)
					for _, p in model:GetChildren() do
						if p:IsA(BASE_PART) and FoodMeshModels.isVessel(p :: BasePart, FoodModels.ATTR.Keep) then
							p:Destroy()
						end
					end
					flair:PivotTo(model:GetPivot())
					flair.Parent = model
				end
				return model
			end
			local model = dressed(FoodModels.plate(parent, x, y, z, yaw).model, NAME.Plate, attrs)
			local flair = TableDetail.wear(D.PlateSlot, attrs[A.FlairId], attrs)
			if flair then
				flair:PivotTo(model:GetPivot())
				flair.Parent = parent
				model:Destroy()
				return flair
			end
			return model
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.Plate, attrs[A.Pivot], S.Plate)
		end,
		update = function(model: Model, attrs: Attrs, name: string): boolean
			if name ~= A.Level and name ~= A.DishLeft then
				return false
			end
			-- a delivered dish shows its level; the setting's bare plate has none
			if attrs[A.FoodItem] ~= nil then
				showLevel(model, attrs)
			end
			return true
		end,
	}

	R[NAME.Banchan] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local foods = Kit.Finish.Banchan
			local food = foods[attrs[A.Food] or 1] or foods[1]
			local built = FoodModels.banchan(parent, x, y, z, yaw, food, { seed = attrs[A.Seed] })
			local model = dressed(built.model, NAME.Banchan, attrs)
			showLevel(model, attrs)
			return model
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.Banchan, attrs[A.Pivot], S.Banchan)
		end,
		update = function(model: Model, attrs: Attrs, name: string): boolean
			if name ~= A.Level and name ~= A.DishLeft then
				return false
			end
			return showLevel(model, attrs)
		end,
	}

	local function fills(model: Model, attrs: Attrs, name: string): boolean
		if name == A.Fill then
			-- restage first: it hands Liquid, RelCF and FullH to the shown stage
			FoodMeshModels.restage(model, attrs)
			FoodModels.setFill(model, attrs[A.Fill] or 1)
			return true
		end
		return false
	end

	R[NAME.SojuGlass] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local built = FoodModels.sojuGlass(parent, x, y, z, yaw, { fill = attrs[A.Fill] or 1 })
			local model = dressed(built.model, NAME.SojuGlass, attrs)
			-- the Cup flair stands in for the glass; the soju stays (setFill moves it)
			local flair = TableDetail.wear(D.CupSlot, attrs[A.FlairId], attrs)
			if flair then
				for _, p in model:GetChildren() do
					if p:IsA(BASE_PART) and p.Name ~= FoodModels.PART.Liquid then
						p:Destroy()
					end
				end
				flair:PivotTo(model:GetPivot())
				flair.Parent = model
			end
			return model
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.SojuGlass, attrs[A.Pivot], S.SojuGlass)
		end,
		update = fills,
	}

	R[NAME.BeerGlass] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			-- somaek is a beer glass of its own paler fill (item 43); every other item's is beer
			local opts = { fill = attrs[A.Fill] or 1, drink = attrs[A.FoodItem] }
			return dressed(FoodModels.beerGlass(parent, x, y, z, yaw, opts).model, NAME.BeerGlass, attrs)
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.BeerGlass, attrs[A.Pivot], S.BeerGlass)
		end,
		update = fills,
	}

	R[NAME.SojuBottle] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local built = FoodModels.sojuBottle(parent, x, y, z, yaw, { seed = attrs[A.Seed] })
			local model = dressed(built.model, NAME.SojuBottle, attrs)
			FoodModels.setFill(model, attrs[A.Fill] or 1)
			return model
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.SojuBottle, attrs[A.Pivot], S.SojuBottle)
		end,
		update = fills,
	}

	-- the drinks' vessels: a glass or pourer at its Fill, holding its FoodItem
	local vessels: { [string]: (Instance, number, number, number, number, any?) -> any } = {
		[VESSEL.BrassKettle] = FoodModels.brassKettle,
		[VESSEL.BrassBowl] = FoodModels.brassBowl,
		[VESSEL.Teapot] = FoodModels.teapot,
		[VESSEL.TeaCup] = FoodModels.teaCup,
		[VESSEL.HighballGlass] = FoodModels.highballGlass,
		[VESSEL.Coupe] = FoodModels.coupe,
		[VESSEL.StemGlass] = FoodModels.stemGlass,
		[VESSEL.TallGlass] = FoodModels.tallGlass,
		[VESSEL.RocksGlass] = FoodModels.rocksGlass,
	}
	for name, build in vessels do
		R[name] = {
			full = function(parent: Instance, attrs: Attrs): Model?
				local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
				local opts = { fill = attrs[A.Fill] or 1, drink = attrs[A.FoodItem] }
				return dressed(build(parent, x, y, z, yaw, opts).model, name, attrs)
			end,
			simple = function(parent: Instance, attrs: Attrs): Model?
				return cylinder(parent, name, attrs[A.Pivot], S[name])
			end,
			update = fills,
		}
	end

	R[NAME.MeatPlate] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local cutKind = T.CutKind[attrs[A.Class]]
			local opts = { seed = attrs[A.Seed], class = attrs[A.MeatClass] }
			local built = FoodModels.meatPlate(parent, x, y, z, yaw, cutKind, T.PlatePieces, opts)
			local model = dressed(built.model, NAME.MeatPlate, attrs)
			trim(model, attrs[A.Pieces] or T.PlatePieces, attrs)
			return model
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			local pivot = attrs[A.Pivot]
			local cutKind = T.CutKind[attrs[A.Class]]
			local L, W = FoodModels.plateSize(cutKind, T.PlatePieces)
			local m = stoneSlab(parent, NAME.MeatPlate, pivot, L, W, S.MeatPlate)
			local top = FoodModels.plateTop() + D.SlabT[cutKind] / 2
			for i = 1, attrs[A.Pieces] or T.PlatePieces do
				local dx, dy = FoodModels.platePieceAt(cutKind, T.PlatePieces, i)
				slabOf(m, NAME.Piece .. i, cutKind, attrs[A.MeatClass], pivot * CFrame.new(dx, top, -dy), nil)
			end
			return m
		end,
		update = function(model: Model, attrs: Attrs, name: string): boolean
			if name == A.Pieces then
				trim(model, attrs[A.Pieces] or 0, attrs)
				return true
			end
			return false
		end,
	}

	local function noLevel(_model: Model, _attrs: Attrs, name: string): boolean
		return name == A.Level -- the pot shows no level
	end
	R[NAME.StewPot] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			return dressed(
				FoodModels.stewPot(parent, x, y, z, yaw, { seed = attrs[A.Seed] }).model,
				NAME.StewPot,
				attrs
			)
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.StewPot, attrs[A.Pivot], S.StewPot)
		end,
		update = noLevel,
	}

	R[NAME.BrownBottle] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local opts = { seed = attrs[A.Seed], fill = attrs[A.Fill] or 1 }
			return dressed(FoodModels.brownBottle(parent, x, y, z, yaw, opts).model, NAME.BrownBottle, attrs)
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.BrownBottle, attrs[A.Pivot], S.BrownBottle)
		end,
		update = fills,
	}

	-- a spill (Kit.Food.Pour.SpillRecipe): the puddle near; nothing far off
	local spill = Kit.Food.Pour.SpillRecipe
	R[spill] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			return dressed(FoodModels.spill(parent, x, y, z, yaw, { seed = attrs[A.Seed] }).model, spill, attrs)
		end,
	}

	-- 6b3-F (brief 31 F1; brief 22 item 43)
	R[NAME.WaterBottle] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local built = FoodModels.waterBottle(parent, x, y, z, yaw, { fill = attrs[A.Fill] or 1 })
			return dressed(built.model, NAME.WaterBottle, attrs)
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.WaterBottle, attrs[A.Pivot], S.WaterBottle)
		end,
		update = fills,
	}

	R[NAME.ScrapDish] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			return dressed(FoodModels.scrapDish(parent, x, y, z, yaw).model, NAME.ScrapDish, attrs)
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.ScrapDish, attrs[A.Pivot], S.ScrapDish)
		end,
		update = function(_model: Model, _attrs: Attrs, name: string): boolean
			return name == A.Level -- what lies in it is its own entries
		end,
	}

	R[NAME.GarlicDish] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local built = FoodModels.garlicDish(parent, x, y, z, yaw, { seed = attrs[A.Seed] })
			local model = dressed(built.model, NAME.GarlicDish, attrs)
			showLevel(model, attrs)
			return model
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			return cylinder(parent, NAME.GarlicDish, attrs[A.Pivot], S.GarlicDish)
		end,
		update = R[NAME.Banchan].update,
	}

	R[NAME.MushroomPlate] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local model = dressed(FoodModels.mushroomPlate(parent, x, y, z, yaw).model, NAME.MushroomPlate, attrs)
			trimTo(model, attrs[A.Pieces] or M.Mushroom.Count, M.Mushroom.Count, attrs)
			return model
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			local L, W = FoodModels.mushroomPlateSize()
			return stoneSlab(parent, NAME.MushroomPlate, attrs[A.Pivot], L, W, S.MushroomPlate)
		end,
		update = function(model: Model, attrs: Attrs, name: string): boolean
			if name == A.Pieces then
				trimTo(model, attrs[A.Pieces] or 0, M.Mushroom.Count, attrs)
				return true
			end
			return false
		end,
	}

	R[NAME.Leaf] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			return dressed(
				FoodModels.lettuceLeaf(parent, x, y, z, yaw, { seed = attrs[A.Seed] }).model,
				NAME.Leaf,
				attrs
			)
		end,
	}

	-- what the hand lays on a plate (brief 37): a morsel, a side and a wrap, each standing at its Pivot
	R[NAME.Morsel] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local opts = { food = attrs[A.Food], item = attrs[A.FoodItem], seed = attrs[A.Seed] }
			return dressed(FoodModels.morsel(parent, x, y, z, yaw, opts).model, NAME.Morsel, attrs)
		end,
	}

	R[NAME.Side] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local opts = { food = attrs[A.Food], item = attrs[A.FoodItem], seed = attrs[A.Seed] }
			return dressed(FoodModels.side(parent, x, y, z, yaw, attrs[A.Class], opts).model, NAME.Side, attrs)
		end,
	}

	R[NAME.Wrap] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local opts = { seed = attrs[A.Seed], wrap = true }
			return dressed(FoodModels.lettuceLeaf(parent, x, y, z, yaw, opts).model, NAME.Wrap, attrs)
		end,
	}

	R[NAME.GiftCard] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local built = FoodModels.giftCard(parent, x, y, z, yaw, attrs[A.GiftName] or "")
			return dressed(built.model, NAME.GiftCard, attrs)
		end,
	}

	R[NAME.KitchenCard] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local built = FoodModels.giftCard(parent, x, y, z, yaw, attrs[A.GiftName] or "", M.GiftCard.KitchenFrom)
			return dressed(built.model, NAME.KitchenCard, attrs)
		end,
	}

	R[NAME.Piece] = {
		full = function(parent: Instance, attrs: Attrs): Model?
			local piece = Grill.decode(attrs)
			local cutKind = piece and T.CutKind[piece.cls]
			if not piece or not cutKind then
				return nil
			end
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local opts = { name = NAME.Piece, seed = attrs[A.Seed], class = attrs[A.MeatClass], share = piece.len }
			local built = FoodModels.meat(parent, x, y, z, yaw, cutKind, opts)
			FoodMeshModels.dress(built.model, NAME.Piece, attrs)
			cooked(built, piece)
			return built.model
		end,
		simple = function(parent: Instance, attrs: Attrs): Model?
			local piece = Grill.decode(attrs)
			local cutKind = piece and T.CutKind[piece.cls]
			if not piece or not cutKind then
				return nil
			end
			local pivot = attrs[A.Pivot]
			local m = holder(parent, NAME.Piece, pivot)
			slabOf(m, NAME.Piece, cutKind, attrs[A.MeatClass], pivot * CFrame.new(0, D.SlabT[cutKind] / 2, 0), piece)
			return m
		end,
	}

	return R
end

function FoodRecipes.register(TableDetail: any)
	for name, def in recipes(TableDetail) do
		TableDetail.define(name, def)
	end
end

return FoodRecipes
