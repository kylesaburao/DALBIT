--!strict
-- The STAFF panel's DRONES category (README section 15; brief 34; brief 54 item 7): its pane holds one action pill
-- (PanelControls, sized for the wider of START and STOP), at rest. With no show live it reads START and asks for
-- ("Drones", On), a drone light show from now, and the rail shows READY; while one is live (SkySync's DronesStart and DronesEnd, DroneShow.live)
-- the rail shows LIVE and it reads STOP and asks for ("Drones", Off), which ends the show now (PanelLayout.drones).
-- A show's start, its end (a stop moves DronesEnd) and a wake at DronesEnd refresh it. A press's outline pends until
-- DronesStart or DronesEnd changes (ui.pending).
--   PanelDrones.new(ui, page, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; page: the category's page in the pane; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when DronesStart or DronesEnd changes and at the show's end (its connections and its wake in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelDrones. Mirror of studio/sky/client/PanelDrones.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PendingRules = require("./PendingRules")
local PanelControls = require("./PanelControls")
local DroneConfig = require("./DroneConfig")
local DroneShow = require("./DroneShow")

local PanelDrones = {}

function PanelDrones.new(ui: PanelUi.Ui, page: Frame, sync: Instance, changed: () -> ()): PanelUi.Section
	local W = PanelUi.WORDS
	local box = PanelControls.group(ui, page)
	local heading = W.Ready -- the rail's state: LIVE while a show is live, else READY
	local value = DroneConfig.On -- what the action asks for now: On, or Off while a show is live
	local function readShow(): string
		return PendingRules.token(sync:GetAttribute(N.Attr.DronesStart), sync:GetAttribute(N.Attr.DronesEnd))
	end
	local action: PanelUi.Chip
	action = PanelControls.chips(ui, box, { W.Start }, PanelControls.Kind.Action, function()
		ui.pending.chip(box, action, readShow)
		ui.ask(N.Request.Drones, value)
	end, { { W.Stop } })[1]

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
		local view = PanelLayout.drones(live, W, DroneConfig.On, DroneConfig.Off)
		value = view.value
		ui.hudChips.text(action, view.text)
		heading = view.heading
	end
	return {
		refresh = refresh,
		rail = function(): string
			return heading
		end,
	}
end

return table.freeze(PanelDrones)
