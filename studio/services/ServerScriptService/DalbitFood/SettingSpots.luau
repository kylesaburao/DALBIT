--!strict
-- The grill tables' spots (part of Setting; phase 6b3-B2, brief 31 contract C1): where a held thing can go at a sat grill
-- table, written through TableItems.spot as Setting lays the table, and gone as it clears. Setting calls these from
-- layoutOf, layCentre, layPlace, relay, drop and clear; nothing else here touches Setting's state.
--   the table: its top's extent on the Spots/<key> folder (Pivot at the grill's centre on the top, Size the square the
--     seats reach across) and one Grill spot over the cooking plane (Tables.plane: its half extents doubled; Capacity the
--     grill record's slots, which Grill v2 counts, C4);
--   the centre: the shared tool rest (Rest, the scissors as decor), the lettuce basket (Lettuce) and the scrap dish
--     (Scrap, the dish's foot as its Pivot; the scraps laid in it stand on its floor, FoodModels.scrapFloor, until a server
--     empties it);
--   a place: the diner's plate (Plate), their glass's spot (Drink, which the place glass stands on: its Spots.ATTR.Spot),
--     their utensils' rest (Rest) and their dipping dish (Dip), each naming the Seat.
-- An Open table (a tablet place Tables.classOf calls Open) has no setting and no plane, so Setting never lays it: the
-- food server writes its extent alone (SettingSpots.open, from FoodTablets as the place is registered), its Pivot at
-- the centre of its surface's top (Tables.boxOf, turned as the surface; its built top frame,
-- else the anchor's height) and its Size the surface's width and depth (0 by 0 for an anchor with no Part).
-- An Open surface also gets what its extent frames, when the food server hands over its Settings root (FoodTablets): one
-- scrap dish (a ScrapDish entry in Settings/<key> with its Scrap spot, SpotPlans.dish: the surface's centre, clear of the
-- tablet's stand) and one Stand spot per seat of the key (Stand_<the seat's number in Tables.surfaceSeats>, naming its Seat),
-- the part of the surface within Kit.Food.Spot.StandReach of the seat (SpotPlans.stand). A seat with no part of the
-- key's surface within reach takes the nearest bare ledge or rail (Tables.setDownOf) within reach instead
-- (SpotPlans.nearestStand): its Stand spot is still the key's, on that ledge's top. A surface with no room for the dish,
-- and a seat with no surface within reach, get none, each said once. The anchor of a Seat (a stool or sofa seat carrying
-- the place) is no surface: such a key gets neither.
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
--   SettingSpots.open(m, key, root?) -> (ok, why?)  an Open table's extent (Tables.boxOf, anchorOf, classOf); false and
--                                               why when Tables has no surface for key. With root (the Settings folder
--                                               root) the key's dish and Stand spots are written again too
--   SettingSpots.openGone(m, key, root)         an Open table's spots and its dish go
--   SettingSpots.centre(m, key, laid)           laid { ToolRest?, Basket?, ScrapDish? }: Setting's centre entries
--   SettingSpots.dish(m, folder, free, pivotFor) -> entry?   the table's ScrapDish entry (Setting's layCentre: free is its
--                                               free-spot search, pivotFor poses a piece on the top); nil with no room
--   SettingSpots.bowl(m, key, pot)              a stew pot laid at key: its Bowl spot (Bowl_<the pot's id>) at its Pivot, the
--                                               pot standing on it (its Spots.ATTR.Spot); the spot goes with the pot
--   SettingSpots.bowlMove(m, fromKey, key, pot) a laid pot moved to table key: its Bowl spot goes from fromKey and is
--                                               written at key from the pot's new Pivot
--   SettingSpots.place(m, key, seat, place)     place { Plate, Chopsticks (the Utensils), Cup, Dish }: Setting's entries
--   SettingSpots.drop(m, place)                 the place's spots go (before its entries)
--   SettingSpots.move(m, fromKey, key, seat, place)  SWITCH (Setting's relay, after the entries move): the place's
--                                               spots go from table fromKey and are written at seat on table key from
--                                               the entries' new Pivots, the Cup's Spot with them
--   SettingSpots.clear(m, key)                  every spot of the table goes
-- Values: Kit.Food.Spot (Capacity, StandReach), Kit.Food.Detail.Attr (Pivot, Recipe), Kit.Food.Models.Tablet.W,
-- Kit.Food.Setting.Gap.
-- ModuleScript at ServerScriptService.DalbitFood.SettingSpots. Mirror of
-- studio/services/ServerScriptService/DalbitFood/SettingSpots.luau.

-- Setting's modules and the Instances and CFrames they hand over, typed as any so the offline luau-analyze, which has no
-- Roblox type definitions, reports only real problems
type Mods = any
type Inst = any

local EatNames = require("./EatNames")
local SpotPlans = require("./SpotPlans")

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
local CLASS_NAME = table.freeze({ BasePart = "BasePart", Seat = "Seat" })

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

-- the scrap dish's footprint radius (FoodModels.footprint of its recipe)
local function dishRadius(m: Mods): number
	return m.FoodModels.footprint(m.FoodModels.NAME.ScrapDish)
end

-- the table's scrap dish entry in folder, in the free spot free(r, name) -> point?, yaw? finds for its footprint, posed
-- by pivotFor(point, yaw, r); nil when there is no room (free says so)
function SettingSpots.dish(
	m: Mods,
	folder: Inst,
	free: (number, string) -> (Vector3?, number?),
	pivotFor: (Vector3, number, number) -> any
): Inst?
	local name = m.FoodModels.NAME.ScrapDish
	local r = dishRadius(m)
	local at, yaw = free(r, name)
	if at == nil or yaw == nil then
		return nil
	end
	return m.TableItems.add(folder, name, pivotFor(at, yaw, r), {})
end

function SettingSpots.centre(m: Mods, key: string, laid: { [string]: Inst })
	local K, R = spotsOf(m).KIND, SettingSpots.RECIPE
	if laid.ToolRest ~= nil then
		write(m, key, K.Rest, K.Rest, pivotOf(m, laid.ToolRest), rect(m, R.Tools))
	end
	if laid.Basket ~= nil then
		write(m, key, K.Lettuce, K.Lettuce, pivotOf(m, laid.Basket), rect(m, R.Basket))
	end
	if laid.ScrapDish ~= nil then
		write(m, key, K.Scrap, K.Scrap, pivotOf(m, laid.ScrapDish), square(m, dishRadius(m)))
	end
end

-- a stew pot's Bowl spot: the pot's foot is its Pivot, the pot stands on it (so the spot is full while it does)
local function writeBowl(m: Mods, key: string, pot: Inst)
	local K, A = spotsOf(m).KIND, m.Kit.Food.Detail.Attr
	local id = K.Bowl .. SEP .. pot.Name
	local size = square(m, m.FoodModels.footprint(pot:GetAttribute(A.Recipe)))
	write(m, key, id, K.Bowl, pivotOf(m, pot), size, nil)
	m.TableItems.set(pot, { [spotsOf(m).ATTR.Spot] = id })
end

function SettingSpots.bowl(m: Mods, key: string, pot: Inst)
	writeBowl(m, key, pot)
	-- the spot goes with the pot, wherever the pot is by then (this connection dies with the pot)
	pot.Destroying:Once(function()
		local at = pot.Parent
		local id = pot:GetAttribute(spotsOf(m).ATTR.Spot)
		if at ~= nil and type(id) == "string" then
			m.TableItems.unspot(at.Name, id)
		end
	end)
end

function SettingSpots.bowlMove(m: Mods, fromKey: string, key: string, pot: Inst)
	local id = pot:GetAttribute(spotsOf(m).ATTR.Spot)
	if type(id) == "string" then
		m.TableItems.unspot(fromKey, id)
	end
	writeBowl(m, key, pot)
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

-- the Open surface's scrap dish entries under Settings/<key> go (the dish's own spot goes with the folder's spots)
local function removeDishes(m: Mods, key: string, root: Inst)
	local folder = root:FindFirstChild(key)
	local Recipe = m.Kit.Food.Detail.Attr.Recipe
	for _, entry in m.TableItems.entries(folder) do
		if entry:GetAttribute(Recipe) == m.FoodModels.NAME.ScrapDish then
			m.TableItems.remove(entry)
		end
	end
end

-- an Open surface's scrap dish and its Scrap spot: one, SpotPlans.dish clear of the tablet's stand
local function layDish(m: Mods, key: string, box: any, anchor: Inst, top: number, folder: Inst)
	local G, K = geomOf(m), spotsOf(m).KIND
	local r = dishRadius(m)
	local clear = m.Kit.Food.Models.Tablet.W / 2 + r + m.Kit.Food.Setting.Gap
	local foot = if anchor ~= nil then { x = anchor.WorldPosition.X, z = anchor.WorldPosition.Z } else nil
	local at, why = SpotPlans.dish(box, foot, r, clear)
	if anchor == nil then
		local tower = m.Kit.Bars.Tower
		local model = m.Tables.anchorOf(key):FindFirstAncestorOfClass("Model")
		local mark = if model ~= nil then model:FindFirstChild(tower.PlaceName, true) else nil
		if mark ~= nil and mark:IsA("Attachment") then
			local p = mark.WorldPosition
			at, why = SpotPlans.flank(box, { x = p.X, z = p.Z }, r, tower.Footprint + r + m.Kit.Food.Setting.Gap)
		end
	end
	if at == nil then
		say(key .. " gets no scrap dish: " .. tostring(why))
		return
	end
	local pivot = G.frame(G.vec(at.x, top, at.z), G.vec(box.ax, 0, box.az), G.vec(0, 1, 0))
	m.TableItems.add(folder, m.FoodModels.NAME.ScrapDish, pivot, {})
	write(m, key, K.Scrap, K.Scrap, pivot, square(m, r), nil)
end

-- the bare ledges and rails (Tables.setDownOf: their footprint and the height of their tops) as the surfaces a seat's
-- Stand area may lie on
local function ledgeSurfaces(m: Mods): { SpotPlans.Surface }
	local out: { SpotPlans.Surface } = {}
	for _, ledgeKey in m.Tables.setDownKeys() do
		local box, setDown = m.Tables.boxOf(ledgeKey), m.Tables.setDownOf(ledgeKey)
		if box ~= nil and setDown ~= nil then
			table.insert(out, { box = box, top = setDown.pivot.Position.Y })
		end
	end
	return out
end

-- an Open surface's Stand spots: one per seat of the key, on the key's own surface within reach of the seat, else on the
-- nearest bare ledge or rail within reach of it (a seat far from the key's counter, such as a club booth); a seat with
-- neither gets none
local function layStands(m: Mods, key: string, box: any, top: number)
	local G, K = geomOf(m), spotsOf(m).KIND
	local reach = m.Kit.Food.Spot.StandReach
	local own: SpotPlans.Surface = { box = box, top = top }
	local ledges: { SpotPlans.Surface }? = nil
	local without = 0
	for n, seat in m.Tables.surfaceSeats(key) do
		local at = { x = seat.Position.X, z = seat.Position.Z }
		local surface: SpotPlans.Surface?, area = own, SpotPlans.stand(box, at, reach)
		if area == nil then
			local candidates = ledges or ledgeSurfaces(m)
			ledges = candidates
			surface, area = SpotPlans.nearestStand(candidates, at, reach)
		end
		if surface == nil or area == nil then
			without += 1
		else
			local axis = surface.box
			local pivot = G.frame(G.vec(area.x, surface.top, area.z), G.vec(axis.ax, 0, axis.az), G.vec(0, 1, 0))
			write(m, key, K.Stand .. SEP .. n, K.Stand, pivot, G.vec(area.w, 0, area.d), seat)
		end
	end
	if without > 0 then
		say(key .. ": " .. without .. " seats have no surface within reach; they get no Stand spot")
	end
end

function SettingSpots.open(m: Mods, key: string, root: Inst?): (boolean, string?)
	local box, anchor = m.Tables.boxOf(key), m.Tables.anchorOf(key)
	if box == nil or anchor == nil then
		return false, key .. " has no surface or anchor in Tables; it gets no extent"
	end
	local G = geomOf(m)
	local surface = m.Tables.surface(key)
	local top = if surface ~= nil then surface.pivot.Position.Y else topOf(anchor)
	if root ~= nil then
		m.TableItems.unspot(key, nil) -- the spots written before go with the extent below
		removeDishes(m, key, root)
	end
	local pivot = G.frame(G.vec(box.cx, top, box.cz), G.vec(box.ax, 0, box.az), G.vec(0, 1, 0))
	m.TableItems.spotsExtent(
		key,
		pivot,
		G.vec(2 * box.hx, 0, 2 * box.hz),
		classFor(m, key),
		if surface ~= nil then surface.key else nil
	)
	if root == nil then
		return true, nil
	end
	local parent = anchor.Parent
	if parent ~= nil and parent:IsA(CLASS_NAME.Seat) then
		say(key .. " is anchored on a seat, not a surface; it gets no scrap dish and no Stand spots")
		return true, nil
	end
	layDish(
		m,
		key,
		box,
		if surface ~= nil and not surface.tablet then nil else anchor,
		top,
		m.TableItems.table(root, key, nil)
	)
	layStands(m, key, box, top)
	return true, nil
end

function SettingSpots.openGone(m: Mods, key: string, root: Inst)
	m.TableItems.unspot(key, nil)
	removeDishes(m, key, root)
end

function SettingSpots.clear(m: Mods, key: string)
	m.TableItems.unspot(key, nil)
end

return table.freeze(SettingSpots)
