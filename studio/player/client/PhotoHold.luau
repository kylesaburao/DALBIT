--!strict
-- Photo mode's hold on the HUD (PhotoCamera.client; README section 28): while photo mode is on, every layer collector
-- in the LocalPlayer's PlayerGui that its caller doesn't skip is off, by events, never by a scan per frame. Started, it
-- turns off each such child that is on (PhotoRules.holdOne records it) and follows PlayerGui: a child added later is
-- held as it arrives, a held or skipped-over child its owner turns on (its Enabled's changed signal) is turned off
-- again and held, and a child that leaves PlayerGui is dropped (PhotoRules.drop), so it is never turned back on.
-- Stopped, it ends its connections and turns back on exactly the children it holds (PhotoRules.release): the ones it
-- turned off, and the ones their owners turned on meanwhile, whose owners want them on. An owner that turns its own
-- off while photo mode holds it changes nothing Roblox can signal (it is off already), so such an owner follows
-- Kit.PhotoMode.Attribute (the LocalPlayer's, true while photo mode is on) and puts its own back when it clears (as
-- Sprint.client does); PhotoCamera clears the attribute after the release, so the owner's word is the last.
-- API:
--   PhotoHold.start(playerGui, skip) -> Hold: holds every child of playerGui that is a LayerCollector and that
--     skip(child) passes over (skip says which to leave alone: photo mode's own GUI, Kit.PhotoMode.Keep's, the classes
--     PhotoNames.Held doesn't name)
--   hold.stop(): ends the hold and turns back on what it holds; a second stop does nothing
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PhotoHold. Mirror of studio/player/client/PhotoHold.luau in the
-- project folder.
local PhotoNames = require("./PhotoNames")
local PhotoRules = require("./PhotoRules")

local PhotoHold = {}

export type Hold = { stop: () -> () }

function PhotoHold.start(playerGui: Instance, skip: (Instance) -> boolean): Hold
	local held: { [Instance]: boolean } = {}
	local watches: { [Instance]: RBXScriptConnection? } = {} -- each followed child's Enabled watch
	local connections: { RBXScriptConnection } = {}

	local function follow(child: Instance)
		if watches[child] ~= nil or skip(child) or not child:IsA("LayerCollector") then
			return
		end
		local gui: LayerCollector = child
		watches[child] = gui:GetPropertyChangedSignal(PhotoNames.Prop.Enabled):Connect(function()
			PhotoRules.holdOne(held, gui)
		end)
		PhotoRules.holdOne(held, gui)
	end

	local function leave(child: Instance)
		local watch = watches[child]
		if watch ~= nil then
			watch:Disconnect()
			watches[child] = nil
		end
		PhotoRules.drop(held, child)
	end

	table.insert(connections, playerGui.ChildAdded:Connect(follow))
	table.insert(connections, playerGui.ChildRemoved:Connect(leave))
	for _, child in playerGui:GetChildren() do
		follow(child)
	end

	local stopped = false
	local function stop()
		if stopped then
			return
		end
		stopped = true
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		for _, watch in watches do
			if watch ~= nil then
				watch:Disconnect()
			end
		end
		table.clear(watches)
		PhotoRules.release(held)
	end
	return { stop = stop }
end

return table.freeze(PhotoHold)
