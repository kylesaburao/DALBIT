--!strict
-- Offline tests for the held station prompt's once-per-hold latch (studio/player/client/WorkHoldPress.luau): a release
-- sends one Do, a full hold sends one Do whichever of its two events comes first, and a finish with no hold begun sends
-- none. Run from the repo root:
--     luau studio/player/tests/work_hold_press.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WorkHoldPress = require("../client/WorkHoldPress")

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

test("begin then release sends one Do", function()
	local l = WorkHoldPress.new()
	l.began()
	assert(l.finish() == true)
	assert(l.finish() == false)
end)

test("begin, trigger, then the ended event sends one Do", function()
	local l = WorkHoldPress.new()
	l.began()
	assert(l.finish() == true)
	assert(l.finish() == false)
end)

test("a finish with no hold begun sends none", function()
	local l = WorkHoldPress.new()
	assert(l.finish() == false)
end)

test("each hold sends its own Do", function()
	local l = WorkHoldPress.new()
	l.began()
	assert(l.finish() == true)
	l.began()
	assert(l.finish() == true)
	assert(l.finish() == false)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
