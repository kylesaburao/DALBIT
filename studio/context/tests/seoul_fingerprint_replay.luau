--!strict
-- The driver of seoul_fingerprint_replay.py, which hands it two commits' trees and this tree's modules; not a suite (see
-- that file). For each of the six sections it builds the old commit as the live side and the new one as the kit, and
-- prints tab-separated lines for the script to read:
--   SECTION <section> <counts>; CHUNK <section> <changed|onlyLive|onlyKit> <reason> <partsLive> <partsKit> <parent> <path>,
--   where parent is a loose unit's descended container and empty for any other unit
--   UNKNOWN <section> <name>; CROSS <section> <side> <from> <field> <to>
--   TAGS <section> tag <adds> <tag>, or TAGS <section> <other kind> <count>, where a section differs: what SeoulPatch.plan
--   finds there, as a removed tag, Locked flips, other attributes and unmatched paths.
local trees = ...
assert(trees ~= nil, "run through seoul_fingerprint_replay.py (see its header)")

local FIELD = "\t"
local CHANGED, ONLY_LIVE, ONLY_KIT = "changed", "onlyLive", "onlyKit"
local NO_REASON, NO_PARENT = "", ""

local old, new, mine = trees.old, trees.new, trees.mine
local Mock = new.Mock
local Snapshot = Mock.load(mine.snapshot, "Snapshot", {})
local SeoulTree = Mock.load(mine.tree, "SeoulTree", {})
local SeoulPatch = Mock.load(mine.patch, "SeoulPatch", { SeoulTree = SeoulTree })
local SeoulFingerprint = Mock.load(mine.fingerprint, "SeoulFingerprint", { SeoulTree = SeoulTree })

local function emit(...: any)
	local parts = {}
	for _, v in { ... } do
		table.insert(parts, tostring(v))
	end
	print(table.concat(parts, FIELD))
end

local function parentOf(row: any): string
	return if row.loose then row.parent or NO_PARENT else NO_PARENT
end

local function builder(side: any): (string) -> any
	return side.Real.builder(side.Mock, {
		SeoulNames = side.SeoulNames,
		SeoulPlan = side.SeoulPlan,
		VenueNames = side.VenueNames,
		BuildNames = side.BuildNames,
		DistrictPlan = side.DistrictPlan,
	}, side.sources)
end

-- what SeoulPatch.plan finds on a differing pair: the tag case's proof that tags are all that differ
local function tagLines(section: string, live: any, kit: any, structural: string)
	local plan = SeoulPatch.plan(live, kit, { Snapshot = Snapshot, structuralAttr = structural })
	for tag, c in plan.counts.tags do
		emit("TAGS", section, "tag", c.adds, tag)
		emit("TAGS", section, "removed", c.removes)
	end
	emit("TAGS", section, "lockedOn", plan.counts.lockedOn)
	emit("TAGS", section, "lockedOff", plan.counts.lockedOff)
	emit("TAGS", section, "attributes", plan.attributes)
	emit("TAGS", section, "unmatched", #plan.unmatched)
	emit("TAGS", section, "rows", if Snapshot.rows(live, false) == Snapshot.rows(kit, false) then 0 else 1)
end

local buildOld, buildNew = builder(old), builder(new)
local structural = Mock.kit(new.sources.kit).STRUCTURAL
local capOld, capNew = old.SeoulPlan.Root.chunk, new.SeoulPlan.Root.chunk
assert(capOld == capNew, `seoul_fingerprint_replay: Root.chunk moved, {capOld} to {capNew}`)
local deps = { Snapshot = Snapshot, cap = capNew }
local P = new.SeoulNames.Plan

for _, section in { P.Site, P.Stadium, P.Production, P.Towers, P.Below, P.Roof } do
	local live, kit = buildOld(section), buildNew(section)
	local c = SeoulFingerprint.compare(SeoulFingerprint.take(live, deps), SeoulFingerprint.take(kit, deps))
	emit(
		"SECTION",
		section,
		`{c.total.live} units live, {c.total.kit} kit; {#c.changed} changed, {#c.onlyLive} only live, {#c.onlyKit} only kit`
	)
	for _, row in c.changed do
		emit("CHUNK", section, CHANGED, row.reason, row.partsLive, row.partsKit, parentOf(row), row.path)
	end
	for _, row in c.onlyLive do
		emit("CHUNK", section, ONLY_LIVE, NO_REASON, row.parts, 0, parentOf(row), row.path)
	end
	for _, row in c.onlyKit do
		emit("CHUNK", section, ONLY_KIT, NO_REASON, 0, row.parts, parentOf(row), row.path)
	end
	for _, name in c.unknownClasses do
		emit("UNKNOWN", section, name)
	end
	for _, r in c.crossReferences do
		emit("CROSS", section, r.side, r.from, r.field, r.to)
	end
	if not c.equal and trees.tagCase then
		tagLines(section, live, kit, structural)
	end
end
