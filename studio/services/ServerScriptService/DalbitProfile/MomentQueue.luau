--!strict
-- MomentQueue: the bought moments waiting for the server's one slot, as plain values. Pure Luau with no Roblox API;
-- Moments drives it and the offline test (tests/moments.luau) checks it. One moment runs at a time: the first added
-- starts when the slot is free, the rest wait in the order they were added. A purchase is never refused here, so the
-- list can grow past `max`; `max` only decides isFull, which the pre-prompt check and the published state read.
--   MomentQueue.new(max) -> Queue
--   queue.add(entry) -> boolean      false for an active or completed entry.purchaseId (a moment is never queued twice,
--                                    even after it has run); free moments carry no purchaseId
--   queue.startNext() -> Entry?      moves the first waiting moment into the slot and returns it; nil while the slot
--                                    is taken or nothing waits
--   queue.running() -> Entry?        the moment in the slot
--   queue.finish(done) -> Entry?     releases failed purchase ids for recovery; successful ones stay deduplicated
--   queue.size() -> number           the running moment and the waiting ones
--   queue.isFull() -> boolean        size() >= max
--   queue.waiting() -> { Entry }     a copy of the waiting list, in order
-- Types: Entry, Queue. Owner: Moments. Offline test: tests/moments.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.MomentQueue. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/MomentQueue.luau in the project folder.
local MomentQueue = {}

export type Entry = {
	kind: string,
	userId: number,
	name: string,
	purchaseId: string?,
	free: boolean,
}
export type Queue = {
	add: (entry: Entry) -> boolean,
	startNext: () -> Entry?,
	running: () -> Entry?,
	finish: (done: boolean) -> Entry?,
	size: () -> number,
	isFull: () -> boolean,
	waiting: () -> { Entry },
}

function MomentQueue.new(max: number): Queue
	local waiting: { Entry } = {}
	local running: Entry? = nil
	local seen: { [string]: boolean } = {}

	local function size(): number
		return #waiting + (if running ~= nil then 1 else 0)
	end

	return {
		add = function(entry: Entry): boolean
			local id = entry.purchaseId
			if id ~= nil then
				if seen[id] ~= nil then
					return false
				end
				seen[id] = true
			end
			table.insert(waiting, entry)
			return true
		end,
		startNext = function(): Entry?
			if running ~= nil or #waiting == 0 then
				return nil
			end
			running = table.remove(waiting, 1)
			return running
		end,
		running = function(): Entry?
			return running
		end,
		finish = function(success: boolean): Entry?
			local done = running
			if not success and done ~= nil and done.purchaseId ~= nil then
				seen[done.purchaseId] = nil
			end
			running = nil
			return done
		end,
		size = size,
		isFull = function(): boolean
			return size() >= max
		end,
		waiting = function(): { Entry }
			return table.clone(waiting)
		end,
	}
end

return table.freeze(MomentQueue)
