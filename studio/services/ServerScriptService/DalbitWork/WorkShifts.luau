--!strict
-- WorkShifts: clocking in and out and the shift pass (6c-design.md decisions 1-7). Clocking in takes the chip's NPC off the floor
-- (StaffBus.clockIn by the chip's free roster names: the house retires one and may refuse), books the shift (WorkRules), puts the
-- uniform on, tells the profile (the Shift event), starts the jobs, the decks and the host desk's hooks as the chip has them.
-- Clocking out is the reverse, the profile's event first so a leaving player's SHIFT still reaches it, and the NPC walks
-- back. ModuleScript at ServerScriptService.DalbitWork.WorkShifts.
--
--   WorkShifts.new(ctx) -> Shifts   ctx: Ctx below
--   shifts.clockIn(player, chipId)  an OPEN chip the player may take (access.may), when the house has an entry free (no house
--                                   running: the first free name); the panel closes
--   shifts.clockOut(player, line)   the shift ended, the NPC back, the uniform off; line shows on the player's State
--   shifts.pass()                   each WorkConfig.Tick: every shift's move (WorkRules.moved on the root) and the idle
--                                   clock-out (WorkRules.idle: the line Client.Idle), a player gone clocked out, the
--                                   uniforms refreshed
--   shifts.destroy()                every player clocked out
-- Types: Ctx, Shifts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local WorkRules = require(ReplicatedStorage.DalbitWork.WorkRules)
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
}
export type Shifts = {
	clockIn: (player: Player, chipId: string) -> (),
	clockOut: (player: Player, line: string?) -> (),
	pass: () -> (),
	destroy: () -> (),
}

local WorkShifts = {}

local ShiftEvent = WorkNames.ShiftEvent

function WorkShifts.new(ctx: Ctx): Shifts
	local state = ctx.state
	local W: WorkConfig.Config = state.W

	-- the roster name the player works as: the house's pick of the chip's free entries (nil: it has none to give); with
	-- no house running the first free name
	local function nameFor(player: Player, chip: WorkConfig.Chip): string?
		local free = WorkRules.free(state.book, chip)
		if chip.seat == true then
			return if free[chip.id] == true then chip.id else nil -- a seat chip's seat is named by the chip, no NPC stands in
		end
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

	local function clockIn(player: Player, chipId: string)
		local chip = state.chipById[chipId]
		if
			chip == nil
			or state.book.shifts[player] ~= nil
			or WorkRules.state(state.book, chip) ~= WorkNames.State.Open
		then
			return
		end
		if not ctx.access.may(player, chip) then
			ctx.say(
				"locked:" .. player.Name,
				"DalbitWork.WorkShifts: " .. player.Name .. " may not take the locked chip " .. chip.id
			)
			WorkState.say(state, player, nil)
			return
		end
		local name = nameFor(player, chip)
		if name == nil or not ctx.decks.claim(player, chip) then
			WorkState.say(state, player, W.Full) -- the house has none of the chip's staff to give: the chip reads FULL next
			return
		end
		local shift =
			WorkRules.clockIn(state.book, player, chip, name, workspace:GetServerTimeNow(), WorkState.rootAt(player))
		if shift == nil then
			if chip.seat == true then
				ctx.decks.stop(player)
			else
				releaseNpc(player)
			end
			return
		end
		local entry = WorkRules.entry(ctx.roster, name)
		ctx.uniform.wear(player, chip.uniform, ctx.access.piping(ctx.access.read(player), shift.role))
		ctx.event:Fire(player, ShiftEvent.ClockIn, shift.role)
		ctx.jobs.start(player, chip, entry)
		if chip.deck ~= nil then
			ctx.decks.start(player, chip)
		end
		if table.find(chip.jobs, WorkNames.Verb.Seat) ~= nil then
			ctx.host.take(player)
		end
		WorkState.seatOf(state, player).open = false
		ctx.view.pushAll()
	end

	local function clockOut(player: Player, line: string?)
		local shift = WorkRules.clockOut(state.book, player)
		if shift == nil then
			return
		end
		ctx.event:Fire(player, ShiftEvent.ClockOut)
		ctx.jobs.stop(player)
		if state.chipById[shift.chip].deck ~= nil then
			ctx.decks.stop(player)
		end
		if state.hostPlayer == player then
			ctx.host.release()
		end
		ctx.uniform.remove(player)
		if state.chipById[shift.chip].seat ~= true then
			releaseNpc(player)
		end
		WorkState.say(state, player, line)
		ctx.view.pushAll()
	end

	local function pass()
		local now = workspace:GetServerTimeNow()
		for player, shift in table.clone(state.book.shifts) do
			if player.Parent ~= Players then
				clockOut(player, nil)
			else
				if player.Character ~= nil then
					WorkRules.moved(shift, WorkState.rootAt(player), now, W)
				end
				if WorkRules.idle(shift, now, W) then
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

	return { clockIn = clockIn, clockOut = clockOut, pass = pass, destroy = destroy }
end

return WorkShifts
