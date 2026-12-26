--!strict
-- WorkShifts: clocking in and out and the shift pass (6c-design.md decisions 1-7). Clocking in takes the chip's NPC off the floor
-- (StaffBus.clockIn by the chip's free roster names: the house retires one and may refuse), books the shift (WorkRules), puts the
-- uniform on, tells the profile (the Shift event), starts the jobs, the decks and the host desk's hooks as the chip has them.
-- Clocking out is the reverse, the profile's event first so a leaving player's SHIFT still reaches it, and the NPC walks
-- back. ModuleScript at ServerScriptService.DalbitWork.WorkShifts.
--
--   bindDJ(selection)              attach DJ booking authority once, independently of ordinary shifts
--   bookings                       optional pinned DJ shifts, resolved independently from deck control
--   WorkShifts.new(ctx) -> Shifts   ctx: Ctx below
--   shifts.clockIn(player, chipId)  an OPEN chip the ready player may take, when the house has an entry free (no house
--                                   running: the first free name); the panel closes. A chip reading Line (the line chip,
--                                   always) the player may take goes to ctx.line instead: nothing is booked here
--   shifts.seat(player, chip, retireNpc, apart) -> boolean   a DJ seat booked with no role lock and no OPEN check
--                                   (DeckSeats'): retireNpc takes the chip's free roster name from the house as clockIn
--                                   does, else the seat is named WorkNames.SeatName (chip id, UserId) and no NPC steps
--                                   aside; apart books it as another venue's seat, which never takes over the NPC's name
--                                   (WorkRules.heir); then as clockIn, its deck started as the line's booking
--                                   (DeckRules.Booking, Decks). False when the player is on a shift or
--                                   the name is not to be had
--   shifts.clockOut(player, line, why?)   the shift ended, the NPC back (or kept aside for a DJ seat still on the chip:
--                                   WorkRules.heir), the uniform off; line shows on the player's State;
--                                   why (a WorkNames.ClockOutWhy, nil for a plain clock-out) goes with the ClockOut event
--   shifts.renew(player, why?)      the player's shift closed and a fresh one opened on the same chip and booking (DeckSeats'
--                                   renew): the profile's ClockOut event with why, then ClockIn, the shift's clocks restarted;
--                                   the NPC, uniform, jobs and decks are left as they are (no stop, so Decks' stopped hook
--                                   stays quiet). Nothing when the player is on no shift
--   shifts.pass()                   each WorkConfig.Tick: every shift's move (WorkRules.moved on the root) and the idle
--                                   clock-out (WorkRules.idle: the line Client.Idle), a player gone clocked out, the
--                                   uniforms refreshed
--   shifts.destroy()                every player clocked out
-- Types: Ctx, Shifts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local DeckRules = require(ReplicatedStorage.DalbitWork.DeckRules)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local WorkRules = require(ReplicatedStorage.DalbitWork.WorkRules)
local ProfileBookings = require("../DalbitProfile/ProfileBookings")
local WorkBookings = require("./WorkBookings")
local DeckHooks = require("./DeckHooks")
local Decks = require("./Decks")
local Jobs = require("./Jobs")
local Uniform = require("./Uniform")
local WorkAccess = require("./WorkAccess")
local WorkHost = require("./WorkHost")
local WorkState = require("./WorkState")
local WorkView = require("./WorkView")

type StaffBusT = typeof(require(ServerScriptService.DalbitNpcs.StaffBus))

export type Ctx = {
	state: WorkState.State,
	roster: WorkRules.Roster,
	staffBus: StaffBusT,
	jobs: Jobs.Jobs,
	decks: Decks.Decks,
	uniform: Uniform.Uniform,
	host: WorkHost.Host,
	access: WorkAccess.Access,
	view: WorkView.View,
	event: BindableEvent,
	say: SayOnce.Say,
	line: (player: Player) -> boolean, -- a press of a chip reading Line (DeckHooks.line)
}
export type Shifts = {
	bindDJ: (ProfileBookings.Selection) -> (),
	bookings: WorkBookings.Api?,
	clockIn: (player: Player, chipId: string) -> (),
	seat: (player: Player, chip: WorkConfig.Chip, retireNpc: boolean, apart: boolean) -> boolean,
	clockOut: (player: Player, line: string?, why: string?) -> (),
	renew: (player: Player, why: string?) -> (),
	pass: () -> (),
	destroy: () -> (),
}

local WorkShifts = {}

local ShiftEvent = WorkNames.ShiftEvent

function WorkShifts.new(ctx: Ctx): Shifts
	local state = ctx.state
	local shifts = {} :: Shifts
	local bound = false
	local W: WorkConfig.Config = state.W

	-- the roster name the player works as: the house's pick of the chip's free entries (nil: it has none to give); with
	-- no house running the first free name
	local function nameFor(player: Player, chip: WorkConfig.Chip): string?
		local free = WorkRules.free(state.book, chip)
		local clockIn = ctx.staffBus.clockIn
		if clockIn == nil then
			for _, n in chip.names do
				if free[n] == true then
					return n
				end
			end
			return nil
		end
		local ok, got = pcall(clockIn, player, free)
		if not ok then
			ctx.say("clockIn", "DalbitWork.WorkShifts: StaffBus.clockIn failed: " .. tostring(got))
			return nil
		end
		return got
	end

	local function releaseNpc(player: Player)
		local clockOut = ctx.staffBus.clockOut
		if clockOut ~= nil then
			local ok: boolean, err: unknown = pcall(clockOut, player)
			if not ok then
				ctx.say("clockOut", "DalbitWork.WorkShifts: StaffBus.clockOut failed: " .. tostring(err))
			end
		end
	end

	-- a booked shift starts: the uniform, the profile's event, the jobs, the decks (booking: a DJ seat the line booked) and the
	-- host desk's hooks
	local function begin(player: Player, chip: WorkConfig.Chip, shift: WorkRules.Shift, booking: DeckRules.Booking?)
		local entry = WorkRules.entry(ctx.roster, shift.name)
		ctx.uniform.wear(player, chip.uniform, ctx.access.piping(ctx.access.read(player), shift.role))
		if booking == nil or shifts.bookings == nil then
			ctx.event:Fire(player, ShiftEvent.ClockIn, shift.role)
		end
		ctx.jobs.start(player, chip, entry)
		if chip.deck ~= nil then
			ctx.decks.start(player, chip, booking)
		end
		if table.find(chip.jobs, WorkNames.Verb.Seat) ~= nil then
			ctx.host.take(player)
		end
		WorkState.seatOf(state, player).open = false
		ctx.view.pushAll()
	end

	-- whether the player may take the chip (its role lock); a refusal is warned and clears the passing line
	local function mayTake(player: Player, chip: WorkConfig.Chip): boolean
		if not ctx.access.canBook(player) then
			return false
		end
		if ctx.access.may(player, chip) then
			return true
		end
		ctx.say(
			"locked:" .. player.Name,
			"DalbitWork.WorkShifts: " .. player.Name .. " may not take the locked chip " .. chip.id
		)
		WorkState.say(state, player, nil)
		return false
	end

	local function clockIn(player: Player, chipId: string)
		local chip = state.chipById[chipId]
		if chip == nil then
			return
		end
		-- the line is joined from any shift: the DJ seat clocks the player out of it when the turn comes (DeckSeats)
		local chipState = WorkRules.state(state.book, chip)
		if chipState == WorkNames.State.Line then
			if mayTake(player, chip) then
				ctx.line(player)
			end
			return
		end
		if state.book.shifts[player] ~= nil or chipState ~= WorkNames.State.Open or not mayTake(player, chip) then
			return
		end
		local name = nameFor(player, chip)
		if name == nil then
			WorkState.say(state, player, W.Full) -- the house has none of the chip's staff to give: the chip reads FULL next
			return
		end
		local shift =
			WorkRules.clockIn(state.book, player, chip, name, workspace:GetServerTimeNow(), WorkState.rootAt(player))
		if shift == nil then
			releaseNpc(player)
			return
		end
		begin(player, chip, shift)
	end

	local function seat(player: Player, chip: WorkConfig.Chip, retireNpc: boolean, apart: boolean): boolean
		if not bound or shifts.bookings ~= nil or state.book.shifts[player] ~= nil then
			return false
		end
		local name = if retireNpc
			then nameFor(player, chip)
			else string.format(WorkNames.SeatName, chip.id, player.UserId)
		if name == nil then
			ctx.say(
				"seat:" .. chip.id,
				"DalbitWork.WorkShifts: no NPC of " .. chip.id .. " to step aside for a DJ seat"
			)
			return false
		end
		local shift, why = WorkRules.seat(
			state.book,
			player,
			chip,
			name,
			workspace:GetServerTimeNow(),
			WorkState.rootAt(player),
			apart
		)
		if shift == nil then
			ctx.say(
				"seat:" .. tostring(why),
				"DalbitWork.WorkShifts: a DJ seat on " .. chip.id .. " refused: " .. tostring(why)
			)
			if retireNpc then
				releaseNpc(player)
			end
			return false
		end
		begin(player, chip, shift, { apart = apart })
		return true
	end

	-- the NPC an ended shift stepped aside stays aside for a DJ seat still on the chip (WorkRules.heir): the house takes it
	-- again for that seat, which now holds its name
	local function handOver(chip: WorkConfig.Chip, ended: WorkRules.Shift)
		local heir = WorkRules.heir(state.book, chip, ended)
		if heir == nil then
			return
		end
		local shift = state.book.shifts[heir]
		local name = nameFor(heir, chip)
		if shift ~= nil and name ~= nil then
			shift.name = name
		else
			ctx.say("handover:" .. chip.id, "DalbitWork.WorkShifts: the NPC of " .. chip.id .. " could not stay aside")
		end
	end

	local function finish(player: Player, shift: WorkRules.Shift, line: string?)
		ctx.jobs.stop(player)
		if state.chipById[shift.chip].deck ~= nil then
			ctx.decks.stop(player, shifts.bookings ~= nil and shift.seat == true)
		end
		if state.hostPlayer == player then
			ctx.host.release()
		end
		ctx.uniform.remove(player)
		releaseNpc(player)
		handOver(state.chipById[shift.chip], shift)
		WorkState.say(state, player, line)
		ctx.view.pushAll()
	end

	local function clockOut(player: Player, line: string?, why: string?)
		local api = shifts.bookings
		if api ~= nil then
			local token = api.current(player)
			if token ~= nil then
				api.stop(token, line)
				return
			end
		end
		local shift = WorkRules.clockOut(state.book, player)
		if shift == nil then
			return
		end
		ctx.event:Fire(player, ShiftEvent.ClockOut, why)
		finish(player, shift, line)
	end

	local function bindDJ(selection: ProfileBookings.Selection)
		assert(not bound, "WorkShifts: DJ selection already bound")
		bound = true
		if selection.bookings == nil then
			return
		end
		shifts.bookings = WorkBookings.new({
			profile = selection.bookings,
			book = state.book,
			chips = state.chipById,
			stat = WorkRules.stat(W, WorkNames.Verb.Decks),
			token = function()
				return game:GetService("HttpService"):GenerateGUID(false)
			end,
			now = function()
				return workspace:GetServerTimeNow()
			end,
			present = function(player)
				return player.Parent == Players and state.alive
			end,
			at = WorkState.rootAt,
			canBook = ctx.access.canBook,
			nameFor = nameFor,
			releaseNpc = releaseNpc,
			begin = function(player, chip, shift, apart)
				begin(player, chip, shift, { apart = apart })
			end,
			finish = finish,
			switch = function(player)
				clockOut(player, nil)
			end,
			stopped = DeckHooks.stopped,
			say = ctx.say,
		})
	end

	local function renew(player: Player, why: string?)
		if not bound or shifts.bookings ~= nil then
			return
		end
		local shift = state.book.shifts[player]
		if shift == nil then
			ctx.say(
				"renew:off",
				"DalbitWork.WorkShifts: renew asked of " .. player.Name .. ", who is on no shift; nothing changed"
			)
			return
		end
		ctx.event:Fire(player, ShiftEvent.ClockOut, why)
		local now = workspace:GetServerTimeNow()
		shift.since, shift.movedAt, shift.jobAt, shift.still = now, now, now, WorkState.rootAt(player)
		ctx.event:Fire(player, ShiftEvent.ClockIn, shift.role)
	end

	local function pass()
		local now = workspace:GetServerTimeNow()
		for player, shift in table.clone(state.book.shifts) do
			if state.book.shifts[player] ~= shift then
				continue
			end
			if player.Parent ~= Players then
				clockOut(player, nil)
			else
				if player.Character ~= nil then
					WorkRules.moved(shift, WorkState.rootAt(player), now, W)
				end
				if
					WorkRules.idle(shift, now, W) and (shifts.bookings ~= nil or not DeckHooks.voteShift(player, false))
				then
					clockOut(player, W.Client.Idle :: string)
				else
					ctx.uniform.refresh(player)
				end
			end
		end
	end

	local function destroy()
		for player in table.clone(state.book.shifts) do
			clockOut(player, nil)
		end
	end

	shifts.bindDJ = bindDJ
	shifts.clockIn = clockIn
	shifts.seat = seat
	shifts.clockOut = clockOut
	shifts.renew = renew
	shifts.pass = pass
	shifts.destroy = destroy
	return shifts
end

return WorkShifts
