--!strict
-- The game's side of the drinks (part of Eat; brief 31 B1): the Roblox glue EatDrinks' optional world functions name,
-- added to EatWorld's world, as EatHeldModel adds the held model. Nothing here decides a rule; PourRules and EatDrinks
-- do.
--
--   EatDrinkWorld.install(world, m, serverFolder)   m is EatWorld.new's (V, A, Kit, Tables, Grill, TableItems) with
--       shared (ReplicatedStorage.DalbitFood); serverFolder is ServerStorage.<Kit.Food.Eat.ServerFolder>. Adds:
--     delay, warn                 task.delay and warn
--     setPouring(char, ref?)      Hand.ATTR.Pouring on the character
--     setItem(entry, item)        the entry's FoodItem (a somaek; the clients rebuild it)
--     keyOf, refOf, ref           an entry's table folder, its Hand.ref, Hand.ref itself (an entry's spot, spotOf, is
--                                 EatFoodWorld's)
--     laySpill(glass, char) -> entry?, key?   a Kit.Food.Pour.SpillRecipe entry where the glass stands, at its table (key
--                                 its folder's); a glass not on a table (carried as a tool, brief 37) spills at the
--                                 holder's feet (spillAt); clearSpill(entry) removes it
--     spillAt(at) -> entry?, key?  a spill entry at that world point: at the table there (DropPlace.tableAt), keyed by
--                                 it, else in Tables/<Kit.Food.Tools.LooseSpillKey> with no key, cleared after
--                                 Kit.Food.Tools.DropSeconds (answer 133)
--     douse(key) -> boolean       Grill.douse on the table's Grill record (Tables.grillOf)
--     drink(char, info) -> boolean, chaser(char)   C5: fire the BindableEvents Kit.Food.Tipsy.DrinkEvent and
--                                 ChaserEvent in serverFolder (made here); the drink weighed by Tipsy.shotsFor
--                                 (ReplicatedStorage.DalbitPlayer.Tipsy, Kit.Food.Tipsy) and fired only when alcoholic
-- postJob, noteSpill and stewWater are other owners' (Eat.drinkHooks). Without the Tipsy module or Kit.Food.Tipsy.Shots
-- the drink hook stays unset, and EatDrinks warns.
local DropPlace = require("./DropPlace")
local EatDrinks = require("./EatDrinks")
local PourRules = require("./PourRules")

local MODULE = PourRules.MODULE

-- the modules found by MODULE's names, typed from their files (types only, never run from here)
type Tipsy = typeof(require("../../ReplicatedStorage/DalbitPlayer/Tipsy"))
type Hand = typeof(require("../../ReplicatedStorage/DalbitFood/Hand"))
type Spots = typeof(require("../../ReplicatedStorage/DalbitFood/Spots"))
type DropRules = typeof(require("../../ReplicatedStorage/DalbitFood/DropRules"))
type DrinkInfo = EatDrinks.DrinkInfo

type Diner = any -- a character Model
type Entry = any -- a TableItems entry
type Inst = any -- any other Instance

local EatDrinkWorld = {}

local CFRAME = "CFrame" -- typeof a Pivot
local BASE_PART = "BasePart" -- the class a character's root is

-- the BindableEvent `name` in folder, made when missing
local function event(folder: Inst, name: string): Inst
	local e = folder:FindFirstChild(name)
	if e == nil then
		e = Instance.new("BindableEvent")
		e.Name = name
		e.Parent = folder
	end
	return e
end

-- C5's events: the drink weighed by Tipsy and fired only when it counts shots; the chaser as it comes
local function installTipsy(world: any, m: any, serverFolder: Inst)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local rules = m.Kit.Food.Tipsy
	local drinkEvent = event(serverFolder, rules.DrinkEvent)
	local chaserEvent = event(serverFolder, rules.ChaserEvent)
	function world.chaser(char: Diner)
		chaserEvent:Fire(char)
	end
	local folder = ReplicatedStorage:FindFirstChild(MODULE.Player)
	local module = if folder ~= nil then folder:FindFirstChild(MODULE.Tipsy) else nil
	if module == nil or rules.Shots == nil then
		warn("EatDrinkWorld: no Tipsy module or Kit.Food.Tipsy.Shots: drinks do not reach the tipsy tracker")
		return
	end
	local Tipsy = require(module) :: Tipsy
	function world.drink(char: Diner, info: DrinkInfo): boolean
		local shots = Tipsy.shotsFor(rules, info.item, info.servings)
		if shots <= 0 then
			return false
		end
		drinkEvent:Fire(char, { kind = info.kind, shots = shots, at = info.at, drink = info.drink })
		return true
	end
end

function EatDrinkWorld.install(world: any, m: any, serverFolder: Inst)
	local A, Kit, Tables, Grill, TableItems = m.A, m.Kit, m.Tables, m.Grill, m.TableItems
	local P = Kit.Food.Pour
	local Hand = require(m.shared:WaitForChild(MODULE.Hand)) :: Hand
	local Spots = require(m.shared:WaitForChild(MODULE.Spots)) :: Spots
	local DropRulesM = require(m.shared:WaitForChild(MODULE.DropRules)) :: DropRules
	local place = DropPlace.new({ Kit = Kit, DropRules = DropRulesM, Spots = Spots })
	local T, E = Kit.Food.Tools, Kit.Food.Eat

	world.delay = function(seconds: number, fn: () -> ())
		task.delay(seconds, fn)
	end
	world.warn = warn
	function world.setPouring(char: Diner, ref: string?)
		char:SetAttribute(Hand.ATTR.Pouring, ref)
	end
	function world.setItem(entry: Entry, item: string)
		TableItems.set(entry, { [A.FoodItem] = item })
	end
	function world.keyOf(entry: Entry): string?
		local folder = entry.Parent
		return if folder ~= nil then folder.Name else nil
	end
	function world.refOf(entry: Entry): string?
		local key = world.keyOf(entry)
		return if key ~= nil then Hand.ref(key, entry.Name) else nil
	end
	world.ref = Hand.ref
	function world.clearSpill(spill: Entry)
		if spill.Parent ~= nil then
			TableItems.remove(spill)
		end
	end
	function world.spillAt(at: Vector3): (Entry?, string?)
		local key = place.tableAt(at)
		local tablesFolder = world.tablesFolder
		local folder = if tablesFolder ~= nil then tablesFolder(if key ~= nil then key else T.LooseSpillKey) else nil
		if folder == nil then
			warn("EatDrinkWorld: no Tables folder for a spill: it shows nothing")
			return nil, nil
		end
		local spill = TableItems.add(folder, P.SpillRecipe, CFrame.new(at), { [A.FoodKind] = P.SpillKind })
		if key == nil then
			task.delay(T.DropSeconds, function()
				world.clearSpill(spill)
			end)
		end
		return spill, key
	end
	-- whether the glass lies in a table's folder (Tables/<key> or Settings/<key>), held or not
	local function onTable(glass: Entry): boolean
		local folder = glass.Parent
		local root = if folder ~= nil then folder.Parent else nil
		return root ~= nil and (root.Name == E.TablesFolder or root.Name == Kit.Food.Table.SettingsFolder)
	end
	function world.laySpill(glass: Entry, char: Diner): (Entry?, string?)
		if not onTable(glass) then
			local found = if char ~= nil then char:FindFirstChild(Kit.Food.Hand.Root) else nil
			local feet = if found ~= nil and found:IsA(BASE_PART) then place.ground(found.Position, { char }) else nil
			if feet == nil then
				return nil, nil
			end
			return world.spillAt(feet)
		end
		local folder, pivot = glass.Parent, glass:GetAttribute(A.Pivot)
		if typeof(pivot) ~= CFRAME then
			return nil, nil
		end
		local spill = TableItems.add(folder, P.SpillRecipe, pivot, {
			[A.FoodKind] = P.SpillKind,
			[Spots.ATTR.Spot] = glass:GetAttribute(Spots.ATTR.Spot),
		})
		return spill, folder.Name
	end
	function world.douse(key: string): boolean
		local grill = Tables.grillOf(key)
		return grill ~= nil and Grill.douse(grill, world.now())
	end
	installTipsy(world, m, serverFolder)
end

return EatDrinkWorld
