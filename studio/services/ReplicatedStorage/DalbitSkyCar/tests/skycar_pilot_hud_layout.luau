--!strict
-- Offline tests for the player sky car's flying screens' sizes and places (ReplicatedStorage.DalbitSkyCar.
-- SkyCarPilotHudLayout; brief 69, the boards docs/ui-spec/player-sky-car/Pilot.dc.html and Parts.dc.html) on Kit's own
-- values and the HUD face's measured widths, over the screen matrix. They catch: a panel height off the boards' anatomy
-- (188 pilot, 148 passenger, the sheet's), a panel narrower than its words plus the house padding in any state (the
-- longest state word, a 20-letter pilot name, three-digit speed and four-digit height, a Half button's words with the
-- SPACE cap), a pilot panel off the lift HUD's slot or over the chat's box; on the touch screens a control outside the
-- GUI, two of them overlapping (the pill, LOCK and EXIT, UP, DOWN, BOOST, the toast), one over Roblox's thumbstick zone,
-- BOOST off the GUI's bottom, the column off the board's place (the right menu column's left edge less RowGap, at 844 x
-- 390, 667 x 375 and 1024 x 768), a column button under the 44 px target, LOCK and EXIT that stay on the top row where
-- the pill leaves less than their own width (the 667 phone, with or without insets), a toast off the middle of the room
-- between the thumbstick zone and the column or off the pinned box under the pill, a readout pill whose gaps or state slot
-- are off the boards' (SectionGap each side and between parts, the widest state word reserved).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_hud_layout.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local EdgeSlot = require("../../../../player/client/EdgeSlot")
local HudFontMetrics = require("../../../../player/client/HudFontMetrics")
local HudNames = require("../../../../player/client/HudNames")
local HudTypeRules = require("../../../../player/client/HudTypeRules")
local LiftHudLayout = require("../../../../lifts/client/LiftHudLayout")
local ScreenMatrix = require("../../../../player/tests/screen_matrix")
local SkyCarHudLayout = require("../SkyCarHudLayout")
local SkyCarPilotHudLayout = require("../SkyCarPilotHudLayout")
local SkyCarPilotHudView = require("../SkyCarPilotHudView")

local D = Kit.Display
local W = Kit.SkyCar.Screen.Words
local MPS = Kit.SkyCar.Screen.MetersPerStud
local S = SkyCarPilotHudLayout.spec(D, Kit.Lifts.Hud, Kit.SkyCar.Screen)
-- Roblox's default chat window's bottom on a desktop, screen px (the boards' furniture)
local CHAT_BOTTOM = 258
local TWENTY = string.rep("W", 20)

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, message: string)
	if not cond then
		error(message, 2)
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

local function tierPx(tier: HudNames.Tier): number
	return D[D["Tier" .. tier .. "Size"] .. "TextSize"]
end
local PX: SkyCarPilotHudLayout.Px = {
	title = tierPx(HudNames.Tier.Title),
	meta = tierPx(HudNames.Tier.Meta),
	action = tierPx(HudNames.Tier.Action),
	value = tierPx(HudNames.Tier.Value),
	heading = tierPx(HudNames.Tier.Heading),
}
local function measure(text: string, px: number): number
	return HudTypeRules.box(string.upper(text), px, HudFontMetrics.width)
end

-- the worst-case texts: the longest state word, a 20-letter name, a three-digit speed and a four-digit height
local TEXTS: SkyCarPilotHudLayout.Texts = {
	title = W.Title,
	states = SkyCarPilotHudView.states(W),
	pilot = TWENTY,
	-- LOCK and LOCKED carry L on a keyboard and none on a gamepad; EXIT carries SPACE, or B on a gamepad
	halves = {
		{ text = W.Lock, cap = "L" },
		{ text = W.Locked, cap = "L" },
		{ text = W.Exit, cap = "SPACE" },
		{ text = W.Exit, cap = "B" },
	},
	labels = { W.Speed, W.Height },
	values = { string.format(W.SpeedFormat, 999), string.format(W.HeightFormat, 9999) },
	notes = { SkyCarPilotHudView.clearance(Kit.SkyCar.Screen.ClearanceReach, W, MPS, Kit.SkyCar.Screen.ClearanceReach) },
}
local PILOT = SkyCarPilotHudLayout.size("Pilot", TEXTS, measure, PX, S)
local PASSENGER = SkyCarPilotHudLayout.size("Passenger", TEXTS, measure, PX, S)

