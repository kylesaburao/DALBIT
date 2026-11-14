--!strict
-- Offline tests for the sky car panel's size and place (ReplicatedStorage.DalbitSkyCar.SkyCarHudLayout) on Kit's own
-- values and the HUD face's measured widths (HudFontMetrics, through HudTypeRules.box), over the screen-size matrix
-- (studio/player/tests/screen_matrix.luau). They catch a box narrower than its words plus the house padding, a status
-- slot or clock slot that changes with the state or the digits shown, a panel that changes width or height between the
-- states of a ride, a panel off the lift HUD's slot (ScreenMargin in, centred, the small layout on a phone), a panel
-- outside the GUI, one over the chat's box on a desktop where the GUI has room under it, one over the edge rail, and a
-- pick row whose cut words overrun the row (the boards' Metrics section 2: cut to whole characters), and a key cap
-- drawn wider than the KeyCapSize an action keeps for it (the cap pushed into the button's ring).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_hud_layout.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local ButtonRoles = require("../../../../player/client/ButtonRoles")
local EdgeSlot = require("../../../../player/client/EdgeSlot")
local HousePromptRules = require("../../../../player/client/HousePromptRules")
local HudFontMetrics = require("../../../../player/client/HudFontMetrics")
local HudNames = require("../../../../player/client/HudNames")
local HudPaneRules = require("../../../../player/client/HudPaneRules")
local HudTypeRules = require("../../../../player/client/HudTypeRules")
local LiftHudLayout = require("../../../../lifts/client/LiftHudLayout")
local ScreenMatrix = require("../../../../player/tests/screen_matrix")
local SkyCarHudLayout = require("../SkyCarHudLayout")
local SkyCarHudView = require("../SkyCarHudView")

local D = Kit.Display
local LIFT = Kit.Lifts.Hud
local WORDS = Kit.SkyCar.Words
local HUD = Kit.SkyCar.Hud
local S = SkyCarHudLayout.spec(D, LIFT)
-- Roblox's default chat window's box (TextChatService) on a desktop: its bottom in screen px, as the Metrics board
-- (docs/ui-spec/sky-car-hud/Metrics.dc.html section 1) reads it. Roblox's value, so no Kit value holds it
local CHAT_BOTTOM = 258
-- the bays' names today (the pads' BayName: MOONLIGHT's deck and the Sky Garden's), and a 20-letter worst case
local BAYS = { "MOONLIGHT", "SKY GARDEN" }
local WORST = string.rep("W", 20)

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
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

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %.3f, got %.3f", what, expected, actual), 2)
	end
end

-- a tier's text size, px: Kit.Display's Tier<Name>Size names a <Size>TextSize
local function tierPx(tier: HudNames.Tier): number
	return D[D["Tier" .. tier .. "Size"] .. "TextSize"]
end
local PX: SkyCarHudLayout.Px = {
	title = tierPx(HudNames.Tier.Title),
	meta = tierPx(HudNames.Tier.Meta),
	value = tierPx(HudNames.Tier.Value),
	action = tierPx(HudNames.Tier.Action),
}

-- a text's box as the HUD shows it: in capitals, HudTypeRules.box of its measured width
local function measure(text: string, px: number): number
	return HudTypeRules.box(string.upper(text), px, HudFontMetrics.width)
end

local function rideTo(name: string): string
	return string.upper(string.format(WORDS.RideTo, name))
end

-- a ride's texts from MOONLIGHT to `to`, home `home`
local function texts(to: string, home: string): SkyCarHudLayout.Texts
	return {
		titles = { to, home },
		status = SkyCarHudView.status(WORDS, HUD.Words),
		clocks = SkyCarHudView.clocks(HUD.Clock),
		actions = SkyCarHudView.actions(WORDS, { rideTo(home) }),
	}
end

local TODAY = SkyCarHudLayout.size(texts(BAYS[2], BAYS[1]), 0, measure, PX, S)

test("the panel's height in every ride state: the boards' anatomy, a Slot Pane's (169 at scale 1)", function()
	local header = D.ListLineHeight + D.TightGap + D.ValueRowHeight
	eq(TODAY.header, header, "the header: the title's line, TightGap, the status row")
	eq(TODAY.stack, D.ButtonHeight, "the stack: one Button")
	local gaps = { sectionGap = D.SectionGap, blockGap = D.BlockGap, padding = D.PanelPadding }
	local parts = { header = header, preview = D.Hairline, price = 0, stack = D.ButtonHeight }
	eq(TODAY.sheetH, HudPaneRules.height(HudNames.PaneLayout.Slot, parts, gaps), "the sheet: a Slot Pane's height")
	eq(TODAY.panelH, TODAY.sheetH + 2 * D.RingWidth, "the panel: the sheet and its edge line")
	eq(TODAY.panelH, 169, "the boards' 169")
end)

test("the width: Kit.Lifts.Hud.Width for today's bays, the content the lift slot's (a Panel Button's)", function()
	eq(TODAY.panelW, LIFT.Width, "the lift HUD's width")
	eq(TODAY.contentW, ButtonRoles.panelContent(LIFT.Width, D.RingWidth, D.PanelPadding), "the Panel width")
	eq(TODAY.sheetW, TODAY.panelW - 2 * D.RingWidth, "the sheet inside the edge line")
	for _, home in BAYS do
		local need = measure(rideTo(home), PX.action) + D.RowGap + D.KeyCapSize + 2 * D.ChipPaddingX
		assert(need <= TODAY.contentW, rideTo(home) .. " and its key cap fit with ChipPaddingX each side")
		eq(SkyCarHudLayout.actionText(rideTo(home), WORDS.Ride, TODAY.contentW, measure, PX, S), rideTo(home), home)
	end
end)

test("the key cap an action keeps is the cap drawn: KeyCapSize square on a keyboard and on a gamepad", function()
	-- the RIDE prompt's keys: a ProximityPrompt's own KeyboardKeyCode and GamepadKeyCode names, Roblox's values
	local keyboard, gamepad = "E", "ButtonX"
	local inputs: { HousePromptRules.Input } = { HousePromptRules.Input.Keyboard, HousePromptRules.Input.Gamepad }
	for _, input: HousePromptRules.Input in inputs do
		local key = HousePromptRules.cap(input, keyboard, gamepad, Kit.Player.PromptTapWord)
		local w, h =
			HousePromptRules.keyCap(math.ceil(HudFontMetrics.width(key, D.LabelTextSize)), D.KeyCapSize, D.KeyPaddingX)
		eq(w, S.KeyCapSize, key .. ": the drawn cap's width is the one actionNeed keeps")
		eq(h, S.KeyCapSize, key .. ": a square")
	end
end)

test("every box is its words plus the house padding: the slots, the action and the title fit the content", function()
	for _, word in SkyCarHudView.status(WORDS, HUD.Words) do
		assert(measure(word, PX.meta) <= TODAY.labelW, word .. " fits the label slot")
	end
	for _, clock in SkyCarHudView.clocks(HUD.Clock) do
		assert(measure(clock, PX.value) <= TODAY.clockW, clock .. " fits the clock slot")
	end
	assert(TODAY.labelW + D.RowGap + TODAY.clockW <= TODAY.contentW, "the status row: the slots RowGap apart")
	for _, bay in BAYS do
		assert(measure(bay, PX.title) <= TODAY.contentW, bay .. " fits at TITLE")
	end
	eq(TODAY.labelW, measure(WORDS.Waiting, PX.meta), "the widest status word sets the label slot (WAITING FOR PAD)")
end)

test("the fixed slots: the label's and the clock's widths never change with the word or the seconds shown", function()
	local clocks = SkyCarHudView.clocks(HUD.Clock)
	for seconds = 0, Kit.SkyCar.FlightTime do
		local shown = SkyCarHudView.clockText(seconds, HUD.Clock)
		assert(measure(shown, PX.value) <= TODAY.clockW, shown .. " fits the slot every clock reserves")
	end
	eq(#clocks, 10, "one reserve per digit")
	local again = SkyCarHudLayout.size(texts(BAYS[2], BAYS[1]), 0, measure, PX, S)
	eq(again.labelW, TODAY.labelW, "the label slot")
	eq(again.clockW, TODAY.clockW, "the clock slot")
end)

test("one width and height for a ride, whichever way it goes; the pick view's height when it is the tallest", function()
	local back = SkyCarHudLayout.size(texts(BAYS[1], BAYS[2]), 0, measure, PX, S)
	eq(back.panelW, TODAY.panelW, "the other way: the same width")
	eq(back.panelH, TODAY.panelH, "the same height")
	local two = SkyCarHudLayout.size(texts(BAYS[2], BAYS[1]), 2, measure, PX, S)
	eq(two.panelH, 197, "two bays in the pick view: the boards' 197, kept for the ride")
	eq(two.header, D.ListLineHeight, "the pick view's header: the title's line")
	local one = SkyCarHudLayout.size(texts(BAYS[2], BAYS[1]), 1, measure, PX, S)
	eq(one.panelH, TODAY.panelH, "one bay: the ride's height is the taller")
	local rows = texts(BAYS[2], BAYS[1])
	local long = "OBSERVATION DECK WEST"
	table.insert(rows.actions, long)
	local wide = SkyCarHudLayout.size(rows, 2, measure, PX, S)
	assert(measure(long, PX.action) + 2 * D.ChipPaddingX <= wide.contentW, "a pick row's bay name widens the panel")
end)

test("the worst case: a 20-letter bay widens the panel to PaneWidth at most, RIDE TO falls back to RIDE", function()
	local worst = SkyCarHudLayout.size(texts(WORST, WORST), 0, measure, PX, S)
	eq(worst.panelW, D.PaneWidth, "PaneWidth at most")
	eq(SkyCarHudLayout.actionText(rideTo(WORST), WORDS.Ride, worst.contentW, measure, PX, S), WORDS.Ride, "RIDE")
	eq(SkyCarHudLayout.actionText(WORDS.Skip, nil, worst.contentW, measure, PX, S), WORDS.Skip, "no fallback: kept")
	eq(worst.panelW % D.Unit, 0, "on the Unit")
	-- the pick view's row: the words in the face less its ring and padding; a 20-letter name fits it whole at ACTION
	-- (the Metrics board's section 2), and a name past the row is cut to whole characters that fit
	local room = SkyCarHudLayout.rowWords(worst.contentW, S)
	eq(room, worst.contentW - 2 * (D.RingWidth + D.ChipPaddingX), "a row's words: the face's inside")
	eq(HudTypeRules.cut(WORST, room, HudFontMetrics.width, PX.action), WORST, "a 20-letter row whole")
	local past = string.rep(WORST, 2)
	local cut = HudTypeRules.cut(past, room, HudFontMetrics.width, PX.action)
	assert(cut ~= past and #cut > #HudTypeRules.Ellipsis, "a row past its room is cut, keeping some letters: " .. cut)
	assert(HudFontMetrics.width(cut, PX.action) <= room, "the cut row fits")
	eq(
		HudTypeRules.cut(BAYS[2], SkyCarHudLayout.rowWords(TODAY.contentW, S), HudFontMetrics.width, PX.action),
		BAYS[2],
		"today's names whole"
	)
end)

-- each matrix screen's GUI (inside the safe insets, under the topbar), the HUD scale, and the chat's bottom in GUI px
type Case = {
	name: string,
	screen: SkyCarHudLayout.Screen,
	safe: ScreenMatrix.Insets,
	m: ScreenMatrix.Screen,
	hud: number,
}
local CASES: { Case } = {}
for _, m in ScreenMatrix.Screens do
	local safe = ScreenMatrix.insets(m, D, Kit.MoonPanel.TopbarReference)
	local guiW, guiH = m.w - safe.left - safe.right, m.h - safe.top - safe.bottom
	table.insert(CASES, {
		name = m.name,
		screen = {
			viewH = m.h,
			guiW = guiW,
			guiH = guiH,
			touch = m.touch,
			chatBottom = if m.touch then nil else CHAT_BOTTOM - safe.top,
		},
		safe = safe,
		m = m,
		hud = math.clamp(m.h / D.ReferenceHeight, D.MinScale, D.MaxScale),
	})
end

test("the place on every screen: the lift slot, ScreenMargin in from the left, inside the GUI", function()
	for _, c in CASES do
		local p = SkyCarHudLayout.place(c.screen, TODAY.panelW, TODAY.panelH, S, LiftHudLayout.panelSlot)
		local k = math.max(D.PanelMinScale, c.hud)
		local m = D.ScreenMargin * k
		near(p.scale, k, c.name .. ": max(PanelMinScale, the HUD scale)")
		near(p.x, m, c.name .. ": ScreenMargin in from the left")
		near(p.w, TODAY.panelW * k, c.name .. " width")
		assert(p.y >= m - 1e-6, c.name .. ": ScreenMargin under the topbar's inset")
		assert(p.y + p.h <= c.screen.guiH - m + 1e-6, c.name .. ": ScreenMargin over the GUI's bottom")
		eq(p.small, c.screen.guiH < LIFT.SmallBelow, c.name .. ": the lift HUD's small layout")
		assert(D.LabelTextSize * k >= D.LabelTextSize and D.ButtonHeight * k >= D.TargetHeight, c.name .. " sizes")
	end
end)

test("centred on a tall screen, the small layout's bottom SmallBottom up on a phone, where the chat allows", function()
	for _, c in CASES do
		local p = SkyCarHudLayout.place(c.screen, TODAY.panelW, TODAY.panelH, S, LiftHudLayout.panelSlot)
		local free = { viewH = c.screen.viewH, guiW = c.screen.guiW, guiH = c.screen.guiH, touch = true }
		local q = SkyCarHudLayout.place(free, TODAY.panelW, TODAY.panelH, S, LiftHudLayout.panelSlot)
		local m, g = D.ScreenMargin * q.scale, c.screen.guiH
		local want = if q.small then g * (1 - LIFT.SmallBottom) - q.h else (g - q.h) / 2
		near(q.y, math.max(m, math.min(want, g - m - q.h)), c.name .. ": the lift slot")
		assert(p.y >= q.y - 1e-6, c.name .. ": the chat only moves the panel down")
	end
end)

test(
	"desktop: ScreenMargin under the chat's box wherever the GUI has room, else ScreenMargin over its bottom",
	function()
		local short: { string } = {}
		for _, c in CASES do
			local chat = c.screen.chatBottom
			if chat ~= nil then
				local p = SkyCarHudLayout.place(c.screen, TODAY.panelW, TODAY.panelH, S, LiftHudLayout.panelSlot)
				local m = D.ScreenMargin * p.scale
				if chat + m + p.h <= c.screen.guiH - m then
					assert(p.y >= chat + m - 1e-6, c.name .. ": ScreenMargin under the chat")
				else
					near(p.y + p.h, c.screen.guiH - m, c.name .. ": no room under the chat: the lowest place")
					table.insert(short, c.name)
				end
			end
		end
		print(
			"      screens too short to clear the chat's box: "
				.. (if #short > 0 then table.concat(short, ", ") else "none")
		)
	end
)

-- the rail's discs' union box in GUI px (EdgeSlot.place, every disc present: its most), on touch over the jump button
local function railBox(c: Case): (number, number, number, number)
	local jumpTop: number? = nil
	if c.m.touch then
		jumpTop = EdgeSlot.jumpRule(c.m.w - c.safe.right, c.m.h - c.safe.bottom, Kit.Player).y - c.safe.top
	end
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, name in string.split(D.EdgeButtons, ",") do
		local slot = EdgeSlot.place(D.EdgeButtons, name, {}, c.screen.guiH, c.hud, D, jumpTop, c.safe.right)
		if slot ~= nil then
			local x, y = c.screen.guiW - slot.inset - slot.size, c.screen.guiH / 2 - slot.rise - slot.size / 2
			x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x + slot.size), math.max(y1, y + slot.size)
		end
	end
	return x0, y0, x1, y1
end

-- the screens the sky car HUD boards draw (Screens.dc.html: desktop 1280 x 720 and 1280 x 600, the tablet, the two
-- phones; Metrics section 1 adds 1366 x 768 and 1920 x 1080); the other matrix screens are past them
local BOARD_SCREENS = table.freeze({
	["1920x1080"] = true,
	["1366x768"] = true,
	["1280x720"] = true,
	["1280x600"] = true,
	["1024x768 touch"] = true,
	["844x390 phone"] = true,
	["667x375 phone"] = true,
})

test("never over the edge rail: ScreenMargin clear of the rail's discs on every board screen", function()
	local past: { string } = {}
	for _, c in CASES do
		local p = SkyCarHudLayout.place(c.screen, TODAY.panelW, TODAY.panelH, S, LiftHudLayout.panelSlot)
		local m = D.ScreenMargin * p.scale
		local x0, y0, x1, y1 = railBox(c)
		local apart = p.x + p.w + m <= x0 or x1 + m <= p.x or p.y + p.h + m <= y0 or y1 + m <= p.y
		if BOARD_SCREENS[c.name] == true then
			assert(apart, string.format("%s: the panel (to %.0f) meets the rail (from %.0f)", c.name, p.x + p.w, x0))
		elseif not apart then
			table.insert(past, c.name)
		end
	end
	print("      past the boards, meeting the rail: " .. (if #past > 0 then table.concat(past, ", ") else "none"))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_hud_layout: " .. table.concat(failed, "; "))
end
