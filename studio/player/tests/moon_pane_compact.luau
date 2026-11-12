--!strict
-- Offline tests for the MOON panel's compact item view (BC-MOON-4 and 5): the pure module
-- studio/player/client/MoonPaneCompact.luau (the room, the preview's height, the equal cells) and MoonPaneView's compact
-- rows (the shared row's cells, GIFT TO's mini item row) on Kit's values. The expected px are written by hand from the
-- boards (docs/detail-notes/61/moon-ui: PhoneItem, PhoneEquip, PhoneViewPass, PhoneConfirm, PhoneGift,
-- PhoneGiftConfirm and Tablet), not computed through the module. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_pane_compact.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test (and the phone fit's table) and ends with the totals; it exits with an error when a test fails.
local HudNames = require("../client/HudNames")
local KitArg = require("./kit_arg")
local MoonLayout = require("../client/MoonLayout")
local MoonPaneCompact = require("../client/MoonPaneCompact")
local MoonPaneRules = require("../client/MoonPaneRules")
local MoonPaneView = require("../client/MoonPaneView")
local ProfileResult = require("../../services/ReplicatedStorage/DalbitProfile/ProfileResult")

local Kit = KitArg.load(...)
local D, T = Kit.Display, Kit.MoonPanel
local ACT, PHASE, KIND, ROOM = MoonPaneRules.Act, MoonPaneRules.Phase, MoonPaneRules.Kind, MoonPaneCompact.Room
local ROLE = HudNames.ButtonRole

local NAMES: MoonPaneRules.Names = {
	actions = Kit.Profile.Actions,
	giftTargets = ProfileResult.Names.GiftTargets,
	kinds = Kit.Store.Kinds,
	status = ProfileResult.Status,
	reason = ProfileResult.Reason,
}

-- the boards' px: the phone's preview (PhoneItem, PhoneConfirm, PhoneGiftConfirm), the Tablet's, a STORE tile's (the
-- Store board), the item's row, a main button, the cells' gap and GIFT TO's thumb and columns (PhoneGift)
local BOARD = {
	phone = 124,
	confirm = 116,
	giftConfirm = 108,
	tablet = 300,
	store = 220,
	itemRow = 24,
	main = 52,
	gap = 8,
	thumb = 44,
	columns = 2,
	columnGap = 24,
}
-- the panels' safe insets: the phone boards' (844 x 390), moon_layout's 667 x 375 (the topbar's 44 and no other inset)
-- and a desktop's under the Tablet board's 58 topbar
local PHONE: MoonLayout.Insets = { top = 44, left = 47, right = 47, bottom = 21 }
local SMALL: MoonLayout.Insets = { top = 44, left = 0, right = 0, bottom = 0 }
local TABLET: MoonLayout.Insets = { top = T.TopbarReference, left = 0, right = 0, bottom = 0 }
local NO_DISCS: MoonLayout.DiscColumn = { left = 0, gap = 0 }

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

-- the compact panel's body room on a screen h tall with these insets (MoonPanel.layout's: the rect less its chrome)
local function bodyOf(h: number, insets: MoonLayout.Insets): number
	return MoonLayout.compact(h, insets, NO_DISCS, D).height - T.CompactChrome
end

local function gat(): MoonPaneRules.PaneItem
	return {
		key = "head_gat_2100",
		kind = KIND.Item,
		name = "GAT 2100",
		slot = "HEAD",
		slotWord = "HEAD",
		line = "BLACK BRIMMED HAT, BRASS BAND",
		price = 450,
		currency = MoonPaneRules.Currency.Moon,
		owned = false,
		worn = false,
		saleable = true,
		giftable = true,
		equippable = false,
		equipWord = T.OnMe,
	}
end

local function ctx(): MoonPaneRules.Ctx
	return {
		now = 0,
		balance = 1240,
		staff = false,
		others = { { id = 2, name = "MINJI", user = "minji_k" }, { id = 3, name = "Minji", user = "minjiseoul" } },
	}
end

