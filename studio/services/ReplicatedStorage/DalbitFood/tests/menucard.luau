-- Offline test of the ordering cards' pure modules (brief 31 6b3-F "ordering cards"): MenuCardLayout (a card's boxes,
-- the grid, the camera's framing and turn, the scroller's window) and MenuCardModel (which recipe a card builds for each
-- menu item), on Kit's own values (Kit.Food.Menu.Card, Kit.Food.Menu, Kit.Display, Kit.MoonPanel, Kit.Food.Table) and
-- every MenuData item. Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- menulayout.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/menucard.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local MenuCardLayout = require("../MenuCardLayout")
local MenuCardModel = require("../MenuCardModel")
local MenuData = require("../MenuData")
local MenuLayout = require("../MenuLayout")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function colour(r, g, b)
	return { R = r, G = g, B = b, Lerp = function(self)
		return self
	end }
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return colour(r / 255, g / 255, b / 255)
			end,
			new = colour,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
local C, V, D, T, A = Kit.Food.Menu.Card, Kit.Food.Menu, Kit.Display, Kit.Food.Table, Kit.Food.Detail.Attr

-- ---------------------------------------------------------------- harness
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
local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end
local EPS = 1e-9

-- The texts' widths are menulayout.luau's (its measured fixture): here only the boxes round them, so text is measured
-- as nothing and a test reports the room it leaves for its words.
local function measure(_text: string, _size: string): number
	return 0
end
local L = MenuLayout.new(V, measure)
-- a card in a grid `contentW` wide at `columns`, as MenuCard.box makes it (RingWidth in from each side)
local function cardBox(contentW: number, columns: number, footerH: number, text: any?)
	return MenuCardLayout.box(MenuCardLayout.width(contentW - 2 * D.RingWidth, columns, D), footerH, C, D, text)
end
local menuBox = cardBox(L.rowW, C.Columns, D.ChipHeight)
local shopBox = cardBox(Kit.MoonPanel.PanelWidth - 2 * D.PanelPadding, C.ShopColumns, D.LabelHeight)

-- ---------------------------------------------------------------- the card's boxes
test("a card's sections stack RowGap apart inside RowGap of padding", function()
	for _, b in { menuBox, shopBox } do
		eq(b.pictureY, D.RowGap, "the picture's top")
		eq(b.nameY, b.pictureY + b.pictureH + D.RowGap, "the name's top")
		eq(b.footerY, b.nameY + b.nameH + D.RowGap, "the footer's top")
		eq(b.height, b.footerY + b.footerH + D.RowGap, "the card's height")
		eq(b.innerW, b.width - 2 * D.RowGap, "the inner width")
		eq(b.pictureH % D.Unit, 0, "the picture on the Unit grid")
	end
end)

test("a row of cards fills its grid, RowGap apart", function()
	local w = MenuCardLayout.width(L.rowW, C.Columns, D)
	truthy(math.abs(C.Columns * w + (C.Columns - 1) * D.RowGap - L.rowW) < EPS, "the row's width")
	eq(MenuCardLayout.rows(5, 2), 3, "five cards two a row")
	eq(MenuCardLayout.gridHeight(5, 2, 100, D), 3 * 100 + 2 * D.RowGap, "three rows' height")
	eq(MenuCardLayout.gridHeight(0, 2, 100, D), 0, "no cards")
end)

test("a MENU card's footer is a chip tall: the stepper or PICK", function()
	eq(menuBox.footerH, D.ChipHeight, "the footer a chip tall")
	if D.RowActionWidth ~= nil then
		truthy(D.RowActionWidth <= menuBox.innerW, string.format("the stepper %.1f in %.1f", D.RowActionWidth,
			menuBox.innerW))
	end
end)

-- a MENU card's text block (MenuCardText's rows): its name rows of NameHeight, its English line's rows of LabelHeight
local function menuText(rows: number)
	return { nameRows = rows, nameRowH = V.NameHeight, englishRows = rows, englishRowH = D.LabelHeight }
end

test("a MENU card's name and English line stand under the picture, the footer RowGap under them", function()
	for rows = 1, C.TextRows do
		local b = cardBox(L.rowW, C.Columns, D.ChipHeight, menuText(rows))
		eq(b.nameH, rows * V.NameHeight, rows .. " rows of name")
		eq(b.englishY, b.nameY + b.nameH, "the English line right under the name")
		eq(b.englishH, rows * D.LabelHeight, rows .. " rows of English")
		eq(b.footerY, b.englishY + b.englishH + D.RowGap, "the footer RowGap under it")
		eq(b.innerW, menuBox.innerW, "the text block leaves the width alone")
	end
	eq(shopBox.englishH, 0, "a SHOP card has no English line")
	eq(shopBox.footerY, shopBox.nameY + shopBox.nameH + D.RowGap, "nor room for one")
end)

test("the tallest MENU card fits the item list's ListRows on a tall screen", function()
	local one = cardBox(L.rowW, C.Columns, D.ChipHeight, menuText(1))
	local tallest = cardBox(L.rowW, C.Columns, D.ChipHeight, menuText(C.TextRows))
	truthy(tallest.height <= L.list(V.ListRows), string.format("%.1f in %.1f", tallest.height, L.list(V.ListRows)))
	print(string.format("      a card %.1f tall with one row of each, %.1f with %d; the list %.1f", one.height,
		tallest.height, C.TextRows, L.list(V.ListRows)))
end)

