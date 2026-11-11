--!strict
-- GoalsPillRules: where the FIRST NIGHT pill sits and when it shows. Pure Luau on numbers, no Roblox API: the values are
-- passed in. The pill is centred on the screen or in the strip left of an open panel (MoonRules.toastX, so it clears the
-- panel as the toast does), and hidden while the staff banner holds the top of the screen (MoonRules.bannerUntil). Its top is
-- TopStack's. ModuleScript at ReplicatedStorage.DalbitPlayer.GoalsPillRules.
--   GoalsPillRules.shown(text, bannerUntil, now) -> boolean   the pill has words and no banner is up
--   GoalsPillRules.centreX(screenW, w, panelLeft, s, T) -> number   the pill's centre x in screen px;
--                                  T: ScreenMargin, ButtonGap (Kit.MoonPanel)
local MoonRules = require("./MoonRules")

export type Place = { ScreenMargin: number, ButtonGap: number }

local GoalsPillRules = {}

function GoalsPillRules.shown(text: string, bannerUntil: number, now: number): boolean
	return text ~= "" and now >= bannerUntil
end

function GoalsPillRules.centreX(screenW: number, w: number, panelLeft: number?, s: number, T: Place): number
	return MoonRules.toastX(screenW, w, panelLeft, s, T)
end

return table.freeze(GoalsPillRules)
