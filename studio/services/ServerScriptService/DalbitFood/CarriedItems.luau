--!strict
-- The carried items' entries (brief 37 answers 3, 10, 19, 75, 77): each player's carried food and drinks as TableItems
-- entries in ServerStorage.<Kit.Food.Tools.CarriedFolder>/<UserId>, where no client sees them and no CHECK clears them.
-- The Roblox side of ToolActs' carry, mint, mintGiven and lay.
--   carry(owner, entry): a whole item's entry moves there (TableItems.rehome); a live setting's (Settings/<key>, which
-- Setting moves and clears) is copied there instead and its own stays hidden (Held) where it stands. Either way it is
-- no longer one of the servers' empties (Kit.Food.Tools.EmptyTag off).
--   mint(owner, kind, source, wrapped?): a morsel, side, wrap or spoonful made there as the hand lays one
-- (EatHandWorld.laidAttrs over ToolRules.laysAs: its dish's food, item and grill class), standing on no spot. A wrap
-- given its contents (wrapped, still there) also gets WrapOf, Sauce and WrapPerfect (WrapRules.wrapAttrs, brief 74 item
-- 5): each content read as a frozen grill piece (a side class's by its class, a meat's by its item; PERFECT by
-- BiteRules.grade) or as a laid item (Hand.ENTRY.Item, its item, grill class and banchan index), with its Sauce; a
-- content that gives no ingredient token is left out of WrapOf, warned.
--   mintGiven(owner, recipe, attrs): a drink handed over (Eat.give), made there with its attributes.
--   lay(entry, key, at, spotId): a carried entry onto a table: Tables/<key> (EatHandWorld's tablesFolder), its Pivot the
-- landing, its Spot the spot, held no more.
--   forget(owner): the player's folder and every entry in it go (leaving, answer 77).
--   depth (ToolActs.Depth, world.depth through ToolWorld): sauceAt(spot, at), the dipping dish's well under the world
-- point at (WrapRules.sauceAt along the Dip spot's pivot X, where SettingModels.dish puts the wells: -X Gireum, +X
-- Ssamjang); hot(entry, now), the entry's frozen grill piece hot at now and not blown cool (BiteRules.hotAt on its
-- hotUntil and CooledAt); heat(entry), a frozen piece's grade and heat's end as its Tool shows them (BiteRules.toolHeat),
-- nil, nil for any other entry.
--
--   CarriedItems.new(m) -> Items   m: { Kit, TableItems, Spots, Hand, ToolRules, tablesFolder (EatHandWorld's
--       world.tablesFolder) }
-- Values: Kit.Food.Tools (CarriedFolder, EmptyTag, SpotKeyAttribute), Kit.Food.Detail.Attr (Pivot, Held, FoodItem,
-- Class, Food), Kit.Food.Table (SettingsFolder, SideGrillClass), Kit.Food.Wraps.Ingredients, Kit.Food.Grill,
-- Kit.Food.Eat.Hot.Seconds, Kit.Food.Setting.Pieces.Dish.
-- ModuleScript at ServerScriptService.DalbitFood.CarriedItems. Mirror of
-- studio/services/ServerScriptService/DalbitFood/CarriedItems.luau.
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local EatHandWorld = require("./EatHandWorld")
local ToolActs = require("./ToolActs")
-- pure shared rules, run here
local BiteRules = require("../../ReplicatedStorage/DalbitFood/BiteRules")
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local Grill = require("../../ReplicatedStorage/DalbitFood/Grill")
local GrillPiece = require("../../ReplicatedStorage/DalbitFood/GrillPiece")
local WrapRules = require("../../ReplicatedStorage/DalbitFood/WrapRules")

type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type TableItemsT = typeof(require(game.ReplicatedStorage.DalbitFood.TableItems))
type SpotsT = typeof(require(game.ReplicatedStorage.DalbitFood.Spots))
type HandT = typeof(require(game.ReplicatedStorage.DalbitFood.Hand))
type ToolRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.ToolRules))

export type Deps = {
	Kit: KitT,
	TableItems: TableItemsT,
	Spots: SpotsT,
	Hand: HandT,
	ToolRules: ToolRulesT,
	tablesFolder: (key: string) -> Instance?,
}

export type Items = {
	carry: (owner: Player, entry: Instance) -> Instance?,
	mint: (owner: Player, kind: string, source: Instance, wrapped: { Instance }?) -> Instance?,
	mintGiven: (owner: Player, recipe: string, attrs: { [string]: any }) -> Instance?,
	lay: (entry: Instance, key: string, at: CFrame, spotId: string) -> boolean,
	forget: (owner: Player) -> (),
	depth: ToolActs.Depth,
}

