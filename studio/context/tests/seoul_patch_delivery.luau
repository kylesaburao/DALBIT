--!strict
-- The driver of seoul_patch_delivery.py, which hands it the two commits' trees and sources; not a suite (see that file).
-- For Stadium and Roof it builds the rig delivery's old commit as the live side and its new one as the kit, and runs
-- SeoulPatch.plan. The oracle is docs/reviews/2026-11-06-partial-rebuilds.md: Locked flips by section, no tags, nothing
-- unmatched. It also prints which attributes differ, by name, since apply refuses on any.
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

local function builder(side: any, src: any): (string) -> any
	local modules = { SeoulNames = side.SeoulNames, SeoulPlan = side.SeoulPlan, VenueNames = side.VenueNames }
	return side.Real.builder(side.Mock, modules, src)
end
local buildOld, buildNew = builder(old, sources.old), builder(new, sources.new)

-- every attribute that differs across the pairs, by name
local function attributesByName(live: any, kit: any): { [string]: number }
	local out: { [string]: number } = {}
	local treePairs = SeoulTree.pair(live, kit, Snapshot)
	for _, p in treePairs do
		local have, want = p.a:GetAttributes(), p.b:GetAttributes()
		for name, value in want do
			if have[name] ~= value then
				out[name] = (out[name] or 0) + 1
			end
		end
		for name in have do
			if want[name] == nil then
				out[name] = (out[name] or 0) + 1
			end
		end
	end
	return out
end

-- the report's Locked flips per section; literal, as this run's oracle
local REPORTED = { { new.SeoulNames.Plan.Stadium, 2380 }, { new.SeoulNames.Plan.Roof, 11788 } }
local UNMATCHED_SHOWN = 10

print(`live {old.sha}, kit {new.sha}`)
for _, entry in REPORTED do
	local section, want = entry[1], entry[2]
	local live, kit = buildOld(section), buildNew(section)
	local plan = SeoulPatch.plan(live, kit, Snapshot)
	print(`{section}: Locked on {plan.counts.lockedOn} off {plan.counts.lockedOff}, {#plan.unmatched} unmatched`)
	for tag, c in plan.counts.tags do
		print(`{section}: tag {tag} +{c.adds} -{c.removes}`)
	end
	print(`{section}: {plan.attributes} attribute differences`)
	for name, n in attributesByName(live, kit) do
		print(`{section}: attribute {name} differs on {n}`)
	end
	for i = 1, math.min(#plan.unmatched, UNMATCHED_SHOWN) do
		print(`{section}: unmatched {plan.unmatched[i]}`)
	end
	check(plan.counts.lockedOn == want and plan.counts.lockedOff == 0, `{section}: the report's {want} Locked flips`)
	check(next(plan.counts.tags) == nil, `{section}: no tags`)
	check(#plan.unmatched == 0, `{section}: nothing unmatched`)
end

print(if failures > 0 then `DONE {failures} failures` else "DONE ALL PASS")
if failures > 0 then
	error(`seoul_patch_delivery: {failures} failures`)
end
