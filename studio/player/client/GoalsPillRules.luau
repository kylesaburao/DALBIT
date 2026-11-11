--!strict
-- GoalsPillRules: where the FIRST NIGHT pill sits and when it shows. Pure Luau on numbers, no Roblox API: the values are
-- passed in. The pill is a small pill one row below the points toast's row (MoonToast: ScreenMargin under the top bar, at the
-- HUD scale), centred on the screen or in the strip left of an open panel (MoonRules.toastX, so it clears the panel as the
-- toast does), and hidden while the staff banner holds the top of the screen (MoonRules.bannerUntil). ModuleScript at
-- ReplicatedStorage.DalbitPlayer.GoalsPillRules.
--   GoalsPillRules.shown(text, bannerUntil, now) -> boolean   the pill has words and no banner is up
--   GoalsPillRules.position(screenW, w, panelLeft, s, T) -> (number, number)   the pill's top-centre point in screen px;
--                                  T: ScreenMargin, ButtonGap (Kit.MoonPanel), ToastRowHeight and RowGap (Kit.Display's
--                                  ChipHeight and RowGap, the toast's pill height and the row gap)
local MoonRules = require("./MoonRules")

export type Place = { ScreenMargin: number, ButtonGap: number, ToastRowHeight: number, RowGap: number }

local GoalsPillRules = {}

function GoalsPillRules.shown(text: string, bannerUntil: number, now: number): boolean
	return text ~= "" and now >= bannerUntil
end

function GoalsPillRules.position(screenW: number, w: number, panelLeft: number?, s: number, T: Place): (number, number)
	local x = MoonRules.toastX(screenW, w, panelLeft, s, T)
	return x, (T.ScreenMargin + T.ToastRowHeight + T.RowGap) * s
end

return table.freeze(GoalsPillRules)
