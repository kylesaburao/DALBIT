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
local HotbarRules = require("../../services/ReplicatedStorage/DalbitFood/HotbarRules")
local HudIconShapes = require("../client/HudIconShapes")
local MixPanelConfig = require("../../services/ReplicatedStorage/DalbitMix/MixPanelConfig")
local MixPanelFit = require("../../services/ReplicatedStorage/DalbitMix/MixPanelFit")
local MixPanelLayout = require("../../services/ReplicatedStorage/DalbitMix/MixPanelLayout")
local MixPanelNames = require("../../services/ReplicatedStorage/DalbitMix/MixPanelNames")
local MoonLayout = require("../client/MoonLayout")
local SettingsRules = require("../client/SettingsRules")
local TipsyIndicatorRules = require("../client/TipsyIndicatorRules")
local ScreenMatrix = require("./screen_matrix")

type Rect = HudRegions.Rect
type Claim = HudRegions.Claim
type Screen = HudRegions.Screen

local D = Kit.Display
local HOTBAR = Kit.Food.Tools.Hotbar
local TIPSY = Kit.Food.Tipsy
local MOON = Kit.MoonPanel
local R = HudRegions.Region
local SPACING: HudRegions.Spacing =
	{ ScreenMargin = D.ScreenMargin, ButtonGap = D.ButtonGap, RowGap = D.RowGap, TargetSpacing = D.TargetSpacing }
