-- Offline tests for the wrap book's rules (ReplicatedStorage/DalbitFood/WrapRules.luau; brief 74 items 5 to 8, 18) and
-- for the SSAM MASTER title's count (Catalogue). Plan.luau and Kit.luau are passed in as source text and loaded in a
-- shim environment (as stew.luau's); the rows, words and ingredient maps are the real Kit.Food.Wraps and the dish the real
-- Kit.Food.Setting.Pieces.Dish, so a Kit edit that breaks a classic fails here. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/wrap_rules.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local EatDepthNames = require("../EatDepthNames")
local Hand = require("../Hand")
local WrapRules = require("../WrapRules")
local Catalogue = require("../../../../build/Catalogue")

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
	return {
		R = r,
		G = g,
		B = b,
		Lerp = function(self)
			return self
		end,
	}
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
	}, { __index = getfenv() })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

local W = Kit.Food.Wraps
local DISH = Kit.Food.Setting.Pieces.Dish
local N = EatDepthNames
local NONE = N.NONE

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

-- a classic's own filling as a wrap's contents, its sauce as a dip's (nil for none)
local function fill(c): any
	local out = {}
	for _, t in c.meats do
		table.insert(out, t)
	end
	for _, t in c.extras do
		table.insert(out, t)
	end
	return out
end
local function sauceOf(c): any
	return if c.sauce == NONE then nil else c.sauce
end
local function byId(id: string)
	for _, c in W.Classics do
		if c.id == id then
			return c
		end
	end
	error("no classic " .. id)
end

-- a menu line per meat token for name(), the tests' own
local SUB = {}
for _, token in W.Ingredients.Items do
	SUB[token] = "LINE OF " .. token
end

