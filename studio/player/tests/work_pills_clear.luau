--!strict
-- Offline test: the shift's pills (WorkPills: ON SHIFT, the work goal, the work line) stand clear of an open edge panel,
-- placed by MoonRules.toastX as the FIRST NIGHT pill is: the pill's right end is at least ButtonGap (at the HUD scale) left
-- of the panel's left edge and its left end at least ScreenMargin in, on the desktop viewport of the capture and a landscape
-- phone, for pills as wide as the strip allows (MoonRules.toastRoom). The panel is Kit.MoonPanel.PanelWidth wide at the
-- screen's right edge. With no panel open the pill is centred. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/work_pills_clear.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("./kit_arg").load(...)
local MoonRules = require("../client/MoonRules")
local ScreenMatrix = require("./screen_matrix")

local D = Kit.Display
local PLACE = { ScreenMargin = D.ScreenMargin, ButtonGap = D.ButtonGap }
local DESKTOP = "1115x658 studio viewport"
local SCREENS = table.clone(ScreenMatrix.Screens)
table.insert(SCREENS, { name = DESKTOP, w = 1115, h = 658, touch = false, phone = false, notch = false })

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

local function screenCase(name: string): ScreenMatrix.Screen
	for _, screen in SCREENS do
		if screen.name == name then
			return screen
		end
	end
	error("no screen " .. name)
end

local function check(name: string)
	local screen = screenCase(name)
	local s = math.clamp(screen.h / D.ReferenceHeight, D.MinScale, D.MaxScale)
	local panelLeft = screen.w - Kit.MoonPanel.PanelWidth * s
	local room = MoonRules.toastRoom(screen.w, panelLeft, s, PLACE)
	assert(room > 0, name .. ": the strip left of the panel has room")
	for _, w in { room / 4, room / 2, room } do
		local x = MoonRules.toastX(screen.w, w, panelLeft, s, PLACE)
		local clear = panelLeft - (x + w / 2)
		assert(
			clear >= D.ButtonGap * s - 1e-6,
			string.format(
				"%s: a pill %.1f wide clears the panel by %.2f px, at least %.2f",
				name,
				w,
				clear,
				D.ButtonGap * s
			)
		)
		assert(
			x - w / 2 >= D.ScreenMargin * s - 1e-6,
			string.format("%s: the pill's left end %.1f is in", name, x - w / 2)
		)
	end
end

test("1115x658 desktop: a pill clears the open panel by Kit.Display.ButtonGap", function()
	check(DESKTOP)
end)
test("667x375 phone: a pill clears the open panel by Kit.Display.ButtonGap", function()
	check("667x375 phone")
end)
test("no panel open: the pill is centred", function()
	local screen = screenCase(DESKTOP)
	assert(MoonRules.toastX(screen.w, 200, nil, 1, PLACE) == screen.w / 2, "centred")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
