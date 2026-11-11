--!strict
-- The stadium's sliding doors on the server (brief 65 answer 1): the wiring alone. StadiumDoorState is the door server
-- (the leaves found by their tag, each entrance's door stepped by the players near it and the crowd's holds, its motion
-- replicated), StadiumDoorHolds the crowd NPCs' holds it reads; each client slides the leaves (ReplicatedStorage.DalbitClub
-- StadiumDoorClient). Destroying this Script stops the doors and removes their state.
-- Script at ServerScriptService.DalbitClub.StadiumDoors. Mirror of studio/club/StadiumDoors.server.luau in the project
-- folder.
local StadiumDoorState = require(script.Parent.StadiumDoorState)

StadiumDoorState.start(script)
