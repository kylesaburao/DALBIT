--!strict
-- The game's side of the hand's acts (part of Eat; phase 6b3-B2): EatHand's world functions on Instances, added to
-- EatWorld's world (with EatHeldModel's held model). Entries are TableItems'; spots are TableItems.spotsOf's (C1); a
-- grill piece lifted into a hand becomes a frozen Piece entry in the table's Tables/<key> folder, held.
--
--   EatHandWorld.install(world, m)   adds actor, entryOf, liftFacts, nearestFree, spotInfo, standing, landing, laidOf,
--       holdTool and holdCarried (each takes the lift's Hand.ITEM kind, which EatHeldModel builds the item at the tips
--       from; holdCarried: an entry carried whole on the utensil: Held, its holder EatHeldModel's, the morsel on it),
--       mintPiece (the frozen Piece entry laid, then held whole on the chopsticks, its Piece at the tips, EatHeldModel's
--       holdWhole; nil, its entry gone again and warned, when no held copy can be made), pieceOf, classOf (the grill Class a laid side
--       carries), isHeld, moveEntry, settingKey, layEntry, setHand, positionOf, distanceTo and scissorsOut (a Tool
--       under the character whose Kit.Food.Tools.GearAttribute is ToolNames.GEAR.Scissors: the seated SCISSORS out)
--       (EatHand.HandWorld), and tablesFolder(key) -> Folder?, surface? (Tables/<group>, made when missing; carried tools lay
--       there and stamp the resolved physical surface, nil off a registered top); m: { V (Kit.Food.Eat), A (Kit.Food.Detail.Attr), Kit, Tables, Grill, TableItems, Hand, Spots, ToolNames,
--       ToolRules, FoodModels }
--   world.laidOf(kind, source) -> recipe?, attrs?   what a lay of that Hand.ITEM kind becomes (laidAttrs over
--       ToolRules.laysAs, with no spot)
--   EatHandWorld.LAID                 what a lay becomes, by its Hand.ITEM kind: { recipe, carried, classed }
--   EatHandWorld.laidAttrs(kind, source, spotId, names) -> recipe?, attrs?   pure: a lay's recipe and attributes (nil for
--       a kind that lays as nothing); source { item, food, recipe } (its dish's FoodItem, Food and Recipe); names
--       { A (Kit.Food.Detail.Attr), spot (Spots.ATTR.Spot), item (Hand.ENTRY.Item), sideClass
--       (Kit.Food.Table.SideGrillClass) }
-- Any table, any food (brief 37): every entry the hand sets down is at the spot's table. A lay (a morsel, a side, a wrap
-- or a leaf set down as a new entry) goes in Tables/<the spot's key>; a whole entry from another key's Tables folder
-- moves there with it (a Settings entry goes down at its own table only: EatHand refuses another's spot). The Tables/<key> folder is the one
-- there, else made with the grill plane's centre (FoodWorld's), so a lift or a lay never clears a table's Centre. A laid
-- entry carries its Hand.ITEM kind as Hand.ENTRY.Item, its dish's FoodItem and Food (a side its grill Class), and the
-- spot it stands on; a morsel, a side and a wrap stand as FoodKind EatNames.KIND.Morsel (HandRules.lift carries one
-- whole, so a laid one is lifted again itself, a wrap or side as its own kind: liftFacts' laid), a leaf as its own kind.
-- A point landing on a Plate spot stands on the plate's well (FoodModels.wellTop), on a Scrap spot on the scrap dish's
-- floor (FoodModels.scrapFloor), not their foot (Spots.raise, which the hand's ghost shares).
-- Values: Kit.Food.Eat (WorkspaceFolder, TablesFolder, Piece), Kit.Food.Table (SettingsFolder, SideGrillClass),
-- Kit.Food.Hand.KimchiBanchan, Kit.Food.Detail.Attr, Kit.Food.Tools.GearAttribute. A held food's utensil is passed to
-- EatHeldModel's holdFood by its Hand.UTENSIL.
-- ModuleScript at ServerScriptService.DalbitFood.EatHandWorld. Mirror of
-- studio/services/ServerScriptService/DalbitFood/EatHandWorld.luau.
local EatNames = require("./EatNames")

local RECIPE, KIND = EatNames.RECIPE, EatNames.KIND

-- Roblox's class names read here
local CLASS = table.freeze({ Tool = "Tool" })

-- Instances and Roblox values, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports
-- only real problems
type Inst = any

-- a lay's row: its recipe; carried: it stands as KIND.Morsel (lifted again whole on the utensil); classed: it carries
-- its dish's grill class
export type Laid = { recipe: string, carried: boolean, classed: boolean }
-- the dish a lay comes off, as the lay reads it
export type LaySource = { item: string?, food: any, recipe: string? }
-- the attribute names a lay writes, and the grill class of each side dish's recipe
export type LayNames = {
	A: { FoodKind: string, FoodItem: string, Food: string, Class: string },
	spot: string,
	item: string,
	sideClass: { [string]: string },
}

local EatHandWorld = {}

-- what a lay becomes, by its Hand.ITEM kind (the kinds a Plate or Scrap spot takes off a dish or out of the hand)
EatHandWorld.LAID = table.freeze({
	Morsel = table.freeze({ recipe = RECIPE.Morsel, carried = true, classed = false } :: Laid),
	Side = table.freeze({ recipe = RECIPE.Side, carried = true, classed = true } :: Laid),
	Wrap = table.freeze({ recipe = RECIPE.Wrap, carried = true, classed = false } :: Laid),
	Leaf = table.freeze({ recipe = RECIPE.Leaf, carried = false, classed = false } :: Laid),
} :: { [string]: Laid })

function EatHandWorld.laidAttrs(
	kind: string,
	source: LaySource,
	spotId: string,
	names: LayNames
): (string?, { [string]: any }?)
	local row = EatHandWorld.LAID[kind]
	if row == nil then
		return nil, nil
	end
	local A = names.A
	local class = if row.classed and source.recipe ~= nil then names.sideClass[source.recipe] else nil
	local attrs: { [string]: any } = {
		[A.FoodKind] = if row.carried then KIND.Morsel else kind,
		[A.FoodItem] = source.item,
		[A.Food] = source.food,
		[A.Class] = class,
		[names.spot] = spotId,
		[names.item] = kind,
	}
	return row.recipe, attrs
end

function EatHandWorld.install(world: any, m: any)
	local V, A, Kit, Tables, Grill, TableItems, Hand, Spots =
		m.V, m.A, m.Kit, m.Tables, m.Grill, m.TableItems, m.Hand, m.Spots
	local scissorsGear, gearAttr = m.ToolNames.GEAR.Scissors, Kit.Food.Tools.GearAttribute
	local H, SA = Kit.Food.Hand, Spots.ATTR
	-- what a point landing stands on, over its spot's Pivot (the dish's foot): Spots.raise, as the hand's ghost
	local heights = { well = m.FoodModels.wellTop(), scrap = m.FoodModels.scrapFloor() }
	local layNames: LayNames =
		{ A = A, spot = SA.Spot, item = Hand.ENTRY.Item, sideClass = Kit.Food.Table.SideGrillClass }
	local Players = game:GetService("Players")
	local warned: { [string]: boolean } = {}
	local function warnOnce(reason: string, message: string)
		if warned[reason] == nil then
			warned[reason] = true
			warn("EatHandWorld: " .. message)
		end
	end

	local function foodFolder(name: string, key: string): Inst?
		local root = workspace:FindFirstChild(V.WorkspaceFolder)
		local f = if root ~= nil then root:FindFirstChild(name) else nil
		return if f ~= nil then f:FindFirstChild(key) else nil
	end
	local surfaceAttr = Kit.Food.Table.SurfaceAttribute
	local function groupOf(id: string): (string, string?)
		local surface = Tables.surface(id)
		if surface ~= nil then
			return surface.key, surface.surface
		end
		return id, nil
	end

	local function tableFolders(key: string): { Inst }
		local out = {}
		for _, name in { V.TablesFolder, Kit.Food.Table.SettingsFolder } do
			local f = foodFolder(name, if name == V.TablesFolder then groupOf(key) else key)
			if f ~= nil then
				table.insert(out, f)
			end
		end
		return out
	end
	local function isType(v: any, name: string): boolean
		return typeof(v) == name
	end
	-- the Tables/<key> folder: the one there, else made with the grill plane's centre (a tablet place's, none: judged
	-- per entry); nil without the Tables root
	local function tablesFolder(key: string): (Inst?, string?)
		local root = workspace:FindFirstChild(V.WorkspaceFolder)
		local tables = if root ~= nil then root:FindFirstChild(V.TablesFolder) else nil
		if tables == nil then
			return nil, nil
		end
		local group, surface = groupOf(key)
		local plane = Tables.plane(group)
		local folder = tables:FindFirstChild(group)
			or TableItems.table(tables, group, if plane ~= nil then plane.Position else nil)
		return folder, surface
	end

	world.tablesFolder = tablesFolder

	function world.actor(char: Inst): any
		local player = Players:GetPlayerFromCharacter(char)
		return if player ~= nil then player.UserId else char.Name
	end

	function world.isHeld(entry: Inst): boolean
		return entry:GetAttribute(A.Held) == true
	end

	function world.entryOf(key: string, id: string): Inst?
		return TableItems.find(key, id)
	end

	function world.liftFacts(entry: Inst): any
		local kind = entry:GetAttribute(A.FoodKind)
		return {
			foodKind = kind,
			recipe = entry:GetAttribute(A.Recipe),
			item = world.item(entry),
			frozenPiece = entry:GetAttribute(Grill.ATTR.Id) ~= nil and entry:GetAttribute(Grill.ATTR.Frozen) == true,
			kimchi = kind == EatNames.KIND.Banchan and entry:GetAttribute(A.Food) == H.KimchiBanchan,
			laid = entry:GetAttribute(Hand.ENTRY.Item),
		}
	end

	-- a free entry like this one (its recipe and kind) at its table, nearest it within radius
	function world.nearestFree(entry: Inst, radius: number): Inst?
		local at = entry:GetAttribute(A.Pivot)
		local folder = entry.Parent
		if not isType(at, "CFrame") or folder == nil then
			return nil
		end
		local recipe, kind = entry:GetAttribute(A.Recipe), entry:GetAttribute(A.FoodKind)
		local best, bestD = nil, radius
		for _, other in TableItems.entries(folder) do
			local p = other:GetAttribute(A.Pivot)
			if
				other ~= entry
				and other:GetAttribute(A.Held) ~= true
				and other:GetAttribute(surfaceAttr) == entry:GetAttribute(surfaceAttr)
				and other:GetAttribute(A.Recipe) == recipe
				and other:GetAttribute(A.FoodKind) == kind
				and isType(p, "CFrame")
			then
				local d = (p.Position - at.Position).Magnitude
				if d <= bestD then
					best, bestD = other, d
				end
			end
		end
		return best
	end

	function world.spotInfo(key: string, spotId: string): any
		return TableItems.spotsOf(key)[spotId]
	end

	function world.standing(key: string, spotId: string): number
		local n = 0
		for _, f in tableFolders(key) do
			for _, e in TableItems.entries(f) do
				if
					(e:GetAttribute(surfaceAttr) or f.Name) == key
					and e:GetAttribute(SA.Spot) == spotId
					and e:GetAttribute(A.Held) ~= true
				then
					n += 1
				end
			end
		end
		return n
	end

	-- a point spot lands at its Pivot (a Plate's or Scrap's, its dish's foot: on the plate's well, the scrap dish's
	-- floor); an area spot (Spots.AREA) at the hand's point clamped into its Size
	function world.landing(spot: any, at: any): any
		local pivot = spot.pivot
		local lift = Spots.raise(spot.kind, heights)
		if lift ~= nil then
			return pivot * CFrame.new(0, lift, 0)
		end
		if not isType(at, "Vector3") or Spots.AREA[spot.kind] ~= true then
			return pivot
		end
		local rel = pivot:PointToObjectSpace(at)
		local hx, hz = spot.size3.X / 2, spot.size3.Z / 2
		return pivot * CFrame.new(math.clamp(rel.X, -hx, hx), 0, math.clamp(rel.Z, -hz, hz))
	end

	-- what a lay of this Hand.ITEM kind becomes (ToolRules.laysAs: a spoonful is a morsel), for EatHeldModel to build the
	-- item at the chopsticks' tips: its recipe and attributes (EatHandWorld.laidAttrs on the lay names), no spot
	function world.laidOf(kind: string, from: LaySource): (string?, { [string]: any }?)
		return EatHandWorld.laidAttrs(m.ToolRules.laysAs(kind), from, "", layNames)
	end

	function world.holdTool(char: Inst, source: Inst, utensil: string, kind: string): Inst?
		return world.holdFood(char, source, utensil, kind)
	end

	function world.holdCarried(char: Inst, entry: Inst, utensil: string, kind: string): Inst?
		local model = world.holdFood(char, entry, utensil, kind)
		if model == nil then
			return nil
		end
		world.holders[entry] = char
		TableItems.set(entry, { [A.Held] = true })
		return model
	end

	function world.mintPiece(char: Inst, key: string, piece: any): Inst?
		local plane = Tables.plane(key)
		local folder = if plane ~= nil then tablesFolder(key) else nil
		if folder == nil then
			warnOnce("mintFolder" .. key, "no table folder or grill plane at " .. key .. "; the lifted piece goes back")
			return nil
		end
		local attrs = Grill.encode(piece)
		attrs[A.FoodKind], attrs[A.FoodItem], attrs[A.Seed] = V.Piece, piece.cut, piece.id
		local entry = TableItems.add(folder, RECIPE.Piece, plane, attrs)
		local inHand = world.holdWhole(char, entry, Hand.UTENSIL.Chopsticks, Hand.ITEM.Piece)
		if inHand == nil then
			-- no held copy (no hand, or the copy failed): the entry goes, so nothing frozen lies at the grill's centre
			warnOnce(
				"mintHold" .. key,
				"the held copy of a lifted " .. tostring(piece.cut) .. " at " .. key .. " failed; it goes back"
			)
			TableItems.remove(entry)
		end
		return inHand
	end

	function world.pieceOf(entry: Inst): any
		return Grill.decode(entry:GetAttributes())
	end

	function world.classOf(entry: Inst): string?
		local class = entry:GetAttribute(A.Class)
		return if type(class) == "string" then class else nil
	end

	-- to its landing on the spot; an entry of another key's Tables folder goes to Tables/<key> with it
	function world.moveEntry(key: string, entry: Inst, at: any, spotId: string)
		local group, surface = groupOf(key)
		TableItems.set(entry, {
			[A.Pivot] = at,
			[SA.Spot] = spotId,
			[surfaceAttr] = surface or TableItems.NONE,
		})
		local f = entry.Parent
		local root = if f ~= nil then f.Parent else nil
		if f == nil or f.Name == group or root == nil or root.Name ~= V.TablesFolder then
			return
		end
		local home = tablesFolder(key)
		if home == nil or home:FindFirstChild(entry.Name) ~= nil then
			warn("EatHandWorld: " .. entry.Name .. " can't move to Tables/" .. key .. "; it stays under " .. f.Name)
			return
		end
		entry.Parent = home
	end

	function world.settingKey(entry: Inst): string?
		local f = entry.Parent
		local root = if f ~= nil then f.Parent else nil
		return if root ~= nil and root.Name == Kit.Food.Table.SettingsFolder then f.Name else nil
	end

	function world.layEntry(key: string, kind: string, source: Inst, at: any, spotId: string): Inst?
		local from = { item = world.item(source), food = source:GetAttribute(A.Food), recipe = world.recipeOf(source) }
		local recipe, attrs = EatHandWorld.laidAttrs(kind, from, spotId, layNames)
		local f, surface = tablesFolder(key)
		if recipe == nil or attrs == nil or f == nil then
			warn("EatHandWorld: nothing to lay a " .. kind .. " as at " .. key)
			return nil
		end
		attrs[surfaceAttr] = surface
		return TableItems.add(f, recipe, at, attrs)
	end

	function world.setHand(char: Inst, utensil: string?, from: string?)
		char:SetAttribute(Hand.ATTR.Utensil, if utensil ~= nil then utensil else Hand.UTENSIL.Chopsticks)
		char:SetAttribute(Hand.ATTR.HeldFrom, from)
	end

	function world.scissorsOut(char: Inst): boolean
		local tool = char:FindFirstChildOfClass(CLASS.Tool)
		return tool ~= nil and tool:GetAttribute(gearAttr) == scissorsGear
	end

	function world.positionOf(at: any): any
		return if isType(at, "CFrame") then at.Position else at
	end

	function world.distanceTo(char: Inst, at: any): number?
		local root = if char ~= nil then char.PrimaryPart or char:FindFirstChild(EatNames.RIG.Root) else nil
		local p = if at ~= nil then world.positionOf(at) else nil
		return if root ~= nil and p ~= nil then (root.Position - p).Magnitude else nil
	end
end

return table.freeze(EatHandWorld)