local CarriedItems = {}

local FOLDER = "Folder" -- the class of the carried folders

function CarriedItems.new(m: Deps): Items
	local Kit, TableItems = m.Kit, m.TableItems
	local T, A = Kit.Food.Tools, Kit.Food.Detail.Attr
	local SA = m.Spots.ATTR
	local layNames: EatHandWorld.LayNames =
		{ A = A, spot = SA.Spot, item = m.Hand.ENTRY.Item, sideClass = Kit.Food.Table.SideGrillClass }
	-- what a carried copy of a setting's entry leaves behind: where it stood and that it was hidden
	local NOT_COPIED = table.freeze({ [A.Pivot] = true, [A.Held] = true, [SA.Spot] = true, [A.Recipe] = true })

	-- the folder of that name under parent, made when missing
	local function folder(parent: Instance, name: string): Instance
		local found = parent:FindFirstChild(name)
		if found ~= nil then
			return found
		end
		local made = Instance.new(FOLDER)
		made.Name = name
		made.Parent = parent
		return made
	end

	local function root(): Instance
		return folder(ServerStorage, T.CarriedFolder)
	end

	local function folderOf(owner: Player): Instance
		return folder(root(), tostring(owner.UserId))
	end

	local function untag(entry: Instance)
		if CollectionService:HasTag(entry, T.EmptyTag) then
			CollectionService:RemoveTag(entry, T.EmptyTag)
		end
		entry:SetAttribute(T.SpotKeyAttribute, nil)
	end

	local function isSetting(entry: Instance): boolean
		local f = entry.Parent
		local r = if f ~= nil then f.Parent else nil
		return r ~= nil and r.Name == Kit.Food.Table.SettingsFolder
	end

	local function carry(owner: Player, entry: Instance): Instance?
		if entry.Parent == nil then
			return nil
		end
		untag(entry)
		local mine = folderOf(owner)
		if not isSetting(entry) then
			if not TableItems.rehome(entry, mine) then
				return nil
			end
			TableItems.set(entry, { [SA.Spot] = TableItems.NONE, [A.Held] = TableItems.NONE })
			return entry
		end
		local attrs: { [string]: any } = {}
		for name, value in entry:GetAttributes() do
			if NOT_COPIED[name] ~= true then
				attrs[name] = value
			end
		end
		local recipe = entry:GetAttribute(A.Recipe)
		if type(recipe) ~= "string" then
			warn("CarriedItems: " .. entry:GetFullName() .. " has no recipe: it can't be carried")
			return nil
		end
		local copy = TableItems.add(mine, recipe, CFrame.identity, attrs)
		TableItems.set(entry, { [A.Held] = true })
		return copy
	end

	local Hand = m.Hand
	local ATTR = EatDepthNames.ATTR

	-- a frozen grill piece as BiteRules reads it (Grill.decode's sides as secs1 and secs2)
	local function bitePiece(piece: Grill.Piece): BiteRules.Piece
		return {
			class = piece.cls,
			secs1 = piece.secs[1],
			secs2 = piece.secs[2],
			frozen = piece.frozen,
			downAt = piece.downAt,
		}
	end
	local function frozenPiece(attrs: { [string]: any }): Grill.Piece?
		local piece = Grill.decode(attrs)
		return if piece ~= nil and piece.frozen then piece else nil
	end
	local function str(v: any): string?
		return if type(v) == "string" then v else nil
	end

	-- one wrap content as WrapRules reads it
	local function wrapItem(e: Instance): WrapRules.WrapItem
		local attrs = e:GetAttributes()
		local sauce = attrs[ATTR.Sauce]
		local dipped: EatDepthNames.Sauce? = if sauce == EatDepthNames.SAUCE.Gireum
				or sauce == EatDepthNames.SAUCE.Ssamjang
			then sauce
			else nil
		local piece = frozenPiece(attrs)
		if piece ~= nil then
			local class = Kit.Food.Grill.Classes[piece.cls]
			if class ~= nil and class.Kind == GrillPiece.KIND.Side then
				return { src = { kind = Hand.ITEM.Side, class = piece.cls }, sauce = dipped, perfect = false }
			end
			local grade = BiteRules.grade(bitePiece(piece), Kit.Food.Grill)
			return {
				src = { kind = Hand.ITEM.Piece, item = str(attrs[A.FoodItem]) or piece.cut },
				sauce = dipped,
				perfect = grade == EatDepthNames.GRADE.Perfect,
			}
		end
		local kind = str(attrs[Hand.ENTRY.Item]) or ""
		local food = attrs[A.Food]
		return {
			src = {
				kind = kind,
				item = str(attrs[A.FoodItem]),
				class = str(attrs[A.Class]),
				food = if type(food) == "number" then food else nil,
			},
			sauce = dipped,
			perfect = false,
		}
	end

	-- a minted wrap's WrapOf, Sauce and WrapPerfect from its contents
	local function writeWrap(entry: Instance, wrapped: { Instance })
		local items: { WrapRules.WrapItem } = {}
		for _, e in wrapped do
			table.insert(items, wrapItem(e))
		end
		local attrs, skipped = WrapRules.wrapAttrs(items, Kit.Food.Wraps.Ingredients)
		if skipped > 0 then
			warn("CarriedItems: " .. skipped .. " of a wrap's contents give no ingredient: left out of its WrapOf")
		end
		TableItems.set(entry, attrs)
	end

	local function mint(owner: Player, kind: string, source: Instance, wrapped: { Instance }?): Instance?
		local item, recipe = source:GetAttribute(A.FoodItem), source:GetAttribute(A.Recipe)
		local from: EatHandWorld.LaySource = {
			item = if type(item) == "string" then item else nil,
			food = source:GetAttribute(A.Food),
			recipe = if type(recipe) == "string" then recipe else nil,
		}
		local laid, attrs = EatHandWorld.laidAttrs(m.ToolRules.laysAs(kind), from, "", layNames)
		if laid == nil or attrs == nil then
			warn("CarriedItems: a " .. kind .. " has no carried form")
			return nil
		end
		attrs[SA.Spot] = nil
		local entry = TableItems.add(folderOf(owner), laid, CFrame.identity, attrs)
		if entry ~= nil and wrapped ~= nil then
			writeWrap(entry, wrapped)
		end
		return entry
	end

	local function mintGiven(owner: Player, recipe: string, attrs: { [string]: any }): Instance?
		return TableItems.add(folderOf(owner), recipe, CFrame.identity, attrs)
	end

	local function lay(entry: Instance, key: string, at: CFrame, spotId: string): boolean
		local home = m.tablesFolder(key)
		if home == nil or not TableItems.rehome(entry, home) then
			warn("CarriedItems: " .. entry.Name .. " can't be laid at " .. key .. ": it stays carried")
			return false
		end
		TableItems.set(entry, { [A.Pivot] = at, [SA.Spot] = spotId, [A.Held] = TableItems.NONE })
		return true
	end

	local function forget(owner: Player)
		local f = root():FindFirstChild(tostring(owner.UserId))
		if f ~= nil then
			f:Destroy()
		end
	end

	local depth: ToolActs.Depth = {
		sauceAt = function(spot: ToolActs.SpotInfo, at: any): EatDepthNames.Sauce?
			local pivot = spot.pivot
			if typeof(pivot) ~= "CFrame" or typeof(at) ~= "Vector3" then
				return nil
			end
			local along = (pivot :: CFrame):PointToObjectSpace(at :: Vector3).X
			return WrapRules.sauceAt(along, Kit.Food.Setting.Pieces.Dish)
		end,
		hot = function(entry: Instance, now: number): boolean
			local attrs = entry:GetAttributes()
			local piece = frozenPiece(attrs)
			local cooled = attrs[ATTR.CooledAt]
			local hotUntil = if piece ~= nil
				then BiteRules.hotUntil(bitePiece(piece), Kit.Food.Eat.Hot.Seconds)
				else nil
			return BiteRules.hotAt(hotUntil, if type(cooled) == "number" then cooled else nil, now)
		end,
		heat = function(entry: Instance): (EatDepthNames.Grade?, number?)
			local attrs = entry:GetAttributes()
			local piece = frozenPiece(attrs)
			local cooled = attrs[ATTR.CooledAt]
			return BiteRules.toolHeat(
				if piece ~= nil then bitePiece(piece) else nil,
				if type(cooled) == "number" then cooled else nil,
				Kit.Food.Grill,
				Kit.Food.Eat.Hot.Seconds
			)
		end,
	}

	return { carry = carry, mint = mint, mintGiven = mintGiven, lay = lay, forget = forget, depth = depth }
end

return table.freeze(CarriedItems)
