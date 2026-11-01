-- Offline tests for the NPC efficiency review's B4: the state that grew with uptime is pruned when its ticket or
-- player ends. TicketGroups.prune keeps LifeState's ticketGroup to the kitchen's tickets; FriendCache keeps the host
-- desk's friend answers per pair and drops a player's pairs as they leave, an answer arriving after that included.
-- Run from the repo root:
--     luau studio/npc/tests/prunes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The ids, times and
-- retry gap below are the tests' own (not Kit's), and every expected value is worked by hand.
local TicketGroups = require("../TicketGroups")
local FriendCache = require("../FriendCache")

-- ---------------------------------------------------------------- harness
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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local RETRY = 30

-- ---------------------------------------------------------------- TicketGroups
test("TicketGroups.prune: an entry whose ticket left the kitchen goes; the kitchen's own stay", function()
	local g1, g2 = { key = "T1" }, { key = "T2" }
	local groups = { [1] = g1, [2] = g2, [3] = g1 }
	-- tickets 1 and 3 still in the kitchen; 2 dropped with its meal
	local dropped = TicketGroups.prune(groups, { { id = 1 }, { id = 3 } })
	eq(dropped, 1, "dropped")
	eq(groups[1], g1, "ticket 1 kept")
	eq(groups[2], nil, "ticket 2 gone")
	eq(groups[3], g1, "ticket 3 kept")
end)

test("TicketGroups.prune: an empty kitchen empties it; nothing to prune drops nothing", function()
	local groups = { [4] = {}, [5] = {} }
	eq(TicketGroups.prune(groups, {}), 2, "both")
	eq(next(groups), nil, "empty")
	eq(TicketGroups.prune({}, { { id = 1 } }), 0, "none")
end)

-- ---------------------------------------------------------------- FriendCache
test("FriendCache.read: asks a pair once, in either order, until its answer", function()
	local c = FriendCache.new()
	local value, ask = FriendCache.read(c, 10, 20, 0, RETRY)
	eq(value, false, "no answer yet")
	eq(ask, true, "asked")
	value, ask = FriendCache.read(c, 20, 10, 1, RETRY)
	eq(ask, false, "being asked: not asked again, either order")
	FriendCache.answer(c, 10, 20, true, 2)
	value, ask = FriendCache.read(c, 10, 20, 100, RETRY)
	eq(value, true, "a yes")
	eq(ask, false, "a yes is kept")
end)

test("FriendCache.read: a no is asked again after the retry gap", function()
	local c = FriendCache.new()
	FriendCache.read(c, 1, 2, 0, RETRY)
	FriendCache.answer(c, 1, 2, false, 5)
	local _, ask = FriendCache.read(c, 1, 2, 5 + RETRY - 1, RETRY)
	eq(ask, false, "inside the gap")
	_, ask = FriendCache.read(c, 1, 2, 5 + RETRY, RETRY)
	eq(ask, true, "at the gap")
end)

test("FriendCache.forget: a leaving player's pairs go, the others stay", function()
	local c = FriendCache.new()
	FriendCache.read(c, 1, 2, 0, RETRY)
	FriendCache.read(c, 3, 1, 0, RETRY)
	FriendCache.read(c, 2, 3, 0, RETRY)
	eq(FriendCache.forget(c, 1), 2, "player 1's two pairs")
	local _, ask = FriendCache.read(c, 2, 3, 1, RETRY)
	eq(ask, false, "pair 2-3 kept, still being asked")
	eq(FriendCache.forget(c, 99), 0, "a player in no pair")
end)

test("FriendCache.answer: an answer arriving after the player left adds nothing back", function()
	local c = FriendCache.new()
	FriendCache.read(c, 1, 2, 0, RETRY)
	FriendCache.forget(c, 2)
	FriendCache.answer(c, 1, 2, true, 3)
	eq(next(c), nil, "empty")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
