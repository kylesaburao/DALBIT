--!strict
-- Offline tests for where the table tablet's screen parts stand (ReplicatedStorage/DalbitFood/TabletLayout.luau; brief
-- 36 panel 12) with the content model (TabletScreen.content). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/tabletlayout.luau
-- The sizes and words are the tests' own (not Kit's), so the expectations don't move when Kit is tuned. It prints one
-- line per test and ends with the totals; it exits with an error when a test fails.
local TabletLayout = require("../TabletLayout")
local TabletScreen = require("../TabletScreen")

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
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local W = {
	TableFormat = "T-%s",
	Menu = "MNU",
	OnItsWay = "COMING",
	ThankYou = "THANKS",
	Wordmark = "MARK",
	TapToOrder = "TAP",
	Total = "ZERO",
}
local SCREEN, PART = TabletScreen.SCREEN, TabletLayout.PART
local S: TabletLayout.Sizes = {
	frameInset = 4,
	edge = 10,
	headerH = 10,
	gap = 5,
	glyph = 20,
	buttonW = 80,
	buttonH = 30,
	hintH = 10,
	messageH = 15,
	subH = 10,
	figureH = 40,
}
local function noGlyph(): TabletLayout.Sizes
	local t = table.clone(S)
	t.glyph = nil
	return t
end

local function boxes(placed: TabletLayout.Placed): { [string]: TabletLayout.Box }
	local by = {}
	for _, b in placed.boxes do
		eq(by[b.part], nil, "one box per part " .. b.part)
		by[b.part] = b
	end
	return by
end

test("need: across, the edges, the glyph column and the widest text; down, the header and the tallest stack", function()
	-- stacks: menu 30 + 5 + 10 = 45; on its way 15 + 5 + 10 = 30; thank you 15 + 5 + 40 = 60
	local w, h = TabletLayout.need(S, 100)
	eq(w, 10 + 10 + 20 + 5 + 100, "across")
	eq(h, 10 + 10 + 10 + 5 + 60, "down")
	local w2 = TabletLayout.need(noGlyph(), 100)
	eq(w2, 120, "no glyph: no column")
end)

test("pixelsPerStud: wide enough and tall enough", function()
	-- need 145 by 95
	eq(TabletLayout.pixelsPerStud(1, 1, S, 100), 145, "a square face: width rules")
	eq(TabletLayout.pixelsPerStud(2, 0.5, S, 100), 190, "a wide, short face: height rules")
end)

test("place Menu: header, the glyph at the body's left, the block beside it centred", function()
	local c = TabletScreen.content(SCREEN.Menu, 12, nil, W)
	local placed = TabletLayout.place(c, 200, 100, S)
	local by = boxes(placed)
	eq(placed.fits, true, "fits")
	eq(by.Wordmark.x, 10, "wordmark at the edge")
	eq(by.Wordmark.y, 10, "wordmark top")
	eq(by.Wordmark.w, 180, "header across the edges")
	eq(by.TableName.y, 10, "table name on the header row")
	-- the body: from 25 down to 90, 65 tall
	eq(by.Glyph.x, 10, "glyph at the body's left")
	eq(by.Glyph.y, 25 + (65 - 20) / 2, "glyph centred on the body")
	-- the block: from 35, 155 wide; the stack 45 tall
	eq(by.Button.y, 25 + (65 - 45) / 2, "stack centred on the body")
	eq(by.Button.x, 35 + (155 - 80) / 2, "button centred in the block")
	eq(by.Hint.x, 35, "hint across the block")
	eq(by.Hint.w, 155, "hint as wide as the block")
	eq(by.Hint.y, by.Button.y + 30 + 5, "hint a gap under the button")
	eq(placed.frame.x, 4, "frame inset")
	eq(placed.frame.w, 192, "frame across")
	eq(placed.frame.h, 92, "frame down")
end)

test("place: no number, no table name box; no glyph size, the block takes the body's width", function()
	local by = boxes(TabletLayout.place(TabletScreen.content(SCREEN.Menu, nil, nil, W), 200, 100, noGlyph()))
	eq(by.TableName, nil, "no table name")
	eq(by.Glyph, nil, "no glyph")
	eq(by.Hint.x, 10, "block from the edge")
	eq(by.Hint.w, 180, "block across the body")
end)

test("place ThankYou: no glyph column, the figure under the message; fits says when it runs out", function()
	local placed = TabletLayout.place(TabletScreen.content(SCREEN.ThankYou, 1, nil, W), 200, 100, S)
	local by = boxes(placed)
	eq(by.Glyph, nil, "no glyph")
	eq(by.Message.x, 10, "block from the edge: no glyph column")
	eq(by.Figure.y, by.Message.y + 20, "figure under the message")
	eq(placed.fits, true, "60 in a 65 body")
	local short = TabletLayout.place(TabletScreen.content(SCREEN.ThankYou, 1, nil, W), 200, 80, S)
	eq(short.fits, false, "60 in a 45 body")
	eq(boxes(short).Message.y, 25, "never above the body")
	local nw, nh = TabletLayout.need(S, 100)
	eq(TabletLayout.place(TabletScreen.content(SCREEN.ThankYou, 1, nil, W), nw, nh, S).fits, true, "need's size fits")
end)

test("place OnItsWay: the glyph beside the message and the order line", function()
	local by = boxes(TabletLayout.place(TabletScreen.content(SCREEN.OnItsWay, 1, "2 X A", W), 200, 100, S))
	eq(by.Glyph ~= nil and by.Message ~= nil and by.Sub ~= nil, true, "glyph, message, line")
	eq(by.Message.x, 35, "message beside the glyph")
	eq(by.Sub.y, by.Message.y + 20, "line under the message")
end)

test("PART: the names", function()
	for name, value in PART do
		eq(value, name, "part " .. name)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
