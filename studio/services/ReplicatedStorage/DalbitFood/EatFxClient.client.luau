--!strict
-- The eating effects every client shows (brief 74 items 2 and 4), thin wiring over the pure EatFxRules and the draw
-- module: for each bite the server announces on Remotes.BiteMoment (BiteMomentLink), the PERFECT word over the eater and
-- the moment's sound from them (EatMomentFx). The eater's own client already played its use's and reaction's sounds on
-- pressing; it shows the word and hears only a NEW WRAP's. FoodClient and HandClient are the hand's; this script only
-- reads the remote.
-- Script (RunContext Client by its meta file) at ReplicatedStorage.DalbitFood.EatFxClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/EatFxClient.client.luau.
local Players = game:GetService("Players")

local BiteMomentLink = require("./BiteMomentLink")
local EatFxRules = require("./EatFxRules")
local EatMomentFx = require("./EatMomentFx")
local Scope = require("./Scope")
local Kit = require("../DalbitShared/Kit")

local session = Scope.new() -- the script's own lifetime
local player = Players.LocalPlayer

local fx = EatMomentFx.new(Kit, session)
BiteMomentLink.listen(script.Parent, Kit, session, function(character: Model, moment: EatFxRules.Moment)
	fx:play(character, moment, character == player.Character)
end)
