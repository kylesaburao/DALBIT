--!strict
-- Offline tests for the PlayKit's walkability sweep rules (ServerStorage.DalbitPlayKit.PlayKitWalkRules; brief 70 item
-- 2). They catch: a class order that is not ok, narrow, leg, FAIL; a radius that misses a narrow room's edge or leaks
-- outside it; a row whose fields drift from the gate's text (docs/ops/gates.md); a control held when it is not (open
-- must reach, narrowed must fail, the narrowed probe must have run); jambs that leave a gap other than the control's;
-- a tally or a listing that miscounts or lists ok rows first; a page that drops or repeats rows or never ends; a stored
-- run that resumes at the wrong row; a start that doubles a running sweep. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_walk_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitWalkRules = require("../PlayKitWalkRules")

type Row = PlayKitWalkRules.Row

local NAMES = PlayKitWalkRules.NAMES
local Class = NAMES.Class
local Kind = NAMES.RowKind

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

local function row(seq: number, kind: PlayKitWalkRules.RowKind, class: PlayKitWalkRules.Class): Row
	return { seq = seq, kind = kind, class = class, line = kind .. seq }
end

test("better ranks ok, narrow, leg, FAIL best first and never equal to itself", function()
	check(PlayKitWalkRules.better(Class.Pass, Class.Narrow), "ok before narrow")
	check(PlayKitWalkRules.better(Class.Narrow, Class.Leg), "narrow before leg")
	check(PlayKitWalkRules.better(Class.Leg, Class.Fail), "leg before FAIL")
	check(not PlayKitWalkRules.better(Class.Fail, Class.Pass), "FAIL not before ok")
	check(not PlayKitWalkRules.better(Class.Leg, Class.Leg), "a class is not better than itself")
end)

test("radiusAt is the narrow radius inside a room's box edges and the normal one outside", function()
	local box = { lo = { X = 10, Y = 20, Z = 0 }, hi = { X = 30, Y = 40, Z = 5 } }
	local radii = { narrow = 1.5, normal = 2.5 }
	check(PlayKitWalkRules.radiusAt({ box }, radii, 10, 20, 0) == 1.5, "the low corner is inside")
	check(PlayKitWalkRules.radiusAt({ box }, radii, 30, 40, 5) == 1.5, "the high corner is inside")
	check(PlayKitWalkRules.radiusAt({ box }, radii, 20, 30, 2) == 1.5, "the middle is inside")
	check(PlayKitWalkRules.radiusAt({ box }, radii, 9.9, 30, 2) == 2.5, "just short in x is outside")
	check(PlayKitWalkRules.radiusAt({ box }, radii, 20, 40.1, 2) == 2.5, "just past in y is outside")
	check(PlayKitWalkRules.radiusAt({ box }, radii, 20, 30, 5.1) == 2.5, "just above in z is outside")
	check(PlayKitWalkRules.radiusAt({}, radii, 20, 30, 2) == 2.5, "no narrow room, the normal radius")
end)

test("targetLine is the gate's row text", function()
	local line = PlayKitWalkRules.targetLine({
		level = "main",
		name = "table 4",
		width = 12,
		class = Class.Narrow,
		shown = "0.50",
		x = 74,
		y = 198.5,
		radius = 1.5,
	})
	check(line == "main|table 4|12|narrow|0.50|74,198.5|1.5", line)
end)

test("controlHeld needs the doorways open to reach and the narrowed probe to run and fail", function()
	check(PlayKitWalkRules.controlHeld(Class.Pass, true, Class.Fail), "open ok, narrowed FAIL holds")
	check(PlayKitWalkRules.controlHeld(Class.Leg, true, Class.Fail), "open by a leg holds")
	check(not PlayKitWalkRules.controlHeld(Class.Fail, true, Class.Fail), "open FAIL does not hold")
	check(not PlayKitWalkRules.controlHeld(Class.Pass, true, Class.Pass), "narrowed still reached does not hold")
	check(not PlayKitWalkRules.controlHeld(Class.Pass, false, nil), "an errored narrowed probe does not hold")
end)

