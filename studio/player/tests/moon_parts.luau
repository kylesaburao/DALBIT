--!strict
-- Offline tests for the MOON panel's parts (brief 61 S2): the text tiers (studio/player/client/MoonType.luau) and the
-- parts' arithmetic (studio/player/client/MoonParts.luau) on Kit's values. The expected tiers and sizes are written by
-- hand from the boards' note n1 ("Text tiers") and the Shop board, not computed through the modules: every tier's size
-- and role; a card's rows inside CardHeight; the worst-case name on a card at GridMin; the slot index's longest word with
-- its NEW pill (note 2, brief 61 item 136); a scroller's rows in view plus RowsAhead and its follow. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_parts.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local HudLayout = require("../client/HudLayout")
local HudNames = require("../client/HudNames")
local KitArg = require("./kit_arg")
local MoonLayout = require("../client/MoonLayout")
local MoonParts = require("../client/MoonParts")
local MoonType = require("../client/MoonType")

local Kit = KitArg.load(...)
local D, V = Kit.Display, Kit.MoonPanel
local TIER, STRENGTH = MoonType.Tier, MoonType.Strength
local ROLE = HudNames.TextRole

-- note n1's tier sizes, px at ReferenceHeight: FIGURE 56 (24 on the phone), PRICE 18, ITEM 14, the rest 12, but for
-- TITLE, a section title at 18 as the Shop and Tablet boards draw their slot headings (components.md's TITLE)
local N1_PX = { Figure = 56, Price = 18, Item = 14, Title = 18, Tag = 12, Value = 12, Body = 12 }
local N1_COMPACT_FIGURE = 24
-- note n1's roles at full strength: 100% (Primary) or 55% (Secondary)
local N1_ROLE = {
	Figure = ROLE.Primary,
	Price = ROLE.Primary,
	Item = ROLE.Primary,
	Title = ROLE.Primary,
	Tag = ROLE.Secondary,
	Value = ROLE.Primary,
	Body = ROLE.Secondary,
}
-- the worst cases: the catalogue's longest name (note n1 "Worst case") and the index's longest slot word (note 2)
local WORST_NAME = "CELADON MAKGEOLLI BOWL"
local LONGEST_SLOT = "CHOPSTICKS"
-- the Shop board's card at the narrowest grid: (512 - 8 - 8) / 2 across (the grid less ScrollPad and ScrollLane, two
-- cards CardGap apart)
local BOARD_CARD_AT_MIN = 244
-- the Shop board's slot option: the 160 px index lane less its bar's 8 px lane (the index scrolls flush to its lane)
local BOARD_INDEX_OPTION = 152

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

test("tiers: every tier's size and role as note n1 gives them", function()
	local tiers, given = 0, 0
	for name, tier in TIER do
		tiers += 1
		local look = MoonType.look(tier)
		eq(D[look.size .. "TextSize"], N1_PX[name], name .. "'s px")
		eq(look.role, N1_ROLE[name], name .. "'s role")
	end
	for _ in N1_PX do
		given += 1
	end
	eq(tiers, given, "MoonType's tiers are n1's")
end)

test("tiers: Rest takes a tier to 55%, Dim to Disabled, each keeping its size", function()
	for name, tier in TIER do
		local full, rest, dim =
			MoonType.look(tier), MoonType.look(tier, STRENGTH.Rest), MoonType.look(tier, STRENGTH.Dim)
		eq(rest.size, full.size, name .. " at Rest keeps its size")
		eq(rest.role, ROLE.Secondary, name .. " at Rest")
		eq(dim.size, full.size, name .. " dimmed keeps its size")
		eq(dim.role, ROLE.Disabled, name .. " dimmed")
	end
end)

test("tiers: every size and role is Kit.Display's; the compact figure is n1's 24", function()
	local roles = string.split(D.TextRoles, ",")
	for name, role in ROLE do
		truthy(table.find(roles, role) ~= nil, "Kit.Display.TextRoles has no " .. name)
	end
	for name, size in HudNames.TextSizeName do
		eq(type(D[size .. "TextSize"]), "number", "Kit.Display's " .. name .. "TextSize")
	end
	eq(MoonType.figureScale(D, V) * D.TitleTextSize, N1_COMPACT_FIGURE, "the compact figure's px")
end)

test("cards: the picture, name and price rows fit inside CardHeight", function()
	local rows = MoonParts.cardRows(D, V)
	truthy(rows.nameTop >= rows.inset + rows.picture, "the name overlaps the picture")
	truthy(rows.priceTop >= rows.nameTop + rows.nameHeight, "the price overlaps the name")
	truthy(rows.nameHeight >= D.ChipTextSize, "the name's line is shorter than its text")
	truthy(rows.priceHeight >= D.LabelTextSize, "the price's line is shorter than its text")
	truthy(rows.bottom <= V.CardHeight, "the rows end at " .. rows.bottom .. ", past CardHeight " .. V.CardHeight)
end)

