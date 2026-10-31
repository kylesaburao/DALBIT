-- Starts the lifts (phase 5o; the service lift, brief 22 B1): ServerScriptService.DalbitLifts.Lifts builds the cars
-- and landings and runs the dispatches from here on. The house's NPCs (ServerScriptService.DalbitNpcs.Life) require the same module; their
-- tickets wait for this start.
-- Script at ServerScriptService.DalbitLifts.LiftServer. Mirror of studio/lifts/LiftServer.server.luau in the project
-- folder.
local Lifts = require(script.Parent:WaitForChild("Lifts"))

Lifts.start()
