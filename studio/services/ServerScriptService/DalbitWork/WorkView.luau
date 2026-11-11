--!strict
-- WorkView: each player's State, sent to its own player as JSON whenever it changes (WorkConfig.Client.State, the
-- RemoteEvent). ModuleScript at ServerScriptService.DalbitWork.WorkView.
--
-- State's JSON: { open, chips = [{ id, state }], shift = { chip, since (server time) } or nil, line (a passing line: Idle, NoGuest, an
-- Assign failure, FULL for a refused clock-in) or nil, job = Jobs.view or nil, host = WorkHost's view or nil, deck =
-- Decks.view or nil }. A State is sent when its JSON differs from the one last sent; a Ready request (or a new character)
-- clears what was last sent, so it goes again whole.
--
--   WorkView.new(ctx) -> View   ctx: { state, jobs, decks, host, event (the State RemoteEvent), say }
--   view.push(player)           the player's State, if it changed
--   view.pushAll()              every player's
-- Types: Ctx, View.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local WorkRules = require(ReplicatedStorage.DalbitWork.WorkRules)
local Decks = require("./Decks")
local Jobs = require("./Jobs")
local WorkHost = require("./WorkHost")
local WorkState = require("./WorkState")

export type Ctx = {
	state: WorkState.State,
	jobs: Jobs.Jobs,
	decks: Decks.Decks,
	host: WorkHost.Host,
	event: RemoteEvent,
	say: SayOnce.Say,
}
export type StateView = {
	open: boolean,
	chips: { WorkRules.PanelChip },
	shift: { chip: string, since: number }?,
	line: string?,
	job: Jobs.JobView?,
	host: WorkHost.HostView?,
	deck: Decks.DeckView?,
}
export type View = { push: (player: Player) -> (), pushAll: () -> () }

local WorkView = {}

function WorkView.new(ctx: Ctx): View
	local state = ctx.state
	local W = state.W

	local function build(player: Player): StateView
		local seat = WorkState.seatOf(state, player)
		if seat.line ~= nil and os.clock() - seat.lineAt >= (W.Client.LineSeconds :: number) then
			seat.line = nil
		end
		local panel = WorkRules.view(state.book, state.chips, player, seat.open)
		local shift = state.book.shifts[player]
		local deck = nil
		if shift ~= nil and state.chipById[shift.chip].deck ~= nil then
			deck = ctx.decks.view(player)
		end
		return {
			open = panel.open,
			chips = panel.chips,
			shift = panel.shift,
			line = seat.line,
			job = if shift ~= nil then ctx.jobs.view(player) else nil,
			host = ctx.host.view(player),
			deck = deck,
		}
	end

	local function push(player: Player)
		if not state.alive or player.Parent ~= Players then
			return
		end
		local seat = WorkState.seatOf(state, player)
		local ok, json = pcall(HttpService.JSONEncode, HttpService, build(player))
		if not ok then
			ctx.say(
				"encode:" .. player.Name,
				"DalbitWork.WorkView: the State of " .. player.Name .. ": " .. tostring(json)
			)
		elseif json ~= seat.sent then
			seat.sent = json
			ctx.event:FireClient(player, json)
		end
	end

	local function pushAll()
		for _, player in Players:GetPlayers() do
			push(player)
		end
	end

	return { push = push, pushAll = pushAll }
end

return WorkView
