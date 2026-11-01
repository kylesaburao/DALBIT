-- Offline tests for the DESK panel's rows (DeskRows): a free room, a free room while the player holds another, the
-- player's own booking and another player's (with which BOOK is faint), and who holds a booking. Run from the repo
-- root:
--     luau studio/npc/tests/deskrows.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local DeskRows = require("../client/DeskRows")
local PartyNames = require("../client/PartyNames")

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

local function eq(got: any, want: any, what: string)
	if got ~= want then
		error(string.format("%s: got %s, want %s", what, tostring(got), tostring(want)), 2)
	end
end

local ME, OTHER = 101, 202
local S, A, ST = DeskRows.Status, DeskRows.Action, PartyNames.State

test("free: FREE, BOOK at rest, a press books", function()
	local function check(r: DeskRows.Row)
		eq(r.status, S.Free, "status")
		eq(r.action, A.Book, "action")
		eq(r.state, ST.Rest, "state")
		eq(r.strong, false, "strong")
		eq(r.faint, false, "faint")
		eq(r.send, A.Book, "send")
	end
	check(DeskRows.row(0, ME, false))
	check(DeskRows.row(nil, ME, false))
end)

test("free while holding another: BOOK unavailable and faint, a press does nothing", function()
	local r = DeskRows.row(0, ME, true)
	eq(r.status, S.Free, "status")
	eq(r.action, A.Book, "action")
	eq(r.state, ST.Unavailable, "state")
	eq(r.faint, true, "faint")
	eq(r.send, nil, "send")
end)

test("mine: BOOKED | YOU at full strength, RELEASE lit, a press releases", function()
	local r = DeskRows.row(ME, ME, true)
	eq(r.status, S.BookedYou, "status")
	eq(r.action, A.Release, "action")
	eq(r.state, ST.Lit, "state")
	eq(r.strong, true, "strong")
	eq(r.faint, false, "faint")
	eq(r.send, A.Release, "send")
end)

test("theirs: BOOKED, BOOK unavailable and faint, a press does nothing, holding or not", function()
	for _, holding in { false, true } do
		local r = DeskRows.row(OTHER, ME, holding)
		eq(r.status, S.Booked, "status")
		eq(r.action, A.Book, "action")
		eq(r.state, ST.Unavailable, "state")
		eq(r.strong, false, "strong")
		eq(r.faint, true, "faint")
		eq(r.send, nil, "send")
	end
end)

test("holds: only the player's own booking counts", function()
	eq(DeskRows.holds({ 0, OTHER, 0 }, ME), false, "none")
	eq(DeskRows.holds({ 0, ME }, ME), true, "mine")
	eq(DeskRows.holds({}, ME), false, "empty")
	eq(DeskRows.isFree(0), true, "0")
	eq(DeskRows.isFree(nil), true, "nil")
	eq(DeskRows.isFree(OTHER), false, "booked")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
