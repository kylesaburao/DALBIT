--!strict
-- Offline tests for MIX's strip rules (MixHudRules over MixHudConfig, MixConfig and MixNames). Each test names the failure
-- it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_hud.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixHudConfig = require("../MixHudConfig")
local MixHudRules = require("../MixHudRules")
local MixNames = require("../MixNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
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

local Pip = MixHudRules.Pip
local RISER = 100 -- the tests' riser moment, in song seconds
local ROW_START = 60

test("the strip shows only for a track with a target", function()
	check(MixHudRules.shows(RISER), "a target shows")
	check(not MixHudRules.shows(nil), "no target hides")
end)

test("pips show each grade in order and fill the rest empty", function()
	local pips = MixHudRules.pips({ MixNames.Tap.On, MixNames.Tap.Miss, MixNames.Tap.Close }, MixConfig.Tap.RowTaps)
	check(#pips == MixConfig.Tap.RowTaps, "one pip per tap the row holds")
	check(pips[1] == Pip.On and pips[2] == Pip.Miss and pips[3] == Pip.Close, "the grades in order")
	check(pips[4] == Pip.Empty and pips[#pips] == Pip.Empty, "the rest empty")
end)

test("the offset reads EARLY below zero and LATE from zero", function()
	check(
		MixHudRules.offsetWords(-12.4) == string.format(MixHudConfig.Words.Offset, 12, MixHudConfig.Words.Early),
		"early"
	)
	check(MixHudRules.offsetWords(30) == string.format(MixHudConfig.Words.Offset, 30, MixHudConfig.Words.Late), "late")
	check(MixHudRules.offsetWords(0) == string.format(MixHudConfig.Words.Offset, 0, MixHudConfig.Words.Late), "zero")
end)

test("the beat pulse is full on the beat and eases to the next", function()
	check(MixHudRules.beatPulse(3) == 1, "full on a beat")
	check(MixHudRules.beatPulse(3.5) == 0.5, "half way")
	check(MixHudRules.beatPulse(-0.25) == 0.25, "a negative grid position")
end)

test("the cue ring is open at the lead, shut at the moment, held, then gone", function()
	local lead, hold = MixHudConfig.Cue.LeadSeconds, MixHudConfig.Cue.HoldSeconds
	check(MixHudRules.cueShare(RISER - lead - 0.01, RISER) == nil, "before the lead: nothing")
	check(MixHudRules.cueShare(RISER - lead, RISER) == 1, "open at the lead")
	check(MixHudRules.cueShare(RISER - lead / 2, RISER) == 0.5, "half way")
	check(MixHudRules.cueShare(RISER, RISER) == 0, "shut at the moment")
	check(MixHudRules.cueShare(RISER + hold, RISER) == 0, "held shut")
	check(MixHudRules.cueShare(RISER + hold + 0.01, RISER) == nil, "gone after the hold")
end)

test("a tap counts only inside the row and while the report has room", function()
	check(MixHudRules.tapCounts(ROW_START, ROW_START, RISER, 0), "the row's first moment")
	check(not MixHudRules.tapCounts(ROW_START - 0.01, ROW_START, RISER, 0), "before the row")
	check(not MixHudRules.tapCounts(RISER, ROW_START, RISER, 0), "at the riser")
	check(MixHudRules.tapCounts(RISER - 0.01, ROW_START, RISER, MixConfig.Report.MaxOffsets - 1), "the last place")
	check(not MixHudRules.tapCounts(RISER - 0.01, ROW_START, RISER, MixConfig.Report.MaxOffsets), "no place left")
end)

test("the crowd share runs over the levels in order and reads an unset level as the default", function()
	local levels = { "Off", "Low", "Night", "Full" }
	check(MixHudRules.crowdShare("Off", levels, "Low") == 0, "lowest is 0")
	check(MixHudRules.crowdShare("Full", levels, "Low") == 1, "highest is 1")
	check(MixHudRules.crowdShare("Night", levels, "Low") == 2 / 3, "a middle one")
	check(MixHudRules.crowdShare(nil, levels, "Low") == 1 / 3, "unset reads as the default")
	check(MixHudRules.crowdShare("Odd", levels, "Low") == 1 / 3, "an unknown level reads as the default")
	check(MixHudRules.crowdShare("Low", {}, "Low") == 0, "no levels is 0")
end)

test("the set number runs 1 to the set's length and starts over", function()
	check(MixHudRules.setNumber(0) == 1, "the first track")
	check(MixHudRules.setNumber(MixConfig.Set.Tracks - 1) == MixConfig.Set.Tracks, "the last track")
	check(MixHudRules.setNumber(MixConfig.Set.Tracks) == 1, "a new set")
end)

test("a round keeps at most the report's offsets in ms and none once sent", function()
	local round = MixHudRules.newRound(42.5)
	for _ = 1, MixConfig.Report.MaxOffsets do
		check(MixHudRules.addTap(round, 0.05), "room")
	end
	check(not MixHudRules.addTap(round, 0.05), "full")
	check(round.offsetsMs[1] == 0.05 * MixConfig.Report.MsPerSecond, "in milliseconds")
	local fresh = MixHudRules.newRound(1)
	MixHudRules.finish(fresh, nil)
	check(not MixHudRules.addTap(fresh, 0.01), "sent rounds take no tap")
end)

test("a round is reported once, with the drop when there is one", function()
	local round = MixHudRules.newRound(42.5)
	MixHudRules.addTap(round, -0.02)
	local report = MixHudRules.finish(round, 80)
	check(report ~= nil, "first call reports")
	local r = report :: { [string]: unknown }
	check(r[MixNames.Field.TrackStart] == 42.5, "the track start as given")
	check(r[MixNames.Field.DropMs] == 80, "the drop")
	check((r[MixNames.Field.OffsetsMs] :: { number })[1] == -0.02 * MixConfig.Report.MsPerSecond, "the offset")
	check(MixHudRules.finish(round, 80) == nil, "second call is nil")
	local without = MixHudRules.finish(MixHudRules.newRound(1), nil) :: { [string]: unknown }
	check(without[MixNames.Field.DropMs] == nil, "no press, no dropMs")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("FAIL " .. table.concat(failed, ", "))
end
