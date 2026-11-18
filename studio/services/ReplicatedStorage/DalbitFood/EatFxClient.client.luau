--!strict
-- The eating effects every client shows (brief 74 items 1, 2 and 4), thin wiring over the pure EatFxRules and the draw
-- modules: steam on a hot Tool's copy (EatToolSteam) and on a frozen grill piece laid on a plate (EatPlateSteam), kept
-- by EatSteam as SteamFx emitters; and, for each bite the server announces on Remotes.BiteMoment (BiteMomentLink), the
-- PERFECT word over the eater and the moment's sound from them (EatMomentFx). The eater's own client already played its
-- use's and reaction's sounds on pressing; it shows the word and hears only a NEW WRAP's. FoodClient and HandClient are
-- the hand's; this script only reads attributes and the remote.
-- Script (RunContext Client by its meta file) at ReplicatedStorage.DalbitFood.EatFxClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/EatFxClient.client.luau.
local Players = game:GetService("Players")

local BiteMomentLink = require("./BiteMomentLink")
local EatFxRules = require("./EatFxRules")
local EatMomentFx = require("./EatMomentFx")
local EatPlateSteam = require("./EatPlateSteam")
local EatSteam = require("./EatSteam")
local EatToolSteam = require("./EatToolSteam")
local Scope = require("./Scope")
local Kit = require("../DalbitShared/Kit")

local session = Scope.new() -- the script's own lifetime
local player = Players.LocalPlayer

local steams = EatSteam.new(Kit.Food.Eat.Hot.Steam, session)
EatToolSteam.watch(Kit, steams, session)
EatPlateSteam.watch(Kit, steams, session)

local fx = EatMomentFx.new(Kit, session)
BiteMomentLink.listen(script.Parent, Kit, session, function(character: Model, moment: EatFxRules.Moment)
	fx:play(character, moment, character == player.Character)
end)
