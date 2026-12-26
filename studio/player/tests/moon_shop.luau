--!strict
-- Offline tests for SHOP's and OWNED's rows (brief 61 S4): studio/player/client/MoonShopRules on Kit's words and a
-- small catalogue written here, so every expectation is worked by hand: the sections by slot with their counts and NEW
-- flags, the slot index, the slot the tab opens on (metric 12: remembered between opens), the grid lane's rows, OWNED's
-- lists (owned, the VIP set, STAFF), an item as the pane shows it, and the worst-case strings fitting their room by
-- HudLayout.estimateWidth (note n1 "Worst case": 9,999,999, CELADON MAKGEOLLI BOWL, MOON 12,500, a 20-letter name).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_shop.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local AmountRules = require("../client/AmountRules")
local Catalogue = require("../../build/Catalogue")
local HudFontMetrics = require("../client/HudFontMetrics")
local HudLayout = require("../client/HudLayout")
local KitArg = require("./kit_arg")
local MoonLayout = require("../client/MoonLayout")
local MoonPaneRules = require("../client/MoonPaneRules")
local MoonPreviewRules = require("../client/MoonPreviewRules")
local MoonRules = require("../client/MoonRules")
local MoonScrollRules = require("../client/MoonScrollRules")
local MoonShopRules = require("../client/MoonShopRules")

local Kit = KitArg.load(...)
local D, T = Kit.Display, Kit.MoonPanel
local SALE = Catalogue.Sale

-- the catalogue: CHOPSTICKS (a MOON pair new this month, a premium pair with no product yet, a VIP pair), CUP (a MOON
-- cup and a premium cup on sale), MOVE (a played dance), TONGS (only a VIP pair)
type RawItem = { id: string, name: string, slot: string, price: number?, sale: string? }
type OwnedEntry = { id: string, from: string? }
local ITEMS: { RawItem } = {
	{ id = "chop_a", name = "BLACK LACQUER", slot = "CHOPSTICKS", price = 300 },
	{ id = "chop_r", name = "JADE PAIR", slot = "CHOPSTICKS", sale = SALE.Robux },
	{ id = "chop_v", name = "GOLD PAIR", slot = "CHOPSTICKS", sale = SALE.Vip },
	{ id = "cup_a", name = "CELADON MAKGEOLLI BOWL", slot = "CUP", price = 12500 },
	{ id = "cup_r", name = "MOON CUP", slot = "CUP", sale = SALE.Robux },
	{ id = "tongs_v", name = "VIP TONGS", slot = "TONGS", sale = SALE.Vip },
	{ id = "move_a", name = "SHUFFLE KICK", slot = "MOVE", price = 300 },
}
local RAW = { slots = { "CHOPSTICKS", "CUP", "TONGS", "MOVE" }, played = { "MOVE" }, items = ITEMS }
local CAT = assert(MoonRules.catalogue(RAW), "the catalogue decodes")
local STORE: MoonRules.Store = {
	sale = SALE,
	items = { chop_r = { Robux = 49 }, cup_r = { Robux = 99, Id = 1 } },
	vipPass = Kit.Store.VipPass,
	giftPass = Kit.Store.GiftPass,
}
local function isNew(id: string): boolean
	return id == "chop_a"
end

local function viewOf(fields: { [string]: any }): MoonRules.View
	return assert(MoonRules.state(fields), "the view decodes")
end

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

local function width(text: string, px: number): number
	return HudLayout.estimateWidth(text, px, D.TextAdvanceEstimate)
end

