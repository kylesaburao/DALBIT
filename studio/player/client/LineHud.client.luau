--!strict
-- THE LINE's cook HUD, on each client (brief 61 item 52; docs/detail-notes/61/phase2-design.md "THE LINE"): the server
-- fires LineNames.Remote (a RemoteEvent in ReplicatedStorage.<LineNames.Folder>) to the cook only, with a LineNames.State
-- while a timed step is current and nil when none is. This script draws it over the State's station (LineHudView: a hold's
-- ring that fills while the player holds the prompt, a ring step's cycling ring, FLIP's bar) and hides it on nil, on a
-- State that is malformed, or whose station is not a part (each with a warning, once per reason). A hold's seconds are
-- the client's own, from ProximityPromptService's hold begin and end while a Hold step is showing: the server measures
-- the mark, this is the ring's look only. It also starts LineGlint, the sheen on a laid Perfect dish. The remote and the
-- folder may not exist yet: the script waits for them by ChildAdded, with no yield and no polling. Its connections last
-- the script's life.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.LineHud. Mirror of
-- studio/player/client/LineHud.client.luau in the project folder.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local LineNames = require("../DalbitLine/LineNames")
local whenChild = require("./LineWhenChild")
local LineGlint = require("./LineGlint")
local LineHudRules = require("../DalbitLine/LineHudRules")
local LineHudView = require("./LineHudView")
local PlayerNames = require("./PlayerNames")
local Scope = require("../DalbitShared/Scope")

local MODULE = "LineHud"
local SHARED = PlayerNames.Shared

local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
local player = Players.LocalPlayer
local scope = Scope.new()
local view = LineHudView.new(player:WaitForChild(PlayerNames.Roblox.PlayerGui), Kit, scope)
local warned: { [string]: boolean } = {}

local function warnOnce(reason: string)
	if not warned[reason] then
		warned[reason] = true
		warn(MODULE .. ": " .. reason)
	end
end

local function onState(state: any)
	if state == nil then
		view.hide()
		return
	end
	if not LineHudRules.accepts(state) then
		view.hide()
		warnOnce("a malformed " .. LineNames.Remote .. " state was dropped")
		return
	end
	local station = state.station
	if station == nil or not station:IsA("BasePart") then
		view.hide()
		warnOnce(LineNames.Remote .. " state for " .. tostring(state.step) .. " has no station part: no ring is drawn")
		return
	end
	view.show(state :: LineNames.State, station)
end

local function connectRemote(remote: Instance)
	if not remote:IsA("RemoteEvent") then
		warnOnce(LineNames.Remote .. " is a " .. remote.ClassName .. ", not a RemoteEvent: the cook's HUD is off")
		return
	end
	scope:add((remote :: RemoteEvent).OnClientEvent:Connect(onState))
end

whenChild(ReplicatedStorage, LineNames.Folder, scope, function(folder)
	whenChild(folder, LineNames.Remote, scope, connectRemote)
end)

scope:add(ProximityPromptService.PromptButtonHoldBegan:Connect(function(_, who)
	if who == player then
		view.holdBegan()
	end
end))
scope:add(ProximityPromptService.PromptButtonHoldEnded:Connect(function(_, who)
	if who == player then
		view.holdEnded()
	end
end))

LineGlint.new(Kit, scope)