local DISC_NAMES = string.split(D.EdgeButtons, ",")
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
-- the panels a test opens: none, the hall DJ panel, the MOON panel, the settings panel
local PANEL = table.freeze({ None = "None", Decks = "Decks", Moon = "Moon", Settings = "Settings" })
local PANELS = { PANEL.None, PANEL.Decks, PANEL.Moon, PANEL.Settings }
-- the glue's proposed order, highest first: the emergency pill (item 178.5: it stays above every open panel), the open
-- panel, the rail (item 183.2: it outranks the touch controls), Roblox's touch controls (an open panel or the rail that
-- needs their room hides them and the glue disables them, item 180.4), the RUN disc, the top stack, the band (lower than
-- the top stack, so the stack leaves the band its row at the top), the corner, the hotbar (lower than the pill, so the
-- pill leaves it its row at the bottom), the left cards
local P = table.freeze({
	Pill = 100,
	Panel = 95,
	Rail = 92,
	Roblox = 90,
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

-- the discs present with `panel` open, every one that can be at once (Kit.Display.EdgePresence): on the decks DJ LINE
-- goes (it shows only off them); off them the DECKS disc goes (it shows only while the player owns a deck)
local function presentWith(panel: string): { [string]: boolean }
	return if panel == PANEL.Decks then { [Kit.DjLine.EdgeName] = false } else { [D.EdgeDecks] = false }
end

-- the rail's GUI: inside the safe insets, under the topbar; on touch the jump button's top in its px
local function railGui(screen: Screen): (number, number, number?)
	local safe = screen.safe
	local guiW, guiH = screen.w - safe.left - safe.right, screen.h - safe.top - safe.bottom
	return guiW, guiH, if screen.touch then jumpBox(screen).y - safe.top else nil
end

-- the rail's width from the GUI's right edge, as MixPanel's client gives MixPanelFit (EdgeSlot.extent)
local function railExtent(screen: Screen, panel: string): number
	local _, guiH, jumpTop = railGui(screen)
	local _, count = EdgeSlot.index(D.EdgeButtons, DISC_NAMES[1], presentWith(panel))
	return EdgeSlot.extent(count, guiH, screen.scale, D, jumpTop)
end

-- the rail's box, screen px: the union of every present disc's place by EdgeSlot.place (its owner, which stands it over
-- the jump button on touch)
local function railBox(screen: Screen, panel: string): Rect
	local guiW, guiH, jumpTop = railGui(screen)
	local left, top = screen.safe.left, screen.safe.top
	local shown = presentWith(panel)
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, name in DISC_NAMES do
		local slot = if shown[name] == false
			then nil
			else EdgeSlot.place(D.EdgeButtons, name, shown, guiH, screen.scale, D, jumpTop)
		if slot ~= nil then
			local x, y = left + guiW - slot.inset - slot.size, top + guiH / 2 - slot.rise - slot.size / 2
			x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x + slot.size), math.max(y1, y + slot.size)
		end
	end
	return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

-- the DJ panel's box from its own layout (MixPanelLayout.compute, DECK A), given the rail, the safe insets, the topbar
-- and the HUD scale as MixPanel's client gives them
local function decksBox(screen: Screen): Rect
	local safe, s = screen.safe, screen.scale
	local result = MixPanelLayout.compute({
		viewport = { w = screen.w, h = screen.h },
		kind = if screen.touch then MixPanelNames.InputKind.Touch else MixPanelNames.InputKind.Mouse,
		display = D,
		open = true,
		tab = MixPanelNames.Tab.DeckA,
		moreOpen = false,
		rail = safe.right + railExtent(screen, PANEL.Decks),
		safe = { left = safe.left, right = safe.right, bottom = safe.bottom },
		topbar = safe.top,
		hud = s,
	})
	local box = result.panel
	return { x = box.x, y = box.y, w = box.w, h = box.h }
end

-- the DJ panel's matrix (item 183.3): the screens its smallest box fits at PanelMinScale 1, MixPanelConfig.Tabs.MinWidth
-- across between ScreenMargins and Tabs.MinHeight tall under the topbar and over MixPanelFit.bottom
local function decksFit(screen: Screen): boolean
	local safe, tabs = screen.safe, MixPanelConfig.Tabs
	local across = screen.w - safe.left - safe.right - 2 * D.ScreenMargin
	local down = screen.h - math.max(safe.top, tabs.Top) - MixPanelFit.bottom(D, safe)
	return across >= tabs.MinWidth and down >= tabs.MinHeight
end

-- the MOON panel's box from its own layout (MoonLayout, as MoonPanel places it): wide, its room at its origin; compact,
-- beside the disc column
local function moonBox(screen: Screen): Rect
	local safe, V = screen.safe, MOON
	local insets: MoonLayout.Insets = { top = safe.top, left = safe.left, right = safe.right, bottom = safe.bottom }
	if MoonLayout.mode(screen.w, screen.h, V, V) == MoonLayout.Mode.Wide then
		local p, s = MoonLayout.panelScale(screen.w, screen.h, V, V)
		local x, y = MoonLayout.wideOrigin(insets, s, V)
		local w = MoonLayout.panelWidth(screen.w, screen.h, V, V) * p
		local h = MoonLayout.fullHeight(screen.h - safe.bottom, safe.top, p, V, V) * p
		return { x = x, y = y, w = w, h = h }
	end
	local areaW, areaH = screen.w - safe.left - safe.right, screen.h - safe.top - safe.bottom
	local jumpTop = if screen.touch then jumpBox(screen).y - safe.top else nil
	local _, count = EdgeSlot.index(D.EdgeButtons, DISC_NAMES[1], presentWith(PANEL.Moon))
	local column = MoonLayout.discColumn(areaW, areaH, screen.scale, count, V, jumpTop)
	column = { left = column.left + safe.left, gap = column.gap }
	local r = MoonLayout.compact(screen.h, insets, column, V)
	return { x = r.x, y = r.y, w = r.width, h = r.height }
end

-- the settings panel's size from its own layout: Kit.Settings.Client.PanelWidth wide and SettingsRules.panel's tallest
-- (content taller than the screen), at the HUD scale; HudRegions places it (SettingsRules.panel stands it beside the
-- gear only, which crosses the rail's inner column where the rail takes two)
local function settingsSize(screen: Screen): (number, number)
	local s = screen.scale
	local _, guiH = railGui(screen)
	local _, _, h = SettingsRules.panel(0, 0, 0, math.huge, guiH, s, D)
	return Kit.Settings.Client.PanelWidth * s, h
end

-- the open panel's claim: the DJ and MOON panels pinned to their own layouts' boxes (each places itself, the DJ panel
-- flush to a phone's safe insets); the settings panel by its own sizes, placed by HudRegions
local function panelClaim(kind: string, screen: Screen): Claim
	if kind == PANEL.Decks then
		return claim(R.Panel, 0, 0, P.Panel, decksBox(screen))
	elseif kind == PANEL.Moon then
		return claim(R.Panel, 0, 0, P.Panel, moonBox(screen))
	end
	local w, h = settingsSize(screen)
	return claim(R.Panel, w, h, P.Panel)
end

-- the tools' hotbar with all its slots, by HotbarRules.layout, and its name pill's band over it
local function hotbarSize(screen: Screen): (number, number)
	local s = screen.scale
	local layout = HotbarRules.layout(HOTBAR, TOOLS, screen.w, screen.h, s, {})
	return layout.width * s, (layout.height + HOTBAR.Gap + HOTBAR.NameHeight) * s
end

-- the tipsy indicator's box by TipsyIndicatorRules.layout, at the HUD scale
local function tipsySize(screen: Screen): (number, number)
	local ind = TIPSY.Indicator
	local layout = TipsyIndicatorRules.layout({
		glyph = D.IconSmall,
		gap = ind.RingGap,
		stroke = TipsyIndicatorRules.stroke(D.IconStroke, D.Hairline, D.IconSmall, HudIconShapes.Grid),
		dot = ind.Dot,
		dotGap = ind.DotGap,
		dotsGap = ind.DotsGap,
		dots = #TIPSY.Steps,
	})
	return layout.width * screen.scale, layout.height * screen.scale
end

-- every claim on `screen` with `panel` open and the emergency pill shown or not
local function claimsOf(screen: Screen, panel: string, pill: boolean): { [string]: Claim }
	local s = screen.scale
	local pillScale = math.max(1, s) -- the boards' pills: never under 12 px text or 44 px targets (item 129)
	local area = HudRegions.area(screen, SPACING)
	local tipsyW, tipsyH = tipsySize(screen)
	local hotbarW, hotbarH = hotbarSize(screen)
	local chip = D.ChipHeight * s
	local row = 2 * D.RowActionWidth * s -- a status row about two row actions wide
	local c: { [string]: Claim } = {
		[N.Jump] = claim(R.Touch, 0, 0, P.Roblox, jumpBox(screen)),
		[N.Thumbstick] = claim(R.Touch, 0, 0, P.Roblox, thumbBox(screen)),
		[N.Run] = claim(R.Touch, D.ButtonSize * s, D.ButtonSize * s, P.Run),
		[N.Rail] = claim(R.Rail, 0, 0, P.Rail, railBox(screen, panel)),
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
		[N.Tipsy] = claim(R.Corner, tipsyW, tipsyH, P.Tipsy),
		[N.Hotbar] = claim(R.Hotbar, hotbarW, hotbarH, P.Hotbar),
	}
	c[N.Toast].keep = true
	c[N.ShiftGoal].keep = true
	c[N.Pill].visible = pill
	if panel ~= PANEL.None then
		c[N.Panel] = panelClaim(panel, screen)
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

-- a panel's matrix: every screen, but the DJ panel's only where its smallest box fits (item 183.3)
local function inMatrix(panel: string, screen: Screen): boolean
	return panel ~= PANEL.Decks or decksFit(screen)
end

test("no two shown elements overlap, and each stays inside the safe screen, on every screen and panel", function()
	local cases = 0
	for _, m in ScreenMatrix.Screens do
		local screen = screenOf(m)
		local area, safe = HudRegions.area(screen, SPACING), safeArea(screen)
		for _, panel in PANELS do
			if not inMatrix(panel, screen) then
				continue
			end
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

test("an open panel shows on every screen of its matrix", function()
	for _, m in ScreenMatrix.Screens do
		local screen = screenOf(m)
		for _, panel in { PANEL.Decks, PANEL.Moon, PANEL.Settings } do
			if not inMatrix(panel, screen) then
				continue
			end
			local out = HudRegions.solve(screen, claimsOf(screen, panel, false), SPACING)
			expect(out[N.Panel] ~= nil, `{m.name}: the {panel} panel hides`)
		end
	end
end)

test(
	"the rail shows on every screen with any panel, but under a DJ panel that is a phone's (MixPanelFit.phone)",
	function()
		local dropped = {}
		for _, m in ScreenMatrix.Screens do
			local screen = screenOf(m)
			for _, panel in PANELS do
				if not inMatrix(panel, screen) then
					table.insert(dropped, `{m.name} {panel}`)
					continue
				end
				local out = HudRegions.solve(screen, claimsOf(screen, panel, false), SPACING)
				-- covered: the DJ panel by its owner's phone rule; the settings panel where it can't stand beside the rail
				local rail = screen.safe.right + railExtent(screen, panel)
				local covered = panel == PANEL.Decks and MixPanelFit.phone(screen.w, D, rail, screen.scale)
				if panel == PANEL.Settings then
					local area, w = HudRegions.area(screen, SPACING), settingsSize(screen)
					covered = w + D.ButtonGap * screen.scale + railBox(screen, panel).w > area.w
				end
				expect((out[N.Rail] ~= nil) == not covered, `{m.name} {panel}: the rail shows {out[N.Rail] ~= nil}`)
				if panel == PANEL.Decks and screen.touch and not covered then
					expect(out[N.Thumbstick] == nil, `{m.name}: the DJ panel hides the thumbstick (item 183.2)`)
				end
			end
		end
		print(`      out of the DJ panel's matrix: {table.concat(dropped, ", ")}`)
	end
)

test("an unpinned rail stands at its anchor, slides up over a lower pinned box by its gap, or hides", function()
	local screen: Screen =
		{ w = 400, h = 300, scale = 1, touch = false, safe = { left = 0, top = 0, right = 0, bottom = 0 } }
	local area = HudRegions.area(screen, SPACING)
	local rail = claim(R.Rail, 40, 100, 2)
	local alone = HudRegions.solve(screen, { r = rail }, SPACING)
	expect(alone.r ~= nil and math.abs(alone.r.x + alone.r.w - (area.x + area.w)) < 1e-6, "at the right edge")
	expect(math.abs(alone.r.y + alone.r.h / 2 - (area.y + area.h / 2)) < 1e-6, "on the middle")
	local box: Rect = { x = area.x + area.w - 40, y = area.y + area.h / 2, w = 40, h = area.h / 2 }
	local over = HudRegions.solve(screen, { r = rail, j = claim(R.Panel, 0, 0, 1, box) }, SPACING)
	expect(over.r ~= nil and bottomOf(over.r) <= box.y - D.ScreenMargin + 1e-6, "slid up ScreenMargin over the box")
	local tall = claim(R.Rail, 40, area.h, 2)
	local none = HudRegions.solve(screen, { r = tall, p = claim(R.Panel, 0, 0, 3, box) }, SPACING)
	expect(none.r == nil, "no room left: it hides")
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

test("touch tablets: each panel stands clear of the rail, which stays (items 158, 183.1)", function()
	for _, name in { "1024x768 touch", "1366x1024 touch" } do
		local screen = find(name)
		for _, panel in { PANEL.Decks, PANEL.Moon, PANEL.Settings } do
			local out = HudRegions.solve(screen, claimsOf(screen, panel, false), SPACING)
			local p, rail = out[N.Panel], out[N.Rail]
			expect(p ~= nil and rail ~= nil, `{name} {panel}: both show`)
			-- the DJ panel keeps ButtonGap at the HUD scale (MixPanelFit, item 183.1); every panel keeps at least
			-- TargetSpacing (the MOON panel the disc column's own gap, MoonLayout's)
			local least = if panel == PANEL.Decks then D.ButtonGap * screen.scale else D.TargetSpacing
			expect(p.x + p.w <= rail.x - least + 1e-6, `{name} {panel}: clear of the rail`)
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
