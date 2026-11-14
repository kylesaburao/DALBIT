--!strict
-- Offline test of when the hall DJ panel holds movement still (studio/player/client/MixPanelMoveHoldRules.luau,
-- MixPanelMoveHold's pure part): held while the panel is open and the character alive, and the one switch that makes
-- the controls match, thrown once per change and never an Enable the owner didn't earn. The controls' own calls are
-- Roblox glue, not run here. Run from the repo root:
--     luau studio/player/tests/mix_panel_move_hold.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../client/MixPanelMoveHoldRules")

local ACTION = Rules.Action

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("held only while the panel is open and the character alive", function()
	eq(Rules.held(true, true), true, "open and alive")
	eq(Rules.held(false, true), false, "panel closed or no deck")
	eq(Rules.held(true, false), false, "dead")
	eq(Rules.held(false, false), false, "closed and dead")
end)

test("the controls are disabled once when the hold starts", function()
	eq(Rules.action(true, false), ACTION.Disable, "start")
	eq(Rules.action(true, true), nil, "already off: nothing more")
end)

test("the controls are enabled only when this owner disabled them", function()
	eq(Rules.action(false, true), ACTION.Enable, "release")
	eq(Rules.action(false, false), nil, "never held: no Enable")
end)

test("a sequence open, die, respawn, close switches in matched pairs", function()
	local off = false
	local log = {}
	local function step(open: boolean, alive: boolean)
		local a = Rules.action(Rules.held(open, alive), off)
		if a == ACTION.Disable then
			off = true
		elseif a == ACTION.Enable then
			off = false
		end
		table.insert(log, a or "-")
	end
	step(true, true)
	step(true, true)
	step(true, false)
	step(true, false)
	step(true, true)
	step(false, true)
	step(false, true)
	eq(table.concat(log, ","), "Disable,-,Enable,-,Disable,Enable,-", "switches")
	eq(off, false, "ends on")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