-- ---------------------------------------------------------------- Kit's rows
test("the classics are the 20 of the list, with distinct ids, valid tokens and a valid sauce", function()
	eq(#W.Classics, 20, "classic count")
	local ids = {}
	for _, c in W.Classics do
		eq(ids[c.id], nil, "duplicate id " .. c.id)
		ids[c.id] = true
		eq(#fill(c) > 0, true, c.id .. " has contents")
		for _, t in fill(c) do
			eq(N.INGREDIENT[t], t, c.id .. " token " .. t)
		end
		eq(c.sauce == NONE or N.SAUCE[c.sauce] == c.sauce, true, c.id .. " sauce")
	end
end)

test("SSAM MASTER is earned at the classic count (a Catalogue literal that drifts from Kit fails)", function()
	local title
	for _, e in Catalogue.List do
		if type(e) == "table" and e.id == "title_ssam_master" then
			title = e
		end
	end
	eq(title ~= nil, true, "title_ssam_master exists")
	eq(title.earn.stat, "wrapsFound", "stat")
	eq(title.earn.at, #W.Classics, "at")
	eq(table.find(Kit.Profile.Counters, title.earn.stat) ~= nil, true, "wrapsFound is a counter")
end)

-- ---------------------------------------------------------------- ingredientOf
test("ingredientOf maps a piece by item, a side by class and a morsel by banchan index, per Kit", function()
	for key, token in W.Ingredients.Items do
		eq(WrapRules.ingredientOf({ kind = Hand.ITEM.Piece, item = key }, W.Ingredients), token, key)
	end
	for class, token in W.Ingredients.Sides do
		eq(WrapRules.ingredientOf({ kind = Hand.ITEM.Side, class = class }, W.Ingredients), token, class)
	end
	for i, token in W.Ingredients.Banchan do
		eq(WrapRules.ingredientOf({ kind = Hand.ITEM.Morsel, food = i }, W.Ingredients), token, "banchan " .. i)
	end
end)

test("a laid raw kimchi side retains its banchan token until actually grilled", function()
	local class = Kit.Food.Table.SideGrillClass.Banchan
	local raw = { kind = Hand.ITEM.Side, class = class, food = Kit.Food.Hand.KimchiBanchan }
	for other, token in W.Ingredients.Sides do
		if other ~= class then
			eq(
				WrapRules.ingredientOf({ kind = Hand.ITEM.Side, class = other, food = raw.food }, W.Ingredients),
				token,
				other
			)
		end
	end
	eq(WrapRules.ingredientOf(raw, W.Ingredients), N.INGREDIENT.Kimchi)
	eq(WrapRules.ingredientOf({ kind = Hand.ITEM.Side, class = class }, W.Ingredients), N.INGREDIENT.GrilledKimchi)
end)

test("NAMUL SSAM from portions picked, put back on one plate, folded, dipped and eaten", function()
	local stage = require("../../../ServerScriptService/DalbitFood/tests/tool_stage")
	local spots = require("../Spots")
	local w, me = stage.newWorld(), stage.player("guest")
	local tools = stage.toolsOf(w)
	local plate, dip = "plate", "dip"
	local classic = byId("NamulSsam")
	w.spot(plate, spots.KIND.Plate, #classic.extras + 1)
	w.spot(dip, spots.KIND.Dip, 0)
	local leaf = w.entry("Leaf", "Leaf", { Spot = plate })
	for _, token in classic.extras do
		local index = assert(table.find(W.Ingredients.Banchan, token), "missing banchan")
		local dish = w.entry("Banchan", "Banchan", { Food = index, FoodItem = token, Level = "full" })
		eq(w.api.handPick(me, stage.KEY, dish.Name), true, "pick " .. token)
		eq(tools.putBack(me, stage.KEY, plate), true, "lay " .. token)
		w.clock += 1
	end
	local ingredients = stage.DEPTH.Ingredients
	stage.DEPTH.Ingredients = W.Ingredients
	local folded = w.api.wrap(me, leaf)
	stage.DEPTH.Ingredients = ingredients
	eq(folded, true, "fold")
	local wrap = stage.carried(w, me)
	eq(tools.dip(me, stage.KEY, dip, 1), true, "ssamjang")
	local attrs = wrap.entry.attrs
	local contents = WrapRules.decode(attrs[N.ATTR.WrapOf])
	eq(#contents, #classic.extras)
	eq(WrapRules.match(contents, attrs[N.ATTR.Sauce], W.Classics), classic.id)
	w.clock += 1
	eq(tools.use(me), true, "bite")
end)

test("ingredientOf gives nil for an unknown key, a missing field and a kind that is not wrappable", function()
	eq(WrapRules.ingredientOf({ kind = Hand.ITEM.Piece, item = "NoSuchCut" }, W.Ingredients), nil, "unknown piece")
	eq(WrapRules.ingredientOf({ kind = Hand.ITEM.Piece }, W.Ingredients), nil, "piece without item")
	eq(
		WrapRules.ingredientOf({ kind = Hand.ITEM.Morsel, food = #W.Ingredients.Banchan + 1 }, W.Ingredients),
		nil,
		"banchan past the list"
	)
	eq(
		WrapRules.ingredientOf({ kind = Hand.ITEM.Glass, item = next(W.Ingredients.Items) }, W.Ingredients),
		nil,
		"a glass"
	)
end)

-- ---------------------------------------------------------------- sauceAt
test("sauceAt: Gireum under the negative well, Ssamjang under the positive one, nil elsewhere", function()
	local off = (DISH.R + DISH.Bridge) / 2
	eq(WrapRules.sauceAt(-off, DISH), N.SAUCE.Gireum, "negative centre")
	eq(WrapRules.sauceAt(off, DISH), N.SAUCE.Ssamjang, "positive centre")
	eq(WrapRules.sauceAt(off + DISH.R / 2, DISH), N.SAUCE.Ssamjang, "inside the positive well")
	eq(WrapRules.sauceAt(-(off + DISH.R / 2), DISH), N.SAUCE.Gireum, "inside the negative well")
	eq(WrapRules.sauceAt(off + DISH.R * 1.01, DISH), nil, "past the positive well")
	eq(WrapRules.sauceAt(-(off + DISH.R * 1.01), DISH), nil, "past the negative well")
	eq(WrapRules.sauceAt(0, DISH), nil, "the exact middle is neither well")
end)

-- ---------------------------------------------------------------- encode and decode
test("decode reverses encode, in order, with duplicates and when empty", function()
	local c = { N.INGREDIENT.PorkBelly, N.INGREDIENT.Garlic, N.INGREDIENT.PorkBelly }
	local back = WrapRules.decode(WrapRules.encode(c))
	eq(#back, 3, "length")
	for i, t in c do
		eq(back[i], t, "token " .. i)
	end
	eq(#WrapRules.decode(WrapRules.encode({})), 0, "empty")
	eq(#WrapRules.decode(""), 0, "empty text")
end)

-- ---------------------------------------------------------------- match
test("every classic matches its own filling and sauce, and by its own id", function()
	for _, c in W.Classics do
		eq(WrapRules.match(fill(c), sauceOf(c), W.Classics), c.id, c.id)
	end
end)

test("a wrong sauce, a missing sauce or a sauce where none belongs breaks the match", function()
	local c = byId("SamgyeopsalSsam")
	eq(WrapRules.match(fill(c), N.SAUCE.Gireum, W.Classics), nil, "wrong well")
	eq(WrapRules.match(fill(c), nil, W.Classics), nil, "no dip")
	local none = byId("BulgogiSsam")
	eq(WrapRules.match(fill(none), N.SAUCE.Ssamjang, W.Classics), nil, "a dip on a no-sauce classic")
end)

test("an extra token or a missing token breaks the match", function()
	local c = byId("SamgyeopsalSsam")
	local more = fill(c)
	table.insert(more, N.INGREDIENT.Mushroom)
	eq(WrapRules.match(more, sauceOf(c), W.Classics), nil, "an extra filling")
	eq(WrapRules.match({ c.meats[1] }, sauceOf(c), W.Classics), nil, "meat alone")
	eq(WrapRules.match({}, sauceOf(c), W.Classics), nil, "empty wrap")
end)

test("two pieces of one meat still count as the one ingredient, in any order", function()
	local c = byId("SamgyeopsalSsam")
	local doubled = { c.extras[1], c.meats[1], c.meats[1] }
	eq(WrapRules.match(doubled, sauceOf(c), W.Classics), c.id)
end)

test("Kimchi in extras takes either kimchi token, GrilledKimchi only the grilled one", function()
	local trio = byId("ClassicTrio")
	local grilled = { trio.meats[1], trio.extras[1], N.INGREDIENT.GrilledKimchi }
	eq(WrapRules.match(grilled, sauceOf(trio), W.Classics), trio.id, "grilled kimchi in a Kimchi slot")
	local plain = { trio.meats[1], trio.extras[1], N.INGREDIENT.Kimchi }
	eq(WrapRules.match(plain, sauceOf(trio), W.Classics), trio.id, "plain kimchi in a Kimchi slot")
	local k = byId("KimchiSamgyeopsal")
	local wrong = { k.meats[1], N.INGREDIENT.Kimchi }
	eq(WrapRules.match(wrong, sauceOf(k), W.Classics), nil, "plain kimchi in the GrilledKimchi slot")
end)

test("the moonlit wrap with two meats and no extras matches only with both meats", function()
	local c = byId("MoonlightSsam")
	eq(#c.meats, 2)
	eq(WrapRules.match({ c.meats[1] }, sauceOf(c), W.Classics), nil, "one meat")
	eq(WrapRules.match({ c.meats[2], c.meats[1] }, sauceOf(c), W.Classics), c.id, "both, reversed")
end)

-- ---------------------------------------------------------------- name
test("a classic's name and its line (contents then the sauce's name)", function()
	local c = byId("SamgyeopsalSsam")
	local n = WrapRules.name(fill(c), sauceOf(c), W.Classics, W.Words, SUB)
	eq(n.title, c.name, "title")
	eq(n.classic, c.id, "classic id")
	eq(
		n.line,
		SUB[c.meats[1]]
			.. W.Words.Separator
			.. W.Words.Titles[c.extras[1]]
			.. W.Words.Separator
			.. W.Words.Sauces[c.sauce],
		"line"
	)
end)

test("a free wrap with meat is named by its meats' lines joined by And, ignoring repeats", function()
	local a, b = N.INGREDIENT.PorkNeck, N.INGREDIENT.Bulgogi
	local n = WrapRules.name({ a, b, a }, nil, W.Classics, W.Words, SUB)
	eq(n.title, SUB[a] .. W.Words.And .. SUB[b], "title")
	eq(n.classic, nil, "not a classic")
	eq(n.line, SUB[a] .. W.Words.Separator .. SUB[b], "line without a sauce")
end)

test("a free wrap with no meat takes its first extra's title and the suffix, and names its sauce", function()
	local n = WrapRules.name({ N.INGREDIENT.Spinach, N.INGREDIENT.Garlic }, N.SAUCE.Gireum, W.Classics, W.Words, SUB)
	eq(n.title, W.Words.Titles[N.INGREDIENT.Spinach] .. W.Words.Suffix, "title")
	eq(
		n.line,
		W.Words.Titles[N.INGREDIENT.Spinach]
			.. W.Words.Separator
			.. W.Words.Titles[N.INGREDIENT.Garlic]
			.. W.Words.Separator
			.. W.Words.Sauces[N.SAUCE.Gireum],
		"line"
	)
end)

test("the sauce that is not the classic's makes it a free wrap, named by its meat", function()
	local c = byId("SamgyeopsalSsam")
	local n = WrapRules.name(fill(c), N.SAUCE.Gireum, W.Classics, W.Words, SUB)
	eq(n.classic, nil, "classic")
	eq(n.title, SUB[c.meats[1]], "title")
end)

-- ---------------------------------------------------------------- book
-- ---------------------------------------------------------------- wrapAttrs
-- catches: a wrap minted without its contents' tokens, a sauce taken from the wrong item, a PERFECT piece lost, or an
-- unmapped item silently written into WrapOf
test(
	"wrapAttrs: WrapOf of every token in order, the last dipped item's Sauce, WrapPerfect from any PERFECT piece",
	function()
		local A = N.ATTR
		local belly = { kind = Hand.ITEM.Piece, item = "Samgyeopsal" }
		local garlic = { kind = Hand.ITEM.Side, class = "Garlic" }
		local kimchi = { kind = Hand.ITEM.Morsel, food = 1 }
		local attrs, skipped = WrapRules.wrapAttrs({
			{ src = belly, sauce = N.SAUCE.Gireum, perfect = true },
			{ src = garlic, sauce = nil, perfect = false },
			{ src = kimchi, sauce = N.SAUCE.Ssamjang, perfect = false },
		}, W.Ingredients)
		local want = WrapRules.encode({
			W.Ingredients.Items.Samgyeopsal,
			W.Ingredients.Sides.Garlic,
			W.Ingredients.Banchan[1],
		})
		eq(attrs[A.WrapOf], want, "WrapOf")
		eq(attrs[A.Sauce], N.SAUCE.Ssamjang, "the last dipped item's sauce")
		eq(attrs[A.WrapPerfect], true, "a PERFECT piece inside")
		eq(skipped, 0, "skipped")
		local plain, missed = WrapRules.wrapAttrs({
			{ src = belly, sauce = nil, perfect = false },
			{ src = { kind = Hand.ITEM.Piece, item = "NoSuchCut" }, sauce = nil, perfect = false },
		}, W.Ingredients)
		eq(plain[A.WrapOf], W.Ingredients.Items.Samgyeopsal, "an unmapped item is left out")
		eq(plain[A.Sauce], nil, "no dip, no sauce")
		eq(plain[A.WrapPerfect], nil, "no PERFECT piece, no WrapPerfect")
		eq(missed, 1, "the unmapped item is counted")
		local empty = WrapRules.wrapAttrs({}, W.Ingredients)
		eq(empty[A.WrapOf], "", "an empty wrap's WrapOf")
	end
)

test("book lists every classic in order and marks only the found ids", function()
	local rows = WrapRules.book({ [W.Classics[3].id] = true, NoSuchWrap = true }, W.Classics)
	eq(#rows, #W.Classics, "rows")
	for i, r in rows do
		eq(r.id, W.Classics[i].id, "id " .. i)
		eq(r.name, W.Classics[i].name, "name " .. i)
		eq(r.found, i == 3, "found " .. i)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
