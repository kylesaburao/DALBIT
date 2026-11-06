--!strict
-- The driver of seoul_patch_delivery.py, which hands it the two commits' trees and sources; not a suite (see that file).
-- For Stadium and Roof it builds the rig delivery's old commit as the live side and its new one as the kit, and runs
-- SeoulPatch.plan, then apply. The oracle is docs/reviews/2026-11-06-partial-rebuilds.md: Locked flips by section, each
-- with Kit.STRUCTURAL's attribute, no tags, nothing unmatched; the patched old build then agrees with the new one.
local trees = ...
assert(trees ~= nil, "run through seoul_patch_delivery.py (see its header)")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local old, new, sources = trees.old, trees.new, trees.sources
local Mock = new.Mock
local Snapshot = Mock.load(sources.snapshot, "Snapshot", {})
local SeoulTree = Mock.load(sources.tree, "SeoulTree", {})
local SeoulPatch = Mock.load(sources.patch, "SeoulPatch", { SeoulTree = SeoulTree })
local DEPS = { Snapshot = Snapshot, structuralAttr = new.Mock.kit(sources.new.kit).STRUCTURAL }

local function builder(side: any, src: any): (string) -> any
	local modules = { SeoulNames = side.SeoulNames, SeoulPlan = side.SeoulPlan, VenueNames = side.VenueNames }
	return side.Real.builder(side.Mock, modules, src)
end
local buildOld, buildNew = builder(old, sources.old), builder(new, sources.new)

-- the report's Locked flips per section; literal, as this run's oracle
local REPORTED = { { new.SeoulNames.Plan.Stadium, 2380 }, { new.SeoulNames.Plan.Roof, 11788 } }
local UNMATCHED_SHOWN = 10

print(`live {old.sha}, kit {new.sha}`)
for _, entry in REPORTED do
	local section, want = entry[1], entry[2]
	local live, kit = buildOld(section), buildNew(section)
	local plan = SeoulPatch.plan(live, kit, DEPS)
	print(
		`{section}: Locked on {plan.counts.lockedOn} off {plan.counts.lockedOff}, {plan.counts.lockAttributes} with the attribute, {#plan.unmatched} unmatched`
	)
	for tag, c in plan.counts.tags do
		print(`{section}: tag {tag} +{c.adds} -{c.removes}`)
	end
	print(`{section}: {plan.attributes} other attribute differences`)
	for i = 1, math.min(#plan.unmatched, UNMATCHED_SHOWN) do
		print(`{section}: unmatched {plan.unmatched[i]}`)
	end
	check(plan.counts.lockedOn == want and plan.counts.lockedOff == 0, `{section}: the report's {want} Locked flips`)
	check(next(plan.counts.tags) == nil, `{section}: no tags`)
	check(#plan.unmatched == 0, `{section}: nothing unmatched`)
	check(
		plan.counts.lockAttributes == want and plan.attributes == 0,
		`{section}: the attribute travels with each flip`
	)
	local before = Snapshot.rows(live, false)
	local expected = { tags = {}, lockedOn = want, lockedOff = 0, lockAttributes = want }
	local result = SeoulPatch.apply(live, kit, DEPS, expected)
	check(result.written == want * 2 and result.rowsUnchanged, `{section}: patched`)
	check(Snapshot.rows(live, false) == before, `{section}: rows unchanged`)
	local again = SeoulPatch.plan(live, kit, DEPS)
	check(again.counts.lockedOn == 0 and again.attributes == 0, `{section}: a second plan finds nothing`)
end

print(if failures > 0 then `DONE {failures} failures` else "DONE ALL PASS")
if failures > 0 then
	error(`seoul_patch_delivery: {failures} failures`)
end
