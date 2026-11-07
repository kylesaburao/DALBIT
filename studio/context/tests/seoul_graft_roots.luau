--!strict
-- SeoulGraft on the two non-Seoul sections (brief 47 step 7), with their real constructors on build_mock_test's mock
-- (seoul_graft_roots_lib.luau). For the ground district and the Sky Garden: two fresh builds of one tree are equal by
-- fingerprint and by Snapshot.rows, with 0 unknown classes, 0 gap units and 0 cross references; one chunk's parts changed in
-- the second build shows only that chunk; a graft with no stamp makes the live tree equal to the kit (fingerprint, rows,
-- Locked, part and light counts), touches no other chunk and writes nothing on the root's parent; a revert puts it back. It
-- also prints what a whole-root SwapMover move of each would take. The constructors warn nothing.
-- Run from the repo root:
--     python3 studio/context/tests/seoul_graft_roots.py
-- Prints PASS or FAIL per check, then "DONE ALL PASS"; errors on a failure.
local ctx, SRC = ...
local args = assert(loadstring(SRC))()
local L = assert(loadstring(args.lib, "seoul_graft_roots_lib"))()
L.install(ctx)

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local Tools = L.tools(ctx, args.tools)
local Snapshot, SeoulTree, SeoulGraft, SwapMover = Tools.Snapshot, Tools.SeoulTree, Tools.SeoulGraft, Tools.SwapMover
local sources = args.trees[1].sources
local storage = ctx.methods.GetService(ctx.env.game, "ServerStorage")
local MODEL = "Model"
local PART = "BasePart"
local MARK = 0.5
-- a stand-in sibling of the garden in its context
local SIBLING = "OwnTower"

local function partsOf(inst: any): { any }
	local out = {}
	for _, d in inst:GetDescendants() do
		if d:IsA(PART) then
			table.insert(out, d)
		end
	end
	return out
end

-- The first child by name under parent that is a Model with parts and at most cap of them: a chunk that moves as one unit.
local function chunkUnder(parent: any, cap: number): any
	local list = parent:GetChildren()
	table.sort(list, function(a: any, b: any): boolean
		return a.Name < b.Name
	end)
	for _, c in list do
		local n = #partsOf(c)
		if c:IsA(MODEL) and n > 0 and n <= cap and #parent:GetChildren() > 1 then
			return c
		end
	end
	error(`seoul_graft_roots: no chunk under {parent.Name}`)
end

local function sameMeasures(what: string, want: any, got: any)
	check(want.rows == got.rows, `{what}: Snapshot.rows equal`)
	check(want.parts == got.parts, `{what}: {got.parts} parts, as the kit's`)
	check(want.lights == got.lights, `{what}: {got.lights} lights, as the kit's`)
	check(want.locked == got.locked, `{what}: {got.locked} locked, as the kit's`)
end

