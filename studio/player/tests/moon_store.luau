--!strict
-- Offline tests for the MOON panel's STORE tab (brief 61 items 15, 26, 27, 29, 30, 126 and S5): the pure modules
-- studio/player/client/MoonStoreRules.luau and the Robux parts of studio/player/client/MoonRules.luau (State's passes,
-- canGift and moments; SHOP's premium cards and OWNED's VIP set are studio/player/tests/moon_shop.luau's). The
-- rules run on their own words and a fake store (the shape of Kit.Store), so the expectations don't move when Kit's are
-- tuned; the worst-case widths and a pack's gift through the pane run on Kit's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_store.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local AmountRules = require("../client/AmountRules")
local HudLayout = require("../client/HudLayout")
local HudNames = require("../client/HudNames")
local KitArg = require("./kit_arg")
local MoonLayout = require("../client/MoonLayout")
local MoonPaneRules = require("../client/MoonPaneRules")
local MoonPaneView = require("../client/MoonPaneView")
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
	StoreNow = "NOW",
	NotOnSale = "SOON",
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
local H: MoonStoreRules.Heights = { line = 16, tile = 64 }

-- the pane's names (MoonPane's) for a machine on Kit's words
local NAMES: MoonPaneRules.Names = {
	actions = Kit.Profile.Actions,
	giftTargets = ProfileResult.Names.GiftTargets,
	kinds = Kit.Store.Kinds,
	status = ProfileResult.Status,
	reason = ProfileResult.Reason,
}

