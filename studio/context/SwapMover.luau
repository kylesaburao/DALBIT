--!strict
-- Moves a large tree in or out of the place in bounded writes (brief 47): the one mover behind SeoulBuild.swap and
-- Build5o.swap, for any kind. Run in Edit through execute_luau; nothing requires it at server start and nothing runs at
-- require time. The caller names the limit, the parts one write and one stretch between yields may carry.
--   SwapMover.pacer(limit) -> Pace: what a swap passes to each run, so a stretch's count spans every tree of that swap.
--   SwapMover.plan(root, limit) -> Move: scans root, once, and decides every write. It moves nothing. An instance holding
--     at most the limit moves whole, of any class and whatever it holds; one over it is split, moving with none of its
--     children, and each child then answers the same rule. So each piece leaves its parent at most once and comes back
--     once, at any depth. The scan yields every limit instances.
--   SwapMover.run(move, parent, pace): carries out a move, and a move can run again while the tree keeps its shape. The
--     pieces leave deepest first, the emptied root goes to parent (nil: out of the DataModel), and the pieces return top
--     down. The result is the same tree with the same names; a Model it splits keeps its PrimaryPart.
-- Nothing runs long without a yield (docs/ops/studio-mcp.md "Long runs must yield"). A write into or out of the DataModel
-- yields first with task.wait() if it would take the stretch since the last yield past the limit, where a write counts its
-- parts and at least 1, so a stretch holds at most the limit in parts and in writes. Taking apart or rejoining a tree
-- outside the DataModel touches no live world, so it doesn't wait.
-- ModuleScript at ServerStorage.DalbitContext.SwapMover. Mirror of studio/context/SwapMover.luau in the project folder.
-- Tests: studio/context/tests/seoul_swap.luau and seoul_build5o.luau.

-- The call made before each paced write, with the parts it carries.
export type Pace = (parts: number) -> ()

-- One write of a split tree: inst goes to parent carrying parts parts.
type Step = {
	inst: Instance,
	parent: Instance,
	parts: number,
}

-- A tree's writes. rootParts is what the root's own write carries; steps lists the pieces outside the root, each piece's
-- step before its children's; primaries are the split Models' PrimaryParts.
export type Move = {
	root: Instance,
	rootParts: number,
	steps: { Step },
	primaries: { [Model]: BasePart },
}

local SwapMover = {}

local function ownParts(inst: Instance): number
	return if inst:IsA("BasePart") then 1 else 0
end

-- A function that yields once per every calls.
local function yieldEvery(every: number): () -> ()
	local seen = 0
	return function()
		seen += 1
		if seen >= every then
			seen = 0
			task.wait()
		end
	end
end

-- The parts each instance under root would carry (itself and its descendants); an instance holding none has no entry.
local function partCounts(root: Instance, breathe: () -> ()): { [Instance]: number }
	local counts: { [Instance]: number } = { [root] = ownParts(root) }
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			local at: Instance? = d
			while at ~= nil and at ~= root do
				counts[at] = (counts[at] or 0) + 1
				at = at.Parent
			end
			counts[root] += 1
		end
		breathe()
	end
	return counts
end

-- Appends the steps of inst's children, inst being over limit.
local function splitInto(move: Move, inst: Instance, counts: { [Instance]: number }, limit: number, breathe: () -> ())
	if inst:IsA("Model") and inst.PrimaryPart ~= nil then
		move.primaries[inst] = inst.PrimaryPart
	end
	for _, child in inst:GetChildren() do
		local parts = counts[child] or 0
		local whole = parts <= limit
		table.insert(move.steps, { inst = child, parent = inst, parts = if whole then parts else ownParts(child) })
		if not whole then
			splitInto(move, child, counts, limit, breathe)
		end
		breathe()
	end
end

function SwapMover.plan(root: Instance, limit: number): Move
	local breathe = yieldEvery(limit)
	local counts = partCounts(root, breathe)
	local whole = counts[root] <= limit
	local move: Move =
		{ root = root, rootParts = if whole then counts[root] else ownParts(root), steps = {}, primaries = {} }
	if not whole then
		splitInto(move, root, counts, limit, breathe)
	end
	return move
end

function SwapMover.pacer(limit: number): Pace
	local moved = 0
	return function(parts: number)
		local weight = math.max(parts, 1)
		if moved + weight > limit then
			task.wait()
			moved = 0
		end
		moved += weight
	end
end

function SwapMover.run(move: Move, parent: Instance?, pace: Pace)
	local leaves = move.root:IsDescendantOf(game)
	local enters = parent ~= nil and parent:IsDescendantOf(game)
	local steps = move.steps
	for i = #steps, 1, -1 do
		local step = steps[i]
		if leaves then
			pace(step.parts)
		end
		step.inst.Parent = nil
	end
	if leaves or enters then
		pace(move.rootParts)
	end
	move.root.Parent = parent
	for _, step in steps do
		if enters then
			pace(step.parts)
		end
		step.inst.Parent = step.parent
	end
	for model, primary in move.primaries do
		model.PrimaryPart = primary
	end
end

return table.freeze(SwapMover)
