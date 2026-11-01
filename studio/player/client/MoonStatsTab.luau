--!strict
-- The MOON panel's STATS tab (README section 30): State's statRows (MoonRules.stats), plain rows under their groups'
-- headings: a heading Primary, a row's label Secondary and its value Primary.
--   MoonStatsTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStatsTab. Mirror of studio/player/client/MoonStatsTab.luau in
-- the project folder.
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")

type Draw = MoonLook.Draw
type Fact = { label: string, value: string }

local MoonStatsTab = {}

function MoonStatsTab.render(b: Frame, draw: Draw)
	local look, view = draw.look, draw.state.view
	if view == nil then
		look.note(b, "Disabled", draw.V.Unavailable)
		return
	end
	local nextSection = look.sections(b)
	local sec: Frame? = nil
	for _, l in MoonRules.stats(view.statRows, draw.V) do
		local heading = (l :: { heading: string }).heading
		if heading ~= nil then
			sec = nextSection()
			look.note(sec :: Frame, "Primary", heading)
			continue
		end
		local into = if sec ~= nil then sec else nextSection() -- MoonRules.stats heads every group, so sec is there
		sec = into
		local fact = l :: Fact
		look.line(into, fact.label, "Secondary", fact.value)
	end
end

return table.freeze(MoonStatsTab)
