--!strict
-- WorkRequests: the Request remote's server side (docs/ops/rules.md "Remotes trust nothing"). Every request is checked
-- (WorkArgs: the verb, each argument's type and bounds), rate limited per player and act (DalbitShared.Limiter: a repeat inside
-- Client.ServerGap (a share of the client's send gap) is dropped, a Do per its offer verb, a Deck per its verb and a Pad per its pad), then handled. What it
-- trusts of the client is nothing: a chip is booked by WorkRules, a press is checked against the player's own offers and
-- their reach by Jobs, a host pick by the host desk. No WORK action can block, eject or touch another player. A dropped
-- request is warned once per verb. ModuleScript at ServerScriptService.DalbitWork.WorkRequests.
--
-- Verbs (WorkNames.Request): ClockIn (chip id), ClockOut, Close (panel: nil closes all three), Ready (the client is
-- listening: its State is sent again whole), Do (offer verb, offer id), Hold (offer verb, offer id: a held step's hold-begin), Match (plate id, ticket id), Call (ticket id, or nil to ring only),
-- Mix (taps, method), Assign (request id, grill key: the player host's pick; a failure's line), Deck (deck verb, value).
-- A new character has its State sent again whole, as a Ready does.
-- A player who leaves the server is clocked out and forgotten, except a DJ line seat (DeckHooks.active with the hall claimed):
-- the line ends that seat itself (DalbitMix's own PlayerRemoving, MixLine.seatEnded), so the turn's outcome decides its pay
-- whichever handler runs first; Work forgets the player once every PlayerRemoving handler has run, and a seat the line left
-- open by then is clocked out with a warning.
--
--   WorkRequests.new(ctx) -> ()   ctx: Ctx below; connects the remote and the player listeners to ctx.scope
-- Types: Ctx.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkArgs = require(ReplicatedStorage.DalbitWork.WorkArgs)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local DeckHooks = require("./DeckHooks")
local Decks = require("./Decks")
local Jobs = require("./Jobs")
local WorkHost = require("./WorkHost")
local WorkShifts = require("./WorkShifts")
local WorkState = require("./WorkState")
local WorkView = require("./WorkView")

export type Ctx = {
	state: WorkState.State,
	request: RemoteEvent,
	shifts: WorkShifts.Shifts,
	jobs: Jobs.Jobs,
	decks: Decks.Decks,
	host: WorkHost.Host,
	view: WorkView.View,
	done: (player: Player, verb: string) -> (),
	say: SayOnce.Say,
	scope: Scope.Scope,
}

local WorkRequests = {}

local Request, Panel = WorkNames.Request, WorkNames.Panel
local ACT_SEPARATOR = ":" -- between a verb and what it is counted per

function WorkRequests.new(ctx: Ctx)
	local state, W = ctx.state, ctx.state.W
	local args = WorkArgs.new({
		request = WorkNames.Request,
		panel = WorkNames.Panel,
		offer = WorkNames.Offer,
		deckVerb = WorkNames.DeckVerb,
		pads = W.Decks.Pads,
		maxTaps = W.Bar.MaxTaps,
		maxText = W.Client.MaxText :: number,
		separator = ACT_SEPARATOR,
	})
	local gaps: Limiter.Gaps = {}
	for _, act in args.acts() do
		gaps[act] = W.Client.ServerGap :: number
	end
	local limiter = Limiter.new(gaps, ctx.say) :: Limiter.Limiter<Player>

	local function close(player: Player, panel: unknown)
		local seat = WorkState.seatOf(state, player)
		if panel == nil or panel == Panel.Work then
			seat.open = false
		end
		if panel == nil or panel == Panel.Host then
			seat.hostOpen = false
		end
		if panel == nil or panel == Panel.Mix then
			ctx.jobs.request(player, Request.Close, nil, nil)
		end
	end

	local function assign(player: Player, id: unknown, key: unknown)
		if player ~= state.hostPlayer or type(id) ~= "number" or type(key) ~= "string" then
			return
		end
		local held, line = ctx.host.assign(player, id, key)
		if held then
			ctx.done(player, WorkNames.Verb.Seat)
		else
			WorkState.say(state, player, line)
		end
	end

	local function deck(player: Player, verb: unknown, value: unknown)
		local shift = state.book.shifts[player]
		if shift == nil or state.chipById[shift.chip].deck == nil or type(verb) ~= "string" then
			ctx.say(
				"deckoff:" .. player.Name,
				"DalbitWork.WorkRequests: a Deck request from " .. player.Name .. " off the decks dropped"
			)
			return
		end
		local ok, reason = ctx.decks.request(player, verb, value)
		if not ok then
			local word = if reason ~= nil then W.Decks.RefusalWords[reason] else nil
			if word == nil then
				ctx.say(
					"deckword:" .. tostring(reason),
					"DalbitWork.WorkRequests: no word for a DECKS refusal " .. tostring(reason)
				)
			end
			WorkState.sayDeck(state, player, word)
			ctx.say(
				"deck:" .. tostring(reason),
				"DalbitWork: a DECKS " .. verb .. " from " .. player.Name .. " refused: " .. tostring(reason)
			)
		end
	end

	local function handle(player: Player, verb: string, a: unknown, b: unknown)
		if verb == Request.ClockIn then
			ctx.shifts.clockIn(player, a :: string)
		elseif verb == Request.ClockOut then
			ctx.shifts.clockOut(player, nil)
		elseif verb == Request.Close then
			close(player, a)
		elseif verb == Request.Ready then
			WorkState.seatOf(state, player).sent = nil -- the client is listening now: its State goes again whole
		elseif verb == Request.Assign then
			assign(player, a, b)
		elseif verb == Request.Deck then
			deck(player, a, b)
		elseif state.book.shifts[player] ~= nil then
			ctx.jobs.request(player, verb, a, b) -- Do, Match, Call, Mix
		end
	end

	ctx.scope:add(ctx.request.OnServerEvent:Connect(function(player: Player, verb: unknown, a: unknown, b: unknown)
		local act = args.check(verb, a, b)
		if act == nil then
			ctx.say(
				"bad:" .. tostring(verb),
				"DalbitWork: a malformed " .. tostring(verb) .. " request from " .. player.Name .. " dropped"
			)
			return
		end
		if not limiter.allow(player, act, os.clock()) then
			return
		end
		handle(player, verb :: string, a, b)
		ctx.view.push(player)
	end))

	-- a new character has its State sent again whole; a leaving player's shift, seat and limiter record are forgotten
	local listeners: { [Player]: RBXScriptConnection? } = {}
	local function forget(player: Player)
		state.seats[player] = nil
		limiter.forget(player)
		local mine = listeners[player]
		if mine ~= nil then
			mine:Disconnect()
			listeners[player] = nil
		end
	end
	-- after every PlayerRemoving handler: the DJ line has ended the seat it held (else Work closes it, warned)
	local function forgetAfterLine(player: Player)
		if DeckHooks.active(player) then
			ctx.say(
				"lineleft:" .. player.Name,
				"DalbitWork.WorkRequests: the DJ line left the seat of "
					.. player.Name
					.. " open as they left; clocked out"
			)
			ctx.shifts.clockOut(player, nil)
		end
		forget(player)
	end
	local function listen(player: Player)
		listeners[player] = player.CharacterAdded:Connect(function()
			WorkState.seatOf(state, player).sent = nil
		end)
	end
	ctx.scope:add(Players.PlayerAdded:Connect(listen))
	for _, player in Players:GetPlayers() do
		listen(player)
	end
	ctx.scope:add(Players.PlayerRemoving:Connect(function(player)
		if DeckHooks.hallClaimed() and DeckHooks.active(player) then
			task.defer(forgetAfterLine, player)
			return
		end
		ctx.shifts.clockOut(player, nil)
		forget(player)
	end))
	ctx.scope:add(function()
		for _, mine in listeners do
			if mine ~= nil then
				mine:Disconnect()
			end
		end
	end)
end

return WorkRequests