test(
	"the box is the boards' 288 x 188 (passenger 148) with no clearance line: the edge line adds nothing, each Half is 120",
	function()
		eq(SkyCarPilotHudLayout.sheetHeight("Pilot", S, false), 188, "the pilot panel's sheet")
		eq(SkyCarPilotHudLayout.sheetHeight("Passenger", S, false), 148, "the passenger panel's sheet")
		eq(PILOT.flatH, 188, "the pilot sheet with no line")
		eq(PASSENGER.flatH, 148, "the passenger sheet with no line")
		eq(PILOT.panelH, PILOT.sheetH, "the box is the tallest sheet")
		eq(PILOT.panelW, Kit.SkyCar.Screen.PanelWidth, "the box's width")
		eq(PILOT.sheetW, PILOT.panelW, "the edge line inside the sheet")
		eq(PILOT.half, 120, "each Half")
	end
)

test("the clearance line: shown adds RowGap and LabelHeight under HEIGHT's row, hidden leaves no gap", function()
	local add = S.base.RowGap + S.LabelHeight
	eq(SkyCarPilotHudLayout.noteHeight(S), add, "the line's room")
	for _, size in { PILOT, PASSENGER } do
		eq(size.sheetH, size.flatH + add, size.mode .. ": shown is hidden plus the line")
		eq(SkyCarPilotHudLayout.sheetHeight(size.mode, S, true), size.sheetH, size.mode .. ": sheetHeight shown")
		eq(SkyCarPilotHudLayout.sheetHeight(size.mode, S, false), size.flatH, size.mode .. ": sheetHeight hidden")
	end
	eq(
		SkyCarPilotHudLayout.sheetHeight("Pilot", S, false),
		2 * S.base.PanelPadding
			+ S.base.ListLineHeight
			+ S.base.SectionGap
			+ 2 * S.base.ValueRowHeight
			+ S.base.RowGap
			+ S.base.SectionGap
			+ S.base.ButtonHeight,
		"hidden: the facts are SPEED and HEIGHT only"
	)
end)

test(
	"the width holds every state's words: the title row, a 20-letter name, the facts, each Half's words and cap",
	function()
		local b = S.base
		local frame = 2 * b.PanelPadding
		for _, size in { PILOT, PASSENGER } do
			check(
				size.panelW >= Kit.Lifts.Hud.Width and size.panelW <= D.PaneWidth,
				size.mode .. " width " .. size.panelW
			)
			eq(size.contentW, size.panelW - frame, size.mode .. " content")
		end
		local titleRow = measure(W.Title, PX.title) + b.RowGap
		for _, w in TEXTS.states do
			check(titleRow + measure(w, PX.meta) <= PILOT.contentW, "the title row can't hold " .. w)
		end
		check(measure(TWENTY, PX.meta) <= PASSENGER.contentW, "the 20-letter name is cut")
		for _, label in TEXTS.labels do
			check(
				measure(label, PX.meta) + b.RowGap + measure(TEXTS.values[2], PX.value) <= PILOT.contentW,
				"facts row, " .. label
			)
		end
		-- the clearance line has a row of its own under HEIGHT's
		check(measure(TEXTS.notes[1], PX.meta) <= PILOT.contentW, "the clearance line is cut")
		for _, half in TEXTS.halves do
			local cap = half.cap :: string
			local capW = math.max(b.KeyCapSize, math.ceil(measure(cap, PX.meta)) + 2 * S.KeyPaddingX)
			local need = measure(half.text, PX.action) + b.RowGap + capW + 2 * b.ChipPaddingX
			check(
				need <= PILOT.half,
				half.text .. " with its " .. cap .. " cap needs " .. need .. " in a " .. PILOT.half .. " Half"
			)
		end
		eq(PILOT.panelW, Kit.SkyCar.Screen.PanelWidth, "the boards' 288")
		eq(PILOT.panelW, PASSENGER.panelW, "the panel's width differs between a pilot's and a passenger's")
	end
)

