--!strict
-- Offline tests for the HUD's screen-space owner (studio/player/client/HudRegions.luau) on Kit's own values, over the
-- screen-size matrix (studio/player/tests/screen_matrix.luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_regions.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The failures it catches: two
-- shown HUD elements overlapping, or one leaving the safe screen, on any screen with no panel or any panel open, with
-- and without the emergency pill (the bug class of findings 2 and 3: the DJ panel's controls under the jump button);
-- and the one rule's outcomes (a higher claim occludes, a lower one slides on or hides, a kept place holds).
local Kit = require("./kit_arg").load(...)
local EdgeSlot = require("../client/EdgeSlot")
local HudRegions = require("../client/HudRegions")
local SettingsRules = require("../client/SettingsRules")
local MixPanelConfig = require("../../services/ReplicatedStorage/DalbitMix/MixPanelConfig")
local ScreenMatrix = require("./screen_matrix")

type Rect = HudRegions.Rect
type Claim = HudRegions.Claim
type Screen = HudRegions.Screen

local D = Kit.Display
local HOTBAR = Kit.Food.Tools.Hotbar
local MOON = Kit.MoonPanel
local R = HudRegions.Region
local SPACING: HudRegions.Spacing =
	{ ScreenMargin = D.ScreenMargin, ButtonGap = D.ButtonGap, RowGap = D.RowGap, TargetSpacing = D.TargetSpacing }
local DISCS = #string.split(D.EdgeButtons, ",")
-- the discs present while the DJ panel is open: every one but DJ LINE, which goes while the player is on the decks
local _, DECKS_DISCS =
	EdgeSlot.index(D.EdgeButtons, string.split(D.EdgeButtons, ",")[1], { [Kit.DjLine.EdgeName] = false })
local TOOLS = #HOTBAR.Keys

local passed, failed = 0, 0
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

-- ---------------------------------------------------------------- the claims, from Kit

-- the element names (the test's; the glue owns its own)
local N = table.freeze({
	Jump = "Jump",
	Thumbstick = "Thumbstick",
	Run = "Run",
	Rail = "Rail",
	Panel = "Panel",
	Toast = "Toast",
	Goals = "Goals",
	WorkLine = "WorkLine",
	DjCard = "DjCard",
	Pill = "Pill",
	Shift = "Shift",
	ShiftGoal = "ShiftGoal",
	Tipsy = "Tipsy",
	Hotbar = "Hotbar",
})
-- the panels a test opens: none, the hall DJ panel, the MOON panel, a settings-sized panel
local PANEL = table.freeze({ None = "None", Decks = "Decks", Moon = "Moon", Small = "Small" })
local PANELS = { PANEL.None, PANEL.Decks, PANEL.Moon, PANEL.Small }
-- the glue's proposed order, highest first: the emergency pill (item 178.5: it stays above every open panel), the open
-- panel, Roblox's touch controls (an open panel that needs their room hides them, as the DJ LINE panel does on a phone,
-- item 165.4), the rail, the RUN disc, the top stack, the band (lower than the top stack, so the stack leaves the band
-- its row at the top), the corner, the hotbar (lower than the pill, so the pill leaves it its row at the bottom), the
-- left cards
local P = table.freeze({
	Pill = 100,
	Panel = 95,
	Roblox = 90,
	Rail = 70,
	Run = 65,
	Top = 60,
	Band = 58,
	Corner = 55,
	CornerTag = 54,
	Tipsy = 53,
	Hotbar = 50,
	Left = 40,
})

local function scaleOf(h: number): number
	return SettingsRules.scale(h, D)
end

local function screenOf(m: ScreenMatrix.Screen): Screen
	return {
		w = m.w,
		h = m.h,
		scale = scaleOf(m.h),
		touch = m.touch,
		safe = ScreenMatrix.insets(m, D, MOON.TopbarReference),
	}
end

local function claim(region: HudRegions.Region, w: number, h: number, priority: number, at: Rect?): Claim
	return { region = region, size = { w = w, h = h }, priority = priority, visible = true, at = at }
end

-- Roblox's jump button by its small-screen rule, inside the safe screen
local function jumpBox(screen: Screen): Rect
	local safe = screen.safe
	local j = EdgeSlot.jumpRule(screen.w - safe.right, screen.h - safe.bottom, Kit.Player)
	return { x = j.x, y = j.y, w = j.size, h = j.size }
end

-- Roblox's thumbstick area (Kit.Display's ThumbstickWidthShare and ThumbstickHeightShare of the screen inside its safe
-- insets, the boards' "left 40%, lower two thirds")
local function thumbBox(screen: Screen): Rect
	local safe = screen.safe
	local w = (screen.w - safe.left - safe.right) * D.ThumbstickWidthShare
	local h = (screen.h - safe.top - safe.bottom) * D.ThumbstickHeightShare
	return { x = safe.left, y = screen.h - safe.bottom - h, w = w, h = h }
end

-- the rail's box: EdgeSlot's grid of the discs present with `panel` open (DJ LINE goes with the DJ panel), on this
-- screen's GUI height (on touch, over the jump button)
local function railSize(screen: Screen, panel: string): (number, number)
	local s = screen.scale
	local guiH = screen.h - screen.safe.top
	local jumpTop = if screen.touch then jumpBox(screen).y - screen.safe.top else nil
	local discs = if panel == PANEL.Decks then DECKS_DISCS else DISCS
	local grid = EdgeSlot.grid(discs, guiH, s, D, jumpTop)
	local held = math.min(grid.rows, discs)
	local w = EdgeSlot.extent(discs, guiH, s, D, jumpTop) - D.ScreenMargin * s
	return w, held * (D.ButtonSize + grid.gap) * s - grid.gap * s
end

-- the open panel's size: the DJ panel at its Tabs board width (never under scale 1), the MOON panel as wide as the room
-- beside the rail allows up to PanelWidthMax and the area's height, a settings-sized panel two row actions wide
local function panelSize(kind: string, screen: Screen, area: Rect): (number, number)
	local s = screen.scale
	if kind == PANEL.Decks then
		local p = math.max(1, s)
		return math.min(MixPanelConfig.Tabs.Width * p, area.w), math.min(MixPanelConfig.Tabs.Height * p, area.h)
	elseif kind == PANEL.Moon then
		local railW = railSize(screen, kind)
		local room = area.w - railW - D.ButtonGap * s
		return math.min(MOON.PanelWidthMax * s, if room > 0 then room else area.w), area.h
	end
	return math.min(2 * D.RowActionWidth * s, area.w), area.h / 2
end

-- every claim on `screen` with `panel` open and the emergency pill shown or not
local function claimsOf(screen: Screen, panel: string, pill: boolean): { [string]: Claim }
	local s = screen.scale
	local pillScale = math.max(1, s) -- the boards' pills: never under 12 px text or 44 px targets (item 129)
	local area = HudRegions.area(screen, SPACING)
	local railW, railH = railSize(screen, panel)
	local chip = D.ChipHeight * s
	local row = 2 * D.RowActionWidth * s -- a status row about two row actions wide
	local c: { [string]: Claim } = {
		[N.Jump] = claim(R.Touch, 0, 0, P.Roblox, jumpBox(screen)),
		[N.Thumbstick] = claim(R.Touch, 0, 0, P.Roblox, thumbBox(screen)),
		[N.Run] = claim(R.Touch, D.ButtonSize * s, D.ButtonSize * s, P.Run),
		[N.Rail] = claim(R.Rail, railW, railH, P.Rail),
		[N.Toast] = claim(R.Band, row, chip, P.Band),
		[N.Goals] = claim(R.TopStack, row, chip, P.Top),
		[N.WorkLine] = claim(R.TopStack, row, chip, P.Top - 1),
		[N.DjCard] = claim(R.LeftStack, row, 2 * chip, P.Left),
		-- the emergency pill (EmergencyAction board): a ChipHeight row about the call-up's width
		[N.Pill] = claim(R.Action, (2 * D.RowActionWidth + D.ChipHeight) * pillScale, D.ChipHeight * pillScale, P.Pill),
		-- the shift pill (ShiftPill board): about its rank-dropped width (it drops words rather than move), never wider
		-- than the area, and its goal tag in a kept row above it
		[N.Shift] = claim(
			R.Corner,
			math.min((2 * D.RowActionWidth + D.ChipHeight) * pillScale, area.w),
			D.ChipHeight * pillScale,
			P.Corner
		),
		[N.ShiftGoal] = claim(R.Corner, row, D.TagHeight * pillScale, P.CornerTag),
		[N.Tipsy] = claim(R.Corner, D.ButtonSize * s, D.ButtonSize * s, P.Tipsy),
		[N.Hotbar] = claim(
			R.Hotbar,
			math.min(TOOLS * HOTBAR.Slot + (TOOLS - 1) * HOTBAR.Gap, area.w / s) * s,
			(HOTBAR.Slot + HOTBAR.Gap + HOTBAR.NameHeight) * s,
			P.Hotbar
		),
	}
	c[N.Toast].keep = true
	c[N.ShiftGoal].keep = true
	c[N.Pill].visible = pill
	if panel ~= PANEL.None then
		local w, h = panelSize(panel, screen, area)
		c[N.Panel] = claim(R.Panel, w, h, P.Panel)
	end
	return c
end

local function pinned(c: Claim): boolean
	return c.at ~= nil
end

local function safeArea(screen: Screen): Rect
	local safe = screen.safe
	return { x = safe.left, y = safe.top, w = screen.w - safe.left - safe.right, h = screen.h - safe.top - safe.bottom }
end

local function show(r: Rect): string
	return string.format("(%.1f, %.1f, %.1f, %.1f)", r.x, r.y, r.w, r.h)
end

local function bottomOf(r: Rect): number
	return r.y + r.h
end

-- ---------------------------------------------------------------- the matrix

test("no two shown elements overlap, and each stays inside the safe screen, on every screen and panel", function()
	local cases = 0
	for _, m in ScreenMatrix.Screens do
		local screen = screenOf(m)
		local area, safe = HudRegions.area(screen, SPACING), safeArea(screen)
		for _, panel in PANELS do
			for _, pill in { true, false } do
				local claims = claimsOf(screen, panel, pill)
				local out = HudRegions.solve(screen, claims, SPACING)
				local where = `{m.name} panel {panel} pill {pill}`
				local names = {}
				for name, r in out do
					table.insert(names, name)
					expect(HudRegions.inside(r, safe), `{where}: {name} {show(r)} leaves the safe screen`)
					if not pinned(claims[name]) then
						expect(HudRegions.inside(r, area), `{where}: {name} {show(r)} leaves the area`)
					end
				end
				for i, a in names do
					for j = i + 1, #names do
						local b = names[j]
						local overlap = HudRegions.overlaps(out[a], out[b], 0)
						expect(not overlap, `{where}: {a} {show(out[a])} overlaps {b} {show(out[b])}`)
					end
				end
				cases += 1
			end
		end
	end
	print(`      {cases} cases`)
end)

test("an open panel shows on every screen", function()
	for _, m in ScreenMatrix.Screens do
		local screen = screenOf(m)
		for _, panel in { PANEL.Decks, PANEL.Moon, PANEL.Small } do
			local out = HudRegions.solve(screen, claimsOf(screen, panel, false), SPACING)
			expect(out[N.Panel] ~= nil, `{m.name}: the {panel} panel hides`)
		end
	end
end)

-- the screens the EmergencyAction and ShiftPill boards draw (the 640x360 phone and the portrait phone are past them:
-- there the pills may hide)
local BOARD_SCREENS = table.freeze({
	["1920x1080"] = true,
	["1366x768"] = true,
	["1280x720"] = true,
	["1280x600"] = true,
	["1024x768"] = true,
	["1024x768 touch"] = true,
	["844x390 phone"] = true,
	["667x375 phone"] = true,
})

test("the shift pill and the emergency pill show with no panel open on every board screen", function()
	for _, m in ScreenMatrix.Screens do
		local screen = screenOf(m)
		if BOARD_SCREENS[m.name] ~= true then
			continue
		end
		local out = HudRegions.solve(screen, claimsOf(screen, PANEL.None, true), SPACING)
		expect(out[N.Shift] ~= nil, `{m.name}: the shift pill hides`)
		expect(out[N.Pill] ~= nil, `{m.name}: the emergency pill hides`)
	end
end)

-- ---------------------------------------------------------------- today's intent, from the one rule

local function find(name: string): Screen
	for _, m in ScreenMatrix.Screens do
		if m.name == name then
			return screenOf(m)
		end
	end
	error("no screen " .. name)
end
local DESKTOP, PHONE = find("1920x1080"), find("844x390 phone")

test("desktop: the DJ panel stands ButtonGap left of the rail, which stays (item 158)", function()
	local out = HudRegions.solve(DESKTOP, claimsOf(DESKTOP, PANEL.Decks, false), SPACING)
	local panel, rail = out[N.Panel], out[N.Rail]
	expect(panel ~= nil and rail ~= nil, "both show")
	expect(panel.x + panel.w <= rail.x - D.ButtonGap * DESKTOP.scale + 1e-6, "the panel stands clear of the rail")
end)

test("touch tablets: each panel stands clear of the rail, which stays (item 158)", function()
	for _, name in { "1024x768 touch", "1366x1024 touch" } do
		local screen = find(name)
		for _, panel in { PANEL.Decks, PANEL.Moon, PANEL.Small } do
			local out = HudRegions.solve(screen, claimsOf(screen, panel, false), SPACING)
			local p, rail = out[N.Panel], out[N.Rail]
			expect(p ~= nil and rail ~= nil, `{name} {panel}: both show`)
			expect(p.x + p.w <= rail.x - D.ButtonGap * screen.scale + 1e-6, `{name} {panel}: clear of the rail`)
		end
	end
end)

test("phone: the DJ panel, too wide beside the rail, takes its room and the rail hides (item 158)", function()
	local out = HudRegions.solve(PHONE, claimsOf(PHONE, PANEL.Decks, false), SPACING)
	expect(out[N.Panel] ~= nil, "the panel shows")
	expect(out[N.Rail] == nil, "the rail hides")
end)

test("phone: the DJ panel keeps clear of the jump button and the RUN disc yields (finding 2)", function()
	local out = HudRegions.solve(PHONE, claimsOf(PHONE, PANEL.Decks, false), SPACING)
	local panel = out[N.Panel]
	expect(panel ~= nil, "the panel shows")
	for _, name in { N.Jump, N.Run, N.Thumbstick } do
		local r = out[name]
		expect(r == nil or not HudRegions.overlaps(panel, r, 0), name .. " clear of the panel")
	end
end)

test("touch: the rail stands ScreenMargin over the jump button (EdgeSlot's floor)", function()
	local out = HudRegions.solve(PHONE, claimsOf(PHONE, PANEL.None, false), SPACING)
	local rail, jump = out[N.Rail], out[N.Jump]
	expect(rail ~= nil and jump ~= nil, "both show")
	expect(bottomOf(rail) <= jump.y - D.ScreenMargin * PHONE.scale + 1e-6, "the rail over the jump button")
end)

test("touch: the RUN disc stands left of the jump button; off touch no touch control shows", function()
	local out = HudRegions.solve(PHONE, claimsOf(PHONE, PANEL.None, false), SPACING)
	local run, jump = out[N.Run], out[N.Jump]
	expect(run ~= nil and jump ~= nil, "both show on touch")
	expect(run.x + run.w <= jump.x - D.TargetSpacing + 1e-6, "RUN left of the jump button")
	local desk = HudRegions.solve(DESKTOP, claimsOf(DESKTOP, PANEL.None, false), SPACING)
	for _, name in { N.Jump, N.Run, N.Thumbstick } do
		expect(desk[name] == nil, name .. " hides off touch")
	end
end)

test("the shift pill: bottom left on a desktop, over the thumbstick on touch (item 179.2), its goal above", function()
	local area = HudRegions.area(DESKTOP, SPACING)
	local desk = HudRegions.solve(DESKTOP, claimsOf(DESKTOP, PANEL.None, false), SPACING)
	local shift = desk[N.Shift]
	expect(shift ~= nil, "shows on the desktop")
	expect(math.abs(shift.x - area.x) < 1e-6 and math.abs(bottomOf(shift) - (area.y + area.h)) < 1e-6, "in the corner")
	-- the ShiftPill board's phone states: no passing message in the top stack (with one, the phone's height above the
	-- thumbstick area holds the stack or the pill, and the higher stack keeps it)
	local claims = claimsOf(PHONE, PANEL.None, false)
	claims[N.Goals].visible = false
	claims[N.WorkLine].visible = false
	local out = HudRegions.solve(PHONE, claims, SPACING)
	local pill, thumb, goal = out[N.Shift], out[N.Thumbstick], out[N.ShiftGoal]
	expect(pill ~= nil and thumb ~= nil and goal ~= nil, "all show on the phone")
	expect(bottomOf(pill) <= thumb.y - D.TargetSpacing + 1e-6, "over the thumbstick")
	expect(math.abs(pill.x - HudRegions.area(PHONE, SPACING).x) < 1e-6, "at the left edge")
	expect(bottomOf(goal) <= pill.y - D.TargetSpacing + 1e-6, "the goal above the pill")
	claims[N.ShiftGoal].visible = false
	local quiet = HudRegions.solve(PHONE, claims, SPACING)
	expect(quiet[N.ShiftGoal] == nil, "with no goal its row hides")
	expect(quiet[N.Shift] ~= nil and quiet[N.Shift].y == pill.y, "the pill keeps its place")
end)

test("the emergency pill stands over the hotbar's place, and keeps it whether the hotbar shows or not", function()
	local claims = claimsOf(DESKTOP, PANEL.None, true)
	local out = HudRegions.solve(DESKTOP, claims, SPACING)
	local pill, bar = out[N.Pill], out[N.Hotbar]
	expect(pill ~= nil and bar ~= nil, "both show")
	expect(bottomOf(pill) <= bar.y - D.RowGap * DESKTOP.scale + 1e-6, "the pill over the hotbar")
	claims[N.Hotbar].visible = false
	claims[N.Hotbar].keep = true
	local held = HudRegions.solve(DESKTOP, claims, SPACING)
	expect(held[N.Hotbar] == nil, "the hotbar hides")
	expect(held[N.Pill] ~= nil and held[N.Pill].y == pill.y, "the pill keeps its place (a kept hotbar row)")
end)

test("the top stack: lower rows slide on below higher ones, under the band's kept row", function()
	local claims = claimsOf(DESKTOP, PANEL.None, false)
	claims[N.Toast].visible = false
	local quiet = HudRegions.solve(DESKTOP, claims, SPACING)
	claims[N.Toast].visible = true
	local loud = HudRegions.solve(DESKTOP, claims, SPACING)
	local goals, line = loud[N.Goals], loud[N.WorkLine]
	expect(goals ~= nil and line ~= nil and loud[N.Toast] ~= nil, "all show")
	expect(math.abs(line.y - (bottomOf(goals) + D.RowGap * DESKTOP.scale)) < 1e-6, "the lower row RowGap under")
	expect(goals.y >= bottomOf(loud[N.Toast]), "under the band")
	expect(quiet[N.Goals].y == goals.y and quiet[N.WorkLine].y == line.y, "the toast coming moves no row")
end)

test("a higher claim occludes: the lower one slides on in its region, or hides with no place left", function()
	local screen: Screen =
		{ w = 400, h = 200, scale = 1, touch = false, safe = { left = 0, top = 0, right = 0, bottom = 0 } }
	local area = HudRegions.area(screen, SPACING)
	local full = claim(R.Panel, area.w, area.h, 2)
	local bar = claim(R.Hotbar, area.w / 2, area.h / 4, 1)
	local hidden = HudRegions.solve(screen, { a = full, b = bar }, SPACING)
	expect(hidden.a ~= nil and hidden.b == nil, "the lower claim hides under a panel that fills the area")
	local half = claim(R.Panel, area.w, area.h / 2, 2)
	local moved = HudRegions.solve(screen, { a = half, b = bar }, SPACING)
	expect(moved.b ~= nil, "the lower claim shows")
	expect(bottomOf(moved.b) <= moved.a.y - D.RowGap + 1e-6, "slid up past the panel by its gap")
	local swapped = HudRegions.solve(screen, { a = claim(R.Panel, area.w, area.h, 0), b = bar }, SPACING)
	expect(swapped.b ~= nil and swapped.a == nil, "with the priorities swapped the panel hides instead")
end)

test("a pinned claim keeps its box, and hides when a higher claim holds it", function()
	local screen: Screen =
		{ w = 400, h = 200, scale = 1, touch = true, safe = { left = 0, top = 0, right = 0, bottom = 0 } }
	local box: Rect = { x = 300, y = 100, w = 50, h = 50 }
	local out = HudRegions.solve(screen, { j = claim(R.Touch, 0, 0, 1, box) }, SPACING)
	expect(out.j ~= nil and out.j.x == box.x and out.j.y == box.y, "kept where measured")
	local area = HudRegions.area(screen, SPACING)
	local over = HudRegions.solve(screen, {
		j = claim(R.Touch, 0, 0, 1, box),
		p = claim(R.Panel, area.w, area.h, 2),
	}, SPACING)
	expect(over.p ~= nil and over.j == nil, "hidden under the higher panel")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`hud_regions: {failed} failed`)
end