-- live and kit: two fresh builds of one tree; region: where in the kit to change a chunk, by its path's names.
local function prove(what: string, live: any, kit: any, cap: number, overCap: number, region: { string })
	check(next(L.warnings) == nil, `{what}: the builds warn nothing ({#L.warnings}: {L.warnings[1] or "none"})`)
	local deps = { Snapshot = Snapshot, cap = cap }
	local same = SeoulGraft.plan(live, kit, deps)
	local c = same.comparison
	print(
		`{what}: {same.livePrint.parts} parts, {same.livePrint.instances} instances, {c.total.live} units at cap {cap}`
	)
	check(same.livePrint.parts > 0 and c.equal, `{what}: two builds are equal by fingerprint`)
	if not c.equal then
		for i = 1, math.min(#same.paths, 10) do
			print(`    differs: {same.paths[i]}`)
		end
	end
	check(#c.unknownClasses == 0, `{what}: 0 unknown classes ({table.concat(c.unknownClasses, ", ")})`)
	check(#same.gapUnits == 0, `{what}: 0 gap units`)
	check(#c.crossReferences == 0, `{what}: 0 cross references ({#c.crossReferences})`)
	for i = 1, math.min(#c.crossReferences, 10) do
		local r = c.crossReferences[i]
		print(`    cross reference: {r.side} {r.from} {r.field} to {r.to}`)
	end
	check(#same.refused == 0, `{what}: nothing refused`)
	check(Snapshot.rows(live, false) == Snapshot.rows(kit, false), `{what}: two builds are equal by Snapshot.rows`)
	local limit = cap + overCap
	local move = SwapMover.plan(live, limit)
	print(`{what}: a whole-root SwapMover move: {2 * #move.steps + 1} writes at limit {limit}`)

	local parent = kit
	local path = kit.Name
	for _, name in region do
		parent = parent:FindFirstChild(name)
		path = SeoulTree.child(path, name)
	end
	local chunk = chunkUnder(parent, cap)
	path = SeoulTree.child(path, chunk.Name)
	for _, p in partsOf(chunk) do
		p.Transparency += MARK
	end
	local want = L.measured(kit, Snapshot)
	local plan = SeoulGraft.plan(live, kit, deps)
	check(
		plan.counts.units == 1 and plan.paths[1] == path,
		`{what}: the plan lists only {path} ({plan.counts.units} units)`
	)
	check(#plan.refused == 0, `{what}: the changed plan isn't refused`)
	print(
		`{what}: {plan.counts.partsOut} parts out, {plan.counts.partsIn} in, of {plan.livePrint.parts + plan.kitPrint.parts}`
	)
	local before = live:GetDescendants()
	local liveChunk = plan.units[1].old
	local above = live.Parent
	local result = SeoulGraft.apply(plan, { Snapshot = Snapshot, cap = cap, storage = storage, label = what })
	check(result.equal and #result.differs == 0 and result.failed == nil, `{what}: the graft makes the live tree equal`)
	check(result.stamped == nil, `{what}: no stamp is recorded`)
	if above ~= nil then
		check(next(above:GetAttributes()) == nil, `{what}: nothing written on the root's parent`)
	end
	check(next(live:GetAttributes()) == next(kit:GetAttributes()), `{what}: nothing written on the root`)
	sameMeasures(what, want, L.measured(live, Snapshot))
	local inPlace = 0
	for _, d in before do
		if d ~= liveChunk and not d:IsDescendantOf(liveChunk) and not d:IsDescendantOf(live) then
			inPlace += 1
		end
	end
	check(inPlace == 0, `{what}: every other instance is still in the live tree ({inPlace} gone)`)
	local reverted = SeoulGraft.revert(result, deps)
	check(reverted.equal and liveChunk.Parent ~= nil, `{what}: a revert puts the live tree back`)
end

-- ---------------------------------------------------------------- the ground district
do
	local first, second = L.tree(ctx, sources), L.tree(ctx, sources)
	local name = L.districtName(ctx, first)
	local live = L.district(ctx, first, name)
	live.Parent = ctx.env.workspace
	prove(
		"district",
		live,
		L.district(ctx, second, name),
		L.districtCap(first),
		L.overCap(ctx, first),
		{ "Block_DALBIT" }
	)
end

-- ---------------------------------------------------------------- the Sky Garden, under a context beside its siblings
do
	local first, second = L.tree(ctx, sources), L.tree(ctx, sources)
	local context = ctx.env.Instance.new("Folder")
	context.Name = "DalbitContext"
	context.Parent = ctx.env.workspace
	local sibling = ctx.env.Instance.new(MODEL)
	sibling.Name = SIBLING
	sibling.Parent = context
	local live = L.garden(ctx, first)
	live.Parent = context
	prove("garden", live, L.garden(ctx, second), L.gardenCap(first), L.overCap(ctx, first), {})
	check(sibling.Parent == context and #context:GetChildren() == 2, "garden: the context keeps its other children")
end

assert(failures == 0, `{failures} checks failed`)
print("DONE ALL PASS")
