--!strict
-- The STAFF panel's TIME category (README section 15; brief 54 item 7): its pane holds one flow of setting chips
-- (PanelControls), the jumps in the day's order (the Panel's Keys, Kit.Atmosphere.Jumps: go to that time and hold it)
-- then the other sky cues (the Panel's Cues: Cycle, the automatic day on the shared clock). A chip asks for ("Cue", its
-- cue); the cue in force (SkySync's Cue) is the selected chip and the rail's state. It follows the state, never the tap.
-- A pressed chip's outline pends until Cue changes (ui.pending).
--   PanelTime.new(ui, page, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; page: the category's page in the pane; sync: ReplicatedStorage.SkySync; changed: the panel's
--     refresh, called when SkySync's Cue changes and after a tap (its connection in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelTime. Mirror of studio/sky/client/PanelTime.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")
local PendingRules = require("./PendingRules")

local PanelTime = {}

function PanelTime.new(ui: PanelUi.Ui, page: Frame, sync: Instance, changed: () -> ()): PanelUi.Section
	local v = ui.values
	local cues = PanelUi.split(v.Keys)
	for _, cue in PanelUi.split(v.Cues) do
		table.insert(cues, cue)
	end
	local group = PanelControls.group(ui, page)
	local function readCue(): string
		return PendingRules.token(sync:GetAttribute(N.Attr.Cue))
	end
	local chips: { PanelUi.Chip }
	chips = PanelControls.chips(ui, group, cues, PanelControls.Kind.Setting, function(index: number)
		ui.pending.chip(group, chips[index], readCue)
		ui.ask(N.Request.Cue, cues[index])
		changed()
	end)
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.Cue):Connect(changed))
	local function inForce(): number?
		return PanelLayout.index(cues, sync:GetAttribute(N.Attr.Cue))
	end
	return {
		refresh = function()
			local index = inForce()
			for i, chip in chips do
				PanelControls.setting(ui, chip, i == index)
			end
		end,
		rail = function(): string
			local index = inForce()
			return if index ~= nil then cues[index] else ""
		end,
	}
end

return table.freeze(PanelTime)
