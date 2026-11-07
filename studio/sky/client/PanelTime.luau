--!strict
-- The STAFF panel's TIME section (README section 15; the HUD spec's 04 Staff): one tab track (HudTracks.tabs), the
-- jumps in the day's order (the Panel's Keys, Kit.Atmosphere.Jumps: go to that time and hold it) then the other sky
-- cues (the Panel's Cues: Cycle, the automatic day on the shared clock), KeyColumns to a row. A tab asks for ("Cue",
-- its cue); the cue in force (SkySync's Cue) is the selected tab and the heading shows it on its right. It follows the
-- state, never the tap. A pressed tab's outline pends until Cue changes (ui.pending).
--   PanelTime.new(ui, parent, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when SkySync's Cue changes and after a tap (its connection in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelTime. Mirror of studio/sky/client/PanelTime.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PendingRules = require("./PendingRules")

local PanelTime = {}

function PanelTime.new(ui: PanelUi.Ui, parent: Instance, sync: Instance, changed: () -> ()): PanelUi.Section
	local v = ui.values
	local cues = PanelUi.split(v.Keys)
	for _, cue in PanelUi.split(v.Cues) do
		table.insert(cues, cue)
	end
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Time)
	local function readCue(): string
		return PendingRules.token(sync:GetAttribute(N.Attr.Cue))
	end
	local tabs: PanelUi.Tabs
	tabs = ui.hudTracks.tabs(box, {
		labels = cues,
		columns = v.KeyColumns,
		onSelect = function(index: number)
			ui.pending.tab(box, tabs, index, readCue)
			ui.ask(N.Request.Cue, cues[index])
			changed()
		end,
	})
	ui.place(tabs.root)
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.Cue):Connect(changed))
	local function refresh()
		local cue = sync:GetAttribute(N.Attr.Cue)
		local index = PanelLayout.index(cues, cue)
		if index ~= nil then
			ui.hudTracks.select(tabs, index)
		end
		ui.state(now, if index ~= nil then cues[index] else "", false)
	end
	return { refresh = refresh }
end

return table.freeze(PanelTime)
