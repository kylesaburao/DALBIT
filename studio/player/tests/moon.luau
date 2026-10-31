-- Offline tests for the MOON panel (phase 6c1; docs/detail-notes/6c-design.md decisions 17, 20, 21, 22, 26, 28 and
-- 29): the pure module studio/player/client/MoonRules.luau (numbers, State's decoding, the tabs, SHOP's and OWNED's
-- rows, the ALBUM's sets, STATS' lines through ProfileRules.statRows, the disc's ring, the toast queue and the layout
-- arithmetic) and Kit.Moon as published. Plan.luau and Kit.luau are passed in as source text and loaded in a shim
-- environment (as studio/player/tests/events.luau's). Run from the repo root:
--     luau studio/player/tests/moon.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules' tests use
-- their own words and sizes (W, Kit's shape) where a value is worked by hand, so the expectations don't move when
-- Kit's are tuned; Kit's own are checked at the end.
local MoonRules = require("../client/MoonRules")
local ProfileRules = require("../../services/ReplicatedStorage/DalbitProfile/ProfileRules")
local Catalogue = require("../../build/Catalogue")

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
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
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
local M = Kit.Moon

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

-- the tests' own words and sizes (Kit.Moon's shape)
local W = {
	TotalFormat = "MOON %s", PriceFormat = "M%s", Thousands = ",", Owned = "OWNED", GiftFrom = "FROM %s",
	CardCount = "x%d", SetFormat = "%d/%d", Yes = "Y", No = "N", YesNoStats = "umbraFound",
	Group_Table = "TABLE", Group_Work = "WORK", Group_Night = "NIGHT",
	PulseBreaths = 2, PulsePeriod = 3, ToastSeconds = 3, ToastFade = 1, BannerHold = 8, BannerFade = 1,
	Unit = 4, ChipPaddingX = 12, RowGap = 8, PanelPadding = 20, PanelWidth = 384, AlbumColumns = 3, CardAspect = 4 / 3,
}
setmetatable(W, {
	__index = function(_, k) -- a stat's label is its own name, so a line reads back as the stat it is
		return if type(k) == "string" and string.sub(k, 1, 5) == "Stat_" then string.sub(k, 6) else nil
	end,
})

-- a small catalogue as the server's JSON decodes (Catalogue's Slots, Title, Played and List)
local SMALL = {
	Slots = { "CUP", "MOVE", "TITLE" },
	Title = "TITLE",
	Played = { MOVE = true },
	List = {
		{ id = "cup_a", name = "CUP A", slot = "CUP", price = 150 },
		{ id = "cup_b", name = "CUP B", slot = "CUP", price = 250 },
		{ id = "move_a", name = "MOVE A", slot = "MOVE", price = 300 },
		{ id = "title_reg", name = "REGULAR", slot = "TITLE", price = 150 },
		{ id = "title_won", name = "WON", slot = "TITLE", earn = { stat = "meals", at = 1 } },
	},
}
-- the house catalogue as its JSON would carry it
local function houseJson()
	return { Slots = Catalogue.Slots, Title = Catalogue.Title, Played = Catalogue.Played, List = Catalogue.List }
end

-- ---------------------------------------------------------------- numbers
test("number: groups of three with the separator, whole, never negative", function()
	eq(MoonRules.number(0, ","), "0", "0")
	eq(MoonRules.number(7, ","), "7", "7")
	eq(MoonRules.number(999, ","), "999", "999")
	eq(MoonRules.number(1000, ","), "1,000", "1000")
	eq(MoonRules.number(1240, ","), "1,240", "1240")
	eq(MoonRules.number(100000, ","), "100,000", "100000")
	eq(MoonRules.number(1234567, ","), "1,234,567", "1234567")
	eq(MoonRules.number(12.9, ","), "12", "a fraction drops")
	eq(MoonRules.number(-5, ","), "0", "never negative")
	eq(MoonRules.total(1240, W), "MOON 1,240", "the total")
	eq(MoonRules.price(1000, W), "M1,000", "a price")
end)

