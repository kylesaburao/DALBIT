--!strict
-- Table assignments belong to the current host snapshot. Closing keeps this
-- window dismissed through in-flight updates until the server closes it too.
local Fusion = require("../Packages/Fusion")
local Work = require("../DalbitWork/WorkNames")
local Names = require("./WorkClientNames")
local Pages = require("./WorkPages")
local Surface = require("./WorkSurface")
local State = require("./WorkState")
local state = State.get()
local life = Fusion.scoped(Fusion)
local gui = Surface.gui(life, Names.Gui.Host, state.T.DisplayOrder)
local dismissed = false
local submitted: typeof(state.view()) = nil
local panel: Surface.Window
local function close()
	dismissed = true
	panel.show(nil)
	state.send(Work.Request.Close, Work.Panel.Host)
end
panel = Surface.new({ name = Names.Panel.Host, gui = gui, back = close })
table.insert(life, panel.destroy)
local function render()
	local view = state.view()
	local shift = if view ~= nil then view.shift else nil
	local host = if view ~= nil and shift ~= nil then state.rules.host(view.host) else nil
	if host == nil or not host.open or shift == nil then
		dismissed = false
		panel.show(nil)
		return
	end
	if dismissed then
		return
	end
	panel.show(Pages.host(state.T, state.rules.chipWord(shift.chip) or shift.chip, host, close, function(id, key)
		if submitted ~= view and not dismissed and view == state.view() then
			submitted = view
			state.send(Work.Request.Assign, id, key)
		end
	end))
end
table.insert(life, state.changed:Connect(render))
table.insert(
	life,
	script.Destroying:Connect(function()
		Fusion.doCleanup(life)
	end)
)
render()
