--!strict
-- The STAFF panel's TIME section (README section 15): the jumps in the day's order (the Panel's Keys,
-- Kit.Atmosphere.Jumps, KeyColumns to a row: go to that time and hold it), then the other sky cues in one row (the
-- Panel's Cues: Cycle, the automatic day on the shared clock). A chip asks for ("Cue", its cue); the cue in force
-- (SkySync's Cue) is lit and the heading shows it on its right. It follows the state, never the tap.
--   PanelTime.new(ui, parent, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when SkySync's Cue changes (its connection in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelTime. Mirror of studio/sky/client/PanelTime.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")

local PanelTime = {}

function PanelTime.new(ui: PanelUi.Ui, parent: Instance, sync: Instance, changed: () -> ()): PanelUi.Section
	local v = ui.values
	local cues = PanelUi.split(v.Cues)
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Time, "") :: TextLabel
	local chips = ui.chips(box, PanelUi.split(v.Keys), v.KeyColumns, N.Request.Cue)
	for cue, chip in ui.chips(box, cues, #cues, N.Request.Cue) do
		chips[cue] = chip
	end
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.Cue):Connect(changed))
	local function refresh()
		local cue = sync:GetAttribute(N.Attr.Cue)
		for c, chip in chips do
			ui.pillState(chip, c == cue)
		end
		ui.hud.text(now, if cue ~= nil then tostring(cue) else "")
	end
	return { refresh = refresh }
end

return table.freeze(PanelTime)
