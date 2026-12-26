--!strict
-- Server-only DJ booking capability. ProfileRoles owns admission and close effects on the original
-- session. This registry pins it until resolution and joins active work and ballots before final save.
-- The deadline driver is independent of Work and venue ticks. No production driver is installed.
-- Offline tests: DalbitMix/tests/mix_vote_profile.luau.
local ProfileSignal = require("./ProfileSignal")
local ProfileState = require("./ProfileState")

type State = ProfileState.State
export type Source = { token: string, at: number }
export type Driver = {
	now: () -> number,
	at: (deadline: number, run: () -> ()) -> boolean,
	wake: (thread) -> (),
	limit: number, -- maximum drain interval available to this host
	rated: (Player, State, string, string, Source) -> (),
	warn: (string) -> (),
}
export type Seat = {
	state: State,
	earns: boolean,
	job: (string?) -> number?,
	detach: (string?) -> boolean,
	resolve: (boolean, string?, string, Source) -> number,
}
export type Open = (Player, boolean) -> Seat?
export type Api = {
	limit: number,
	accept: (Player, string, boolean, () -> ()) -> (boolean, boolean),
	job: (string, string?) -> number?,
	hold: ({ string }, number, () -> ()) -> boolean,
	detach: (string, string?) -> boolean,
	resolve: (string, boolean, string?, string, number) -> number,
	release: (string) -> (),
	drain: (State) -> boolean,
}
type Entry = {
	seat: Seat,
	stop: () -> (),
	active: boolean,
	held: boolean,
	resolving: boolean,
	settled: boolean,
}
local ProfileBookings = {}

-- A bound selection with no bookings is legacy. An absent selection is pending and
-- cannot be used to start Work. The first ProfileApi binding owns this decision.
export type Selection = { bookings: Api? }
export type Startup = {
	bind: (Api?) -> (),
	await: (number, (number, () -> ()) -> (), (thread) -> ()) -> Selection?,
}

function ProfileBookings.startup(): Startup
	local selected: Selection? = nil
	local ready = ProfileSignal.new() :: ProfileSignal.Signal<Selection>
	local function bind(api: Api?)
		assert(selected == nil, "ProfileBookings: startup already bound")
		local choice: Selection = table.freeze({ bookings = api })
		selected = choice
		ready:Fire(choice)
	end
	local function await(limit: number, delay: (number, () -> ()) -> (), wake: (thread) -> ()): Selection?
		if selected ~= nil or not coroutine.isyieldable() then
			return selected
		end
		local waiter = coroutine.running()
		local result: Selection? = nil
		local connection: ProfileSignal.Connection
		connection = ready:Connect(function(choice)
			connection:Disconnect()
			result = choice
			wake(waiter)
		end)
		delay(limit, function()
			if connection.Connected then
				connection:Disconnect()
				wake(waiter)
			end
		end)
		coroutine.yield()
		return result
	end
	return table.freeze({ bind = bind, await = await })
end

function ProfileBookings.new(driver: Driver, open: Open): Api
	assert(
		driver.now and driver.at and driver.wake and driver.limit > 0 and driver.rated and driver.warn,
		"ProfileBookings: incomplete driver"
	)
	local entries: { [string]: Entry } = {}
	local waiting: { [State]: thread } = {}
	local api = {} :: Api
	api.limit = driver.limit

	local function empty(state: State): boolean
		for _, entry in entries do
			if entry.seat.state == state then
				return false
			end
		end
		return true
	end

	local function forget(token: string, entry: Entry)
		if entry.held or not entry.settled then
			return
		end
		entries[token] = nil
		local state = entry.seat.state
		local waiter = waiting[state]
		if waiter ~= nil and empty(state) then
			waiting[state] = nil
			driver.wake(waiter)
		end
	end

	function api.accept(player, token, guest, stop)
		if entries[token] ~= nil then
			return false, false
		end
		local seat = open(player, guest)
		if seat == nil then
			return false, false
		end
		entries[token] = { seat = seat, stop = stop, active = true, held = false, resolving = false, settled = false }
		return true, seat.earns
	end

	function api.job(token, stat)
		local entry = entries[token]
		return if entry ~= nil and entry.active then entry.seat.job(stat) else nil
	end

	function api.hold(tokens, deadline, check)
		if #tokens == 0 or deadline <= driver.now() then
			return false
		end
		local group: { Entry } = {}
		for _, token in tokens do
			local entry = entries[token]
			if
				entry == nil
				or not entry.active
				or entry.held
				or entry.seat.state.leaving
				or table.find(group, entry) ~= nil
			then
				return false
			end
			table.insert(group, entry)
		end
		local function verdict()
			for _, entry in group do
				if entry.held then
					local ok: boolean, err: unknown = pcall(check)
					if not ok then
						driver.warn("ProfileBookings: verdict failed: " .. tostring(err))
					end
					return
				end
			end
		end
		if not driver.at(deadline, verdict) then
			driver.warn("ProfileBookings: verdict driver unavailable")
			return false
		end
		for _, entry in group do
			entry.held = true
		end
		return true
	end

	function api.detach(token, why)
		local entry = entries[token]
		if entry == nil or not entry.active then
			return false
		end
		entry.active = false
		return entry.seat.detach(why)
	end

	function api.resolve(token, forfeit, word, zone, at)
		local entry = entries[token]
		if entry == nil or entry.active or entry.resolving or entry.settled then
			return 0
		end
		entry.resolving = true
		local amount = entry.seat.resolve(forfeit, word, zone, table.freeze({ token = token, at = at }))
		entry.settled = true
		forget(token, entry)
		return amount
	end

	function api.release(token)
		local entry = entries[token]
		if entry ~= nil then
			entry.held = false
			forget(token, entry)
		end
	end

	function api.drain(state)
		for _, entry in table.clone(entries) do
			if entry.seat.state == state and entry.active then
				entry.stop()
			end
		end
		if empty(state) then
			return true
		end
		local waiter = coroutine.running()
		if
			coroutine.isyieldable()
			and driver.at(driver.now() + driver.limit, function()
				if waiting[state] == waiter then
					waiting[state] = nil
					driver.wake(waiter)
				end
			end)
		then
			waiting[state] = waiter
			coroutine.yield()
			if empty(state) then
				return true
			end
		end
		driver.warn("ProfileBookings: settlement incomplete, retaining original session")
		return false
	end

	return table.freeze(api)
end

return table.freeze(ProfileBookings)