-- each matrix screen's GUI
type Case = { name: string, screen: SkyCarHudLayout.Screen, m: ScreenMatrix.Screen, safe: ScreenMatrix.Insets }
local DESK: { Case } = {}
local TOUCH: { Case } = {}
for _, m in ScreenMatrix.Screens do
	local safe = ScreenMatrix.insets(m, D, Kit.MoonPanel.TopbarReference)
	local guiW, guiH = m.w - safe.left - safe.right, m.h - safe.top - safe.bottom
	local case: Case = {
		name = m.name,
		screen = {
			viewH = m.h,
			guiW = guiW,
			guiH = guiH,
			touch = m.touch,
			chatBottom = if m.touch then nil else CHAT_BOTTOM - safe.top,
		},
		m = m,
		safe = safe,
	}
	if m.touch and m.w > m.h then
		table.insert(TOUCH, case)
	elseif not m.touch then
		table.insert(DESK, case)
	end
end

test(
	"desktop: the lift HUD's slot, ScreenMargin in from the left, inside the GUI, under the chat where there is room",
	function()
		for _, c in DESK do
			for _, size in { PILOT, PASSENGER } do
				local p = SkyCarPilotHudLayout.place(c.screen, size, S, LiftHudLayout.panelSlot)
				local k = SkyCarPilotHudLayout.scale(c.screen.viewH, S)
				local m = D.ScreenMargin * k
				near(p.x, m, c.name .. ": ScreenMargin in from the left")
				near(p.w, size.panelW * k, c.name .. " width")
				check(p.y >= m - 1e-6 and p.y + p.h <= c.screen.guiH - m + 1e-6, c.name .. ": inside the GUI")
				local chat = c.screen.chatBottom
				if chat ~= nil and chat + m + p.h <= c.screen.guiH - m then
					check(p.y >= chat + m - 1e-6, c.name .. ": ScreenMargin under the chat")
				end
			end
		end
	end
)

