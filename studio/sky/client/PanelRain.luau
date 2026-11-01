--!strict
-- The STAFF panel's RAIN section (README section 15): the rain cues in one row (the Panel's RainCues: On, Off and
-- Auto). A chip asks for ("RainCue", its cue); the cue in force (SkySync's RainCue) is lit and the heading shows it on
-- its right. It follows the state, never the tap.
--   PanelRain.new(ui, parent, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when SkySync's RainCue changes (its connection in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelRain. Mirror of studio/sky/client/PanelRain.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")

local PanelRain = {}

function PanelRain.new(ui: PanelUi.Ui, parent: Instance, sync: Instance, changed: () -> ()): PanelUi.Section
	local cues = PanelUi.split(ui.values.RainCues)
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Rain, "") :: TextLabel
	local chips = ui.chips(box, cues, #cues, N.Request.RainCue)
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.RainCue):Connect(changed))
	local function refresh()
		local cue = sync:GetAttribute(N.Attr.RainCue)
		for c, chip in chips do
			ui.pillState(chip, c == cue)
		end
		ui.hud.text(now, if cue ~= nil then tostring(cue) else "")
	end
	return { refresh = refresh }
end

return table.freeze(PanelRain)
