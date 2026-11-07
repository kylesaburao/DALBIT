--!strict
-- The STAFF panel's RAIN category (README section 15; brief 54 item 7): its pane holds one flow of setting chips
-- (PanelControls), the rain cues (the Panel's RainCues: On, Off, Auto and the server's Storm). A chip asks for
-- ("RainCue", its cue); the cue in force (SkySync's RainCue) is the selected chip and the rail's state. It follows the
-- state, never the tap. A pressed chip's outline pends until RainCue changes (ui.pending).
--   PanelRain.new(ui, page, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; page: the category's page in the pane; sync: ReplicatedStorage.SkySync; changed: the panel's
--     refresh, called when SkySync's RainCue changes and after a tap (its connection in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelRain. Mirror of studio/sky/client/PanelRain.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")
local PendingRules = require("./PendingRules")

local PanelRain = {}

function PanelRain.new(ui: PanelUi.Ui, page: Frame, sync: Instance, changed: () -> ()): PanelUi.Section
	local cues = PanelUi.split(ui.values.RainCues)
	local group = PanelControls.group(ui, page)
	local function readCue(): string
		return PendingRules.token(sync:GetAttribute(N.Attr.RainCue))
	end
	local chips: { PanelUi.Chip }
	chips = PanelControls.chips(ui, group, cues, PanelControls.Kind.Setting, function(index: number)
		ui.pending.chip(group, chips[index], readCue)
		ui.ask(N.Request.RainCue, cues[index])
		changed()
	end)
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.RainCue):Connect(changed))
	local function inForce(): number?
		return PanelLayout.index(cues, sync:GetAttribute(N.Attr.RainCue))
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

return table.freeze(PanelRain)
