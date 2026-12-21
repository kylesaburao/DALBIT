--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/wrapbook_layout.luau kit studio/npc/tests/kit.luau
local Kit = require("../../../../player/tests/kit_arg").load(...)
local Font = require("../../../../player/client/HudFontMetrics")
local Text = require("../../../../player/client/HudTypeRules")
local Meal = require("../MealPages")
local Layout = require("../WrapBookLayout")
local function measure(text: string, px: number): number
	return Text.box(text, px, Font.width)
end
local book = Kit.Food.Wraps
local words = book.Tab.Words
local D = Kit.Display
local checks = 0
for _, discovered in { 0, 1, #book.Classics } do
	local found: { [string]: boolean } = {}
	for i = 1, discovered do
		found[book.Classics[i].id] = true
	end
	local page = Meal.book(found, book.Classics, words)
	assert(page.tag == string.format(words.Count, discovered, #book.Classics), "header count")
	for _, size in { { 600, 216 }, { 350, 131 }, { 415, 225 }, { 718, 320 }, { 288, 125 }, { 390, 86 }, { 288, 84 } } do
		local m = {
			Gap = D.ScreenGap,
			Target = D.ScreenTarget,
			Support = if size[1] < 500 then D.ScreenCompactSupport else D.ScreenSupport,
		}
		local grid = Layout.grid(page.rows, size[1], size[2], m, measure)
		assert(grid.height + 2 * grid.gap <= size[2], "whole first pair")
		assert(2 * grid.width + 3 * grid.gap <= size[1], "two columns contained")
		for i, caption in grid.captions do
			assert(
				table.concat(caption, " ") == (if i > discovered then words.Locked else book.Classics[i].name),
				"caption privacy"
			)
			for _, line in caption do
				assert(measure(line, m.Support) <= grid.width - 2 * grid.gap, "name fits " .. line)
			end
			assert(grid.art + grid.gap + #caption * grid.label <= grid.height, "vertical art and text")
		end
		local first, last = Layout.range(grid, 0, size[2])
		assert(first == 1 and last < #book.Classics, "virtualized pairs")
		local _, bottom = Layout.range(grid, grid.canvas - size[2], size[2])
		assert(bottom == #book.Classics, "last pair mounted")
		checks += 1
	end
end
print("PASS wrap book layout", checks)
