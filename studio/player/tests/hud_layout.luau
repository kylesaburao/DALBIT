-- Offline tests for the shared HUD components' geometry (studio/player/client/HudLayout.luau) against the spec's worked
-- numbers in docs/ui-spec/moonlight-hud/docs/calculations.md: each test's inputs and expected results are that doc's
-- figures (sections named per test), so the literals here are the spec's examples, not the game's values (those are
-- Kit.Display's, read by the components). Run from the repo root:
--     luau studio/player/tests/hud_layout.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HudLayout = require("../client/HudLayout")

local passed, failed = 0, {}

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

local function near(actual: number, expected: number, what: string, tolerance: number?)
	if math.abs(actual - expected) > (if tolerance ~= nil then tolerance else 1e-9) then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- calculations section 3: options 32 px, 4 px apart, 4 px padding, 2 px border
local OPTION, GAP, PADDING, BORDER = 32, 4, 4, 2
-- the thumb's minimum share (the spec's 12%)
local THUMB_MIN = 0.12
-- calculations section 6: a 20 px knob
local KNOB = 20

test("list box: 3 rows of 32 with 4 padding and 2 border is 116 px", function()
	near(HudLayout.listHeight(3, OPTION, GAP, PADDING, BORDER), 116, "height")
end)

test("scrollbar thumb: the spec's table", function()
	local h, t = HudLayout.thumb(3, 6, 1, THUMB_MIN)
	near(h, 0.5, "MUSIC HALL height")
	near(t, 0, "MUSIC HALL top")
	h, t = HudLayout.thumb(3, 9, 1, THUMB_MIN)
	near(h, 1 / 3, "MUSIC HWA height")
	near(t, 0, "MUSIC HWA top")
	h, t = HudLayout.thumb(3, 20, 12, THUMB_MIN)
	near(h, 0.15, "MUSIC ECLIPSE height")
	near(t, 0.55, "MUSIC ECLIPSE top")
	h, t = HudLayout.thumb(3, 12, 1, THUMB_MIN)
	near(h, 0.25, "VISIT height")
	near(t, 0, "VISIT top")
end)

test("scrollbar thumb: the minimum share holds on a long list; a list that fits is a full thumb", function()
	local h, t = HudLayout.thumb(3, 100, 98, THUMB_MIN)
	near(h, THUMB_MIN, "long list height")
	near(t, 1 - THUMB_MIN, "long list at its end")
	h, t = HudLayout.thumb(3, 2, 1, THUMB_MIN)
	near(h, 1, "short list height")
	near(t, 0, "short list top")
end)

test("scrollTo keeps the row in view", function()
	near(HudLayout.firstFor(12, 1, 3, 20), 10, "down to row 12")
	near(HudLayout.firstFor(2, 10, 3, 20), 2, "up to row 2")
	near(HudLayout.firstFor(11, 10, 3, 20), 10, "already in view")
	near(HudLayout.firstFor(5, 1, 3, 4), 2, "held at the last full page")
	near(HudLayout.listOffset(3, OPTION, GAP), 72, "two rows scrolled")
end)

test("slider knob stays inside the rail at v = 0 and v = 1", function()
	for _, width in { 196, 340, 100 } do
		local at0, at1 = HudLayout.knob(width, KNOB, 0), HudLayout.knob(width, KNOB, 1)
		near(at0 - KNOB / 2, 0, "left edge at 0 on " .. width)
		near(at1 + KNOB / 2, width, "right edge at 1 on " .. width)
		near(HudLayout.knob(width, KNOB, -1), at0, "held at 0")
		near(HudLayout.knob(width, KNOB, 2), at1, "held at 1")
	end
end)

test("slider: a pointer maps back to its value, held to 0..1", function()
	local width = 196
	for _, v in { 0, 0.25, 0.5, 1 } do
		near(HudLayout.valueAt(HudLayout.knob(width, KNOB, v), width, KNOB), v, "round trip " .. v)
	end
	near(HudLayout.valueAt(-50, width, KNOB), 0, "left of the rail")
	near(HudLayout.valueAt(width + 50, width, KNOB), 1, "right of the rail")
end)

test("speed notches 0.5X..2X in 0.25 steps map to v = (x - 0.5) / 1.5 and snap", function()
	local expected = { 0, 1 / 6, 1 / 3, 0.5, 2 / 3, 5 / 6, 1 }
	local snaps = {}
	for i = 0, 6 do
		local x = 0.5 + 0.25 * i
		local v = HudLayout.share(x, 0.5, 2)
		near(v, expected[i + 1], string.format("%.2fX", x))
		table.insert(snaps, v)
	end
	near(HudLayout.snap(0.3, snaps), 1 / 3, "0.3 snaps to 1X")
	near(HudLayout.snap(0.95, snaps), 1, "0.95 snaps to 2X")
	near(HudLayout.snap(0.42), 0.42, "no snaps")
end)

