--!strict
-- Spots: where a held thing can go (phase 6b3, brief 31 contract C1; docs/detail-notes/6b/interfaces.md "6b3"). Pure Luau
-- with no Roblox API: values are passed in, so the hand client (what glows, the ghost), Eat's server side (whether a
-- place stands) and the offline tests share one set of rules. Every spot is a Configuration under
-- Workspace.DalbitFood/Spots/<key>/<spotId> carrying Spots.ATTR (TableItems writes them); this module reads plain
-- records of them. Capacities are Kit.Food.Spot.Capacity's, passed in.
--
--   Spots.KIND                 the spot kinds
--   Spots.ATTR                 the spot Configuration's attribute names, and Spot, the attribute an entry standing on a
--                              spot carries (its spotId)
--   Spots.CLASS                a table's class (C8): Assigned or Open, the Class attribute's values on a spot and on
--                              the Spots/<key> folder (Tables.CLASS re-exports it)
--   Spots.ACCEPTS[kind]        the set of Hand.ITEM kinds a spot of that kind takes (Dip and Rest take none by placing)
--   Spots.AREA[kind]           true for spots whose landing point is the hand's, clamped into Size (Grill, Stand, Ledge)
--   Spots.accepts(kind, itemKind) -> boolean
--   Spots.count(entries, spotId) -> number           the entries standing on that spot (entries { { spot: string? } })
--   Spots.room(spot, entries) -> number              Capacity minus the count, never below 0
--   Spots.landing(spot, at?) -> Point                a point spot's centre; an area spot's `at` clamped into its Size
--                                                    (plan-frame points { x, z } in studs: the spot's Pivot and Size
--                                                    flattened onto the table top, which the caller converts)
--   Spots.nearest(spots, at, itemKind, entries) -> spot?   the accepting spot with room whose landing is nearest `at`
--                                                    (the ghost's), ties to the lower id
--   Spots.raise(kind, heights) -> number?            how far over its spot's Pivot (the dish's foot) a point landing
--                                                    stands: a Plate's on the plate's well, a Scrap's on the scrap
--                                                    dish's floor; nil for every other kind. heights { well, scrap }:
--                                                    FoodModels.wellTop() and scrapFloor(). The server's lay and the
--                                                    hand's ghost both stand by it
-- ModuleScript at ReplicatedStorage.DalbitFood.Spots. Mirror of studio/services/ReplicatedStorage/DalbitFood/Spots.luau.

local Hand = require("./Hand")

local Spots = {}

export type Kind =
	"Plate"
	| "Grill"
	| "Drink"
	| "Bowl"
	| "Bottle"
	| "Dip"
	| "Lettuce"
	| "Scrap"
	| "Rest"
	| "Stand"
	| "Ledge"

-- A point on (or an extent across) the table top, in the plan frame, studs.
export type Point = { x: number, z: number }

-- A spot as a plain record: centre and size flattened onto the table top.
export type Spot = {
	id: string,
	kind: Kind,
	centre: Point,
	size: Point,
	capacity: number,
}

export type Standing = { spot: string? }

-- A Hand.ITEM value (Hand.ItemKind; kept as a string here so the type resolves under both requires).
export type ItemKind = string

Spots.KIND = table.freeze({
	Plate = "Plate" :: Kind,
	Grill = "Grill" :: Kind,
	Drink = "Drink" :: Kind,
	Bowl = "Bowl" :: Kind,
	Bottle = "Bottle" :: Kind,
	Dip = "Dip" :: Kind,
	Lettuce = "Lettuce" :: Kind,
	Scrap = "Scrap" :: Kind,
	Rest = "Rest" :: Kind,
	Stand = "Stand" :: Kind,
	Ledge = "Ledge" :: Kind,
})

Spots.ATTR = table.freeze({
	Kind = "SpotKind",
	Pivot = "Pivot",
	Size = "Size",
	Capacity = "Capacity",
	Seat = "Seat",
	Class = "Class",
	Spot = "Spot",
})

export type Class = "Assigned" | "Open"

Spots.CLASS = table.freeze({
	Assigned = "Assigned" :: Class,
	Open = "Open" :: Class,
})

local K, I = Spots.KIND, Hand.ITEM

local function set(list: { ItemKind }): { [ItemKind]: boolean }
	local s: { [ItemKind]: boolean } = {}
	for _, kind in list do
		s[kind] = true
	end
	return table.freeze(s)
end

local CARRIED: { ItemKind } = { I.Glass, I.Cup, I.Bottle, I.Water, I.Dish }

Spots.ACCEPTS = table.freeze({
	[K.Plate] = set({ I.Piece, I.Side, I.Wrap, I.Morsel, I.Leaf }),
	[K.Grill] = set({ I.Strip, I.Piece, I.Side }),
	[K.Drink] = set({ I.Glass, I.Cup, I.Bottle, I.Water }),
	[K.Bowl] = set({ I.Rice, I.Dish }),
	[K.Bottle] = set({ I.Bottle, I.Water }),
	[K.Dip] = set({}),
	[K.Lettuce] = set({ I.Leaf }),
	[K.Scrap] = set({ I.Piece, I.Side, I.Stem }),
	[K.Rest] = set({}),
	[K.Stand] = set(CARRIED),
	[K.Ledge] = set(CARRIED),
} :: { [Kind]: { [ItemKind]: boolean } })

Spots.AREA = table.freeze({
	[K.Grill] = true,
	[K.Stand] = true,
	[K.Ledge] = true,
} :: { [Kind]: boolean })

function Spots.accepts(kind: Kind, itemKind: ItemKind): boolean
	local accepted = Spots.ACCEPTS[kind]
	return accepted ~= nil and accepted[itemKind] == true
end

function Spots.count(entries: { Standing }, spotId: string): number
	local n = 0
	for _, e in entries do
		if e.spot == spotId then
			n += 1
		end
	end
	return n
end

function Spots.room(spot: Spot, entries: { Standing }): number
	return math.max(0, spot.capacity - Spots.count(entries, spot.id))
end

function Spots.landing(spot: Spot, at: Point?): Point
	if at == nil or Spots.AREA[spot.kind] ~= true then
		return spot.centre
	end
	local c, hx, hz = spot.centre, spot.size.x / 2, spot.size.z / 2
	return { x = math.clamp(at.x, c.x - hx, c.x + hx), z = math.clamp(at.z, c.z - hz, c.z + hz) }
end

export type Heights = { well: number, scrap: number }

function Spots.raise(kind: string, heights: Heights): number?
	if kind == K.Plate then
		return heights.well
	elseif kind == K.Scrap then
		return heights.scrap
	end
	return nil
end

local function distance(a: Point, b: Point): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

function Spots.nearest(spots: { Spot }, at: Point, itemKind: ItemKind, entries: { Standing }): Spot?
	local best: Spot? = nil
	local bestD = math.huge
	for _, spot in spots do
		if Spots.accepts(spot.kind, itemKind) and Spots.room(spot, entries) > 0 then
			local d = distance(Spots.landing(spot, at), at)
			if d < bestD or (d == bestD and best ~= nil and spot.id < best.id) then
				best, bestD = spot, d
			end
		end
	end
	return best
end

return table.freeze(Spots)
