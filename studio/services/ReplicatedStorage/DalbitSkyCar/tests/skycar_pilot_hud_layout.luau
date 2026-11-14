--!strict
-- Offline tests for the player sky car's flying screens' sizes and places (ReplicatedStorage.DalbitSkyCar.
-- SkyCarPilotHudLayout; brief 69, the boards docs/ui-spec/player-sky-car/Pilot.dc.html and Parts.dc.html) on Kit's own
-- values and the HUD face's measured widths, over the screen matrix. They catch: a panel height off the boards' anatomy
-- (188 pilot, 148 passenger, the sheet's), a panel narrower than its words plus the house padding in any state (the
-- longest state word, a 20-letter pilot name, three-digit speed and four-digit height, a Half button's words with the
-- SPACE cap), a pilot panel off the lift HUD's slot or over the chat's box; on the touch screens a control outside the
-- GUI, two of them overlapping (the pill, LOCK and EXIT, UP, DOWN, BOOST, the toast), one over Roblox's thumbstick zone,
-- BOOST off the GUI's bottom or off the RUN disc's column, a column button under the 44 px target, LOCK and EXIT that
-- stay on the top row where they would crowd the pill, and a toast off the middle of the room between the thumbstick
-- zone and the column.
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
local S = SkyCarPilotHudLayout.spec(D, Kit.Lifts.Hud, Kit.SkyCar.Screen, Kit.Player)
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
}
local PILOT = SkyCarPilotHudLayout.size("Pilot", TEXTS, measure, PX, S)
local PASSENGER = SkyCarPilotHudLayout.size("Passenger", TEXTS, measure, PX, S)

test("the sheet's height is the boards' anatomy: 188 for the pilot, 148 for a passenger", function()
	eq(SkyCarPilotHudLayout.sheetHeight("Pilot", S), 188, "the pilot panel's sheet")
	eq(SkyCarPilotHudLayout.sheetHeight("Passenger", S), 148, "the passenger panel's sheet")
	eq(PILOT.panelH, PILOT.sheetH + 2 * D.RingWidth, "the edge line outside the sheet")
end)

test(
	"the width holds every state's words: the title row, a 20-letter name, the facts, each Half's words and cap",
	function()
		local b = S.base
		local frame = 2 * (b.RingWidth + b.PanelPadding)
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

local function placement(c: Case): SkyCarPilotHudLayout.TouchPlacement
	local jump = EdgeSlot.jumpRule(c.m.w, c.m.h, Kit.Player)
	local touch: SkyCarPilotHudLayout.TouchScreen = {
		viewH = c.m.h,
		guiW = c.screen.guiW,
		guiH = c.screen.guiH,
		jump = { x = jump.x - c.safe.left, y = jump.y - c.safe.top, w = jump.size, h = jump.size },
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
			check(not overlaps(t.toast, thumb), c.name .. ": the toast over the thumbstick zone")
		end
	end
)

test(
	"touch: BOOST stands on the GUI's bottom, UP and DOWN above it RowGap apart, the column RowGap off the RUN disc",
	function()
		for _, c in TOUCH do
			local t = placement(c)
			local k = t.scale
			near(t.boost.y + t.boost.h, c.screen.guiH, c.name .. ": BOOST on the GUI's bottom")
			near(t.down.y + t.down.h + D.RowGap * k, t.boost.y, c.name .. ": DOWN over BOOST")
			near(t.up.y + t.up.h + D.RowGap * k, t.down.y, c.name .. ": UP over DOWN")
			near(t.up.w, Kit.SkyCar.Screen.ColumnWidth * k, c.name .. ": the column's width")
			local jump = EdgeSlot.jumpRule(c.m.w, c.m.h, Kit.Player)
			local hud = math.clamp(c.m.h / D.ReferenceHeight, D.MinScale, D.MaxScale)
			local runLeft = jump.x - c.safe.left - Kit.Player.SprintDiscGap * jump.size - D.ButtonSize * hud
			near(t.boost.x + t.boost.w + D.RowGap * k, runLeft, c.name .. ": RowGap left of the RUN disc")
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
				near(
					t.exit.x + t.exit.w + D.ScreenMargin * k,
					c.screen.guiW,
					c.name .. ": EXIT ScreenMargin from the right"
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
			if t.toast.x > D.ScreenMargin * k + 1e-6 then
				near(t.toast.x + t.toast.w / 2, mid, c.name .. ": the toast's centre")
			end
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

test(
	"the boards' 844 x 390 phone: the pill and the pair on the top row, the column's rows where the board draws them",
	function()
		local c = boardPhone(844, 390)
		local t = placement(c)
		check(not t.joined, "the pair joined the column")
		-- the board's screen px less the insets (47 across, 44 down): pill (63, 60), pair 597, UP 221, DOWN 273, BOOST 325
		near(t.pill.x, 63 - c.safe.left, "pill x")
		near(t.pill.y, 60 - c.safe.top, "pill y")
		near(t.lock.x, 597 - c.safe.left - (597 - c.safe.left - t.lock.x), "lock x")
		near(t.boost.y, 325 - c.safe.top, "BOOST y")
		near(t.down.y, 273 - c.safe.top, "DOWN y")
		near(t.up.y, 221 - c.safe.top, "UP y")
		near(t.exit.x + t.exit.w, 781 - c.safe.left, "EXIT's right edge: ScreenMargin in from the safe area's right")
	end
)

test("the boards' 667 x 375 phone joins LOCK and EXIT to the column", function()
	local t = placement(boardPhone(667, 375))
	check(t.joined, "the pair stayed on the top row")
	check(t.lock.y < t.exit.y and t.exit.y < t.up.y, "LOCK over EXIT over UP")
end)

test("the desktop toast: centred, ScreenMargin under the top, PillToastHeight tall", function()
	for _, c in DESK do
		local r = SkyCarPilotHudLayout.bandToast(c.screen.guiW, 160, c.screen.viewH, S)
		local k = SkyCarPilotHudLayout.scale(c.screen.viewH, S)
		near(r.x + r.w / 2, c.screen.guiW / 2, c.name .. ": centred")
		near(r.y, D.ScreenMargin * k, c.name .. ": ScreenMargin down")
		near(r.h, D.PillToastHeight * k, c.name .. ": the toast's height")
	end
end)

print(passed .. " passed, " .. #failed .. " failed")
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