-- ---------------------------------------------------------------- State
test("state: ProfileRules.view's fields, checked, with saving, welcome and held", function()
	local v = assert(MoonRules.state({
		balance = 1240, earned = 2000, owned = { cup_a = true, bad = "yes" }, gifts = { cup_a = "MINA", x = 3 },
		equipped = { CUP = "cup_a" }, album = { han = 2, bad = -1 }, stats = { meals = 4 }, shifts = { Cook = 2 },
		best = { toastTable = 6 }, visits = { Umbra = true }, met = { han = true }, umbra = 1700000000,
		saving = false, welcome = true, held = "han", grants = { "g1" },
	}), "a view")
	eq(v.balance, 1240, "balance")
	eq(v.owned.cup_a, true, "owned")
	eq(v.owned.bad, nil, "an owned flag that isn't true drops")
	eq(v.gifts.cup_a, "MINA", "the ribbon's sender")
	eq(v.gifts.x, nil, "a sender that isn't a name drops")
	eq(v.equipped.CUP, "cup_a", "equipped")
	eq(v.album.han, 2, "album count")
	eq(v.album.bad, nil, "a negative count drops")
	eq(v.stats.meals, 4, "stats")
	eq(v.shifts.Cook, 2, "shifts")
	eq(v.best.toastTable, 6, "best")
	eq(v.visits.Umbra, true, "visits")
	eq(v.met.han, true, "met")
	eq(v.umbra, 1700000000, "umbra")
	eq(v.saving, false, "saving off")
	eq(v.welcome, true, "welcome")
	eq(v.held, "han", "held")
	local empty = assert(MoonRules.state({}), "an empty table is a view")
	eq(empty.balance, 0, "no balance reads 0")
	eq(empty.saving, true, "saving unless State says off")
	eq(empty.welcome, false, "no welcome")
	eq(empty.held, nil, "nothing held")
	eq(next(empty.owned), nil, "nothing owned")
	eq(empty.umbra, nil, "no umbra")
	local wrong = assert(MoonRules.state({ balance = "9", owned = 3, saving = "no", welcome = 1 }), "wrong types")
	eq(wrong.balance, 0, "a balance that isn't a number")
	eq(next(wrong.owned), nil, "owned that isn't a table")
	eq(wrong.saving, true, "only false turns saving off")
	eq(wrong.welcome, false, "only true is a welcome")
	eq(MoonRules.state(nil), nil, "nil")
	eq(MoonRules.state("x"), nil, "a string")
end)