test("SHOP: sections in slot order with counts, NEW, premium prices; the VIP set left out", function()
	local view = viewOf({ balance = 1240, owned = { { id = "cup_a" } }, equipped = { { slot = "CUP", id = "cup_a" } } })
	local list = MoonShopRules.shop(CAT, view, T, STORE, isNew)
	eq(#list, 3, "CHOPSTICKS, CUP, MOVE (TONGS holds only a VIP item)")
	eq(list[1].slot, "CHOPSTICKS", "first slot")
	eq(list[1].count, "2 ITEMS", "two sold chopsticks")
	eq(list[1].isNew, true, "a new pair")
	eq(list[2].isNew, false, "no new cup")
	eq(list[3].count, "1 ITEM", "one move")
	local lacquer, jade = list[1].cards[1], list[1].cards[2]
	eq(AmountRules.plain((assert(lacquer.priceText, "a price"))), "MOON 300", "a MOON price")
	eq(lacquer.robux, false, "MOON")
	eq(jade.priceText, "R$ 49", "a Robux price")
	eq(jade.sale, false, "no product yet")
	eq(jade.dim, true, "dimmed")
	local bowl = list[2].cards[1]
	eq(bowl.mark, "WORN", "WORN on the worn cup")
	eq(bowl.owned, true, "owned")
	eq(list[2].cards[2].sale, true, "a premium cup on sale")
	eq(list[3].cards[1].equip, false, "a played move is never equipped")
end)

test("priced MOON cards need explicit gift availability, independently of self buys and Robux", function()
	local function card(enabled: boolean?, saving: boolean)
		local v =
			viewOf({ balance = ITEMS[1].price, saving = saving, staff = true, canGift = true, canGiftMoon = enabled })
		local row = MoonShopRules.shop(CAT, v, T, STORE, isNew)[1].cards[1]
		return MoonShopRules.paneItem(row, nil, nil, T, MoonShopRules.Place.Shop)
	end
	eq(card(nil, true).giftable, false, "absent capability")
	eq(card(false, true).giftable, false, "backed")
	eq(card(false, false).giftable, false, "failed read")
	eq(card(false, true).saleable, true, "self buy remains")
	eq(card(true, false).giftable, true, "session only")
end)

test("SHOP: a premium gift needs the GIFT PASS (or STAFF) and the player's gifting policy", function()
	local cup = function(fields: { [string]: any }): MoonShopRules.Card
		return MoonShopRules.shop(CAT, viewOf(fields), T, STORE, isNew)[2].cards[2]
	end
	local noPass = cup({ canGift = true })
	eq(noPass.gift, false, "no GIFT without the pass")
	eq(noPass.needsPass, true, "VIEW PASS instead (H1)")
	eq(cup({ canGift = true, passes = { Kit.Store.GiftPass } }).gift, true, "the pass held")
	eq(cup({ canGift = true, staff = true }).gift, true, "STAFF")
	local off = cup({ canGift = false, passes = { Kit.Store.GiftPass } })
	eq(off.gift, false, "policy off: no GIFT")
	eq(off.needsPass, false, "and no VIEW PASS")
end)

test("the slot index: the slots' words in order, NEW on a slot with a new item", function()
	local labels, pills = MoonShopRules.index(MoonShopRules.shop(CAT, viewOf({}), T, STORE, isNew))
	eq(table.concat(labels, ","), "CHOPSTICKS,CUP,MOVE", "labels")
	eq(pills.CHOPSTICKS, true, "NEW on CHOPSTICKS")
	eq(pills.CUP, nil, "no NEW on CUP")
end)

test("the slot the tab opens on: the picked item's, else the remembered one, else the first (metric 12)", function()
	local list = MoonShopRules.shop(CAT, viewOf({}), T, STORE, isNew)
	eq(MoonShopRules.slotFor(list, "cup_r", "MOVE"), 2, "the picked item's slot")
	eq(MoonShopRules.slotFor(list, nil, "MOVE"), 3, "the remembered slot")
	eq(MoonShopRules.slotFor(list, nil, "GONE"), 1, "the first")
	eq(MoonShopRules.slotFor({}, nil, nil), nil, "no sections")
end)

-- a phone's slot track (PhoneShop: the grid holds the chosen slot alone): with an item picked (a shop request, a pick
-- made wide), a slot chosen on the track must open, not the picked item's slot again
test("a phone's slot track: the chosen slot opens though an item in another slot is picked", function()
	local list = MoonShopRules.shop(CAT, viewOf({}), T, STORE, isNew)
	local kept = MoonShopRules.keepPick(list, 3, "cup_r")
	eq(kept, nil, "the pick in CUP drops when MOVE is chosen")
	eq(MoonShopRules.slotFor(list, kept, list[3].slot), 3, "MOVE opens")
	eq(MoonShopRules.keepPick(list, 2, "cup_r"), "cup_r", "the pick stays in its own slot")
	eq(MoonShopRules.keepPick(list, 9, "cup_r"), nil, "no such slot")
end)