local function overlaps(a: SkyCarPilotHudLayout.Rect, b: SkyCarPilotHudLayout.Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- the right menu column's left edge in GUI px, as the client reads it: `discs` present discs' extent in from the GUI's right
local function railLeftOf(c: Case, discs: number): number
	local jump = EdgeSlot.jumpRule(c.m.w, c.m.h, Kit.Player)
	local hud = math.clamp(c.m.h / D.ReferenceHeight, D.MinScale, D.MaxScale)
	return c.screen.guiW - EdgeSlot.extent(discs, c.screen.guiH, hud, D, jump.y - c.safe.top, c.safe.right)
end
local DISCS = #string.split(D.EdgeButtons, ",")

-- the first `n` discs of the rail present (the rest absent), as EdgeSlot.shown's map
local function presentFirst(n: number): { [string]: boolean }
	local shown: { [string]: boolean } = {}
	for i, disc in string.split(D.EdgeButtons, ",") do
		shown[disc] = i <= n
	end
	return shown
end
local function railHud(c: Case): number
	return math.clamp(c.m.h / D.ReferenceHeight, D.MinScale, D.MaxScale)
end
local function railTopOf(c: Case, discs: number): number
	local jump = EdgeSlot.jumpRule(c.m.w, c.m.h, Kit.Player)
	return EdgeSlot.top(
		D.EdgeButtons,
		presentFirst(discs),
		c.screen.guiH,
		railHud(c),
		D,
		jump.y - c.safe.top,
		c.safe.right
	)
end
-- every present disc's box in GUI px
local function railDiscs(c: Case, discs: number): { SkyCarPilotHudLayout.Rect }
	local jump = EdgeSlot.jumpRule(c.m.w, c.m.h, Kit.Player)
	local shown = presentFirst(discs)
	local out: { SkyCarPilotHudLayout.Rect } = {}
	for _, disc in string.split(D.EdgeButtons, ",") do
		local slot =
			EdgeSlot.place(D.EdgeButtons, disc, shown, c.screen.guiH, railHud(c), D, jump.y - c.safe.top, c.safe.right)
		if slot ~= nil and shown[disc] then
			table.insert(out, {
				x = c.screen.guiW - slot.inset - slot.size,
				y = c.screen.guiH / 2 - slot.rise - slot.size / 2,
				w = slot.size,
				h = slot.size,
			})
		end
	end
	return out
end
local BOARD_DISCS = 5 -- the boards' right menu column: five discs

local function gapK(k: number): number
	return D.RowGap * k
end

local function placement(c: Case, discs: number?): SkyCarPilotHudLayout.TouchPlacement
	local touch: SkyCarPilotHudLayout.TouchScreen = {
		viewH = c.m.h,
		guiW = c.screen.guiW,
		guiH = c.screen.guiH,
		railLeft = railLeftOf(c, if discs ~= nil then discs else DISCS),
		railTop = railTopOf(c, if discs ~= nil then discs else DISCS),
		thumb = SkyCarPilotHudLayout.thumbArea(c.m.w, c.m.h, c.safe, S),
	}
	local pillW = SkyCarPilotHudLayout.pillWidth(TEXTS, measure, PX, S)
	local toastW = measure(W.TurnBack, PX.action) + 2 * D.PanelPadding
	return SkyCarPilotHudLayout.touch(touch, pillW, toastW, S)
end

test(
	"touch: every control inside the GUI, none over another or over the thumbstick zone, targets 44 or more",
	function()
		for _, c in TOUCH do
			local t = placement(c)
			local named: { [string]: SkyCarPilotHudLayout.Rect } = {
				pill = t.pill,
				lock = t.lock,
				exit = t.exit,
				up = t.up,
				down = t.down,
				boost = t.boost,
				toast = t.toast,
			}
			local thumb = SkyCarPilotHudLayout.thumbArea(c.m.w, c.m.h, c.safe, S)
			local names = {}
			for name in named do
				table.insert(names, name)
			end
			table.sort(names)
			for i, a in names do
				local r = named[a]
				check(r.x >= -1e-6 and r.y >= -1e-6, c.name .. ": " .. a .. " off the GUI's top left")
				check(
					r.x + r.w <= c.screen.guiW + 1e-6 and r.y + r.h <= c.screen.guiH + 1e-6,
					c.name .. ": " .. a .. " off the GUI"
				)
				if a ~= "toast" and a ~= "pill" then
					check(r.h >= D.TargetHeight - 1e-6, c.name .. ": " .. a .. " under the target")
				end
				if a ~= "pill" and a ~= "toast" and a ~= "lock" and a ~= "exit" then
					check(not overlaps(r, thumb), c.name .. ": " .. a .. " over the thumbstick zone")
				end
				for j = i + 1, #names do
					local b = names[j]
					check(not overlaps(r, named[b]), c.name .. ": " .. a .. " overlaps " .. b)
				end
			end
			-- where the room between the zone and the column holds the toast it keeps clear of both; where it doesn't, it
			-- keeps clear of the column (checked above) and stands over the zone's edge
			if t.toast.w + D.RowGap * t.scale <= t.up.x - (thumb.x + thumb.w) then
				check(not overlaps(t.toast, thumb), c.name .. ": the toast over the thumbstick zone")
			end
		end
	end
)

test(
	"touch: BOOST stands on the GUI's bottom, UP and DOWN above it RowGap apart, the column RowGap off the right menu column",
	function()
		for _, c in TOUCH do
			local t = placement(c)
			local k = t.scale
			near(t.boost.y + t.boost.h, c.screen.guiH, c.name .. ": BOOST on the GUI's bottom")
			near(t.down.y + t.down.h + D.RowGap * k, t.boost.y, c.name .. ": DOWN over BOOST")
			near(t.up.y + t.up.h + D.RowGap * k, t.down.y, c.name .. ": UP over DOWN")
			near(t.up.w, Kit.SkyCar.Screen.ColumnWidth * k, c.name .. ": the column's width")
			near(
				t.boost.x + t.boost.w + D.RowGap * k,
				railLeftOf(c, DISCS),
				c.name .. ": RowGap left of the right menu column"
			)
		end
	end
)

test(
	"touch: the pill and the pair stand in the top corners; they join the column only where the pill would crowd them",
	function()
		for _, c in TOUCH do
			local t = placement(c)
			local k = t.scale
			near(t.pill.x, D.ScreenMargin * k, c.name .. ": the pill ScreenMargin from the left")
			near(t.pill.y, D.ScreenMargin * k, c.name .. ": the pill ScreenMargin from the top")
			near(t.pill.h, D.ButtonHeight * k, c.name .. ": the pill's height")
			if t.joined then
				near(t.exit.x, t.up.x, c.name .. ": EXIT joins the column")
				near(t.exit.y + t.exit.h + D.RowGap * k, t.up.y, c.name .. ": EXIT over UP")
				near(t.lock.y + t.lock.h + D.RowGap * k, t.exit.y, c.name .. ": LOCK over EXIT")
			else
				-- a rail disc reaching the pair's row puts the pair left of the rail, on the column's right edge; else the
				-- corner, ScreenMargin from the right
				local reached = railTopOf(c, DISCS) < (D.ScreenMargin + D.ButtonHeight + D.RowGap) * k
				near(
					t.exit.x + t.exit.w,
					if reached then t.up.x + t.up.w else c.screen.guiW - D.ScreenMargin * k,
					c.name .. ": EXIT's right edge"
				)
				near(t.lock.y, D.ScreenMargin * k, c.name .. ": LOCK on the top row")
				check(
					t.lock.x >= t.pill.x + t.pill.w + D.ButtonHeight * k - 1e-6,
					c.name .. ": the pair crowds the pill"
				)
			end
		end
	end
)

test(
	"touch: the toast sits RowGap under the pill, centred between the thumbstick zone and the column where it fits",
	function()
		for _, c in TOUCH do
			local t = placement(c)
			local k = t.scale
			near(t.toast.y, t.pill.y + t.pill.h + D.RowGap * k, c.name .. ": under the pill")
			local thumb = SkyCarPilotHudLayout.thumbArea(c.m.w, c.m.h, c.safe, S)
			local mid = (thumb.x + thumb.w + t.up.x) / 2
			if t.toast.x > D.ScreenMargin * k + 1e-6 and t.toast.w + gapK(k) <= t.up.x - (thumb.x + thumb.w) then
				near(t.toast.x + t.toast.w / 2, mid, c.name .. ": the toast's centre")
			end
			-- the pinned box is the shown toast centred in that room, as tall as it is and on the same row
			local box = SkyCarPilotHudLayout.toastBox(t.toast, t.toast.w - 20, t.toast.h)
			near(box.x + box.w / 2, t.toast.x + t.toast.w / 2, c.name .. ": the pinned toast's centre")
			near(box.y, t.toast.y, c.name .. ": the pinned toast's row")
		end
	end
)

-- the boards' phones: 844 x 390 and 667 x 375 with the notch phone's safe insets (47 each side, 21 below, the topbar 44)
local function boardPhone(w: number, h: number): Case
	local m: ScreenMatrix.Screen = { name = w .. "x" .. h, w = w, h = h, touch = true, phone = true, notch = true }
	local safe = ScreenMatrix.insets(m, D, Kit.MoonPanel.TopbarReference)
	local screen: SkyCarHudLayout.Screen = {
		viewH = h,
		guiW = w - safe.left - safe.right,
		guiH = h - safe.top - safe.bottom,
		touch = true,
		chatBottom = nil,
	}
	return { name = m.name, screen = screen, m = m, safe = safe }
end

test("the boards' 844 x 390 phone: the pill on the top row, the column's rows where the board draws them", function()
	local c = boardPhone(844, 390)
	local t = placement(c, BOARD_DISCS)
	check(t.joined, "the five discs reach the pair's row: the pair joins the column, clear of them")
	-- the board's screen px less the insets (47 across, 44 down): pill (63, 60), pair 597, UP 221, DOWN 273, BOOST 325
	near(t.pill.x, 63 - c.safe.left, "pill x")
	near(t.pill.y, 60 - c.safe.top, "pill y")
	near(t.boost.y, 325 - c.safe.top, "BOOST y")
	near(t.down.y, 273 - c.safe.top, "DOWN y")
	near(t.up.y, 221 - c.safe.top, "UP y")
end)

-- the column's span across in screen px (Parts section 2): 561 to 677 at 844 x 390, 806.3 to
-- 930.1 at 1024 x 768 (a touch tablet, no insets), each RowGap (scaled) off the right menu column (the 667 x 375 frame's
-- discs stand inside the notch's inset, which no phone can draw, so only the rule is tested there: the BOOST test). The board draws the
-- notch phones' discs ScreenMargin inside the notch's inset; the house rail (EdgeSlot.margin) stands flush to it, so there
-- the column stands that much further right, the same RowGap off the real rail
test("touch: the column stands by the board's rule at 844 x 390 and 1024 x 768", function()
	local tablet: Case = {
		name = "1024x768",
		screen = { viewH = 768, guiW = 1024, guiH = 768, touch = true, chatBottom = nil },
		m = { name = "1024x768", w = 1024, h = 768, touch = true, phone = false, notch = false },
		safe = { left = 0, top = 0, right = 0, bottom = 0 },
	}
	local cases: { { c: Case, left: number, right: number } } = {
		{ c = boardPhone(844, 390), left = 561, right = 677 },
		{ c = tablet, left = 806.3, right = 930.1 },
	}
	for _, case in cases do
		local t = placement(case.c, BOARD_DISCS)
		local hud = math.clamp(case.c.m.h / D.ReferenceHeight, D.MinScale, D.MaxScale)
		local flush = if case.c.safe.right > 0 then D.ScreenMargin * hud else 0
		local left, right = t.up.x + case.c.safe.left, t.up.x + t.up.w + case.c.safe.left
		check(math.abs(left - flush - case.left) < 0.15, case.c.name .. ": the column's left edge " .. left)
		check(math.abs(right - flush - case.right) < 0.15, case.c.name .. ": the column's right edge " .. right)
	end
end)

test(
	"touch: no control stands over a rail disc, with every disc present, on the matrix and the boards' phones",
	function()
		local cases: { Case } = { boardPhone(844, 390), boardPhone(667, 375) }
		for _, c in TOUCH do
			table.insert(cases, c)
		end
		for _, c in cases do
			for _, discs in { DISCS, BOARD_DISCS } do
				local t = placement(c, discs)
				local controls: { [string]: SkyCarPilotHudLayout.Rect } =
					{ pill = t.pill, lock = t.lock, exit = t.exit, up = t.up, down = t.down, boost = t.boost }
				for name, rect in controls do
					for i, disc in railDiscs(c, discs) do
						check(
							not overlaps(rect, disc),
							c.name .. " with " .. discs .. " discs: " .. name .. " is under disc " .. i
						)
					end
				end
			end
		end
	end
)

test("the boards' 667 x 375 phone joins LOCK and EXIT to the column, with the board's insets and without", function()
	local t = placement(boardPhone(667, 375), BOARD_DISCS)
	check(t.joined, "the pair stayed on the top row (insets)")
	check(t.lock.y < t.exit.y and t.exit.y < t.up.y, "LOCK over EXIT over UP")
	local bare = boardPhone(667, 375)
	local m: ScreenMatrix.Screen =
		{ name = "667x375 bare", w = 667, h = 375, touch = true, phone = true, notch = false }
	local safe = ScreenMatrix.insets(m, D, Kit.MoonPanel.TopbarReference)
	bare = {
		name = m.name,
		screen = { viewH = 375, guiW = 667 - safe.left - safe.right, guiH = 375 - safe.top - safe.bottom, touch = true },
		m = m,
		safe = safe,
	}
	check(placement(bare, BOARD_DISCS).joined, "the pair stayed on the top row (no insets)")
end)

test("the readout pill: SectionGap each side and between its parts, the widest state word reserved", function()
	local b = S.base
	local state = SkyCarPilotHudLayout.stateWidth(TEXTS, measure, PX)
	for _, word in TEXTS.states do
		check(measure(word, PX.heading) <= state + 1e-6, "the state slot is narrower than " .. word)
	end
	local label = math.max(measure(W.Speed, PX.meta), measure(W.Height, PX.meta))
	local value = math.max(measure(TEXTS.values[1], PX.value), measure(TEXTS.values[2], PX.value))
	local fact = label + b.RowGap + value
	local w = SkyCarPilotHudLayout.pillWidth(TEXTS, measure, PX, S)
	local column = math.max(fact, measure(TEXTS.notes[1], PX.meta))
	eq(w, math.ceil(5 * b.SectionGap + state + b.Hairline + fact + column), "the pill's width")
end)

test(
	"the readout pill: HEIGHT's column with the line fits the pill with room at the top and bottom, without it is one row",
	function()
		local shown = SkyCarPilotHudLayout.pillColumnHeight(S, true)
		local hidden = SkyCarPilotHudLayout.pillColumnHeight(S, false)
		eq(hidden, S.base.ValueRowHeight, "hidden: HEIGHT's row alone, no gap")
		eq(shown, S.base.ValueRowHeight + S.base.TightGap + S.LabelHeight, "shown: the row, TightGap, the line")
		check(shown < S.base.ButtonHeight, "the two lines touch the pill's top or bottom")
		local note = measure(TEXTS.notes[1], PX.meta)
		local w = SkyCarPilotHudLayout.pillWidth(TEXTS, measure, PX, S)
		local state = SkyCarPilotHudLayout.stateWidth(TEXTS, measure, PX)
		check(w >= 5 * S.base.SectionGap + state + S.base.Hairline + note, "the pill is narrower than the line")
	end
)

print(passed .. " passed, " .. #failed .. " failed")
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
