--!strict
-- Offline tests for the PlayKit's undo rules (ServerStorage.DalbitPlayKit.PlayKitUndoRules; brief 70 item 2). They
-- catch: an invalid record accepted (an unknown kind, a restore without a field, a Destroy with one); a side effect
-- recorded twice instead of keeping the first (oldest) value; a sequence that reuses a number; a plan not newest first
-- by seq (child order is arbitrary), or a gone target not a Gone step; and a tally that miscounts. Targets are strings
-- here (Instances in Play). Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_undo_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitNames = require("../PlayKitNames")
local PlayKitUndoRules = require("../PlayKitUndoRules")

type Record = PlayKitUndoRules.Record<string>

local UndoKind = PlayKitNames.UndoKind
local Act = PlayKitUndoRules.Act

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

test("validate takes each kind with its field rule and refuses the rest", function()
	check((PlayKitUndoRules.validate(UndoKind.Attribute, "ViewportOverride")), "an Attribute with a field refused")
	check((PlayKitUndoRules.validate(UndoKind.Property, "CFrame")), "a Property with a field refused")
	check((PlayKitUndoRules.validate(UndoKind.Destroy, nil)), "a Destroy without a field refused")
	check(not PlayKitUndoRules.validate(UndoKind.Attribute, nil), "an Attribute without a field taken")
	check(not PlayKitUndoRules.validate(UndoKind.Property, ""), "a Property with an empty field taken")
	check(not PlayKitUndoRules.validate(UndoKind.Destroy, "Parent"), "a Destroy with a field taken")
	local ok, why = PlayKitUndoRules.validate("Teleport", "x")
	check(not ok and why ~= nil, "an unknown kind taken")
end)

test("kindOf reads each kind back and nothing else", function()
	for _, kind in { UndoKind.Attribute, UndoKind.Property, UndoKind.Destroy } do
		check(PlayKitUndoRules.kindOf(kind) == kind, kind .. " not read back")
	end
	check(PlayKitUndoRules.kindOf("destroy") == nil, "a wrong-case kind read")
end)

test("a side effect already recorded is found, so the first value wins", function()
	local records: { Record } = {
		{ seq = 1, kind = UndoKind.Attribute, field = "A", target = "player" },
		{ seq = 2, kind = UndoKind.Destroy, field = nil, target = "folder" },
	}
	check(PlayKitUndoRules.isRecorded(records, UndoKind.Attribute, "player", "A"), "the attribute not found")
	check(PlayKitUndoRules.isRecorded(records, UndoKind.Destroy, "folder", nil), "the destroy not found")
	check(not PlayKitUndoRules.isRecorded(records, UndoKind.Attribute, "player", "B"), "another field found")
	check(not PlayKitUndoRules.isRecorded(records, UndoKind.Property, "player", "A"), "another kind found")
	check(not PlayKitUndoRules.isRecorded(records, UndoKind.Destroy, "other", nil), "another target found")
end)

test("nextSeq is one past the largest", function()
	check(PlayKitUndoRules.nextSeq({}) == 1, "the first seq is not 1")
	local records: { Record } = {
		{ seq = 4, kind = UndoKind.Destroy, target = "a" },
		{ seq = 9, kind = UndoKind.Destroy, target = "b" },
		{ seq = 2, kind = UndoKind.Destroy, target = "c" },
	}
	check(PlayKitUndoRules.nextSeq(records) == 10, "nextSeq " .. PlayKitUndoRules.nextSeq(records))
end)

test("plan runs newest first by seq, with an act per kind and Gone for a gone target", function()
	local records: { Record } = {
		{ seq = 2, kind = UndoKind.Property, field = "CFrame", target = "part" },
		{ seq = 3, kind = UndoKind.Destroy, target = nil },
		{ seq = 1, kind = UndoKind.Attribute, field = "A", target = "player" },
		{ seq = 4, kind = UndoKind.Destroy, target = "folder" },
	}
	local steps = PlayKitUndoRules.plan(records)
	local seqs, acts = {}, {}
	for i, step in steps do
		seqs[i] = step.record.seq
		acts[i] = step.act
	end
	check(table.concat(seqs, ",") == "4,3,2,1", "order " .. table.concat(seqs, ","))
	local want = { Act.Destroy, Act.Gone, Act.Restore, Act.Restore }
	check(table.concat(acts, ",") == table.concat(want, ","), "acts " .. table.concat(acts, ","))
	check(records[1].seq == 2, "plan reordered its input")
end)

test("tally counts what held and lists what failed", function()
	local tally = PlayKitUndoRules.tally({
		{ label = "Destroy a", ok = true },
		{ label = "Property CFrame", ok = false, err = "locked" },
		{ label = "Attribute A", ok = true },
	})
	check(tally.done == 2, "done " .. tally.done)
	check(
		#tally.failed == 1 and tally.failed[1] == "Property CFrame: locked",
		"failed " .. table.concat(tally.failed, "; ")
	)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("playkit_undo_rules: " .. table.concat(failed, ", "))
end
