--!strict
-- The sky car's server wiring (brief 68; docs/detail-notes/68/runtime.md): SkyCarWorld reads the pads once; with no bay
-- it stays off (silently with no pad, warned when the pads are malformed). Otherwise it makes the remote
-- (SkyCarRemotes.make in ReplicatedStorage.DalbitSkyCar), starts the fleet (SkyCarFleet.start: the cars, their
-- machines, riders and prompts, answering a failed verb through SkyCarRemotes.failed), listens to the remote (SkyCarRemotes.listen) and binds SkyCarTrips to the fleet for
-- Life's NPC trips. The fleet's and the remote's connections are cleaned when the script is destroyed.
-- Script (RunContext Legacy) at ServerScriptService.DalbitSkyCar.SkyCar. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCar.server.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarFleet = require("./SkyCarFleet")
local SkyCarRemotes = require("./SkyCarRemotes")
local SkyCarTrips = require("./SkyCarTrips")
local SkyCarWorld = require("./SkyCarWorld")

local world = SkyCarWorld.read()
if world == nil then
	return
end

local remote = SkyCarRemotes.make(ReplicatedStorage:WaitForChild(SkyCarNames.Folder.SkyCar))
local fleet = SkyCarFleet.start(world, {
	failed = function(player: Player, verb: SkyCarTypes.Verb)
		SkyCarRemotes.failed(remote, player, verb)
	end,
})
local remotes = SkyCarRemotes.listen(remote, fleet)
SkyCarTrips.bind(fleet)

local destroying: RBXScriptConnection
destroying = script.Destroying:Connect(function()
	destroying:Disconnect()
	remotes:clean()
	fleet.stop()
end)