local function compactView(item: MoonPaneRules.PaneItem, phase: MoonPaneRules.Phase?): MoonPaneRules.View
	local m = MoonPaneRules.new(NAMES, T)
	MoonPaneRules.reset(m, item.key)
	if phase ~= nil then
		MoonPaneRules.force(m, phase, ctx(), ctx().others[1])
	end
	return MoonPaneView.view(m, item, ctx(), T, true)
end

test("Kit: the boards' compact px", function()
	eq(T.PhonePreviewHeight, BOARD.phone, "PhonePreviewHeight")
	eq(T.PhoneConfirmPreviewHeight, BOARD.confirm, "PhoneConfirmPreviewHeight")
	eq(T.PhoneGiftConfirmPreviewHeight, BOARD.giftConfirm, "PhoneGiftConfirmPreviewHeight")
	eq(T.TabletPreviewHeight, BOARD.tablet, "TabletPreviewHeight")
	eq(T.StorePreviewHeight, BOARD.store, "StorePreviewHeight")
	eq(T.CompactItemRowHeight, BOARD.itemRow, "CompactItemRowHeight")
	eq(T.GiftThumb, BOARD.thumb, "GiftThumb")
	eq(T.GiftColumns, BOARD.columns, "GiftColumns")
	eq(T.GiftColumnGap, BOARD.columnGap, "GiftColumnGap")
	eq(D.RowGap, BOARD.gap, "RowGap")
	eq(D.MainButtonHeight, BOARD.main, "MainButtonHeight")
end)

test("the room: the phones are Phone, the Tablet board (912 x 694) and 1280 x 600 by their bodies", function()
	eq(MoonPaneCompact.room(bodyOf(390, PHONE), T, D), ROOM.Phone, "844 x 390")
	eq(MoonPaneCompact.room(bodyOf(375, SMALL), T, D), ROOM.Phone, "667 x 375")
	eq(MoonPaneCompact.room(bodyOf(768, TABLET), T, D), ROOM.Tablet, "1024 x 768")
	-- 1280 x 600's body (526 less the chrome) holds the 300 preview but not the slot's tiles under it
	eq(MoonPaneCompact.room(bodyOf(600, TABLET), T, D), ROOM.Phone, "1280 x 600")
	-- the Tablet board's stack: preview, the item's row, a main button, the slot's heading, a row of tiles
	eq(MoonPaneCompact.tallFrom(T, D), 300 + 24 + 52 + 16 + 84 + 4 * BOARD.gap, "tallFrom")
end)

test("the preview by room (PhoneItem 124, PhoneConfirm 116, PhoneGiftConfirm 108, Tablet 300, STORE 220)", function()
	local h = MoonPaneCompact.previewHeight
	eq(h(KIND.Item, PHASE.Browse, ROOM.Phone, T), BOARD.phone, "phone browse")
	eq(h(KIND.Item, PHASE.Bought, ROOM.Phone, T), BOARD.phone, "phone EQUIP after a buy")
	eq(h(KIND.Item, PHASE.Confirm, ROOM.Phone, T), BOARD.confirm, "phone confirm")
	eq(h(KIND.Item, PHASE.GiftConfirm, ROOM.Phone, T), BOARD.giftConfirm, "phone gift confirm")
	eq(h(KIND.Item, PHASE.GiftList, ROOM.Phone, T), 0, "GIFT TO: the mini item row instead")
	eq(h(KIND.Item, PHASE.Browse, ROOM.Tablet, T), BOARD.tablet, "tablet")
	eq(h(KIND.Item, PHASE.Confirm, ROOM.Tablet, T), BOARD.tablet, "tablet confirm")
	eq(h(KIND.Pass, PHASE.Browse, ROOM.Tablet, T), BOARD.store, "tablet STORE tile")
	eq(h(KIND.Item, PHASE.GiftList, ROOM.Tablet, T), 0, "tablet GIFT TO")
end)

test("equal cells: two buttons half the row less half the gap; a lone one the row", function()
	local s2, o2 = MoonPaneCompact.cell(2, BOARD.gap)
	eq(s2, 0.5, "two: scale")
	eq(o2, -BOARD.gap / 2, "two: offset")
	local s1, o1 = MoonPaneCompact.cell(1, BOARD.gap)
	eq(s1, 1, "one: scale")
	eq(o1, 0, "one: offset")
end)

