--!strict
-- The carried food and drink tools (brief 37): each player's carried items, in the order they were taken, and the one a
-- dance or emote put away (answers 22, 87). Pure Luau, no Roblox API: a record holds the carried entry and the Tool
-- made for it as plain values, so the offline tests drive it. Gear (glowsticks) is never here, so the count is the food
-- and drink tools alone (answer 16).
-- State: this module owns each owner's list of Carried records and its stowed id. ToolActs (through ToolHold) is the one
-- writer; ToolServer reads it.
--
--   ToolStore.new() -> Store
--   store.add(owner, carried)              a carried item after the rest
--   store.remove(owner, carried) -> boolean   it leaves (eaten, put back, folded, gone); false when it wasn't there
--   store.byEntry(owner, entry) -> Carried?   the record whose carried entry that is
--   store.byTool(owner, tool) -> Carried?     the record whose Tool that is
--   store.list(owner) -> { Carried }          a copy of the owner's records, oldest first
--   store.count(owner) -> number              how many the owner carries (ToolRules.mayTake's count)
--   store.stowed(owner) -> Carried? / store.setStowed(owner, carried?)   the food tool a dance or emote put away
--   store.forget(owner) -> { Carried }        every record of a leaving owner, removed and returned
-- Types: Carried, Store.
-- ModuleScript at ServerScriptService.DalbitFood.ToolStore. Mirror of
-- studio/services/ServerScriptService/DalbitFood/ToolStore.luau.

local FoodState = require("./FoodState")
export type Origin = FoodState.Origin
local ToolStore = {}

-- a Player (or a test's stand-in)
type Owner = any
-- a TableItems entry in the owner's carried folder (or a test's stand-in)
type Entry = any

-- one carried item: its owner, its carried entry, its Hand.ITEM kind, the utensil it rides on (nil: the item's own copy,
-- a glass or a whole piece), the original diner's meal identity, the Tool made for it (nil between a
-- respawn and its reissue), and a builder for a look no recipe makes (the tower's coupe, Eat.give)
export type Carried = {
	owner: Owner,
	entry: Entry,
	kind: string,
	utensil: string?,
	origin: Origin?,
	tool: any?,
	build: (() -> any?)?,
}

export type Store = {
	add: (owner: Owner, carried: Carried) -> (),
	remove: (owner: Owner, carried: Carried) -> boolean,
	byEntry: (owner: Owner, entry: Entry) -> Carried?,
	byTool: (owner: Owner, tool: any) -> Carried?,
	list: (owner: Owner) -> { Carried },
	count: (owner: Owner) -> number,
	stowed: (owner: Owner) -> Carried?,
	setStowed: (owner: Owner, carried: Carried?) -> (),
	forget: (owner: Owner) -> { Carried },
}

-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })

function ToolStore.new(): Store
	local lists: { [Owner]: { Carried } } = {}
	local stowedOf: { [Owner]: Carried? } = {}
	setmetatable(lists, WEAK) -- weak-keyed, so a gone owner drops out
	setmetatable(stowedOf, WEAK)

	local function listOf(owner: Owner): { Carried }
		local l = lists[owner]
		if l == nil then
			l = {}
			lists[owner] = l
		end
		return l
	end

	local function find(owner: Owner, match: (Carried) -> boolean): Carried?
		local l = lists[owner]
		if l == nil then
			return nil
		end
		for _, c in l do
			if match(c) then
				return c
			end
		end
		return nil
	end

	return {
		add = function(owner: Owner, carried: Carried)
			table.insert(listOf(owner), carried)
		end,
		remove = function(owner: Owner, carried: Carried): boolean
			local l = lists[owner]
			local i = if l ~= nil then table.find(l, carried) else nil
			if l == nil or i == nil then
				return false
			end
			table.remove(l, i)
			if stowedOf[owner] == carried then
				stowedOf[owner] = nil
			end
			return true
		end,
		byEntry = function(owner: Owner, entry: Entry): Carried?
			return find(owner, function(c: Carried): boolean
				return c.entry == entry
			end)
		end,
		byTool = function(owner: Owner, tool: any): Carried?
			return find(owner, function(c: Carried): boolean
				return c.tool ~= nil and c.tool == tool
			end)
		end,
		list = function(owner: Owner): { Carried }
			local l = lists[owner]
			return if l ~= nil then table.clone(l) else {}
		end,
		count = function(owner: Owner): number
			local l = lists[owner]
			return if l ~= nil then #l else 0
		end,
		stowed = function(owner: Owner): Carried?
			return stowedOf[owner]
		end,
		setStowed = function(owner: Owner, carried: Carried?)
			stowedOf[owner] = carried
		end,
		forget = function(owner: Owner): { Carried }
			local l = lists[owner]
			lists[owner], stowedOf[owner] = nil, nil
			return if l ~= nil then l else {}
		end,
	}
end

return table.freeze(ToolStore)
