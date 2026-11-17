--!strict
-- HandTarget: what the hand would take or touch (phase 6b3-A, sub-task A2; brief 22 item 43's hand round). Pure Luau
-- with no Roblox API: values are passed in, in the table's frame (HandAim's: studs, y up from the table top), so the
-- offline tests drive it.
--   What the cursor is on (under): the pickable the cursor's ray hits first (the side of a tall bottle counts); else,
-- with the cursor's point on the table top inside the table's area, the topmost pickable whose footprint holds that
-- point (a piece on a plate before the plate; ties to the nearer); else nothing, with no near-miss snap. The pick
-- (pick): the same footprint rule at a point, with the nearest within SnapRadius of a footprint's edge for a near miss
-- (ties to the topmost). The spot under a point: Spots.nearest's for the held kind, when its landing is within
-- SpotRadius of the point. The mouth: a point within MouthRadius of your head, or within MouthBand of the table's near
-- edge (the edge your root is beyond). HandClient targets with under, heldUnder and atNearEdge at the cursor.
--   Holding something (heldUnder): a pourer (POURS) targets the glass under the cursor first (under's rule with only
-- GLASSES counting: a ray hit on anything else falls through to the glasses' footprints); a glass found beats the spot
-- under the point. Any other held kind targets no item, only the spot: the spot under the point, else, with the point on
-- the table top and a kind that does not pour, the nearest spot that takes it and has room (a click anywhere on the
-- table sets it down; off the table, nothing). When no spot anywhere has room for it, the spot that takes it under the
-- point (within SpotRadius) is still given, full and with no landing (no ghost), so the click sends its Place and the
-- server's Spot refusal ticks (a raw strip over a full grill); a held drink's full spot stays silent (HandIntent).
--
--   HandTarget.POURS, HandTarget.GLASSES   the hand-held kinds a pour comes from (the steel water bottle; a soju or beer
--                                          bottle is a tool, ToolIntent's, brief 37 answer 147), and the kinds it goes
--                                          into
--   HandTarget.splashAt(key, rayPick, spots, x, z, inside) -> Act?   the act the held water bottle makes over what the
--                                          cursor is on at the hand's own table (key; nil on foot: none): StewWater on
--                                          the stew pot the ray hits, Douse on a grill (a grill piece the ray hits, or
--                                          the cursor's point on the table top inside a Grill spot's area); nil elsewhere
--   HandTarget.under(list, rayPick, x, z, inside, kinds?) -> Pickable?   rayPick: the ray's; inside: (x, z) is on the
--                                          table; kinds: only pickables of those kinds count (nil: all)
--   HandTarget.heldUnder(pickables, rayPick, x, z, inside, spots, standing, kind, radius) -> Pickable?, Spot?, Point?
--                                          holding kind: the glass to pour into, or the spot and its landing (inside,
--                                          not a pourer: the nearest accepting spot with room when none is under it;
--                                          with room nowhere, the full accepting spot under it and no landing)
--   HandTarget.pick(list, x, z, snap) -> Pickable?
--   HandTarget.spotUnder(spots, at, itemKind, entries, radius) -> Spot?, Point?   the spot and the landing
--   HandTarget.nearEdge(rect, rootX, rootZ) -> alongX, sign        the near edge: across x (alongX false) or z, and its side
--   HandTarget.atNearEdge(rect, rootX, rootZ, x, z, band) -> boolean
--   HandTarget.mouth(hand, head, rect, rootX, rootZ, t) -> boolean      hand and head { x, y, z }; t Kit.Food.Hand
--   HandTarget.along(offset, length) -> number     0..1 along a strip (a Cut's at): offset from its centre on its length
-- ModuleScript at ReplicatedStorage.DalbitFood.HandTarget. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandTarget.luau.

local Hand = require("./Hand")
local Spots = require("./Spots")
local HandAim = require("./HandAim")

local HandTarget = {}

export type Kinds = { [string]: boolean }

local I = Hand.ITEM
HandTarget.POURS = table.freeze({ [I.Water] = true } :: Kinds)
HandTarget.GLASSES = table.freeze({ [I.Glass] = true, [I.Cup] = true } :: Kinds)

-- A thing the hand can take: a TableItems entry (key, id) or a grill piece (key the grill's, pieceId), its footprint's
-- centre (x, z) and radius, its top (over the table top), its kind (a Hand.ITEM value where known), and whether it
-- lies on the diner's own plate (a leaf there is a Wrap's); food is the entry's FoodKind where it has one (Hand.FOOD).
export type Pickable = {
	key: string,
	id: string,
	pieceId: string?,
	kind: string?,
	food: string?,
	x: number,
	z: number,
	top: number,
	radius: number,
	ownPlate: boolean,
}

export type Point3 = { x: number, y: number, z: number }

export type Tuning = { MouthRadius: number, MouthBand: number }

-- whether a pickable counts under a kinds filter (nil: every pickable does)
local function counts(p: Pickable, kinds: Kinds?): boolean
	if kinds == nil then
		return true
	end
	local kind = p.kind
	return kind ~= nil and kinds[kind] == true
end

-- the topmost pickable (of kinds, when given) whose footprint holds (x, z), ties to the nearer; nil when none does
local function topmostAt(list: { Pickable }, x: number, z: number, kinds: Kinds?): Pickable?
	local best: Pickable? = nil
	local bestD = math.huge
	for _, p in list do
		local d = math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2)
		if d <= p.radius and counts(p, kinds) then
			local b = best
			if b == nil or p.top > b.top or (p.top == b.top and d < bestD) then
				best, bestD = p, d
			end
		end
	end
	return best
end

function HandTarget.under(
	list: { Pickable },
	rayPick: Pickable?,
	x: number,
	z: number,
	inside: boolean,
	kinds: Kinds?
): Pickable?
	if rayPick ~= nil and counts(rayPick, kinds) then
		return rayPick
	end
	if not inside then
		return nil
	end
	return topmostAt(list, x, z, kinds)
end

function HandTarget.pick(list: { Pickable }, x: number, z: number, snap: number): Pickable?
	local best = topmostAt(list, x, z)
	if best ~= nil then
		return best
	end
	-- a near miss: the nearest edge within the snap
	local bestD = math.huge
	for _, p in list do
		local gap = math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2) - p.radius
		if gap <= snap then
			local b = best
			if b == nil or gap < bestD or (gap == bestD and p.top > b.top) then
				best, bestD = p, gap
			end
		end
	end
	return best
end

function HandTarget.spotUnder(
	spots: { Spots.Spot },
	at: Spots.Point,
	itemKind: string,
	entries: { Spots.Standing },
	radius: number
): (Spots.Spot?, Spots.Point?)
	local spot = Spots.nearest(spots, at, itemKind, entries)
	if spot == nil then
		return nil, nil
	end
	local landing = Spots.landing(spot, at)
	if math.sqrt((landing.x - at.x) ^ 2 + (landing.z - at.z) ^ 2) > radius then
		return nil, nil
	end
	return spot, landing
end

function HandTarget.heldUnder(
	pickables: { Pickable },
	rayPick: Pickable?,
	x: number,
	z: number,
	inside: boolean,
	spots: { Spots.Spot },
	standing: { Spots.Standing },
	kind: string,
	radius: number
): (Pickable?, Spots.Spot?, Spots.Point?)
	if HandTarget.POURS[kind] == true then
		local glass = HandTarget.under(pickables, rayPick, x, z, inside, HandTarget.GLASSES)
		if glass ~= nil then
			return glass, nil, nil
		end
	end
	if not inside then
		return nil, nil, nil
	end
	local at = { x = x, z = z }
	local spot, landing = HandTarget.spotUnder(spots, at, kind, standing, radius)
	if spot == nil and HandTarget.POURS[kind] ~= true then
		-- on the table top but near no spot that takes it: the nearest one that does, with room (brief 37); a pourer
		-- that misses its glass stays in hand (brief 35 item 8)
		spot = Spots.nearest(spots, at, kind, standing)
		landing = if spot ~= nil then Spots.landing(spot, at) else nil
	end
	if spot == nil then
		-- room nowhere: the spot that takes it under the point (found ignoring what stands there, so a full one), with
		-- no landing, so the click is refused by the server and ticks rather than doing nothing
		spot = HandTarget.spotUnder(spots, at, kind, {}, radius)
	end
	return nil, spot, landing
end

function HandTarget.splashAt(
	key: string?,
	rayPick: Pickable?,
	spots: { Spots.Spot },
	x: number,
	z: number,
	inside: boolean
): Hand.Act?
	if key == nil then
		return nil
	end
	if rayPick ~= nil and rayPick.key == key then
		if rayPick.food == Hand.FOOD.Stew then
			return Hand.ACT.StewWater
		elseif rayPick.pieceId ~= nil then
			return Hand.ACT.Douse
		end
	end
	if not inside then
		return nil
	end
	for _, spot in spots do
		if spot.kind == Spots.KIND.Grill then
			local landing = Spots.landing(spot, { x = x, z = z })
			if landing.x == x and landing.z == z then
				return Hand.ACT.Douse
			end
		end
	end
	return nil
end

function HandTarget.nearEdge(rect: HandAim.Rect, rootX: number, rootZ: number): (boolean, number)
	local ox, oz = rootX - rect.cx, rootZ - rect.cz
	-- the side the root is farthest beyond, as a share of the half extent (a root inside: the nearer side)
	local ex = math.abs(ox) / math.max(rect.hx, 1e-6)
	local ez = math.abs(oz) / math.max(rect.hz, 1e-6)
	if ex >= ez then
		return true, if ox >= 0 then 1 else -1
	end
	return false, if oz >= 0 then 1 else -1
end

function HandTarget.atNearEdge(
	rect: HandAim.Rect,
	rootX: number,
	rootZ: number,
	x: number,
	z: number,
	band: number
): boolean
	local acrossX, sign = HandTarget.nearEdge(rect, rootX, rootZ)
	if acrossX then
		return sign * (x - rect.cx) >= rect.hx - band
	end
	return sign * (z - rect.cz) >= rect.hz - band
end

function HandTarget.mouth(
	hand: Point3,
	head: Point3,
	rect: HandAim.Rect,
	rootX: number,
	rootZ: number,
	t: Tuning
): boolean
	local d = math.sqrt((hand.x - head.x) ^ 2 + (hand.y - head.y) ^ 2 + (hand.z - head.z) ^ 2)
	if d <= t.MouthRadius then
		return true
	end
	return HandTarget.atNearEdge(rect, rootX, rootZ, hand.x, hand.z, t.MouthBand)
end

function HandTarget.along(offset: number, length: number): number
	if length <= 0 then
		return 0.5
	end
	return math.clamp(offset / length + 0.5, 0, 1)
end

return table.freeze(HandTarget)
