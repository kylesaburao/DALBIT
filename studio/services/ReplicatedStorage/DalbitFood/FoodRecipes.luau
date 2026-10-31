-- The food's recipes for TableDetail (brief 22 items 22 and 25; docs/detail-notes/6b/interfaces.md, "Item 22:
-- TableDetail"): how each client builds a food entry (TableItems) in full near and simple far, and how the server builds
-- a held item's copy (the same full). Sizes and finishes are Kit.Food.Models' (full) and Kit.Food.Detail.Simple's (far).
--
--   Plate       full: FoodModels.plate, or its FlairId's Plate flair in its place. simple: one disc
--   Banchan     full: FoodModels.banchan of Kit.Finish.Banchan[Food], Seed, at its Level. simple: one disc
--   SojuGlass   full: FoodModels.sojuGlass at its Fill; with a FlairId the Cup flair stands in for the glass round the
--               soju. simple: one cylinder
--   BeerGlass   full: FoodModels.beerGlass at its Fill. simple: one cylinder
--   SojuBottle  full: FoodModels.sojuBottle, Seed, at its Fill. simple: one cylinder
--   MeatPlate   full: FoodModels.meatPlate of Kit.Food.Table.PlatePieces pieces of its Class's cut (MeatClass the
--               meat's tones, Seed), showing its Pieces left. simple: one slab and one slab per piece left
--   StewPot     full: FoodModels.stewPot, Seed. simple: one cylinder
--   GiftCard    full: FoodModels.giftCard reading FROM <GiftName>. simple: nothing
--   Piece       a grill piece taken onto a plate (Grill.encode's attributes, Frozen): full: FoodModels.meat cooked as
--               it was taken, its Down side down. simple: one slab in its up side's tone
-- Updates on a full model: Level (Banchan; the others show none), Fill (the glasses and the bottle), Pieces (MeatPlate);
-- any other change rebuilds it.
--   FoodRecipes.register(TableDetail)      defines them
--   FoodRecipes.onSlab(parent, slab) -> Model?   a grill piece's near meat (FoodModels.meat) on its slab, carrying the
--                                          slab's MeatClass; FoodRecipes.follow(model, slab) moves it with the slab
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodRecipes. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodRecipes.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local FoodModels = require(here:WaitForChild("FoodModels"))
local TableItems = require(here:WaitForChild("TableItems"))
local Grill = require(here:WaitForChild("Grill"))

local FoodRecipes = {}

local D, M, T = Kit.Food.Detail, Kit.Food.Models, Kit.Food.Table
local A, S = D.Attr, D.Simple
local PROP = { decor = true, CastShadow = false }

-- ---------------------------------------------------------------- the simple parts
local function holder(parent: Instance, name: string, pivot: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = pivot
	m.Parent = parent
	return m
end

-- a vertical cylinder of radius r and height h standing on the pivot, in a Model of its own
local function cylinder(parent: Instance, name: string, pivot: CFrame, s): Model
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

-- ---------------------------------------------------------------- pieces
-- the side table of FoodModels.meat holding a Grill side's parts
local function sideName(side: number): string
	return if side == M.SideDown then "bottom" else "top"
end

-- a frozen piece's meat coloured as it was taken, its Down side down (turned about its middle)
local function cooked(built, piece)
	for side = 1, 2 do
		local stage, fraction = Grill.stage(piece, side, piece.downAt, Kit.Food.Grill)
		FoodModels.recolour(built, sideName(side), stage, fraction)
	end
	if piece.down ~= M.SideDown then
		local model = built.model
		local pivot = model:GetPivot()
		local centre = model:GetBoundingBox().Position
		model:PivotTo(CFrame.new(centre) * CFrame.fromAxisAngle(pivot.RightVector, math.pi) * CFrame.new(-centre) * pivot)
	end
end

-- a slab coloured as the piece's up side
local function slabOf(m: Instance, name: string, cutKind: string, class: string?, cf: CFrame, piece)
	local p = FoodModels.slab(m, name, cutKind, class, cf)
	if piece then
		local stage, fraction = Grill.stage(piece, 3 - piece.down, piece.downAt, Kit.Food.Grill)
		local color, material = FoodModels.tone(cutKind, stage, fraction, class)
		p.Color, p.Material = color, Enum.Material[material]
	end
	return p
end

function FoodRecipes.follow(model: Model, slab: BasePart)
	model:PivotTo(slab.CFrame * CFrame.new(0, -slab.Size.Y / 2, 0))
end

function FoodRecipes.onSlab(parent: Instance, slab: BasePart): Model?
	local piece = Grill.decode(slab:GetAttributes())
	local cutKind = piece and T.CutKind[piece.cls]
	if not cutKind then
		return nil
	end
	local built = FoodModels.meat(parent, 0, 0, 0, 0, cutKind,
		{ name = slab.Name, seed = (piece :: any).id, class = slab:GetAttribute(A.MeatClass) })
	built.model:SetAttribute(A.MeatClass, built.class)
	FoodRecipes.follow(built.model, slab)
	return built.model
end

-- the meat plate's raw pieces past `left` go (the last laid first, as the grill takes them)
local function trim(model: Model, left: number)
	for i = left + 1, T.PlatePieces do
		local p = model:FindFirstChild("Piece" .. i)
		if p then
			p:Destroy()
		end
	end
end

-- ---------------------------------------------------------------- the recipes
local function recipes(TableDetail)
	local R = {}

	R.Plate = {
		full = function(parent, attrs)
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local model = FoodModels.plate(parent, x, y, z, yaw).model
			local flair = TableDetail.wear(D.PlateSlot, attrs[A.FlairId], attrs)
			if flair then
				flair:PivotTo(model:GetPivot())
				flair.Parent = parent
				model:Destroy()
				return flair
			end
			return model
		end,
		simple = function(parent, attrs)
			return cylinder(parent, "Plate", attrs[A.Pivot], S.Plate)
		end,
		update = function(_model, _attrs, name)
			return name == A.Level -- a plate shows no level
		end,
	}

	R.Banchan = {
		full = function(parent, attrs)
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local foods = Kit.Finish.Banchan
			local food = foods[attrs[A.Food] or 1] or foods[1]
			local model = FoodModels.banchan(parent, x, y, z, yaw, food, { seed = attrs[A.Seed] }).model
			if attrs[A.Level] then
				FoodModels.setLevel(model, attrs[A.Level])
			end
			return model
		end,
		simple = function(parent, attrs)
			return cylinder(parent, "Banchan", attrs[A.Pivot], S.Banchan)
		end,
		update = function(model, attrs, name)
			if name == A.Level and attrs[A.Level] then
				FoodModels.setLevel(model, attrs[A.Level])
				return true
			end
			return false
		end,
	}

	local function fills(model, attrs, name)
		if name == A.Fill then
			FoodModels.setFill(model, attrs[A.Fill] or 1)
			return true
		end
		return false
	end

	R.SojuGlass = {
		full = function(parent, attrs)
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local model = FoodModels.sojuGlass(parent, x, y, z, yaw, { fill = attrs[A.Fill] or 1 }).model
			-- the Cup flair stands in for the glass; the soju stays (setFill moves it)
			local flair = TableDetail.wear(D.CupSlot, attrs[A.FlairId], attrs)
			if flair then
				for _, p in model:GetChildren() do
					if p:IsA("BasePart") and p.Name ~= "Liquid" then
						p:Destroy()
					end
				end
				flair:PivotTo(model:GetPivot())
				flair.Parent = model
			end
			return model
		end,
		simple = function(parent, attrs)
			return cylinder(parent, "SojuGlass", attrs[A.Pivot], S.SojuGlass)
		end,
		update = fills,
	}

	R.BeerGlass = {
		full = function(parent, attrs)
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			return FoodModels.beerGlass(parent, x, y, z, yaw, { fill = attrs[A.Fill] or 1 }).model
		end,
		simple = function(parent, attrs)
			return cylinder(parent, "BeerGlass", attrs[A.Pivot], S.BeerGlass)
		end,
		update = fills,
	}

	R.SojuBottle = {
		full = function(parent, attrs)
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local model = FoodModels.sojuBottle(parent, x, y, z, yaw, { seed = attrs[A.Seed] }).model
			FoodModels.setFill(model, attrs[A.Fill] or 1)
			return model
		end,
		simple = function(parent, attrs)
			return cylinder(parent, "SojuBottle", attrs[A.Pivot], S.SojuBottle)
		end,
		update = fills,
	}

	R.MeatPlate = {
		full = function(parent, attrs)
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local cutKind = T.CutKind[attrs[A.Class]]
			local model = FoodModels.meatPlate(parent, x, y, z, yaw, cutKind, T.PlatePieces,
				{ seed = attrs[A.Seed], class = attrs[A.MeatClass] }).model
			trim(model, attrs[A.Pieces] or T.PlatePieces)
			return model
		end,
		simple = function(parent, attrs)
			local pivot = attrs[A.Pivot]
			local cutKind = T.CutKind[attrs[A.Class]]
			local m = holder(parent, "MeatPlate", pivot)
			local L, W = FoodModels.plateSize(cutKind, T.PlatePieces)
			local p = Instance.new("Part")
			p.Name = "MeatPlate"
			p.Size = Vector3.new(L, S.MeatPlate.T, W)
			p.CFrame = pivot * CFrame.new(0, S.MeatPlate.T / 2, 0)
			Kit.finish(p, FoodModels.resolve(S.MeatPlate.Finish), PROP)
			p.Parent = m
			local top = FoodModels.plateTop() + D.SlabT[cutKind] / 2
			for i = 1, attrs[A.Pieces] or T.PlatePieces do
				local dx, dy = FoodModels.platePieceAt(cutKind, T.PlatePieces, i)
				slabOf(m, "Piece" .. i, cutKind, attrs[A.MeatClass], pivot * CFrame.new(dx, top, -dy), nil)
			end
			return m
		end,
		update = function(model, attrs, name)
			if name == A.Pieces then
				trim(model, attrs[A.Pieces] or 0)
				return true
			end
			return false
		end,
	}

	local function noLevel(_model, _attrs, name)
		return name == A.Level -- the pot shows no level
	end
	R.StewPot = {
		full = function(parent, attrs)
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			return FoodModels.stewPot(parent, x, y, z, yaw, { seed = attrs[A.Seed] }).model
		end,
		simple = function(parent, attrs)
			return cylinder(parent, "StewPot", attrs[A.Pivot], S.StewPot)
		end,
		update = noLevel,
	}

	R.GiftCard = {
		full = function(parent, attrs)
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			return FoodModels.giftCard(parent, x, y, z, yaw, attrs[A.GiftName] or "").model
		end,
	}

	R.Piece = {
		full = function(parent, attrs)
			local piece = Grill.decode(attrs)
			local cutKind = piece and T.CutKind[piece.cls]
			if not piece or not cutKind then
				return nil
			end
			local x, y, z, yaw = TableItems.planOf(attrs[A.Pivot])
			local built = FoodModels.meat(parent, x, y, z, yaw, cutKind,
				{ name = "Piece", seed = attrs[A.Seed], class = attrs[A.MeatClass] })
			cooked(built, piece)
			return built.model
		end,
		simple = function(parent, attrs)
			local piece = Grill.decode(attrs)
			local cutKind = piece and T.CutKind[piece.cls]
			if not piece or not cutKind then
				return nil
			end
			local pivot = attrs[A.Pivot]
			local m = holder(parent, "Piece", pivot)
			slabOf(m, "Piece", cutKind, attrs[A.MeatClass], pivot * CFrame.new(0, D.SlabT[cutKind] / 2, 0), piece)
			return m
		end,
	}

	return R
end

function FoodRecipes.register(TableDetail)
	for name, def in recipes(TableDetail) do
		TableDetail.define(name, def)
	end
end

return FoodRecipes
