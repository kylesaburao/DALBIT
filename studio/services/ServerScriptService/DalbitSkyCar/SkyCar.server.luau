--!strict
-- The sky car's server wiring (brief 68; docs/detail-notes/68/runtime.md): SkyCarWorld reads the pads once; with no bay
-- it stays off (silently with no pad, warned when the pads are malformed). Otherwise it makes the remote
-- (SkyCarRemotes.make in ReplicatedStorage.DalbitSkyCar), starts the fleet (SkyCarFleet.start: the cars, their
-- machines, riders and prompts, answering a failed verb through SkyCarRemotes.failed), listens to the remote (SkyCarRemotes.listen) and binds SkyCarTrips to the fleet for
-- Life's NPC trips, and publishes the player-flown car's limits and cruise speed on the cars' folder
-- (SkyCarLimits.publish; brief 69), then starts the player-flown cars (SkyCarPilotServer.start: their remote beside the
-- fleet's, FLY on the fleet's cars; brief 69), and the walk out of every car's seats (SkyCarLeavers.start; brief 75).
-- The fleet's, the remotes', the pilots' and the leavers' connections are cleaned when the script is destroyed.
-- Script (RunContext Legacy) at ServerScriptService.DalbitSkyCar.SkyCar. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCar.server.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")

local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarFleet = require("./SkyCarFleet")
local SkyCarLeavers = require("./SkyCarLeavers")
local SkyCarLimits = require("./SkyCarLimits")
local SkyCarPilotServer = require("./SkyCarPilotServer")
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
local carFolder = workspace:FindFirstChild(Kit.SkyCar.Names.CarFolder)
if carFolder ~= nil then
	SkyCarLimits.publish(world, carFolder)
else
	warn("DalbitSkyCar.SkyCar: no cars' folder after the fleet's start; no flight limits published")
end

local stopPilots = SkyCarPilotServer.start(fleet, ReplicatedStorage:WaitForChild(SkyCarNames.Folder.SkyCar))
local leavers = SkyCarLeavers.start()

local destroying: RBXScriptConnection
destroying = script.Destroying:Connect(function()
	destroying:Disconnect()
	remotes:clean()
	leavers:clean()
	stopPilots()
	fleet.stop()
end)
