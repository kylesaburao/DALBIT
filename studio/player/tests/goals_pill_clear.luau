--!strict
-- Offline test: the FIRST NIGHT pill stands clear of the sky car panel (and the lift HUD, which take the same slot) on a
-- phone landscape, a notch phone and a desktop. The pill is its widest realistic words (GoalsConfig's pill words for the
-- longest step) and the HIDE chip in one row, measured by the HUD face's widths; the panel is SkyCarHudLayout.place in
-- LiftHudLayout.panelSlot at the lift HUD's least width. Values come from Kit. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/goals_pill_clear.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("./kit_arg").load(...)
local GoalsConfig = require("../../services/ReplicatedStorage/DalbitGoals/GoalsConfig")
local GoalsPillRules = require("../client/GoalsPillRules")
local HudFontMetrics = require("../client/HudFontMetrics")
local HudTypeRules = require("../client/HudTypeRules")
local LiftHudLayout = require("../../lifts/client/LiftHudLayout")
local ScreenMatrix = require("./screen_matrix")
local SkyCarHudLayout = require("../../services/ReplicatedStorage/DalbitSkyCar/SkyCarHudLayout")

local D = Kit.Display
local LIFT = Kit.Lifts.Hud
local WORDS = GoalsConfig.Words
local PLACE: GoalsPillRules.Place = { ScreenMargin = D.ScreenMargin, ButtonGap = D.ButtonGap }
local STRIP: GoalsPillRules.Strip =
	{ Left = LIFT.Side == LiftHudLayout.Side.Left, Width = LIFT.Width, MinScale = D.PanelMinScale }
local SKY = SkyCarHudLayout.spec(D, LIFT)

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function boxW(text: string, px: number): number
	return HudTypeRules.box(text, px, HudFontMetrics.width) + 2 * D.ChipPaddingX
end

-- the row's width in GUI units for one pill text: the pill, RowGap, the HIDE chip
local function rowW(text: string): number
	return boxW(text, D.LabelTextSize) + D.RowGap + boxW(WORDS.Hide, D.ChipTextSize)
end

local function widestRow(): number
	local widest = 0
	for _, step in GoalsConfig.FirstOrder do
		local text = string.format(
			WORDS.Pill,
			WORDS.First,
			#GoalsConfig.FirstOrder,
			#GoalsConfig.FirstOrder,
			GoalsConfig.First[step].words
		)
		widest = math.max(widest, rowW(text))
	end
	return widest
end

local function screenCase(name: string): ScreenMatrix.Screen
	for _, screen in ScreenMatrix.Screens do
		if screen.name == name then
			return screen
		end
	end
	error("no screen " .. name)
end

local function check(name: string)
	local screen = screenCase(name)
	local insets = ScreenMatrix.insets(screen, D, Kit.MoonPanel.TopbarReference)
	local guiW, guiH = screen.w - insets.left - insets.right, screen.h - insets.top - insets.bottom
	local s = math.clamp(screen.h / D.ReferenceHeight, D.MinScale, D.MaxScale)
	local w = widestRow() * s
	local x = GoalsPillRules.centreX(guiW, w, nil, s, PLACE, STRIP)
	local at = SkyCarHudLayout.place(
		{ viewH = screen.h, guiW = guiW, guiH = guiH, touch = screen.touch, chatBottom = nil },
		LIFT.Width,
		D.ButtonHeight,
		SKY,
		LiftHudLayout.panelSlot
	)
	local clear = (x - w / 2) - (at.x + at.w)
	assert(
		clear >= D.ButtonGap,
		string.format("%s: the pill clears the panel by %.1f px, at least %d", name, clear, D.ButtonGap)
	)
	assert(
		x + w / 2 <= guiW - D.ScreenMargin * s,
		string.format("%s: the pill's right end %.1f stays on the screen", name, x + w / 2)
	)
end

test("667x375 phone: the widest pill row clears the sky car panel by Kit.Display.ButtonGap", function()
	check("667x375 phone")
end)
test("844x390 notch phone: the widest pill row clears the sky car panel by Kit.Display.ButtonGap", function()
	check("844x390 phone")
end)
test("1920x1080 desktop: the widest pill row clears the sky car panel by Kit.Display.ButtonGap", function()
	check("1920x1080")
end)
test("a wide screen keeps the pill centred; no strip keeps it centred", function()
	assert(GoalsPillRules.centreX(1000, 100, nil, 1, PLACE, STRIP) == 500, "centred past the strip")
	assert(GoalsPillRules.centreX(300, 200, nil, 1, PLACE, nil) == 150, "no strip: centred")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
