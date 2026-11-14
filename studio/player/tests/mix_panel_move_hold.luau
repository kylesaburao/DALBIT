--!strict
-- Offline test of when the hall DJ panel holds movement still (studio/player/client/MixPanelMoveHoldRules.luau,
-- MixPanelMoveHold's pure part): held while the panel is open and the character alive, and the one switch that makes
-- the hold match, thrown once per change and never a Release the owner didn't earn. The binds
-- are Roblox glue, not run here. Run from the repo root:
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

test("the hold starts once when the hold starts", function()
	eq(Rules.action(true, false), ACTION.Hold, "start")
	eq(Rules.action(true, true), nil, "already held: nothing more")
end)

test("the hold is released only when this owner holds", function()
	eq(Rules.action(false, true), ACTION.Release, "release")
	eq(Rules.action(false, false), nil, "never held: no Release")
end)

test("a sequence open, die, respawn, close switches in matched pairs", function()
	local held = false
	local log = {}
	local function step(open: boolean, alive: boolean)
		local a = Rules.action(Rules.held(open, alive), held)
		if a == ACTION.Hold then
			held = true
		elseif a == ACTION.Release then
			held = false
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
	eq(table.concat(log, ","), "Hold,-,Release,-,Hold,Release,-", "switches")
	eq(held, false, "ends on")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
