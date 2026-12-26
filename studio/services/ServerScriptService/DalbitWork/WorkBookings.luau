--!strict
-- Per-player DJ booking owner for WorkShifts. Admission reserves a WorkRules seat, then accepts
-- a pinned Profile booking before publishing. Only a token can detach or settle. Active -> detached
-- -> resolved, with a fresh token for each renewal. All callbacks synchronous. No default capability.
-- Run: luau studio/services/ServerScriptService/DalbitMix/tests/mix_vote_profile.luau
local ProfileBookings = require("../DalbitProfile/ProfileBookings")
local WorkRules = require("../../ReplicatedStorage/DalbitWork/WorkRules")
local WorkNames = require("../../ReplicatedStorage/DalbitWork/WorkNames")
local WorkConfig = require("../../ReplicatedStorage/DalbitWork/WorkConfig")
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")

type Chip = WorkConfig.Chip
type Shift = WorkRules.Shift
export type Deps = {
	profile: ProfileBookings.Api,
	book: WorkRules.Book,
	chips: { [string]: Chip },
	stat: string?,
	token: () -> string,
	now: () -> number,
	present: (Player) -> boolean,
	at: (Player) -> { number },
	canBook: (Player) -> boolean,
	nameFor: (Player, Chip) -> string?,
	releaseNpc: (Player) -> (),
	begin: (Player, Chip, Shift, boolean) -> (),
	finish: (Player, Shift, string?) -> (),
	switch: (Player) -> (),
	stopped: (Player, string) -> (),
	say: (string, string) -> (),
}
export type Api = {
	seat: (Player, string, boolean, boolean, boolean) -> (string?, boolean),
	job: (string) -> number?,
	busy: (string) -> boolean,
	hold: ({ string }, number, () -> ()) -> boolean,
	detach: (string, string, boolean) -> (string?, boolean),
	resolve: (string, boolean, string?, string, number) -> number,
	release: (string) -> (),
	present: (string) -> boolean,
	active: (string) -> boolean,
	current: (Player) -> string?,
	matches: (string, Player) -> boolean,
	stop: (string, string?) -> (),
}
type Booking = {
	player: Player,
	shift: Shift,
	guest: boolean,
	stopping: boolean,
	line: string?,
	held: boolean,
	settled: boolean,
}
local WorkBookings = {}
local Outcome = MixLineNames.Outcome
local WHY: { [string]: string } = table.freeze({
	[Outcome.Completed :: string] = WorkNames.ClockOutWhy.Completed,
	[Outcome.Forfeit :: string] = WorkNames.ClockOutWhy.Forfeit,
})

