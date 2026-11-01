--!strict
-- The MOON panel's STATS tab (README section 30; brief 36 panel 08): State's statRows (MoonRules.stats) as one section
-- per group, an edge line between them: the group's heading row, then its fact rows FactHeight tall, RowGap apart,
-- each its label Secondary and its value Primary (MoonStatsRows).
--   MoonStatsTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStatsTab. Mirror of studio/player/client/MoonStatsTab.luau in
-- the project folder.
local HudText = require("./HudText")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")
local MoonStatsRows = require("./MoonStatsRows")

type Draw = MoonLook.Draw
type Fact = { label: string, value: string }

local MoonStatsTab = {}

function MoonStatsTab.render(b: Frame, draw: Draw)
	local look, view, V = draw.look, draw.state.view, draw.V
	if view == nil then
		look.note(b, HudText.Role.Disabled, V.Unavailable)
		return
	end
	local nextSection = look.sections(b)
	local sec: Frame? = nil
	for _, l in MoonRules.stats(view.statRows, V) do
		local heading = (l :: { heading: string }).heading
		if heading ~= nil then
			sec = nextSection()
			MoonStatsRows.heading(look, sec :: Frame, heading)
			continue
		end
		local into = if sec ~= nil then sec else nextSection() -- MoonRules.stats heads every group, so sec is there
		sec = into
		local fact = l :: Fact
		MoonStatsRows.fact(look, into, V.FactHeight, fact.label, fact.value)
	end
end

return table.freeze(MoonStatsTab)
