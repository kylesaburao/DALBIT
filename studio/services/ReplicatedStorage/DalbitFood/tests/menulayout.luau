-- Offline test of the MENU panel's layout (the pure module studio/services/ReplicatedStorage/DalbitFood/MenuLayout.luau,
-- which MenuPanel draws from) and of the food's world text (Kit.Food.Models' TabletNote and GiftCard), against the house
-- spacing rules (docs/ops/rules.md, "Screen UI": one base unit, nothing touching an edge; world displays one row, a
-- margin inside the frame, padding and gaps from the same unit). On Kit's own values (Kit.Food.Menu, Kit.Display), at a
-- landscape phone (844 x 390) and a desktop (1920 x 1080): every text one row and inside its box with the longest real
-- words (MenuData's names, English lines and tags, Kit.Food.Menu's words, the counters at their widest), every box a
-- gap of the spacing system from its neighbours and the panel's edge, the panel clear of the edge discs, the item list
-- whole rows and the open orders' window whole lines. Plan.luau and Kit.luau are passed in as source text and loaded in
-- a shim environment (as menu.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/menulayout.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The title row's
-- TABLE | SEAT label needs Kit.Food.Place's formats: without them its test prints SKIP.
local MenuCardLayout = require("../MenuCardLayout")
local MenuCardText = require("../MenuCardText")
local MenuData = require("../MenuData")
local MenuLayout = require("../MenuLayout")
local MenuSend = require("../MenuSend")
local MenuState = require("../MenuState")
local MenuTabs = require("../MenuTabs")
local OrderBarRules = require("../OrderBarRules")
local HudLayout = require("../../../../player/client/HudLayout")
local SettingsRules = require("../../../../player/client/SettingsRules")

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
-- a colour with the methods Kit's other sections call while loading
local function colour(r, g, b)
	return { R = r, G = g, B = b, Lerp = function(self)
		return self
	end }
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
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
local V, D = Kit.Food.Menu, Kit.Display
local PLACE = Kit.Food.Place -- the title row's formats; absent until builder1's places reach this branch

-- ---------------------------------------------------------------- harness
local passed, failed, skipped = 0, {}, {}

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

local function skip(name: string, why: string)
	table.insert(skipped, name)
	print("SKIP  " .. name .. ": " .. why)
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

local EPS = 1e-9

-- a 1-D span [a, b] `gap` or more clear of [c, d] (either side)
local function apart(a: number, b: number, c: number, d: number, gap: number, what: string)
	if not (b + gap <= c + EPS or d + gap <= a + EPS) then
		error(string.format("%s: [%.2f, %.2f] and [%.2f, %.2f] not %.2f apart", what, a, b, c, d, gap), 2)
	end
end

-- a 1-D span [a, b] inside [lo, hi] with `clear` at each end
local function within(a: number, b: number, lo: number, hi: number, clear: number, what: string)
	if not (a >= lo + clear - EPS and b <= hi - clear + EPS) then
		error(string.format("%s: [%.2f, %.2f] not %.2f inside [%.2f, %.2f]", what, a, b, clear, lo, hi), 2)
	end
end

-- ---------------------------------------------------------------- text widths
-- The client measures with TextService (HudText.width: LabelFont, GothamSSm Medium, in capitals). Offline: MEASURED,
-- widths read in Studio with TextService:GetTextBoundsAsync on that face (TestPlace2, 2026-10-31), used as they are;
-- any other text is the sum of LETTERS, per-character advances of the same face at the measured sizes (Montserrat
-- Medium's proportions, the closest face on disk, scaled per size so its alphabet, digits and punctuation match the
-- measured runs), times 1 + SLACK. FIXTURE_AT: the text sizes (Kit.Display's names) the widths were read at; a Kit size
-- that differs scales them.
local FIXTURE_AT = { Chip = 14, Label = 12 }
local MEASURED = {
	Chip = {
		["CULTIVATED WAGYU FLIGHT"] = 173.5, ["MIDNIGHT NAENGMYEON"] = 157.5,
		["UMBRA OLD FASHIONED"] = 153.5, ["BLACKOUT CHOCOLATE"] = 148, ["STAGE CORN DOGS"] = 118.5,
		["LIGHTSTICK SODA"] = 109.5, ["10 / 10"] = 35, ["CHECK"] = 43, ["JOIN"] = 29, ["SEND"] = 35, ["PICK"] = 29,
		["WAIT FOR DELIVERY"] = 125, ["TABLE FULL"] = 73, ["ORDER 24"] = 62.5, ["AFTER DARK"] = 77.5, ["SIGNATURE"] = 71,
		["ABCDEFGHIJKLMNOPQRSTUVWXYZ"] = 221.5, ["0123456789"] = 71, ["'-,/:"] = 17.5,
	},
	Label = {
		["UNBROKEN"] = 63.5,
		["TABLE 144 / 144"] = 82.5, ["CHEF'S PLATE"] = 75, ["NO TABLE SEATED TO SEND TO"] = 167.5,
		["ABCDEFGHIJKLMNOPQRSTUVWXYZ"] = 193, ["0123456789"] = 61.5, ["'-,/:|"] = 18.5,
	},
}
local LETTERS = {
	Chip = {
		["A"] = 8.64, ["B"] = 8.93, ["C"] = 8.53, ["D"] = 9.75, ["E"] = 7.91, ["F"] = 7.49, ["G"] = 9.11, ["H"] = 9.58,
		["I"] = 3.66, ["J"] = 6.05, ["K"] = 8.48, ["L"] = 7.01, ["M"] = 11.27, ["N"] = 9.58, ["O"] = 9.91, ["P"] = 8.52,
		["Q"] = 9.91, ["R"] = 8.58, ["S"] = 7.33, ["T"] = 6.93, ["U"] = 9.33, ["V"] = 8.4, ["W"] = 13.29, ["X"] = 7.94,
		["Y"] = 7.63, ["Z"] = 7.75, ["0"] = 8.02, ["1"] = 4.45, ["2"] = 6.91, ["3"] = 6.88, ["4"] = 8.05, ["5"] = 6.91,
		["6"] = 7.42, ["7"] = 7.19, ["8"] = 7.75, ["9"] = 7.42, ["'"] = 2.63, ["-"] = 4.79, [","] = 2.84, ["/"] = 4.4,
		[":"] = 2.84, ["|"] = 3.74, ["."] = 2.84, ["&"] = 8.58, ["("] = 4.22, [")"] = 4.23, ["+"] = 7.28, ["!"] = 3.35,
		["?"] = 7.17, ["%"] = 10.55, [" "] = 2.71,
	},
	Label = {
		["A"] = 7.53, ["B"] = 7.78, ["C"] = 7.43, ["D"] = 8.49, ["E"] = 6.89, ["F"] = 6.53, ["G"] = 7.94, ["H"] = 8.35,
		["I"] = 3.19, ["J"] = 5.27, ["K"] = 7.39, ["L"] = 6.11, ["M"] = 9.82, ["N"] = 8.35, ["O"] = 8.64, ["P"] = 7.42,
		["Q"] = 8.64, ["R"] = 7.47, ["S"] = 6.38, ["T"] = 6.03, ["U"] = 8.13, ["V"] = 7.32, ["W"] = 11.58, ["X"] = 6.92,
		["Y"] = 6.65, ["Z"] = 6.75, ["0"] = 6.95, ["1"] = 3.86, ["2"] = 5.98, ["3"] = 5.96, ["4"] = 6.97, ["5"] = 5.98,
		["6"] = 6.43, ["7"] = 6.23, ["8"] = 6.71, ["9"] = 6.43, ["'"] = 2.29, ["-"] = 4.17, [","] = 2.47, ["/"] = 3.84,
		[":"] = 2.47, ["|"] = 3.26, ["."] = 2.47, ["&"] = 7.47, ["("] = 3.67, [")"] = 3.68, ["+"] = 6.34, ["!"] = 2.92,
		["?"] = 6.24, ["%"] = 9.18, [" "] = 3.02,
	},
}
-- the estimate's allowance: its worst miss on MEASURED is about 1.2% (the test below holds it under SLACK)
local SLACK = 0.02

local function sum(text: string, size: string): number
	local w = 0
	for _, code in utf8.codes(text) do
		local c = utf8.char(code)
		w += assert(LETTERS[size][c], "no width for " .. c)
	end
	return w
end
-- `text`'s width at Kit's ChipTextSize or LabelTextSize, in capitals (HudText.width's)
local function measure(text: string, size: string): number
	local up = string.upper(text)
	local px = D[size .. "TextSize"]
	local w = MEASURED[size][up] or sum(up, size) * (1 + SLACK)
	return w * px / FIXTURE_AT[size]
end
-- a number of `digits` digits in the widest digit (a counter at its widest)
local function widest(digits: number, size: string): string
	local best, bestW = "0", 0
	for d = 0, 9 do
		local w = LETTERS[size][tostring(d)]
		if w > bestW then
			best, bestW = tostring(d), w
		end
	end
	return string.rep(best, digits)
end

test("the width estimate: within SLACK of every measured run", function()
	for size, runs in MEASURED do
		for text, w in runs do
			local est = sum(text, size)
			truthy(math.abs(est - w) <= SLACK * w, string.format("%s at %s: estimate %.1f, measured %.1f", text, size, est,
				w))
		end
	end
end)

-- ---------------------------------------------------------------- the screens
-- the viewport (which sets the scale) and the topbar's inset over it (Roblox's, not a Kit value; the panel's GUI does
-- not ignore it), as studio/lifts/tests/hud.luau's
local TOPBAR = 58
local PHONE = { name = "844 x 390", width = 844, view = 390 }
local DESKTOP = { name = "1920 x 1080", width = 1920, view = 1080 }
local SCREENS = { PHONE, DESKTOP }

-- the tab track's height (HudLayout.tabsHeight, as HudTracks draws it) and a MENU card's height (one card row)
local function trackH(rows: number): number
	return HudLayout.tabsHeight(rows, D.TabHeight, D.TrackPadding, D.TrackPadding, D.RingWidth)
end
local CARD_H = MenuCardLayout.box(0, D.ChipHeight, Kit.Food.Menu.Card, D, MenuCardText.block(V)).height
local L = MenuLayout.new(V, measure, trackH, CARD_H)
local chipPad, gap, chipH = V.ChipPaddingX, V.RowGap, V.ChipHeight

-- the most tabs any place's track shows (MenuTabs.track): every unlock held, or none (the gated tabs off the track)
local function mostTabs(): number
	local most = 0
	local function held()
		return true
	end
	local function none(): any
		return nil
	end
	for _, place in string.split(V.Places, ",") do
		for _, attribute in { held, none } do
			local track = MenuTabs.track(MenuData.items, MenuData.categories(V), place, attribute, "")
			most = math.max(most, #track.labels)
		end
	end
	return most
end
local MOST_TABS = mostTabs()

-- The panel on `screen` with `tabs` chips: its scale, its box in screen px (x, y, w, h), its height in GUI units, its
-- list's height and rows, whether the chips scroll, the head's height, and the disc column's left edge (px).
local function at(screen, tabs: number)
	local s = SettingsRules.scale(screen.view, V)
	local sw, sh = screen.width, screen.view - TOPBAR
	local f = MenuLayout.fit(L, V, tabs, sh / s - 2 * V.ScreenMargin)
	local discRight = sw - V.ScreenMargin * s
	local right, top, h = SettingsRules.panel(discRight, sh / 2, V.ButtonSize * s, f.contentH * s, sh, s, V)
	return {
		s = s, sw = sw, sh = sh, x = right - V.PanelWidth * s, y = top, w = V.PanelWidth * s, h = h,
		contentH = f.contentH, listH = f.listH, rows = f.rows, scroll = f.scroll, headH = f.headH,
		lines = f.lines, folded = f.folded, discLeft = discRight - V.ButtonSize * s,
	}
end

-- ---------------------------------------------------------------- the grid
test("Kit.Food.Menu: every size on the Unit grid, the chips whole Units, the orders' window whole lines", function()
	for _, name in { "PanelWidth", "RowHeight", "NameHeight", "GlyphSize", "OrdersHeight" } do
		eq(V[name] % D.Unit, 0, name .. " on the grid")
	end
	eq(L.cellW % D.Unit, 0, "a category chip's width")
	eq(V.OrdersHeight, V.OrdersLines * V.OrderRowHeight + (V.OrdersLines - 1) * V.RowGap, "OrdersHeight: whole rows")
	for _, name in Kit.DisplaySpacing do
		eq(V[name], D[name], name .. " copied from Kit.Display")
	end
	truthy(V.ChipTextSize <= V.NameHeight and V.LabelTextSize <= V.LabelHeight, "a text inside its line's height")
	truthy(V.LabelHeight <= V.NameHeight, "a tag inside the name's line")
end)

-- ---------------------------------------------------------------- the panel on the screen
-- brief 36 answers 22 and 24: the list aims for one whole card row (on desktop), else MinListRows rows (on a phone);
-- YOUR ORDERS' window shrinks first, a line at a time down to one, then the bar's rails fold, then YOUR ORDERS folds to
-- its heading
local AIM = { [DESKTOP] = "card", [PHONE] = "rows" }
for _, screen in SCREENS do
	test(screen.name .. ": the panel inside the margins, clear of the edge discs, the list whole rows at its aim", function()
		for tabs = 1, MOST_TABS do
			local a = at(screen, tabs)
			local what = string.format("%s, %d tabs:", screen.name, tabs)
			print(string.format("      %s scale %.2f, panel %.1f x %.1f px, %d item rows, %d order lines%s, tabs %s", what,
				a.s, a.w, a.contentH * a.s, a.rows, a.lines, if a.folded then ", rails folded" else "",
				if a.scroll then "in one scrolling row" else "in their grid"))
			truthy(a.contentH * a.s <= a.sh - 2 * V.ScreenMargin * a.s + EPS,
				string.format("%s the panel (%.1f px) inside the screen's margins (%.1f px)", what, a.contentH * a.s,
					a.sh - 2 * V.ScreenMargin * a.s))
			within(a.y, a.y + a.h, 0, a.sh, V.ScreenMargin * a.s, what .. " the panel's height on the screen")
			within(a.x, a.x + a.w, 0, a.sw, V.ScreenMargin * a.s, what .. " the panel's width on the screen")
			apart(a.x, a.x + a.w, a.discLeft, a.sw - V.ScreenMargin * a.s, V.ButtonGap * a.s, what .. " panel and discs")
			eq(a.listH, L.list(a.rows), what .. " the list whole rows")
			truthy(a.rows >= 1 and a.rows <= V.ListRows, what .. " one to ListRows rows")
			eq(a.contentH % D.Unit, 0, what .. " the panel's height on the grid")
			truthy(a.lines >= 0 and a.lines <= V.OrdersLines, what .. " up to OrdersLines lines of orders")
			truthy(not a.folded or a.lines <= 1, what .. " the rails fold only once the orders are down to one line")
			truthy(a.lines > 0 or a.folded, what .. " YOUR ORDERS folds to its heading only after the rails")
			if AIM[screen] == "card" then
				truthy(a.listH >= L.cardH, string.format("%s the list (%.1f) holds a card row (%.1f)", what, a.listH, L.cardH))
			else
				truthy(a.rows >= V.MinListRows, string.format("%s %d item rows, under MinListRows", what, a.rows))
			end
		end
	end)
end

test("the fit shrinks YOUR ORDERS before it folds the rails, and stops at its aim", function()
	-- the most room: every order line, the rails shown
	local big = MenuLayout.fit(L, V, MOST_TABS, math.huge)
	eq(big.lines, V.OrdersLines, "a tall screen keeps every order line")
	eq(big.folded, false, "and the rails")
	eq(big.rows, V.ListRows, "and ListRows rows")
	-- a screen with just room for a card row at one line fewer: the orders give that line, the rails stay
	local _, headH = L.head(MOST_TABS)
	local oneFewer = L.fixed(headH, V.OrdersLines - 1, false)
	local cardRows = math.ceil((L.cardH + gap) / (V.RowHeight + gap))
	local f = MenuLayout.fit(L, V, MOST_TABS, oneFewer + L.list(cardRows))
	eq(f.lines, V.OrdersLines - 1, "one line fewer")
	eq(f.folded, false, "the rails stay")
	truthy(f.listH >= L.cardH, "a card row")
	-- with room only once the rails fold: one line, folded
	local folded = L.fixed(headH, 1, true)
	f = MenuLayout.fit(L, V, MOST_TABS, folded + L.list(cardRows))
	eq(f.lines, 1, "one line")
	eq(f.folded, true, "the rails folded")
	eq(L.bar(true), OrderBarRules.layout(V, true).height, "the folded bar's height")
	-- with room only once YOUR ORDERS folds to its heading: no lines, unless a tap opened it
	local heading = L.fixed(headH, 0, true)
	f = MenuLayout.fit(L, V, MOST_TABS, heading + L.list(cardRows))
	eq(f.lines, 0, "folded to its heading")
	eq(L.orders(0), V.LabelHeight, "the heading alone")
	eq(L.window(0), 0, "no window")
	-- room for MinListRows rows on the one-row track, one line open and the rails folded: no card row in reach
	local _, scrollHeadH = L.head(MOST_TABS, true)
	f = MenuLayout.fit(L, V, MOST_TABS, L.fixed(scrollHeadH, 1, true) + L.list(V.MinListRows), true)
	-- opened by a tap: never folded to its heading; with no card row in reach the fit stops at MinListRows rows
	truthy(f.lines >= 1, "opened by a tap: at least one line")
	truthy(f.listH < L.cardH and f.rows >= V.MinListRows, "opened: MinListRows rows, no card row in reach")
	truthy(L.bar(true) < L.bar(false), "folding saves the rails' room")
end)

test("844 x 390: the tabs' one scrolling row is the grid's cells, RowGap apart; one row of tabs keeps the grid", function()
	eq(select(2, L.head(MOST_TABS, true)), V.ChipHeight + gap + trackH(1), "the head: the title row and one track row")
	eq(L.chipsW(MOST_TABS), MOST_TABS * L.cellW + (MOST_TABS - 1) * gap, "the row's width: the grid's cells RowGap apart")
	truthy(L.chipsW(MOST_TABS) > L.innerW, "it runs past the panel: it scrolls")
	eq(MenuLayout.fit(L, V, V.ChipColumns, PHONE.view).scroll, false, "one row of tabs keeps the grid")
end)

-- the user's look round (brief 36, answer A): AFTER DARK (a gated tab) is off the track until its attribute holds, so
-- no place's track passes two rows of ChipColumns; once held it is on the track, last, at the places that list it
test("the tab track: a gated tab off the track until held, then last on it; two rows at most before", function()
	local cats = MenuData.categories(V)
	local gated: string? = nil
	for name in MenuData.tabs do
		gated = name
	end
	assert(gated ~= nil, "MenuData has a gated tab")
	local unlock = MenuData.tabs[gated].unlock
	local function none(_: string): any
		return nil
	end
	local function held(name: string): any
		return name == unlock
	end
	local place = MenuData.list(MenuData.items, gated, nil)[1].places[1]
	local before = MenuTabs.track(MenuData.items, cats, place, none, cats[1])
	eq(table.find(before.labels, gated), nil, "not held: " .. gated .. " off the track")
	local after = MenuTabs.track(MenuData.items, cats, place, held, cats[1])
	eq(after.labels[#after.labels], gated, "held: " .. gated .. " last on the track")
	eq(#after.labels, #before.labels + 1, "held: one tab more")
	print(string.format("      %s: %d tabs before, %d held (%d rows)", place, #before.labels, #after.labels,
		MenuTabs.rows(after, V.ChipColumns)))
	for _, p in string.split(V.Places, ",") do
		local t = MenuTabs.track(MenuData.items, cats, p, none, cats[1])
		eq(table.find(t.labels, gated), nil, p .. ": not held, off the track")
		truthy(MenuTabs.rows(t, V.ChipColumns) <= 2, string.format("%s: %d tabs, past two rows", p, #t.labels))
		for _, screen in SCREENS do
			-- in their grid unless that grid would leave the list under MinListRows rows (Kit.Food.Menu.MinListRows)
			local a = at(screen, #t.labels)
			local gridRows = math.floor((a.sh / a.s - 2 * V.ScreenMargin - L.fixed(select(2, L.head(#t.labels)), 0, true)
				+ gap) / (V.RowHeight + gap))
			eq(a.scroll, gridRows < V.MinListRows, p .. ", " .. screen.name .. ": the tabs stand in their grid, else scroll")
		end
	end
end)

-- the sections down the panel (GUI units): each SectionGap from the next, PanelPadding from the panel's edges
test("both screens: the sections PanelPadding inside the panel and SectionGap apart", function()
	for _, screen in SCREENS do
		local a = at(screen, MOST_TABS)
		local spans, y = {}, V.PanelPadding
		for _, h in { a.headH, a.listH, L.bar(a.folded), L.orders(a.lines) } do
			table.insert(spans, { y, y + h })
			y += h + V.SectionGap
		end
		for i, sp in spans do
			within(sp[1], sp[2], 0, a.contentH, V.PanelPadding, screen.name .. " section " .. i)
			if i > 1 then
				apart(spans[i - 1][1], spans[i - 1][2], sp[1], sp[2], V.SectionGap, screen.name .. " sections " .. i)
			end
		end
		eq(spans[#spans][2] + V.PanelPadding, a.contentH, screen.name .. " the panel ends PanelPadding under its last")
	end
end)

-- ---------------------------------------------------------------- the head
-- a text `w` wide inside a chip `chipW` wide, ChipPaddingX in from its ends
local function inChip(w: number, chipW: number, what: string)
	truthy(w <= chipW - 2 * chipPad + EPS, string.format("%s: %.1f in a chip of %.1f less ChipPaddingX", what, w, chipW))
end

test("the category chips: every word one row inside its chip", function()
	for _, name in MenuData.categories(V) do
		inChip(measure(name, "Chip"), L.cellW, name)
	end
	eq(L.cellW * V.ChipColumns + (V.ChipColumns - 1) * gap, L.innerW, "ChipColumns chips RowGap apart fill the width")
end)

-- the title row's states (MenuSend.title's): ordering with gift orders off and on, picking, GIFT SENT, a refusal
local function titles(longest: string): { { t: any, words: { string } } }
	local S = MenuState.new(V.DefaultPlace, "")
	local out = {}
	local function add(words: { string })
		table.insert(out, { t = MenuSend.title(S, longest, V), words = words })
	end
	add({ V.Title })
	MenuState.gifts(S, true, {})
	add({ V.Title })
	MenuState.toggleSend(S)
	add({ V.GiftTitleItem })
	MenuState.pickGift(S, "")
	add({ string.format(V.GiftTitleTable, longest) })
	MenuState.giftResult(S, true, V.GiftSent)
	add({ V.GiftSent })
	local refusals = { V.GiftRefused }
	for k, w in V do
		if type(k) == "string" and string.sub(k, 1, 8) == "GiftWord" then
			table.insert(refusals, w)
		end
	end
	MenuState.giftResult(S, false, V.GiftRefused)
	add(refusals)
	return out
end

if D.RowActionWidth ~= nil and D.IconRegular ~= nil then
	test("the title row: every state's words inside the title, a gap from the check, where and the row action", function()
		local actionW, checkW = D.RowActionWidth, D.IconRegular
		inChip(measure(V.SendText, "Chip"), actionW, "SEND")
		inChip(measure(V.CancelText, "Chip"), actionW, "CANCEL")
		local longest = ""
		for _, item in MenuData.items do
			if measure(item.name, "Label") > measure(longest, "Label") then
				longest = item.name
			end
		end
		-- a WhereNameMax name in the letters of a real one, and a two-digit seat in the widest digit
		local seed = "SKY GARDEN LOUNGE "
		local name = string.sub(string.rep(seed, math.ceil(V.WhereNameMax / #seed)), 1, V.WhereNameMax)
		local where = if PLACE then MenuLayout.where(PLACE, name, tonumber(widest(2, "Label"))) :: string else name
		for _, case in titles(longest) do
			local b =
				MenuSend.titleBox(L.innerW, actionW, gap, V.SectionGap, D.Unit, case.t, measure(where, "Label"), checkW)
			for _, text in case.words do
				truthy(measure(text, "Label") <= b.titleW + EPS, string.format("%s (%.1f) in the title (%.1f)", text,
					measure(text, "Label"), b.titleW))
			end
			within(b.titleX, b.titleX + b.titleW, 0, L.innerW, 0, case.words[1] .. ": the title in the row")
			if case.t.check then
				eq(b.titleX, checkW + gap, "the title a gap after the check")
			end
			if b.whereW > 0 then
				truthy(measure(where, "Label") <= b.whereW + EPS, "where in its box")
				apart(b.titleX, b.titleX + b.titleW, b.whereX, b.whereX + b.whereW, gap, "the title and where")
			end
			if case.t.actionShown then
				local right = math.max(b.titleX + b.titleW, b.whereX + b.whereW)
				apart(0, right, L.innerW - actionW, L.innerW, V.SectionGap, case.words[1] .. ": the words and the action")
			end
		end
	end)
else
	skip("the title row's words beside the row action", "Kit.Display.RowActionWidth is not in this Kit (b5's names)")
end

if PLACE then
	test("the title row's TABLE | SEAT words: a table and seat, a seat alone, a place alone, or none", function()
		truthy(MenuLayout.where(PLACE, "T", 3) ~= nil and MenuLayout.where(PLACE, "", 3) ~= nil, "with a seat")
		eq(MenuLayout.where(PLACE, "T", nil), "T", "a place's name alone")
		eq(MenuLayout.where(PLACE, nil, nil), nil, "no name, no seat: no label")
	end)
else
	skip("the title row's TABLE | SEAT label", "Kit.Food.Place is not in this Kit (builder1's places, on main)")
end

-- ---------------------------------------------------------------- the item rows
-- the MENU card's inner width, as MenuCard.box makes it in the item list (RingWidth in from each side, Card.Columns a row)
local CARD = Kit.Food.Menu.Card
local cardInnerW = MenuCardLayout.width(L.rowW - 2 * D.RingWidth, CARD.Columns, D) - 2 * D.RowGap

-- brief 36 answers 23 and 25: a name stays one row, shrunk to fit the card down to NameMinTextSize; an English line stays
-- one row at the Label size; nothing overflows at its floor (the test lists any that does).
test("the MENU cards: every name one row, shrunk to fit down to NameMinTextSize; every English line one row", function()
	eq(V.NameMinTextSize, D.LabelTextSize, "the name's floor is the Label size")
	local shrunk, over = {}, {}
	for _, item in MenuData.items do
		-- the tag stands on the picture's corner (answer 25), RowGap in from its edges: the name has the card's width
		local tagged = item.tag ~= nil
		local n = MenuCardText.name(measure(item.name, "Chip"), 0, cardInnerW, gap, D.ChipTextSize, V.NameMinTextSize,
			tagged)
		truthy(n.px <= D.ChipTextSize and n.px >= V.NameMinTextSize, item.name .. ": its size between floor and Chip")
		if tagged then
			eq(n.px, V.NameMinTextSize, item.name .. ": a name beside its tag at NameMinTextSize")
		end
		if item.tag ~= nil then
			truthy(L.tagW(item.tag) + 2 * gap <= cardInnerW + EPS, item.name .. ": its tag inside the picture")
			truthy(D.TagHeight + 2 * gap <= Kit.Food.Menu.Card.PictureHeight, item.name .. ": its tag inside the picture")
		end
		if n.px < D.ChipTextSize then
			table.insert(shrunk, string.format("%s %dpx", item.name, n.px))
		end
		if not n.fits then
			table.insert(over, string.format("name %s (%.1f in %.1f at %dpx)", item.name,
				measure(item.name, "Chip") * n.px / D.ChipTextSize, n.room, n.px))
		end
		local english = measure(item.english, "Label")
		if english > cardInnerW + EPS then
			table.insert(over, string.format("English %s (%.1f in %.1f)", item.english, english, cardInnerW))
		end
	end
	print(string.format("      the card's text %.1f wide; shrunk: %s", cardInnerW,
		if #shrunk > 0 then table.concat(shrunk, ", ") else "none"))
	print(string.format("      OVERFLOW at the floor: %s", if #over > 0 then table.concat(over, "; ") else "none"))
	eq(#over, 0, "names and English lines overflowing at their floor")
end)

test("a name shrinks just enough, never below its floor; its tag a gap after it", function()
	local n = MenuCardText.name(100, 0, 200, 8, 14, 12)
	eq(n.px, 14, "a name that fits keeps the Chip size")
	eq(n.tagX, 100 + 8, "the tag a gap after it")
	n = MenuCardText.name(140, 30, 160, 8, 14, 12)
	eq(n.px, 12, "shrunk to fit beside the tag")
	truthy(n.fits and n.width <= n.room, "and it fits")
	n = MenuCardText.name(300, 0, 160, 8, 14, 12)
	eq(n.px, 12, "never below the floor")
	eq(n.fits, false, "and still too wide")
	eq(n.width, 160, "cut to the room")
	n = MenuCardText.name(100, 0, 200, 8, 14, 12, true)
	eq(n.px, 12, "a tagged card's name at the floor, though it fits at the Chip size")
	eq(n.width, 100 * 12 / 14, "its width at the floor")
	truthy(n.fits, "and it fits")
	local b = MenuCardText.block(V)
	eq(b.nameRows + b.englishRows, 2, "one row each")
end)

if D.RowActionWidth ~= nil then
	test("the MENU cards: the stepper and PICK (RowActionWidth) inside a card's footer", function()
		truthy(D.RowActionWidth <= cardInnerW + EPS, string.format("%.1f in %.1f", D.RowActionWidth, cardInnerW))
		truthy(measure(V.GiftPickText, "Chip") + 2 * chipPad <= D.RowActionWidth + EPS, "PICK in its action")
	end)
else
	skip("the MENU cards' stepper and PICK", "Kit.Display.RowActionWidth is not in this Kit (b5's names)")
end

if D.RowActionWidth ~= nil and D.IconRegular ~= nil then
	test("the gift rows: the icon, a table's name over its seated count, and SEND, a gap apart", function()
		local actionW, iconW = D.RowActionWidth, D.IconRegular
		inChip(measure(V.GiftToText, "Chip"), actionW, "a table's SEND")
		local textX = iconW + gap
		local textW = L.rowW - textX - actionW - gap
		apart(0, iconW, textX, textX + textW, gap, "the icon and the words")
		apart(textX, textX + textW, L.rowW - actionW, L.rowW, gap, "the words and SEND")
		truthy(measure(string.format(V.TableFormat, widest(3, "Chip")), "Chip") <= textW, "a table's name")
		truthy(measure(string.format(V.SeatedFormat, tonumber(widest(2, "Label"))), "Label") <= textW, "its seated count")
		truthy(measure(V.GiftSentStatus, "Label") <= actionW, "SENT in the action's column")
		for _, item in MenuData.items do
			truthy(measure(item.name, "Chip") <= textW + EPS, item.name .. " on the sent gift's row")
		end
		truthy(measure(string.format(V.GiftSentToFormat, string.format(V.TableFormat, widest(3, "Label"))), "Label")
			<= textW, "TO TABLE on the sent gift's row")
		truthy(iconW <= V.RowHeight, "the icon inside the row")
	end)
else
	skip("the gift rows", "Kit.Display.RowActionWidth is not in this Kit (b5's names)")
end

test("the list's notes: one row each", function()
	for _, words in { V.GiftNoTables, V.NoItems } do
		truthy(measure(words, "Label") <= L.rowW, words .. " in the list")
	end
end)

-- ---------------------------------------------------------------- the order bar and YOUR ORDERS
test("the order bar (OrderBarRules): YOU and TABLE at their widest in their columns; ORDER, CHECK and JOIN in theirs", function()
	local B = OrderBarRules.layout(V)
	eq(L.bar(false), B.height, "the panel's bar section is the bar's height")
	local you = string.format(V.OpenPlayerFormat, V.MaxOpenPerPlayer, V.MaxOpenPerPlayer)
	local three = tonumber(widest(3, "Label"))
	for _, text in { you, string.format(V.OpenTableFormat, three, three) } do
		truthy(measure(text, "Label") <= B.columnW + EPS, string.format("%s (%.1f) in %.1f", text, measure(text,
			"Label"), B.columnW))
	end
	for _, words in { string.format(V.OrderItemsFormat, V.MaxPerOrder), V.HeldWordPlayerFull, V.HeldWordTableFull } do
		inChip(measure(words, "Chip"), B.innerW, words)
	end
	inChip(measure(V.CheckText, "Chip"), B.halfW, "CHECK")
	inChip(measure(V.JoinText, "Chip"), B.halfW, "JOIN")
end)

test("REQUEST GRILL's row: its three words across the bar, and the bar and the panel grow by that row", function()
	local B, G = OrderBarRules.layout(V), OrderBarRules.layout(V, false, true)
	for _, words in { V.GrillText, V.GrillAskedText, V.GrillOrderFirstText } do
		inChip(measure(words, "Chip"), G.innerW, words)
	end
	eq(G.buttonsH, B.buttonsH + V.RowGap + V.ChipHeight, "ORDER, CHECK and JOIN, RowGap, REQUEST GRILL")
	eq(G.height, B.height + V.RowGap + V.ChipHeight, "the bar")
	eq(L.bar(false, true), G.height, "the panel's bar section with the row")
	eq(L.fixed(40, 2, false, true), L.fixed(40, 2, false) + V.RowGap + V.ChipHeight, "the panel's fixed height")
	local plain = MenuLayout.fit(L, V, V.ChipColumns, 10000, false)
	local grill = MenuLayout.fit(L, V, V.ChipColumns, 10000, false, true)
	eq(grill.contentH, plain.contentH + V.RowGap + V.ChipHeight, "a tall screen: the same list, the row added")
end)

test("an open order's line: its first item, then +N MORE for its other kinds", function()
	eq(MenuLayout.orderLine(V, {}), "", "no items")
	local one = { count = 2, name = "SOJU" }
	eq(MenuLayout.orderLine(V, { one }), string.format(V.OrderLineFormat, 2, "SOJU"), "one kind")
	eq(MenuLayout.orderLine(V, { one, one, one }), string.format(V.OrderLineFormat, 2, "SOJU") .. V.OrderLineSeparator
		.. string.format(V.MoreFormat, 2), "three kinds")
end)

test("YOUR ORDERS: the heading, the words and the state one row each, the state RowGap from the words", function()
	truthy(measure(V.OrdersHeading, "Label") <= L.innerW, "the heading")
	truthy(measure(V.NoOrders, "Label") <= L.rowW, "NO OPEN ORDERS")
	local states = {}
	for _, state in string.split(V.States, ",") do
		if state ~= V.StepState then
			table.insert(states, V["State" .. state])
		end
	end
	for _, step in string.split(V.Steps, ",") do
		table.insert(states, V["Step" .. step])
	end
	table.insert(states, V.CheckTotal)
	for _, word in states do
		truthy(measure(word, "Label") <= L.stateW + EPS, word .. " in the state's column")
	end
	local wordsW = L.rowW - L.stateW - gap
	truthy(measure(V.CheckThanks, "Label") <= wordsW, "THANK YOU in the words' column")
	-- the longest first item at MaxPerItem, and +9 MORE: one row of Chip text beside the state
	local longest = ""
	for _, item in MenuData.items do
		if measure(item.name, "Label") > measure(longest, "Label") then
			longest = item.name
		end
	end
	local more = tonumber(widest(1, "Label")) :: number
	local line = string.format(V.OrderLineFormat, V.MaxPerItem, longest) .. V.OrderLineSeparator
		.. string.format(V.MoreFormat, more)
	truthy(measure(line, "Chip") <= wordsW + EPS, string.format("%s (%.1f) in the words' %.1f", line,
		measure(line, "Chip"), wordsW))
	apart(0, wordsW, L.rowW - L.stateW, L.rowW, gap, "the words and the state")
	eq(L.orders(V.OrdersLines), V.LabelHeight + gap + V.OrdersHeight, "the heading over OrdersLines whole rows")
	-- the spec's row anatomy (panel 10): the row's -ChipPaddingX margins keep its words on the panel's text edge; the
	-- scroller reaches ChipPaddingX past the orders box each side, so the whole row, lit or not, stays inside it (the
	-- Play check found a row 2 ChipPaddingX wider than the scroller's content, its state cut at the right)
	local R = L.orderRow
	eq(R.inset, chipPad, "the row's margin and padding: ChipPaddingX")
	eq(R.scrollX, -chipPad, "the scroller ChipPaddingX left of the box")
	eq(R.scrollW, L.innerW + 2 * chipPad, "and as far past its right")
	eq(R.scrollX + R.padLeft, 0, "its content starts on the text edge")
	eq(R.scrollX + R.scrollW - R.padRight, L.rowW, "and ends rowW along, the RowGap lane at its right")
	eq(R.rowW, L.rowW + 2 * chipPad, "the row: the content and its two margins")
	within(R.rowX, R.rowX + R.rowW, R.scrollX, R.scrollX + R.scrollW, 0, "the row inside the scroller")
	truthy(R.rowX + R.rowW <= R.scrollX + R.scrollW - gap + EPS, "the row clear of the scroll bar's RowGap lane")
	eq(R.rowX + R.inset, 0, "the row's text on the panel's text edge")
	eq(R.wordsX, 0, "the words on the text edge")
	within(R.stateX, R.stateX + L.stateW, 0, L.rowW, 0, "the state inside the content")
	within(R.stateX, R.stateX + L.stateW, R.rowX, R.rowX + R.rowW, chipPad, "the state ChipPaddingX inside the row")
	apart(R.wordsX, R.wordsX + R.wordsW, R.stateX, R.stateX + L.stateW, gap, "the row's words and its state")
	truthy(measure(line, "Chip") <= R.wordsW + EPS, string.format("%s (%.1f) in the row's words %.1f", line,
		measure(line, "Chip"), R.wordsW))
	truthy(measure(V.CheckThanks, "Label") <= R.wordsW, "THANK YOU in the row's words")
	eq(L.window(1), V.OrderRowHeight, "one scrolling line")
end)

-- ---------------------------------------------------------------- the world text
-- A world display's words (Kit.Food.Models) in studs: their width at LabelTextSize times the display's Px (studs a
-- spacing px), the estimate's face standing in for the house sign type (Kit.Detail.SIGN_FONT, Gotham Medium)
local M = Kit.Food.Models

test("the tablet's note: each line one row, Margin inside the screen, the lines Gap apart", function()
	local n, t = M.TabletNote, M.Tablet
	local screenW, screenH = t.W - 2 * t.Bezel, t.D - 2 * t.Bezel
	eq(n.Px, n.Line / D.LabelTextSize, "Px: the spacing system at the note's text size")
	eq(n.Margin, D.PanelPadding * n.Px, "the margin: PanelPadding")
	eq(n.Gap, D.RowGap * n.Px, "the gap: RowGap")
	truthy(n.Line <= n.Row, "a line's text inside its row")
	truthy(n.Lines * n.Row + (n.Lines - 1) * n.Gap + 2 * n.Margin <= screenH + EPS, "the lines inside the screen's height")
	for _, words in { V.TabletOnItsWay, V.CheckThanks, V.CheckTotal } do
		local w = measure(words, "Label") / D.LabelTextSize * n.Line
		truthy(w <= screenW - 2 * n.Margin + EPS, string.format("%s (%.3f studs) in the screen's %.3f less its margins",
			words, w, screenW))
	end
	print(string.format("      screen %.2f x %.2f studs, margin %.3f, row %.3f, gap %.3f", screenW, screenH, n.Margin,
		n.Row, n.Gap))
end)

test("the gift card: FROM over a 20-character name, each one row, Gap apart, Margin inside a face", function()
	local g = M.GiftCard
	local face = math.sqrt(g.H * g.H + (g.Base / 2) ^ 2)
	eq(g.Margin, D.PanelPadding * g.Px, "the margin: PanelPadding")
	eq(g.Gap, D.RowGap * g.Px, "the gap: RowGap")
	truthy(g.Text <= g.Row and 2 * g.Row + g.Gap + 2 * g.Margin <= face + EPS, "the rows and margins inside a face")
	truthy(g.Margin >= g.Trim.H, "the rows clear of the brass strip")
	local room = g.W - 2 * g.Margin
	local function studs(words: string): number
		return measure(words, "Label") / D.LabelTextSize * g.Text
	end
	truthy(studs(g.From) <= room + EPS, "FROM at full size")
	-- the kitchen's card (TEAM): its heading is capitals and one row; wider than the face it is set smaller, as a name is
	truthy(g.KitchenFrom == string.upper(g.KitchenFrom) and not string.find(g.KitchenFrom, "\u{B7}"), "the heading's words")
	print(string.format("      %s %.3f studs in the face's %.3f less margins: set at %.0f%%", g.KitchenFrom, studs(g.KitchenFrom),
		room, 100 * math.min(1, room / studs(g.KitchenFrom))))
	-- the longest Roblox display name, 20 characters, in letters of every width (the alphabet's first 20), at full size
	local name = string.sub("ABCDEFGHIJKLMNOPQRSTUVWXYZ", 1, 20)
	truthy(studs(name) <= room + EPS, string.format("%s (%.3f studs) in the face's %.3f less margins", name,
		studs(name), room))
	-- only past that a name is set smaller, one row: twenty of the widest letter
	local widestName = string.rep("W", 20)
	print(string.format("      a face %.3f wide less margins: %s %.3f at full size; %s set at %.0f%%", room, name,
		studs(name), widestName, 100 * math.min(1, room / studs(widestName))))
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed, %d skipped", passed, #failed, #skipped))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
