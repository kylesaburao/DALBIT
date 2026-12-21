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
local HudLayout = require("../client/HudLayout")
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
-- the phone boards' disc: 44 px, ButtonSize at the phones' HUD scale rounded to the board's whole px; and the boards'
-- widths hold to the whole px, so within half of one
local BOARD_DISC, BOARD_TOL = 44, 0.5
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
-- the regions the open DJ panel hides, whether or not they would fit (items 155.2, 180.2): the hotbar, the top stack,
-- the corner (the shift pill) and the left cards
local DECKS_HIDE: { HudRegions.Region } = { R.Hotbar, R.TopStack, R.Corner, R.LeftStack }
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

-- a matrix screen; a phone by EdgeSlot.phone (the one phone test, Kit.Display.PhoneShortSide)
local function screenOf(m: ScreenMatrix.Screen): Screen
	return {
		w = m.w,
		h = m.h,
		scale = scaleOf(m.h),
		touch = m.touch,
		safe = ScreenMatrix.insets(m, D, MOON.TopbarReference),
		phone = EdgeSlot.phone(m.w, m.h, D.PhoneShortSide),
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

-- Roblox's thumbstick area: the screen's left ThumbstickWidthShare and lower ThumbstickHeightShare (Kit.Display, the
-- boards' "left 40%, lower two thirds"), cut to the safe screen
local function thumbBox(screen: Screen): Rect
	local safe = screen.safe
	local right, top = screen.w * D.ThumbstickWidthShare, screen.h * (1 - D.ThumbstickHeightShare)
	return { x = safe.left, y = top, w = right - safe.left, h = screen.h - safe.bottom - top }
end

test("expansion preserves the centered opening top and scrolls overflow above movement on each screen", function()
	for _, device in ScreenMatrix.Screens do
		local screen = screenOf(device)
		local movement: { [string]: Rect } = {}
		if screen.touch then
			movement.Jump = jumpBox(screen)
			movement.Stick = thumbBox(screen)
		end
		local gap = D.TargetSpacing
		local right = screen.w - screen.safe.right - D.ButtonSize - gap
		local chat = { x = screen.safe.left, y = screen.safe.top, w = screen.w / 4, h = screen.h / 4 }
		local view = { w = screen.w, h = screen.h, safe = screen.safe, movement = movement, chat = chat }
		local previous: Rect? = nil
		local anchor = HudLayout.anchor()
		local center = (screen.h + screen.safe.top - screen.safe.bottom) / 2
		local top = screen.safe.top + gap
		-- The landscape pane clears the stick to its left and stands above jump.
		-- In portrait it spans the stick's column and ends above the stick.
		local bottom = screen.h - screen.safe.bottom - gap
		if screen.touch then
			bottom = math.min(bottom, (if screen.w > screen.h then movement.Jump.y else movement.Stick.y) - gap)
		end
		local expected = math.max(top, math.min(center - D.ChipHeight / 2, bottom - D.ChipHeight))
		for _, height in { D.ChipHeight, screen.h * 2, D.ChipHeight } do
			local pane = HudLayout.panel(
				view,
				right,
				Kit.Settings.Client.PanelWidth,
				height,
				gap,
				anchor,
				if previous == nil then center else top
			)
			expect(pane.y == expected, device.name .. " fixed top")
			expect(pane.w > 0 and pane.h > 0 and pane.h <= height, device.name .. " positive bounded size")
			expect(pane.y + pane.h <= screen.h - screen.safe.bottom - gap, device.name .. " bottom")
			expect(not HudRegions.overlaps(pane, chat, gap), device.name .. " chat")
			for name, box in movement do
				expect(not HudRegions.overlaps(pane, box, gap), device.name .. name)
			end
			if previous ~= nil then
				expect(
					previous.y == pane.y and pane.h == math.min(height, bottom - expected),
					device.name .. " expansion and contraction"
				)
			end
			previous = pane
		end
	end
end)

test("the initial top resets on a resize or a fresh opening", function()
	local anchor = HudLayout.anchor()
	local DESKTOP = screenOf(ScreenMatrix.Screens[1])
	local width, height = DESKTOP.w, DESKTOP.h
	local initial = HudLayout.openingTop(DESKTOP, 0, height, D.ChipHeight, anchor, height / 2)
	expect(initial == (height - D.ChipHeight) / 2, "centered initially")
	expect(HudLayout.openingTop(DESKTOP, 0, height, height, anchor, 0) == initial, "presence and expansion retain top")
	expect(
		HudLayout.openingTop(DESKTOP, 0, height, height, HudLayout.anchor(), 0) == 0,
		"reopening centers independently"
	)
	expect(
		HudLayout.openingTop({ w = width / 2, h = height }, 0, height, height, anchor, height / 2) == 0,
		"width change recalculates"
	)
	expect(
		HudLayout.openingTop({ w = width / 2, h = height / 2 }, 0, height / 2, D.ChipHeight, anchor, height / 4)
			== height / 4 - D.ChipHeight / 2,
		"height change recalculates"
	)
end)

test("a live chat leaves usable controls beside it, below it or hidden until it closes", function()
	for _, device in ScreenMatrix.Screens do
		local screen = screenOf(device)
		local movement: { [string]: Rect } = {}
		if screen.touch then
			movement.Jump = jumpBox(screen)
			movement.Stick = thumbBox(screen)
		end
		local gap = D.ScreenGap
		local right = screen.w - screen.safe.right - D.ButtonSize - gap
		local chat = { x = screen.safe.left, y = screen.safe.top, w = MixPanelConfig.Chat.Width, h = screen.h / 3 }
		local view: HudLayout.PanelScreen =
			{ w = screen.w, h = screen.h, safe = screen.safe, movement = movement, chat = chat }
		local minimum = {
			w = D.ScreenMeterLabel + D.ScreenMeterValue + D.ScreenTarget + 2 * (gap + D.ScreenCompactPad),
			h = 3 * D.ScreenTarget + 2 * (gap + D.ScreenCompactPad),
		}
		local anchor = HudLayout.anchor()
		local function measure(): Rect
			return HudLayout.panel(view, right, D.ScreenInner + 2 * D.ScreenPad, screen.h, gap, anchor, nil, minimum)
		end
		local first = measure()
		if first.w > 0 then
			expect(
				first.w >= minimum.w and first.h >= minimum.h and not HudRegions.overlaps(first, chat, gap),
				device.name .. " chat clear"
			)
			if device.w >= 1366 then
				expect(first.x >= chat.x + chat.w + gap, "desktop beside chat")
			end
		else
			expect(first.h == 0 and anchor.top == nil, device.name .. " impossible opening hidden")
		end
		view.chat = nil
		local restored = measure()
		expect(restored.w >= minimum.w and restored.h >= minimum.h, device.name .. " restore after chat")
		view.chat = { x = 0, y = 0, w = screen.w, h = screen.h }
		expect(measure().w == 0 and anchor.top == restored.y, device.name .. " hide without moving")
		view.chat = nil
		expect(measure().y == restored.y, device.name .. " restore captured top")
	end
end)

test("a pinned claim releases only the rail disc it covered when hidden", function()
	for _, device in ScreenMatrix.Screens do
		local screen = screenOf(device)
		local area = HudRegions.area(screen, SPACING)
		local size = if screen.phone then D.ScreenCompactDisc else D.ScreenDisc
		local gear = { x = area.x + area.w - size, y = area.y + (area.h - size) / 2, w = size, h = size }
		local first = { x = gear.x, y = gear.y - size - D.TargetSpacing, w = size, h = size }
		local claims = {
			gear = claim(R.Rail, size, size, P.Rail, gear),
			first = claim(R.Rail, size, size, P.Rail, first),
			panel = claim(R.LeftStack, size, size, P.Rail + 1, first),
		}
		local active = HudRegions.solve(screen, claims, SPACING)
		expect(
			active.gear ~= nil and active.first == nil and active.panel ~= nil,
			device.name .. " only the covered disc hides"
		)
		claims.panel.visible = false
		local idle = HudRegions.solve(screen, claims, SPACING)
		expect(idle.gear ~= nil and idle.first ~= nil and idle.panel == nil, device.name .. " disc restored")
	end
end)
test("intersecting external boxes both reserve space for a measured column", function()
	local view = screenOf(ScreenMatrix.Screens[1])
	local area = HudRegions.area(view, SPACING)
	local a = { x = area.x, y = area.y, w = area.w / 2, h = D.ChipHeight }
	local b = { x = a.x, y = a.y, w = a.w, h = 2 * a.h }
	local first = claim(R.LeftStack, a.w, a.h, 3, a)
	local second = claim(R.LeftStack, b.w, b.h, 2, b)
	first.reservation = true
	second.reservation = true
	local row = claim(R.TopStack, a.w, a.h, 1)
	row.startX = a.x
	row.minTop = a.y + a.h
	local out = HudRegions.solve(view, { a = first, b = second, row = row }, SPACING)
	expect(out.row.x == a.x and out.row.y >= b.y + b.h + D.TargetSpacing, "clears both reservations")
end)
-- the discs present with `panel` open, every one that can be at once (Kit.Display.EdgePresence): on the decks DJ LINE
-- goes (it shows only off them); off them the DECKS disc goes (it shows only while the player owns a deck)
local function presentWith(panel: string): { [string]: boolean }
	return if panel == PANEL.Decks then { [Kit.DjLine.EdgeName] = false } else { [D.EdgeDecks] = false }
end

-- each panel's own disc on the rail, the one that opens and closes it
local OWN_DISC: { [string]: string } = table.freeze({
	[PANEL.Decks] = D.EdgeDecks,
	[PANEL.Moon] = MOON.EdgeSelf,
	[PANEL.Settings] = Kit.Settings.Client.EdgeSelf,
})
local DISC_PREFIX = "Disc" -- a disc's claim name: this and its name in EdgeButtons

local function discClaimName(disc: string): string
	return DISC_PREFIX .. disc
end

-- the disc a phone keeps with `panel` open (EdgeSlot.kept), nil for the whole rail
local function keptDisc(screen: Screen, panel: string): string?
	return EdgeSlot.kept(screen.phone == true, if panel == PANEL.None then nil else OWN_DISC[panel])
end

-- the presence `panel`'s own disc stands among, as its client gives EdgeSlot.place and index: EdgeSlot.standing under
-- the cover a phone publishes for it (EdgeSlot.cover names the kept disc); `shown` with no panel open
local function standingOf(screen: Screen, panel: string, shown: { [string]: boolean }): { [string]: boolean }
	local own = OWN_DISC[panel]
	return if own ~= nil then EdgeSlot.standing(D.EdgeButtons, own, shown, keptDisc(screen, panel)) else shown
end

-- the count of discs the rail stands with `panel` open (its own disc among them), by EdgeSlot.index
local function railCount(screen: Screen, panel: string): number
	local own = OWN_DISC[panel]
	local _, count = EdgeSlot.index(D.EdgeButtons, own or DISC_NAMES[1], standingOf(screen, panel, presentWith(panel)))
	return count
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
	return EdgeSlot.extent(railCount(screen, panel), guiH, screen.scale, D, jumpTop, screen.safe.right)
end

-- disc `name`'s box among the discs `shown`, screen px, by EdgeSlot.place (its owner, which stands the rail over the jump
-- button on touch); nil when it isn't present
local function discBox(screen: Screen, name: string, shown: { [string]: boolean }): Rect?
	local guiW, guiH, jumpTop = railGui(screen)
	if shown[name] == false then
		return nil
	end
	local slot = EdgeSlot.place(D.EdgeButtons, name, shown, guiH, screen.scale, D, jumpTop, screen.safe.right)
	if slot == nil then
		return nil
	end
	local x = screen.safe.left + guiW - slot.inset - slot.size
	local y = screen.safe.top + guiH / 2 - slot.rise - slot.size / 2
	return { x = x, y = y, w = slot.size, h = slot.size }
end

-- the rail's claims, one per present disc at its place; on a phone with a panel open its own disc stands alone in the
-- edge column (EdgeSlot.standing under its cover), and HudRegions hides the rest (item 186.1). On a phone the DJ panel draws its own DECKS
-- disc in its header, so the rail's is absent
local function railClaims(screen: Screen, panel: string, present: { [string]: boolean }?): { [string]: Claim }
	local shown = if present ~= nil then present else presentWith(panel)
	local kept = keptDisc(screen, panel)
	local out: { [string]: Claim } = {}
	for _, name in DISC_NAMES do
		local alone = kept ~= nil and name == kept
		local box = discBox(screen, name, EdgeSlot.standing(D.EdgeButtons, name, shown, kept))
		local drawnByPanel = alone and panel == PANEL.Decks
		if box ~= nil and not drawnByPanel then
			out[discClaimName(name)] = claim(R.Rail, 0, 0, P.Rail, box)
		end
	end
	return out
end

-- the union of the rail's shown discs in `out`, nil when none shows
local function railShown(out: { [string]: Rect }): Rect?
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, name in DISC_NAMES do
		local r = out[discClaimName(name)]
		if r ~= nil then
			x0, y0, x1, y1 = math.min(x0, r.x), math.min(y0, r.y), math.max(x1, r.x + r.w), math.max(y1, r.y + r.h)
		end
	end
	return if x0 == math.huge then nil else { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

-- the rail's claims alone (no other element), solved: the discs that show with nothing else on the screen
local function railOnly(screen: Screen, panel: string): { [string]: Rect }
	return HudRegions.solve(screen, railClaims(screen, panel), SPACING)
end

-- the rail's discs shown in `out`, by disc name
local function railDiscs(out: { [string]: Rect }): { string }
	local names = {}
	for _, name in DISC_NAMES do
		if out[discClaimName(name)] ~= nil then
			table.insert(names, name)
		end
	end
	return names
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
	local count = railCount(screen, PANEL.Moon)
	local column = MoonLayout.discColumn(areaW, areaH, screen.scale, count, V, jumpTop, safe.right, screen.phone)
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
	local s = HotbarRules.scale(screen.scale, D.PanelMinScale)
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
	local pillW = math.min(
		(if screen.phone == true then D.RowActionWidth + 2 * D.SectionGap else D.StackWidth) * pillScale,
		area.w
	)
	local hotbarW, hotbarH = hotbarSize(screen)
	local chip = D.ChipHeight * s
	local row = 2 * D.RowActionWidth * s -- a status row about two row actions wide
	local c: { [string]: Claim } = {
		[N.Jump] = claim(R.Touch, 0, 0, P.Roblox, jumpBox(screen)),
		[N.Thumbstick] = claim(R.Touch, 0, 0, P.Roblox, thumbBox(screen)),
		[N.Run] = claim(R.Touch, D.ButtonSize * s, D.ButtonSize * s, P.Run),
		[N.Toast] = claim(R.Band, row, chip, P.Band),
		[N.Goals] = claim(R.TopStack, row, chip, P.Top),
		[N.WorkLine] = claim(R.TopStack, row, chip, P.Top - 1),
		[N.DjCard] = claim(R.LeftStack, row, 2 * chip, P.Left),
		-- the emergency pill (EmergencyAction board): a ChipHeight row about the call-up's width
		-- the emergency pill and the shift pill: SlotPills ButtonHeight tall; a pill's width is its words', measured at run
		-- time (no owner holds one), so each stands in at Kit.Display.StackWidth (the boards draw 199 to 302), and on a
		-- phone, where the boards drop the pill's word, at its action alone: a RowActionWidth chip with SectionGap each side
		[N.Pill] = claim(R.Action, pillW, D.ButtonHeight * pillScale, P.Pill),
		[N.Shift] = claim(R.Corner, pillW, D.ButtonHeight * pillScale, P.Corner),
		[N.ShiftGoal] = claim(R.Corner, row, D.TagHeight * pillScale, P.CornerTag),
		[N.Tipsy] = claim(R.Corner, tipsyW, tipsyH, P.Tipsy),
		[N.Hotbar] = claim(R.Hotbar, hotbarW, hotbarH, P.Hotbar),
	}
	for name, disc in railClaims(screen, panel) do
		c[name] = disc
	end
	c[N.Toast].keep = true
	c[N.ShiftGoal].keep = true
	-- the pill is held while the DJ panel is open, and shows when it closes (EmergencyAction boards D4 and P4)
	c[N.Pill].visible = pill and panel ~= PANEL.Decks
	if panel ~= PANEL.None then
		c[N.Panel] = panelClaim(panel, screen)
		c[N.Panel].disc = discClaimName(OWN_DISC[panel])
		if panel == PANEL.Decks then
			c[N.Panel].hides = DECKS_HIDE
		end
	end
	return c
end

-- the pill boards' states (EmergencyAction, ShiftPill): no toast and no passing message at the top, and a player off
-- the decks who is neither staff nor away (no STAFF, DECKS or away disc on the rail)
local BOARD_PRESENT = table.freeze({
	[Kit.Atmosphere.Panel.EdgeName] = false,
	[D.EdgeDecks] = false,
	[Kit.Food.Place.EdgeName] = false,
})
local function boardState(screen: Screen, claims: { [string]: Claim }): { [string]: Claim }
	for _, name in { N.Toast, N.Goals, N.WorkLine } do
		claims[name].visible = false
		claims[name].keep = false
	end
	for _, name in DISC_NAMES do
		claims[discClaimName(name)] = nil
	end
	for name, disc in railClaims(screen, PANEL.None, BOARD_PRESENT) do
		claims[name] = disc
	end
	return claims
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
						-- the one overlay: the pill over a panel (item 180.1); no other pair ever overlaps
						local overlay = HudRegions.mayCover(claims[a].region, claims[b].region)
						local overlap = HudRegions.overlaps(out[a], out[b], 0)
						expect(overlay or not overlap, `{where}: {a} {show(out[a])} overlaps {b} {show(out[b])}`)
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

test("on a phone any open panel keeps only its own disc; off a phone the whole rail stays (item 186.1)", function()
	local dropped = {}
	for _, m in ScreenMatrix.Screens do
		local screen = screenOf(m)
		local whole = railDiscs((HudRegions.solve(screen, claimsOf(screen, PANEL.None, false), SPACING)))
		expect(#whole > 0, `{m.name}: the rail shows with no panel open`)
		for _, panel in { PANEL.Decks, PANEL.Moon, PANEL.Settings } do
			if not inMatrix(panel, screen) then
				table.insert(dropped, `{m.name} {panel}`)
				continue
			end
			local out = HudRegions.solve(screen, claimsOf(screen, panel, false), SPACING)
			local discs = table.concat(railDiscs(out), ",")
			local where = `{m.name} {panel}`
			expect(out[N.Panel] ~= nil, `{where}: the panel shows`)
			if screen.phone == true then
				-- no other disc shows; the panel's own stays where the panel leaves it room (the DJ panel draws its own
				-- DECKS disc in its header; on the boards' landscape phones every other panel's disc shows, tested below)
				local own = if panel == PANEL.Decks then "" else OWN_DISC[panel]
				expect(discs == "" or discs == own, `{where}: the rail keeps {discs}, not {own}`)
			else
				expect(
					discs == table.concat(railDiscs(railOnly(screen, panel)), ","),
					`{where}: the rail keeps {discs}`
				)
			end
			-- the one phone test agrees with the DJ panel's own fit rule across its matrix
			if panel == PANEL.Decks then
				local rail = screen.safe.right + railExtent(screen, PANEL.None)
				local fits = MixPanelFit.phone(screen.w, D, rail, screen.scale)
				expect(fits == (screen.phone == true), `{m.name}: MixPanelFit.phone {fits} and EdgeSlot.phone disagree`)
				if screen.touch and not fits then
					expect(out[N.Thumbstick] == nil, `{m.name}: the DJ panel hides the thumbstick (item 183.2)`)
				end
			end
		end
	end
	print(`      out of the DJ panel's matrix: {table.concat(dropped, ", ")}`)
end)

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
		local out = HudRegions.solve(screen, boardState(screen, claimsOf(screen, PANEL.None, true)), SPACING)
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

test("phones: the MOON panel beside its lone disc takes the boards' width (item 186.1)", function()
	-- the boards' compact MOON widths (moon_layout.luau's 844 x 390 and 667 x 375 cases), printed beside the owners'
	local boards: { { name: string, width: number } } =
		{ { name = "844x390 phone", width = 698 }, { name = "667x375 phone", width = 583 } }
	for _, case in boards do
		local screen = find(case.name)
		local box = moonBox(screen)
		print(string.format("      %s: the MOON panel %.1f px wide, the board %d", case.name, box.w, case.width))
		-- reaches the board's width, within the board's rounding of the disc (44 px for ButtonSize x s; item 186)
		local rounding = D.ButtonSize * screen.scale - BOARD_DISC
		expect(box.w + rounding >= case.width - BOARD_TOL, `{case.name}: the MOON panel short of the board's width`)
		for _, panel in { PANEL.Moon, PANEL.Settings } do
			local out = HudRegions.solve(screen, claimsOf(screen, panel, false), SPACING)
			local disc = out[discClaimName(OWN_DISC[panel])]
			expect(out[N.Panel] ~= nil and disc ~= nil, `{case.name} {panel}: the panel and its own disc show`)
		end
	end
end)

-- item 186.1 at run time: the MOON panel open on a phone takes the full cover (EdgeSlot.cover), so the rail keeps its
-- disc alone and the solve disables the jump button under the panel, as Sprint does while a cover is set on touch
test("phones: an open MOON claim leaves one disc on the rail and disables the jump button (item 186.1)", function()
	for _, name in { "844x390 phone", "667x375 phone" } do
		local screen = find(name)
		expect(railCount(screen, PANEL.Moon) == 1, `{name}: the MOON disc stands alone`)
		local out, disabled = HudRegions.solve(screen, claimsOf(screen, PANEL.Moon, false), SPACING)
		local discs = table.concat(railDiscs(out), ",")
		expect(discs == MOON.EdgeSelf, `{name}: the rail keeps {discs}, not {MOON.EdgeSelf} alone`)
		expect(table.find(disabled, N.Jump) ~= nil, `{name}: the jump button under the panel is disabled`)
	end
end)

-- item 186.1 for the settings panel, as its client publishes its cover (EdgeSlot.coverOpen): on a phone only its own gear
-- stays on the rail and its box overlaps no disc or touch control
test(
	"phones: an open settings claim leaves its own disc on the rail and overlaps no rail disc or control (item 186.1)",
	function()
		for _, name in { "844x390 phone", "667x375 phone" } do
			local screen = find(name)
			local own = OWN_DISC[PANEL.Settings]
			expect(railCount(screen, PANEL.Settings) == 1, `{name}: the settings disc stands alone`)
			local out = HudRegions.solve(screen, claimsOf(screen, PANEL.Settings, false), SPACING)
			local discs = table.concat(railDiscs(out), ",")
			expect(discs == own, `{name}: the rail keeps {discs}, not {own} alone`)
			local panel = out[N.Panel]
			expect(panel ~= nil, `{name}: the panel shows`)
			for _, disc in DISC_NAMES do
				local box = out[discClaimName(disc)]
				expect(
					box == nil or not HudRegions.overlaps(panel, box, 0),
					`{name}: the panel overlaps the {disc} disc`
				)
			end
			for _, control in { N.Jump, N.Run, N.Thumbstick } do
				local box = out[control]
				expect(box == nil or not HudRegions.overlaps(panel, box, 0), `{name}: the panel overlaps {control}`)
			end
		end
	end
)

test("desktop: the DJ panel stands ButtonGap left of the rail, which stays (item 158)", function()
	local out = HudRegions.solve(DESKTOP, claimsOf(DESKTOP, PANEL.Decks, false), SPACING)
	local panel, rail = out[N.Panel], railShown(out)
	expect(panel ~= nil and rail ~= nil, "both show")
	local r = rail :: Rect
	expect(panel.x + panel.w <= r.x - D.ButtonGap * DESKTOP.scale + 1e-6, "the panel stands clear of the rail")
end)

test("touch tablets: each panel stands clear of the rail, which stays (items 158, 183.1)", function()
	for _, name in { "1024x768 touch", "1366x1024 touch" } do
		local screen = find(name)
		for _, panel in { PANEL.Decks, PANEL.Moon, PANEL.Settings } do
			local out = HudRegions.solve(screen, claimsOf(screen, panel, false), SPACING)
			local p, rail = out[N.Panel], railShown(out)
			expect(p ~= nil and rail ~= nil, `{name} {panel}: both show`)
			-- the DJ panel keeps ButtonGap at the HUD scale (MixPanelFit, item 183.1); every panel keeps at least
			-- TargetSpacing (the MOON panel the disc column's own gap, MoonLayout's)
			local least = if panel == PANEL.Decks then D.ButtonGap * screen.scale else D.TargetSpacing
			expect(p.x + p.w <= (rail :: Rect).x - least + 1e-6, `{name} {panel}: clear of the rail`)
		end
	end
end)

test("phone: the DJ panel takes the rail's room and the rail hides (item 158, a case of 186.1)", function()
	local out = HudRegions.solve(PHONE, claimsOf(PHONE, PANEL.Decks, false), SPACING)
	expect(out[N.Panel] ~= nil, "the panel shows")
	expect(railShown(out) == nil, "the rail hides")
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
	local rail, jump = railShown(out), out[N.Jump]
	expect(rail ~= nil and jump ~= nil, "both show")
	expect(
		bottomOf(rail :: Rect) <= (jump :: Rect).y - D.ScreenMargin * PHONE.scale + 1e-6,
		"the rail over the jump button"
	)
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
	-- the ShiftPill board's phone states (with a passing message or the toast, the phone's height above the thumbstick
	-- area holds the stack or the pill, and the higher stack keeps it)
	local claims = boardState(PHONE, claimsOf(PHONE, PANEL.None, false))
	local out = HudRegions.solve(PHONE, claims, SPACING)
	local pill, thumb = out[N.Shift], out[N.Thumbstick]
	expect(pill ~= nil and thumb ~= nil, "both show on the phone")
	expect(bottomOf(pill) <= thumb.y - D.TargetSpacing + 1e-6, "over the thumbstick")
	expect(math.abs(pill.x - HudRegions.area(PHONE, SPACING).x) < 1e-6, "at the left edge")
	-- the goal's row above the pill: on a touch tablet (the phone boards stand it closer to the topbar than ScreenMargin,
	-- inside the area's margin, so there it hides)
	local tablet = find("1024x768 touch")
	claims = boardState(tablet, claimsOf(tablet, PANEL.None, false))
	out = HudRegions.solve(tablet, claims, SPACING)
	pill = out[N.Shift]
	local goal = out[N.ShiftGoal]
	expect(pill ~= nil and goal ~= nil, "the pill and its goal show on a tablet")
	expect(bottomOf(goal) <= pill.y - D.TargetSpacing + 1e-6, "the goal above the pill")
	claims[N.ShiftGoal].visible = false
	local quiet = HudRegions.solve(tablet, claims, SPACING)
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
	expect(moved.a.y == area.y and moved.b.y >= bottomOf(moved.a) + D.RowGap, "hotbar stays below top-aligned panel")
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

-- ---------------------------------------------------------------- item 180

test("the pill stays on top of every open panel but the DJ panel, and covers nothing but the panel (180.1)", function()
	for _, m in ScreenMatrix.Screens do
		local screen = screenOf(m)
		if BOARD_SCREENS[m.name] ~= true then
			continue
		end
		for _, panel in { PANEL.Moon, PANEL.Settings } do
			local claims = claimsOf(screen, panel, true)
			local out = HudRegions.solve(screen, claims, SPACING)
			expect(out[N.Panel] ~= nil and out[N.Pill] ~= nil, `{m.name} {panel}: the panel and the pill both show`)
			for name, r in out do
				if name ~= N.Pill and name ~= N.Panel then
					expect(not HudRegions.overlaps(out[N.Pill], r, 0), `{m.name} {panel}: the pill covers {name}`)
				end
			end
		end
	end
	expect(HudRegions.mayCover(R.Action, R.Panel) and HudRegions.mayCover(R.Panel, R.Action), "the pill over a panel")
	for a: HudRegions.Region in HudRegions.Spec do
		for b: HudRegions.Region in HudRegions.Spec do
			local pair = (a == R.Action and b == R.Panel) or (a == R.Panel and b == R.Action)
			expect(HudRegions.mayCover(a, b) == pair, `{a} and {b}: only the pill and a panel may overlap`)
		end
	end
end)

test(
	"the open DJ panel hides the hotbar, the top stack, the corner and the left cards where they'd fit (180.2)",
	function()
		local claims = claimsOf(DESKTOP, PANEL.Decks, false)
		local out = HudRegions.solve(DESKTOP, claims, SPACING)
		expect(out[N.Panel] ~= nil and railShown(out) ~= nil, "the panel and the rail show")
		for _, name in { N.Hotbar, N.Goals, N.WorkLine, N.Shift, N.ShiftGoal, N.Tipsy, N.DjCard } do
			expect(out[name] == nil, name .. " hides under the DJ panel")
		end
		claims[N.Panel].visible = false
		local closed = HudRegions.solve(DESKTOP, claims, SPACING)
		for _, name in { N.Hotbar, N.Goals, N.Shift, N.DjCard } do
			expect(closed[name] ~= nil, name .. " shows again once the panel closes")
		end
	end
)

test("phones: the pill moves sideways, so the rail and the shift pill keep showing beside it (180.3)", function()
	for _, name in { "844x390 phone", "667x375 phone" } do
		local screen = find(name)
		local claims = boardState(screen, claimsOf(screen, PANEL.None, true))
		local out = HudRegions.solve(screen, claims, SPACING)
		for _, shown in { N.Pill, N.Shift, N.Jump, N.Thumbstick } do
			expect(out[shown] ~= nil, `{name}: {shown} shows`)
		end
		expect(railShown(out) ~= nil, `{name}: the rail shows`)
		local thumb = out[N.Thumbstick]
		expect(not HudRegions.overlaps(out[N.Pill], thumb, 0), `{name}: the pill clear of the thumbstick area`)
	end
	-- a lower hotbar under a full-height box beside it moves sideways, not up
	local screen: Screen =
		{ w = 600, h = 300, scale = 1, touch = false, safe = { left = 0, top = 0, right = 0, bottom = 0 } }
	local area = HudRegions.area(screen, SPACING)
	local wall: Rect = { x = area.x + area.w / 2, y = area.y, w = area.w / 2, h = area.h }
	local out =
		HudRegions.solve(screen, { w = claim(R.Panel, 0, 0, 2, wall), b = claim(R.Hotbar, 100, 40, 1) }, SPACING)
	expect(out.b ~= nil and out.b.x + out.b.w <= wall.x - D.RowGap + 1e-6, "the hotbar beside the wall")
	expect(math.abs(bottomOf(out.b) - (area.y + area.h)) < 1e-6, "still on the bottom row")
end)

test("the solve names each shown pinned claim it hid, for the glue to disable (180.4, 183.2)", function()
	local tablet = find("1024x768 touch")
	local _, disabled = HudRegions.solve(tablet, claimsOf(tablet, PANEL.Decks, false), SPACING)
	expect(table.find(disabled, N.Thumbstick) ~= nil, "the DJ panel hides the thumbstick on a tablet")
	for _, name in DISC_NAMES do
		expect(table.find(disabled, discClaimName(name)) == nil, `the rail's {name} disc stays`)
	end
	local _, none = HudRegions.solve(DESKTOP, claimsOf(DESKTOP, PANEL.None, false), SPACING)
	expect(#none == 0, "nothing hidden on a desktop with no panel")
	local _, phone = HudRegions.solve(PHONE, claimsOf(PHONE, PANEL.Decks, false), SPACING)
	for _, name in { N.Jump, N.Thumbstick } do
		expect(table.find(phone, name) ~= nil, `the phone's DJ panel hides {name}`)
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`hud_regions: {failed} failed`)
end
