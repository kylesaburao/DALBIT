--!strict
-- Offline test of where the hall DJ panel fits beside the right-edge rail and inside the safe insets
-- (DalbitMix/MixPanelFit.luau, brief 61 items 155 and 158) on Kit's own Kit.Display. Each test names the failure it
-- catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_fit.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one
-- line per test and the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixPanelConfig = require("../MixPanelConfig")
local MixPanelFit = require("../MixPanelFit")

local D = Kit.Display
local TABS_W = MixPanelConfig.Tabs.Width
-- the Phone board's notch phone: its safe insets, px (Kit.Display's NotchSide and NotchBottom)
local NOTCH: MixPanelFit.Safe = { left = D.NotchSide, right = D.NotchSide, bottom = D.NotchBottom }

local passed, failed = 0, 0
local function expect(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end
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

-- a rail of `columns` edge discs at scale 1 ButtonGap apart, ScreenMargin in from the right edge
local function railOf(columns: number): number
	return D.ScreenMargin + columns * D.ButtonSize + (columns - 1) * D.ButtonGap
end

test("clear: one edge disc at scale 1 by default, else the rail given, each with ButtonGap to the panel", function()
	expect(MixPanelFit.clear(D, nil) == D.ScreenMargin + D.ButtonSize + D.ButtonGap, "the default disc column")
	expect(MixPanelFit.clear(D, 200) == 200 + D.ButtonGap, "a given rail")
	-- brief 61 item 183.1: every Kit size scales with the HUD, the gap to the rail and the default disc column too
	local hud = D.MaxScale
	local tolerance = 1e-9 -- float rounding of the scaled sums
	expect(
		math.abs(MixPanelFit.clear(D, 200, hud) - (200 + D.ButtonGap * hud)) < tolerance,
		"a given rail at the HUD scale"
	)
	expect(
		math.abs(MixPanelFit.clear(D, nil, hud) - (D.ScreenMargin + D.ButtonSize + D.ButtonGap) * hud) < tolerance,
		"the default disc column at the HUD scale"
	)
	expect(
		MixPanelFit.fullMinWidth(D, nil)
			== MixPanelConfig.Full.Width + MixPanelConfig.Full.Left + D.ScreenMargin + D.ButtonSize + D.ButtonGap,
		"the full panel's narrowest screen: the panel, its left (the Main board's), the disc's margin, the disc, its gap"
	)
	expect(MixPanelFit.fullMinWidth(D, railOf(2)) > MixPanelFit.fullMinWidth(D, nil), "a wider rail needs more width")
end)

test("phone: the landscape phones are, the tablets and laptops are not, with one rail column or two", function()
	for _, w in { 844, 667 } do
		expect(MixPanelFit.phone(w, D, nil), w .. " px wide is a phone")
	end
	for _, w in { 1000, 1024, 1280, 1366, 1510, 1920 } do
		expect(not MixPanelFit.phone(w, D, nil), w .. " px wide is not a phone")
		expect(not MixPanelFit.phone(w, D, railOf(2)), w .. " px wide is not a phone with two rail columns")
	end
	local edge = TABS_W + D.ScreenMargin + MixPanelFit.clear(D, nil)
	expect(not MixPanelFit.phone(edge, D, nil), "the Tablet panel just fits beside the rail")
	expect(MixPanelFit.phone(edge - 1, D, nil), "one px less is a phone")
end)

test("room: beside the rail off a phone; inside the safe insets (ScreenMargin at least) on one", function()
	local left, room = MixPanelFit.tabsRoom(1024, D, nil, nil)
	expect(left == D.ScreenMargin and room == 1024 - D.ScreenMargin - MixPanelFit.clear(D, nil), "a tablet's room")
	left, room = MixPanelFit.tabsRoom(1024, D, nil, NOTCH)
	expect(left == D.ScreenMargin, "off a phone the safe insets leave the room beside the rail")
	left, room = MixPanelFit.tabsRoom(844, D, nil, NOTCH)
	expect(left == NOTCH.left and room == TABS_W, "the notch phone: the Tablet board's 750 inside its side insets")
	left, room = MixPanelFit.tabsRoom(667, D, nil, nil)
	expect(left == D.ScreenMargin and room == 667 - 2 * D.ScreenMargin, "a phone with no notch: ScreenMargin each side")
	left, room = MixPanelFit.tabsRoom(667, D, nil, { left = 1, right = 1, bottom = 1 })
	expect(left == D.ScreenMargin and room == 667 - 2 * D.ScreenMargin, "an inset under ScreenMargin keeps the margin")
end)

test("bottom: ScreenMargin, or the bottom safe inset where it is more", function()
	expect(MixPanelFit.bottom(D, nil) == D.ScreenMargin, "no insets")
	expect(MixPanelFit.bottom(D, NOTCH) == math.max(D.ScreenMargin, NOTCH.bottom), "the notch phone's home bar")
end)

-- R2-DJ-2: the phone boards' panel starts under the topbar's band at MixPanelConfig.Tabs.Top whatever inset the device
-- reports (a Play run drew it at y 34, in the band); 315 tall at 667 x 375 and the Tablet board's 325 where that fits
test(
	"height: the PhoneCompact board's 315 under the topbar at 667 x 375; the Tablet board's 325 where it fits",
	function()
		local tabs = MixPanelConfig.Tabs
		local h, top = MixPanelFit.tabsHeight(375, D, nil)
		expect(
			h == tabs.MinHeight and top == tabs.Top,
			`667 x 375: {h} tall from y {top}, not 315 from the boards' top`
		)
		expect(375 - top - h == D.ScreenMargin, "667 x 375: not ScreenMargin over the bottom")
		h, top = MixPanelFit.tabsHeight(390, D, NOTCH)
		expect(
			h == tabs.Height and 390 - NOTCH.bottom - h == top,
			`the notch phone: {h} tall, not 325 from the boards' top`
		)
		h = MixPanelFit.tabsHeight(768, D, nil)
		expect(h == tabs.Height, "a tablet keeps the Tablet board's 325")
		h = MixPanelFit.tabsHeight(300, D, nil)
		expect(h == tabs.MinHeight, "never under the shortest the tab content fits")
	end
)

-- the director's call 3: the top is the larger of the boards' Tabs.Top and the device's real topbar band (HudViewport),
-- never a fixed number alone
test(
	"height: under a topbar band deeper than the boards' the panel starts under it and shortens, never under MinHeight",
	function()
		local tabs = MixPanelConfig.Tabs
		for _, band in { 0, 36, tabs.Top } do
			local h, top = MixPanelFit.tabsHeight(390, D, NOTCH, band)
			expect(top == tabs.Top and h == tabs.Height, `a {band} px band: {h} tall from y {top}`)
		end
		local deep = tabs.Top + 14
		local h, top = MixPanelFit.tabsHeight(390, D, NOTCH, deep)
		local room = 390 - NOTCH.bottom - deep
		expect(top == deep and h == math.max(room, tabs.MinHeight), `a {deep} px band: {h} tall from y {top}`)
		h, top = MixPanelFit.tabsHeight(375, D, nil, deep)
		expect(top == deep and h == tabs.MinHeight, `667 x 375 under a {deep} px band: {h} tall from y {top}`)
	end
)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("mix_panel_fit: " .. failed .. " failed")
end
