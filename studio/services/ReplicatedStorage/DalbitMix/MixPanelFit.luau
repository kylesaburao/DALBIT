--!strict
-- MixPanelFit: where the hall player DJ panel fits among the screen's right-edge rail and the device's safe insets (brief 61
-- items 155 and 158; the Tablet, Phone and PhoneCompact boards in docs/detail-notes/61/dj-ui/). Pure Luau, no Roblox API;
-- requires MixPanelConfig. MixPanelLayout places the panel by it; MixPanel's client decides by it whether the open panel
-- covers the rail. Every length is screen px.
--   rail      the px from the screen's right edge to the rail's left edge (the client's: the safe inset on the right and
--             EdgeSlot.extent of the discs present, whose edge column stands at EdgeSlot.margin of that inset and
--             ScreenMargin), nil for one edge disc at scale 1 ScreenMargin in, with no safe inset
--   safe      the device's safe insets (left, right, bottom; the board's notch phone draws Kit.Display's NotchSide and
--             NotchBottom), nil for none
--   hud       the HUD scale (SettingsRules.scale) every Kit size here scales by (brief 61 item 183.1), nil for 1
--   MixPanelFit.clear(display, rail, hud) -> number     the px the panel keeps clear at the right: the rail and ButtonGap
--                                                       at the HUD scale
--   MixPanelFit.fullMinWidth(display, rail, hud) -> number   the narrowest screen the full panel fits at scale 1: the panel,
--                                                       MixPanelConfig.Full.Left at the left and the clear right
--   MixPanelFit.phone(width, display, rail, hud) -> boolean  a phone: the Tablet board's panel (MixPanelConfig.Tabs.Width) no
--                                                       longer fits between ScreenMargin and the rail. While the panel is
--                                                       open on a phone the rail shows only the DECKS disc (the panel's
--                                                       own, in its header) and the panel takes the screen's width
--   MixPanelFit.tabsRoom(width, display, rail, safe, hud) -> (left, room)   the tabs panel's room: on a phone the width inside
--                                                       the safe insets (at least ScreenMargin each side), else from
--                                                       ScreenMargin to the clear right
--   MixPanelFit.bottom(display, safe) -> number         the panel's gap to the screen's bottom: ScreenMargin, or the safe
--                                                       inset where it is more
--   MixPanelFit.tabsHeight(height, display, safe, topbar?) -> (h, top)   the tabs panel's height at scale 1 and the top
--                                                       it may not pass: the larger of MixPanelConfig.Tabs.Top (the phone
--                                                       boards' topbar band) and topbar (the device's real band, px from
--                                                       the screen's top: HudViewport.topbar):
--                                                       the Tablet board's Tabs.Height where the screen holds it under
--                                                       that top, else the room between it and the bottom, never under
--                                                       Tabs.MinHeight (the PhoneCompact board's 315 at 667 x 375)
-- Types: Spacing, Safe. ModuleScript at ReplicatedStorage.DalbitMix.MixPanelFit. Tested by tests/mix_panel_fit.luau.
local MixPanelConfig = require("./MixPanelConfig")

export type Spacing = { ScreenMargin: number, ButtonSize: number, ButtonGap: number }
export type Safe = { left: number, right: number, bottom: number }

local MixPanelFit = {}

function MixPanelFit.clear(display: Spacing, rail: number?, hud: number?): number
	local s = if hud ~= nil then hud else 1
	local width = if rail ~= nil then rail else (display.ScreenMargin + display.ButtonSize) * s
	return width + display.ButtonGap * s
end

function MixPanelFit.fullMinWidth(display: Spacing, rail: number?, hud: number?): number
	return MixPanelConfig.Full.Width + MixPanelConfig.Full.Left + MixPanelFit.clear(display, rail, hud)
end

function MixPanelFit.phone(width: number, display: Spacing, rail: number?, hud: number?): boolean
	return width - display.ScreenMargin - MixPanelFit.clear(display, rail, hud) < MixPanelConfig.Tabs.Width
end

function MixPanelFit.tabsRoom(
	width: number,
	display: Spacing,
	rail: number?,
	safe: Safe?,
	hud: number?
): (number, number)
	local margin = display.ScreenMargin
	if not MixPanelFit.phone(width, display, rail, hud) then
		return margin, width - margin - MixPanelFit.clear(display, rail, hud)
	end
	local left = if safe ~= nil then math.max(margin, safe.left) else margin
	local right = if safe ~= nil then math.max(margin, safe.right) else margin
	return left, width - left - right
end

function MixPanelFit.bottom(display: Spacing, safe: Safe?): number
	return if safe ~= nil then math.max(display.ScreenMargin, safe.bottom) else display.ScreenMargin
end

function MixPanelFit.tabsHeight(height: number, display: Spacing, safe: Safe?, topbar: number?): (number, number)
	local tabs = MixPanelConfig.Tabs
	local top = math.max(tabs.Top, if topbar ~= nil then topbar else 0)
	local room = height - top - MixPanelFit.bottom(display, safe)
	return math.clamp(room, tabs.MinHeight, tabs.Height), top
end

return table.freeze(MixPanelFit)
