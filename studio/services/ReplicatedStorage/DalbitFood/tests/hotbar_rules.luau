-- Offline test of the tools' hotbar rules (brief 37 answers 26, 34 to 45, 56 to 58, 90): the pure module
-- studio/services/ReplicatedStorage/DalbitFood/HotbarRules.luau (slots, input, showing, layout). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own sizes and key names (V), so the expectations don't move when Kit's are tuned.
local HotbarRules = require("../HotbarRules")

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

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- the test's own Kit.Food.Tools.Hotbar
local V = {
	Slot = 50,
	Gap = 10,
	ObstacleGap = 14,
	Margin = 20,
	NameSeconds = 2,
	Keys = { "K1", "K2", "K3", "K4", "K5", "K6", "K7", "K8", "K9", "K0" },
	Gamepad = { Prev = "PadL", Next = "PadR", Use = "PadUse", PutAway = "PadAway" },
}
local A = HotbarRules.ACTION

-- ---------------------------------------------------------------- slots
test("a new item takes the first free slot from the left (43)", function()
	local s, i = HotbarRules.add({}, "a")
	eq(i, 1, "first")
	s, i = HotbarRules.add(s, "b")
	eq(i, 2, "second")
	s = HotbarRules.remove(s, "a")
	eq(s[1], nil, "slot 1 freed")
	eq(s[2], "b", "b keeps its slot")
	s, i = HotbarRules.add(s, "c")
	eq(i, 1, "c fills the hole")
	s, i = HotbarRules.add(s, "d")
	eq(i, 3, "then the next past b")
end)

test("one slot per item, identical items never stack (90)", function()
	local one, two = { kind = "Glass" }, { kind = "Glass" }
	local s, i = HotbarRules.add({}, one)
	s, i = HotbarRules.add(s, two)
	eq(i, 2, "an identical item takes its own slot")
	local _, again = HotbarRules.add(s, one)
	eq(again, 1, "adding a held item keeps its slot")
	eq(HotbarRules.count(s), 2, "two items")
end)

test("add, remove and swap leave the given bar alone", function()
	local s = { "a", "b" }
	HotbarRules.add(s, "c")
	HotbarRules.remove(s, "a")
	HotbarRules.swap(s, 1, 2)
	eq(s[1], "a")
	eq(s[2], "b")
	eq(s[3], nil)
end)

test("dragging a slot onto another swaps them, a free one included (43)", function()
	local s = HotbarRules.swap({ "a", "b", "c" }, 1, 3)
	eq(s[1], "c")
	eq(s[3], "a")
	eq(s[2], "b")
	s = HotbarRules.swap({ "a", "b" }, 1, 4)
	eq(s[1], nil, "moved out")
	eq(s[4], "a", "into the free slot")
	eq(HotbarRules.span(s), 4, "the bar reaches it")
end)

test("no cap: gear past ten takes slot 11 (16)", function()
	local s = {}
	for i = 1, 11 do
		s = HotbarRules.add(s, "item" .. i)
	end
	eq(HotbarRules.indexOf(s, "item11"), 11)
	eq(HotbarRules.count(s), 11)
end)

test("sync keeps slots, drops the gone and places the new", function()
	local s = { "a", "b", "c" }
	s = HotbarRules.sync(s, { "c", "d", "a" })
	eq(s[1], "a")
	eq(s[2], "d", "the new item fills b's slot")
	eq(s[3], "c")
	eq(HotbarRules.count(HotbarRules.sync(s, {})), 0, "nothing carried")
end)

test("span and count with holes", function()
	eq(HotbarRules.span({}), 0)
	eq(HotbarRules.span({ [2] = "a", [5] = "b" }), 5)
	eq(HotbarRules.count({ [2] = "a", [5] = "b" }), 2)
	eq(HotbarRules.firstFree({ [2] = "a" }), 1)
	eq(HotbarRules.firstFree({ "a", "b" }), 3)
end)

