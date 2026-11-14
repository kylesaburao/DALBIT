--!strict
-- Offline test of the DJ list header's boxes and the list close (studio/player/client/MixListHeaderRules.luau): the close
-- button at the row's right end, the note left of it, the title in the rest, no two overlapping at the desktop, 844x390 and
-- 667x375 panel widths, and a close that leaves no list open and touches no deck state. Run from the repo root:
--     luau studio/player/tests/mix_list_header.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../client/MixListHeaderRules")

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local ROW_H, PAD, NOTE_W = 44, 8, 90
for _, inner in { 520, 330, 300, 220 } do
	test(`boxes at inner width {inner} do not overlap`, function()
		local b = Rules.header(inner, PAD, ROW_H, NOTE_W)
		check(b.close.x + b.close.w == inner, "close at the right end")
		check(b.close.w == ROW_H, "close is a square")
		check(b.note.x + b.note.w + PAD <= b.close.x, "note left of close with a gap")
		check(b.title.x + b.title.w + PAD <= b.note.x, "title left of note with a gap")
		check(b.title.x >= 0 and b.note.x >= 0, "inside the list")
	end)
end

test("a note wider than the room is cut, not overlapping", function()
	local b = Rules.header(200, PAD, ROW_H, 1000)
	check(b.note.x + b.note.w + PAD <= b.close.x, "note cut before the close")
	check(b.title.w >= 0, "title width not negative")
end)

test("an empty note leaves the title the room", function()
	local b = Rules.header(300, PAD, ROW_H, 0)
	check(b.title.x + b.title.w + PAD <= b.close.x, "title clear of the close")
end)

test("closing leaves no list open", function()
	local after = Rules.closed({ deck = "A", picker = true })
	check(after.deck == nil and after.picker == false, "closed")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
