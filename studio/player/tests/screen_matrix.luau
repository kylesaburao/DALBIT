--!strict
-- The HUD's screen-size matrix for the offline layout tests, a helper (not a test): the screens of
-- docs/ops/ui-loop.md stage 2, the windows the user played in (brief 61 item 141's 1000x585 and its 1510x855 viewport),
-- the hall DJ panel's breakpoints (studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_layout.luau's CASES), the
-- rail's screens (studio/player/tests/edge.luau's SCREENS and MATRIX), touch tablets, landscape phones and a portrait
-- phone. Each is its viewport's width and height (which set the HUD scale), whether the touch controls show, whether it
-- is a phone (its topbar is the phone boards') and whether it has a notch (its safe insets are the notch phone's). Every
-- inset is Kit's (brief 61 item 183): the caller passes Kit.Display and the desktop topbar (Kit.MoonPanel.TopbarReference).
--   ScreenMatrix.Screens                         the screens: { name, w, h, touch, phone, notch }
--   ScreenMatrix.insets(screen, D, topbar) -> Insets   its safe insets: the notch's (D.NotchSide each side, D.NotchBottom)
--                                                or none, and its topbar on top (D.TopbarPhone on a phone, else `topbar`)
local ScreenMatrix = {}

export type Screen = { name: string, w: number, h: number, touch: boolean, phone: boolean, notch: boolean }
export type Insets = { left: number, top: number, right: number, bottom: number }
-- Kit.Display's values the insets read
export type Display = { NotchSide: number, NotchBottom: number, TopbarPhone: number }

-- the devices: a desktop or laptop window, a touch tablet, a phone, a notch phone
local KIND = table.freeze({ Desk = "Desk", Tablet = "Tablet", Phone = "Phone", Notch = "Notch" })

local function screen(name: string, w: number, h: number, kind: string): Screen
	return table.freeze({
		name = name,
		w = w,
		h = h,
		touch = kind ~= KIND.Desk,
		phone = kind == KIND.Phone or kind == KIND.Notch,
		notch = kind == KIND.Notch,
	})
end

ScreenMatrix.Screens = table.freeze({
	screen("1920x1080", 1920, 1080, KIND.Desk),
	screen("1510x855 capture", 1510, 855, KIND.Desk),
	screen("1440x900", 1440, 900, KIND.Desk),
	screen("1366x768", 1366, 768, KIND.Desk),
	screen("1280x720", 1280, 720, KIND.Desk),
	screen("1280x640", 1280, 640, KIND.Desk),
	screen("1280x600", 1280, 600, KIND.Desk),
	screen("1199x900", 1199, 900, KIND.Desk),
	screen("1024x768", 1024, 768, KIND.Desk),
	screen("1000x585", 1000, 585, KIND.Desk),
	screen("667x375 mouse", 667, 375, KIND.Desk),
	screen("1366x1024 touch", 1366, 1024, KIND.Tablet),
	screen("1024x768 touch", 1024, 768, KIND.Tablet),
	screen("844x390 phone", 844, 390, KIND.Notch),
	screen("667x375 phone", 667, 375, KIND.Phone),
	screen("640x360 phone", 640, 360, KIND.Phone),
	screen("390x844 portrait", 390, 844, KIND.Phone),
})

function ScreenMatrix.insets(s: Screen, D: Display, topbar: number): Insets
	local side = if s.notch then D.NotchSide else 0
	return {
		left = side,
		top = if s.phone then D.TopbarPhone else topbar,
		right = side,
		bottom = if s.notch then D.NotchBottom else 0,
	}
end

return table.freeze(ScreenMatrix)
