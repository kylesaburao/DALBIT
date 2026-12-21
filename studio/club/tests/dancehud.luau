--!strict
-- Offline tests for the DANCE HUD's pure modules: DanceHudNames (studio/club/client/DanceHudNames.luau: its attribute
-- names against the real Kit), DanceHudLayout (the geometry) and DanceHudRules (the rules; its chip states against the
-- shared studio/player/client/HudNames.luau, pure Luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/dancehud.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim (beside this test) loads Kit behind those stubs.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The geometry's
-- answers are hand-worked from the test's own numbers, not Kit's, so a Kit tune doesn't move them.
-- Not covered: the runtime modules (DanceHudConfig, DanceHudVenue, DanceHudWidgets, DanceHudSlider, DanceHudView,
-- DanceHudDance, DanceHudLook; DanceHudControls is unused) and DanceHud's wiring, which need the place.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local N = require("../client/DanceHudNames")
local Layout = require("../client/DanceHudLayout")
local Rules = require("../client/DanceHudRules")
local HudNames = require("../../player/client/HudNames")
local Overlap = require("../../player/client/HudOverlapRules")
local EdgeSlot = require("../../player/client/EdgeSlot")
local SettingsRules = require("../../player/client/SettingsRules")

-- a names table of DanceHudNames: each name keyed by itself
type NameTable = { [string]: string }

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

test("dance header and selected track keep readable violet on glass and ink", function()
	local tint = require("../client/DanceHudSheet").Tint
	local club = Kit.ClubLife.Client
	local function channel(v: number): number
		return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
	end
	local function light(c: { [string]: number }): number
		return 0.2126 * channel(c.R) + 0.7152 * channel(c.G) + 0.0722 * channel(c.B)
	end
	local function mix(ratio: number): { [string]: number }
		local c: { [string]: number } = {}
		for _, key in { "R", "G", "B" } do
			c[key] = club.AccentColor[key] * (1 - ratio) + club.LedColor[key] * ratio
		end
		return c
	end
	local header, ring = mix(tint.Accent), mix(tint.Ring)
	local ground = math.max(light(Kit.Display.ScreenGlass), light(Kit.Display.InvertInk))
	assert((light(header) + 0.05) / (ground + 0.05) >= 4.5, "accent contrast")
	assert(header.B > header.R and header.R > header.G, "violet heading")
	assert(light(header) > light(ring) and ring.B > ring.R and ring.R > ring.G, "subordinate violet ring")
end)
local function eq(a: any, b: any, what: string)
	assert(a == b, what .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
end

local function near(a: number, b: number, what: string)
	assert(math.abs(a - b) < 1e-9, what .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
end

-- every name keyed by itself and present in the Kit table that owns it
local function owned(names: any, owner: { [string]: any }, ownerName: string)
	assert(table.isfrozen(names), ownerName .. "'s names are frozen")
	for key, name in names do
		eq(name, key, ownerName .. " name " .. key)
		assert(owner[name] ~= nil, ownerName .. " has no " .. name)
	end
end

test("names: Config are Kit.ClubLife.Client's keys", function()
	owned(N.Config, Kit.ClubLife.Client, "Kit.ClubLife.Client")
end)

test("names: Display are Kit.Display's keys", function()
	owned(N.Display, Kit.Display, "Kit.Display")
end)

test("names: Emotes are Kit.Emotes' keys", function()
	owned(N.Emotes, Kit.Emotes, "Kit.Emotes")
end)

test("names: HudText's roles and sizes are Kit.Display's", function()
	local roles = string.split(Kit.Display.TextRoles, ",")
	for _, role in N.Role :: NameTable do
		assert(table.find(roles, role) ~= nil, "Kit.Display.TextRoles has no " .. role)
	end
	for _, size in N.Size :: NameTable do
		assert(Kit.Display[size .. "TextSize"] ~= nil, "Kit.Display has no " .. size .. "TextSize")
	end
end)

test("names: every table is frozen", function()
	assert(table.isfrozen(N), "DanceHudNames is frozen")
	for key: string, value: NameTable | string in pairs(N) do
		if type(value) == "table" then
			assert(table.isfrozen(value), key .. " is frozen")
		end
	end
end)

local club = {
	clubMin = Layout.point(0, 0, 0),
	clubMax = Layout.point(10, 5, 10),
	vestMin = Layout.point(0, 0, 0),
	vestMax = Layout.point(2, 5, 2),
}

test("layout: inBox includes its edges", function()
	eq(Layout.inBox(10, 5, 10, club.clubMin, club.clubMax), true, "the far corner")
	eq(Layout.inBox(0, 0, 0, club.clubMin, club.clubMax), true, "the near corner")
	eq(Layout.inBox(10.1, 5, 10, club.clubMin, club.clubMax), false, "just past X")
	eq(Layout.inBox(5, -0.1, 5, club.clubMin, club.clubMax), false, "just under Y")
end)

test("layout: inClub leaves out the vestibule", function()
	eq(Layout.inClub(5, 1, 5, club), true, "the floor")
	eq(Layout.inClub(1, 1, 1, club), false, "the vestibule")
	eq(Layout.inClub(11, 1, 5, club), false, "outside")
end)

test("layout: a 400 px panel's content and columns", function()
	-- 400 less a 2 px edge each side, 20 padding each side and an 8 px gutter: 348 (the spec's measured content)
	local content = Layout.contentWidth(400, 2, 20, 8)
	eq(content, 348, "content")
	eq(Layout.columnWidth(content, 2, 8), 170, "two columns 8 apart")
	-- the scrollbar: 2 wide, 16 right of the content, in the 28 right padding: the body ends 10 in
	eq(Layout.scrollBarInset(28, 16, 2), 10, "the body's inset")
end)

test("layout: flow fills rows with the singles, then each span on a fresh row", function()
	local places, rows = Layout.flow({ false, false, false, false, true, true }, 2)
	eq(rows, 4, "two rows of pairs, two shop rows")
	eq(places[4].row, 2, "the fourth cell's row")
	eq(places[4].col, 2, "the fourth cell's column")
	eq(places[5].row, 3, "the first shop row")
	eq(places[5].span, 2, "spans both columns")
	eq(places[6].row, 4, "the second shop row")
	local mixed, mixedRows = Layout.flow({ false, true, false }, 2)
	eq(mixedRows, 2, "the singles share a row, the span after them")
	eq(mixed[3].row, 1, "the single after the span moves up beside the first")
	eq(mixed[3].col, 2, "in the second column")
	eq(mixed[2].row, 2, "the span on the row after the singles")
	eq(mixed[2].col, 1, "from the first column")
	local _, none = Layout.flow({}, 2)
	eq(none, 0, "no entries, no rows")
end)

test("layout: flow with an odd count of singles leaves one gap, after the last single", function()
	-- three singles and two spans, interleaved: the singles fill rows 1 and 2 (row 2 half), the spans take rows 3, 4
	local spans = { false, true, false, true, false }
	local places, rows = Layout.flow(spans, 2)
	eq(rows, 4, "two rows of singles, two shop rows")
	eq(places[1].row, 1, "first single")
	eq(places[1].col, 1, "first single's column")
	eq(places[3].row, 1, "second single beside it")
	eq(places[3].col, 2, "second single's column")
	eq(places[5].row, 2, "third single on the next row")
	eq(places[5].col, 1, "third single's column: its partner cell is the one gap")
	eq(places[2].row, 3, "first span on a fresh row after the singles")
	eq(places[4].row, 4, "second span on the row after it")
	-- every row before the spans is full except the last single's, and no single sits after a span
	local taken: { [number]: number } = {}
	for i, place in places do
		taken[place.row] = (taken[place.row] or 0) + place.span
		if not spans[i] then
			assert(place.row < places[2].row, "a single after a span")
		else
			eq(place.col, 1, "a span starts its row")
			eq(place.span, 2, "a span fills its row")
		end
	end
	eq(taken[1], 2, "row 1 full")
	eq(taken[2], 1, "row 2: the last single and its one gap")
	eq(taken[3], 2, "row 3 full")
	eq(taken[4], 2, "row 4 full")
end)

test("layout: cellBox insets by the ring; gridHeight", function()
	local x, y, w, h = Layout.cellBox({ row = 2, col = 2, span = 1 }, 170, 36, 8, 2)
	eq(x, 180, "x: one column and a gap, plus the ring")
	eq(y, 46, "y: one row and a gap, plus the ring")
	eq(w, 166, "w: less the ring each side")
	eq(h, 32, "h: less the ring each side")
	local _, _, spanW = Layout.cellBox({ row = 1, col = 1, span = 2 }, 170, 36, 8, 2)
	eq(spanW, 344, "a spanning row: both columns and the gap, less the ring")
	eq(Layout.gridHeight(3, 36, 8), 124, "three rows")
	eq(Layout.gridHeight(0, 36, 8), 0, "no rows")
end)

test("layout: ticks run min to max in steps", function()
	local speed = Layout.ticks(0.5, 2, 0.5)
	eq(#speed, 4, "four speed labels")
	near(speed[4], 2, "the last is max")
	local shake = Layout.ticks(0, 2, 1)
	eq(#shake, 3, "three shake labels")
	eq(#Layout.ticks(0, 2, 0.1), 21, "float steps keep the last")
end)

test("layout: scale clamps", function()
	eq(Layout.scale(540, 1080, 0.75, 1.5), 0.75, "the floor")
	eq(Layout.scale(2160, 1080, 0.75, 1.5), 1.5, "the ceiling")
	eq(Layout.scale(1080, 1080, 0.75, 1.5), 1, "the reference")
end)

test("layout: bodyHeight is the content or the room under the head", function()
	-- room: 600 - 2 * (10 + 1) = 578; under a head of 200: 378
	eq(Layout.bodyHeight(600, 10, 1, 200, 100, 8), 108, "the content and its padding")
	eq(Layout.bodyHeight(600, 10, 1, 200, 500, 8), 378, "the room")
	eq(Layout.bodyHeight(600, 10, 1, 700, 500, 8), 0, "no room")
end)

test("layout: panelRise keeps the panel inside the margins", function()
	-- reach: 600 / 2 - 10 - 400 / 2 = 90
	eq(Layout.panelRise(600, 10, 400, 50), 50, "inside")
	eq(Layout.panelRise(600, 10, 400, 200), 90, "above")
	eq(Layout.panelRise(600, 10, 400, -200), -90, "below")
	eq(Layout.panelRise(600, 10, 700, 50), 0, "taller than the screen: centred")
end)

-- an open DANCE panel's left edge against the rail's: the screen's discs as the DANCE HUD stands them (a phone's open
-- panel covers the rail, so its disc stands alone: EdgeSlot.standing), in screen px at the HUD scale
test("layout: the rail stays ButtonGap clear of the open DANCE panel", function()
	local D = Kit.Display
	local spacing = {
		ScreenMargin = D.ScreenMargin,
		ButtonSize = D.ButtonSize,
		ButtonGap = D.ButtonGap,
		RowGap = D.RowGap,
		TargetSpacing = D.TargetSpacing,
	}
	local dance = Kit.ClubLife.Client.EdgeName
	local discs = string.split(D.EdgeButtons, ",")
	for _, size in { { 667, 375 }, { 844, 390 }, { 1000, 585 }, { 1280, 600 }, { 1366, 768 }, { 1920, 1080 } } do
		local w, h = size[1], size[2]
		local s = SettingsRules.scale(h, D)
		local phone = EdgeSlot.phone(w, h, D.PhoneShortSide)
		local all = {}
		for _, name in discs do
			all[name] = true
		end
		local shown = EdgeSlot.standing(D.EdgeButtons, dance, all, if phone then dance else nil)
		local slot = assert(EdgeSlot.place(D.EdgeButtons, dance, shown, h, s, spacing, nil, 0))
		local n = 0
		for _, on in shown do
			n += if on then 1 else 0
		end
		local rail = EdgeSlot.extent(n, h, s, spacing, nil, 0)
		local panelRight = Layout.panelInset(slot.inset, slot.size, D.ButtonGap * s, rail)
		assert(
			panelRight - rail >= D.ButtonGap * s - 1e-6,
			`{w}x{h}: the rail's left edge {rail} is within ButtonGap of the panel's right {panelRight}`
		)
	end
end)

-- the panel lays out at max(PanelMinScale, the HUD scale) (the house's floor for a panel's text and targets), its
-- own UIScale the factor over the HUD's
test("layout: panelScale lifts the panel to PanelMinScale and no further", function()
	local D = Kit.Display
	near(Layout.panelScale(D.MinScale, D.PanelMinScale) * D.MinScale, D.PanelMinScale, "a phone's HUD scale")
	near(Layout.panelScale(D.MaxScale, D.PanelMinScale), 1, "a large screen's, as drawn")
	for _, h in { 375, 585, 600, 720, 1080 } do
		local s = SettingsRules.scale(h, D)
		local text = D.LabelTextSize * s * Layout.panelScale(s, D.PanelMinScale)
		assert(text >= D.LabelTextSize - 1e-6, `{h}: label text draws {text} px, under LabelTextSize`)
	end
end)

-- the move list always has height: at every screen size of the matrix the list gets at least MinListRows rows of its
-- grid, the head's controls scroll with it where they would crowd it out, and the stack (tabs, dock, list) stays inside
-- the screen's margins
test("layout: fit gives the list MinListRows at every screen size", function()
	local D, C = Kit.Display, Kit.ClubLife.Client
	local rows = C.MinListRows
	assert(rows >= 2, "the list keeps at least two rows")
	local pads = D.SectionGap + D.PanelPadding
	local minBody = Layout.gridHeight(rows, D.ChipHeight, D.RowGap) + pads
	-- the head's worst case: the tab track, then the dock: RANDOM row, THROW, both sliders (ticks) and the rule
	local tabsH = D.PanelPadding + D.TabHeight + 2 * D.TrackPadding
	local slider = 2 * D.LabelHeight + D.SliderHitHeight
	local dockH = 2 * D.ChipHeight + 2 * slider + D.RingWidth + 4 * D.SectionGap
	local gridsH = Layout.gridHeight(12, D.ChipHeight, D.RowGap) -- a long tab: the list is taller than the room
	local sizes = { { 1280, 600 }, { 1366, 768 }, { 1920, 1080 }, { 1024, 768 }, { 844, 390 }, { 667, 375 } }
	local scrolls = 0
	for _, size in sizes do
		local h = size[2]
		local s = SettingsRules.scale(h, D)
		local screenH = h / math.max(D.PanelMinScale, s) -- the screen in the panel's units
		local docked, body =
			Layout.fit(screenH, D.ScreenMargin, D.RingWidth, tabsH, dockH, D.SectionGap, gridsH, pads, minBody)
		assert(body >= minBody - 1e-6, `{size[1]}x{h}: the list is {body}, under {minBody}`)
		local stack = tabsH + body + (if docked then D.SectionGap + dockH else 0)
		assert(
			stack <= screenH - 2 * (D.ScreenMargin + D.RingWidth) + 1e-6,
			`{size[1]}x{h}: the panel leaves the screen`
		)
		if not docked then
			scrolls += 1
		end
	end
	assert(scrolls >= 1, "a short screen moves the controls into the list")
	-- no two visible boxes overlap, and each stays on the screen: the stack's boxes (the dock's in the head or past the
	-- list's end) and the slider rows' title and readout boxes, hand-set widths
	for _, size in sizes do
		local h = size[2]
		local s = SettingsRules.scale(h, D)
		local screenH = h / math.max(D.PanelMinScale, s)
		local docked, body =
			Layout.fit(screenH, D.ScreenMargin, D.RingWidth, tabsH, dockH, D.SectionGap, gridsH, pads, minBody)
		local contentW = Layout.contentWidth(C.PanelWidth, C.BorderThickness, D.PanelPadding, C.ScrollGutter)
		local boxes: { Overlap.Rect } = {}
		local y = D.ScreenMargin
		local function add(h2: number)
			table.insert(boxes, { x = 0, y = y, w = contentW, h = h2 })
			y += h2 + D.SectionGap
		end
		add(tabsH)
		if docked then
			add(dockH)
		end
		add(math.min(body, screenH)) -- the list's window
		-- a slider row's title at the left, its readout at the right, each as wide as its words
		local titleW, readoutW = 8 * D.Unit, 6 * D.Unit
		local leaves: { Overlap.Leaf } = {}
		for _, box in boxes do
			table.insert(leaves, { path = "box", box = box, pane = 1 })
		end
		table.insert(leaves, { path = "title", box = { x = 0, y = 0, w = titleW, h = D.LabelHeight }, pane = 1 })
		table.insert(
			leaves,
			{ path = "readout", box = { x = contentW - readoutW, y = 0, w = readoutW, h = D.LabelHeight }, pane = 1 }
		)
		local faults = Overlap.check(leaves, { { path = "screen", box = { x = 0, y = 0, w = contentW, h = screenH } } })
		eq(#faults, 0, `{size[1]}x{h}: the panel's boxes overlap or leave the screen`)
	end
	local docked = Layout.fit(1000, D.ScreenMargin, D.RingWidth, tabsH, dockH, D.SectionGap, gridsH, pads, minBody)
	eq(docked, true, "a tall screen keeps the controls in the head")
	-- a short list is its own height; the controls scroll with it only when it must
	local _, short = Layout.fit(1000, D.ScreenMargin, D.RingWidth, tabsH, dockH, D.SectionGap, 40, pads, minBody)
	eq(short, 40 + pads, "a list shorter than the room")
end)

test("layout: valueAt snaps to the step within min..max", function()
	near(Layout.valueAt(0.5, 0, 2, nil), 1, "smooth")
	near(Layout.valueAt(0.3, 0, 2, 0.25), 0.5, "0.6 snaps to 0.5")
	near(Layout.valueAt(0.33, 0, 2, 0.25), 0.75, "0.66 snaps to 0.75")
	near(Layout.valueAt(1, 0, 2, 0.75), 2, "the last step past max clamps")
	near(Layout.fractionOf(1.5, 0.5, 2.5), 0.5, "fractionOf")
end)

test("layout: fractions and sameList", function()
	local at = Layout.fractions({ 0.5, 1, 2 }, 0.5, 2)
	eq(#at, 3, "one place per value")
	near(at[1], 0, "min at the left")
	near(at[2], 1 / 3, "1X a third along")
	near(at[3], 1, "max at the right")
	eq(Layout.sameList({ 1, 2 }, { 1, 2 }), true, "equal lists")
	eq(Layout.sameList({ 1, 2 }, { 1, 3 }), false, "an entry differs")
	eq(Layout.sameList({ 1 }, { 1, 2 }), false, "lengths differ")
	eq(Layout.sameList(nil, {}), true, "nil is empty")
	eq(Layout.sameList(nil, { 1 }), false, "nil against notches")
end)

test("rules: chipState's three states, named as HudNames.State's", function()
	local states = Rules.ChipState
	eq(Rules.chipState(true, true), states.Lit, "active: lit")
	eq(Rules.chipState(false, true), states.Rest, "resting")
	eq(Rules.chipState(false, false), states.Unavailable, "unavailable")
	eq(Rules.chipState(true, false), states.Unavailable, "unavailable wins over active")
	assert(table.isfrozen(states), "ChipState is frozen")
	local count = 0
	for key, name in states do
		count += 1
		eq(HudNames.State[key], name, "HudNames.State." .. key)
	end
	local shared = 0
	for _ in HudNames.State do
		shared += 1
	end
	eq(count, shared, "one ChipState per HudNames.State")
end)

local function slice(name: string, fields: { [string]: any }?): Rules.Slice
	local s: any = { name = name, dance = false, loop = true }
	for k, v in fields or {} do
		s[k] = v
	end
	return s
end

local solo = slice("Solo", { key = "Solo", id = 1, dance = true })
local other = slice("Other", { key = "Other", id = 2, dance = true })
local pair = slice("Pair", { key = "PairA", id = 3, pair = "PairB", pairId = 4, dance = true })
local default = slice("Dance", { emote = "dance" })
local shop = slice("Shop", { key = "Shop", id = 5, dance = true, item = "shop1", price = 300 })

test("rules: randomPool is every solo anim dance", function()
	local pool = Rules.randomPool({ solo, pair, default, shop, other })
	eq(#pool, 3, "three solo anim dances")
	eq(pool[1], solo, "first")
	eq(pool[2], shop, "second")
	eq(pool[3], other, "third")
end)

test("rules: choices and others", function()
	local pool = { solo, shop, other }
	local choices = Rules.choices(pool, function(s: Rules.Slice): boolean
		return s.item == nil
	end)
	eq(#choices, 2, "the shop dance left out")
	local rest = Rules.others(choices, solo)
	eq(#rest, 1, "the playing one left out")
	eq(rest[1], other, "the other")
	eq(#Rules.others(choices, nil), 2, "nothing playing")
end)

test("rules: tabOf finds the playing dance's tab", function()
	local tabs = {
		{ group = { key = "A", name = "A" }, slices = { solo, default } },
		{ group = { key = "B", name = "B" }, slices = { pair } },
	}
	eq(Rules.tabOf(tabs, pair), 2, "the pair's tab")
	eq(Rules.tabOf(tabs, default), 1, "the default's tab")
	eq(Rules.tabOf(tabs, nil), nil, "nothing playing")
	eq(Rules.tabOf(tabs, other), nil, "on no tab")
end)

test("rules: nameOf", function()
	eq(Rules.nameOf(pair, true), "PairB", "the partner half")
	eq(Rules.nameOf(pair, false), "PairA", "the first half")
	eq(Rules.nameOf(default, false), "dance", "a default dance's emote")
end)

test("rules: switchFix", function()
	eq(Rules.switchFix(true, false), false, "shown on, real off: reset to off")
	eq(Rules.switchFix(false, true), true, "shown off, real on: reset to on")
	eq(Rules.switchFix(true, true), nil, "match")
	eq(Rules.switchFix(false, false), nil, "match off")
end)

test("rules: isActive", function()
	eq(Rules.isActive(false, false, false), false, "at rest")
	eq(Rules.isActive(true, false, false), true, "panel open")
	eq(Rules.isActive(false, true, false), true, "dancing")
	eq(Rules.isActive(false, false, true), true, "sticks on")
end)

test("rules: breathLevel, from the halo's GlowMin at no swell to full at full swell", function()
	local glowMin = 0.25
	near(Rules.breathLevel(glowMin, 0) :: number, glowMin, "no swell: GlowMin")
	near(Rules.breathLevel(glowMin, 1) :: number, 1, "full swell: full")
	near(Rules.breathLevel(glowMin, 0.5) :: number, 0.625, "half swell: halfway from GlowMin to full")
	near(Rules.breathLevel(glowMin, 2) :: number, 1, "a swell past full holds at full")
	eq(Rules.breathLevel(nil, 0.5), nil, "no GlowMin: no breath")
	eq(Rules.breathLevel(glowMin, nil), nil, "no swell: no breath")
end)

test("rules: timesText", function()
	eq(Rules.timesText(0, 2, "X"), "0X", "zero")
	eq(Rules.timesText(1, 2, "X"), "1X", "one")
	eq(Rules.timesText(1.5, 2, "X"), "1.5X", "one and a half")
	eq(Rules.timesText(2, 2, "X"), "2X", "two")
	eq(Rules.timesText(0.1 * 8, 2, "X"), "0.8X", "a float step")
	eq(Rules.timesText(0.25, 2, "X"), "0.25X", "a hundredth")
	eq(Rules.timesText(1.234, 2, "X"), "1.23X", "rounded to the hundredth")
	eq(Rules.timesText(-0.001, 2, "X"), "0X", "no negative zero")
	eq(Rules.timesText(10, 2, "X"), "10X", "a whole number keeps its zero")
	assert(string.find(Rules.timesText(1.5, 2, N.Word.Times), "\u{00D7}") == nil, "no multiplication sign")
	eq(N.Word.Times, "X", "a plain capital X")
end)

test("rules: percentText, the shake's readout as a whole percent", function()
	eq(Rules.percentText(0, "%"), "0%", "off")
	eq(Rules.percentText(0.4, "%"), "40%", "the spec's 40%")
	eq(Rules.percentText(1, "%"), "100%", "the tuned shake")
	eq(Rules.percentText(2, "%"), "200%", "twice the tuned shake")
	eq(Rules.percentText(0.1 * 7, "%"), "70%", "a float step")
	eq(Rules.percentText(-0.001, "%"), "0%", "no negative zero")
	eq(N.Word.Percent, "%", "a plain percent sign")
	-- every value the shake slider stops at reads as a whole percent, no point
	local C = Kit.ClubLife.Client
	local count = math.round((C.ShakeSliderMax - C.ShakeSliderMin) / C.ShakeSliderStep)
	for i = 0, count do
		local text = Rules.percentText(C.ShakeSliderMin + i * C.ShakeSliderStep, N.Word.Percent)
		assert(string.match(text, "^%d+%%$") ~= nil, "step " .. i .. " reads " .. text)
	end
end)

test("rules: spans", function()
	eq(Rules.spans(shop, false), true, "a shop dance the player may not use")
	eq(Rules.spans(shop, true), false, "an owned shop dance")
	eq(Rules.spans(solo, false), false, "a free dance")
end)

test("rules: venueRig, the rig of the venue the disc breathes with", function()
	local east, west, unnamed = { venue = "east" }, { venue = "west" }, {}
	local function venueOf(rig: { venue: string? }): string?
		return rig.venue
	end
	eq(Rules.venueRig({ east, west }, "west", venueOf), west, "the venue's")
	eq(Rules.venueRig({ unnamed, east }, "east", venueOf), east, "an unnamed rig passed over")
	eq(Rules.venueRig({ east }, "west", venueOf), nil, "another venue's alone: not streamed in")
	eq(Rules.venueRig({}, "west", venueOf), nil, "none streamed in")
end)

test("rules: showThrow and throwReady", function()
	eq(Rules.showThrow(true, true), true, "in a venue with sticks")
	eq(Rules.showThrow(true, false), false, "no sticks")
	eq(Rules.showThrow(false, true), false, "outside the venues")
	eq(Rules.throwReady(nil, 5, 3), true, "never pressed")
	eq(Rules.throwReady(10, 12, 3), false, "inside the gap")
	eq(Rules.throwReady(10, 13, 3), true, "at the gap")
	eq(Rules.throwReady(10, 11, nil), true, "no gap published")
end)

test("rules: venueAttributes, on the real Kit's venues", function()
	local venues = Kit.ShowVenues
	local eclipse = venues.eclipse.Names.InVenue
	local stadium = venues.hanmadang.Names.InVenue
	eq(eclipse, Kit.ClubLife.Client.InClubAttribute, "ECLIPSE's attribute is InClubAttribute")
	eq(eclipse ~= stadium, true, "each venue has its own attribute")
	local inside = Rules.venueAttributes(venues, venues.hanmadang.Id)
	eq(inside[stadium], true, "in the stadium: its attribute")
	eq(inside[eclipse], false, "in the stadium: not ECLIPSE's")
	inside = Rules.venueAttributes(venues, venues.eclipse.Id)
	eq(inside[stadium], false, "in ECLIPSE: not the stadium's")
	eq(inside[eclipse], true, "in ECLIPSE: its attribute")
	inside = Rules.venueAttributes(venues, nil)
	eq(inside[stadium], false, "outside: not the stadium's")
	eq(inside[eclipse], false, "outside: not ECLIPSE's")
	eq(next(Rules.venueAttributes({ bare = {} }, "bare")), nil, "an entry with no names writes nothing")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