test("controlLine is the gate's row text, ok when held and FAIL when not", function()
	local held = PlayKitWalkRules.controlLine({
		level = "lower",
		name = "control: x",
		open = Class.Pass,
		shut = Class.Fail,
		held = true,
		radius = 1.5,
	})
	check(held == "lower|control: x|open ok|narrowed FAIL|ok|1.5", held)
	local errored = PlayKitWalkRules.controlLine({
		level = "main",
		name = "control: y",
		open = Class.Pass,
		shut = NAMES.ShutError,
		held = false,
		radius = 2,
	})
	check(errored == "main|control: y|open ok|narrowed error|FAIL|2", errored)
end)

test("jambs leave a gap of the control's size at the middle of the span", function()
	local runs = PlayKitWalkRules.jambs({ 10, 20 }, 2)
	check(#runs == 2, "two runs")
	check(runs[1][1] == 10 and runs[1][2] == 14, "first run " .. runs[1][1] .. " to " .. runs[1][2])
	check(runs[2][1] == 16 and runs[2][2] == 20, "second run " .. runs[2][1] .. " to " .. runs[2][2])
	check(runs[2][1] - runs[1][2] == 2, "the gap")
end)

test("rowName sorts as the row order", function()
	check(PlayKitWalkRules.rowName(7) == "0007", PlayKitWalkRules.rowName(7))
	check(PlayKitWalkRules.rowName(12) > PlayKitWalkRules.rowName(7), "12 after 7 as text")
	check(PlayKitWalkRules.rowName(1000) > PlayKitWalkRules.rowName(999), "1000 after 999 as text")
end)

test("tally counts each target class and the controls held or not", function()
	local tally = PlayKitWalkRules.tally({
		row(1, Kind.Target, Class.Pass),
		row(2, Kind.Target, Class.Pass),
		row(3, Kind.Target, Class.Narrow),
		row(4, Kind.Target, Class.Leg),
		row(5, Kind.Target, Class.Fail),
		row(6, Kind.Control, Class.Pass),
		row(7, Kind.Control, Class.Fail),
	})
	check(tally.byClass[Class.Pass] == 2, "ok " .. tally.byClass[Class.Pass])
	check(tally.byClass[Class.Narrow] == 1 and tally.byClass[Class.Leg] == 1, "narrow and leg")
	check(tally.byClass[Class.Fail] == 1, "a control is not counted as a target FAIL")
	check(tally.controlsHeld == 1 and tally.controlsFailed == 1, "controls")
end)

test("listing puts FAIL first, then narrow, then leg, drops ok, and keeps row order within a class", function()
	local rows = {
		row(1, Kind.Target, Class.Leg),
		row(2, Kind.Target, Class.Pass),
		row(3, Kind.Target, Class.Fail),
		row(4, Kind.Target, Class.Narrow),
		row(5, Kind.Target, Class.Fail),
		row(6, Kind.Control, Class.Fail),
	}
	local listed = PlayKitWalkRules.listing(rows, false)
	local seqs: { number } = {}
	for i, r in listed do
		seqs[i] = r.seq
	end
	check(table.concat(seqs, ",") == "3,5,4,1", "faults " .. table.concat(seqs, ","))
	check(#PlayKitWalkRules.listing(rows, true) == 5, "all target rows with includeOk, no control")
	check(PlayKitWalkRules.listing(rows, true)[5].class == Class.Pass, "ok last")
end)

test("controls lists the control rows in row order", function()
	local list = PlayKitWalkRules.controls({
		row(9, Kind.Control, Class.Pass),
		row(1, Kind.Target, Class.Pass),
		row(8, Kind.Control, Class.Fail),
	})
	check(#list == 2 and list[1].seq == 8 and list[2].seq == 9, "controls in order")
end)

test("page slices without dropping or repeating, caps the limit and ends with no next", function()
	local list: { number } = {}
	for i = 1, 5 do
		list[i] = i
	end
	local a = PlayKitWalkRules.page(list, 0, 2)
	check(#a.items == 2 and a.items[1] == 1 and a.next == 2 and a.total == 5, "first page")
	local b = PlayKitWalkRules.page(list, a.next, 2)
	check(b.items[1] == 3 and b.items[2] == 4 and b.next == 4, "second page")
	local c = PlayKitWalkRules.page(list, b.next, 2)
	check(#c.items == 1 and c.items[1] == 5 and c.next == nil, "last page ends")
	local past = PlayKitWalkRules.page(list, 50, 2)
	check(#past.items == 0 and past.next == nil, "past the end")
	local negative = PlayKitWalkRules.page(list, -3, 1)
	check(negative.offset == 0 and negative.items[1] == 1, "a negative offset starts at 0")
	check(#PlayKitWalkRules.page(list, 0, nil).items == 5, "the default limit takes a short list whole")
	local long: { number } = {}
	for i = 1, NAMES.MAX_LIMIT + 10 do
		long[i] = i
	end
	check(#PlayKitWalkRules.page(long, 0, NAMES.MAX_LIMIT + 5).items == NAMES.MAX_LIMIT, "the limit is capped")
end)

test("resume goes on after the last stored row, then the controls, then done", function()
	local atTargets = PlayKitWalkRules.resume(0, 0, 334, 2)
	check(atTargets.phase == NAMES.Phase.Targets and atTargets.index == 1, "a new sweep starts at target 1")
	local mid = PlayKitWalkRules.resume(179, 0, 334, 2)
	check(mid.phase == NAMES.Phase.Targets and mid.index == 180, "after 179 targets")
	local controls = PlayKitWalkRules.resume(334, 0, 334, 2)
	check(controls.phase == NAMES.Phase.Controls and controls.index == 1, "targets done, controls next")
	local second = PlayKitWalkRules.resume(334, 1, 334, 2)
	check(second.phase == NAMES.Phase.Controls and second.index == 2, "one control done")
	check(PlayKitWalkRules.resume(334, 2, 334, 2).phase == NAMES.Phase.Done, "all done")
end)

test("startAction never starts a second worker and resumes only a stopped or errored sweep when asked", function()
	local Start = NAMES.Start
	local Status = NAMES.Status
	check(PlayKitWalkRules.startAction(nil, false) == Start.Fresh, "no sweep starts fresh")
	check(PlayKitWalkRules.startAction(nil, true) == Start.Fresh, "no sweep to resume starts fresh")
	check(PlayKitWalkRules.startAction(Status.Running, false) == Start.Running, "running is left alone")
	check(PlayKitWalkRules.startAction(Status.Running, true) == Start.Running, "running is left alone on resume")
	check(PlayKitWalkRules.startAction(Status.Stopped, true) == Start.Resume, "stopped resumes")
	check(PlayKitWalkRules.startAction(Status.Error, true) == Start.Resume, "errored resumes")
	check(PlayKitWalkRules.startAction(Status.Stopped, false) == Start.Fresh, "stopped without resume starts fresh")
	check(PlayKitWalkRules.startAction(Status.Done, true) == Start.Finished, "done does not rerun on resume")
	check(PlayKitWalkRules.startAction(Status.Done, false) == Start.Fresh, "done starts fresh when not resuming")
end)

test("a stored row reads back, and an unknown class, kind or name reads as none", function()
	local read = PlayKitWalkRules.rowOf("0012", "main|x", Class.Leg, Kind.Target)
	check(read ~= nil and read.seq == 12 and read.class == Class.Leg and read.kind == Kind.Target, "a row")
	check(PlayKitWalkRules.rowOf("0012", "x", "maybe", Kind.Target) == nil, "unknown class")
	check(PlayKitWalkRules.rowOf("0012", "x", Class.Pass, "other") == nil, "unknown kind")
	check(PlayKitWalkRules.rowOf("oops", "x", Class.Pass, Kind.Target) == nil, "unknown name")
	check(PlayKitWalkRules.rowOf("0012", "x", nil, Kind.Target) == nil, "no class")
	check(PlayKitWalkRules.statusOf(NAMES.Status.Stopped) == NAMES.Status.Stopped, "a status")
	check(PlayKitWalkRules.statusOf("paused") == nil, "unknown status")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("playkit_walk_rules: " .. table.concat(failed, ", "))
end
