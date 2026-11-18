--!strict
-- Offline tests for where the table tablet's screen parts stand (ReplicatedStorage/DalbitFood/TabletLayout.luau; brief
-- 36 panel 12) with the content model (TabletScreen.content), and how the layout lies on the screen part's Top face
-- (TabletLayout.topFace and toFace: along the face's long side, its frame the face less its inset). Run from the repo
-- root:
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
	rowsH = 25, -- two rows of 10, 5 apart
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

-- within a hair: the quarter turn goes through cos and sin
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("sizes: the edge is the frame's inset, its ring and its padding; the rows and the button from Display", function()
	local T = { FrameInset = 4, FramePadding = 3, Gap = 5, MessageHeight = 15, FigureHeight = 40 }
	local D = { RingWidth = 2, LabelHeight = 10, RowActionWidth = 80, ChipHeight = 30, RowGap = 5 }
	local got = TabletLayout.sizes(T, D, 20, 2)
	eq(got.frameInset, 4, "frame inset")
	eq(got.edge, 4 + 2 + 3, "edge")
	eq(got.glyph, 20, "glyph")
	eq(got.buttonW, 80, "button width")
	eq(got.figureH, 40, "figure row")
	eq(got.rowsH, 25, "a two-row summary page: two label rows and one row gap")
	eq(TabletLayout.sizes(T, D, 20).rowsH, 0, "no page rows given")
	eq(TabletLayout.sizes(T, D, nil).glyph, nil, "no glyph")
end)

test(
	"place ThankYou with a summary page: the rows' box under the message, and need is no taller than the figure's",
	function()
		-- catches a summary page taller than THANK YOU's figure body, which would shrink every tablet's text (pixelsPerStud)
		local summary = TabletScreen.content(SCREEN.ThankYou, 3, nil, {
			TableFormat = W.TableFormat,
			Menu = W.Menu,
			OnItsWay = W.OnItsWay,
			ThankYou = W.ThankYou,
			Wordmark = W.Wordmark,
			TapToOrder = W.TapToOrder,
			Total = W.Total,
		}, { title = "SUMMARY", rows = { { label = "A", value = "1" }, { label = "B", value = "2" } } })
		eq(summary.message, "SUMMARY", "the page's title is the message")
		eq(summary.figure, nil, "no figure beside the rows")
		local b = boxes(TabletLayout.place(summary, 300, 200, noGlyph()))
		assert(b[PART.Rows] ~= nil and b[PART.Message] ~= nil, "message and rows")
		eq(b[PART.Rows].h, 25, "rows box")
		eq(b[PART.Rows].y, b[PART.Message].y + 15 + 5, "directly under the message, a gap down")
		eq(b[PART.Rows].w, b[PART.Message].w, "as wide as the block")
		local _, tall = TabletLayout.need(S, 100)
		eq(tall, 10 + 10 + 10 + 5 + 60, "the tallest stack is still THANK YOU with its figure")
	end
)

test("TOP_FACE: across the canvas is local -Z, down it local +X, so the picture faces the part's +Y", function()
	local r, d = TabletLayout.TOP_FACE.right, TabletLayout.TOP_FACE.down
	-- an upright picture's normal toward its viewer is its right crossed with its up (up: the canvas's -down)
	local ux, uz = -d.x, -d.z
	local rx, rz = r.x, r.z
	-- both lie in the face (no Y), so the cross product is all Y
	near(rz * ux - rx * uz, 1, "normal: the face's +Y")
end)

-- a landscape face (X its long side, as the tablet's screen part) and a square one, the tests' own sizes
-- (foodmodels.luau checks the built tablet's screen with Kit's); the layout sizes are S's above
for _, f in { { x = 2, z = 1.25 }, { x = 1, z = 1 } } do
	local name = "topFace " .. tostring(f.x) .. " by " .. tostring(f.z)
	test(name .. ": the frame lies on the face, along its long side, the face less its inset", function()
		local pps = TabletLayout.pixelsPerStud(f.x, f.z, S, 100)
		local w, h = f.x * pps, f.z * pps
		local face = TabletLayout.topFace(w, h)
		-- the canvas is the Top face's: as wide as local Z, as tall as local X
		near(face.canvasW, f.z * pps, "canvas width along Z")
		near(face.canvasH, f.x * pps, "canvas height along X")
		near(face.cx, face.canvasW / 2, "root centred across")
		near(face.cy, face.canvasH / 2, "root centred down")
		eq(face.w, w, "root as wide as the layout")
		eq(face.h, h, "root as tall as the layout")
		-- the layout's frame on the face: its corners at the face's half extents less the inset, on every side
		local frame = TabletLayout.place({}, w, h, S).frame
		local inset = S.frameInset / pps
		local x0, z0 = TabletLayout.toFace(face, frame.x, frame.y)
		local x1, z1 = TabletLayout.toFace(face, frame.x + frame.w, frame.y + frame.h)
		near(x0 / pps, -(f.x / 2 - inset), "frame's left edge, local X")
		near(x1 / pps, f.x / 2 - inset, "frame's right edge, local X")
		near(z0 / pps, -(f.z / 2 - inset), "frame's top edge up the slab, local -Z")
		near(z1 / pps, f.z / 2 - inset, "frame's bottom edge, local +Z")
		-- the layout's right runs along local +X and its down along local +Z (the header row up the slab)
		local ax, az = TabletLayout.toFace(face, frame.x + 1, frame.y)
		near(ax - x0, 1, "layout right is local +X")
		near(az - z0, 0, "layout right has no Z")
		local bx, bz = TabletLayout.toFace(face, frame.x, frame.y + 1)
		near(bx - x0, 0, "layout down has no X")
		near(bz - z0, 1, "layout down is local +Z")
	end)
end

test("PART: the names", function()
	for name, value in PART do
		eq(value, name, "part " .. name)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
