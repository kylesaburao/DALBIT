--!strict
-- The grill tables' spots (part of Setting; phase 6b3-B2, brief 31 contract C1): where a held thing can go at a sat grill
-- table, written through TableItems.spot as Setting lays the table, and gone as it clears. Setting calls these from
-- layoutOf, layCentre, layPlace, drop and clear; nothing else here touches Setting's state.
--   the table: its top's extent on the Spots/<key> folder (Pivot at the grill's centre on the top, Size the square the
--     seats reach across) and one Grill spot over the cooking plane (Tables.plane: its half extents doubled; Capacity the
--     grill record's slots, which Grill v2 counts, C4);
--   the centre: the shared tool rest (Rest, the scissors and tongs) and the lettuce basket (Lettuce);
--   a place: the diner's plate (Plate), their glass's spot (Drink, which the place glass stands on: its Spots.ATTR.Spot),
--     their utensils' rest (Rest) and their dipping dish (Dip), each naming the Seat.
-- A point spot's Size is its piece's footprint (FoodModels.footprint, SettingModels.half); capacities are
-- Kit.Food.Spot.Capacity's. Spot ids: <Kind> for a table's one, <Kind>_<the place's plate entry id> for a place's.
--
--   SettingSpots.table(m, key, centre, reach)   the extent and the Grill spot; m is Setting's modules (Kit, Tables,
--                                               TableItems, FoodModels, SettingModels)
--   SettingSpots.centre(m, key, laid)           laid { ToolRest?, Basket? }: Setting's centre entries
--   SettingSpots.place(m, key, seat, place)     place { Plate, Chopsticks (the Utensils), Cup, Dish }: Setting's entries
--   SettingSpots.drop(m, place)                 the place's spots go (before its entries)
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

-- ReplicatedStorage.DalbitFood.Spots, required when first needed (Setting's offline tests load without a game)
local spotsCache: any = nil
local function spotsOf(m: Mods): any
	if spotsCache == nil then
		local shared = game:GetService("ReplicatedStorage"):WaitForChild(m.Kit.Food.Menu.Folder)
		spotsCache = require(shared:WaitForChild(EatNames.MODULE.Spots)) :: any
	end
	return spotsCache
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
	return Vector3.new(2 * r, 0, 2 * r)
end
local function rect(m: Mods, kind: string): any
	local l, w = m.SettingModels.half(kind)
	return Vector3.new(2 * l, 0, 2 * w)
end

local function write(m: Mods, key: string, id: string, kind: string, pivot: any, size: any, seat: Inst?)
	if pivot == nil then
		warn("SettingSpots: no pivot for the " .. kind .. " spot " .. id .. " at " .. key .. "; it is left out")
		return
	end
	local SA = spotsOf(m).ATTR
	local attrs = {
		[SA.Kind] = kind,
		[SA.Pivot] = pivot,
		[SA.Size] = size,
		[SA.Capacity] = capacity(m, kind),
		[SA.Class] = spotsOf(m).CLASS.Assigned,
	}
	if seat ~= nil then
		attrs[SA.Seat] = seat
	end
	m.TableItems.spot(key, id, attrs)
end

function SettingSpots.table(m: Mods, key: string, centre: any, reach: number)
	local K = spotsOf(m).KIND
	local plane, _, half = m.Tables.plane(key)
	local top = CFrame.new(centre)
	m.TableItems.spotsExtent(key, top, Vector3.new(2 * reach, 0, 2 * reach), spotsOf(m).CLASS.Assigned)
	if plane == nil or half == nil then
		warn("SettingSpots: " .. key .. " has no cooking plane; its Grill spot is left out")
		return
	end
	write(m, key, K.Grill, K.Grill, plane, Vector3.new(2 * half.X, 0, 2 * half.Y))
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
		warn("SettingSpots: a place at " .. key .. " has no plate; it gets no spots")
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

function SettingSpots.drop(m: Mods, place: { [string]: Inst })
	local plate = place.Plate
	local ids = placeIds(m, place)
	if ids == nil or plate == nil or plate.Parent == nil then
		return
	end
	for _, id in ids do
		m.TableItems.unspot(plate.Parent.Name, id)
	end
end

function SettingSpots.clear(m: Mods, key: string)
	m.TableItems.unspot(key, nil)
end

return table.freeze(SettingSpots)