function WorkBookings.new(d: Deps): Api
	local profile = d.profile
	assert(
		profile.accept
			and profile.job
			and profile.hold
			and profile.detach
			and profile.resolve
			and profile.release
			and profile.drain
			and d.stopped,
		"WorkBookings: incomplete capability"
	)
	local entries: { [string]: Booking } = {}
	local current: { [Player]: string } = {}
	local closing: { [Player]: boolean } = {}
	local api = {} :: Api

	function api.current(player)
		return current[player]
	end
	function api.matches(token, player)
		local b = entries[token]
		return b ~= nil and b.player == player
	end
	function api.present(token)
		local b = entries[token]
		return b ~= nil and d.present(b.player)
	end
	function api.active(token)
		local b = entries[token]
		return b ~= nil and current[b.player] == token and d.book.shifts[b.player] == b.shift
	end

	local function admit(player: Player, shift: Shift, guest: boolean): (string?, boolean)
		if not d.present(player) or not d.canBook(player) then
			return nil, false
		end
		local token = d.token()
		if token == "" or entries[token] ~= nil then
			return nil, false
		end
		local accepted, earns = profile.accept(player, token, guest, function()
			api.stop(token, nil)
		end)
		if not accepted then
			return nil, false
		end
		entries[token] = {
			player = player,
			shift = shift,
			guest = guest,
			stopping = false,
			line = nil,
			held = false,
			settled = false,
		}
		current[player] = token
		return token, earns
	end

	function api.seat(player, id, retire, apart, guest)
		local chip = d.chips[id]
		if
			chip == nil
			or chip.line ~= true
			or chip.role ~= WorkNames.Role.Dj
			or closing[player]
			or not d.present(player)
			or not d.canBook(player)
		then
			return nil, false
		end
		local old = current[player]
		if old ~= nil then
			api.stop(old, nil)
		elseif d.book.shifts[player] ~= nil then
			d.switch(player)
		end
		if d.book.shifts[player] ~= nil then
			return nil, false
		end
		local name = if retire then d.nameFor(player, chip) else string.format(WorkNames.SeatName, id, player.UserId)
		if name == nil then
			return nil, false
		end
		local shift = WorkRules.seat(d.book, player, chip, name, d.now(), d.at(player), apart)
		if shift ~= nil then
			local token, earns = admit(player, shift, guest)
			if token ~= nil then
				d.begin(player, chip, shift, apart)
				return token, earns
			end
			WorkRules.clockOut(d.book, player)
		end
		if retire then
			d.releaseNpc(player)
		end
		d.say("admit", "WorkBookings: DJ seat refused, reservation released")
		return nil, false
	end

	function api.busy(token)
		if not api.active(token) then
			return false
		end
		WorkRules.jobDone(entries[token].shift, d.now())
		return true
	end

	function api.job(token)
		if not api.active(token) or not api.present(token) then
			return nil
		end
		local amount = profile.job(token, d.stat)
		if amount ~= nil then
			api.busy(token)
		end
		return amount
	end

	function api.hold(tokens, deadline, check)
		for _, token in tokens do
			if not api.active(token) then
				return false
			end
		end
		if not profile.hold(tokens, deadline, check) then
			return false
		end
		for _, token in tokens do
			entries[token].held = true
		end
		return true
	end

	function api.detach(token, outcome, carry)
		if not api.active(token) then
			return nil, false
		end
		local b = entries[token]
		local player, shift = b.player, b.shift
		current[player] = nil
		closing[player] = true
		local ok = profile.detach(token, WHY[outcome])
		if ok and carry and not b.stopping then
			local nextToken, earns = admit(player, shift, b.guest)
			if nextToken ~= nil then
				local now = d.now()
				shift.since, shift.movedAt, shift.jobAt, shift.still = now, now, now, d.at(player)
				closing[player] = nil
				return nextToken, earns
			end
			d.say("renew", "WorkBookings: renewal refused, releasing control")
		end
		WorkRules.clockOut(d.book, player)
		d.finish(player, shift, b.line)
		closing[player] = nil
		return nil, false
	end

	function api.resolve(token, forfeit, word, zone, at)
		local b = entries[token]
		if b == nil or b.settled or api.active(token) then
			return 0
		end
		b.settled = true
		local amount = profile.resolve(token, forfeit, word, zone, at)
		if not b.held then
			entries[token] = nil
		end
		return amount
	end

	function api.release(token)
		local b = entries[token]
		if b ~= nil and b.held then
			b.held = false
			if b.settled then
				entries[token] = nil
			end
			profile.release(token)
		end
	end

	-- Outside close (idle, switch, leave, teardown): let the line determine the result first.
	-- If the line has already gone, preserve the ballot hold and default to a plain close.
	function api.stop(token, line)
		if not api.active(token) then
			return
		end
		local b = entries[token]
		if b.stopping then
			return
		end
		b.stopping = true
		b.line = line
		d.stopped(b.player, token)
		if api.active(token) then
			api.detach(token, Outcome.Left, false)
			if not b.held then
				api.resolve(token, false, nil, "", d.now())
			end
		end
	end

	return table.freeze(api)
end

return table.freeze(WorkBookings)
