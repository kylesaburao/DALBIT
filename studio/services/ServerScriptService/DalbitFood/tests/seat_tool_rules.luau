--!strict
-- Offline tests for the seated tools' state machine (ServerScriptService/DalbitFood/SeatToolRules.luau, brief 74 item
-- 35): each state and event once. Sitting at a grill table gives CHOPSTICKS and SCISSORS, at a table with no grill
-- CHOPSTICKS alone; a move to another seat gives and takes only the difference; standing takes all; standing while away
-- changes nothing; a Sat with tools that went with an old character gives them again; a malformed event keeps the
-- state. Pure: no Kit. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/seat_tool_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SeatToolRules = require("../SeatToolRules")
local ToolNames = require("../../../ReplicatedStorage/DalbitFood/ToolNames")

local GEAR, STATE, EVENT = ToolNames.GEAR, SeatToolRules.STATE, SeatToolRules.EVENT
local KEY, OTHER = "Grill_1", "Tablet_2"

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end
local function list(t: { SeatToolRules.Gear }): string
	return table.concat(t, ",")
end

local function sat(key: string?, grill: boolean): SeatToolRules.Event
	return { kind = EVENT.Sat, key = key, grill = grill }
end
local STOOD: SeatToolRules.Event = { kind = EVENT.Stood }

test("away + Sat at a grill: CHOPSTICKS then SCISSORS", function()
	local step = SeatToolRules.step(SeatToolRules.away(), sat(KEY, true))
	eq(step.state.kind, STATE.Seated, "state")
	eq(step.state.key, KEY, "key")
	eq(list(step.give), list({ GEAR.Chopsticks, GEAR.Scissors }), "give")
	eq(#step.take, 0, "take")
end)

test("away + Sat with no grill: CHOPSTICKS alone", function()
	local step = SeatToolRules.step(SeatToolRules.away(), sat(OTHER, false))
	eq(list(step.give), GEAR.Chopsticks, "give")
	eq(list(step.state.gear), GEAR.Chopsticks, "held")
end)

test("seated + Sat elsewhere: only the difference moves", function()
	local first = SeatToolRules.step(SeatToolRules.away(), sat(KEY, true))
	local moved = SeatToolRules.step(first.state, sat(OTHER, false))
	eq(moved.state.key, OTHER, "key")
	eq(#moved.give, 0, "give")
	eq(list(moved.take), GEAR.Scissors, "take")
	local back = SeatToolRules.step(moved.state, sat(KEY, true))
	eq(list(back.give), GEAR.Scissors, "give back")
	eq(#back.take, 0, "take back")
end)

test("seated + Stood: away, every tool taken", function()
	local first = SeatToolRules.step(SeatToolRules.away(), sat(KEY, true))
	local stood = SeatToolRules.step(first.state, STOOD)
	eq(stood.state.kind, STATE.Away, "state")
	eq(stood.state.key, nil, "key")
	eq(list(stood.take), list({ GEAR.Chopsticks, GEAR.Scissors }), "take")
	eq(#stood.give, 0, "give")
end)

test("away + Stood: nothing", function()
	local step = SeatToolRules.step(SeatToolRules.away(), STOOD)
	eq(step.state.kind, STATE.Away, "state")
	eq(#step.give + #step.take, 0, "no change")
end)

test("have: tools gone with an old character are given again", function()
	local first = SeatToolRules.step(SeatToolRules.away(), sat(KEY, true))
	local again = SeatToolRules.step(first.state, sat(KEY, true), {})
	eq(list(again.give), list({ GEAR.Chopsticks, GEAR.Scissors }), "give")
end)

test("a Sat with no key keeps the state", function()
	local first = SeatToolRules.step(SeatToolRules.away(), sat(KEY, true))
	local bad = SeatToolRules.step(first.state, sat(nil, false))
	eq(bad.state.key, KEY, "key")
	eq(#bad.give + #bad.take, 0, "no change")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