test("tick labels: first pinned left, last pinned right, middle centred on their notch", function()
	local width = 196
	local x, a = HudLayout.tick(1, 4, 0, width, KNOB)
	near(x, 0, "first x")
	near(a, 0, "first anchor")
	x, a = HudLayout.tick(2, 4, 1 / 3, width, KNOB)
	near(x, HudLayout.knob(width, KNOB, 1 / 3), "1X on its notch")
	near(a, 0.5, "1X centred")
	x, a = HudLayout.tick(4, 4, 1, width, KNOB)
	near(x, width, "last x")
	near(a, 1, "last anchor")
end)

test("stepper: 120 px leaves a 52 px readout (2 ring, 2 padding, 30 px buttons)", function()
	local s = HudLayout.stepper(120, 2, 2, 30)
	near(s.readout, 52, "readout")
	near(s.minusX, 4, "minus")
	near(s.readoutX, 34, "readout left")
	near(s.plusX, 86, "plus")
	near(s.plusX + s.button + 4, 120, "plus ends inside the ring and padding")
end)

test("tab tracks: the spec's cell widths and rows", function()
	near(HudLayout.tabCell(340, 5, BORDER, PADDING, GAP), 62.4, "MOON 5 tabs", 1e-6)
	near(HudLayout.tabCell(396, 3, BORDER, PADDING, GAP), 376 / 3, "menu 3 columns", 1e-6)
	near(HudLayout.tabCell(408, 4, BORDER, PADDING, GAP), 96, "staff 4 tabs", 1e-6)
	local rows, cols = HudLayout.tabRows(5)
	near(rows, 1, "one row by default")
	near(cols, 5, "all in one row")
	rows, cols = HudLayout.tabRows(5, 3)
	near(rows, 2, "5 labels in 3 columns")
	near(cols, 3, "3 columns")
	local x, y = HudLayout.tabPlace(4, 3, 100, 28, GAP)
	near(x, 0, "4th tab starts row 2")
	near(y, 32, "row 2 is one tab and a gap down")
	near(HudLayout.tabsHeight(2, 28, GAP, PADDING, BORDER), 72, "2 rows tall")
end)

test("UDim forms match the px forms on any width", function()
	for _, width in { 196, 340 } do
		for _, v in { 0, 1 / 3, 1 } do
			local scale, offset = HudLayout.knobSpan(KNOB, v)
			near(scale * width + offset, HudLayout.knob(width, KNOB, v), "knob " .. v .. " on " .. width)
		end
		for i = 1, 4 do
			local scale, offset, anchor = HudLayout.tickSpan(i, 4, (i - 1) / 3, KNOB)
			local x, a = HudLayout.tick(i, 4, (i - 1) / 3, width, KNOB)
			near(scale * width + offset, x, "tick " .. i)
			near(anchor, a, "tick anchor " .. i)
		end
		local inner = width - 2 * BORDER - 2 * PADDING
		local cell = HudLayout.tabCell(width, 3, BORDER, PADDING, GAP)
		for i = 1, 5 do
			local xs, xo, ws, wo = HudLayout.tabSpan(i, 3, GAP)
			local x = HudLayout.tabPlace(i, 3, cell, 28, GAP)
			near(xs * inner + xo, x, "tab " .. i .. " left", 1e-9)
			near(ws * inner + wo, cell, "tab " .. i .. " width", 1e-9)
		end
	end
end)

test("list scroll share and first row round-trip", function()
	near(HudLayout.shareOf(12, 3, 20), 11 / 17, "share")
	near(HudLayout.firstAt(11 / 17, 3, 20), 12, "first")
	near(HudLayout.shareOf(1, 3, 2), 0, "a list that fits")
	near(HudLayout.firstAt(0.5, 3, 2), 1, "a list that fits starts at 1")
end)

test("switch thumb: 44 x 24 with a 14 thumb sits 5 px in from either end", function()
	near(HudLayout.switchThumb(44, 24, 14, false), 5, "off")
	near(HudLayout.switchThumb(44, 24, 14, true), 25, "on")
end)

test("hover label: its right edge 72 px from the disc's right edge (64 disc, 8 gap)", function()
	near(HudLayout.hoverLabel(64, 8), 72, "offset")
end)

