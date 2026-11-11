--!strict
-- The MOON panel's STATS tab (README section 30; brief 36 panel 08; brief 61 S6, the Tabs board and PhoneStats): State's
-- statRows (MoonRules.stats) as one group per Kit.Profile.StatGroups name side by side, a divider between them
-- (MoonContentView): each group's heading over its facts, a fact's label Secondary and its value Primary at its right.
-- The tab is content-sized (the "Content" sizing MoonHud registers it with): the panel is as wide as the groups need, never under
-- HeaderMinWidth, and as tall as the tallest group (MoonContentRules); a phone draws the same groups at its own px.
--   MoonStatsTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStatsTab. Mirror of studio/player/client/MoonStatsTab.luau in
-- the project folder.
local HudText = require("./HudText")
local MoonContentRules = require("./MoonContentRules")
local MoonContentView = require("./MoonContentView")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")

type Draw = MoonLook.Draw

local MoonStatsTab = {}

function MoonStatsTab.render(b: Frame, draw: Draw)
	local look, view, V = draw.look, draw.state.view, draw.V
	if view == nil then
		look.note(b, HudText.Role.Disabled, V.Unavailable)
		return
	end
	local content = MoonContentView.new(b, look, V)
	for _, g in MoonContentRules.groups(MoonRules.stats(view.statRows, V)) do
		local group = content.group(g.heading, g.state)
		for _, f in g.facts do
			group.fact(f.label, f.value)
		end
	end
end

return table.freeze(MoonStatsTab)
