--!strict
-- luau studio/player/tests/moon_sheet.luau
local Sheet = require("../client/MoonSheet")
local Layout = require("../client/HudLayout")
local page = Sheet.page("MOON", nil, nil)
local metrics = { Inner = 360, Target = 45, Gap = 7, Pad = 17 }
local first = Sheet.label("FIRST")
first.shares = 2
table.insert(page.rows, { cells = { first, Sheet.label("SECOND") } })
local endX = -metrics.Gap
Sheet.layout(page.rows, metrics, metrics.Inner, function(_, box)
	assert(box.x == endX + metrics.Gap, "column gap")
	endX = box.x + box.w
end)
assert(endX == metrics.Inner, "right edge")
local screen = { w = 820, h = 510, safe = { left = 0, right = 0, top = 0, bottom = 0 }, movement = {} }
local anchor = Layout.anchor()
local function solve()
	local p = Sheet.plan(page, metrics)
	return Layout.panel(screen, 750, p.width, p.height, metrics.Gap, anchor, 245, p.minimum)
end
local initial = solve()
assert(initial.y + initial.h / 2 == 245, "initial rail centre")
for i = 1, 12 do
	Sheet.fact(page, tostring(i), "REWARD")
end
Sheet.grid(page.footer, { Sheet.button("OK", function() end) }, 1)
local grown = solve()
assert(grown.y == initial.y and grown.y + grown.h == screen.h - metrics.Gap, "fixed top and scroll limit")
assert(Sheet.plan(page, metrics).footer == metrics.Target, "pinned footer")
page.tabs = { labels = { "ONE", "TWO" }, selected = 1, pick = function() end }
Sheet.grid(page.footer, { Sheet.button("SECOND", function() end) }, 1)
for _, height in { 210, 219 } do
	local constrained = Sheet.fit(page, metrics, height, metrics.Inner)
	local plan = Sheet.plan(constrained, metrics)
	assert(plan.height - plan.body + metrics.Target <= height, "scroll target")
	assert(#constrained.rows + #constrained.footer == #page.rows + #page.footer, "every action reachable")
	assert(#page.footer == 2, "immutable source")
end
assert(Sheet.shortcut(false, false), "ordinary input")
assert(
	not Sheet.shortcut(true, false) and not Sheet.shortcut(false, true) and not Sheet.shortcut(true, true),
	"menu and chat retain shortcuts"
)
print("PASS moon sheet")