test("disc face: the ring inside the disc, its outer edge the spec's 64 px (calculations section 4)", function()
	-- the spec's disc: 64 px across including its 2 px ring
	local face = HudLayout.discFace(64, 2)
	near(face, 60, "the face inside the ring")
	near(face + 2 * 2, 64, "the ring drawn outside the face ends at the disc's 64")
end)

local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

test("fit text: a one-row text keeps its size when it fits, else shrinks just enough, never below the floor", function()
	-- the tests' own numbers: a 12 px text in a 56 px room
	local size, fits = HudLayout.fitText(50, 56, 12, 7)
	near(size, 12, "a text that fits keeps its size")
	truthy(fits, "and fits")
	size, fits = HudLayout.fitText(56, 56, 12, 7)
	near(size, 12, "exactly the room: kept")
	truthy(fits, "and fits")
	size, fits = HudLayout.fitText(84, 56, 12, 7)
	near(size, 8, "84 px at 12 shrinks to 8 (56 px wide there)")
	truthy(fits and 84 * size / 12 <= 56, "and fits at 8")
	size, fits = HudLayout.fitText(84, 56, 12, 9)
	near(size, 9, "held at the floor")
	truthy(not fits, "and says it doesn't fit")
end)

test(
	"cancel ring: a 16% border over the 16% fill reads as one layer at 29.44%, about (72, 75, 76) on the plate",
	function()
		local fill = 1 - 0.16 -- the spec's cancel fill and border: the LED at 16% (design-system.md, Cancel fill)
		local ring = HudLayout.over(fill, fill)
		near(1 - ring, 0.2944, "the ring's opacity", 1e-9)
		-- the LED (222, 228, 236) at that opacity over the plate as sampled beside EXIT on the spec image (9, 10, 11),
		-- against the spec image's ring sample (72, 75, 76), within a step of rounding and resampling
		local led, plate, sample = { 222, 228, 236 }, { 9, 10, 11 }, { 72, 75, 76 }
		for i = 1, 3 do
			near(plate[i] + (led[i] - plate[i]) * (1 - ring), sample[i], "channel " .. i, 2)
		end
		near(HudLayout.over(fill, 1), fill, "over nothing: the layer itself", 1e-9)
	end
)

-- (the list box's press and row rules are the components' own, not the spec's figures: these keys are the test's)
test("list press: an option not selected always reaches onSelect; the selected one only with repress", function()
	local function is(actual: boolean, expected: boolean, what: string)
		if actual ~= expected then
			error(what .. ": " .. tostring(actual), 2)
		end
	end
	is(HudLayout.listPress(2, 3, false), true, "another option")
	is(HudLayout.listPress(nil, 1, false), true, "nothing selected")
	is(HudLayout.listPress(2, 2, false), false, "the selected option, no repress: swallowed")
	is(HudLayout.listPress(2, 2, true), true, "the selected option with repress (VISIT's act on stage)")
end)

test(
	"row plan: a refresh with the same keys keeps every row; changed keys add and remove only the difference",
	function()
		local function same(plan: { [number]: number }, want: { [number]: number }, what: string)
			for i, o in want do
				if plan[i] ~= o then
					error(what .. ": option " .. i .. " keeps " .. tostring(plan[i]) .. ", not " .. o, 2)
				end
			end
			for i in plan do
				if want[i] == nil then
					error(what .. ": option " .. i .. " keeps a row it shouldn't", 2)
				end
			end
		end
		same(HudLayout.rowPlan({ "a", "b", "c" }, { "a", "b", "c" }), { 1, 2, 3 }, "same keys: every row kept")
		same(HudLayout.rowPlan({ "a", "b", "c" }, { "a", "c" }), { [1] = 1, [2] = 3 }, "b removed: its row alone goes")
		same(
			HudLayout.rowPlan({ "a", "c" }, { "a", "b", "c" }),
			{ [1] = 1, [3] = 2 },
			"b added: a new row for it alone"
		)
		same(HudLayout.rowPlan({ "a", "b" }, { "b", "a" }), { [1] = 2, [2] = 1 }, "reordered: each row follows its key")
		same(HudLayout.rowPlan({ "x", "x" }, { "x" }), { [1] = 1 }, "a repeated key: each row kept once")
		same(HudLayout.rowPlan({}, { "a" }), {}, "a first fill: all new")
	end
)

test("estimateWidth: characters times the size times the advance, counting a Hangul syllable as one", function()
	near(HudLayout.estimateWidth("EXIT", 10, 0.5), 20, "four letters")
	near(HudLayout.estimateWidth("", 10, 0.5), 0, "nothing")
	near(HudLayout.estimateWidth("달빛", 10, 0.5), 10, "two syllables, not six bytes")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
