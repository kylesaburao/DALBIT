--!strict
-- The Sky Garden ceiling glow's recolour queue (SkyCeilingGlow.client.luau): first in, first out, with an explicit head
-- and tail index. Never the length operator: once the front has been popped to nil, `#items` has no reliable value
-- after Luau resizes the table, so a length-based queue can put new items behind its head or drop items still waiting.
-- When the last item is popped, head and tail go back to the start in place (no new table).
-- It holds whatever it is given, duplicates included: the caller keeps its own record of what is waiting.
-- Pure Luau, no Roblox API; tested offline by studio/context/tests/skyceilingqueue.luau.
-- ModuleScript at ServerStorage.DalbitContext.SkyCeilingQueue; nothing in the place clones it yet; it stays
-- for the park's glow, where it sits beside the glow, which finds it by Kit.SkyArt.QueueModule. Mirror of studio/context/SkyCeilingQueue.luau in the
-- project folder.

-- items[head..tail] wait, in order; empty when head > tail
export type Queue<T> = {
	items: { [number]: T },
	head: number,
	tail: number,
}

local SkyCeilingQueue = {}

function SkyCeilingQueue.new<T>(): Queue<T>
	return { items = {}, head = 1, tail = 0 }
end

-- adds item at the back
function SkyCeilingQueue.push<T>(q: Queue<T>, item: T)
	q.tail += 1
	q.items[q.tail] = item
end

-- takes the front item, or nil when the queue is empty
function SkyCeilingQueue.pop<T>(q: Queue<T>): T?
	if q.head > q.tail then
		return nil
	end
	local item = q.items[q.head]
	q.items[q.head] = nil
	q.head += 1
	if q.head > q.tail then
		q.head, q.tail = 1, 0
	end
	return item
end

return table.freeze(SkyCeilingQueue)
