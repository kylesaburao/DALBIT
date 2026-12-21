--!strict
-- The VIP tab's wiring on each client (brief 69 items 1, 9, 20, 25, 26, 47, 55): makes the tab's one flow
-- (SkyCarVipFlow), the pilot remote's typed client (SkyCarPilotRemote over ReplicatedStorage.DalbitSkyCar's
-- SkyCarPilotNames.Remote) and the tab (SkyCarVipTab), and registers the tab with the MOON panel (MoonTabs, the goals'
-- pattern). Script (RunContext Client by its meta file) at ReplicatedStorage.DalbitSkyCar.SkyCarVip.
--   The server's Section replies (asked when the tab draws, pushed whenever the player's car, cooldown or access
--   changes) and Failed replies for SUMMON and SEND AWAY go to the flow; the plate follows the player's VIP pass and
--   staff attributes (SkyCarPilotRules.access and .plate over Kit.Store's pass attribute and Kit.Atmosphere.Staff's), and
--   a change of either asks the server for the section again. GET VIP is brief 61's pass purchase: ProfileState.send of
--   BuyRobux for the VIP pass, the request the STORE tab's BUY R$ sends.
-- Every connection is in this script's scope; it ends with the script.
-- A place without a sky car bay can omit the service. Bind once if it arrives.
local Players = game:GetService("Players")

local ProfileState = require("../DalbitPlayer/ProfileState")
local whenChild = require("../DalbitPlayer/LineWhenChild")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyCarPilotNames = require("./SkyCarPilotNames")
local SkyCarPilotRemote = require("./SkyCarPilotRemote")
local SkyCarPilotRules = require("./SkyCarPilotRules")
local SkyCarVipFlow = require("./SkyCarVipFlow")
local SkyCarVipTab = require("./SkyCarVipTab")

local SCREEN = Kit.SkyCar.Screen
local VERB = SkyCarPilotNames.Verb

local player = Players.LocalPlayer
local life = Scope.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

local flow = SkyCarVipFlow.new({
	words = SCREEN.Words,
	failed = SCREEN.Failed,
	clock = Kit.SkyCar.Hud.Clock,
	hold = SCREEN.ResultHold,
	pending = Kit.SkyCar.Hud.PendingMax,
	plates = Kit.SkyCar.Pilot.Plates,
	robux = Kit.Store.Passes[Kit.Store.VipPass].Robux,
})

-- the player's plate: staff over VIP, nil for a player who may not fly
local names = SkyCarPilotRules.accessNames(Kit.Store, Kit.Atmosphere.Staff)
local function plate(): SkyCarPilotRules.Plate?
	return SkyCarPilotRules.plate(SkyCarPilotRules.access(names, function(name: string): unknown
		return player:GetAttribute(name)
	end))
end

-- the remote is a child of this script's folder (ReplicatedStorage.DalbitSkyCar)
local function attach(remoteEvent: Instance)
	if not remoteEvent:IsA("RemoteEvent") then
		error("SkyCarVip: " .. SkyCarPilotNames.Remote .. " is not a RemoteEvent")
	end
	local remote = SkyCarPilotRemote.connect(remoteEvent)
	life:add(remote.disconnect)

	local tab = SkyCarVipTab.new({
		flow = flow,
		remote = remote,
		getVip = function()
			ProfileState.send(Kit.Profile.Actions.BuyRobux, Kit.Store.Kinds.Pass, Kit.Store.VipPass)
		end,
		now = now,
		plate = plate,
	})
	life:add(tab.destroy)
	SkyCarVipFlow.plate(flow, plate())
	SkyCarVipTab.install(tab)

	life:add(remote.onSection(function(section: SkyCarPilotRemote.Section)
		SkyCarVipFlow.section(flow, section, now())
		tab.changed()
	end))
	life:add(remote.onFailed(function(failed: SkyCarPilotRemote.Failed)
		if failed.what == VERB.Summon or failed.what == VERB.SendAway then
			SkyCarVipFlow.failed(flow, failed, now())
			tab.changed()
		end
	end))
	for _, attribute in { names.vip, names.staff } do
		life:add(player:GetAttributeChangedSignal(attribute):Connect(function()
			SkyCarVipFlow.plate(flow, plate())
			remote.askSection()
			tab.changed()
		end))
	end
	remote.askSection()
end

life:add(script.Destroying:Connect(function()
	life:clean()
end))
whenChild(script.Parent, SkyCarPilotNames.Remote, life, attach)
