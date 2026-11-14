--!strict
-- Offline test: no Instance the sky car's names tables create in ReplicatedStorage.DalbitSkyCar shares a name with a
-- module or script in that folder (a clash makes WaitForChild return the module, not the RemoteEvent). Luau has no
-- directory listing, so the folder's module names are the explicit list below; add a new ReplicatedStorage module's name
-- to it. The server side's Instances are children of other folders, so only the shared folder is checked.
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_remote_names.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarNames = require("../SkyCarNames")
local SkyCarPilotNames = require("../SkyCarPilotNames")

local MODULES = {
	"SkyCarCamera",
	"SkyCarCameraMath",
	"SkyCarChatBox",
	"SkyCarClient",
	"SkyCarDests",
	"SkyCarFlight",
	"SkyCarFlightNames",
	"SkyCarFlown",
	"SkyCarHud",
	"SkyCarHudLayout",
	"SkyCarHudModel",
	"SkyCarHudPanel",
	"SkyCarHudState",
	"SkyCarHudView",
	"SkyCarInputKind",
	"SkyCarMachine",
	"SkyCarMarker",
	"SkyCarMotion",
	"SkyCarNames",
	"SkyCarPadLights",
	"SkyCarPads",
	"SkyCarPassenger",
	"SkyCarPath",
	"SkyCarPilot",
	"SkyCarPilotAxes",
	"SkyCarPilotHud",
	"SkyCarPilotHudLayout",
	"SkyCarPilotHudPanel",
	"SkyCarPilotHudView",
	"SkyCarPilotInput",
	"SkyCarPilotLink",
	"SkyCarPilotNames",
	"SkyCarPilotRemote",
	"SkyCarPilotRules",
	"SkyCarPilots",
	"SkyCarPilotState",
	"SkyCarPose",
	"SkyCarProbe",
	"SkyCarRide",
	"SkyCarRiderLock",
	"SkyCarRig",
	"SkyCarSeatWatch",
	"SkyCarSound",
	"SkyCarStaffFlow",
	"SkyCarSteer",
	"SkyCarTypes",
	"SkyCarVec",
	"SkyCarVip",
	"SkyCarVipFlow",
	"SkyCarVipTab",
}

local CREATED = {
	{ "SkyCarNames.Remote", SkyCarNames.Remote },
	{ "SkyCarPilotNames.Remote", SkyCarPilotNames.Remote },
}

local failed = 0
for _, entry in CREATED do
	local clash = table.find(MODULES, entry[2]) ~= nil
	print((clash and "FAIL  " or "ok    ") .. entry[1] .. " = " .. entry[2] .. " is not a module name")
	if clash then
		failed += 1
	end
end
print(#CREATED - failed .. " passed, " .. failed .. " failed")
if failed > 0 then
	error("a created Instance name clashes with a module name")
end
