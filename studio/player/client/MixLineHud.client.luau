--!strict
-- The player DJ line's HUD, on each client (docs/detail-notes/61/dj-workflow.md sections 1 and 2; brief 61 items 93, 128, 132
-- and 140). It reads what the server publishes (the local Player's MixLineNames.Mine attributes), has MixLineView turn them
-- into rows, and has MixLineHudView draw them at the screen's left edge under the chat window (brief 61 items 149 and 159): YOU'RE UP, TAKE THE DECKS with its clock and the turn-end card with
-- REJOIN DJ LINE; the waiting place, the B2B invite, the vote and the notices are the DJ LINE panel's (DjLine). Nothing names
-- the player on the decks. A turn-end card the gamepad's B closed (MixLineHudView) stays
-- closed until its end: the next card, with another end, shows (MixLineView.model's closedEndsAt). A press sends its line
-- verb to the MixNames.Remote.Request remote as the one-field request MixState.Shape gives it; the server checks it. It also
-- copies the player's own Action word onto every console ProximityPrompt of the venue it is bound to (MixBound: under Workspace
-- by the venue's MixVenues names.console, then each of MixLineNames.Console's Part and, where the venue has one, DeckPart, then
-- Prompt; a change of venue drops them and finds the new venue's), so each player's prompts read their own words, and turns
-- them for a player on the decks too (LEAVE THE DECKS: a press fires MixLeaveAsk's event, which MixPanel answers by opening its
-- LEAVE THE DECKS? confirm; the server does nothing on that press). On a part where the DJ panel's reopen prompt shows (the panel
-- is closed; MixReopenState) its prompt is hidden, so a part shows OPEN DECKS while the panel is closed and LEAVE THE DECKS while it
-- is open. A press of a console prompt while the action is Take sets HudNames.Attr.PromptPending on
-- them (the house prompt look pulses it), until MixPendRules.ended: the role landed, the call was taken back, a refusal came
-- or the offer is over; a rebind or the script's end clears it. ProximityPrompt.Triggered fires on the triggering client
-- (Roblox's ProximityPrompt documentation; HousePrompts connects it there too).
-- It redraws when an attribute changes (coalesced to once a frame) and once on each second boundary of a clock on screen (the
-- model's refreshAt); nothing runs per frame. Each button's look is its role's (MixLineHudView). Every connection and
-- instance is the script's scope's.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.MixLineHud. Mirror of
-- studio/player/client/MixLineHud.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MixLineNames = require("../DalbitMix/MixLineNames")
local MixLineView = require("../DalbitMix/MixLineView")
local MixNames = require("../DalbitMix/MixNames")
local MixPanelReopen = require("../DalbitMix/MixPanelReopen")
local Scope = require("../DalbitShared/Scope")
local HudNames = require("./HudNames")
local LineWhenChild = require("./LineWhenChild")
local MixBound = require("./MixBound")
local MixLeaveAsk = require("./MixLeaveAsk")
local MixLineHudView = require("./MixLineHudView")
local MixPendRules = require("./MixPendRules")
local MixReopenState = require("./MixReopenState")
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
	order = Kit.DjLine.CardDisplayOrder,
}, scope)
local pending: thread? = nil
local timed: thread? = nil
-- the bound venue's console prompts by their part's name (MixLineNames.Console's Part and DeckPart)
local prompts: { [string]: ProximityPrompt } = {}

-- the press awaiting its answer (MixPendRules.begin), nil when none
local held: MixPendRules.Held? = nil

local function setPending(on: boolean)
	if not on then
		held = nil
	end
	for _, target in prompts do
		target:SetAttribute(HudNames.Attr.PromptPending, on)
	end
end

local function syncPrompt(mine: MixLineView.Mine)
	local word = MixLineView.actionWord(mine.action)
	local reopenOn = MixReopenState.get()
	for partName, target in prompts do
		target.Enabled = MixPanelReopen.lineShown(word, partName, reopenOn)
		if word ~= "" then
			target.ActionText = word
		end
	end
end

local refresh: () -> ()
function refresh()
	if timed ~= nil then
		task.cancel(timed)
		timed = nil
	end
	local mine = mineOf()
	local now = Workspace:GetServerTimeNow()
	local current = held
	if current ~= nil and MixPendRules.ended(current, mine, now) then
		setPending(false)
	end
	local model = MixLineView.model(mine, now, closedEndsAt)
	view.render(model)
	syncPrompt(mine)
	local at = model.refreshAt
	local offerEnds = if held ~= nil then MixPendRules.endsAt(held) else nil
	if offerEnds ~= nil and (at == nil or offerEnds < at) then
		at = offerEnds
	end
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

watch(player, MixLineNames.Mine)
-- the reopen prompt shows or hides on a part: this part's prompt gives way to it or comes back (one console prompt per state)
scope:add(MixReopenState.onChange(schedule))

local Console = MixLineNames.Console
-- the console's parts: the JOIN point's on every venue, the decks' only where the venue's booth has one (its wait stays open)
local CONSOLE_PARTS = table.freeze({ Console.Part, Console.DeckPart })

-- a press of a console prompt while the action is Take waits for its answer
local function pressed()
	if MixLeaveAsk.opens(mineOf().action, MixLineNames.Action.LeaveDecks) then
		MixLeaveAsk.event():Fire() -- on the decks the panel asks LEAVE THE DECKS? (no pending look)
		return
	end
	local started = MixPendRules.begin(mineOf(), MixLineNames.Action.Take, held ~= nil)
	if started ~= nil then
		held = started
		for _, target in prompts do
			target:SetAttribute(HudNames.Attr.PromptPending, true)
		end
		schedule()
	end
end

local function bindPrompt(folder: Instance, partName: string, bound: Scope.Scope)
	LineWhenChild(folder, partName, bound, function(part)
		LineWhenChild(part, Console.Prompt, bound, function(found)
			if found:IsA("ProximityPrompt") then
				prompts[partName] = found
				bound:add(found.Triggered:Connect(pressed))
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
end

MixBound.watch(scope, function(entry: MixBound.Entry, bound: Scope.Scope)
	setPending(false)
	table.clear(prompts)
	LineWhenChild(Workspace, entry.names.console, bound, function(folder)
		for _, partName in CONSOLE_PARTS do
			bindPrompt(folder, partName, bound)
		end
	end)
end)

scope:add(function()
	setPending(false)
	if pending ~= nil then
		task.cancel(pending)
	end
	if timed ~= nil then
		task.cancel(timed)
	end
end)
schedule()
