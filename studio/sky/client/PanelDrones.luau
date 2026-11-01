--!strict
-- The STAFF panel's DRONES section (README section 15; brief 34; the HUD spec's 04 Staff): one card-footer action
-- across the row (HudChips, Footer). At rest it reads START and asks for ("Drones", On), a drone light show from now.
-- While one is live (SkySync's DronesStart and DronesEnd, DroneShow.live) the heading shows LIVE and the action reads
-- STOP, Unavailable: the server has no stop request (one show at a time; it ignores On while one is live), so the
-- action takes no press (PanelLayout.drones). A show's start and a wake at DronesEnd refresh it.
--   PanelDrones.new(ui, parent, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when DronesStart or DronesEnd changes and at the show's end (its connections and its wake in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelDrones. Mirror of studio/sky/client/PanelDrones.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local DroneConfig = require("./DroneConfig")
local DroneShow = require("./DroneShow")

local PanelDrones = {}

function PanelDrones.new(ui: PanelUi.Ui, parent: Instance, sync: Instance, changed: () -> ()): PanelUi.Section
	local W, State = PanelUi.WORDS, ui.names.State
	local box = ui.section(parent)
	local now = ui.row(box, W.Drones)
	local open = true -- whether the action takes a press now (no show live)
	local action = ui.hudChips.chip(box, {
		text = W.Start,
		kind = ui.names.ChipKind.Footer,
		onActivated = function()
			if open then
				ui.ask(N.Request.Drones, DroneConfig.On)
			end
		end,
	})
	ui.place(action.root)

	local wake: thread? = nil -- the refresh at the live show's end
	local function stopWake()
		if wake ~= nil then
			task.cancel(wake)
			wake = nil
		end
	end
	local function showChanged()
		stopWake()
		local finish = sync:GetAttribute(N.Attr.DronesEnd)
		local left = if type(finish) == "number" then finish - workspace:GetServerTimeNow() else 0
		if left > 0 then
			wake = task.delay(left, function()
				wake = nil
				changed()
			end)
		end
		changed()
	end
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.DronesStart):Connect(showChanged))
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.DronesEnd):Connect(showChanged))
	ui.scope:add(stopWake)
	showChanged()

	local function refresh()
		local live = DroneShow.live(
			workspace:GetServerTimeNow(),
			sync:GetAttribute(N.Attr.DronesStart),
			sync:GetAttribute(N.Attr.DronesEnd)
		)
		local view = PanelLayout.drones(live, W)
		open = view.open
		ui.hudChips.text(action, view.text)
		ui.hudChips.state(action, if view.open then State.Rest else State.Unavailable, ui.fade)
		ui.state(now, view.heading, false)
	end
	return { refresh = refresh }
end

return table.freeze(PanelDrones)
