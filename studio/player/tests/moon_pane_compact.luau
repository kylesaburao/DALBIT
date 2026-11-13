--!strict
-- Offline tests for the compact MOON panel's rooms (the boards PhoneItem and Tablet): the pure module
-- studio/player/client/MoonPaneCompact.luau on Kit's values. They fail when a phone's panel body counts as the Tablet's
-- room (the open item's slot under its pane would push the pane off the body) or the Tablet board's 912 x 694 panel
-- doesn't, or when the room's threshold stops being the Compact item pane, the slot's heading and a row of its tiles,
-- RowGap apart, or when a layout that moves the body to the other room doesn't draw the tab anew, or when an item open
-- alone in a phone's room leaves the panel the whole room (the g2 r3 capture at 844 x 390: 321 tall with 75 px of empty
-- scroll room under the pane, where PhoneItem draws 86 + 212). Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_pane_compact.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local HudNames = require("../client/HudNames")
local KitArg = require("./kit_arg")
local MoonItemPaneRules = require("../client/MoonItemPaneRules")
local MoonLayout = require("../client/MoonLayout")
local MoonPaneCompact = require("../client/MoonPaneCompact")
local MoonTabFit = require("../client/MoonTabFit")

local Kit = KitArg.load(...)
local D, T = Kit.Display, Kit.MoonPanel
local ROOM = MoonPaneCompact.Room

-- the panels' safe insets: the phone boards' (844 x 390: the notch and the phone topbar), 667 x 375's (the phone
-- topbar alone) and a desktop's under the Tablet board's topbar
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

local function tierPx(tier: string): number
	return D[D["Tier" .. tier .. "Size"] .. "TextSize"]
end

test("the room: the phones are Phone, the Tablet board (912 x 694) Tablet, 1280 x 600 Phone", function()
	eq(MoonPaneCompact.room(bodyOf(390, PHONE), T, D), ROOM.Phone, "844 x 390")
	eq(MoonPaneCompact.room(bodyOf(375, SMALL), T, D), ROOM.Phone, "667 x 375")
	eq(MoonPaneCompact.room(bodyOf(768, TABLET), T, D), ROOM.Tablet, "1024 x 768")
	eq(MoonPaneCompact.room(bodyOf(600, TABLET), T, D), ROOM.Tablet, "1280 x 600")
end)

test("the threshold: the Compact item pane, the slot's heading and a row of its tiles, RowGap apart", function()
	local px: MoonItemPaneRules.TierPx = { title = tierPx("Title"), value = tierPx("Value"), meta = tierPx("Meta") }
	local pane = MoonItemPaneRules.height(HudNames.PaneLayout.Compact, px, D, T)
	eq(pane, 212, "the PhoneItem board's pane")
	eq(MoonPaneCompact.tallFrom(T, D), pane + D.RowGap + D.ListLineHeight + D.RowGap + T.CompactCardHeight, "tallFrom")
end)

-- board-check's capture run 4 (SHOP at 844 x 390 drawn in the Tablet room it was first laid out in at 1115 x 658, its
-- slot heading cut at the panel's edge): a layout that moves the compact body to the other room draws the tab anew
test("a room change re-renders the open pane; a layout in the same room or mode doesn't", function()
	local desk, phone = bodyOf(658, TABLET), bodyOf(390, PHONE)
	eq(MoonPaneCompact.room(desk, T, D), ROOM.Tablet, "the 1115 x 658 capture viewport's body")
	eq(MoonPaneCompact.room(phone, T, D), ROOM.Phone, "844 x 390's body")
	local function laid(compact: boolean, bodyH: number): MoonPaneCompact.Laid
		return { compact = compact, roomH = bodyH }
	end
	eq(MoonPaneCompact.redraws(laid(true, desk), laid(true, phone), T, D), true, "Tablet to Phone")
	eq(MoonPaneCompact.redraws(laid(true, phone), laid(true, desk), T, D), true, "Phone to Tablet")
	eq(MoonPaneCompact.redraws(laid(true, phone), laid(true, bodyOf(375, SMALL)), T, D), false, "Phone to Phone")
	eq(MoonPaneCompact.redraws(laid(true, desk), laid(true, desk + D.RowGap), T, D), false, "Tablet to Tablet")
	eq(MoonPaneCompact.redraws(laid(false, desk), laid(true, desk), T, D), true, "wide to compact")
	eq(MoonPaneCompact.redraws(laid(true, phone), laid(false, desk), T, D), true, "compact to wide")
	eq(MoonPaneCompact.redraws(laid(false, desk), laid(false, phone), T, D), false, "wide stays wide")
end)

-- PhoneItem and PhoneShort: the open item alone sizes the phone's panel to its pane (86 + 212 = 298), never the room
test("an item open alone in the Phone room sizes the panel to its pane: 86 + 212", function()
	local phone = bodyOf(390, PHONE)
	eq(MoonPaneCompact.sizing(true, phone, true, T, D), MoonLayout.Sizing.Content, "844 x 390, an item open")
	eq(MoonPaneCompact.sizing(true, phone, false, T, D), nil, "844 x 390, the grid")
	eq(MoonPaneCompact.sizing(true, bodyOf(768, TABLET), true, T, D), nil, "1024 x 768: the slot under the pane")
	eq(MoonPaneCompact.sizing(false, 0, true, T, D), nil, "wide")
	local room = MoonTabFit.room(MoonLayout.Mode.Compact, 670, phone, nil, true)
	local fit = MoonPaneCompact.fit(room, T, D)
	eq(fit.width, 670, "the body's width")
	eq(fit.height, 212, "the pane's height")
	local h = MoonLayout.compactHeight(MoonLayout.Sizing.Content, fit.height, phone + T.CompactChrome, T.CompactChrome)
	eq(T.CompactChrome, 86, "the phone boards' chrome")
	eq(h, 298, "PhoneItem's panel")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_pane_compact: " .. table.concat(failed, "; "))
end
