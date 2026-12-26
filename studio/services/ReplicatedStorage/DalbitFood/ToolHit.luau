--!strict
-- ToolHit: what the hand client reads off the place, turned into ToolIntent's records (brief 37 T9). Pure Luau with no
-- Roblox API: attribute values and the hand's scene records are passed in, so the offline tests (tests/tool_hit.luau)
-- drive it. HandTools wires it.
--   The tool out (tool): a Tool's menu key (Name) and attributes (Kind, Empty, Fill) as a ToolIntent.Tool, nil
-- for a Tool of no food or drink kind (ToolNames.KINDS). A full soju shot (fullShot, answer 63) is a Glass whose item
-- makes somaek (Kit.Food.Pour.SomaekFrom) and whose Fill is FULL.
--   The table under the cursor: seated, the hand's own table when the cursor's point is on its top; on foot, the table
-- of the listed spot under the ray's point, else of the pickable it hits (HandScene lists only tables you may use).
-- Its spots (forTable: on foot only that table's, by HandScene's spotKey) and the spot at the point (spotAt: the spot of
-- any kind whose landing lies within radius, the nearest; ToolIntent judges what each kind takes).
--   A diner holding out a glass tool: pours says whether the bottle in hand (the water bottle, or a bottle tool out:
-- HeldKind names both) pours into it (water into a cup, a bottle into a glass, answer 93; which drink goes into which
-- glass is the server's to judge); beer whether it holds a beer glass (Kit.Food.Pour.SomaekInto, answer 63). itemPours
-- says the same of the entry under the cursor (a bottle tool's pour into a glass on your table, answer 151).
--   An intent's spot on foot is a listed id (Hand.ref): wireSpot gives the table's own spot id the act sends.
--
--   ToolHit.FULL                                    a full glass's Fill (ToolAttr.Fill runs 0 to 1)
--   ToolHit.tool(attrs, somaekFrom) -> ToolIntent.Tool?
--   ToolHit.spotAt(spots, at, radius) -> Spot?
--   ToolHit.forTable(spots, spotKey, key) -> { Spot }
--   ToolHit.inExtent(x, z, sizeX, sizeZ) -> boolean   a point in a table top's own frame (its Spots/<key> folder's
--                                                   Pivot) lies on that top (its Size): on foot, a click on the bare top
--                                                   between spots is still on the table (answers 18, 104)
--   ToolHit.pours(bottleKind, glassKind) -> boolean
--   ToolHit.hit(view) -> ToolIntent.Hit             view: View (below)
--   ToolHit.wireSpot(spot, spotId) -> string?       spotId: HandScene's spotId on foot, nil seated
-- Types: Attrs, View.
-- ModuleScript at ReplicatedStorage.DalbitFood.ToolHit. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/ToolHit.luau.

local Hand = require("./Hand")
local Spots = require("./Spots")
local HandTarget = require("./HandTarget")
local ToolIntent = require("./ToolIntent")
local ToolNames = require("./ToolNames")

local ToolHit = {}

ToolHit.FULL = 1

-- a Tool's attribute values as read, any type (checked here)
export type Attrs = { kind: any, empty: any, fill: any, item: string? }

-- What the hand client found under the cursor or the tap. ownTable: on a table you may put back on (key, its spots and
-- standing entries; at: the point on its top, in the scene's frame; radius: Kit.Food.Hand.SpotRadius). pick: the
-- pickable under it and pickItem its entry's FoodItem. dinerName: another diner holding out a drink tool there, its
-- kind and item (dinerKind, dinerItem). bottleKind: the Hand.ITEM kind of a bottle in your hand or out as a tool.
-- beerItem: Kit.Food.Pour.SomaekInto.
export type View = {
	ownTable: boolean,
	key: string?,
	spots: { Spots.Spot },
	standing: { Spots.Standing },
	at: Spots.Point?,
	radius: number,
	pick: HandTarget.Pickable?,
	pickItem: string?,
	dinerName: string?,
	dinerKind: string?,
	dinerItem: string?,
	bottleKind: string?,
	beerItem: string,
}

local I = Hand.ITEM

function ToolHit.tool(attrs: Attrs, somaekFrom: { [string]: boolean }): ToolIntent.Tool?
	local kind = attrs.kind
	if type(kind) ~= "string" or ToolNames.KINDS[kind] ~= true then
		return nil
	end
	local empty = attrs.empty == true
	local fill = if type(attrs.fill) == "number" then attrs.fill else 0
	local item = attrs.item
	local shot = kind == I.Glass and item ~= nil and somaekFrom[item] == true
	return { kind = kind, empty = empty, fullShot = shot and not empty and fill >= ToolHit.FULL }
end

local function distance(a: Spots.Point, b: Spots.Point): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

function ToolHit.spotAt(spots: { Spots.Spot }, at: Spots.Point, radius: number): Spots.Spot?
	local best: Spots.Spot? = nil
	local bestD = radius
	for _, s in spots do
		local d = distance(Spots.landing(s, at), at)
		if d <= bestD then
			best, bestD = s, d
		end
	end
	return best
end

function ToolHit.forTable(spots: { Spots.Spot }, spotKey: { [string]: string }, key: string): { Spots.Spot }
	local out: { Spots.Spot } = {}
	for _, s in spots do
		if spotKey[s.id] == key then
			table.insert(out, s)
		end
	end
	return out
end

function ToolHit.inExtent(x: number, z: number, sizeX: number, sizeZ: number): boolean
	return math.abs(x) <= sizeX / 2 and math.abs(z) <= sizeZ / 2
end

function ToolHit.pours(bottleKind: string?, glassKind: string?): boolean
	if bottleKind == I.Water then
		return glassKind == I.Cup
	elseif bottleKind == I.Bottle then
		return glassKind == I.Glass
	end
	return false
end

function ToolHit.hit(view: View): ToolIntent.Hit
	local h = ToolIntent.emptyHit()
	local pick = view.pick
	if pick ~= nil then
		h.itemKey, h.item, h.itemKind, h.ownPlate = pick.key, pick.id, pick.kind, pick.ownPlate
		h.beer = pick.kind == I.Glass and view.pickItem == view.beerItem
		h.itemPours = ToolHit.pours(view.bottleKind, pick.kind)
	end
	local diner, dinerKind = view.dinerName, view.dinerKind
	if diner ~= nil and dinerKind ~= nil and HandTarget.GLASSES[dinerKind] == true then
		h.dinerName = diner
		h.beer = dinerKind == I.Glass and view.dinerItem == view.beerItem
		h.pours = ToolHit.pours(view.bottleKind, dinerKind)
	end
	if not view.ownTable then
		return h
	end
	h.ownTable, h.key, h.spots, h.standing, h.at = true, view.key, view.spots, view.standing, view.at
	local at = view.at
	if at ~= nil then
		h.spot = ToolHit.spotAt(view.spots, at, view.radius)
	end
	return h
end

function ToolHit.wireSpot(spot: Spots.Spot?, spotId: { [string]: string }?): string?
	if spot == nil then
		return nil
	end
	if spotId == nil then
		return spot.id
	end
	return spotId[spot.id]
end

return table.freeze(ToolHit)
