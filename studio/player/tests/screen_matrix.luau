--!strict
-- The HUD's screen-size matrix for the offline layout tests, a helper (not a test): the screens of
-- docs/ops/ui-loop.md stage 2, the windows the user played in (brief 61 item 141's 1000x585 and its 1510x855 viewport),
-- the hall DJ panel's breakpoints (studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_layout.luau's CASES), the
-- rail's screens (studio/player/tests/edge.luau's SCREENS and MATRIX), touch tablets, landscape phones and a portrait
-- phone. Each is its viewport's width and height (which set the HUD scale), whether the touch controls show, and the
-- device's safe insets; the topbar's inset is the caller's (Kit.MoonPanel.TopbarReference), added on top.
--   ScreenMatrix.Screens                     the screens: { name, w, h, touch, side, bottom }
--   ScreenMatrix.insets(screen, topbar) -> Insets   its safe insets: side on the left and right, bottom, and topbar
local ScreenMatrix = {}

export type Screen = { name: string, w: number, h: number, touch: boolean, side: number, bottom: number }
export type Insets = { left: number, top: number, right: number, bottom: number }

-- the notch phone's safe insets in landscape (ui-loop's phone: 47 px sides, 21 px bottom), Roblox's, not a Kit value
local NOTCH_SIDE, NOTCH_BOTTOM = 47, 21

local function screen(name: string, w: number, h: number, touch: boolean, side: number?, bottom: number?): Screen
	return table.freeze({
		name = name,
		w = w,
		h = h,
		touch = touch,
		side = if side ~= nil then side else 0,
		bottom = if bottom ~= nil then bottom else 0,
	})
end

ScreenMatrix.Screens = table.freeze({
	screen("1920x1080", 1920, 1080, false),
	screen("1510x855 capture", 1510, 855, false),
	screen("1366x768", 1366, 768, false),
	screen("1280x720", 1280, 720, false),
	screen("1280x640", 1280, 640, false),
	screen("1280x600", 1280, 600, false),
	screen("1199x900", 1199, 900, false),
	screen("1024x768", 1024, 768, false),
	screen("1000x585", 1000, 585, false),
	screen("667x375 mouse", 667, 375, false),
	screen("1366x1024 touch", 1366, 1024, true),
	screen("1024x768 touch", 1024, 768, true),
	screen("844x390 phone", 844, 390, true, NOTCH_SIDE, NOTCH_BOTTOM),
	screen("667x375 phone", 667, 375, true),
	screen("640x360 phone", 640, 360, true),
	screen("390x844 portrait", 390, 844, true),
})

function ScreenMatrix.insets(s: Screen, topbar: number): Insets
	return { left = s.side, top = topbar, right = s.side, bottom = s.bottom }
end

return table.freeze(ScreenMatrix)