test("the grid lane: a heading row then the cards two across; the index's jumps and a request's row", function()
	local list = MoonShopRules.shop(CAT, viewOf({}), T, STORE, isNew)
	local rows = MoonShopRules.lane(list, T.CardColumns, T.CardHeight, D.ListLineHeight, T.CardGap)
	-- CHOPSTICKS: heading, 1 row of 2; a spacer; CUP: heading, 1 row of 2; a spacer; MOVE: heading, 1 row of 1
	eq(#rows, 8, "rows")
	eq(rows[1].heading, true, "a heading first")
	eq(rows[1].height, D.ListLineHeight, "its height: a section title's row")
	eq(#rows[2].cards, 2, "two across")
	eq(rows[2].height, T.CardHeight, "a card row's height")
	-- BC-MOON-21 (Shop, Owned): 24 px from a section's last cards to the next heading: gap 8, an 8 spacer, gap 8
	eq(rows[3].heading or #rows[3].cards > 0, false, "a spacer before the next heading")
	eq(rows[3].height + 2 * T.CardGap, 24, "the board's 24 px")
	eq(MoonShopRules.headingRow(rows, 3), 7, "MOVE's heading")
	eq(MoonShopRules.cardRow(rows, "cup_r"), 5, "the CUP's row")
	eq(MoonShopRules.cardRow(rows, "nothing"), nil, "no such item")
end)

test("OWNED: owned, the VIP set with the pass, every sold item for STAFF; PLAYED, NOT WORN; GIFT FROM", function()
	local entries: { OwnedEntry } = { { id = "cup_a", from = "MINJI" }, { id = "move_a" } }
	local mine = viewOf({ owned = entries })
	local list = MoonShopRules.owned(CAT, mine, T, STORE)
	eq(#list, 2, "CUP and MOVE")
	eq(list[1].cards[1].from, "GIFT FROM MINJI", "the gift's tag")
	eq(list[1].cards[1].equip, true, "a cup is equipped")
	eq(list[2].count, "PLAYED, NOT WORN", "a played slot's tag")
	eq(list[2].cards[1].equip, false, "a move has no EQUIP")
	local vip = MoonShopRules.owned(CAT, viewOf({ passes = { Kit.Store.VipPass } }), T, STORE)
	eq(#vip, 2, "the VIP set: CHOPSTICKS and TONGS")
	eq(vip[2].cards[1].key, "tongs_v", "VIP TONGS")
	local staff = MoonShopRules.owned(CAT, viewOf({ staff = true }), T, STORE)
	eq(#staff[1].cards, 3, "STAFF: every chopstick with a sale (ProfileRules.usable)")
	eq(#MoonShopRules.owned(CAT, viewOf({}), T, STORE), 0, "nothing yet (States N)")
end)

test("an item as the pane shows it: its line, EQUIP's label, OWNED's without price or gift", function()
	local view = viewOf({ balance = 1240, canGift = true, passes = { Kit.Store.GiftPass } })
	local cupR = MoonShopRules.shop(CAT, view, T, STORE, isNew)[2].cards[2]
	local spec: MoonPreviewRules.Spec = {
		key = "cup_r",
		source = MoonPreviewRules.Source.Item,
		kind = MoonPreviewRules.Kind.TableItem,
		views = {},
		glow = false,
	}
	local item = MoonShopRules.paneItem(cupR, "a lit moon cup", spec, T, MoonShopRules.Place.Shop)
	eq(item.line, "A LIT MOON CUP", "the catalogue's look in capitals")
	eq(item.currency, MoonPaneRules.Currency.Robux, "Robux")
	eq(item.price, 99, "its price")
	eq(item.giftable, true, "giftable")
	eq(item.equipWord, "AT YOUR TABLE", "a table item")
	eq(item.slotWord, "CUP", "the slot's word")
	local owned = MoonShopRules.paneItem(cupR, nil, spec, T, MoonShopRules.Place.Owned)
	eq(owned.price, nil, "OWNED: no price row")
	eq(owned.giftable, false, "OWNED: no gift row")
	local dance = table.clone(spec)
	dance.kind = MoonPreviewRules.Kind.Dance
	eq(MoonPaneRules.line("shuffle kick", dance.kind, T), "PLAYED FROM THE DANCE PANEL", "a dance's line")
	eq(MoonPaneRules.line(nil, MoonPreviewRules.Kind.Title, T), "SHOWN UNDER YOUR NAME TO EVERYONE", "a title's")
	eq(MoonShopRules.paneItem(cupR, nil, nil, T, MoonShopRules.Place.Shop).equipWord, "ON ME", "ON ME without a spec")
end)

test("the preview's kinds from Kit: the lit finishes by the caller's test", function()
	local chosen: string? = nil
	for name in Kit.Profile.Finish do
		chosen = name
		break
	end
	local K = MoonShopRules.kinds(Kit, function(finish: any): boolean
		return finish == Kit.Profile.Finish[chosen]
	end)
	eq(K.dances, Kit.ClubLife.Anim, "dances")
	eq(K.emotes, Kit.Profile.Emotes, "emotes")
	eq(K.photoPass, Kit.PhotoMode.PassKey, "PHOTO EXTRAS")
	eq(K.glowFinishes[chosen :: string], true, "the finish the test calls lit")
end)

-- the pane's lane less nothing: its rows run its whole width (PaneWidth); a button's words ChipPaddingX in from its ends
local PANE = T.PaneWidth
-- the Kit.MoonPanel keys of the failure reasons' lines
local REASON_PREFIX = "Reason_"
local function buttonFits(words: string, w: number): boolean
	return width(words, D.ChipTextSize) + 2 * D.ChipPaddingX <= w
end

test(
	"worst case: CONFIRM MOON 12,500 fits ConfirmWidth; the short words fit MainButtonWidth (MoonPane fits the rest)",
	function()
		truthy(buttonFits(string.format(T.SpendActionFormat, T.Confirm, "MOON 12,500"), T.ConfirmWidth), "CONFIRM")
		truthy(T.MainButtonWidth + D.RowGap + T.ConfirmWidth <= PANE, "CANCEL and CONFIRM share a row")
		for _, w in { T.Buy, T.Gift, T.Equip, T.Worn, T.Send, T.Cancel } do
			truthy(buttonFits(w, T.MainButtonWidth), w .. " fits its button")
		end
	end
)

test("worst case: the longest name with its slot, the price row at 9,999,999, a 20-letter name with SEND", function()
	local gap = D.RowGap
	local name = width("CELADON MAKGEOLLI BOWL", D.ChipTextSize) + gap + width("CUP", D.LabelTextSize)
	truthy(name <= PANE, "the pane's title row")
	local price = width("MOON 12,500", D.MessageTextSize)
		+ gap
		+ width(string.format(T.YouHaveFormat, "9,999,999"), D.LabelTextSize)
	truthy(price <= PANE, "the price row")
	local who = width("Kimchi_Fried_Rice_20", D.ChipTextSize) + gap + T.MainButtonWidth
	truthy(who <= PANE, "GIFT TO's row")
	local question = width(string.format(T.QuestionBuyFormat, "CELADON MAKGEOLLI BOWL"), D.ChipTextSize)
	truthy(question <= PANE, "the question on its own row")
	local leaves = width(string.format(T.LeavesFormat, "9,999,999", "9,987,499"), D.LabelTextSize)
	truthy(leaves <= PANE, "the LEAVES line on its own row")
end)

test("the pane's lines are no longer than the States board's longest, which it draws in the pane", function()
	-- the States board's widest line under the pane: P's pending line, drawn in the 356 px pane at 12 px
	local longest = utf8.len(T.PendingLine) :: number
	for key, words in T do
		if type(key) == "string" and string.sub(key, 1, #REASON_PREFIX) == REASON_PREFIX then
			truthy((utf8.len(words) :: number) <= longest, key .. " is longer than the board's longest line")
		end
	end
end)

-- BC-MOON-8: the compact grid under the slot strip gives up the strip's height and RowGap, so its last row shows
test("compact: the slot strip's height, and the grid under it short by the strip and RowGap", function()
	local h, taken = MoonShopRules.strip(D)
	eq(h, D.TargetHeight + 2 * (D.TrackPadding + D.RingWidth), "a track's options in its padding and line")
	eq(taken, h + D.RowGap, "the grid's room less the strip and the gap")
end)

-- the g2 batch-E captures (PhoneShop at 844 x 390 and the 1115 x 658 compact SHOP): the slot words stood 35, 59, 43,
-- 47, 63, 51 and 35 px apart, short words padded out to a floor of their own. PhoneShop's Pill is its words and
-- ChipPaddingX each side, TrackPadding apart (the board's 12 and 4): neighbouring slot words stand 2 ChipPaddingX +
-- TrackPadding apart, more only by a Pill's TargetHeight floor where its words are that short
test("the slot strip's Pills: each its words and ChipPaddingX, TrackPadding apart (PhoneShop's 28)", function()
	local padX, gap = MoonShopRules.stripPills(D)
	eq(padX, D.ChipPaddingX, "the Pill's padding")
	eq(gap, D.TrackPadding, "the gap between Pills")
	eq(2 * padX + gap, 28, "PhoneShop's 12 + 4 + 12")
	local spacing: MoonLayout.TrackSpacing = { padding = D.TrackPadding, gap = gap, line = 0, padX = padX }
	local texts: { number } = {}
	for i, slot in Catalogue.Slots do
		texts[i] = HudFontMetrics.width(string.upper(slot), D.LabelTextSize)
	end
	local h = D.TargetHeight
	-- a Pill's room past its words on each side beyond padX: half its floor's extra (its words are centred)
	local function slack(i: number): number
		return math.max(0, h - texts[i] - 2 * padX) / 2
	end
	for i = 1, #texts - 1 do
		local left, right = MoonScrollRules.tabSpan(texts, h, spacing, padX, i)
		local nextLeft = MoonScrollRules.tabSpan(texts, h, spacing, padX, i + 1)
		local wordEnd = right - padX - slack(i)
		local nextStart = nextLeft + padX + slack(i + 1)
		local apart = nextStart - wordEnd
		truthy(
			math.abs((right - left) - math.max(h, texts[i] + 2 * padX)) < 1e-6,
			Catalogue.Slots[i] .. ": its words and padding"
		)
		truthy(
			math.abs(apart - (2 * padX + gap + slack(i) + slack(i + 1))) < 1e-6 and apart < 2 * padX + gap + 2,
			string.format("%s to %s: %.1f px apart", Catalogue.Slots[i], Catalogue.Slots[i + 1], apart)
		)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_shop: " .. table.concat(failed, "; "))
end
