--!strict
-- Offline tests for the MOON panel's STORE tab and the Robux items in SHOP and OWNED (brief 61 items 15, 26, 27, 29, 30,
-- 126 and S5): the pure modules studio/player/client/MoonStoreRules.luau and the Robux parts of
-- studio/player/client/MoonRules.luau (State's passes, canGift and moments; SHOP's premium rows; OWNED's VIP set). The
-- rules run on their own words and a fake store (the shape of Kit.Store), so the expectations don't move when Kit's are
-- tuned; the worst-case widths and a pack's gift through the pane run on Kit's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_store.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local HudLayout = require("../client/HudLayout")
local HudNames = require("../client/HudNames")
local KitArg = require("./kit_arg")
local MoonLayout = require("../client/MoonLayout")
local MoonPaneRules = require("../client/MoonPaneRules")
local MoonParts = require("../client/MoonParts")
local MoonRules = require("../client/MoonRules")
local MoonStoreRules = require("../client/MoonStoreRules")
local ProfileResult = require("../../services/ReplicatedStorage/DalbitProfile/ProfileResult")

local Kit = KitArg.load(...)

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function truthy(value: any, what: string)
	if not value then
		error(what, 2)
	end
end

local T = {
	PriceFormat = "M %s",
	RobuxFormat = "R %s",
	RobuxActionFormat = "%s+%s",
	Thousands = ",",
	Owned = "OWNED",
	Buy = "BUY",
	Gift = "GIFT",
	StoreFull = "FULL",
	StoreFree = "FREE",
	StoreNone = "NONE",
	StoreNow = "NOW",
	StoreMomentFormat = "%s / %s",
	StoreEclipseOnly = "ECL",
	StoreBonusFormat = "+%s",
	StoreBonus_P2 = 1250,
	StoreHeadingPasses = "PASSES",
	StoreHeadingPacks = "PACKS",
	StoreHeadingMoments = "MOMENTS",
	StoreTagPasses = "KEEP",
	StoreTagPacks = "SHARE",
	StorePass = "PASS",
	StorePack = "PACK",
	StoreMoment = "MOMENT",
}
local S: MoonStoreRules.Config = {
	Kinds = { Pass = "Pass", Pack = "Pack", Moment = "Moment", Item = "Item" },
	PassOrder = { "Gold", "Gift" },
	VipPass = "Gold",
	GiftPass = "Gift",
	Passes = {
		Gold = { Name = "GOLD", Robux = 499, Line = "L", Id = 11 },
		Gift = { Name = "GIFT PASS", Robux = 99, Line = "L" },
	},
	Packs = {
		P1 = { Name = "ONE", Robux = 99, Line = "L", Id = 21 },
		P2 = { Name = "TWO", Robux = 6250, Line = "L" },
	},
	Moments = {
		Show = { Name = "SHOW", Robux = 99, Line = "L", Id = 31 },
		Burst = { Name = "BURST", Robux = 25, Line = "L", Id = 32 },
	},
	PackOrder = { "P1", "P2" },
	MomentOrder = { "Show", "Burst" },
	EclipseMoments = { "Burst" },
	Items = { jade = { Robux = 49, Id = 41 }, halo = { Robux = 199 } },
}
local SALE = { Robux = "Robux", Vip = "Vip" }
local order = MoonStoreRules.orderOf(S)
local H: MoonStoreRules.Heights = { line = 16, tile = 64, free = 44 }

local function view(raw: any): MoonRules.View
	return assert(MoonRules.state(raw))
end

local function sections(raw: any, inEclipse: boolean?): MoonStoreRules.Sections
	return MoonStoreRules.sections(view(raw), S, T, order, inEclipse == true)
end

test("State decodes passes as a list or a table, canGift, multiplier and moments", function()
	local v = view({
		passes = { "Gold" },
		canGift = true,
		multiplier = 2,
		moments = {
			now = "A",
			next = { { kind = "Show", name = "B" } :: { [string]: any }, { kind = 1 } },
			full = true,
			freeConfetti = true,
		},
	})
	eq(v.passes.Gold, true, "list")
	eq(view({ passes = { Gift = true, Other = false } }).passes.Gift, true, "table")
	eq(view({ passes = { Other = false } }).passes.Other, nil, "false is not held")
	eq(v.canGift, true, "canGift")
	eq(v.multiplier, 2, "multiplier")
	eq(v.moments.now, "A", "now")
	eq(#v.moments.next, 1, "a next without a name is dropped")
	eq(v.moments.full and v.moments.freeConfetti, true, "full and free")
	local d = view({})
	eq(d.canGift, false, "default canGift")
	eq(d.multiplier, 1, "default multiplier")
	eq(d.moments.now, nil, "default now")
	eq(#d.moments.next, 0, "default next")
end)

test(
	"PASSES: a tile per pass in order; OWNED marks a held one, which can't be bought; no id: dim, not on sale",
	function()
		local held = sections({ passes = { "Gold" } })
		eq(#held.passes, 2, "every pass")
		eq(held.passes[1].key, "Gold", "order")
		eq(held.passes[1].kind, MoonPaneRules.Kind.Pass, "kind")
		eq(held.passes[1].mark, "OWNED", "held")
		eq(held.passes[1].sale, false, "held: no BUY")
		eq(held.passes[1].chip, "R 499", "the R$ chip")
		eq(held.passes[1].price, "R 499", "the price shows once, on the tile")
		eq(held.passes[2].dim, true, "no id: dim")
		eq(held.passes[2].sale, false, "no id: not on sale")
		local free = sections({})
		eq(free.passes[1].sale, true, "not held, with an id: on sale")
		eq(free.passes[1].mark, nil, "no mark")
		eq(free.passes[1].gift, false, "a pass is never gifted")
	end
)

test("MOON PACKS: the bonus mark, GIFT only with an id and canGift", function()
	local off = sections({})
	eq(off.packs[1].key, "P1", "order")
	eq(off.packs[1].sale, true, "on sale")
	eq(off.packs[1].mark, nil, "no bonus")
	eq(off.packs[2].mark, "+1,250", "the bonus with its thousands")
	eq(off.packs[1].gift, false, "no gift without canGift")
	local on = sections({ canGift = true })
	eq(on.packs[1].gift, true, "GIFT")
	eq(on.packs[2].gift, false, "no id: no gift")
end)

test(
	"MOMENTS: FULL and ECLIPSE ONLY stand in for the price and stop the sale; ECLIPSE's moment on sale inside",
	function()
		local out = sections({})
		eq(out.moments[1].sale, true, "the show anywhere")
		eq(out.moments[2].mark, "ECL", "the burst outside ECLIPSE")
		eq(out.moments[2].price, nil, "the status in the price's place")
		eq(out.moments[2].sale, false, "not from outside")
		local inside = sections({}, true)
		eq(inside.moments[2].sale, true, "the burst in ECLIPSE")
		eq(inside.moments[2].price, "R 25", "its price")
		local full = sections({ moments = { full = true } }, true)
		eq(full.moments[1].mark, "FULL", "FULL")
		eq(full.moments[1].sale, false, "FULL: no BUY")
		eq(full.moments[2].mark, "FULL", "FULL before ECLIPSE ONLY")
	end
)

test("FREE: the VIP's daily confetti while unused, ready in ECLIPSE with room, else its status", function()
	eq(sections({}, true).free, nil, "used")
	local ready = assert(sections({ moments = { freeConfetti = true } }, true).free, "a free row")
	eq(ready.ready, true, "in ECLIPSE")
	local outside = assert(sections({ moments = { freeConfetti = true } }, false).free, "a free row")
	eq(outside.ready, false, "outside")
	eq(outside.status, "ECL", "ECLIPSE ONLY")
	local full = assert(sections({ moments = { freeConfetti = true, full = true } }, true).free, "a free row")
	eq(full.status, "FULL", "FULL")
end)

test("NOW and NEXT", function()
	local none = sections({})
	eq(none.now, nil, "nothing on show")
	eq(#none.next, 0, "nothing waiting")
	local s = sections({
		moments = { now = "Burst", next = { { kind = "Show", name = "MINJI" }, { kind = "Gone", name = "HARU" } } },
	})
	eq(s.now, "BURST", "now by the moment's name")
	eq(sections({ moments = { now = "Gone" } }).now, "Gone", "an unknown kind by its key")
	eq(s.next[1], "SHOW / MINJI", "next by the moment's name")
	eq(s.next[2], "Gone / HARU", "an unknown kind by its key")
end)

test("StoreToday: the off-sale line only while no product has an id", function()
	eq(sections({}).offSale, false, "some ids")
	local bare = table.clone(S)
	local function strip(group: { [string]: MoonStoreRules.Entry }): { [string]: MoonStoreRules.Entry }
		local out = {}
		for k, e in group do
			out[k] = { Name = e.Name, Robux = e.Robux, Line = e.Line }
		end
		return out
	end
	bare.Passes, bare.Packs, bare.Moments = strip(S.Passes), strip(S.Packs), strip(S.Moments)
	local s = MoonStoreRules.sections(view({}), bare, T, order, false)
	eq(s.offSale, true, "no ids")
	for _, list in { s.passes, s.packs, s.moments } do
		for _, t in list do
			eq(t.dim and not t.sale, true, t.key .. " dimmed and not on sale")
		end
	end
	eq(s.moments[2].mark, nil, "a moment without an id shows no status")
	eq(
		MoonStoreRules.lane(s, MoonStoreRules.groups(s, T), 3, H)[1].kind,
		MoonStoreRules.RowKind.Notice,
		"the line first"
	)
end)

test("groups: the headings and tags; MOMENTS reads NOW and the moment only while one is on show", function()
	local g = MoonStoreRules.groups(sections({}), T)
	eq(#g, 3, "three groups")
	eq(g[1].heading, "PASSES", "PASSES")
	eq(g[1].tag, "KEEP", "its tag")
	eq(g[2].heading, "PACKS", "MOON PACKS")
	eq(g[2].tag, "SHARE", "its tag")
	eq(g[3].tag, nil, "nothing on show")
	local on = MoonStoreRules.groups(sections({ moments = { now = "Show" } }), T)
	eq(on[3].tag, "NOW", "NOW")
	eq(on[3].now, "SHOW", "the moment")
end)

test(
	"lane: heading then tiles `columns` across, the free row and the queue after MOMENTS; no NEXT with none waiting",
	function()
		local s = sections({ moments = { freeConfetti = true, next = { { kind = "Show", name = "A" } } } })
		local rows = MoonStoreRules.lane(s, MoonStoreRules.groups(s, T), 1, H)
		local RK = MoonStoreRules.RowKind
		local kinds = {}
		for _, r in rows do
			table.insert(kinds, r.kind)
		end
		eq(
			table.concat(kinds, ","),
			"Heading,Tiles,Tiles,Heading,Tiles,Tiles,Heading,Tiles,Tiles,Free,Next,Queued",
			"one across"
		)
		eq(rows[10].height, H.free, "the free row is a button's height")
		eq(rows[12].words, "SHOW / A", "the queued line")
		local idle = sections({})
		local last = MoonStoreRules.lane(idle, MoonStoreRules.groups(idle, T), 1, H)
		eq(last[#last].kind, RK.Tiles, "nothing waiting: no NEXT")
		local three = MoonStoreRules.lane(s, MoonStoreRules.groups(s, T), 3, H)
		eq(three[2].kind, RK.Tiles, "tiles under the heading")
		eq(#three[2].tiles, 2, "both passes on one row")
		eq(three[2].height, H.tile, "a tile's height")
		eq(MoonStoreRules.tileRow(three, "P2"), 4, "the second pack's row")
		eq(MoonStoreRules.tileRow(three, "nope"), nil, "no such tile")
	end
)

test("the hand-offs: GET MOON on the first pack, VIEW PASS on the GIFT PASS", function()
	eq(MoonStoreRules.targetKey(MoonPaneRules.Store.Packs, S), "P1", "GET MOON")
	eq(MoonStoreRules.targetKey(MoonPaneRules.Store.GiftPass, S), "Gift", "VIEW PASS")
	eq(assert(MoonStoreRules.find(sections({}), "Gift")).kind, MoonPaneRules.Kind.Pass, "found")
	eq(MoonStoreRules.find(sections({}), nil), nil, "nothing picked")
end)

test("paneItem: a Robux spend with its kind's tag; a held pass shows no price; the extras", function()
	local s = sections({ canGift = true, passes = { "Gold" }, moments = { now = "Show" } })
	local pack = MoonStoreRules.paneItem(s.packs[1], T, nil, nil)
	eq(pack.kind, MoonPaneRules.Kind.Pack, "kind")
	eq(pack.currency, MoonPaneRules.Currency.Robux, "Robux")
	eq(pack.price, 99, "R$ price")
	eq(pack.priceText, "R 99", "price words")
	eq(pack.slotWord, "PACK", "tag")
	eq(pack.saleable and pack.giftable, true, "BUY and GIFT")
	local gold = MoonStoreRules.paneItem(s.passes[1], T, nil, nil)
	eq(gold.owned, true, "held")
	eq(gold.price, nil, "no price row once held")
	eq(MoonStoreRules.source(MoonPaneRules.Kind.Moment), "Moment", "a moment's preview source")
	local set = MoonStoreRules.extras(s.passes[1], s, { "NECK" }, S.VipPass)
	eq(assert(set.set)[1], "NECK", "the VIP set on the VIP pass")
	local m = MoonStoreRules.extras(s.moments[1], s, {}, S.VipPass)
	eq(m.now, "SHOW", "the queue on a moment")
	eq(MoonStoreRules.extras(s.packs[1], s, {}, S.VipPass).set, nil, "nothing on a pack")
end)

-- the pane's names (MoonPane's) for a machine on Kit's words
local NAMES: MoonPaneRules.Names = {
	actions = Kit.Profile.Actions,
	giftTargets = ProfileResult.Names.GiftTargets,
	kinds = Kit.Store.Kinds,
	status = ProfileResult.Status,
	reason = ProfileResult.Reason,
}
local M = Kit.MoonPanel

local function kitPack(canGift: boolean): MoonPaneRules.PaneItem
	local v = view({ canGift = canGift })
	local s = MoonStoreRules.sections(v, Kit.Store, M, MoonStoreRules.orderOf(Kit.Store), false)
	local t = s.packs[1]
	t.sale, t.gift = true, canGift -- as with its product id
	return MoonStoreRules.paneItem(t, M, nil, nil)
end

test("a pack in the pane: BUY R$ n on the ROBUX main role, opening Roblox's prompt", function()
	local item = kitPack(false)
	local m = MoonPaneRules.new(NAMES, M)
	local ctx: MoonPaneRules.Ctx = { now = 0, balance = 0, staff = false, others = {} }
	local v = MoonPaneRules.view(m, item, ctx, M, false)
	local buy = v.rows[1].buttons[1]
	eq(buy.words, string.format(M.RobuxActionFormat, M.Buy, MoonRules.robux(item.price :: number, M)), "BUY R$ n")
	eq(buy.role, HudNames.ButtonRole.RobuxMain, "the ROBUX main role")
	eq(#v.rows, 1, "no GIFT row without canGift")
	local e = assert(MoonPaneRules.press(m, MoonPaneRules.Act.Buy, item, ctx), "BUY asks")
	eq(e.action, Kit.Profile.Actions.BuyRobux, "BuyRobux")
	eq(e.a, Kit.Store.Kinds.Pack, "kind Pack")
	eq(e.b, item.key, "the pack's key")
	eq(m.phase, MoonPaneRules.Phase.Waiting, "Roblox's prompt is the confirm")
end)

test("a pack's gift: GIFT TO, SEND, then CONFIRM R$ n, then Roblox's prompt for the recipient", function()
	local item = kitPack(true)
	local m = MoonPaneRules.new(NAMES, M)
	local who: MoonPaneRules.Recipient = { id = 7, name = "MINJI", user = "minji_k" }
	local function ctx(now: number): MoonPaneRules.Ctx
		return { now = now, balance = 0, staff = false, others = { who } }
	end
	local asked = assert(MoonPaneRules.press(m, MoonPaneRules.Act.Gift, item, ctx(0)), "GIFT asks for the list")
	eq(asked.action, ProfileResult.Names.GiftTargets, "GiftTargets")
	eq(asked.b, Kit.Store.Kinds.Pack, "for a pack")
	MoonPaneRules.answer(
		m,
		{ action = ProfileResult.Names.GiftTargets, status = ProfileResult.Status.Ok, item = item.key, targets = { 7 } },
		item,
		ctx(1)
	)
	MoonPaneRules.press(m, MoonPaneRules.Act.Send, item, ctx(2), 7)
	eq(m.phase, MoonPaneRules.Phase.GiftConfirm, "CONFIRM first")
	local v = MoonPaneRules.view(m, item, ctx(2), M, false)
	local yes = v.rows[#v.rows].buttons[2]
	eq(
		yes.words,
		string.format(M.SpendActionFormat, M.Confirm, MoonRules.robux(item.price :: number, M)),
		"CONFIRM R$ n"
	)
	eq(yes.role, HudNames.ButtonRole.RobuxMain, "a Robux spend")
	local e = assert(MoonPaneRules.press(m, MoonPaneRules.Act.Confirm, item, ctx(2 + M.ConfirmGuardSeconds)))
	eq(e.action, Kit.Profile.Actions.BuyRobux, "then Roblox's prompt")
	eq(e.c, 7, "for the recipient")
	eq(m.phase, MoonPaneRules.Phase.Waiting, "waiting on the prompt")
end)

-- the worst case (note n1; docs/ops/ui-loop.md): a 5-digit Robux price with the widest mark, and the longest name, in a
-- tile at the narrowest wide panel (the tile lane at GridMin, TileColumns across) and in the narrowest compact panel
-- (667 x 375, CardColumns across, UIScale 1)
local D = Kit.Display
local function width(text: string, px: number): number
	return HudLayout.estimateWidth(text, px, D.TextAdvanceEstimate)
end
local function tileFits(tileW: number, what: string)
	local room = MoonParts.tileTextRoom(tileW, D, M)
	local widest = MoonRules.robux(M.RobuxWidestPrice, M)
	-- a bonus mark as wide as the largest pack's whole MOON, wider than any bonus
	local marks =
		{ M.Owned, string.format(M.StoreBonusFormat, MoonRules.number(Kit.Store.Packs.Moon6250.Moon, M.Thousands)) }
	for _, mark in marks do
		truthy(width(widest, D.LabelTextSize) + D.RowGap + width(mark, D.LabelTextSize) <= room, what .. ": " .. mark)
	end
	for _, status in { M.StoreFull, M.StoreEclipseOnly } do
		truthy(width(status, D.LabelTextSize) <= room, what .. ": the status " .. status)
	end
	for _, group in { Kit.Store.Passes, Kit.Store.Packs, Kit.Store.Moments } do
		for _, e in group do
			truthy(width(e.Name, D.ChipTextSize) <= room, what .. ": the name " .. e.Name)
		end
	end
end

test("worst case: a tile's name, R$ 10,000 and its mark fit at GridMin three across", function()
	local laneW = M.IndexWidth + M.ColumnGap + M.GridMin
	tileFits(MoonParts.tileWidth(laneW, M), "wide")
end)

test("worst case: the same in the narrowest compact panel, two across", function()
	local insets: MoonLayout.Insets = { top = 0, left = 0, right = 0, bottom = 0 }
	local disc = { left = 667 - D.ScreenMargin - 44, gap = 8 } -- the phone boards' discs (moon_layout's 667 x 375 row)
	local rect = MoonLayout.compact(375, insets, disc, D)
	local inner = MoonParts.scrollInner(rect.width - 2 * D.PanelPadding, M)
	tileFits(MoonParts.cells(inner, M.CardColumns, M.CardGap), "compact")
end)

test("Kit: STORE's words are published, the bonus marks name real packs", function()
	for _, key in
		{
			"StoreTagPasses",
			"StoreTagPacks",
			"StoreOffSale",
			"StoreEclipseOnly",
			"StoreFreeOnce",
			"StorePass",
			"StorePack",
			"StoreMoment",
			"StoreBonusFormat",
		}
	do
		eq(type(M[key]), "string", key)
	end
	local s = MoonStoreRules.sections(view({}), Kit.Store, M, MoonStoreRules.orderOf(Kit.Store), false)
	eq(s.packs[2].mark, "+150", "the second pack's bonus (the Store board)")
end)

type RawItem = { id: string, name: string, slot: string, price: number?, sale: string? }
local ITEMS: { RawItem } = {
	{ id = "cup", name = "CUP", slot = "HAND", price = 100 },
	{ id = "jade", name = "JADE", slot = "HAND", sale = "Robux" },
	{ id = "halo", name = "HALO", slot = "HAND", sale = "Robux" },
	{ id = "pin", name = "PIN", slot = "NECK", sale = "Vip" },
	{ id = "tongs", name = "TONGS", slot = "HAND", sale = "Robux" },
}
local cat = assert(MoonRules.catalogue({ slots = { "HAND", "NECK" }, items = ITEMS }))
local STORE = MoonStoreRules.shopStore(S, SALE)

local function shopOf(raw: any, withStore: boolean?): { [string]: MoonRules.ShopItem }
	local out = {}
	for _, r in MoonRules.shop(cat, view(raw), T, if withStore == false then nil else STORE) do
		local item = (r :: MoonRules.ShopItem).item
		if item ~= nil then
			out[item] = r :: MoonRules.ShopItem
		end
	end
	return out
end

test("SHOP lists premium items by slot with a Robux chip; the VIP set and unknown sales stay out", function()
	local rows = shopOf({})
	eq(rows.jade.priceText, "R 49", "Robux chip")
	eq(rows.jade.robux, true, "robux")
	eq(rows.cup.priceText, "M 100", "MOON chip")
	eq(rows.cup.robux, false, "moon")
	eq(rows.pin, nil, "VIP set not in SHOP")
	eq(rows.tongs, nil, "a premium item the store doesn't list")
	eq(shopOf({}, false).jade, nil, "without a store, no premium items")
	eq(rows.jade.chip, "R 49", "chip")
	eq(shopOf({ owned = { { id = "jade" } } }).jade.chip, "OWNED", "owned chip")
end)

test("SHOP's premium BUY needs a product id and no copy; GIFT needs the pass, the policy and an id", function()
	local rows = shopOf({ balance = 0 })
	eq(rows.jade.buy, true, "buy with no MOON at all")
	eq(rows.halo.buy, false, "no product id: unavailable")
	eq(rows.jade.gift, false, "no pass, no policy")
	eq(shopOf({ canGift = true }).jade.gift, false, "policy without the pass")
	eq(shopOf({ passes = { "Gift" } }).jade.gift, false, "pass without the policy")
	eq(shopOf({ canGift = true, passes = { "Gift" } }).jade.gift, true, "both")
	eq(shopOf({ canGift = true, staff = true }).jade.gift, true, "STAFF need no pass")
	eq(shopOf({ canGift = true, staff = true }).halo.gift, false, "an unavailable item can't be gifted")
	eq(shopOf({ owned = { { id = "jade" } } }).jade.buy, false, "owned: no BUY")
	local o = MoonRules.opened(shopOf({}).jade, false, {}, T)
	eq(o.price.text, "R 49", "the opened row shows the Robux price")
end)

test("OWNED lists the VIP set for a VIP holder and STAFF, and premium items once owned", function()
	local function owned(raw: any): { [string]: boolean }
		local out = {}
		for _, r in MoonRules.owned(cat, view(raw), T, STORE) do
			local item = (r :: MoonRules.OwnedItem).item
			if item ~= nil then
				out[item] = true
			end
		end
		return out
	end
	eq(owned({}).pin, nil, "no pass")
	eq(owned({ passes = { "Gold" } }).pin, true, "VIP holder")
	eq(owned({ passes = { "Gift" } }).pin, nil, "another pass")
	eq(owned({ staff = true }).pin, true, "STAFF")
	eq(owned({ staff = true }).jade, true, "STAFF use a premium item")
	eq(owned({ owned = { { id = "jade" } } }).jade, true, "owned premium item")
	eq(owned({}).jade, nil, "unowned premium item")
end)

test("the VIP set's slots in the catalogue's order", function()
	local set = MoonStoreRules.vipSet(cat, SALE.Vip)
	eq(#set, 1, "one slot")
	eq(set[1], "NECK", "the pin's")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
