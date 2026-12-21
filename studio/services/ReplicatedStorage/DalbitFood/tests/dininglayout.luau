--!strict
-- luau studio/services/ReplicatedStorage/DalbitFood/tests/dininglayout.luau
local Layout = require("../DiningLayout")
local Page = require("../DiningPage")
local p = Page.new("DISHES")
p.grid, p.feature = true, true
local m = { Target = 46, Gap = 9, Pad = 20, SectionGap = 18, Name = 16, Action = 15, Meta = 13, Feature = 20 }
local function measure(s: string, n: number): number
	return #s * n / 2
end
for i = 1, 19 do
	local row = Page.row(p, "ITEM " .. i, "DESCRIPTION")
	row.art = tostring(i)
end
local function noop() end
for _, word in { "REVIEW ORDER", "ADD DISHES", "CHOOSE TABLE" } do
	Page.action(p, word, noop)
	table.insert(p.tabs, { text = word, run = noop })
end
for _, w in { 200, 350, 660 } do
	local plan = Layout.plan(p, m, w, w < 600, measure)
	assert(#plan.rows == #p.rows, "all dishes")
	for i, a in plan.rows do
		assert(a.x >= 0 and a.x + a.w <= w and a.y + a.h <= plan.canvas, "in canvas")
		for j, b in plan.rows do
			if i ~= j then
				assert(
					a.x + a.w + m.Gap <= b.x
						or b.x + b.w + m.Gap <= a.x
						or a.y + a.h + m.Gap <= b.y
						or b.y + b.h + m.Gap <= a.y,
					"separate targets"
				)
			end
		end
	end
	for _, b in plan.actions do
		assert(b.x + b.w <= w and b.y + b.h <= plan.footer and b.h >= m.Target, "fixed footer")
	end
	assert(plan.tabWidth >= w, "categories scroll")
	assert(
		Layout.visible(plan.rows, 1, 0, m.Target) and not Layout.visible(plan.rows, #plan.rows, 0, m.Target),
		"virtualized"
	)
	assert(plan.fixed + plan.canvas == plan.height, "scrolling surplus")
end
print("PASS dininglayout")
