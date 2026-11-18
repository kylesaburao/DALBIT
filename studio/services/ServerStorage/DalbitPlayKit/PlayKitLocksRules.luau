--!strict
-- The structural-lock check's rules (brief 70 item 2, studio/gates/locks.luau as a kit tool): what a part's lock state
-- is judged as, the counts kept per root and the reply row. Pure Luau, no Roblox API, so the offline test drives it;
-- PlayKitLocks (the walk over the roots) uses it.
-- A part is structural when Kit.structural has marked it. A structural part must be Locked and Anchored; a part that is
-- not structural must not be Locked (furniture, fittings, props, lights and moving pieces stay editable). A root with no
-- structural parts fails: it was built without the lock.
--   PlayKitLocksRules.NAMES        the names: Verdict (Pass, Fail), Fault (Unlocked, Unanchored, Stray, NoStructural,
--                                  Missing: the words a failure line starts with) and the number MAX_LISTED (failures
--                                  named per root: enough to find the constructor at fault; the counts cover the rest)
--   PlayKitLocksRules.newTally() -> Tally   empty counts for one root
--   PlayKitLocksRules.add(tally, part)      counts one part ({ path, structural, locked, anchored }) and records its
--                                  failures: a structural part that is not Locked (Unlocked) or not Anchored (Unanchored),
--                                  and a part not structural that is Locked (Stray); a part with both faults has two lines
--   PlayKitLocksRules.row(root, tally) -> Row   the root's reply row { root, structural, locked, anchored, notStructural,
--                                  notStructuralLocked, failed (the failure count), more (failures past MAX_LISTED),
--                                  verdict, failures (the first MAX_LISTED lines, each "<fault> <path>", in walk order),
--                                  notes (NoStructural for a root with no structural part) }
--   PlayKitLocksRules.missing(root) -> Row  the row of a root that isn't in the place: verdict FAIL, one Missing failure
--   PlayKitLocksRules.verdict(rows) -> Verdict   Pass when every row passes and there is at least one row, else Fail
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_locks_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitLocksRules. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitLocksRules.luau.

export type Verdict = "PASS" | "FAIL"
export type Part = { path: string, structural: boolean, locked: boolean, anchored: boolean }
export type Tally = {
	structural: number,
	locked: number,
	anchored: number,
	other: number,
	stray: number,
	failed: number,
	failures: { string },
}
export type Row = {
	root: string,
	structural: number,
	locked: number,
	anchored: number,
	notStructural: number,
	notStructuralLocked: number,
	failed: number,
	more: number,
	verdict: Verdict,
	failures: { string },
	notes: { string },
}

local NAMES = table.freeze({
	Verdict = table.freeze({ Pass = "PASS" :: Verdict, Fail = "FAIL" :: Verdict }),
	Fault = table.freeze({
		Unlocked = "unlocked",
		Unanchored = "unanchored",
		Stray = "locked, not structural",
		NoStructural = "no structural parts",
		Missing = "no such root",
	}),
	MAX_LISTED = 20,
})

local PlayKitLocksRules = {}

function PlayKitLocksRules.newTally(): Tally
	return { structural = 0, locked = 0, anchored = 0, other = 0, stray = 0, failed = 0, failures = {} }
end

local function fail(tally: Tally, fault: string, path: string)
	tally.failed += 1
	if tally.failed <= NAMES.MAX_LISTED then
		table.insert(tally.failures, fault .. " " .. path)
	end
end

function PlayKitLocksRules.add(tally: Tally, part: Part)
	if part.structural then
		tally.structural += 1
		if part.locked then
			tally.locked += 1
		else
			fail(tally, NAMES.Fault.Unlocked, part.path)
		end
		if part.anchored then
			tally.anchored += 1
		else
			fail(tally, NAMES.Fault.Unanchored, part.path)
		end
	else
		tally.other += 1
		if part.locked then
			tally.stray += 1
			fail(tally, NAMES.Fault.Stray, part.path)
		end
	end
end

function PlayKitLocksRules.row(root: string, tally: Tally): Row
	local notes = {}
	if tally.structural == 0 then
		table.insert(notes, NAMES.Fault.NoStructural)
	end
	local passed = tally.failed == 0 and tally.structural > 0
	return {
		root = root,
		structural = tally.structural,
		locked = tally.locked,
		anchored = tally.anchored,
		notStructural = tally.other,
		notStructuralLocked = tally.stray,
		failed = tally.failed,
		more = math.max(0, tally.failed - NAMES.MAX_LISTED),
		verdict = if passed then NAMES.Verdict.Pass else NAMES.Verdict.Fail,
		failures = tally.failures,
		notes = notes,
	}
end

function PlayKitLocksRules.missing(root: string): Row
	return {
		root = root,
		structural = 0,
		locked = 0,
		anchored = 0,
		notStructural = 0,
		notStructuralLocked = 0,
		failed = 1,
		more = 0,
		verdict = NAMES.Verdict.Fail,
		failures = { NAMES.Fault.Missing .. " " .. root },
		notes = {},
	}
end

function PlayKitLocksRules.verdict(rows: { Row }): Verdict
	if #rows == 0 then
		return NAMES.Verdict.Fail
	end
	for _, row in rows do
		if row.verdict ~= NAMES.Verdict.Pass then
			return NAMES.Verdict.Fail
		end
	end
	return NAMES.Verdict.Pass
end

PlayKitLocksRules.NAMES = NAMES

return table.freeze(PlayKitLocksRules)