test("a SHOP card's footer is one Label row", function()
	eq(shopBox.footerH, D.LabelHeight, "the footer a label tall")
	truthy(shopBox.innerW > D.RowGap, "room for the price and its mark")
	print(string.format("      the price and its mark's room %.1f (at LabelTextSize)", shopBox.innerW - D.RowGap))
end)

test("a tag leaves the name what fits beside it", function()
	local w, x = MenuCardLayout.nameWidth(500, 60, 176, D)
	eq(w, 176 - 60 - D.RowGap, "the name cut to the room")
	eq(x, w + D.RowGap, "the tag after it")
	w = MenuCardLayout.nameWidth(80, 0, 176, D)
	eq(w, 80, "a short name without a tag")
end)

-- ---------------------------------------------------------------- the view
test("the camera frames the sphere round the model at Fill of the narrower half-angle", function()
	for _, aspect in { 0.5, 1, menuBox.innerW / menuBox.pictureH } do
		local d = MenuCardLayout.distance(2, 2, 1, aspect, C)
		local r = 1.5 -- half the box's diagonal: sqrt(4 + 4 + 1) / 2
		local half = math.rad(C.FieldOfView) / 2
		local narrow = math.min(half, math.atan(math.tan(half) * aspect))
		truthy(math.abs(math.asin(r / d) - math.asin(C.Fill * math.sin(narrow))) < 1e-6, "the sphere's angle")
	end
end)

test("the camera stands Pitch above level, Yaw round from the front", function()
	local x, y, z = MenuCardLayout.offset(10, 0, C)
	truthy(math.abs(x) < 1e-9 and z < 0, "yaw 0 looks from the front (-Z)")
	truthy(math.abs(math.sqrt(x * x + y * y + z * z) - 10) < 1e-9, "at its distance")
	truthy(math.abs(math.deg(math.atan2(y, -z)) - C.Pitch) < 1e-9, "at Pitch")
	x, _, z = MenuCardLayout.offset(10, 90, C)
	truthy(x > 0 and math.abs(z) < 1e-9, "a quarter turn round")
	truthy(C.Pitch > 0 and C.Pitch < 90 and C.Yaw > 0 and C.Yaw < 90, "a three-quarter view from above")
end)

test("the turn starts at Yaw and runs TurnSpeed a second within a full turn", function()
	eq(MenuCardLayout.turn(0, C), C.Yaw, "still at first")
	truthy(math.abs(MenuCardLayout.turn(1, C) - (C.Yaw + C.TurnSpeed) % 360) < 1e-9, "one second on")
	local far = MenuCardLayout.turn(1000, C)
	truthy(far >= 0 and far < 360, "kept within a turn")
end)

test("a card is in the window while any of it overlaps", function()
	truthy(MenuCardLayout.visible(0, 10, 5, 50), "overlapping the top")
	truthy(MenuCardLayout.visible(40, 60, 5, 50), "overlapping the bottom")
	truthy(not MenuCardLayout.visible(50, 60, 5, 50), "just below")
	truthy(not MenuCardLayout.visible(-10, 5, 5, 50), "just above")
end)

-- ---------------------------------------------------------------- the models
test("every menu item builds a known recipe, or shows its glyph by design", function()
	local known = {}
	for _, r in C.Recipes do
		known[r] = true
	end
	for _, r in C.GlyphRecipes do
		known[r] = true
	end
	for _, r in T.SideRecipe do
		known[r] = true
	end
	local glyphOnly = 0
	for _, item in MenuData.items do
		local m = MenuCardModel.of(item, Kit)
		if m == nil then
			truthy(C.GlyphOnly[item.glyph] == true, item.key .. " has no model and is not glyph only")
			glyphOnly += 1
		else
			truthy(known[m.recipe], item.key .. ": " .. m.recipe .. " is not a card recipe")
			eq(m.attrs[A.FoodItem], item.key, item.key .. "'s FoodItem")
			if m.recipe == C.Recipes.MeatSet then
				truthy(T.CutKind[m.attrs[A.Class]] ~= nil, item.key .. "'s grill class has a cut")
				eq(m.attrs[A.MeatClass], item.meat, item.key .. "'s meat")
			end
			if item.grill ~= nil then
				eq(m.recipe, T.SideRecipe[item.grill], item.key .. "'s side dish")
			end
		end
	end
	print(string.format("      %d items, %d show their glyph", #MenuData.items, glyphOnly))
end)

test("a bottle glyph shows the bottle; a glass the drink's glass", function()
	local soju = assert(MenuData.find(MenuData.items, "Soju"), "Soju")
	eq((MenuCardModel.of(soju, Kit) :: any).recipe, C.GlyphRecipes.bottle, "soju")
	local somaek = assert(MenuData.find(MenuData.items, "Somaek"), "Somaek")
	eq((MenuCardModel.of(somaek, Kit) :: any).recipe, C.Recipes.Drink, "somaek")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
