--!strict
-- The grill tables' spots (part of Setting; phase 6b3-B2, brief 31 contract C1): where a held thing can go at a sat grill
-- table, written through TableItems.spot as Setting lays the table, and gone as it clears. Setting calls these from
-- layoutOf, layCentre, layPlace, relay, drop and clear; nothing else here touches Setting's state.
--   the table: its top's extent on the Spots/<key> folder (Pivot at the grill's centre on the top, Size the square the
--     seats reach across) and one Grill spot over the cooking plane (Tables.plane: its half extents doubled; Capacity the
--     grill record's slots, which Grill v2 counts, C4);
--   the centre: the shared tool rest (Rest, the scissors and tongs) and the lettuce basket (Lettuce);
--   a place: the diner's plate (Plate), their glass's spot (Drink, which the place glass stands on: its Spots.ATTR.Spot),
--     their utensils' rest (Rest) and their dipping dish (Dip), each naming the Seat.
-- An Open table (a tablet place Tables.classOf calls Open) has no setting and no plane, so Setting never lays it: the
-- food server writes its extent alone (SettingSpots.open, from FoodTablets as the place is registered), its Pivot at
-- the centre of its surface's top (Tables.boxOf, turned as the surface; the top the anchor's parent Part's top face,
-- else the anchor's height) and its Size the surface's width and depth (0 by 0 for an anchor with no Part).
-- Every extent's Class is the table's (Tables.classOf); a key Tables has no class for is written Assigned, with a
-- warning.
-- A point spot's Size is its piece's footprint (FoodModels.footprint, SettingModels.half); capacities are
-- Kit.Food.Spot.Capacity's. Spot ids: <Kind> for a table's one, <Kind>_<the place's plate entry id> for a place's.
--
--   SettingSpots.table(m, key, centre, reach)   the extent and the Grill spot; m is Setting's modules (Kit, BuildingFrame,
--                                               Tables, TableItems, FoodModels, SettingModels), and offline Spots (the
--                                               shared module) and Geom (stand-ins for the Roblox constructors). The
--                                               extent is square on the plate's axes (its right plate x through
--                                               Kit.Building's frame)
--   SettingSpots.open(m, key) -> (ok, why?)     an Open table's extent (Tables.boxOf, anchorOf, classOf); false and
--                                               why when Tables has no surface for key
--   SettingSpots.centre(m, key, laid)           laid { ToolRest?, Basket? }: Setting's centre entries
--   SettingSpots.place(m, key, seat, place)     place { Plate, Chopsticks (the Utensils), Cup, Dish }: Setting's entries
--   SettingSpots.drop(m, place)                 the place's spots go (before its entries)
--   SettingSpots.move(m, fromKey, key, seat, place)  SWITCH (Setting's relay, after the entries move): the place's
--                                               spots go from table fromKey and are written at seat on table key from
--                                               the entries' new Pivots, the Cup's Spot with them
--   SettingSpots.clear(m, key)                  every spot of the table goes
-- Values: Kit.Food.Spot.Capacity, Kit.Food.Detail.Attr.Pivot.
-- ModuleScript at ServerScriptService.DalbitFood.SettingSpots. Mirror of
-- studio/services/ServerScriptService/DalbitFood/SettingSpots.luau.

-- Setting's modules and the Instances and CFrames they hand over, typed as any so the offline luau-analyze, which has no
-- Roblox type definitions, reports only real problems
type Mods = any
type Inst = any

local EatNames = require("./EatNames")

local SettingSpots = {}

-- ReplicatedStorage.DalbitFood.Spots, required when first needed (Setting's offline tests load without a game; the
-- offline tests of this module hand it in as m.Spots)
type Spots = typeof(require("../../ReplicatedStorage/DalbitFood/Spots")) -- a type only, never run from here
local spotsCache: Spots? = nil
local function spotsOf(m: Mods): Spots
	if m.Spots ~= nil then
		return m.Spots
	end
	local cached = spotsCache
	if cached ~= nil then
		return cached
	end
	local shared = game:GetService("ReplicatedStorage"):WaitForChild(m.Kit.Food.Menu.Folder)
	local found = require(shared:WaitForChild(EatNames.MODULE.Spots)) :: Spots
	spotsCache = found
	return found
end

-- the recipes of Setting's entries this module sizes (SettingModels.half's and FoodModels.footprint's kinds)
SettingSpots.RECIPE = table.freeze({
	Plate = "Plate",
	Glass = "SojuGlass",
	Utensils = "Utensils",
	Dish = "Dish",
	Tools = "Tools",
	Basket = "Basket",
})
local SEP = "_" -- between a place spot's kind and its plate entry's id
-- the class name an Open table's anchor's parent is tested against
local CLASS_NAME = table.freeze({ BasePart = "BasePart" })

-- the Roblox constructors this module builds Pivots and Sizes with (m.Geom offline)
export type Geom = {
	vec: (x: number, y: number, z: number) -> any, -- Vector3.new
	frame: (at: any, right: any, up: any) -> any, -- CFrame.fromMatrix
}
local function geomOf(m: Mods): Geom
	if m.Geom ~= nil then
		return m.Geom
	end
	return { vec = Vector3.new, frame = CFrame.fromMatrix }
end

-- every warning of this module goes out here
local function say(why: string)
	warn("SettingSpots: " .. why)
end

-- the table's class (Tables.classOf), Assigned with a warning when Tables has none for key
local function classFor(m: Mods, key: string): string
	local class = m.Tables.classOf(key)
	if class == nil then
		say(key .. " has no class in Tables; its spots are written Assigned")
		return spotsOf(m).CLASS.Assigned
	end
	return class
end

local function capacity(m: Mods, kind: string): number
	return m.Kit.Food.Spot.Capacity[kind] or 0
end

local function pivotOf(m: Mods, entry: Inst?): any
	if entry == nil then
		return nil
	end
	return entry:GetAttribute(m.Kit.Food.Detail.Attr.Pivot)
end

-- a round footprint's square, and a rectangle's (SettingModels.half's half length and width)
local function square(m: Mods, r: number): any
	return geomOf(m).vec(2 * r, 0, 2 * r)
end
local function rect(m: Mods, kind: string): any
	local l, w = m.SettingModels.half(kind)
	return geomOf(m).vec(2 * l, 0, 2 * w)
end

local function write(m: Mods, key: string, id: string, kind: string, pivot: any, size: any, seat: Inst?)
	if pivot == nil then
		say("no pivot for the " .. kind .. " spot " .. id .. " at " .. key .. "; it is left out")
		return
	end
	local SA = spotsOf(m).ATTR
	local attrs: { [string]: unknown } = {
		[SA.Kind] = kind,
		[SA.Pivot] = pivot,
		[SA.Size] = size,
		[SA.Capacity] = capacity(m, kind),
		[SA.Class] = classFor(m, key),
	}
	if seat ~= nil then
		attrs[SA.Seat] = seat
	end
	m.TableItems.spot(key, id, attrs)
end

function SettingSpots.table(m: Mods, key: string, centre: any, reach: number)
	local K = spotsOf(m).KIND
	local plane, _, half = m.Tables.plane(key)
	local G = geomOf(m)
	local rx, ry, rz = m.BuildingFrame.plateVectorToWorld(m.Kit.Building, 1, 0, 0)
	local top = G.frame(centre, G.vec(rx, ry, rz), G.vec(0, 1, 0))
	m.TableItems.spotsExtent(key, top, square(m, reach), classFor(m, key))
	if plane == nil or half == nil then
		say(key .. " has no cooking plane; its Grill spot is left out")
		return
	end
	write(m, key, K.Grill, K.Grill, plane, G.vec(2 * half.X, 0, 2 * half.Y))
	local rec = m.Tables.grillOf(key)
	if rec ~= nil then
		m.TableItems.spot(key, K.Grill, { [spotsOf(m).ATTR.Capacity] = rec.cap })
	end
end

function SettingSpots.centre(m: Mods, key: string, laid: { [string]: Inst })
	local K, R = spotsOf(m).KIND, SettingSpots.RECIPE
	if laid.ToolRest ~= nil then
		write(m, key, K.Rest, K.Rest, pivotOf(m, laid.ToolRest), rect(m, R.Tools))
	end
	if laid.Basket ~= nil then
		write(m, key, K.Lettuce, K.Lettuce, pivotOf(m, laid.Basket), rect(m, R.Basket))
	end
end

local function placeIds(m: Mods, place: { [string]: Inst }): { [string]: string }?
	local plate = place.Plate
	if plate == nil then
		return nil
	end
	local K = spotsOf(m).KIND
	local out = {}
	for _, kind in { K.Plate, K.Drink, K.Rest, K.Dip } do
		out[kind] = kind .. SEP .. plate.Name
	end
	return out
end

function SettingSpots.place(m: Mods, key: string, seat: Inst, place: { [string]: Inst })
	local K, R, F = spotsOf(m).KIND, SettingSpots.RECIPE, m.FoodModels
	local ids = placeIds(m, place)
	if ids == nil then
		say("a place at " .. key .. " has no plate; it gets no spots")
		return
	end
	write(m, key, ids[K.Plate], K.Plate, pivotOf(m, place.Plate), square(m, F.footprint(R.Plate)), seat)
	write(m, key, ids[K.Drink], K.Drink, pivotOf(m, place.Cup), square(m, F.footprint(R.Glass)), seat)
	write(m, key, ids[K.Rest], K.Rest, pivotOf(m, place.Chopsticks), rect(m, R.Utensils), seat)
	write(m, key, ids[K.Dip], K.Dip, pivotOf(m, place.Dish), rect(m, R.Dish), seat)
	if place.Cup ~= nil then
		m.TableItems.set(place.Cup, { [spotsOf(m).ATTR.Spot] = ids[K.Drink] })
	end
end

-- the place's spots at table key go
local function unspotAt(m: Mods, key: string, ids: { [string]: string })
	for _, id in ids do
		m.TableItems.unspot(key, id)
	end
end

function SettingSpots.drop(m: Mods, place: { [string]: Inst })
	local plate = place.Plate
	local ids = placeIds(m, place)
	if ids == nil or plate == nil or plate.Parent == nil then
		return
	end
	unspotAt(m, plate.Parent.Name, ids)
end

function SettingSpots.move(m: Mods, fromKey: string, key: string, seat: Inst, place: { [string]: Inst })
	local plate = place.Plate
	local ids = placeIds(m, place)
	if ids == nil or plate == nil or plate.Parent == nil then
		say("a place moving from " .. fromKey .. " to " .. key .. " has no plate; its spots stay")
		return
	end
	unspotAt(m, fromKey, ids)
	SettingSpots.place(m, key, seat, place)
end

-- the height of an Open table's top: its anchor's parent Part's top face, else the anchor's own height
local function topOf(anchor: Inst): number
	local parent = anchor.Parent
	if parent ~= nil and parent:IsA(CLASS_NAME.BasePart) then
		return parent.Position.Y + parent.Size.Y / 2
	end
	return anchor.WorldPosition.Y
end

function SettingSpots.open(m: Mods, key: string): (boolean, string?)
	local box, anchor = m.Tables.boxOf(key), m.Tables.anchorOf(key)
	if box == nil or anchor == nil then
		return false, key .. " has no surface or anchor in Tables; it gets no extent"
	end
	local G = geomOf(m)
	local pivot = G.frame(G.vec(box.cx, topOf(anchor), box.cz), G.vec(box.ax, 0, box.az), G.vec(0, 1, 0))
	m.TableItems.spotsExtent(key, pivot, G.vec(2 * box.hx, 0, 2 * box.hz), classFor(m, key))
	return true, nil
end

function SettingSpots.clear(m: Mods, key: string)
	m.TableItems.unspot(key, nil)
end

return table.freeze(SettingSpots)
