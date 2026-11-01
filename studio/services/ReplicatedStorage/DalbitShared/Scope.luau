--!strict
-- Scope: one lifetime's cleanup (docs/ops/rules.md "Connection lifetimes"), a small Janitor-style helper. Whatever a
-- lifetime makes (a connection, an Instance, a function to run) is added to its scope, and clean() undoes all of it
-- once, newest first. Pure Luau with no Roblox API: an item is anything with Disconnect or Destroy, or a function, so
-- the offline tests drive it with plain tables.
--
--   Scope.new() -> Scope
--   scope:add(item) -> item          the item back, so `local c = scope:add(signal:Connect(fn))` reads in one line
--   scope:clean()                    disconnects, destroys and runs every item, newest first; the scope stays usable
--   scope:size() -> number           the items held
-- Types: Item (anything with Disconnect or Destroy, or a function), Scope.
-- Shared (docs/ops/rules.md "Architecture patterns" P8): every system's lifetimes (an NPC, a table, a HUD, a session)
-- use it. Owner: b6. Offline test: tests/scope.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.Scope. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/Scope.luau.

local Scope = {}
Scope.__index = Scope

export type Item = any
export type Scope = typeof(setmetatable({} :: { items: { Item } }, Scope))

function Scope.new(): Scope
	return setmetatable({ items = {} }, Scope)
end

function Scope.add<T>(self: Scope, item: T): T
	table.insert(self.items, item)
	return item
end

-- the typeof of a Roblox connection and an Instance (indexing a member an Instance lacks throws, so those are told by
-- their type, and only plain tables are looked into)
local CONNECTION, INSTANCE = "RBXScriptConnection", "Instance"

local function release(item: Item)
	local kind = typeof(item)
	if kind == "function" then
		item()
		return
	elseif kind == CONNECTION then
		item:Disconnect()
		return
	elseif kind == INSTANCE then
		item:Destroy()
		return
	elseif kind ~= "table" then
		warn("Scope: a " .. kind .. " can't be released")
		return
	end
	local disconnect = item.Disconnect
	if disconnect ~= nil then
		disconnect(item)
		return
	end
	local destroy = item.Destroy
	if destroy ~= nil then
		destroy(item)
		return
	end
	warn("Scope: an item with no Disconnect or Destroy was not released")
end

function Scope.clean(self: Scope)
	local items = self.items
	self.items = {}
	for i = #items, 1, -1 do
		release(items[i])
	end
end

function Scope.size(self: Scope): number
	return #self.items
end

return Scope