test("catalogue, stat groups and stars: decoded from their JSON, nil or empty when malformed", function()
	local cat = assert(MoonRules.catalogue(SMALL), "the small catalogue")
	eq(#cat.slots, 3, "slots")
	eq(cat.title, "TITLE", "title slot")
	eq(cat.played.MOVE, true, "played")
	eq(#cat.list, 5, "items")
	eq(cat.byId.title_won.price, nil, "an earned title has no price")
	eq(cat.byId.cup_b.price, 250, "a price")
	local house = assert(MoonRules.catalogue(houseJson()), "the house catalogue")
	eq(#house.list, #Catalogue.List, "every house item")
	eq(MoonRules.catalogue(nil), nil, "nil")
	eq(MoonRules.catalogue({ Slots = "CUP", List = {} }), nil, "slots not a list")
	eq(MoonRules.catalogue({ Slots = { "CUP" } }), nil, "no list")
	local R = assert(MoonRules.statGroups(Kit.Profile.Stats, Kit.Profile.StatGroups), "Kit.Profile's groups")
	eq(#R.statGroups, 3, "three groups")
	eq(R.stats.Table[1], "meals", "the first stat")
	eq(MoonRules.statGroups(Kit.Profile.Stats, { "Nope" }), nil, "a group with no stats")
	eq(MoonRules.statGroups(nil, Kit.Profile.StatGroups), nil, "no stats")
	local stars = MoonRules.stars({ a = { name = "A", kind = "actor" }, b = { kind = "chef" }, [3] = { name = "C" } })
	eq(stars.a.name, "A", "a named star")
	eq(stars.b, nil, "a star without a name drops")
	eq(stars[3], nil, "a star without an id drops")
	eq(next(MoonRules.stars(nil)), nil, "no roster: no stars")
end)

-- ---------------------------------------------------------------- the tabs
test("tabs: EVENTS alone before any State, every tab after; the chosen one while it is enabled", function()
	local order = { "Shop", "Owned", "Album", "Stats", "Events" }
	local before = MoonRules.tabs(order, false, "Events")
	for i, t in before do
		eq(t.name, order[i], "order " .. i)
		eq(t.enabled, t.name == "Events", t.name .. " before State")
	end
	for _, t in MoonRules.tabs(order, true, "Events") do
		eq(t.enabled, true, t.name .. " after State")
	end
	eq(MoonRules.tab(nil, order, false, "Events"), "Events", "before State: EVENTS")
	eq(MoonRules.tab("Album", order, false, "Events"), "Events", "a profile tab chosen before State")
	eq(MoonRules.tab(nil, order, true, "Events"), "Shop", "after State, none chosen: SHOP")
	eq(MoonRules.tab("Album", order, true, "Events"), "Album", "the chosen tab")
	eq(MoonRules.tab("Events", order, true, "Events"), "Events", "EVENTS chosen")
	eq(MoonRules.tab("Gone", order, true, "Events"), "Shop", "an unknown tab")
end)

-- ---------------------------------------------------------------- SHOP
test("shop: by slot, priced items only, price chips, BUY and GIFT by the balance and what is owned", function()
	local cat = assert(MoonRules.catalogue(SMALL))
	local view = assert(MoonRules.state({ balance = 200, owned = { cup_a = true } }))
	local rows = MoonRules.shop(cat, view, W)
	local want = {
		{ heading = "CUP" },
		{ item = "cup_a", chip = "OWNED", owned = true, buy = false, gift = true },
		{ item = "cup_b", chip = "M250", owned = false, buy = false, gift = false },
		{ heading = "MOVE" },
		{ item = "move_a", chip = "M300", owned = false, buy = false, gift = false },
		{ heading = "TITLE" },
		{ item = "title_reg", chip = "M150", owned = false, buy = true, gift = true },
	}
	eq(#rows, #want, "rows (the earned title not sold)")
	for i, w in want do
		for k, v in w do
			eq(rows[i][k], v, "row " .. i .. "'s " .. k)
		end
	end
	eq(rows[3].name, "CUP B", "a name")
	-- an item at exactly the balance can be bought
	local exact = MoonRules.shop(cat, assert(MoonRules.state({ balance = 250 })), W)
	eq(exact[3].buy, true, "250 at a balance of 250")
	-- the house catalogue: 13 slots and the 55 priced items (65 less the 10 earned titles)
	local house = MoonRules.shop(assert(MoonRules.catalogue(houseJson())), assert(MoonRules.state({})), W)
	local headings, items = 0, 0
	for _, r in house do
		if r.heading then
			headings += 1
		else
			items += 1
			eq(r.buy, false, r.item .. " unaffordable at 0")
		end
	end
	eq(headings, 13, "every slot sells something")
	eq(items, 55, "the priced items")
end)

-- ---------------------------------------------------------------- OWNED
test("owned: by slot, EQUIP lit on what's worn, none in a played slot, a gift's ribbon, titles among them", function()
	local cat = assert(MoonRules.catalogue(SMALL))
	local view = assert(MoonRules.state({
		owned = { cup_a = true, cup_b = true, move_a = true, title_won = true },
		equipped = { CUP = "cup_b" }, gifts = { move_a = "MINA" },
	}))
	local rows = MoonRules.owned(cat, view, W)
	local want = {
		{ heading = "CUP" },
		{ item = "cup_a", worn = false, equip = true },
		{ item = "cup_b", worn = true, equip = true },
		{ heading = "MOVE" },
		{ item = "move_a", worn = false, equip = false, from = "FROM MINA" },
		{ heading = "TITLE" },
		{ item = "title_won", worn = false, equip = true },
	}
	eq(#rows, #want, "rows")
	for i, w in want do
		for k, v in w do
			eq(rows[i][k], v, "row " .. i .. "'s " .. k)
		end
	end
	eq(rows[2].from, nil, "no ribbon on a bought item")
	eq(#MoonRules.owned(cat, assert(MoonRules.state({})), W), 0, "nothing owned: no rows")
end)

-- ---------------------------------------------------------------- ALBUM
test("album: the stars by name, then a group's five as a set; silhouettes, counts and the held card", function()
	local stars = MoonRules.stars({
		han_seoah = { name = "HAN SEOAH", kind = "actor" },
		oda_ryu = { name = "CHEF ODA RYU", kind = "chef" },
		unbroken_gaeul = { name = "GAEUL", kind = "idol", group = "UNBROKEN", role = "RAPPER" },
		unbroken_ira = { name = "IRA", kind = "idol", group = "UNBROKEN", role = "LEAD VOCAL" },
		unbroken_haneul = { name = "HANEUL", kind = "idol", group = "UNBROKEN", role = "MAIN VOCAL" },
		unbroken_kaede = { name = "KAEDE", kind = "idol", group = "UNBROKEN", role = "LEADER, MAIN DANCER" },
		unbroken_suzu = { name = "SUZU", kind = "idol", group = "UNBROKEN", role = "MAKNAE" },
	})
	local view = assert(MoonRules.state({ album = { han_seoah = 1, unbroken_ira = 2, unbroken_suzu = 1 },
		held = "unbroken_ira" }))
	local sections = MoonRules.album(stars, view, W)
	eq(#sections, 2, "the solos and UNBROKEN")
	local solo = sections[1]
	eq(solo.group, nil, "the solos have no group")
	eq(#solo.cards, 2, "two solos")
	eq(solo.cards[1].id, "oda_ryu", "CHEF ODA RYU before HAN SEOAH")
	eq(solo.cards[1].collected, false, "a silhouette")
	eq(solo.cards[1].count, 0, "none of it")
	eq(solo.cards[2].collected, true, "HAN SEOAH collected")
	eq(solo.cards[2].detail, "ACTOR", "a solo's kind")
	eq(solo.cards[2].back, "x1", "its back")
	local set = sections[2]
	eq(set.group, "UNBROKEN", "the group")
	eq(set.set, "2/5", "two of the five")
	local names = {}
	for _, c in set.cards do
		table.insert(names, c.name)
	end
	eq(table.concat(names, ","), "GAEUL,HANEUL,IRA,KAEDE,SUZU", "the five by name")
	eq(set.cards[3].detail, "LEAD VOCAL", "a member's role")
	eq(set.cards[3].count, 2, "IRA twice")
	eq(set.cards[3].held, true, "IRA in hand")
	eq(set.cards[5].held, false, "SUZU not in hand")
	eq(#MoonRules.album(MoonRules.stars(nil), view, W), 0, "no roster: an empty album")
end)

-- ---------------------------------------------------------------- STATS
test("stats: the three groups' lines through ProfileRules.statRows, numbers grouped, UMBRA FOUND yes or no", function()
	local R = assert(MoonRules.statGroups(Kit.Profile.Stats, Kit.Profile.StatGroups))
	local view = assert(MoonRules.state({
		stats = { meals = 1240, perfectPieces = 3 }, shifts = { Cook = 2, Dj = 1 },
		visits = { HwaMain = true, Umbra = true }, met = { han = true }, album = { han = 1, ira = 2 },
		umbra = 1700000000,
	}))
	local lines = MoonRules.stats(ProfileRules.statRows(view, R), W)
	eq(#lines, 3 + 15, "three headings and fifteen rows")
	local read = {}
	for _, l in lines do
		if l.label then
			read[l.label] = l.value
		end
	end
	eq(lines[1].heading, "TABLE", "the first heading")
	eq(lines[7].heading, "WORK", "the second")
	eq(lines[13].heading, "NIGHT", "the third")
	eq(read.meals, "1,240", "meals")
	eq(read.perfectPieces, "3", "perfect pieces")
	eq(read.burntPieces, "0", "none burnt")
	eq(read.shifts, "3", "shifts sum the roles")
	eq(read.venues, "2", "venues count the visits")
	eq(read.celebsMet, "1", "stars met")
	eq(read.photocards, "2", "cards in the album")
	eq(read.umbraFound, "Y", "UMBRA found")
	local none = MoonRules.stats(ProfileRules.statRows(assert(MoonRules.state({})), R), W)
	eq(none[#none - 1].value, "N", "UMBRA not found")
end)

-- ---------------------------------------------------------------- the disc and the toast
test("the ring: lit while open, breathing while an event or the welcome runs, still with reduce motion", function()
	for _, c in {
		{ false, false, false, false, "Rest" },
		{ false, false, false, true, "Rest" },
		{ false, true, false, false, "Pulse" },
		{ false, false, true, false, "Pulse" },
		{ false, true, true, false, "Pulse" },
		{ false, true, false, true, "Lit" },
		{ false, false, true, true, "Lit" },
		{ true, false, false, false, "Lit" },
		{ true, true, false, false, "Lit" },
		{ true, false, true, true, "Lit" },
	} do
		eq(MoonRules.ring(c[1], c[2], c[3], c[4]), c[5], string.format("open %s live %s welcome %s still %s",
			tostring(c[1]), tostring(c[2]), tostring(c[3]), tostring(c[4])))
	end
	eq(MoonRules.welcomeUntil(100, W), 106, "two breaths of 3 s")
end)

test("the toast queue: one at a time, each after the last has faded and after a staff banner", function()
	local q = MoonRules.queue()
	local a = MoonRules.push(q, "+20 MOON MEAL", 10, 0, W)
	eq(a.start, 10, "the first at once")
	eq(a.hide, 13, "shown ToastSeconds")
	eq(a.gone, 14, "faded after ToastFade")
	local b = MoonRules.push(q, "+5 MOON TOAST", 11, 0, W)
	eq(b.start, 14, "the second once the first has faded")
	eq(b.gone, 18, "and gone 4 s later")
	local c = MoonRules.push(q, "+25 MOON VISIT", 30, 0, W)
	eq(c.start, 30, "an idle queue shows at once")
	local d = MoonRules.push(q, "+10 MOON DAILY", 31, MoonRules.bannerUntil(30, W), W)
	eq(d.start, 39, "after the banner sent at 30 (8 s held, 1 s fading)")
	eq(MoonRules.bannerUntil(nil, W), 0, "no banner")
	eq(MoonRules.push(MoonRules.queue(), "X", 50, MoonRules.bannerUntil(10, W), W).start, 50, "a banner long gone")
end)

-- ---------------------------------------------------------------- layout
test("layout: chips up to Unit, the panel as wide as its tabs need, the album's cards on the grid", function()
	eq(MoonRules.chipWidth(30, W), 56, "30 + 24 = 54, up to 56")
	eq(MoonRules.chipWidth(32, W), 56, "32 + 24 = 56 exactly")
	eq(MoonRules.chipWidth(33, W), 60, "33 + 24 = 57, up to 60")
	eq(MoonRules.panelWidth(76, 5, W), 452, "five 76 chips, four gaps, the padding: 380 + 32 + 40")
	eq(MoonRules.panelWidth(56, 5, W), 384, "narrower tabs: PanelWidth")
	local w, h = MoonRules.grid(344, W)
	eq(w, 108, "(344 - 16) / 3 = 109.3, down to 108")
	eq(h, 144, "108 x 4 / 3")
	w, h = MoonRules.grid(412, W)
	eq(w, 132, "(412 - 16) / 3 = 132")
	eq(h, 176, "132 x 4 / 3")
end)

test("gift targets: everyone in the server but the giver, by name", function()
	local out = MoonRules.giftTargets({
		{ id = 1, name = "ZED" }, { id = 2, name = "AMY" }, { id = 3, name = "ME" }, { id = 4, name = "AMY" },
	}, 3)
	eq(#out, 3, "three others")
	eq(out[1].id, 2, "AMY (2)")
	eq(out[2].id, 4, "AMY (4)")
	eq(out[3].id, 1, "ZED")
	eq(#MoonRules.giftTargets({ { id = 3, name = "ME" } }, 3), 0, "alone")
end)

-- ---------------------------------------------------------------- Kit.Moon
test("Kit: every entry publishes as an attribute, the spacing system is Kit.Display's, the contract Kit.Profile's", function()
	for name, value in M do
		local t = type(value)
		truthy(t == "string" or t == "number" or t == "boolean", "Kit.Moon." .. name .. " is a " .. t)
	end
	for _, name in Kit.DisplaySpacing do
		eq(M[name], Kit.Display[name], "Kit.Moon." .. name)
	end
	eq(M.PanelWidth % Kit.Display.Unit, 0, "PanelWidth on the grid")
	local P = Kit.Profile.Client
	for _, name in { "Folder", "Config", "Request", "State", "Toast", "RequestGap", "ToastSeconds", "PulseBreaths" } do
		eq(M[name], P[name], "Kit.Moon." .. name)
	end
	eq(M.EdgeSelf, P.EdgeName, "the disc")
	eq(M.Tabs, table.concat(P.Tabs, ","), "the tabs")
	eq(M.PulsePeriod, Kit.Events.PulsePeriod, "the event's breath")
	eq(M.ReduceMotion, Kit.ClubLife.Client.ReduceMotion, "reduce motion's attribute")
	local edge = string.split(Kit.Display.EdgeButtons, ",")
	local at = table.find(edge, M.EdgeSelf)
	truthy(at, "MOON in EdgeButtons")
	eq(edge[at - 1], Kit.Emotes.EdgeSelf, "MOON over EMOTE")
	eq(edge[at + 1], Kit.PhotoMode.EdgeSelf, "MOON under PHOTO")
end)

test("Kit: the words are upper-case English, no middle dot, every tab and stat has its words", function()
	for name, value in M do
		if type(value) == "string" and not string.match(name, "Attribute$") and name ~= "Tabs" and name ~= "EdgeSelf"
			and name ~= "EventsTab" and name ~= "YesNoStats" and name ~= "ReduceMotion" and name ~= "LabelFont"
			and not table.find({ "Folder", "Config", "Request", "State", "Toast" }, name) then
			local words = string.gsub(value, "%%%d*[ds]", "") -- a format's slots (%d, %s) stay lower case
			eq(string.upper(words), words, "Kit.Moon." .. name .. " in capitals")
		end
		if type(value) == "string" then
			for _, c in utf8.codes(value) do
				truthy(c < 128, "Kit.Moon." .. name .. " has a non-ASCII character")
			end
		end
	end
	for _, tab in string.split(M.Tabs, ",") do
		truthy(type(M["Tab_" .. tab]) == "string", "a word for the tab " .. tab)
	end
	for _, group in Kit.Profile.StatGroups do
		truthy(type(M["Group_" .. group]) == "string", "a heading for " .. group)
		for _, name in Kit.Profile.Stats[group] do
			truthy(type(M["Stat_" .. name]) == "string", "a label for " .. name)
		end
	end
	for _, name in string.split(M.YesNoStats, ",") do
		truthy(M["Stat_" .. name], "a yes-or-no stat is a stat: " .. name)
	end
	eq(MoonRules.total(1240, M), "MOON 1,240", "Kit's total")
	eq(MoonRules.price(300, M), "MOON 300", "Kit's price chip")
	eq(MoonRules.welcomeUntil(0, M), Kit.Profile.Client.PulseBreaths * Kit.Events.PulsePeriod, "Kit's welcome")
	eq(MoonRules.bannerUntil(0, M), Kit.Atmosphere.Banner.Hold + Kit.Atmosphere.Banner.Fade, "Kit's banner")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
