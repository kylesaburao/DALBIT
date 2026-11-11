-- Offline tests for the MOON panel (phase 6c1; docs/detail-notes/6c-design.md decisions 17, 20, 21, 22, 26, 28 and
-- 29): the pure module studio/player/client/MoonRules.luau (numbers, the decoding of State and Config in the profile
-- server's shapes, the tabs, SHOP's and OWNED's rows with STAFF use, the ALBUM's sets, STATS' lines, the disc's look,
-- the toast queue and the layout arithmetic, the panel's state and its transitions (MoonHudState), the names
-- (MoonNames, MoonRules' name tables), the use of the shop's dances and
-- emotes outside the panel (usable, playable; EmoteList.shop on the house catalogue) and Kit.MoonPanel as published.
-- Plan.luau and Kit.luau are passed in as source text and loaded in a shim
-- environment (as studio/player/tests/events.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules' tests use
-- their own words and sizes (W, Kit's shape) where a value is worked by hand, so the expectations don't move when
-- Kit's are tuned; Kit's own are checked at the end.
local MoonRules = require("../client/MoonRules")
local MoonNames = require("../client/MoonNames")
local MoonHudState = require("../client/MoonHudState")
local HudLayout = require("../client/HudLayout")
local Catalogue = require("../../build/Catalogue")
local EmoteList = require("../EmoteList")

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
local M = Kit.MoonPanel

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

local CLOSE = 1e-9 -- a float's rounding, for values worked through a scale and back
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > CLOSE * math.max(1, math.abs(expected)) then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the tests' own words and sizes (Kit.MoonPanel's shape)
local W = {
	SavingOff = "SO",
	PriceFormat = "M%s", RobuxActionFormat = "%s+%s", Thousands = ",", Owned = "OWNED", GiftFrom = "FROM %s",
	DateFormat = "!%Y-%m-%d", SetFormat = "%d/%d", Yes = "Y", No = "N", YesNoStats = "umbraFound",
	Group_Table = "TABLE", Group_Work = "WORK", Group_Night = "NIGHT",
	PulseBreaths = 2, PulsePeriod = 3, ToastSeconds = 3, ToastFade = 1, BannerHold = 8, BannerFade = 1,
	Unit = 4, ChipPaddingX = 12, RowGap = 8, PanelPadding = 20, PanelWidth = 384, AlbumColumns = 3, CardAspect = 4 / 3,
	ButtonGap = 16, ScreenMargin = 16,
	ButtonText = "M", Unavailable = "NA", Tab_Shop = "SH", Tab_Owned = "OW", Tab_Events = "EV",
	Buy = "B", Gift = "G", Equip = "E", Worn = "W", Send = "S", ForYou = "FY", ForSomeoneHere = "FS", ForStaff = "FT",
	GiftHeading = "TO", NoPlayers = "NONE",
}
setmetatable(W, {
	__index = function(_, k) -- a stat's label is its own name, so a line reads back as the stat it is
		return if type(k) == "string" and string.sub(k, 1, 5) == "Stat_" then string.sub(k, 6) else nil
	end,
})

-- a small catalogue as the server's Config JSON decodes ({ slots, title, played, items })
local SMALL = {
	slots = { "CUP", "MOVE", "TITLE" },
	title = "TITLE",
	played = { "MOVE" },
	items = {
		{ id = "cup_a", name = "CUP A", slot = "CUP", price = 150, earned = false },
		{ id = "cup_b", name = "CUP B", slot = "CUP", price = 250, earned = false },
		{ id = "move_a", name = "MOVE A", slot = "MOVE", price = 300, earned = false },
		{ id = "title_reg", name = "REGULAR", slot = "TITLE", price = 150, earned = false },
		{ id = "title_won", name = "WON", slot = "TITLE", earned = true },
	},
}
-- the house catalogue as the server encodes it
local function houseJson()
	local items, played = {}, {}
	for _, item in Catalogue.List do
		table.insert(items, { id = item.id, name = item.name, slot = item.slot, price = item.price,
			earned = item.earn ~= nil, sale = item.sale })
	end
	for _, slot in Catalogue.Slots do
		if Catalogue.Played[slot] then
			table.insert(played, slot)
		end
	end
	return { slots = Catalogue.Slots, title = Catalogue.Title, played = played, items = items }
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
	eq(MoonRules.price(1000, W), "M1,000", "a price")
end)

-- ---------------------------------------------------------------- State and Config
test("state: the server's arrays decoded, checked, with saving, welcome and staff", function()
	local v = assert(MoonRules.state({
		balance = 1240, earned = 2000,
		owned = { { id = "cup_a", from = "MINA" }, { id = "cup_b" }, { from = "X" }, "junk" },
		equipped = { { slot = "CUP", id = "cup_a" }, { slot = "NECK" } },
		album = { { star = "han", at = 1700000000 }, { at = 3 } },
		statRows = { { group = "Table", name = "meals", value = 4 }, { group = "Table", name = "bad", value = -1 } },
		saving = false, welcome = true, staff = true,
	}), "a view")
	eq(v.balance, 1240, "balance")
	eq(v.owned.cup_a, true, "owned")
	eq(v.owned.cup_b, true, "owned without a ribbon")
	eq(v.gifts.cup_a, "MINA", "the ribbon's sender")
	eq(v.gifts.cup_b, nil, "no ribbon")
	eq(v.equipped.CUP, "cup_a", "equipped")
	eq(v.equipped.NECK, nil, "an equip without an id drops")
	eq(v.album.han, 1700000000, "a card's time")
	eq(#v.statRows, 1, "a row with a bad value drops")
	eq(v.statRows[1].value, 4, "a row's value")
	eq(v.saving, false, "saving off")
	eq(v.welcome, true, "welcome")
	eq(v.staff, true, "staff")
	local empty = assert(MoonRules.state({}), "an empty table is a view")
	eq(empty.balance, 0, "no balance reads 0")
	eq(empty.saving, true, "saving unless State says off")
	eq(empty.welcome, false, "no welcome")
	eq(empty.staff, false, "not staff")
	eq(next(empty.owned), nil, "nothing owned")
	eq(#empty.statRows, 0, "no rows")
	local wrong = assert(MoonRules.state({ balance = "9", owned = 3, saving = "no", welcome = 1, staff = "yes" }))
	eq(wrong.balance, 0, "a balance that isn't a number")
	eq(next(wrong.owned), nil, "owned that isn't a list")
	eq(wrong.saving, true, "only false turns saving off")
	eq(wrong.welcome, false, "only true is a welcome")
	eq(wrong.staff, false, "only true is staff")
	eq(MoonRules.state(nil), nil, "nil")
	eq(MoonRules.state("x"), nil, "a string")
end)

test("catalogue and stars: decoded from Config's JSON, nil or empty when malformed", function()
	local cat = assert(MoonRules.catalogue(SMALL), "the small catalogue")
	eq(#cat.slots, 3, "slots")
	eq(cat.title, "TITLE", "title slot")
	eq(cat.played.MOVE, true, "played")
	eq(cat.played.CUP, nil, "not played")
	eq(#cat.list, 5, "items")
	eq(cat.byId.title_won.price, nil, "an earned title has no price")
	eq(cat.byId.cup_b.price, 250, "a price")
	local house = assert(MoonRules.catalogue(houseJson()), "the house catalogue")
	eq(#house.list, #Catalogue.List, "every house item")
	eq(MoonRules.catalogue(nil), nil, "nil")
	eq(MoonRules.catalogue({ slots = "CUP", items = {} }), nil, "slots not a list")
	eq(MoonRules.catalogue({ slots = { "CUP" } }), nil, "no items")
	local stars = MoonRules.stars({ { id = "a", name = "A" }, { id = "b" }, { name = "C" },
		{ id = "d", name = "D", group = "G" } })
	eq(stars.a.name, "A", "a named star")
	eq(stars.a.group, nil, "outside a group")
	eq(stars.d.group, "G", "in a group")
	eq(stars.b, nil, "a star without a name drops")
	eq(next(MoonRules.stars(nil)), nil, "no roster: no stars")
	eq(next(MoonRules.stars({})), nil, "an empty roster")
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
	local view = assert(MoonRules.state({ balance = 200, owned = { { id = "cup_a" } } }))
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
	for _, r in rows do
		eq(r.equip or false, false, "no EQUIP in SHOP without STAFF")
	end
	-- STAFF: EQUIP on every sold item outside a played slot, lit on what's worn
	local staff = MoonRules.shop(cat, assert(MoonRules.state({ staff = true, equipped = { { slot = "CUP", id = "cup_b" } } })), W)
	eq(staff[2].equip, true, "cup_a usable by STAFF")
	eq(staff[3].worn, true, "cup_b worn")
	eq(staff[5].equip, false, "a MOVE is played, never equipped")
	eq(staff[7].equip, true, "a bought title")
	-- an item at exactly the balance can be bought
	local exact = MoonRules.shop(cat, assert(MoonRules.state({ balance = 250 })), W)
	eq(exact[3].buy, true, "250 at a balance of 250")
	-- the house catalogue: a heading per slot that sells something and a row per item with a MOON price (the earned
	-- titles, the premium items and the VIP set have none)
	local sellingSlots, pricedItems = {}, 0
	for _, item in Catalogue.List do
		if item.price ~= nil then
			pricedItems += 1
			sellingSlots[item.slot] = true
		end
	end
	local sellingCount = 0
	for _ in sellingSlots do
		sellingCount += 1
	end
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
	eq(headings, sellingCount, "a heading per selling slot")
	eq(items, pricedItems, "the priced items")
end)

-- ---------------------------------------------------------------- OWNED
test("owned: by slot, EQUIP lit on what's worn, none in a played slot, a gift's ribbon, titles among them", function()
	local cat = assert(MoonRules.catalogue(SMALL))
	local view = assert(MoonRules.state({
		owned = { { id = "cup_a" }, { id = "cup_b" }, { id = "move_a", from = "MINA" }, { id = "title_won" } },
		equipped = { { slot = "CUP", id = "cup_b" } },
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
	-- STAFF: every sold item usable, so all of SHOP's (and an earned title only once owned)
	local staff = MoonRules.owned(cat, assert(MoonRules.state({ staff = true })), W)
	eq(#staff, 3 + 4, "three slots and the four sold items")
	for _, r in staff do
		truthy(r.item ~= "title_won", "an earned title isn't sold")
	end
end)

-- ---------------------------------------------------------------- ALBUM
test("usable and playable: owned, or sold to STAFF; free slices always; nothing usable without a State", function()
	local v = assert(MoonRules.state({ owned = { { id = "move_a" } } }))
	eq(MoonRules.usable(v, "move_a", true), true, "owned")
	eq(MoonRules.usable(v, "move_b", true), false, "not owned")
	eq(MoonRules.usable(nil, "move_a", true), false, "no State yet")
	local staff = assert(MoonRules.state({ staff = true }))
	eq(MoonRules.usable(staff, "move_b", true), true, "sold, to STAFF")
	eq(MoonRules.usable(staff, "title_won", false), false, "STAFF: an earned title isn't sold")
	local free = { name = "BOUNCE", key = "Bounce" }
	local shop = { name = "MOVE A", key = "MoveA", item = "move_a", price = 300 }
	local other = { name = "MOVE B", key = "MoveB", item = "move_b", price = 300 }
	eq(MoonRules.playable(nil, free), true, "a free dance without a State")
	eq(MoonRules.playable(nil, shop), false, "a shop dance without a State")
	eq(MoonRules.playable(v, shop), true, "an owned shop dance")
	eq(MoonRules.playable(v, other), false, "an unowned one")
	eq(MoonRules.playable(staff, other), true, "an unowned one, to STAFF")
end)

test("shop dances and emotes: dances on their style's tab, emotes on their page, all uploaded", function()
	local M = Kit.MoonPanel
	local list = EmoteList.shop(Catalogue, Kit.ClubLife.Anim, Kit.Profile.Emotes, Kit.Emotes.DanceTabs, M.EmotePage)
	local played, onPage = 0, 0
	for _, item in Catalogue.List do
		played += if Catalogue.Played[item.slot] then 1 else 0
	end
	eq(#list, played, "every MOVE and EMOTE item listed")
	for _, slice in list do
		local item = Catalogue.Items[slice.item]
		eq(slice.name, item.name, slice.item .. "'s name")
		eq(slice.price, item.price, slice.item .. "'s price")
		eq(slice.group, if slice.dance then Catalogue.Style[slice.item] else M.EmotePage, slice.item .. "'s group")
		eq(item.slot == "MOVE", slice.dance, slice.item .. ": a MOVE is a dance, an EMOTE not")
		eq(slice.loop, slice.dance, slice.item .. ": a dance loops, an emote plays once")
		onPage += if slice.group == M.EmotePage then 1 else 0
	end
	truthy(onPage <= Kit.Emotes.MaxSlices, "the emote page fits the wheel")
	-- brief 25 answer 4: the club four on CLUB, the two kicks on HARD (Kit.Emotes.DanceTabs' keys)
	local tabOf = {}
	for _, tab in Kit.Emotes.DanceTabs do
		tabOf[tab.name] = tab.key
	end
	for _, id in { "move_tutting", "move_waacking", "move_heel_turn", "move_steel_stomp" } do
		eq(Catalogue.Style[id], tabOf.Club, id .. " on CLUB")
	end
	for _, id in { "move_shuffle_kick", "move_hardstyle_kick" } do
		eq(Catalogue.Style[id], tabOf.Hard, id .. " on HARD")
	end
	eq(MoonRules.usable(nil, list[1].item, true), false, "dimmed without a State")
end)

test("scrollTo: the row's place on the canvas, clamped to it, whatever the HUD scale and the scroll", function()
	-- the SHOP canvas as a frame under a UIScale reports it: a row `down` canvas units under the canvas's top, the
	-- canvas `tall` and the window `window` canvas units, read at HUD scale s with the canvas scrolled `scrolled` screen
	-- px and the panel's top at screen y `top`
	local function reading(s: number, down: number, tall: number, window: number, scrolled: number, top: number)
		local canvasTop = top - scrolled
		return canvasTop + down * s, canvasTop, tall * s, window * s
	end
	for _, s in { 1, 0.7, 0.96, 1.4 } do
		-- CanvasPosition in screen px (px 1)
		local rowY, topY, canvasH, windowH = reading(s, 2236, 2820, 520, 0, 150)
		near(MoonRules.scrollTo(rowY, topY, canvasH, windowH, 1), 2236 * s, "far down the list at scale " .. s)
		rowY, topY, canvasH, windowH = reading(s, 988, 2820, 520, 300, 141)
		near(MoonRules.scrollTo(rowY, topY, canvasH, windowH, 1), 988 * s, "from a scrolled canvas at scale " .. s)
		rowY, topY, canvasH, windowH = reading(s, 24, 2820, 520, 0, 150)
		near(MoonRules.scrollTo(rowY, topY, canvasH, windowH, 1), 24 * s, "near the top at scale " .. s)
		rowY, topY, canvasH, windowH = reading(s, 2780, 2820, 520, 0, 150)
		near(MoonRules.scrollTo(rowY, topY, canvasH, windowH, 1), (2820 - 520) * s, "the last row: the canvas's end")
		-- CanvasPosition in canvas units (px the HUD scale)
		rowY, topY, canvasH, windowH = reading(s, 2236, 2820, 520, 100, 150)
		near(MoonRules.scrollTo(rowY, topY, canvasH, windowH, s), 2236, "in canvas units at scale " .. s)
		rowY, topY, canvasH, windowH = reading(s, 2780, 2820, 520, 0, 150)
		near(MoonRules.scrollTo(rowY, topY, canvasH, windowH, s), 2820 - 520, "clamped in canvas units")
	end
	eq(MoonRules.scrollTo(100, 100, 2000, 500, 1), 0, "the first row: no scroll")
	eq(MoonRules.scrollTo(400, 100, 300, 500, 1), 0, "a canvas shorter than its window never scrolls")
	eq(MoonRules.scrollTo(90, 100, 2000, 500, 1), 0, "never above the canvas's top")
end)

test("grid's row: three cells and two RowGaps, under the content by less than three Units", function()
	for contentW = 300, 360 do
		local w, _, row = MoonRules.grid(contentW, W)
		eq(row, 3 * w + 2 * W.RowGap, "three cells, two gaps at " .. contentW)
		truthy(row <= contentW and contentW - row < W.AlbumColumns * W.Unit, "the slack under 3 Units at " .. contentW)
	end
end)

test("toastRoom: a pill as wide as it, placed by toastX, stands within the margins and clear of the panel", function()
	eq(MoonRules.toastRoom(1280, nil, 1, W), 1280 - 2 * 16, "no panel: the screen less its margins")
	eq(MoonRules.toastRoom(1280, 800, 0.7, W), 800 - (16 + 16) * 0.7, "a panel: its left less the gap and margin")
	for _, case in { { 800, 1 }, { 800, 0.7 }, { 260, 1 }, { 331, 0.7 } } do
		local left, s = case[1], case[2]
		local room = MoonRules.toastRoom(1280, left, s, W)
		local x = MoonRules.toastX(1280, room, left, s, W)
		truthy(math.abs(x - room / 2 - 16 * s) < 1e-9, "its left end at the margin")
		truthy(math.abs(x + room / 2 - (left - 16 * s)) < 1e-9, "its right end ButtonGap off the panel")
		local narrower = MoonRules.toastX(1280, room / 2, left, s, W)
		truthy(narrower + room / 4 <= left - 16 * s, "a narrower pill clear of the panel too")
	end
end)

test("toastWidth: the words, the pill's padding and the wrapper's ring inset, at the HUD scale", function()
	eq(MoonRules.toastWidth(100, 16, 2, 1), 136, "at the reference")
	eq(MoonRules.toastWidth(100, 16, 2, 0.5), 68, "scaled whole")
end)

test("toastX: the screen's middle; with a panel open, the strip left of it, never past the margin", function()
	eq(MoonRules.toastX(1280, 200, nil, 1, W), 640, "no panel")
	eq(MoonRules.toastX(1280, 200, 800, 1, W), (800 - 16) / 2, "the strip's middle")
	eq(MoonRules.toastX(1280, 200, 800, 0.7, W), (800 - 16 * 0.7) / 2, "the gap at the HUD scale")
	eq(MoonRules.toastX(700, 300, 260, 1, W), 16 + 150, "a narrow strip: its left end at the margin")
	eq(MoonRules.toastX(700, 300, 260, 0.7, W), 16 * 0.7 + 150, "the margin at the HUD scale")
end)

test("settled: two frames' readings alike", function()
	local a = { at = 900, canvas = 2800, window = 500 }
	eq(MoonRules.settled(nil, a), false, "the first frame")
	eq(MoonRules.settled(a, { at = 900, canvas = 2800, window = 500 }), true, "alike")
	eq(MoonRules.settled(a, { at = 944, canvas = 2800, window = 500 }), false, "the row moved")
	eq(MoonRules.settled(a, { at = 900, canvas = 2844, window = 500 }), false, "the canvas grew")
	eq(MoonRules.settled(a, { at = 900, canvas = 2800, window = 480 }), false, "the window shrank")
end)

test("pricedWidth: a name, RowGap and its price on one row, ChipPaddingX each side, up to Unit", function()
	eq(MoonRules.pricedWidth(100, 50, W), 184, "100 + 8 + 50 + 2 x 12 = 182, up to 184")
	eq(MoonRules.pricedWidth(96, 48, W), 176, "on the grid already")
	truthy(MoonRules.pricedWidth(100, 50, W) >= MoonRules.chipWidth(100, W), "never narrower than the name's chip")
end)

test("album: the stars by name, then a group's members as a set; silhouettes, dates and the held card", function()
	local stars = MoonRules.stars({
		{ id = "han_seoah", name = "HAN SEOAH" },
		{ id = "oda_ryu", name = "CHEF ODA RYU" },
		{ id = "unbroken_gaeul", name = "GAEUL", group = "UNBROKEN" },
		{ id = "unbroken_haneul", name = "HANEUL", group = "UNBROKEN" },
		{ id = "unbroken_ira", name = "IRA", group = "UNBROKEN" },
		{ id = "unbroken_kaede", name = "KAEDE", group = "UNBROKEN" },
		{ id = "unbroken_suzu", name = "SUZU", group = "UNBROKEN" },
	})
	local view = assert(MoonRules.state({ album = { { star = "han_seoah", at = 0 },
		{ star = "unbroken_ira", at = 86400 }, { star = "unbroken_suzu", at = 86400 * 365 } } }))
	local sections = MoonRules.album(stars, view, "unbroken_ira", W)
	eq(#sections, 2, "the solos and UNBROKEN")
	local solo = sections[1]
	eq(solo.group, nil, "the solos have no group")
	eq(#solo.cards, 2, "two solos")
	eq(solo.cards[1].id, "oda_ryu", "CHEF ODA RYU before HAN SEOAH")
	eq(solo.cards[1].collected, false, "a silhouette")
	eq(solo.cards[1].date, nil, "no date")
	eq(solo.cards[2].collected, true, "HAN SEOAH collected")
	eq(solo.cards[2].date, "1970-01-01", "its day, UTC")
	local set = sections[2]
	eq(set.group, "UNBROKEN", "the group")
	eq(set.set, "2/5", "two of the five")
	local names = {}
	for _, c in set.cards do
		table.insert(names, c.name)
	end
	eq(table.concat(names, ","), "GAEUL,HANEUL,IRA,KAEDE,SUZU", "the five by name")
	eq(set.cards[3].group, "UNBROKEN", "a member's group")
	eq(set.cards[3].date, "1970-01-02", "IRA a day later")
	eq(set.cards[5].date, "1971-01-01", "SUZU a year later")
	eq(set.cards[3].held, true, "IRA in hand")
	eq(set.cards[5].held, false, "SUZU not in hand")
	eq(MoonRules.album(stars, view, "oda_ryu", W)[1].cards[1].held, false, "a card not collected is never held")
	eq(#MoonRules.album(MoonRules.stars(nil), view, nil, W), 0, "no roster: an empty album")
end)

test("the card in hand: HeldItem while HeldKind is the card value, else none", function()
	local T = { HeldCard = "Card" }
	eq(MoonRules.heldCard("Card", "unbroken_ira", T), "unbroken_ira", "a photocard in hand")
	eq(MoonRules.heldCard("Drink", "soju", T), nil, "a drink in hand")
	eq(MoonRules.heldCard(nil, nil, T), nil, "nothing in hand")
	eq(MoonRules.heldCard("Card", nil, T), nil, "a card kind without its star")
	eq(MoonRules.heldCard("Card", 3, T), nil, "a star that isn't an id")
	eq(MoonRules.heldCard(Kit.Profile.Held.card, "han_seoah", M), "han_seoah", "Kit's card value")
	eq(M.HeldItemAttribute, Kit.Profile.Held.item, "Kit's item attribute")
	eq(M.HeldKindAttribute, Kit.Profile.Held.kind, "Kit's kind attribute")
end)

-- ---------------------------------------------------------------- STATS
test("stats: State's rows under their groups' headings, numbers grouped, UMBRA FOUND yes or no", function()
	local view = assert(MoonRules.state({ statRows = {
		{ group = "Table", name = "meals", value = 1240 }, { group = "Table", name = "toasts", value = 3 },
		{ group = "Work", name = "shifts", value = 0 },
		{ group = "Night", name = "umbraFound", value = 1 }, { group = "Night", name = "nightsOut", value = 12 },
	} }))
	local lines = MoonRules.stats(view.statRows, W)
	local want = {
		{ heading = "TABLE" }, { label = "meals", value = "1,240" }, { label = "toasts", value = "3" },
		{ heading = "WORK" }, { label = "shifts", value = "0" },
		{ heading = "NIGHT" }, { label = "umbraFound", value = "Y" }, { label = "nightsOut", value = "12" },
	}
	eq(#lines, #want, "lines")
	for i, w in want do
		for k, v in w do
			eq(lines[i][k], v, "line " .. i .. "'s " .. k)
		end
	end
	local none = MoonRules.stats({ { group = "Night", name = "umbraFound", value = 0 } }, W)
	eq(none[2].value, "N", "UMBRA not found")
	eq(#MoonRules.stats({}, W), 0, "no rows")
end)

-- ---------------------------------------------------------------- the disc and the toast
test("the welcome: PulseBreaths breaths of PulsePeriod", function()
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

test("the toast queue: a toast with its own seconds holds the next back for them", function()
	local q = MoonRules.queue()
	local a = MoonRules.push(q, "A NOTICE", 10, 0, W, W.ToastSeconds + 4)
	eq(a.hide, 10 + W.ToastSeconds + 4, "shown its own seconds")
	eq(a.gone, a.hide + W.ToastFade, "faded after ToastFade")
	local b = MoonRules.push(q, "+5 MOON TOAST", 11, 0, W)
	eq(b.start, a.gone, "the next once it has faded")
	eq(b.hide, b.start + W.ToastSeconds, "and shown ToastSeconds")
end)

-- ---------------------------------------------------------------- layout
test("layout: chips up to Unit, the album's cards on the grid", function()
	eq(MoonRules.chipWidth(30, W), 56, "30 + 24 = 54, up to 56")
	eq(MoonRules.chipWidth(32, W), 56, "32 + 24 = 56 exactly")
	eq(MoonRules.chipWidth(33, W), 60, "33 + 24 = 57, up to 60")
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

-- ---------------------------------------------------------------- the panel's state (MoonHudState)
test("state: new is closed with nothing picked, no profile, PanelWidth wide at scale 1", function()
	local s = MoonHudState.new(320)
	eq(s.open, false, "closed")
	eq(s.view, nil, "no view")
	eq(s.catalogue, nil, "no catalogue")
	eq(next(s.stars), nil, "no stars")
	eq(s.chosen, nil, "no tab chosen")
	eq(s.pickedItem, nil, "no item")
	eq(s.scrollItem, nil, "no scroll")
	eq(s.giftFor, nil, "no gift picker")
	eq(s.panelW, 320, "the width given")
	eq(s.hudScale, 1, "scale 1")
	truthy(MoonHudState.new(320).flipped ~= s.flipped, "each its own flipped set")
end)

test("state: a tab tap changes the tab only when enabled and not shown, and drops the scroll", function()
	local s = MoonHudState.new(320)
	s.shown, s.scrollItem = "Events", "a"
	eq(MoonHudState.chooseTab(s, "Shop", "Events"), false, "SHOP without a profile")
	eq(s.chosen, nil, "nothing chosen")
	eq(s.scrollItem, "a", "the scroll stands")
	eq(MoonHudState.chooseTab(s, "Events", "Events"), false, "the tab shown")
	s.view = {} :: any
	eq(MoonHudState.chooseTab(s, "Shop", "Events"), true, "SHOP with a profile")
	eq(s.chosen, "Shop", "SHOP chosen")
	eq(s.scrollItem, nil, "the scroll dropped")
end)

test("state: a shop request picks and scrolls to its item; a tap toggles an item and drops gift and scroll", function()
	local s = MoonHudState.new(320)
	s.giftFor = "x"
	MoonHudState.askShop(s, "a", "Shop")
	eq(s.chosen, "Shop", "SHOP")
	eq(s.pickedItem, "a", "picked")
	eq(s.scrollItem, "a", "scrolled to")
	eq(s.giftFor, nil, "gift picker closed")
	MoonHudState.askShop(s, nil, "Shop")
	eq(s.pickedItem, nil, "no item: the top")
	eq(s.scrollItem, nil, "no scroll")
	s.giftFor, s.scrollItem = "b", "b"
	MoonHudState.pickItem(s, "b")
	eq(s.pickedItem, "b", "tapped")
	eq(s.giftFor, nil, "gift dropped")
	eq(s.scrollItem, nil, "scroll dropped")
	MoonHudState.pickItem(s, "b")
	eq(s.pickedItem, nil, "untapped")
end)

test("state: GIFT toggles its picker, a card flips each tap, closing drops the scroll", function()
	local s = MoonHudState.new(320)
	MoonHudState.toggleGift(s, "a")
	eq(s.giftFor, "a", "open")
	MoonHudState.toggleGift(s, "b")
	eq(s.giftFor, "b", "moved")
	MoonHudState.toggleGift(s, "b")
	eq(s.giftFor, nil, "closed")
	MoonHudState.flipCard(s, "c1")
	eq(s.flipped.c1, true, "flipped")
	eq(s.pickedCard, "c1", "tapped")
	MoonHudState.flipCard(s, "c1")
	eq(s.flipped.c1, false, "back")
	MoonHudState.setOpen(s, true)
	s.scrollItem = "a"
	eq(s.open, true, "open")
	eq(s.scrollItem, "a", "the scroll stands while open")
	MoonHudState.setOpen(s, false)
	eq(s.open, false, "closed")
	eq(s.scrollItem, nil, "the scroll dropped")
end)

-- ---------------------------------------------------------------- the header, the tab track, the row actions
test("header: MOON and the balance's figure, the warn mark while not saving; PROFILE UNAVAILABLE without a view", function()
	local h = MoonRules.header(assert(MoonRules.state({ balance = 1240, saving = true })), W)
	eq(h.label, "M", "the label")
	eq(h.figure, "1,240", "the figure")
	eq(h.unavailable, nil, "available")
	eq(h.warn, false, "saving: no warn mark")
	eq(MoonRules.header(assert(MoonRules.state({ saving = false })), W).warn, true, "not saving: the warn mark")
	local none = MoonRules.header(nil, W)
	eq(none.label, "M", "the label without a view")
	eq(none.figure, nil, "no figure without a view")
	eq(none.unavailable, "NA", "PROFILE UNAVAILABLE in its place")
	eq(none.warn, false, "no warn mark without a view")
	eq(none.savingOff, nil, "no SAVING OFF without a view")
	eq(h.savingOff, nil, "saving: no SAVING OFF")
	eq(MoonRules.header(assert(MoonRules.state({ saving = false })), W).savingOff, "SO", "not saving: SAVING OFF")
end)

test("track: labels in order, the shown tab selected, EVENTS alone enabled before a State", function()
	local order = { "Shop", "Owned", "Events" }
	local before = MoonRules.track("Shop", order, false, "Events", W)
	eq(table.concat(before.labels, ","), "SH,OW,EV", "labels")
	eq(table.concat(before.names, ","), "Shop,Owned,Events", "names")
	eq(before.selected, 3, "EVENTS shown before a State")
	eq(before.enabled[1], false, "SHOP off before a State")
	eq(before.enabled[3], true, "EVENTS on")
	local after = MoonRules.track("Owned", order, true, "Events", W)
	eq(after.selected, 2, "the chosen tab")
	eq(after.enabled[1], true, "every tab on after a State")
	eq(MoonRules.track(nil, order, true, "Events", W).selected, 1, "the first tab when none is chosen")
	eq(MoonRules.track(nil, {}, true, "Events", W).selected, nil, "no tabs: none selected")
end)

-- a SHOP item as MoonRules.shop gives it, with `over` written over it
local function shopItem(over: { [string]: any })
	local r = { item = "cup_a", name = "CUP A", slot = "CUP", price = 150, robux = false, priceText = "M150", chip = "M150", owned = false, buy = true,
		gift = true, equip = false, worn = false }
	for k, v in over do
		r[k] = v
	end
	return r
end
local ACT, LOOK = MoonRules.Act, MoonRules.Look

test("opened: the price lit, FOR YOU with BUY, FOR SOMEONE HERE with GIFT; GIFT TO only while open", function()
	local o = MoonRules.opened(shopItem({}), false, {}, W)
	eq(o.title, "CUP A", "its name")
	eq(o.price.text, "M150", "its price")
	eq(o.price.look, LOOK.Lit, "the price lit")
	eq(o.price.act, ACT.Close, "a tap on the price closes it")
	eq(#o.lines, 2, "BUY and GIFT")
	eq(o.lines[1].label, "FY", "FOR YOU")
	eq(o.lines[1].action.act, ACT.Buy, "BUY")
	eq(o.lines[1].action.look, LOOK.Rest, "BUY at rest")
	eq(o.lines[2].label, "FS", "FOR SOMEONE HERE")
	eq(o.lines[2].action.act, ACT.Gift, "GIFT")
	eq(o.lines[2].action.look, LOOK.Rest, "GIFT at rest while closed")
	eq(o.giftTo, nil, "no GIFT TO while closed")
	local poor = MoonRules.opened(shopItem({ buy = false, gift = false }), true, {}, W)
	eq(poor.lines[1].action.look, LOOK.Unavailable, "BUY unavailable")
	eq(poor.lines[2].action.look, LOOK.Unavailable, "GIFT unavailable")
	eq(poor.giftTo, nil, "no GIFT TO when it can't be given")
	local owned = MoonRules.opened(shopItem({ owned = true, buy = false }), false, {}, W)
	eq(owned.price.look, LOOK.Status, "OWNED as status in the price's place")
	eq(owned.price.text, "OWNED", "OWNED")
	eq(owned.lines[1].action.look, LOOK.Status, "OWNED as status beside FOR YOU")
	eq(owned.lines[1].action.act, ACT.None, "OWNED does nothing")
end)

test("opened: GIFT lit with GIFT TO, each player with SEND to its id, NO ONE ELSE HERE alone; STAFF's EQUIP", function()
	local o = MoonRules.opened(shopItem({}), true, { { id = 7, name = "Minji" }, { id = 9, name = "Haru" } }, W)
	eq(o.lines[2].action.look, LOOK.Lit, "GIFT lit while open")
	local to = assert(o.giftTo, "GIFT TO")
	eq(to.heading, "TO", "its heading")
	eq(to.empty, nil, "players to pick")
	eq(#to.lines, 2, "a line each")
	eq(to.lines[1].label, "Minji", "the name as typed")
	eq(to.lines[1].typed, true, "a typed name")
	eq(to.lines[1].action.act, ACT.Send, "SEND")
	eq(to.lines[1].action.text, "S", "SEND's word")
	eq(to.lines[1].action.target, 7, "to that player")
	local alone = assert(MoonRules.opened(shopItem({}), true, {}, W).giftTo)
	eq(#alone.lines, 0, "nobody to pick")
	eq(alone.empty, "NONE", "NO ONE ELSE HERE")
	local staff = MoonRules.opened(shopItem({ equip = true }), false, {}, W)
	eq(#staff.lines, 3, "STAFF's row")
	eq(staff.lines[3].label, "FT", "FOR STAFF")
	eq(staff.lines[3].action.text, "E", "EQUIP")
	eq(staff.lines[3].action.look, LOOK.Rest, "EQUIP at rest")
	local worn = MoonRules.opened(shopItem({ equip = true, worn = true }), false, {}, W)
	eq(worn.lines[3].action.text, "W", "WORN")
	eq(worn.lines[3].action.look, LOOK.Lit, "WORN lit")
end)

test("opened: MOON BUY and SEND are MOON spends; a premium item's are Robux spends, its price on them", function()
	local moon = MoonRules.opened(shopItem({}), true, { { id = 7, name = "Minji" } }, W)
	eq(moon.lines[1].action.robux, nil, "MOON BUY")
	eq(moon.lines[1].action.text, "B", "MOON BUY's word alone")
	eq(assert(moon.giftTo).lines[1].action.robux, nil, "MOON SEND")
	local premium = shopItem({ robux = true, price = 49, priceText = "R49", chip = "R49" })
	local o = MoonRules.opened(premium, true, { { id = 7, name = "Minji" } }, W)
	eq(o.lines[1].action.robux, true, "Robux BUY")
	eq(o.lines[1].action.text, string.format(W.RobuxActionFormat, "B", "R49"), "BUY with its R$ price")
	eq(o.lines[1].action.act, ACT.Buy, "still a BUY")
	local send = assert(o.giftTo).lines[1].action
	eq(send.robux, true, "Robux SEND")
	eq(send.text, string.format(W.RobuxActionFormat, "S", "R49"), "SEND with its R$ price")
	eq(send.target, 7, "to that player")
end)

test("ownedAction: WORN lit on what's worn, EQUIP otherwise, none in a played slot", function()
	local base = { item = "cup_a", name = "CUP A", slot = "CUP", worn = false, equip = true, from = nil }
	local equip = assert(MoonRules.ownedAction(base, W))
	eq(equip.text, "E", "EQUIP")
	eq(equip.look, LOOK.Rest, "at rest")
	eq(equip.act, ACT.Equip, "a tap equips")
	base.worn = true
	local worn = assert(MoonRules.ownedAction(base, W))
	eq(worn.text, "W", "WORN")
	eq(worn.look, LOOK.Lit, "lit")
	base.equip = false
	eq(MoonRules.ownedAction(base, W), nil, "none in a played slot")
end)

test("disc: lit while open; still with reduce motion or open; pulse while something is new; else breathe", function()
	local M = MoonRules.Motion
	local lit, motion = MoonRules.disc(false, false, false, false)
	eq(lit, false, "closed: not lit")
	eq(motion, M.Breathe, "at rest: breathe")
	lit, motion = MoonRules.disc(true, true, true, false)
	eq(lit, true, "open: lit")
	eq(motion, M.Still, "open: still")
	_, motion = MoonRules.disc(false, true, false, false)
	eq(motion, M.Pulse, "an event on: pulse")
	_, motion = MoonRules.disc(false, false, true, false)
	eq(motion, M.Pulse, "the welcome: pulse")
	_, motion = MoonRules.disc(false, true, true, true)
	eq(motion, M.Still, "reduce motion: still")
end)

-- ---------------------------------------------------------------- Kit.MoonPanel
-- ---------------------------------------------------------------- names
-- a names table: frozen, every name its own key
local function names(t, what: string)
	truthy(table.isfrozen(t), what .. " frozen")
	local n = 0
	for k, v in t do
		eq(v, k, what .. "." .. k)
		n += 1
	end
	truthy(n > 0, what .. " not empty")
end

test("names: MoonNames' tables, MoonRules' name tables and Kit.Profile.Actions frozen, each name its key", function()
	truthy(table.isfrozen(MoonNames), "MoonNames frozen")
	names(MoonNames.Config, "Config")
	names(MoonNames.Roblox, "Roblox")
	names(MoonNames.Gui, "Gui")
	names(MoonNames.Tab, "Tab")
	names(MoonNames.Module, "Module")
	names(MoonNames.Action, "Action")
	names(MoonRules.Motion, "Motion")
	names(MoonRules.Act, "Act")
	names(MoonRules.Look, "Look")
	names(Kit.Profile.Actions, "Profile.Actions")
	for _, open in { false, true } do
		for _, live in { false, true } do
			for _, welcome in { false, true } do
				for _, still in { false, true } do
					local _, motion = MoonRules.disc(open, live, welcome, still)
					eq(MoonRules.Motion[motion], motion, "disc motion " .. motion)
				end
			end
		end
	end
end)

test("Kit: every entry publishes as an attribute, the spacing system is Kit.Display's, the contract Kit.Profile's", function()
	for name, value in M do
		local t = type(value)
		truthy(t == "string" or t == "number" or t == "boolean", "Kit.MoonPanel." .. name .. " is a " .. t)
	end
	for _, name in Kit.DisplaySpacing do
		eq(M[name], Kit.Display[name], "Kit.MoonPanel." .. name)
	end
	eq(M.PanelWidth % Kit.Display.Unit, 0, "PanelWidth on the grid")
	local P = Kit.Profile.Client
	for _, name in { "Folder", "Config", "Request", "State", "Toast", "RequestGap", "ToastSeconds", "PulseBreaths",
		"CatalogueAttribute", "StarsAttribute" } do
		eq(M[name], P[name], "Kit.MoonPanel." .. name)
	end
	eq(M.EdgeSelf, P.EdgeName, "the disc")
	eq(M.Tabs, table.concat(P.Tabs, ","), "the tabs")
	for _, tab in P.Tabs do
		eq(MoonNames.Tab[tab], tab, "MoonNames.Tab." .. tab)
	end
	local tabNames = 0
	for _ in MoonNames.Tab do
		tabNames += 1
	end
	eq(tabNames, #P.Tabs, "MoonNames.Tab is Kit's tabs")
	eq(MoonNames.Tab[M.ShopTab], M.ShopTab, "SHOP among MoonNames.Tab")
	eq(MoonNames.Tab[M.EventsTab], M.EventsTab, "EVENTS among MoonNames.Tab")
	eq(M.PulsePeriod, Kit.Events.PulsePeriod, "the event's breath")
	local edge = string.split(Kit.Display.EdgeButtons, ",")
	local at = table.find(edge, M.EdgeSelf)
	truthy(at, "MOON in EdgeButtons")
	eq(edge[at - 1], Kit.Emotes.EdgeSelf, "MOON over EMOTE")
	eq(edge[at + 1], Kit.PhotoMode.EdgeSelf, "MOON under PHOTO")
end)

test("Kit: the words are upper-case English, no middle dot, every tab and stat has its words", function()
	for name, value in M do
		-- a name ending Key is an Enum.KeyCode name (the gamepad's keys), not words
		if type(value) == "string" and not string.match(name, "Attribute$") and not string.match(name, "Key$")
			and name ~= "Tabs" and name ~= "EdgeSelf"
			and name ~= "EventsTab" and name ~= "ShopTab" and name ~= "EmotePage"
			and name ~= "YesNoStats" and name ~= "DateFormat" and name ~= "HeldCard"
			and name ~= "ShopPromptTag"
			and not table.find({ "Folder", "Config", "Request", "State", "Toast" }, name) then
			local words = string.gsub(value, "%%[%d%.]*[dsf]", "") -- a format's slots (%d, %s, %.1f) stay lower case
			eq(string.upper(words), words, "Kit.MoonPanel." .. name .. " in capitals")
		end
		if type(value) == "string" then
			for _, c in utf8.codes(value) do
				truthy(c < 128, "Kit.MoonPanel." .. name .. " has a non-ASCII character")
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
	eq(MoonRules.header(assert(MoonRules.state({ balance = 1240 })), M).label, M.ButtonText, "Kit's header label")
	local o = MoonRules.opened(shopItem({ equip = true }), true, {}, M)
	for _, l in o.lines do
		truthy(type(l.label) == "string" and type(l.action.text) == "string", "Kit's words for an opened line")
	end
	truthy(type(assert(o.giftTo).empty) == "string", "Kit's NO ONE ELSE HERE")
	eq(MoonRules.price(300, M), "MOON 300", "Kit's price chip")
	eq(MoonRules.welcomeUntil(0, M), Kit.Profile.Client.PulseBreaths * Kit.Events.PulsePeriod, "Kit's welcome")
	eq(MoonRules.bannerUntil(0, M), Kit.Atmosphere.Banner.Hold + Kit.Atmosphere.Banner.Fade, "Kit's banner")
end)

test("Kit: the STORE tab and SHOP's premium rows on Kit.Store as it stands (a product with no id is dimmed, never an error)", function()
	local MoonStoreRules = require("../client/MoonStoreRules")
	local order = MoonStoreRules.orderOf(Kit.Store)
	local v = assert(MoonRules.state({ canGift = true, moments = { freeConfetti = true, now = Kit.Store.MomentOrder[1] } }))
	local s = MoonStoreRules.sections(v, Kit.Store, M, order, true)
	eq(#s.passes, #Kit.Store.PassOrder, "every pass listed")
	eq(#s.packs, #Kit.Store.PackOrder, "every pack listed")
	eq(#s.moments, #Kit.Store.MomentOrder, "every moment listed")
	for _, pair in { { s.passes, Kit.Store.Passes }, { s.packs, Kit.Store.Packs }, { s.moments, Kit.Store.Moments } } do
		for _, r in pair[1] do
			truthy(type(r.chip) == "string" and type(r.name) == "string", r.key .. " has its words")
			eq(r.dim, pair[2][r.key].Id == nil, r.key .. " is dimmed exactly while it has no id")
		end
	end
	local store = MoonStoreRules.shopStore(Kit.Store, Catalogue.Sale)
	local cat = assert(MoonRules.catalogue(houseJson()))
	local premium = 0
	for _, r in MoonRules.shop(cat, v, M, store) do
		if r.robux == true then
			premium += 1
			eq(r.priceText, MoonRules.robux(r.price, M), "a premium item's chip")
		end
	end
	local want = 0
	for _ in Kit.Store.Items do
		want += 1
	end
	eq(premium, want, "every Kit.Store item is a premium row in SHOP")
end)

-- docs/ops/ui-loop.md's worst case: no real string is cut short. STORE's row actions' column (MoonRules.spendWidth at
-- RobuxWidestPrice, the rule's 5-digit price) fits BUY and SEND at every Kit.Store price; a SHOP premium item's own
-- fitted button (spendWidth at its price) fits its BUY and SEND; every other row action keeps RowActionWidth. By
-- HudText's offline width bound (HudLayout.estimateWidth at Kit.Display.TextAdvanceEstimate) at the button's text size
local WORST_DIGITS = 5
local function fits(price: number, w: number, what: string)
	local D = Kit.Display
	for _, word in { M.Buy, M.Send } do
		local text = string.format(M.RobuxActionFormat, word, MoonRules.robux(price, M))
		local need = HudLayout.estimateWidth(text, M.ChipTextSize, D.TextAdvanceEstimate) + 2 * M.ChipPaddingX
		truthy(need <= w, text .. " fits " .. what)
	end
end
local function spendW(price: number): number
	return MoonRules.spendWidth(price, M, Kit.Display.RowActionWidth, Kit.Display.TextAdvanceEstimate)
end

test("Kit: STORE's column fits every Store price and the 5-digit case; a SHOP item's button its own", function()
	local D = Kit.Display
	truthy(#tostring(M.RobuxWidestPrice) >= WORST_DIGITS, "RobuxWidestPrice is the 5-digit worst case")
	local column = spendW(M.RobuxWidestPrice)
	eq(column % D.Unit, 0, "STORE's column on the grid")
	fits(M.RobuxWidestPrice, column, "STORE's column")
	for _, group in { Kit.Store.Passes, Kit.Store.Packs, Kit.Store.Moments } do
		for _, entry in group do
			fits(entry.Robux, column, "STORE's column")
		end
	end
	for _, entry in Kit.Store.Items do
		local w = spendW(entry.Robux)
		eq(w % D.Unit, 0, "a SHOP button on the grid")
		truthy(w >= D.RowActionWidth, "a SHOP button never under RowActionWidth")
		fits(entry.Robux, w, "its SHOP button")
	end
	-- a one-digit price's label fits RowActionWidth, so its button keeps it: the rule only widens what needs it
	eq(spendW(1), D.RowActionWidth, "a short label keeps RowActionWidth")
end)

-- the user's look round (brief 36, 07): MOON and the 56 px figure on one baseline. Both are bottom-aligned in the
-- TitleTextSize row, so each baseline stands its size's descent over the row's foot; the label is lifted by the
-- difference (Kit.Display.HudFontDescent, the HUD face's)
test("the header: MOON lifted onto the figure's baseline", function()
	local D = Kit.Display
	truthy(type(D.HudFontDescent) == "number" and D.HudFontDescent > 0 and D.HudFontDescent < 1,
		"Kit.Display.HudFontDescent: a share of the TextSize")
	local lift = MoonRules.baselineLift(D.HudFontDescent, D.TitleTextSize, D.LabelTextSize)
	eq(lift, D.HudFontDescent * (D.TitleTextSize - D.LabelTextSize), "the descent of the figure less the label's")
	-- the label's baseline over the row's foot: its lift and its own descent; the figure's: its descent
	eq(lift + D.HudFontDescent * D.LabelTextSize, D.HudFontDescent * D.TitleTextSize, "one baseline")
	eq(MoonRules.baselineLift(D.HudFontDescent, D.LabelTextSize, D.LabelTextSize), 0, "one size: no lift")
	eq(M.TitleTextSize, D.TitleTextSize, "the header row's size is Kit.Display's")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
