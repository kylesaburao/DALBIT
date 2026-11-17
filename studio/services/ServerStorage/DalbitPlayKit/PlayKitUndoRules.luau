--!strict
-- The PlayKit's undo rules (brief 70 item 2): which undo records are valid, which are the same side effect recorded
-- twice, the order they run in and the tally of a run. Pure Luau, generic over the target (an Instance in Play, a string
-- in the offline test); PlayKitUndo stores the records in the place and applies the plan.
--   PlayKitUndoRules.validate(kind, field) -> (boolean, string?)   a kind is one of PlayKitNames.UndoKind; Attribute and
--                                  Property need a field (the attribute or property name), Destroy takes none; the
--                                  string is why not
--   PlayKitUndoRules.kindOf(s) -> UndoKind?    s as a PlayKitNames.UndoKind, nil when it is none (a stored record's kind)
--   PlayKitUndoRules.isRecorded(records, kind, target, field) -> boolean   whether that kind, target and field is
--                                  already recorded: the first record keeps the oldest value, so a later one is skipped
--   PlayKitUndoRules.nextSeq(records) -> number    one past the largest seq (1 for none)
--   PlayKitUndoRules.plan(records) -> { Step }     newest first (by seq, never by child order); a record whose target
--                                  is gone is the Gone step (nothing to undo, counted done), else Restore for Attribute
--                                  and Property, Destroy for Destroy
--   PlayKitUndoRules.tally(outcomes) -> Tally      done counts the outcomes that held, failed lists "<kind> <field or
--                                  target>: <error>" for the rest
-- Types: Record<T> { seq, kind, field, target }, Step<T> { record, act }, Act, Outcome { label, ok, err }, Tally { done,
-- failed }.
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_undo_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitUndoRules. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitUndoRules.luau.

local PlayKitNames = require("./PlayKitNames")

export type Record<T> = { seq: number, kind: PlayKitNames.UndoKind, field: string?, target: T? }
export type Act = "Restore" | "Destroy" | "Gone"
export type Step<T> = { record: Record<T>, act: Act }
export type Outcome = { label: string, ok: boolean, err: string? }
export type Tally = { done: number, failed: { string } }

local UndoKind = PlayKitNames.UndoKind

local Act = table.freeze({
	Restore = "Restore" :: Act,
	Destroy = "Destroy" :: Act,
	Gone = "Gone" :: Act,
})

local PlayKitUndoRules = {}

function PlayKitUndoRules.validate(kind: string, field: string?): (boolean, string?)
	if kind == UndoKind.Destroy then
		if field ~= nil then
			return false, "a Destroy record takes no field"
		end
		return true, nil
	elseif kind == UndoKind.Attribute or kind == UndoKind.Property then
		if field == nil or field == "" then
			return false, "an " .. kind .. " record needs a field"
		end
		return true, nil
	end
	return false, "unknown undo kind " .. kind
end

function PlayKitUndoRules.kindOf(s: string): PlayKitNames.UndoKind?
	if s == UndoKind.Attribute then
		return UndoKind.Attribute
	elseif s == UndoKind.Property then
		return UndoKind.Property
	elseif s == UndoKind.Destroy then
		return UndoKind.Destroy
	end
	return nil
end

function PlayKitUndoRules.isRecorded<T>(
	records: { Record<T> },
	kind: PlayKitNames.UndoKind,
	target: T,
	field: string?
): boolean
	for _, r in records do
		if r.kind == kind and r.target == target and r.field == field then
			return true
		end
	end
	return false
end

function PlayKitUndoRules.nextSeq<T>(records: { Record<T> }): number
	local top = 0
	for _, r in records do
		top = math.max(top, r.seq)
	end
	return top + 1
end

function PlayKitUndoRules.plan<T>(records: { Record<T> }): { Step<T> }
	local ordered = table.clone(records)
	table.sort(ordered, function(a: Record<T>, b: Record<T>): boolean
		return a.seq > b.seq
	end)
	local steps: { Step<T> } = table.create(#ordered)
	for i, r in ordered do
		local act: Act = if r.target == nil
			then Act.Gone
			elseif r.kind == UndoKind.Destroy then Act.Destroy
			else Act.Restore
		steps[i] = { record = r, act = act }
	end
	return steps
end

function PlayKitUndoRules.tally(outcomes: { Outcome }): Tally
	local out: Tally = { done = 0, failed = {} }
	for _, o in outcomes do
		if o.ok then
			out.done += 1
		else
			table.insert(out.failed, o.label .. ": " .. tostring(o.err))
		end
	end
	return out
end

PlayKitUndoRules.Act = Act

return table.freeze(PlayKitUndoRules)
