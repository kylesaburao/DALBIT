--!strict
-- Offline tests for the MOON panel's compact item view (BC-MOON-4 and 5): the pure module
-- studio/player/client/MoonPaneCompact.luau (the room, the preview's height, the equal cells) and MoonPaneView's compact
-- rows (the shared row's cells, GIFT TO's mini item row) on Kit's values. The expected px are written by hand from the
-- boards (docs/detail-notes/61/moon-ui: PhoneItem, PhoneEquip, PhoneViewPass, PhoneConfirm, PhoneGift,
-- PhoneGiftConfirm and Tablet), not computed through the module. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_pane_compact.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test (and the phone fit's table) and ends with the totals; it exits with an error when a test fails.
local EdgeSlot = require("../client/EdgeSlot")
local HudLayout = require("../client/HudLayout")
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
local PHONE: MoonLayout.Insets =
	{ top = D.TopbarPhone, left = D.NotchSide, right = D.NotchSide, bottom = D.NotchBottom }
local SMALL: MoonLayout.Insets = { top = D.TopbarPhone, left = 0, right = 0, bottom = 0 }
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
	eq(
		MoonPaneCompact.cellCount(1, T),
		BOARD.columns,
		"the action row: a lone action takes one of the board's two cells"
	)
	eq(MoonPaneCompact.cellCount(3, T), 3, "three parts, three cells")
end)

test("the action row is one row of parts in cells (PhoneItem BUY GIFT, PhoneEquip, PhoneViewPass)", function()
	local v = compactView(gat())
	eq(#v.rows, 1, "PhoneItem: one row")
	eq(v.rows[1].cells, true, "PhoneItem: BUY and GIFT in cells")
	eq(#(v.rows[1].parts :: { MoonPaneRules.Row }), 2, "PhoneItem: two parts")
	local owned = gat()
	owned.owned, owned.equippable, owned.giftable = true, true, false
	local lone = compactView(owned)
	local loneParts = lone.rows[1].parts :: { MoonPaneRules.Row }
	eq(#loneParts, 1, "a lone EQUIP")
	eq(loneParts[1].label, nil, "EQUIP without its label")
	local halo = gat()
	halo.key, halo.price, halo.currency = "aurora_scarf", 99, MoonPaneRules.Currency.Robux
	halo.giftable, halo.needsPass = false, true
	local pass = compactView(halo)
	local passParts = pass.rows[1].parts :: { MoonPaneRules.Row }
	eq(#pass.rows, 1, "PhoneViewPass: one row")
	eq(passParts[1].buttons[1].role, ROLE.RobuxMain, "BUY R$ 99 is the main Robux spend")
	eq(passParts[2].buttons[1].act, ACT.ViewPass, "VIEW PASS in the second cell")
	eq(passParts[2].label, T.GiftNeedsPass, "VIEW PASS keeps its label (GIFT NEEDS GIFT PASS)")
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

-- brief 61 item 168.1: the compact chrome is the board's 86 px (the 50 px header, one 8 px gap), so the phone bodies
-- are 239 (844 x 390) and 229 (667 x 375)
test("the compact chrome: 86 px, bodies 239 and 229", function()
	eq(T.CompactChrome, 86, "CompactChrome")
	eq(T.CompactHeaderHeight, 50, "CompactHeaderHeight: the compact tab track's")
	eq(bodyOf(390, PHONE), 239, "844 x 390")
	eq(bodyOf(375, SMALL), 229, "667 x 375")
end)

-- brief 61 item 168.2: a spend confirm never scrolls; where the three-row confirm doesn't fit the phone body it drops
-- the item preview, never a row. Browse keeps its 124 px preview and fits. The table is printed for the builder
test("the phone fit: browse fits with its preview; a confirm fits, its preview dropped where it must", function()
	local gat2 = gat()
	local screens = { { name = "844x390", room = bodyOf(390, PHONE) }, { name = "667x375", room = bodyOf(375, SMALL) } }
	local cases: { { name: string, phase: MoonPaneRules.Phase?, spend: boolean } } = {
		{ name = "browse", phase = nil, spend = false },
		{ name = "confirm", phase = PHASE.Confirm, spend = true },
		{ name = "gift confirm", phase = PHASE.GiftConfirm, spend = true },
	}
	for _, c in cases do
		local v = compactView(gat2, c.phase)
		local below = MoonPaneCompact.bodyHeight(v, T, D)
		for _, screen in screens do
			local want = MoonPaneCompact.previewHeight(KIND.Item, v.phase, ROOM.Phone, T)
			local h = MoonPaneCompact.fitPreview(want, below, screen.room, v.phase, D.RowGap)
			local need = below + (if h > 0 then h + D.RowGap else 0)
			print(
				string.format("  FIT %-12s %s: preview %d, needs %d of %d", c.name, screen.name, h, need, screen.room)
			)
			eq(need <= screen.room, true, c.name .. " fits " .. screen.name)
			if not c.spend then
				eq(h, BOARD.phone, c.name .. " keeps its preview at " .. screen.name)
			end
		end
	end
end)

-- board-check R3-3: on a phone the item view's actions share one row of at least CompactActionCells equal cells (the
-- Phone* boards' 1fr 1fr: PhoneItem BUY GIFT, PhoneShort GET MOON and GIFT NEEDS MOON, PhoneViewPass BUY R$ 99 and
-- VIEW PASS; a staff member short of MOON gets EQUIP, GET MOON and GIFT NEEDS MOON), and nothing of it sits below the
-- panel's bottom at 844 x 390 or 667 x 375 (under the phone's 44 px topbar or Studio's 58), every disc present. Each
-- cell's button keeps its words' room; a label beside a button takes what is left (truncated).
type PhoneScreen = { name: string, W: number, h: number, insets: MoonLayout.Insets }
local STUDIO: MoonLayout.Insets = { top = T.TopbarReference, left = 0, right = 0, bottom = 0 }
local PHONES: { PhoneScreen } = {
	{ name = "844x390", W = 844, h = 390, insets = PHONE },
	{ name = "667x375", W = 667, h = 375, insets = SMALL },
	{ name = "667x375 studio", W = 667, h = 375, insets = STUDIO },
}

-- the compact panel's rect beside every disc on touch (MoonPanel.layout's)
local function estimate(text: string, px: number): number
	return HudLayout.estimateWidth(text, px, D.TextAdvanceEstimate)
end

local function phoneRect(sc: PhoneScreen): MoonLayout.Rect
	local s = MoonLayout.hudScale(sc.h, D)
	local guiW, guiH = sc.W - sc.insets.left - sc.insets.right, sc.h - sc.insets.top - sc.insets.bottom
	local jumpTop = EdgeSlot.jumpRule(guiW, guiH, Kit.Player).y
	local n = #string.split(D.EdgeButtons, ",")
	local column = MoonLayout.discColumn(guiW, guiH, s, n, D, jumpTop)
	return MoonLayout.compact(sc.h, sc.insets, { left = column.left + sc.insets.left, gap = column.gap }, D)
end

test("R3-3: the phone item view's actions share one row of equal cells, inside the panel", function()
	local short = gat()
	short.price = 1400 -- more than the balance: GET MOON and GIFT NEEDS MOON
	local owned = gat()
	owned.owned, owned.equippable = true, true
	local pass = gat()
	pass.key, pass.price, pass.currency = "aurora_scarf", 99, MoonPaneRules.Currency.Robux
	pass.giftable, pass.needsPass = false, true
	local staffShort = table.clone(short)
	staffShort.equippable = true
	local cases: { { name: string, item: MoonPaneRules.PaneItem, staff: boolean, parts: number } } = {
		{ name = "BUY GIFT", item = gat(), staff = false, parts = 2 },
		{ name = "GET MOON", item = short, staff = false, parts = 2 },
		{ name = "EQUIP GIFT", item = owned, staff = false, parts = 2 },
		{ name = "BUY R$ VIEW PASS", item = pass, staff = false, parts = 2 },
		{ name = "staff EQUIP GET MOON", item = staffShort, staff = true, parts = 3 },
	}
	for _, c in cases do
		local m = MoonPaneRules.new(NAMES, T)
		MoonPaneRules.reset(m, c.item.key)
		local cx = ctx()
		cx.staff = c.staff
		local v = MoonPaneView.view(m, c.item, cx, T, true)
		eq(#v.rows, 1, c.name .. ": one action row")
		local r = v.rows[1]
		eq(r.cells, true, c.name .. ": in cells")
		local parts: { MoonPaneRules.Row } = if r.parts ~= nil then r.parts else {}
		eq(#parts, c.parts, c.name .. ": its parts")
		local below = MoonPaneCompact.bodyHeight(v, T, D)
		for _, sc in PHONES do
			local rect = phoneRect(sc)
			local room = rect.height - T.CompactChrome
			local want = MoonPaneCompact.previewHeight(KIND.Item, v.phase, ROOM.Phone, T)
			local h = MoonPaneCompact.fitPreview(want, below, room, v.phase, D.RowGap)
			local need = below + (if h > 0 then h + D.RowGap else 0)
			local what = c.name .. " at " .. sc.name
			eq(need <= room, true, string.format("%s: needs %d of %d", what, need, room))
			local count = MoonPaneCompact.cellCount(#parts, T)
			local scale, offset = MoonPaneCompact.cell(count, D.RowGap)
			local cellW = (rect.width - 2 * T.CompactPadding) * scale + offset
			for _, part in parts do
				local first = part.buttons[1]
				local text = if part.label ~= nil then part.label else part.status
				local size = if part.label ~= nil then D.ChipTextSize else D.LabelTextSize
				local sizes: MoonPaneCompact.PartSizes = {
					want = if first ~= nil then MoonPaneView.buttonWidth(first, T, D) else 0,
					least = if first ~= nil then estimate(first.words, D.ChipTextSize) + 2 * D.ChipPaddingX else 0,
					words = if text ~= nil then estimate(text, size) else 0,
					rowH = if first ~= nil then D.MainButtonHeight else D.LabelHeight,
					lineH = size * D.LineHeight,
				}
				local fit = MoonPaneCompact.part(cellW, sizes, part, D.RowGap)
				for _, b in part.buttons do
					local words = estimate(b.words, D.ChipTextSize)
					eq(
						words + 2 * D.ChipPaddingX <= fit.button + 0.001 or #part.buttons > 1,
						true,
						string.format("%s: %s in %.1f px", what, b.words, fit.button)
					)
				end
				if text ~= nil then
					-- two cells hold their words (wrapped where one line won't); three on a phone may cut them short
					print(
						string.format(
							"  WORDS %s: %s %.1f px in %.1f, %d lines, %s",
							what,
							text,
							sizes.words,
							fit.words,
							if fit.lines == math.huge then -1 else fit.lines,
							if fit.fits then "fits" else "CUT"
						)
					)
					if count == 2 then
						eq(fit.fits, true, string.format("%s: %s fits its cell", what, text))
					end
				end
			end
			print(
				string.format(
					"  CELLS %-22s %s: %d cells of %.1f, preview %d, needs %d of %d",
					c.name,
					sc.name,
					count,
					cellW,
					h,
					need,
					room
				)
			)
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_pane_compact: " .. table.concat(failed, "; "))
end
