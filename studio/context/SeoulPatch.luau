--!strict
-- The Edit-time patch route for tag and Locked changes on a live Seoul section (brief 47, user decision 4): no geometry,
-- no swap. The sibling build stays the source of what's right, so the tag and lock rules keep one owner, the
-- constructors: build the section unparented from the same fresh tree a swap would use, then copy its tags and Locked
-- onto the live section. Run in Edit through execute_luau from a fresh clone of DalbitContext, as Build5o's builds;
-- nothing requires it at server start and nothing runs at require time. Nothing Build reads changes, so built output is
-- unchanged. Removing a tag or flipping Locked back is the undo, so no backup is taken.
--   SeoulPatch.plan(live, kit, Snapshot) -> Plan, read-only:
--     counts: tags[tag] = { adds, removes } and lockedOn, lockedOff (live's change to match kit);
--     attributes: how many attributes differ across all pairs (one on one side only counts);
--     unmatched: SeoulTree's readable paths.
--   SeoulPatch.apply(live, kit, Snapshot, expected) -> Result { counts, written, rowsUnchanged }: errors before any
--     write (SeoulPatch.Refusal names each reason) unless the plan has no unmatched path, no attribute difference and
--     counts equal to expected exactly (a tag expected has absent counts as 0). It yields with task.wait() after every
--     WRITES_PER_YIELD writes. It reads Snapshot.rows(live, false) before and after and errors if they differ; Snapshot
--     sees neither tags nor Locked, so a difference means something else moved. modelRows is false because true errors
--     on a section root's names with "/".
-- The pairing and Snapshot.rows don't yield: run plan and apply a section at a time. Attributes stop the patch; only
-- tags and Locked are written, by AddTag, RemoveTag and the Locked property.
-- ModuleScript at ServerStorage.DalbitContext.SeoulPatch. Mirror of studio/context/SeoulPatch.luau in the project
-- folder.
-- Test: studio/context/tests/seoul_patch.luau.
local SeoulTree = require("./SeoulTree")

type SnapshotApi = SeoulTree.SnapshotApi
type TreePair = SeoulTree.Pair

export type TagCounts = { adds: number, removes: number }

export type Counts = {
	tags: { [string]: TagCounts },
	lockedOn: number,
	lockedOff: number,
}

export type Plan = {
	counts: Counts,
	attributes: number,
	unmatched: { string },
}

export type Result = {
	counts: Counts,
	written: number,
	rowsUnchanged: boolean,
}

type TagWrite = { target: Instance, tag: string, add: boolean }
type LockWrite = { part: BasePart, locked: boolean }

type Worked = {
	plan: Plan,
	tagWrites: { TagWrite },
	lockWrites: { LockWrite },
}

local WRITES_PER_YIELD = 2000
-- apply's refusals and failures, as the error text names them
local Refusal = table.freeze({
	Unmatched = "unmatched paths",
	Attributes = "attribute differences",
	Counts = "counts differ from expected",
	RowsChanged = "Snapshot.rows changed",
})
local ERROR_PREFIX = "SeoulPatch.apply: "
local LIST_JOIN = ", "

local SeoulPatch = {}

SeoulPatch.WRITES_PER_YIELD = WRITES_PER_YIELD
SeoulPatch.Refusal = Refusal

local function tagCounts(counts: Counts, tag: string): TagCounts
	local c = counts.tags[tag]
	if c == nil then
		c = { adds = 0, removes = 0 }
		counts.tags[tag] = c
	end
	return c
end

local function tagSet(d: Instance): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, tag in d:GetTags() do
		out[tag] = true
	end
	return out
end

local function compareTags(p: TreePair, worked: Worked)
	local have, want = tagSet(p.a), tagSet(p.b)
	for tag in want do
		if have[tag] == nil then
			tagCounts(worked.plan.counts, tag).adds += 1
			table.insert(worked.tagWrites, { target = p.a, tag = tag, add = true })
		end
	end
	for tag in have do
		if want[tag] == nil then
			tagCounts(worked.plan.counts, tag).removes += 1
			table.insert(worked.tagWrites, { target = p.a, tag = tag, add = false })
		end
	end
end

local function compareLocked(p: TreePair, worked: Worked)
	local a, b = p.a, p.b
	if a:IsA("BasePart") and b:IsA("BasePart") and a.Locked ~= b.Locked then
		local counts = worked.plan.counts
		if b.Locked then
			counts.lockedOn += 1
		else
			counts.lockedOff += 1
		end
		table.insert(worked.lockWrites, { part = a, locked = b.Locked })
	end
end

local function attributeDifferences(p: TreePair): number
	local have, want = p.a:GetAttributes(), p.b:GetAttributes()
	local n = 0
	for name, value in want do
		if have[name] ~= value then
			n += 1
		end
	end
	for name in have do
		if want[name] == nil then
			n += 1
		end
	end
	return n
end

local function work(live: Instance, kit: Instance, snapshot: SnapshotApi): Worked
	local treePairs, unmatched = SeoulTree.pair(live, kit, snapshot)
	local worked: Worked = {
		plan = {
			counts = { tags = {}, lockedOn = 0, lockedOff = 0 },
			attributes = 0,
			unmatched = unmatched,
		},
		tagWrites = {},
		lockWrites = {},
	}
	for _, p in treePairs do
		compareTags(p, worked)
		compareLocked(p, worked)
		worked.plan.attributes += attributeDifferences(p)
	end
	return worked
end

function SeoulPatch.plan(live: Instance, kit: Instance, snapshot: SnapshotApi): Plan
	return work(live, kit, snapshot).plan
end

local function describe(counts: Counts): string
	local parts = {}
	for tag, c in counts.tags do
		table.insert(parts, `{tag} +{c.adds} -{c.removes}`)
	end
	table.sort(parts)
	table.insert(parts, `Locked on {counts.lockedOn} off {counts.lockedOff}`)
	return table.concat(parts, LIST_JOIN)
end

local function sameCounts(x: Counts, y: Counts): boolean
	if x.lockedOn ~= y.lockedOn or x.lockedOff ~= y.lockedOff then
		return false
	end
	for _, pairing in { { x, y }, { y, x } } do
		for tag, c in pairing[1].tags do
			local other = pairing[2].tags[tag]
			local adds = if other ~= nil then other.adds else 0
			local removes = if other ~= nil then other.removes else 0
			if c.adds ~= adds or c.removes ~= removes then
				return false
			end
		end
	end
	return true
end

-- Errors, before any write, when the plan may not be applied.
local function refuseUnlessClear(plan: Plan, expected: Counts)
	if #plan.unmatched > 0 then
		error(`{ERROR_PREFIX}{Refusal.Unmatched}: {table.concat(plan.unmatched, LIST_JOIN)}`)
	end
	if plan.attributes > 0 then
		error(`{ERROR_PREFIX}{Refusal.Attributes}: {plan.attributes}`)
	end
	if not sameCounts(plan.counts, expected) then
		error(`{ERROR_PREFIX}{Refusal.Counts}: got {describe(plan.counts)}; expected {describe(expected)}`)
	end
end

local function write(worked: Worked): number
	local written = 0
	local function pace()
		written += 1
		if written % WRITES_PER_YIELD == 0 then
			task.wait()
		end
	end
	for _, w in worked.tagWrites do
		if w.add then
			w.target:AddTag(w.tag)
		else
			w.target:RemoveTag(w.tag)
		end
		pace()
	end
	for _, w in worked.lockWrites do
		w.part.Locked = w.locked
		pace()
	end
	return written
end

function SeoulPatch.apply(live: Instance, kit: Instance, snapshot: SnapshotApi, expected: Counts): Result
	local worked = work(live, kit, snapshot)
	refuseUnlessClear(worked.plan, expected)
	local before = snapshot.rows(live, false)
	local written = write(worked)
	if snapshot.rows(live, false) ~= before then
		error(`{ERROR_PREFIX}{Refusal.RowsChanged} after {written} writes; check the section before anything else`)
	end
	return { counts = worked.plan.counts, written = written, rowsUnchanged = true }
end

return table.freeze(SeoulPatch)