-- brief 61 item 195 (the user's ruling: a phone's SHOP is PhoneShop's): its Card is 128 tall with its picture 64 over its
-- name and price, where the compact grid drew 84-tall tiles with the picture at the left
test("a phone's Card: PhoneShop's 128 tall, its 64 picture over the name and price, all inside", function()
	eq(V.PhoneCardHeight, 128, "PhoneShop's Card height")
	eq(V.PhoneCardPicture, 64, "PhoneShop's picture height")
	local rows = MoonParts.cardRows(D, V, V.PhoneCardPicture)
	eq(rows.picture, V.PhoneCardPicture, "the picture's height")
	eq(
		rows.inset,
		D.RingWidth + V.CardGap,
		"the picture sits CardGap inside the ring: the boards' border 2 and padding 8"
	)
	truthy(rows.nameTop >= rows.inset + rows.picture, "the name overlaps the picture")
	truthy(rows.priceTop >= rows.nameTop + rows.nameHeight, "the price overlaps the name")
	truthy(
		rows.bottom + D.RingWidth <= V.PhoneCardHeight,
		"the rows end at " .. rows.bottom .. ", past PhoneCardHeight less the ring"
	)
end)

test("cards: two across at GridMin are the board's width and hold the worst-case name on one line", function()
	local cardW = MoonParts.cardWidth(V.GridMin, V)
	eq(cardW, BOARD_CARD_AT_MIN, "a card's width at GridMin")
	local nameW, room = width(WORST_NAME, D.ChipTextSize), MoonParts.cardNameRoom(cardW, D)
	truthy(nameW <= room, string.format("%s is %.1f px in a card's %.1f px", WORST_NAME, nameW, room))
end)

test("index: CHOPSTICKS and its NEW pill fit the 160 px index with at least RowGap between them (note 2)", function()
	eq(MoonParts.indexOptionWidth(V), BOARD_INDEX_OPTION, "a slot option's width")
	eq(MoonParts.indexOptionWidth(V), MoonParts.scrollInner(V.IndexWidth, V, true), "the flush scroller's content")
	local wordW = width(LONGEST_SLOT, D.LabelTextSize)
	local pillW = MoonParts.indexPillWidth(width(V.New, D.LabelTextSize), V)
	local spare = MoonParts.indexSpare(wordW, pillW, V, D)
	truthy(spare >= D.RowGap, string.format("%.1f px between the word and its pill, under RowGap %d", spare, D.RowGap))
	truthy(V.NewPillIndexHeight <= D.TargetHeight, "the NEW pill is taller than its option")
end)

test("tiles: three across at GridMin, the icon and a row's words inside TileHeight", function()
	local rows, t = MoonParts.cardRows(D, V), MoonParts.tileRows(D, V)
	truthy(t.icon + 2 * t.inset <= V.TileHeight, "the icon and its inset are taller than the tile")
	truthy(rows.nameHeight + D.Unit + rows.priceHeight <= V.TileHeight, "the tile's words are taller than the tile")
	truthy(
		MoonParts.tileTextRoom(MoonParts.tileWidth(V.GridMin, V), D, V) > 0,
		"a tile at GridMin has no room for words"
	)
end)

test("scroller: the rows in view plus RowsAhead are built, no more", function()
	local heights = { 16, V.CardHeight, V.CardHeight, V.CardHeight, 16, V.CardHeight, V.CardHeight }
	local tops, total = MoonParts.stack(heights, V.CardGap)
	eq(tops[1], 0, "the first row's top")
	eq(tops[2], 16 + V.CardGap, "the second row's top")
	eq(total, tops[7] + V.CardHeight, "the stack's height")
	-- a window showing rows 2 and 3 only (from the second row's top to just before the fourth's)
	local window = tops[4] - tops[2] - 1
	local first, last = MoonParts.inView(tops, heights, tops[2], window, V.RowsAhead)
	eq(first, 2 - V.RowsAhead, "the first row built")
	eq(last, 3 + V.RowsAhead, "the last row built")
	local f0, l0 = MoonParts.inView(tops, heights, 0, 0, V.RowsAhead)
	truthy(l0 < f0, "an empty window builds nothing")
	local fEnd, lEnd = MoonParts.inView(tops, heights, total - 1, window, V.RowsAhead)
	eq(lEnd, #heights, "at the end, the last row")
	eq(fEnd, #heights - V.RowsAhead, "at the end, RowsAhead before it")
	eq(MoonParts.scrollInner(V.GridMin, V), V.GridMin - V.ScrollPad - V.ScrollLane, "the content's width")
end)

test("scroller: follow scrolls the least that shows a child with ScrollPad to spare", function()
	local pad, window, canvas = V.ScrollPad, 400, 2000
	eq(MoonParts.follow(100, 50, 0, window, canvas, pad), 0, "a child in view stays")
	eq(MoonParts.follow(500, 50, 0, window, canvas, pad), 500 + 50 + pad - window, "down to a child below")
	eq(MoonParts.follow(300, 50, 600, window, canvas, pad), 300 - pad, "up to a child above")
	eq(MoonParts.follow(1990, 50, 0, window, canvas, pad), canvas - window, "never past the canvas's end")
	eq(MoonParts.follow(0, 50, 300, window, canvas, pad), 0, "never above the top")
	eq(MoonParts.follow(900, 600, 0, window, canvas, pad), 900 - pad, "a child taller than the window shows its top")
end)

-- BC-MOON-7 (PhoneShop, PhoneOwned, PhoneWorst, Tablet): a compact item tile is 84 tall round its 56 icon; STORE's
-- tiles stay 64 (PhoneStore)
test("compact item tiles: 84 tall, the 56 icon centred down them; STORE's tiles 64", function()
	eq(V.CompactCardHeight, 84, "Kit: the boards' compact item tile")
	eq(V.TileIcon, 56, "the icon")
	eq(V.TileHeight, 64, "STORE's tile")
	truthy(V.CompactCardHeight >= V.TileIcon + 2 * MoonParts.tileRows(D, V).inset, "the icon fits with its inset")
end)

-- BC-MOON-23 (the Album board): the missing card's "?" is 28 px, a scale of the Control size it is made at
test("the missing card's glyph: 28 px, at the Control size scaled", function()
	eq(V.MissingGlyphSize, 28, "Kit: the board's 28 px")
	eq(D.ControlTextSize * V.MissingGlyphScale, V.MissingGlyphSize, "the scale reaches it")
end)

-- BC-MOON-18 (Shop, Owned, PhoneShop, PhoneOwned): the index lane's 48 px glass fade at its bottom and the phone slot
-- strip's 40 px fades at its ends, each shown while there is more to scroll that way
test("scroll fades: 48 and 40 px, each shown while more lies past its edge", function()
	eq(V.IndexFade, 48, "the index lane's fade (Shop, Owned)")
	eq(V.StripFade, 40, "the slot strip's fades (PhoneShop, PhoneOwned)")
	local function fades(position: number, canvas: number, window: number): string
		local start, finish = MoonParts.fades(position, canvas, window)
		return tostring(start) .. "," .. tostring(finish)
	end
	eq(fades(0, 600, 400), "false,true", "at the start: the end fade")
	eq(fades(100, 600, 400), "true,true", "between: both")
	eq(fades(200, 600, 400), "true,false", "at the end: the start fade")
	eq(fades(0, 300, 400), "false,false", "all in view: none")
	eq(fades(199.6, 600, 400), "true,false", "within half a px of the end: none past it")
end)

-- board-check R3-2: a compact tile's name ends RowGap before its NEW pill and truncates there, at the phones' and the
-- native compact panel's widths (two tiles across the panel's content box, MoonLayout.inset, CardGap apart)
test("R3-2: a compact tile's name keeps clear of its NEW pill and truncates before it", function()
	local pillW = MoonParts.indexPillWidth(width(V.New, D.LabelTextSize), V)
	-- the compact panels' widths (MoonLayout.compact beside every disc, moon_layout's matrix): 667 x 375 and 844 x 390
	-- on touch, 1115 x 658 with a mouse
	for _, panelW in { 471.8, 570.8, 1011.3 } do
		local inset = MoonLayout.inset(MoonLayout.Mode.Compact, V, D)
		local tileW = MoonParts.cells(panelW - 2 * inset, V.CardColumns, V.CardGap)
		local textRoom = MoonParts.tileTextRoom(tileW, D, V)
		local nameRoom = MoonParts.tileNameRoom(textRoom, pillW, D)
		eq(
			nameRoom + D.RowGap + pillW,
			textRoom,
			string.format("at a %.1f px panel: the name, RowGap and the pill", panelW)
		)
		truthy(nameRoom > 0, string.format("at a %.1f px panel the name has no room", panelW))
		local nameW = width(WORST_NAME, D.ChipTextSize)
		print(
			string.format(
				"      %.1f px panel: name room %.1f (%s %.1f px%s)",
				panelW,
				nameRoom,
				WORST_NAME,
				nameW,
				if nameW > nameRoom then ", truncated" else ""
			)
		)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_parts: " .. table.concat(failed, "; "))
end
