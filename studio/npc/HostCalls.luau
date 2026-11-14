--!strict
-- The host desk's command-bar bridge (brief 29; HostDesk's header): the calls ServerStorage.<ServerFolder>.<CallName>
-- runs by name (a command-bar require is not the game's module), players named by UserId: request, pending,
-- freeTables, assign, picker, holds, book, release, rooms, seats, invite, accept. Each call reads HostDesk's API when it
-- runs, and HostDesk's holds, room tables and seats through what HostDesk hands it. HostDesk is its one caller.
--   HostCalls.new(desk, inner) -> Calls -- the calls over desk (the HostDesk module) and inner (HostDesk's state)
-- Types: Desk (the HostDesk API the calls use), Inner, Calls.
-- ModuleScript at ServerScriptService.DalbitNpcs.HostCalls. Mirror of studio/npc/HostCalls.luau in the project folder.
local Players = game:GetService("Players")

local Claims = require("./Claims")
local HostRules = require("./HostRules")
local HostRooms = require("./HostRooms")

export type Desk = {
	request: (players: { Player }, desk: string?) -> number?,
	pending: () -> { HostRules.Request },
	freeTables: (size: number, members: { Player }?) -> { string },
	assign: (id: number, key: string) -> (boolean, string?),
	setPicker: (fn: any?) -> (),
	book: (player: Player, id: string) -> (boolean, string?),
	release: (player: Player) -> string?,
	rooms: () -> { { id: string, name: string, booker: Player? } },
	invite: (from: Player, to: Player) -> (number?, string?),
	accept: (player: Player, id: number) -> (boolean, string?),
}
export type Inner = {
	holds: { HostRules.Hold }, -- HostDesk's live list
	roomTables: (id: string) -> { string }, -- a room's grill keys
	seatsOf: (key: string) -> { Seat }, -- a table's seats
}
-- a call's arguments come from the command bar: any values
export type Calls = { [string]: (...any) -> ...any }

local HostCalls = {}

-- the reason a call names no player
local NO_PLAYER = HostRules.Reason.NoPlayer
-- a seat's owner that is neither a player hold nor free
local OTHER = "Other"

local function byId(userId: any): Player?
	return if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
end
local function ids(list: { Player }): { number }
	local out = {}
	for _, player in list do
		table.insert(out, player.UserId)
	end
	return out
end

function HostCalls.new(desk: Desk, inner: Inner): Calls
	return {
		request = function(...)
			local list = {}
			for _, userId in { ... } do
				local player = byId(userId)
				if player ~= nil then
					table.insert(list, player)
				end
			end
			return desk.request(list)
		end,
		pending = function()
			local out = {}
			for _, r in desk.pending() do
				table.insert(out, { id = r.id, players = ids(r.players), party = r.party, size = r.size })
			end
			return out
		end,
		freeTables = function(size)
			return desk.freeTables(size)
		end,
		assign = function(id, key)
			return desk.assign(id, key)
		end,
		-- true: a stand-in player host's picker (requests stay pending); false: none (they go to the NPC host)
		picker = function(on)
			desk.setPicker(if on then function() end else nil)
			return on == true
		end,
		holds = function()
			local out = {}
			for _, h in inner.holds do
				table.insert(
					out,
					{ id = h.id, kind = h.kind, key = h.key, members = ids(h.members), arrived = h.arrived }
				)
			end
			return out
		end,
		book = function(userId, room)
			local player = byId(userId)
			if not player then
				return false, NO_PLAYER
			end
			return desk.book(player, room)
		end,
		release = function(userId)
			local player = byId(userId)
			return player and desk.release(player)
		end,
		rooms = function()
			local out = {}
			for _, r in desk.rooms() do
				local lights, plates, washes = HostRooms.counts(r.id)
				table.insert(out, {
					id = r.id,
					booker = r.booker and r.booker.UserId,
					tables = inner.roomTables(r.id),
					lights = lights,
					plates = plates,
					washes = washes,
				})
			end
			return out
		end,
		-- a table's seats as Claims and the seat see them: { name, occupied, owner } (owner: a player hold's kind,
		-- "Other" for any other claim, an NPC party's included, or nil)
		seats = function(key)
			local out = {}
			for _, seat in inner.seatsOf(key) do
				local owner = Claims.owner(seat)
				table.insert(out, {
					name = seat.Name,
					occupied = seat.Occupant ~= nil,
					owner = if HostRules.isPlayerHold(owner) then owner.kind elseif owner ~= nil then OTHER else nil,
				})
			end
			return out
		end,
		invite = function(fromId, toId)
			local from, to = byId(fromId), byId(toId)
			if not (from and to) then
				return nil, NO_PLAYER
			end
			return desk.invite(from, to)
		end,
		accept = function(userId, id)
			local player = byId(userId)
			if not player then
				return false, NO_PLAYER
			end
			return desk.accept(player, id)
		end,
	}
end

return HostCalls
