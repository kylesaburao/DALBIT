--!strict
-- Offline tests for the Sky Garden ceiling glow's recolour queue (the pure module studio/context/SkyCeilingQueue.luau):
-- first in, first out with every item out exactly once, through a drained front that Luau resizes (b1's probe for
-- F13-04: 1024 queued, 600 drained, then more pushed), through the glow's per-frame batches, and from empty. Run from
-- the repo root:
--     luau studio/context/tests/skyceilingqueue.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Queue = require("../SkyCeilingQueue")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

-- pops until empty, checking each item is the next of first..last
local function drainInOrder(q: Queue.Queue<number>, first: number, last: number)
	local want = first
	local item = Queue.pop(q)
	while item ~= nil do
		assert(item == want, string.format("popped %d, expected %d", item, want))
		want += 1
		item = Queue.pop(q)
	end
	assert(want == last + 1, string.format("drained up to %d, expected through %d", want - 1, last))
end

test("an empty queue pops nil", function()
	local q = Queue.new()
	assert(Queue.pop(q) == nil, "a new queue is empty")
	Queue.push(q, 1)
	assert(Queue.pop(q) == 1 and Queue.pop(q) == nil, "one in, one out, then empty")
end)

test("b1's probe: 1024 pushed, 600 popped, more pushed, then drained: every item once, in order", function()
	local q = Queue.new()
	for i = 1, 1024 do
		Queue.push(q, i)
	end
	for i = 1, 600 do
		assert(Queue.pop(q) == i, "the first 600 come out in order")
	end
	for i = 1025, 2048 do
		Queue.push(q, i)
	end
	drainInOrder(q, 601, 2048)
end)

test("the glow's frames: a batch popped each frame while more stream in, every item once, in order", function()
	local q = Queue.new()
	local OUT_PER_FRAME, FRAMES, IN_PER_FRAME = 211, 40, 257 -- in faster than out, so a backlog builds
	local pushed, want = 0, 1
	for _ = 1, FRAMES do
		for _ = 1, IN_PER_FRAME do
			pushed += 1
			Queue.push(q, pushed)
		end
		for _ = 1, OUT_PER_FRAME do
			local item = Queue.pop(q)
			if item == nil then
				break
			end
			assert(item == want, string.format("popped %d, expected %d", item, want))
			want += 1
		end
	end
	drainInOrder(q, want, pushed)
end)

test("a drained queue starts over at its front", function()
	local q = Queue.new()
	for i = 1, 10 do
		Queue.push(q, i)
	end
	drainInOrder(q, 1, 10)
	assert(q.head == 1 and q.tail == 0, "head and tail back to the start")
	Queue.push(q, 11)
	assert(q.items[1] == 11, "the next push lands at the front")
	drainInOrder(q, 11, 11)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skyceilingqueue: " .. table.concat(failed, ", "))
end
