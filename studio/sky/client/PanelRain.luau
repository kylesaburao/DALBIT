--!strict
-- The STAFF panel's RAIN section (README section 15; the HUD spec's 04 Staff): one tab track in one row
-- (HudTracks.tabs), the rain cues (the Panel's RainCues: On, Off, Auto and the server's Storm). A tab asks for
-- ("RainCue", its cue); the cue in force (SkySync's RainCue) is the selected tab and the heading shows it on its right.
-- It follows the state, never the tap. A pressed tab's outline pends until RainCue changes (ui.pending).
--   PanelRain.new(ui, parent, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when SkySync's RainCue changes and after a tap (its connection in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelRain. Mirror of studio/sky/client/PanelRain.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PendingRules = require("./PendingRules")

local PanelRain = {}

function PanelRain.new(ui: PanelUi.Ui, parent: Instance, sync: Instance, changed: () -> ()): PanelUi.Section
	local cues = PanelUi.split(ui.values.RainCues)
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Rain)
	local function readCue(): string
		return PendingRules.token(sync:GetAttribute(N.Attr.RainCue))
	end
	local tabs: PanelUi.Tabs
	tabs = ui.hudTracks.tabs(box, {
		labels = cues,
		columns = #cues,
		onSelect = function(index: number)
			ui.pending.tab(box, tabs, index, readCue)
			ui.ask(N.Request.RainCue, cues[index])
			changed()
		end,
	})
	ui.place(tabs.root)
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.RainCue):Connect(changed))
	local function refresh()
		local index = PanelLayout.index(cues, sync:GetAttribute(N.Attr.RainCue))
		if index ~= nil then
			ui.hudTracks.select(tabs, index)
		end
		ui.state(now, if index ~= nil then cues[index] else "", false)
	end
	return { refresh = refresh }
end

return table.freeze(PanelRain)
