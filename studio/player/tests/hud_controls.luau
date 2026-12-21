--!strict
-- Run: luau studio/player/tests/hud_controls.luau
local Rules = require("../client/HudControlRules")
local spec =
	{ min = -5, max = 6, step = 2, value = 1, label = "Gain", format = tostring, onChange = function(_: number) end }
assert(Rules.snap(spec, -10) == spec.min, "lower bound")
assert(Rules.snap(spec, 1.5) == 1, "nearest step")
assert(Rules.snap(spec, 2) == 3, "step midpoint")
assert(Rules.snap(spec, 6) == spec.max, "upper endpoint")
assert(Rules.snap(spec, 7) == spec.max, "upper bound")
local top, room = Rules.body(300, 12, 2, 50, 10)
assert(top == 132 and room == 156, "fixed heading and tabs")
for _, height in { 200, 300, 400, 130 } do
	local y, h = Rules.body(height, 12, 2, 50, 10)
	assert(y == top and h == math.max(0, height - 144), "height change keeps body top")
end
local desktop, available = Rules.body(300, 12, 1, 50, 10)
assert(desktop == 72 and available == 216, "one header row")
local sample = { MeterLabel = 75, MeterValue = 60, Gap = 10 }
local left, span = Rules.rail(300, sample)
assert(left == 85 and span == 145, "rail stays between label and value")
local _, narrow = Rules.rail(100, sample)
assert(narrow == 0, "narrow rail has no negative width")
assert(Rules.tabs(true) and not Rules.tabs(false), "Settings tabs follow compact mode")
assert(Rules.tabs(false, true) and not Rules.tabs(true, false), "explicit visibility overrides either density")
local fixed, scroll, footer = Rules.body(300, 12, 2, 50, 10, 60)
assert(fixed == top and scroll == 86 and footer == 228, "visible footer consumes its height and one gap")
local hidden, full = Rules.body(300, 12, 2, 50, 10, 0)
assert(hidden == top and full == room, "hidden actions leave no footer gap")
local short, empty, pinned = Rules.body(214, 12, 2, 50, 10, 60)
assert(short == top and empty == 0 and pinned == 142, "footer stays pinned when the scrolling body reaches zero")
print("hud_controls PASS")
