--!strict
-- The food loop's models (decision 23; brief 22 A2): detailed food and tableware built from Parts and built-in
-- materials, each a constructor that builds into a Model it adds to `parent`, standing on z at plan (x, y) turned by
-- plan yaw (degrees, as Kit.boxAt takes it), and returns a table: .model, .z (the top), and the parts a client
-- animates or recolours. Every part is decor (no collision, touch or shadow) and anchored. Sizes and finishes are
-- Kit.Food.Models.
--
-- The facade: callers require FoodModels only. The models live in composed modules beside it (brief 31 6b3-F's split),
-- each re-exported here under the same name:
--   FoodModelKit  the shared state (Kit.Food.Models, the Palette, the cached ramp), part and attribute names, builders
--   FoodMeat      tones, publishTones, tone, fatTone, recolour, meat, slab
--   FoodDishes    plate, plateSize, platePieceAt, plateTop, meatPlate, banchan, setLevel, wellTop
--   FoodDrinks    setFill, sojuGlass, beerGlass, sojuBottle, brownBottle, spill, waterBottle, and the vessels (brief 72
--                 item 18): highballGlass, tallGlass, rocksGlass, coupe, stemGlass, brassBowl, teaCup, brassKettle, teapot
--   FoodPot       stewPot
--   FoodDevices   tray, tablet, note, setNote, giftCard, tabletStand
--   FoodSides     6b3-F's dishes: garlicDish, scrapDish, mushroom, mushroomPlate, lettuceLeaf, plated, morsel, side (on
--                 FoodDishes' bowl, pile and piece)
--
--   FoodModels.meat(parent, x, y, z, yaw, cutKind, opts)    cutKind "thin" or "thick"; .top / .bottom = { tone, fat, sear, glaze }
--                                                           opts: class, seed, name, sear (default true), glaze (a marinade's gloss),
--                                                           share (a cut bite's share of the cut's length)
--   FoodModels.tones()                                      the ramp as FoodTone's data (cached)
--   FoodModels.publishTones(parent)                         a Configuration "Tones" under parent holding the ramp as attributes
--   FoodModels.tone(cutKind, stage, fraction, class)        the side's Color3, material name (FoodTone.tone)
--   FoodModels.fatTone(cutKind, stage, fraction, class)     the same side's fat (FoodTone.fatTone)
--   FoodModels.recolour(meat, side, stage, fraction)        recolours one side's parts by role (FoodTone.part)
--   FoodModels.slab(parent, name, cutKind, class, cf, share?)   a grill piece as one Part (its far look, the server's);
--                                                           slabLength(cutKind, share?) its length
--   FoodModels.meatPlate(parent, x, y, z, yaw, cutKind, n, opts)   a grey stone plate with n raw pieces;
--                                                           plateSize(cutKind, n), platePieceAt(cutKind, n, i), plateTop()
--   FoodModels.stewPot(parent, x, y, z, yaw, opts)          .bubbles (tagged, for the client), .steam
--   FoodModels.sojuBottle(parent, x, y, z, yaw, opts)       sweating: .beads
--   FoodModels.sojuGlass / beerGlass(parent, x, y, z, yaw, opts)   FoodModels.setFill(model, fraction)
--   FoodModels.plate / banchan(parent, x, y, z, yaw, food, opts)   FoodModels.setLevel(model, stage, step?)
--   FoodModels.tray(parent, x, y, z, yaw)                   the walnut tray with its brass edge and corners
--   FoodModels.tablet(parent, x, y, z, yaw)                 the table tablet; .screen for a SurfaceGui
--   FoodModels.note(screen)                                 the tablet's note on its screen; FoodModels.setNote(note, lines)
--   FoodModels.giftCard(parent, x, y, z, yaw, name)         a folded paper tent card reading FROM over <NAME> on both faces
--   FoodModels.waterBottle(parent, x, y, z, yaw, opts)      the steel water bottle (setFill); beerGlass opts.drink (DRINK)
--   FoodModels.garlicDish / scrapDish(parent, x, y, z, yaw) a banchan dish of sliced garlic (setLevel); the stainless scrap dish
--   FoodModels.mushroomPlate(parent, x, y, z, yaw)          6 king oyster slices (Piece1..) on stone; mushroom(...) one slice
--   FoodModels.lettuceLeaf(parent, x, y, z, yaw, opts)      a leaf, or opts.wrap the folded wrap
--   FoodModels.plated(parent, x, y, z, yaw, item, opts)     a plate with a menu item's food on it (Kit.Food.Models.Plated)
--   FoodModels.morsel(parent, x, y, z, yaw, opts)           one morsel off a dish on its own (opts.food, item, seed)
--   FoodModels.side(parent, x, y, z, yaw, class, opts)      one grill side on its own, by its grill class
--   FoodModels.wellTop()                                    the plate's well over its foot: where food set on it stands
--   FoodModels.scrapFloor()                                 the scrap dish's floor over its foot: where a scrap stands
--   FoodModels.tabletStand(parent, x, y, z, yaw)            the tablet's brass stand; .z where the tablet stands
--   FoodModels.brownBottle(parent, x, y, z, yaw, opts)      the brown bottle a beer order brings (setFill): .beads
--   FoodModels.spill(parent, x, y, z, yaw, opts)            a spill's thin wet puddle (Kit.Food.Pour.SpillRecipe)
--   FoodModels.NAME                                         the new models' names (FoodSides')
--   FoodModels.highballGlass / tallGlass / rocksGlass / coupe / stemGlass / brassBowl / teaCup / brassKettle / teapot(parent,
--                                                           x, y, z, yaw, opts)   the drinks' vessels (setFill); opts.fill, opts.drink
--   FoodModels.VESSEL                                       their recipe and model names (Kit.Food.Table.Vessel)
--   FoodModels.footprint(kind, cutKind?, n?)                the radius a model of a kind takes on the table top
--   FoodModels.resolve(finish)                              a Kit.Food.Models finish (a Palette entry or a composition)
--                                                           as a Palette entry
--   FoodModels.PART, FoodModels.ATTR                        the part names and attributes the models write (FoodModelKit's)
--   FoodModels.builderOf(fn)                                the composed module's function a facade function re-exports
--                                                           (a framed constructor's own; the facade test's check)
--
-- Every meat part that belongs to a side carries the attributes the client reads (Kit.Food.Models.SideAttribute and
-- RoleAttribute): FoodSide 1 (the Grill side that is down when the piece is placed) or 2, and FoodRole "tone", "fat",
-- "sear" or "glaze".
--
-- A constructor's (x, y, z, yaw) is a plate pose on the Building: the composed modules build in construction space
-- (Kit.world's) and the facade sets the finished model on the building frame (BuildingFrame.setModel in Kit.Building;
-- nothing moves at the identity), so a model built from TableItems.planOf(pivot) stands on that pivot. slab takes a
-- world CFrame as it is.
-- The server (the tray, the tablet, a held item's copy) and each client (TableDetail's recipes) build with it alike, so
-- it reads Kit, Props and BuildingFrame from ReplicatedStorage.DalbitShared, the client's copies of studio/build's.
-- The prototype in TestPlace2 has no Kit.Food and none of the new Palette entries: FoodModels.use(values, palette)
-- swaps in a copy of Kit.Food.Models and a palette that has them.
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodModels. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodModels.luau in the project folder.
local BuildingFrame = require("../DalbitShared/BuildingFrame")
local K = require("./FoodModelKit")
local FoodMeat = require("./FoodMeat")
local FoodDishes = require("./FoodDishes")
local FoodDrinks = require("./FoodDrinks")
local FoodPot = require("./FoodPot")
local FoodDevices = require("./FoodDevices")
local FoodSides = require("./FoodSides")

local FoodModels = {}

FoodModels.PART = K.PART
FoodModels.ATTR = K.ATTR

-- Swap the values and the palette (the prototype, where the place's Kit predates Kit.Food).
function FoodModels.use(values: any, palette: any)
	K.use(values, palette)
end

-- A finish resolved (a Palette entry as it is; a composition blended once).
function FoodModels.resolve(finish: any): any
	return K.with(finish)
end

-- a constructor whose model is built in construction space (Kit.world's) set on the building frame once it is built
-- (BuildingFrame.setModel in Kit.Building): the composed modules nest their own constructors, so only the facade moves
local builders: { [any]: any } = {} -- each framed constructor's composed module's own, by the framed one
local function framed<A...>(build: (A...) -> any): (A...) -> any
	local function onFrame(...: A...): any
		local built = build(...)
		BuildingFrame.setModel(K.Kit.Building, K.Kit.Y0, built.model)
		return built
	end
	builders[onFrame] = build
	return onFrame
end

-- The composed module's function a facade function re-exports: a framed constructor's own, any other as it is.
function FoodModels.builderOf(fn: any): any
	local own = builders[fn]
	return if own ~= nil then own else fn
end

-- the composed modules' constructors, re-exported under their own names (each that builds at a plate pose framed)
FoodModels.tones, FoodModels.publishTones = FoodMeat.tones, FoodMeat.publishTones
FoodModels.tone, FoodModels.fatTone, FoodModels.recolour = FoodMeat.tone, FoodMeat.fatTone, FoodMeat.recolour
FoodModels.meat, FoodModels.slab = framed(FoodMeat.meat), FoodMeat.slab
FoodModels.slabLength = FoodMeat.slabLength
FoodModels.plate, FoodModels.meatPlate = framed(FoodDishes.plate), framed(FoodDishes.meatPlate)
FoodModels.banchan = framed(FoodDishes.banchan)
FoodModels.plateSize, FoodModels.platePieceAt = FoodDishes.plateSize, FoodDishes.platePieceAt
FoodModels.plateTop, FoodModels.setLevel = FoodDishes.plateTop, FoodDishes.setLevel
FoodModels.setFill, FoodModels.sojuGlass = FoodDrinks.setFill, framed(FoodDrinks.sojuGlass)
FoodModels.beerGlass, FoodModels.sojuBottle = framed(FoodDrinks.beerGlass), framed(FoodDrinks.sojuBottle)
FoodModels.stewPot = framed(FoodPot.stewPot)
FoodModels.tray, FoodModels.tablet = framed(FoodDevices.tray), framed(FoodDevices.tablet)
FoodModels.giftCard = framed(FoodDevices.giftCard)
FoodModels.note, FoodModels.setNote = FoodDevices.note, FoodDevices.setNote
-- 6b3-F's (brief 31 F1; brief 22 items 43, 44 and 48)
FoodModels.waterBottle, FoodModels.DRINK = framed(FoodDrinks.waterBottle), FoodDrinks.DRINK
FoodModels.garlicDish, FoodModels.scrapDish = framed(FoodSides.garlicDish), framed(FoodSides.scrapDish)
FoodModels.lettuceLeaf, FoodModels.plated = framed(FoodSides.lettuceLeaf), framed(FoodSides.plated)
FoodModels.NAME = FoodSides.NAME
FoodModels.mushroom, FoodModels.mushroomPlate = framed(FoodSides.mushroom), framed(FoodSides.mushroomPlate)
FoodModels.mushroomPlateSize, FoodModels.mushroomAt = FoodSides.mushroomPlateSize, FoodSides.mushroomAt
FoodModels.tabletStand = framed(FoodDevices.tabletStand)
FoodModels.brownBottle, FoodModels.spill = framed(FoodDrinks.brownBottle), framed(FoodDrinks.spill)
-- the drinks' vessels (brief 72 item 18)
FoodModels.VESSEL = FoodDrinks.VESSEL
FoodModels.highballGlass, FoodModels.tallGlass = framed(FoodDrinks.highballGlass), framed(FoodDrinks.tallGlass)
FoodModels.rocksGlass, FoodModels.coupe = framed(FoodDrinks.rocksGlass), framed(FoodDrinks.coupe)
FoodModels.stemGlass, FoodModels.brassBowl = framed(FoodDrinks.stemGlass), framed(FoodDrinks.brassBowl)
FoodModels.teaCup, FoodModels.brassKettle = framed(FoodDrinks.teaCup), framed(FoodDrinks.brassKettle)
FoodModels.teapot, FoodModels.vesselFootprint = framed(FoodDrinks.teapot), FoodDrinks.vesselFootprint
-- a laid morsel, side and the plate's well (brief 37)
FoodModels.morsel, FoodModels.side = framed(FoodSides.morsel), framed(FoodSides.side)
FoodModels.wellTop, FoodModels.scrapFloor = FoodDishes.wellTop, FoodSides.scrapFloor

-- ----------------------------------------------------------------------------------------- footprints
-- the widest pile piece's half span (a laid morsel's, any food): a piece's length, a lump's spread or a cube's edge, at
-- its largest size
local function pieceReach(): number
	local reach = 0
	for _, pc in K.state.V.Pieces do
		local span = math.max(pc.L or 0, 2 * (pc.R or 0) * (pc.Spread or 1), pc.S or 0)
		local scale = if pc.Size ~= nil then pc.Size[2] else 1
		reach = math.max(reach, span * scale / 2)
	end
	return reach
end

-- The radius a model of a kind takes on the table top, from the values its constructor builds with (Setting.spot
-- keeps the delivered items this far apart). A MeatPlate's depends on its cut and its pieces (meatPlate's cutKind, n).
function FoodModels.footprint(kind: string, cutKind: string?, n: number?): number
	local V = K.state.V
	local vessel = FoodDrinks.vesselFootprint(kind)
	if vessel ~= nil then
		return vessel
	end
	if kind == "MeatPlate" then
		local L, W = FoodDishes.plateSize(cutKind :: string, n :: number)
		return math.sqrt(L * L + W * W) / 2
	elseif kind == "StewPot" then
		local v = V.Pot
		return v.R * v.WallR + v.EarW - v.WallT / 2 -- out to the ears' ends
	elseif kind == "Plate" then
		return V.Plate.R + V.Plate.BeadT
	elseif kind == "Banchan" then
		local v = V.Banchan
		return v.R + v.Lip.T - v.WallT
	elseif kind == "SojuBottle" then
		return V.Soju.R
	elseif kind == "SojuGlass" then
		local v = V.Shot
		return math.max(v.R * (1 + v.FootR), v.R + v.LipR)
	elseif kind == "BeerGlass" then
		return V.BeerGlass.R + V.BeerGlass.LipR
	elseif kind == "BrownBottle" then
		return V.BrownBottle.R + V.BrownBottle.LabelProud
	elseif kind == K.Kit.Food.Pour.SpillRecipe then
		return V.Spill.R * V.Spill.DropOut[2] + V.Spill.DropR[2]
	elseif kind == "WaterBottle" then
		return V.WaterBottle.R + V.WaterBottle.BandProud
	elseif kind == FoodSides.NAME.ScrapDish then
		local v = V.ScrapDish
		return v.R + v.Lip.T - v.WallT
	elseif kind == FoodSides.NAME.GarlicDish then
		return FoodModels.footprint("Banchan")
	elseif kind == FoodSides.NAME.MushroomPlate then
		local L, W = FoodSides.mushroomPlateSize()
		return math.sqrt(L * L + W * W) / 2
	elseif kind == FoodSides.NAME.Leaf then
		local v = V.Leaf
		return math.sqrt((v.L + v.StemL) ^ 2 + v.W ^ 2) / 2
	elseif kind == FoodSides.NAME.Morsel then
		return pieceReach()
	elseif kind == FoodSides.NAME.Side then
		local v = V.Mushroom
		return math.max(pieceReach(), math.sqrt(v.L ^ 2 + v.W ^ 2) / 2)
	elseif kind == FoodSides.NAME.Wrap then
		local w = V.Leaf.Wrap
		return math.sqrt(w.L ^ 2 + (2 * w.R) ^ 2) / 2
	elseif kind == "GiftCard" then
		local v = V.GiftCard
		return math.sqrt((v.Base / 2 + v.T) ^ 2 + (v.W / 2) ^ 2)
	end
	error("FoodModels.footprint: no footprint for " .. tostring(kind))
end

return FoodModels
