--!strict
-- GoalsPillRules: where the FIRST NIGHT pill sits and when it shows. Pure Luau on numbers, no Roblox API: the values are
-- passed in. The pill is centred on the screen or in the strip left of an open panel (MoonRules.toastX, so it clears the
-- panel as the toast does), and stands ButtonGap clear of the lift slot's strip (the lift HUD and the sky car panel take
-- LiftHudLayout.panelSlot: ScreenMargin in from their Side edge, Width wide at least, at the larger of PanelMinScale and
-- the HUD scale), so a narrow screen shifts the pill along rather than under that panel. A screen too narrow for the pill
-- and the strip has no room for both: the strip's clearance wins, unless an edge panel is open: the open panel wins its
-- space, and the row (pill and HIDE chip) hides while the free strip, from the lift slot's clearance (or ScreenMargin)
-- to ButtonGap left of the panel, is narrower than it, and returns when the panel closes. The pill shows while it has words: a passing message
-- (the staff's banner, a MOON toast) stands in the band above the top-centre stack and never hides it. Its top is
-- TopStack's. ModuleScript at ReplicatedStorage.DalbitPlayer.GoalsPillRules.
--   GoalsPillRules.HideRole   the HIDE chip's button role: Secondary, a glass chip, so its words keep their contrast over
--                                  the 3D world (a Tertiary chip has no face)
--   GoalsPillRules.shown(text) -> boolean   the pill has words
--   GoalsPillRules.fits(screenW, w, panelLeft, s, T, slot) -> boolean   false while an edge panel is open and the free
--                                  strip left of it is narrower than the row (w px at scale s); true with none open
--   GoalsPillRules.centreX(screenW, w, panelLeft, s, T, slot) -> number   the pill's centre x in screen px, w its width
--                                  at HUD scale s; T: ScreenMargin, ButtonGap (Kit.MoonPanel); slot: the lift slot's
--                                  Strip, nil for none
local HudNames = require("./HudNames")
local MoonRules = require("./MoonRules")

export type Place = { ScreenMargin: number, ButtonGap: number }
-- the lift slot's strip: Left (the panel's Side is the left edge), Width (Kit.Lifts.Hud.Width, the panel's least width) and
-- MinScale (Kit.Display.PanelMinScale)
export type Strip = { Left: boolean, Width: number, MinScale: number }

local hideRole: HudNames.ButtonRole = HudNames.ButtonRole.Secondary

local GoalsPillRules = {
	HideRole = hideRole,
}

function GoalsPillRules.shown(text: string): boolean
	return text ~= ""
end

local function reachOf(s: number, T: Place, slot: Strip): number
	return (T.ScreenMargin + slot.Width + T.ButtonGap) * math.max(slot.MinScale, s)
end

function GoalsPillRules.fits(screenW: number, w: number, panelLeft: number?, s: number, T: Place, slot: Strip?): boolean
	if panelLeft == nil then
		return true
	end
	local room = MoonRules.toastRoom(screenW, panelLeft, s, T)
	if slot ~= nil and slot.Left then
		room -= math.max(0, reachOf(s, T, slot) - T.ScreenMargin * s)
	end
	return w <= room
end

function GoalsPillRules.centreX(
	screenW: number,
	w: number,
	panelLeft: number?,
	s: number,
	T: Place,
	slot: Strip?
): number
	local x = MoonRules.toastX(screenW, w, panelLeft, s, T)
	if slot == nil then
		return x
	end
	local reach = reachOf(s, T, slot)
	if slot.Left then
		return math.max(x, reach + w / 2)
	end
	return math.min(x, screenW - reach - w / 2)
end

return table.freeze(GoalsPillRules)