-- the extras' context: the VIP set's pieces, the passes with tracks, PHOTO EXTRAS' filters in order
local EXTRAS: MoonStoreRules.ExtrasContext = {
	set = { { slot = "NECK", key = "pin" } },
	vipPass = "Gold",
	photoPass = "Photo",
	filters = { { id = "Film", word = "FILM" }, { id = "Noir", word = "NOIR" } },
}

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
	eq(AmountRules.plain((assert(off.packs[2].mark, "a bonus mark"))), "+1,250", "the bonus with its thousands")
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
	eq(#none.queue, 0, "nothing waiting")
	local s = sections({
		moments = { now = "Burst", next = { { kind = "Show", name = "MINJI" }, { kind = "Gone", name = "HARU" } } },
	})
	eq(s.now, "BURST", "now by the moment's name")
	eq(sections({ moments = { now = "Gone" } }).now, "Gone", "an unknown kind by its key")
	local first, second = s.queue[1], s.queue[2]
	eq(first.name .. "/" .. first.buyer, "SHOW/MINJI", "next by the moment's name, its buyer apart")
	eq(second.name .. "/" .. second.buyer, "Gone/HARU", "an unknown kind by its key")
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

test("lane: each group's heading then its tiles `columns` across; the free row and the queue are the pane's", function()
	local s = sections({ moments = { freeConfetti = true, next = { { kind = "Show", name = "A" } } } })
	local rows = MoonStoreRules.lane(s, MoonStoreRules.groups(s, T), 1, H)
	local RK = MoonStoreRules.RowKind
	local kinds = {}
	for _, r in rows do
		table.insert(kinds, r.kind)
	end
	eq(table.concat(kinds, ","), "Heading,Tiles,Tiles,Heading,Tiles,Tiles,Heading,Tiles,Tiles", "one across")
	local three = MoonStoreRules.lane(s, MoonStoreRules.groups(s, T), 3, H)
	eq(three[2].kind, RK.Tiles, "tiles under the heading")
	eq(#three[2].tiles, 2, "both passes on one row")
	eq(three[2].height, H.tile, "a tile's height")
	eq(MoonStoreRules.tileRow(three, "P2"), 4, "the second pack's row")
	eq(MoonStoreRules.tileRow(three, "nope"), nil, "no such tile")
end)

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
	local set = MoonStoreRules.extras(s.passes[1], s, EXTRAS, T)
	eq(assert(set.set)[1].slot, "NECK", "the VIP set on the VIP pass")
	eq(assert(set.set)[1].key, "pin", "its item")
	local m = MoonStoreRules.extras(s.moments[1], s, EXTRAS, T)
	eq(m.now, "SHOW", "the queue on a moment")
	eq(MoonStoreRules.extras(s.packs[1], s, EXTRAS, T).set, nil, "nothing on a pack")
end)

-- BC-MOON-1 (States L and M, Store): the STORE extras the pane draws
test("extras: a moment's pane lists every moment, the free row and the queue; the passes' tracks", function()
	local s = sections({
		moments = { full = true, freeConfetti = true, now = "Show", next = { { kind = "Burst", name = "HARU" } } },
	}, false)
	local e = MoonStoreRules.extras(s.moments[2], s, EXTRAS, T)
	local rows = assert(e.moments, "the moments' rows")
	eq(#rows, 2, "one row a moment")
	eq(rows[1].name .. " " .. rows[1].price, "SHOW R 99", "the name over its price")
	eq(rows[1].status, "FULL", "FULL at the right edge")
	eq(rows[2].key, "Burst", "in MomentOrder")
	eq(assert(e.free).ready, false, "the free row")
	eq(assert(e.queue)[1].buyer, "HARU", "the queue")
	local open = sections({}, true)
	local onSale = assert(MoonStoreRules.extras(open.moments[1], open, EXTRAS, T).moments, "the rows")
	eq(onSale[1].status, nil, "on sale: BUY at the right edge")
	eq(onSale[1].sale, true, "BUY")
	local away = sections({}, false)
	local outside = assert(MoonStoreRules.extras(away.moments[2], away, EXTRAS, T).moments, "the rows")
	eq(outside[2].status, "ECL", "ECLIPSE ONLY outside ECLIPSE")
	local photoPass = table.clone(s.passes[2])
	photoPass.key = EXTRAS.photoPass
	local photo = MoonStoreRules.extras(photoPass, s, EXTRAS, T)
	eq(assert(photo.filters)[2].word, "NOIR", "the filters in their order")
	eq(photo.set, nil, "no VIP set on PHOTO EXTRAS")
	eq(MoonStoreRules.extras(s.packs[1], s, EXTRAS, T).moments, nil, "no moments on a pack")
end)

test("a moment in the pane: no price row and no FOR YOU row of its own (its row in the list carries both)", function()
	local s = sections({}, true)
	local item = MoonStoreRules.paneItem(s.moments[1], T, nil, MoonStoreRules.extras(s.moments[1], s, EXTRAS, T))
	local m = MoonPaneRules.new(NAMES, Kit.MoonPanel)
	local ctx: MoonPaneRules.Ctx = { now = 0, balance = 0, staff = false, others = {} }
	local v = MoonPaneView.view(m, item, ctx, Kit.MoonPanel, false)
	eq(v.price, nil, "no price row")
	eq(#v.rows, 0, "no rows")
end)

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
	local v = MoonPaneView.view(m, item, ctx, M, false)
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

-- BC-MOON-10 (States M, Store, StoreToday): a pass's price and BUY R$ n share one row with no FOR YOU; off sale the
-- price dims with NOT ON SALE YET at the right; the VIP pass lists its perks under YOURS FOR GOOD; STORE's preview 220
local BOARD_STORE_PREVIEW = 220
test("a pass in the pane: the price row carries BUY R$ n; off sale NOT ON SALE YET; the VIP's perks", function()
	local s = MoonStoreRules.sections(view({}), Kit.Store, M, MoonStoreRules.orderOf(Kit.Store), false)
	local vipTile = assert(MoonStoreRules.find(s, Kit.Store.VipPass), "the VIP pass")
	vipTile.sale = true -- as with its product id
	local vip = MoonStoreRules.paneItem(vipTile, M, nil, nil)
	local ctx: MoonPaneRules.Ctx = { now = 0, balance = 0, staff = false, others = {} }
	for _, compact in { false, true } do
		local v = MoonPaneView.view(MoonPaneRules.new(NAMES, M), vip, ctx, M, compact)
		local price = assert(v.price, "a price row")
		local buy = assert(price.button, "BUY on the price row")
		eq(buy.words, string.format(M.RobuxActionFormat, M.Buy, MoonRules.robux(499, M)), "BUY R$ 499")
		eq(buy.role, HudNames.ButtonRole.RobuxMain, "the ROBUX main role")
		eq(#v.rows, 0, "no FOR YOU row")
		eq(assert(v.focus).act, MoonPaneRules.Act.Buy, "focus on BUY")
	end
	eq(vip.line, M.StoreTagPasses, "YOURS FOR GOOD")
	local perks = assert(vip.perks, "the perks")
	eq(#perks, #Kit.Store.Passes.Vip.Perks, "every perk")
	eq(perks[3], "1.5X MOON FROM PLAY", "the multiplier from Kit.Store.Multiplier")
	vipTile.sale, vipTile.dim = false, true
	local off =
		MoonPaneView.view(MoonPaneRules.new(NAMES, M), MoonStoreRules.paneItem(vipTile, M, nil, nil), ctx, M, false)
	local price = assert(off.price, "a price row")
	eq(price.dim, true, "dimmed")
	eq(price.right, M.NotOnSale, "NOT ON SALE YET at the right")
	eq(price.button, nil, "no BUY")
	eq(#off.rows, 0, "no FOR YOU row")
	eq(MoonPaneView.previewHeight(vip, M), BOARD_STORE_PREVIEW, "STORE's preview")
	eq(MoonPaneView.previewHeight(kitPack(false), M), BOARD_STORE_PREVIEW, "a pack's too")
end)

-- BC-MOON-13 (States O): a pack's price row reads what the balance becomes at its right
test("a pack in the pane: the price row's right reads 1,240 BECOMES 2,890", function()
	local item = kitPack(false)
	local m = MoonPaneRules.new(NAMES, M)
	local ctx: MoonPaneRules.Ctx = { now = 0, balance = 1240, staff = false, others = {} }
	local adds = Kit.Store.Packs[Kit.Store.PackOrder[1]].Moon
	local want = string.format(M.BecomesFormat, "1,240", MoonRules.number(1240 + adds, M.Thousands))
	eq(
		AmountRules.plain((assert(assert(MoonPaneView.view(m, item, ctx, M, false).price).right, "a right"))),
		want,
		"BECOMES"
	)
	MoonPaneRules.press(m, MoonPaneRules.Act.Buy, item, ctx)
	eq(assert(MoonPaneView.view(m, item, ctx, M, false).price).right, M.RobloxConfirms, "Roblox's prompt open")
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
	local v = MoonPaneView.view(m, item, ctx(2), M, false)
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
			"StoreFiltersNote",
		}
	do
		eq(type(M[key]), "string", key)
	end
	local s = MoonStoreRules.sections(view({}), Kit.Store, M, MoonStoreRules.orderOf(Kit.Store), false)
	eq(
		AmountRules.plain((assert(s.packs[2].mark, "a bonus mark"))),
		"+150",
		"the second pack's bonus (the Store board)"
	)
	-- a pack's line is MOON amounts (its base, then its bonus) that read as Kit.Store's Line without the coin
	for i, key in Kit.Store.PackOrder do
		local line = assert(s.packs[i].line, key .. ": a line")
		eq(AmountRules.has(line), true, key .. ": its line holds MOON amounts")
		eq(AmountRules.plain(line), Kit.Store.Packs[key].Line, key .. ": its line's words")
	end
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

test("the VIP set's pieces in the catalogue's slot order", function()
	local pieces = MoonStoreRules.vipItems(cat, SALE.Vip)
	eq(#pieces, 1, "one piece")
	eq(pieces[1].slot .. " " .. pieces[1].key, "NECK pin", "its slot and its item")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
