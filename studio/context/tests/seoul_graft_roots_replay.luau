--!strict
-- The driver of seoul_graft_roots_replay.py, which hands it two commits' trees and this tree's graft modules; not a suite
-- (see that file). It builds the district at the first commit as the live root and at the second as the kit, measures the
-- kit, grafts, and compares the live root with the kit by fingerprint, Snapshot.rows, Locked, part and light counts. It prints
--   PASS|FAIL <what>; <units> units (<changed> changed, <onlyLive> only live, <onlyKit> only kit), <out> parts out, <in> in,
--   of <whole> whole-root parts; each unit with its parts; the most parts in one unit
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
local Snapshot, SeoulGraft = Tools.Snapshot, Tools.SeoulGraft
local old, new = args.trees[1], args.trees[2]
local oldTree, newTree = L.tree(ctx, old.sources), L.tree(ctx, new.sources)
local name = L.districtName(ctx, oldTree)
check(name == L.districtName(ctx, newTree), `the two commits name one root ({name})`)
local cap = L.districtCap(newTree)
check(cap == L.districtCap(oldTree), `the two commits build at one cap ({cap})`)
local live = L.district(ctx, oldTree, name)
live.Parent = ctx.env.workspace
local kit = L.district(ctx, newTree, name)
check(#L.warnings == 0, `the builds warn nothing ({#L.warnings}: {L.warnings[1] or "none"})`)
local want = L.measured(kit, Snapshot)
local deps = { Snapshot = Snapshot, cap = cap }
local plan = SeoulGraft.plan(live, kit, deps)
local c = plan.counts
print(
	`{old.label} to {new.label}: {c.units} units ({c.changed} changed, {c.onlyLive} only live, {c.onlyKit} only kit), {c.partsOut} parts out, {c.partsIn} in, of {plan.livePrint.parts + plan.kitPrint.parts} whole-root parts ({plan.comparison.total.live} live units)`
)
local most = 0
for _, unit in plan.units do
	most = math.max(most, unit.partsOut, unit.partsIn)
	print(`    {unit.path}: {unit.partsOut} out, {unit.partsIn} in`)
end
print(`most parts in one unit: {most}`)
check(#plan.comparison.unknownClasses == 0, `0 unknown classes ({table.concat(plan.comparison.unknownClasses, ", ")})`)
check(#plan.gapUnits == 0, "0 gap units")
check(#plan.comparison.crossReferences == 0, `0 cross references ({#plan.comparison.crossReferences})`)
check(#plan.refused == 0, `nothing refused ({plan.refused[1] or "none"})`)
local storage = ctx.methods.GetService(ctx.env.game, "ServerStorage")
local result = SeoulGraft.apply(plan, { Snapshot = Snapshot, cap = cap, storage = storage, label = "DistrictReplay" })
check(
	result.equal and result.failed == nil,
	`the grafted root equals the kit by fingerprint ({#result.differs} differ)`
)
for i = 1, math.min(#result.differs, 10) do
	print(`    differs: {result.differs[i].path} ({result.differs[i].reason})`)
end
local got = L.measured(live, Snapshot)
check(want.rows == got.rows, "Snapshot.rows equal")
check(want.parts == got.parts, `{got.parts} parts, as the kit's {want.parts}`)
check(want.lights == got.lights, `{got.lights} lights, as the kit's {want.lights}`)
check(want.locked == got.locked, `{got.locked} locked, as the kit's {want.locked}`)
assert(failures == 0, `{failures} checks failed`)
