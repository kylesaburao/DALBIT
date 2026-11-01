--!strict
-- Offline tests for the shared warn-once SayOnce (ReplicatedStorage.DalbitShared.SayOnce). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitShared/tests/sayonce.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SayOnce = require("../SayOnce")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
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

local function recorder(): ({ string }, SayOnce.Warn)
	local out: { string } = {}
	return out, function(message: string)
		table.insert(out, message)
	end
end

test("a reason warns the first time, then stays quiet", function()
	local out, warn = recorder()
	local say = SayOnce.new(warn)
	say("a", "first")
	say("a", "second")
	say("a", "third")
	eq(#out, 1, "one warning")
	eq(out[1], "first", "the first message")
end)

test("each reason warns once on its own", function()
	local out, warn = recorder()
	local say = SayOnce.new(warn)
	say("a", "a1")
	say("b", "b1")
	say("a", "a2")
	say("b", "b2")
	eq(table.concat(out, ","), "a1,b1", "one per reason, in order")
end)

test("each say keeps its own record", function()
	local out, warn = recorder()
	local one, two = SayOnce.new(warn), SayOnce.new(warn)
	one("a", "one")
	two("a", "two")
	eq(table.concat(out, ","), "one,two", "a new say hears a reason again")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("sayonce tests failed: " .. table.concat(failed, ", "))
end