-- ---------------------------------------------------------------- showing
test("shows only while carrying something, never in photo mode (26, 56)", function()
	eq(HotbarRules.visible(0, false, false), false, "nothing carried")
	eq(HotbarRules.visible(1, false, false), true, "one tool")
	eq(HotbarRules.visible(3, true, false), false, "photo mode")
	eq(HotbarRules.visible(3, false, true), false, "under the hall DJ panel")
	eq(HotbarRules.visible(3, false, false, true), false, "no room beside the open panel (board-check R3-7)")
	eq(HotbarRules.visible(3, false, false, false), true, "room beside the open panel")
	local panel, jump = { x = 0, y = 0, w = 100, h = 300 }, { x = 700, y = 250, w = 70, h = 70 }
	eq(#HotbarRules.obstacles(nil, jump), 0, "no open panel: nothing to keep clear of")
	eq(#HotbarRules.obstacles(panel, nil), 1, "the open panel")
	eq(HotbarRules.obstacles(panel, jump)[2], jump, "on touch, the jump button beside it")
	local rail = { x = 900, y = 100, w = 60, h = 300 }
	eq(HotbarRules.obstacles(nil, jump, rail)[1], rail, "no open panel: the disc column alone")
	eq(HotbarRules.obstacles(panel, jump, rail)[3], rail, "the disc column with the panel and the jump button")
end)

-- ---------------------------------------------------------------- input
test("keys 1 to 0 pick slots 1 to 10 (9, 34)", function()
	for i, key in V.Keys do
		local a = HotbarRules.action(V, key)
		assert(a ~= nil, key)
		eq(a.kind, A.Select, key)
		eq(a.slot, i, key)
	end
	eq(HotbarRules.keyLabel(V, 1), "1")
	eq(HotbarRules.keyLabel(V, 9), "9")
	eq(HotbarRules.keyLabel(V, 10), "0", "the tenth reads 0")
	eq(HotbarRules.keyLabel(V, 11), nil, "no key past ten")
	eq(HotbarRules.keyLabel(V, 0), nil)
end)

test("the gamepad: D-pad steps, the trigger bites, B puts away (58)", function()
	eq((HotbarRules.action(V, V.Gamepad.Prev) :: HotbarRules.Action).kind, A.Prev)
	eq((HotbarRules.action(V, V.Gamepad.Next) :: HotbarRules.Action).kind, A.Next)
	eq((HotbarRules.action(V, V.Gamepad.Use) :: HotbarRules.Action).kind, A.Use)
	eq((HotbarRules.action(V, V.Gamepad.PutAway) :: HotbarRules.Action).kind, A.PutAway)
end)

test("the mouse wheel and other inputs are no action (57)", function()
	eq(HotbarRules.action(V, "MouseWheel"), nil)
	eq(HotbarRules.action(V, "Backspace"), nil)
end)

test("key numbers on the keyboard only (36)", function()
	eq(HotbarRules.showKeys(HotbarRules.DEVICE.Keyboard), true)
	eq(HotbarRules.showKeys(HotbarRules.DEVICE.Touch), false)
	eq(HotbarRules.showKeys(HotbarRules.DEVICE.Gamepad), false)
end)

test("a key or click equips, the same again puts away (51, 27)", function()
	local s = { "a", "b" }
	eq(HotbarRules.press(s, nil, 2), 2, "equip")
	eq(HotbarRules.press(s, 2, 1), 1, "switch")
	eq(HotbarRules.press(s, 1, 1), nil, "the same key puts away")
	eq(HotbarRules.press(s, 1, 5), 1, "a free slot leaves the tool in hand")
end)

test("D-pad steps skip holes and wrap round the ends (58)", function()
	local s = { [1] = "a", [3] = "b", [4] = "c" }
	eq(HotbarRules.step(s, nil, 1), 1, "right from nothing: the first")
	eq(HotbarRules.step(s, nil, -1), 4, "left from nothing: the last")
	eq(HotbarRules.step(s, 1, 1), 3, "skips the hole")
	eq(HotbarRules.step(s, 4, 1), 1, "wraps right")
	eq(HotbarRules.step(s, 1, -1), 4, "wraps left")
	eq(HotbarRules.step({ "a" }, 1, 1), 1, "one item stays")
	eq(HotbarRules.step({}, nil, 1), nil, "none")
end)

test("the name pill: on hover, and on the equipped slot for NameSeconds (37)", function()
	eq(HotbarRules.nameShown(V, true, false, nil, 0), true, "hover")
	eq(HotbarRules.nameShown(V, false, true, 10, 11), true, "just switched")
	eq(HotbarRules.nameShown(V, false, true, 10, 12), false, "after NameSeconds")
	eq(HotbarRules.nameShown(V, false, false, 10, 11), false, "not the equipped slot")
	eq(HotbarRules.nameShown(V, false, true, nil, 11), false, "no switch yet")
end)

-- ---------------------------------------------------------------- layout
test("centred at the bottom, Margin up (26)", function()
	local l = HotbarRules.layout(V, 3, 1000, 600, 1, {})
	eq(l.shown, 3)
	eq(l.scrolls, false)
	near(l.width, 3 * 50 + 2 * 10, "width")
	near(l.x, (1000 - l.width) / 2, "centred")
	near(l.y, 600 - 20 - 50, "bottom margin")
	near(l.contentWidth, l.width, "no scroll")
end)

test("in HUD px under the UIScale", function()
	local l = HotbarRules.layout(V, 2, 2000, 1200, 2, {})
	near(l.x, (1000 - l.width) / 2)
	near(l.y, 600 - 20 - 50)
end)

test("the bar's scale never drops under the floor, so a phone's slot keeps its size", function()
	near(HotbarRules.scale(0.5, 1), 1, "a phone's HUD scale lifted to the floor")
	near(HotbarRules.scale(1.4, 1), 1.4, "a large screen keeps the HUD's")
	near(HotbarRules.layout(V, 1, 400, 300, HotbarRules.scale(0.5, 1), {}).height * 1, V.Slot, "a slot's side")
end)

test("a phone shows as many slots as fit and scrolls the rest (45)", function()
	-- 400 - 2 * 20 = 360: (360 + 10) / 60 fits 6
	local l = HotbarRules.layout(V, 10, 400, 300, 1, {})
	eq(l.shown, 6)
	eq(l.scrolls, true)
	near(l.width, 6 * 50 + 5 * 10)
	near(l.contentWidth, 10 * 50 + 9 * 10)
	eq(HotbarRules.layout(V, 6, 400, 300, 1, {}).scrolls, false, "exactly fits")
end)

test("sits above an open order bar it would touch, never over it (26, 56)", function()
	local orderBar = { x = 400, y = 500, w = 300, h = 80 }
	local l = HotbarRules.layout(V, 3, 1000, 600, 1, { orderBar })
	near(l.y + l.height, 500 - 14, "ObstacleGap above the bar")
	local aside = { x = 900, y = 300, w = 80, h = 280 }
	near(HotbarRules.layout(V, 3, 1000, 600, 1, { aside }).y, 600 - 20 - 50, "a panel to the side leaves it")
end)

test("lifted above stacked obstacles it meets on the way", function()
	local low = { x = 450, y = 540, w = 100, h = 40 }
	local high = { x = 300, y = 470, w = 400, h = 40 }
	local l = HotbarRules.layout(V, 3, 1000, 600, 1, { low, high })
	near(l.y + l.height, 470 - 14, "above both")
	local screen = { x = 400 * 2, y = 500 * 2, w = 300 * 2, h = 80 * 2 }
	near(HotbarRules.layout(V, 3, 2000, 1200, 2, { screen }).y + 50, 500 - 14, "obstacles given in screen px")
end)

-- the bar in HUD px clears `panel` (screen px) by Gap and stays inside the screen's margins
local function clears(l: HotbarRules.Layout, panel: HotbarRules.Rect, viewW: number, viewH: number, scale: number)
	local px, pw = panel.x / scale, panel.w / scale
	local py, ph = panel.y / scale, panel.h / scale
	local apart = px - (l.x + l.width) >= V.ObstacleGap - 1e-9 or l.x - (px + pw) >= V.ObstacleGap - 1e-9
	local above = py - (l.y + l.height) >= V.ObstacleGap - 1e-9 or l.y - (py + ph) >= V.ObstacleGap - 1e-9
	eq(apart or above, true, "clear of the panel")
	eq(l.covered, false, "not covered")
	eq(l.x >= V.Margin - 1e-9 and l.x + l.width <= viewW / scale - V.Margin + 1e-9, true, "inside the side margins")
	eq(l.y >= V.Margin - 1e-9 and l.y + l.height <= viewH / scale - V.Margin + 1e-9, true, "inside the top and bottom")
	eq(l.shown >= 1, true, "a slot shows")
end

-- an edge panel as tall as the screen inside the margins, `left` to `right` across (screen px)
local function tallPanel(left: number, right: number, viewH: number, scale: number): HotbarRules.Rect
	return { x = left, y = V.Margin * scale, w = right - left, h = viewH - 2 * V.Margin * scale }
end

test("a panel as tall as the screen moves the bar sideways, not off the top (56; review M1, phone)", function()
	-- the review's phone: 844 x 390 (332 px under the inset) at the HUD's smallest scale, the MENU panel 469 to 777 across
	local viewW, viewH, scale = 844, 332, 0.7
	local panel = tallPanel(469, 777, viewH, scale)
	for _, span in { 1, 3, 5, 10 } do
		local l = HotbarRules.layout(V, span, viewW, viewH, scale, { panel })
		clears(l, panel, viewW, viewH, scale)
		near(l.y, viewH / scale - V.Margin - V.Slot, "still at the bottom")
		eq(l.scrolls, span > l.shown, "scrolls what doesn't fit")
	end
	local three = HotbarRules.layout(V, 3, viewW, viewH, scale, { panel })
	eq(three.shown, 3, "three fit left of the panel")
	near(three.x + three.width, panel.x / scale - V.ObstacleGap, "as near the centre as the stretch allows")
end)

test("a tall panel at a desktop's scale clears the bar too (review M1, 1920 x 1080)", function()
	local viewW, viewH, scale = 1920, 1080, 1.4
	local panel = tallPanel(1169.6, 1785.6, viewH, scale)
	for _, span in { 1, 5, 8, 10 } do
		clears(HotbarRules.layout(V, span, viewW, viewH, scale, { panel }), panel, viewW, viewH, scale)
	end
	local one = HotbarRules.layout(V, 1, viewW, viewH, scale, { panel })
	near(one.x, (viewW / scale - one.width) / 2, "a bar clear of it stays centred")
end)

test("sideways, the stretch showing the most slots wins; nearest the centre on a tie", function()
	-- a tall panel leaves 20..286 (four slots) on the left and 414..980 (nine) on the right of a 1000 x 600 screen
	local a = { x = 300, y = 20, w = 100, h = 560 }
	local l = HotbarRules.layout(V, 6, 1000, 600, 1, { a })
	eq(l.shown, 6, "the wide right stretch holds all six")
	eq(l.x >= 414 - 1e-9, true, "on the right")
	-- both sides hold two; the left one's bar ends nearer the centre
	local mid = { x = 480, y = 20, w = 60, h = 560 }
	local tie = HotbarRules.layout(V, 2, 1000, 600, 1, { mid })
	near(tie.x + tie.width, 466, "the left, flush to the panel's gap")
end)

test("with no stretch holding a slot the bar stays at the bottom, covered", function()
	local wall = { x = 0, y = 0, w = 1000, h = 600 }
	local l = HotbarRules.layout(V, 3, 1000, 600, 1, { wall })
	eq(l.covered, true)
	near(l.y, 600 - 20 - 50, "at the bottom")
	eq(HotbarRules.layout(V, 3, 1000, 600, 1, {}).covered, false, "nothing to cover")
end)

-- the disc column's box: two discs 60 across, 20 in from a 1000 x 600 GUI's right edge, their centres 80 and 230 px
-- under its middle
test("the rail's box is the union of the standing discs", function()
	local discs = { { inset = 20, rise = -80, size = 60 }, { inset = 20, rise = -230, size = 60 } }
	local r = HotbarRules.rail(discs, 1000, 600)
	assert(r ~= nil, "a box")
	near(r.x, 920, "left")
	near(r.y, 350, "top")
	near(r.w, 60, "width")
	near(r.h, 210, "height")
	eq(HotbarRules.rail({}, 1000, 600), nil, "no disc standing")
end)

-- the g2 r3 desktop captures: with the MOON panel at full height the bar moved into the free stretch right of it, under
-- the disc column, over the settings disc's ring; with the rail an obstacle it stays clear of the discs, or hides
test("beside a full-height panel the bar never stands under the disc column", function()
	local viewW, viewH = 1000, 600
	local panel = tallPanel(20, 800, viewH, 1)
	local discs = { { inset = 20, rise = -230, size = 60 }, { inset = 20, rise = -150, size = 60 } }
	local rail = HotbarRules.rail(discs, viewW, viewH) :: HotbarRules.Rect
	for _, span in { 1, 3, 10 } do
		local l = HotbarRules.layout(V, span, viewW, viewH, 1, HotbarRules.obstacles(panel, nil, rail))
		local apart = rail.x - (l.x + l.width) >= V.ObstacleGap - 1e-9 or l.x - (rail.x + rail.w) >= V.ObstacleGap - 1e-9
		local above = rail.y - (l.y + l.height) >= V.ObstacleGap - 1e-9 or l.y - (rail.y + rail.h) >= V.ObstacleGap - 1e-9
		eq(l.covered or apart or above, true, "clear of the disc column")
		clears(l, panel, viewW, viewH, 1)
	end
	-- a column whose stretch beside the panel holds no slot hides the bar
	local wide = { { inset = 20, rise = -230, size = 140 } }
	local l = HotbarRules.layout(
		V,
		1,
		viewW,
		viewH,
		1,
		HotbarRules.obstacles(panel, nil, HotbarRules.rail(wide, viewW, viewH))
	)
	eq(l.covered, true, "no room: covered, and the glue hides it")
end)

test("the slot under the pointer, for a drag (43)", function()
	local l = HotbarRules.layout(V, 3, 1000, 600, 1, {})
	eq(HotbarRules.slotAt(V, l, l.x + 1, 0), 1)
	eq(HotbarRules.slotAt(V, l, l.x + 65, 0), 2)
	eq(HotbarRules.slotAt(V, l, l.x + 55, 0), nil, "in a gap")
	eq(HotbarRules.slotAt(V, l, l.x - 1, 0), nil, "left of the bar")
	eq(HotbarRules.slotAt(V, l, l.x + l.width + 1, 0), nil, "right of the bar")
	local phone = HotbarRules.layout(V, 10, 400, 300, 1, {})
	eq(HotbarRules.slotAt(V, phone, phone.x + 1, 4 * 60), 5, "scrolled by four slots")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hotbar_rules: " .. table.concat(failed, ", "))
end
