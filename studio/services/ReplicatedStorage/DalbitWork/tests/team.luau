--!strict
-- Offline tests for the TEAM bonus's chain book (TeamRules, brief 61 item 43). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitWork/tests/team.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The config is the tests'
-- own, so a change to Kit's never changes what the rules are held to.
local TeamRules = require("../TeamRules")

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
local function list(t: { number }): string
	local s = {}
	for _, n in t do
		table.insert(s, tostring(n))
	end
	return table.concat(s, ",")
end

local CFG: TeamRules.Config = { MinPlayers = 2, Gap = 60, KeepSeconds = 1000 }

test("cook to server: two distinct players are both paid, in the order they touched", function()
	local b = TeamRules.new(CFG)
	b.touch(1, 11, 0)
	b.touch(1, 12, 5)
	eq(list(b.settle(1, nil, 10)), "11,12", "paid")
end)

test("a server to a player diner counts; the diner comes last and is paid", function()
	local b = TeamRules.new(CFG)
	b.touch(1, 12, 0)
	eq(list(b.settle(1, 13, 10)), "12,13", "server and diner")
end)

test("one player alone earns nothing: a cook delivering to an NPC party, a carrier serving themselves", function()
	local b = TeamRules.new(CFG)
	b.touch(1, 11, 0)
	eq(#b.settle(1, nil, 10), 0, "a lone cook")
	b.touch(2, 12, 0)
	eq(#b.settle(2, 12, 10), 0, "a carrier at their own seat is one player")
end)

test("a carrier who is the diner counts once, and the cook beside them still makes a team of two", function()
	local b = TeamRules.new(CFG)
	b.touch(1, 11, 0)
	b.touch(1, 12, 3)
	eq(list(b.settle(1, 12, 10)), "11,12", "the diner is not added twice")
end)

test("a dish pays once: settling it again pays nothing", function()
	local b = TeamRules.new(CFG)
	b.touch(1, 11, 0)
	b.touch(1, 12, 1)
	eq(#b.settle(1, nil, 5), 2, "first")
	eq(#b.settle(1, nil, 6), 0, "again")
	eq(b.size(), 0, "forgotten")
end)

test("a player is paid at most once each Gap seconds, though the chain still counts them", function()
	local b = TeamRules.new(CFG)
	b.touch(1, 11, 0)
	b.touch(1, 12, 0)
	eq(list(b.settle(1, nil, 10)), "11,12", "first dish")
	b.paid(11, 10)
	b.paid(12, 10)
	b.touch(2, 11, 20)
	b.touch(2, 13, 20)
	eq(list(b.settle(2, nil, 30)), "13", "11 is inside the gap, 13 is paid")
	b.paid(13, 30)
	b.touch(3, 11, 60)
	b.touch(3, 13, 60)
	eq(list(b.settle(3, nil, 70)), "11", "11 again at exactly the gap after 10, 13 not yet")
end)

test("a chain with a player held back by the gap still counts the players, so the others are paid", function()
	local b = TeamRules.new(CFG)
	b.touch(1, 11, 0)
	b.touch(1, 12, 0)
	b.settle(1, nil, 1)
	b.paid(11, 1)
	b.paid(12, 1)
	b.touch(2, 11, 2)
	b.touch(2, 13, 2)
	eq(list(b.settle(2, nil, 3)), "13", "the paid player is left out, not the chain")
end)

test("a settle for a ticket nobody touched pays a diner alone nothing, and does not fail", function()
	local b = TeamRules.new(CFG)
	eq(#b.settle(99, 5, 0), 0, "one diner")
	eq(#b.settle(100, nil, 0), 0, "nobody")
end)

test("a chain never delivered is dropped after KeepSeconds, by the next touch", function()
	local b = TeamRules.new(CFG)
	b.touch(1, 11, 0)
	eq(b.size(), 1, "held")
	b.touch(2, 12, 2000)
	eq(b.size(), 1, "the old one is gone")
	eq(#b.settle(1, 13, 2001), 0, "its hands are forgotten")
end)

test("a settle alone starts no Gap: a player whose pay never landed is paid on the next chain", function()
	local b = TeamRules.new(CFG)
	b.touch(1, 11, 0)
	b.touch(1, 12, 0)
	eq(list(b.settle(1, nil, 10)), "11,12", "settled, grant refused or the player gone")
	b.touch(2, 11, 11)
	b.touch(2, 12, 11)
	eq(list(b.settle(2, nil, 12)), "11,12", "no pay landed, so no Gap")
end)

test("a paid entry is dropped once older than the Gap, and a player who left loses theirs", function()
	local b = TeamRules.new(CFG)
	b.paid(11, 0)
	b.paid(12, 10)
	b.paid(13, 100) -- 11 and 12 are older than the Gap: pruned here
	b.touch(1, 11, 100)
	b.touch(1, 13, 100)
	eq(list(b.settle(1, nil, 101)), "11", "11 is free again, 13 is inside its Gap")
	b.leave(13)
	b.touch(2, 13, 102)
	b.touch(2, 14, 102)
	eq(list(b.settle(2, nil, 103)), "13,14", "a player who left has no Gap")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, "; "))
end
