--!strict
-- The hall DJ's deck on each client (6c-design.md decision 12): the crowd's cheer on HYPE (DecksCheer), heard on every
-- client in earshot, for the client's life.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.DecksHud. Mirror of
-- studio/player/client/DecksHud.client.luau in the project folder.
local Scope = require("../DalbitShared/Scope")
local DecksCheer = require("./DecksCheer")
local WorkState = require("./WorkState")

DecksCheer.new(WorkState.get(), Scope.new())