test("the shared button row is split into cells (PhoneItem BUY GIFT, PhoneEquip, PhoneViewPass)", function()
	local v = compactView(gat())
	eq(#v.rows, 1, "PhoneItem: one row")
	eq(v.rows[1].cells, true, "PhoneItem: BUY and GIFT in cells")
	local owned = gat()
	owned.owned, owned.equippable, owned.giftable = true, true, false
	local lone = compactView(owned)
	eq(#lone.rows[1].buttons, 1, "a lone EQUIP")
	eq(lone.rows[1].cells, true, "a lone EQUIP fills the row")
	local halo = gat()
	halo.key, halo.price, halo.currency = "aurora_scarf", 99, MoonPaneRules.Currency.Robux
	halo.giftable, halo.needsPass = false, true
	local pass = compactView(halo)
	eq(pass.rows[1].cells, true, "PhoneViewPass: BUY R$ 99 fills its row")
	eq(pass.rows[1].buttons[1].role, ROLE.RobuxMain, "BUY R$ 99 is the main Robux spend")
	eq(pass.rows[2].buttons[1].act, ACT.ViewPass, "VIEW PASS on its own row")
	eq(pass.rows[2].cells, nil, "VIEW PASS keeps its label")
	local confirm = compactView(gat(), PHASE.Confirm)
	eq(confirm.rows[#confirm.rows].cells, nil, "CANCEL and CONFIRM keep their widths (PhoneConfirm)")
end)

test("compact GIFT TO (PhoneGift): the mini item row, the recipients only", function()
	local v = compactView(gat(), PHASE.GiftList)
	eq(v.mini, true, "the mini item row")
	eq(#v.rows, 0, "no FOR YOU or GIFT rows")
	eq(v.list ~= nil, true, "the recipients")
	local m = MoonPaneRules.new(NAMES, T)
	MoonPaneRules.reset(m, gat().key)
	MoonPaneRules.force(m, PHASE.GiftList, ctx(), nil)
	eq(MoonPaneView.view(m, gat(), ctx(), T, false).mini, false, "wide keeps its preview")
	eq(compactView(gat()).mini, false, "browse keeps its preview")
end)

-- the phone's body room against the view's stack (the preview, the item's row, the rows), RowGap apart; the confirm
-- stands in the highlight box (RowGap inside its top and bottom). Browse fits the phone boards' screen; the rest is
-- printed for the builder (the pane scrolls past its lane, R2-1)
test("the phone fit: browse fits 844 x 390", function()
	local gap = D.RowGap
	local box = function(rows: { number }): number
		return MoonPaneCompact.stack(rows, gap) + 2 * gap
	end
	local question, user = D.LabelHeight, D.ChipTextSize + D.LabelHeight
	local stacks: { { name: string, preview: number, rows: { number } } } = {
		{ name = "browse", preview = T.PhonePreviewHeight, rows = { D.MainButtonHeight } },
		{
			name = "confirm",
			preview = T.PhoneConfirmPreviewHeight,
			rows = { box({ question, D.LabelHeight, D.MainButtonHeight }) },
		},
		{
			name = "gift confirm",
			preview = T.PhoneGiftConfirmPreviewHeight,
			rows = { box({ user, D.LabelHeight, D.MainButtonHeight }) },
		},
	}
	local screens = { { name = "844x390", room = bodyOf(390, PHONE) }, { name = "667x375", room = bodyOf(375, SMALL) } }
	for _, s in stacks do
		local heights = { s.preview, T.CompactItemRowHeight }
		for _, r in s.rows do
			table.insert(heights, r)
		end
		local need = MoonPaneCompact.stack(heights, gap)
		for _, screen in screens do
			print(
				string.format(
					"  FIT %-12s %s: needs %d of %d (%+d)",
					s.name,
					screen.name,
					need,
					screen.room,
					screen.room - need
				)
			)
		end
		if s.name == "browse" then
			eq(need <= screens[1].room, true, "browse fits 844 x 390")
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_pane_compact: " .. table.concat(failed, "; "))
end
