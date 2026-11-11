--!strict
-- WorkHost: the player host's side of the host desk (ServerScriptService.DalbitNpcs.HostDesk, WorkConfig.Hooks.HostDesk, found
-- by a nil-safe watch). While a player is on a chip with the Seat job, HostDesk.setPicker(fn) (fn sends the host's State),
-- HostDesk.isHost is true for that player and HostDesk.openHost opens their HOST panel; at clock-out the desk is as it was
-- (every pending request goes to the NPC host again). The HOST panel lists pending() with each request's freeTables(size,
-- players) (a booker's room among them), sent again on HostDesk.Changed; a pick that holds counts guestsSeated.
-- ModuleScript at ServerScriptService.DalbitWork.WorkHost.
--
--   WorkHost.new(ctx) -> Host   ctx: { W, state, numberOf (a table's number by key), push, say, scope }
--   host.take(player)           the player is the host: the desk's hooks set (now, or when the desk appears)
--   host.release()              the hooks undone
--   host.view(player) -> HostView?  State.host: { open, pending = [{ id, party, size, tables = [{ key, number? }] }] }, nil
--                               for anyone but the host or with no desk
--   host.assign(player, requestId, grillKey) -> (boolean, string?)  the host's pick (HostDesk.assign): true when it holds,
--                               else false and the line to show (Client.NoParties with no such request, else NoTables)
-- Types: Ctx, Host, HostView.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkState = require("./WorkState")
local WorkWatch = require("./WorkWatch")

type Request = { id: number, party: unknown, size: number, players: { Player } }
type Desk = {
	setPicker: (fn: ((id: unknown) -> ())?) -> (),
	pending: () -> { Request },
	freeTables: (size: number, players: { Player }) -> { string },
	assign: (id: number, key: string) -> (boolean, string?),
	isHost: (player: Player) -> boolean,
	openHost: (player: Player) -> (),
	Changed: BindableEvent?,
}
export type Ctx = {
	W: WorkConfig.Config,
	state: WorkState.State,
	numberOf: (key: unknown) -> number?,
	push: (player: Player) -> (),
	say: SayOnce.Say,
	scope: Scope.Scope,
}
export type HostView = {
	open: boolean,
	pending: { { id: number, party: unknown, size: number, tables: { { key: string, number: number? } } } },
}
export type Host = {
	take: (player: Player) -> (),
	release: () -> (),
	view: (player: Player) -> HostView?,
	assign: (player: Player, requestId: number, grillKey: string) -> (boolean, string?),
}

local WorkHost = {}

local DESK_FUNCTIONS = { "setPicker", "pending", "freeTables", "assign" }

function WorkHost.new(ctx: Ctx): Host
	local state = ctx.state
	local desk: Desk? = nil
	local saved: { isHost: (Player) -> boolean, openHost: (Player) -> () }? = nil

	local function hostHooks()
		local d, host = desk, state.hostPlayer
		if d == nil or host == nil or saved ~= nil then
			return
		end
		local was = { isHost = d.isHost, openHost = d.openHost }
		saved = was
		d.isHost = function(player)
			return player == host or was.isHost(player)
		end
		d.openHost = function(player)
			if player == host then
				WorkState.seatOf(state, player).hostOpen = true
				ctx.push(player)
			else
				was.openHost(player)
			end
		end
		pcall(d.setPicker, function(_id)
			ctx.push(host)
		end)
	end

	local function unhook()
		local d, was = desk, saved
		if d ~= nil and was ~= nil then
			d.isHost, d.openHost = was.isHost, was.openHost
			pcall(d.setPicker, nil)
		end
		saved = nil
	end

	WorkWatch.at(ctx.scope, ctx.W.Hooks.HostDesk, function(m)
		local found = WorkWatch.module(m, DESK_FUNCTIONS, ctx.say)
		if found == nil or found == desk then
			return
		end
		unhook()
		desk = found
		local changed = found.Changed
		if typeof(changed) == "Instance" and changed:IsA("BindableEvent") then
			ctx.scope:add(changed.Event:Connect(function()
				if state.hostPlayer ~= nil and desk == found then
					ctx.push(state.hostPlayer)
				end
			end))
		end
		hostHooks()
	end)

	local function take(player: Player)
		state.hostPlayer = player
		hostHooks()
	end

	local function release()
		unhook()
		local host = state.hostPlayer
		state.hostPlayer = nil
		if host ~= nil then
			WorkState.seatOf(state, host).hostOpen = false
		end
	end

	-- the desk's lists, each in a pcall: a desk that errors gives nothing and is warned of once
	local function pendingOf(d: Desk): { Request }
		local ok, list = pcall(function(): { Request }
			return d.pending()
		end)
		if not ok then
			ctx.say("pending", "DalbitWork.WorkHost: the host desk's pending: " .. tostring(list))
			return {}
		end
		return list
	end

	local function tablesOf(d: Desk, r: Request): { string }
		local ok, keys = pcall(function(): { string }
			return d.freeTables(r.size, r.players)
		end)
		if not ok then
			ctx.say("tables", "DalbitWork.WorkHost: the host desk's free tables: " .. tostring(keys))
			return {}
		end
		return keys
	end

	local function view(player: Player): HostView?
		local d = desk
		if d == nil or player ~= state.hostPlayer then
			return nil
		end
		local out = {}
		for _, r in pendingOf(d) do
			local tables = {}
			for _, key in tablesOf(d, r) do
				table.insert(tables, { key = key, number = ctx.numberOf(key) })
			end
			table.insert(out, { id = r.id, party = r.party, size = r.size, tables = tables })
		end
		return { open = WorkState.seatOf(state, player).hostOpen, pending = out }
	end

	local function assign(player: Player, requestId: number, grillKey: string): (boolean, string?)
		local d = desk
		if d == nil or player ~= state.hostPlayer then
			return false, nil
		end
		local ok, held = pcall(function(): boolean
			local holds = d.assign(requestId, grillKey)
			return holds
		end)
		if ok and held then
			return true, nil
		end
		local listed = false
		for _, r in pendingOf(d) do
			listed = listed or r.id == requestId
		end
		return false, if listed then ctx.W.Client.NoTables :: string else ctx.W.Client.NoParties :: string
	end

	return { take = take, release = release, view = view, assign = assign }
end

return WorkHost
