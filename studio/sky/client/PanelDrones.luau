--!strict
-- The STAFF panel's DRONES section (README section 15; brief 34): START across the row asks for ("Drones", On), a
-- drone light show from now. While one is live (SkySync's DronesStart and DronesEnd, DroneShow.live) the chip is lit
-- and the heading shows LIVE; a show's start lights it, and a wake at DronesEnd puts it out.
--   PanelDrones.new(ui, parent, sync, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when DronesStart or DronesEnd changes and at the show's end (its connections and its wake in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelDrones. Mirror of studio/sky/client/PanelDrones.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local DroneConfig = require("./DroneConfig")
local DroneShow = require("./DroneShow")

local PanelDrones = {}

function PanelDrones.new(ui: PanelUi.Ui, parent: Instance, sync: Instance, changed: () -> ()): PanelUi.Section
	local W = PanelUi.WORDS
	local box = ui.section(parent)
	local now = ui.row(box, W.Drones, "") :: TextLabel
	local chips = ui.chips(box, { DroneConfig.On }, 1, N.Request.Drones, { W.Start })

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
		for _, chip in chips do
			ui.pillState(chip, live)
		end
		ui.hud.text(now, if live then W.Live else "")
	end
	return { refresh = refresh }
end

return table.freeze(PanelDrones)
