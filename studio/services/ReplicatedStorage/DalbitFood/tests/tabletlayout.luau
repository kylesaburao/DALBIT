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
	width = 200,
	inset = 10,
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

local function boxes(placed: TabletLayout.Placed): { [string]: TabletLayout.Box }
	local by = {}
	for _, b in placed.boxes do
		eq(by[b.part], nil, "one box per part " .. b.part)
		by[b.part] = b
	end
	return by
end

test("need: the header, a gap, the tallest stack and the bottom inset", function()
	-- menu 20 + 5 + 30 + 5 + 10 = 70; on its way 20 + 5 + 15 + 5 + 10 = 55; thank you 15 + 5 + 40 = 60
	eq(TabletLayout.need(S), 10 + 10 + 5 + 70 + 10, "with a glyph")
	local noGlyph = table.clone(S)
	noGlyph.glyph = nil
	-- menu 30 + 5 + 10 = 45; on its way 30; thank you 60
	eq(TabletLayout.need(noGlyph), 10 + 10 + 5 + 60 + 10, "no glyph: the thank-you is tallest")
end)

test("pixelsPerStud: wide enough and tall enough", function()
	eq(TabletLayout.pixelsPerStud(2, 1, S), 105, "a landscape screen: height rules (105 / 1 > 200 / 2)")
	eq(TabletLayout.pixelsPerStud(1, 2, S), 200, "a portrait screen: width rules")
end)

test("place Menu: header row, then glyph, button, hint centred and Gap apart", function()
	local c = TabletScreen.content(SCREEN.Menu, 12, nil, W)
	local placed = TabletLayout.place(c, 200, 200, S)
	local by = boxes(placed)
	eq(placed.fits, true, "fits")
	eq(by.Wordmark.x, 10, "wordmark inset")
	eq(by.Wordmark.y, 10, "wordmark top")
	eq(by.Wordmark.w, 180, "header across the insets")
	eq(by.TableName.y, 10, "table name on the header row")
	eq(by.Glyph.y, (200 - 70) / 2, "stack centred")
	eq(by.Glyph.x, 90, "glyph centred across")
	eq(by.Button.y, by.Glyph.y + 20 + 5, "button a gap under the glyph")
	eq(by.Button.x, 60, "button centred across")
	eq(by.Hint.y, by.Button.y + 30 + 5, "hint a gap under the button")
	eq(by.Message, nil, "no message")
end)

test("place: no number, no table name box; no glyph size, no glyph row", function()
	local noGlyph = table.clone(S)
	noGlyph.glyph = nil
	local by = boxes(TabletLayout.place(TabletScreen.content(SCREEN.Menu, nil, nil, W), 200, 200, noGlyph))
	eq(by.TableName, nil, "no table name")
	eq(by.Glyph, nil, "no glyph")
	eq(by.Button.y, (200 - 45) / 2, "the rest close up and centre")
end)

test("place: the stack never rides up into the header, and fits says when it runs out", function()
	local c = TabletScreen.content(SCREEN.Menu, 12, nil, W)
	local placed = TabletLayout.place(c, 200, 90, S)
	local by = boxes(placed)
	eq(by.Glyph.y, 10 + 10 + 5, "a gap under the header")
	eq(placed.fits, false, "70 tall from 25 runs past 80")
	eq(TabletLayout.place(c, 200, TabletLayout.need(S), S).fits, true, "need's height fits")
end)

test("place OnItsWay and ThankYou: their rows in order", function()
	local by = boxes(TabletLayout.place(TabletScreen.content(SCREEN.OnItsWay, 1, "2 X A", W), 200, 200, S))
	eq(by.Glyph ~= nil and by.Message ~= nil and by.Sub ~= nil, true, "glyph, message, line")
	eq(by.Message.y, by.Glyph.y + 25, "message under the glyph")
	eq(by.Sub.y, by.Message.y + 20, "line under the message")
	local ty = boxes(TabletLayout.place(TabletScreen.content(SCREEN.ThankYou, 1, nil, W), 200, 200, S))
	eq(ty.Figure.y, ty.Message.y + 20, "figure under the message")
	eq(ty.Figure.h, 40, "figure row")
	eq(ty.Glyph, nil, "no glyph")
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
