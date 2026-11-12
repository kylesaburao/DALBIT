--!strict
-- The hall player DJ line's HUD, on each client (docs/detail-notes/61/dj-workflow.md sections 1 and 2; brief 61 items 93, 128 and
-- 132). It reads what the server publishes (the HallMixLine Configuration's MixLineNames.Strip attributes and the local Player's
-- MixLineNames.Mine attributes), has MixLineView turn them into rows, and has MixLineHudView draw them at the screen's left edge
-- under the chat window (brief 61 item 149): the player's own YOU ARE 3RD with LEAVE DJ LINE, YOU'RE UP, TAKE THE DECKS with
-- its clock, a B2B invite's ACCEPT and DECLINE, the turn-end card with REJOIN DJ LINE, and the vote card's SKIP DJ and the
-- vote's YES and NO; nothing names the player on the decks. A turn-end card the gamepad's B closed (MixLineHudView) stays
-- closed until its end: the next card, with another end, shows (MixLineView.model's closedEndsAt). A press sends its line
-- verb to the MixNames.Remote.Request remote as the one-field request MixState.Shape gives it; the server checks it. It also copies the player's own Action word onto the console's one
-- ProximityPrompt (found under Workspace by MixLineNames.Console), so each player's prompt reads their own words, and turns the
-- prompt off for a player on the decks.
-- It redraws when an attribute changes (coalesced to once a frame) and once on each second boundary of a clock on screen (the
-- model's refreshAt); nothing runs per frame. Each button's look is its role's (MixLineHudView). Hall presence is not published to clients yet, so the vote card shows wherever a
-- player DJs, with one warning. Every connection and instance is the script's scope's.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.MixLineHud. Mirror of
-- studio/player/client/MixLineHud.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MixLineNames = require("../DalbitMix/MixLineNames")
local MixLineView = require("../DalbitMix/MixLineView")
local MixNames = require("../DalbitMix/MixNames")
local Scope = require("../DalbitShared/Scope")
local LineWhenChild = require("./LineWhenChild")
local MixLineHudView = require("./MixLineHudView")
local PlayerNames = require("./PlayerNames")

type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local MODULE = "MixLineHud: "

local player = Players.LocalPlayer
local SHARED = PlayerNames.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
local scope = Scope.new()
local warned: { [string]: boolean } = {}

local function warnOnce(reason: string, message: string)
	if not warned[reason] then
		warned[reason] = true
		warn(MODULE .. message)
	end
end

-- ---------------------------------------------------------------- presses
local request: RemoteEvent? = nil

local function send(verb: string)
	local remote = request
	if remote == nil then
		warnOnce("remote", MixNames.Remote.Request .. " is not there yet: a press is dropped")
		return
	end
	remote:FireServer({ [MixNames.Field.Verb] = verb })
end

LineWhenChild(ReplicatedStorage, MixNames.Remote.Parent, scope, function(folder)
	LineWhenChild(folder, MixNames.Remote.Request, scope, function(remote)
		if remote:IsA("RemoteEvent") then
			request = remote
		else
			warnOnce(
				"remoteclass",
				MixNames.Remote.Request .. " is a " .. remote.ClassName .. ", not a RemoteEvent: line presses are off"
			)
		end
	end)
end)

-- ---------------------------------------------------------------- the rows
local config: Instance? = nil
local closedEndsAt: number? = nil -- the end of the turn-end card the player closed
local schedule: () -> ()
local function mineOf(): MixLineView.Mine
	return MixLineView.mineOf(function(name: string): unknown
		return player:GetAttribute(name)
	end)
end
local view = MixLineHudView.new(player:WaitForChild(PlayerNames.Roblox.PlayerGui), {
	send = send,
	close = function()
		closedEndsAt = mineOf().setWordEndsAt
		schedule()
	end,
	player = player,
	edgeOpen = Kit.Display.EdgeOpenAttribute,
	edgeBox = Kit.Display.EdgeBoxAttribute,
}, scope)
local pending: thread? = nil
local timed: thread? = nil
local prompt: ProximityPrompt? = nil

local function syncPrompt(mine: MixLineView.Mine)
	local target = prompt
	if target == nil then
		return
	end
	local word = MixLineView.actionWord(mine.action)
	target.Enabled = word ~= ""
	if word ~= "" then
		target.ActionText = word
	end
end

local refresh: () -> ()
function refresh()
	if timed ~= nil then
		task.cancel(timed)
		timed = nil
	end
	local source = config
	local strip = MixLineView.stripOf(function(name: string): unknown
		return if source ~= nil then source:GetAttribute(name) else nil
	end)
	local mine = mineOf()
	local now = Workspace:GetServerTimeNow()
	local model = MixLineView.model(strip, mine, now, true, closedEndsAt)
	view.render(model)
	syncPrompt(mine)
	local at = model.refreshAt
	if at ~= nil then
		timed = task.delay(math.max(0, at - now), function()
			timed = nil
			refresh()
		end)
	end
end

function schedule()
	if pending ~= nil then
		return
	end
	pending = task.defer(function()
		pending = nil
		refresh()
	end)
end

local function watch(target: Instance, names: { [string]: string })
	for _, name in names do
		scope:add(target:GetAttributeChangedSignal(name):Connect(schedule))
	end
end

warnOnce("presence", "the hall's presence is not published to clients, so the vote card shows wherever a player DJs")
watch(player, MixLineNames.Mine)
LineWhenChild(ReplicatedStorage, MixLineNames.State.Name, scope, function(found)
	config = found
	watch(found, MixLineNames.Strip)
	schedule()
end)

local Console = MixLineNames.Console
LineWhenChild(Workspace, Console.Folder, scope, function(folder)
	LineWhenChild(folder, Console.Part, scope, function(part)
		LineWhenChild(part, Console.Prompt, scope, function(found)
			if found:IsA("ProximityPrompt") then
				prompt = found
				schedule()
			else
				warnOnce(
					"prompt",
					Console.Prompt
						.. " is a "
						.. found.ClassName
						.. ", not a ProximityPrompt: its words stay the server's"
				)
			end
		end)
	end)
end)

scope:add(function()
	if pending ~= nil then
		task.cancel(pending)
	end
	if timed ~= nil then
		task.cancel(timed)
	end
end)
schedule()
