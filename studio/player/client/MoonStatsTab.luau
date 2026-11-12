--!strict
-- The MOON panel's STATS tab (README section 30; brief 36 panel 08; brief 61 S6, items 184, 185, 189 and 192.1, the
-- accepted Tabs board and PhoneStats): State's statRows (MoonRules.stats) as one group per Kit.Profile.StatGroups name
-- (MoonContentRules.groups), drawn and placed as a fact tab (MoonFactTab): wide, the groups across the panel's floor;
-- compact, PhoneStats' columns (MoonContentRules.Compact.Stats: AT THE TABLE over OUT AND ABOUT, then ON SHIFT).
--   MoonStatsTab.new(state) -> Tab   the tab over the panel's state (MoonHudState: its view's statRows)
--   tab.render(b, draw), tab.fit(room), tab.update()   MoonFactTab's
-- Kit values: Kit.MoonPanel's words for the groups and stats (MoonRules.stats).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStatsTab. Mirror of studio/player/client/MoonStatsTab.luau in
-- the project folder.
local Kit = require("../DalbitShared/Kit")
local MoonContentRules = require("./MoonContentRules")
local MoonFactTab = require("./MoonFactTab")
local MoonHudState = require("./MoonHudState")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")

export type Tab = MoonFactTab.Tab

local MoonStatsTab = {}

function MoonStatsTab.new(state: MoonHudState.State): Tab
	return MoonFactTab.new({
		name = MoonNames.Tab.Stats,
		groups = function(): { MoonContentRules.Group }?
			local view = state.view
			if view == nil then
				return nil
			end
			return MoonContentRules.groups(MoonRules.stats(view.statRows, Kit.MoonPanel))
		end,
		compact = MoonContentRules.Compact.Stats,
	})
end

return table.freeze(MoonStatsTab)
