--!strict
-- ToolActs owns one recovery queue per ToolStore. A lost Tool never consumes its entry.
-- Respawn and hand repair share one delayed retry per owner, character and Backpack.
-- A removed entry, replaced generation or departing owner invalidates pending work.
-- Run the pure tests in tests/tool_reissue.luau.
local ToolStore = require("./ToolStore")

type Carried = ToolStore.Carried
type Batch = { char: any, backpack: any, failed: { [Carried]: boolean } }
export type World = {
	characterOf: (owner: any) -> any?,
	backpackOf: (owner: any) -> any?,
	currentTool: (owner: any, tool: any) -> boolean,
	dropTool: (tool: any) -> (),
	retryTool: (callback: () -> ()) -> (),
}
export type Recovery = {
	repair: (item: Carried) -> (),
	reissue: (owner: any) -> (),
	forget: (owner: any) -> (),
}

local ToolReissue = {}

function ToolReissue.new(
	world: World,
	store: ToolStore.Store,
	make: (item: Carried) -> any?,
	sync: (item: Carried) -> (),
	warnOnce: (key: string, message: string) -> ()
): Recovery
	local pending: { [any]: Batch } = {}

	local function restore(item: Carried): boolean
		local owner = item.owner
		if item.entry.Parent == nil or store.byEntry(owner, item.entry) ~= item then
			return true
		end
		local tool = item.tool
		if tool ~= nil and not world.currentTool(owner, tool) then
			item.tool = nil
			world.dropTool(tool)
		end
		if item.tool == nil then
			item.tool = make(item)
		end
		if item.tool == nil then
			return false
		end
		sync(item)
		return true
	end

	local function retry(owner: any, batch: Batch)
		if pending[owner] ~= batch then
			return
		end
		pending[owner] = nil
		if world.characterOf(owner) ~= batch.char or world.backpackOf(owner) ~= batch.backpack then
			return
		end
		for item in batch.failed do
			if not restore(item) then
				warnOnce("retryTool", "Tool retry failed for " .. item.kind .. ": entry retained until reissue")
			end
		end
	end

	local function repair(item: Carried)
		local owner = item.owner
		local char, backpack = world.characterOf(owner), world.backpackOf(owner)
		local batch: Batch? = pending[owner]
		if batch ~= nil and (batch.char ~= char or batch.backpack ~= backpack) then
			pending[owner] = nil
			batch = nil
		end
		if batch ~= nil and batch.failed[item] == true then
			return
		end
		if restore(item) then
			return
		end
		warnOnce("reissue", "no Tool for " .. item.kind .. ": entry retained for retry")
		if char == nil or backpack == nil then
			return
		end
		if batch ~= nil then
			batch.failed[item] = true
			return
		end
		local fresh: Batch = { char = char, backpack = backpack, failed = { [item] = true } }
		pending[owner] = fresh
		world.retryTool(function()
			retry(owner, fresh)
		end)
	end

	return {
		repair = repair,
		reissue = function(owner: any)
			for _, item in store.list(owner) do
				repair(item)
			end
		end,
		forget = function(owner: any)
			pending[owner] = nil
		end,
	}
end

return table.freeze(ToolReissue)
