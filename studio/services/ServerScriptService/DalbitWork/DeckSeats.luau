--!strict
-- DeckSeats: the shift seam Work.server attaches to DeckHooks (DeckHooks.WorkSeam), so the DJ line's system (DalbitMix)
-- seats, pays and ends a player DJ's shift without the WORK panel (docs/detail-notes/61/dj-workflow.md section 5). Thin
-- glue over values passed in, no Roblox API, so the offline test drives it with fakes (tests/deckseats.luau).
-- ModuleScript at ServerScriptService.DalbitWork.DeckSeats.
--
--   bookings                      when present, the only route to start, pay, renew or end a line seat
--   DeckSeats.new(ctx) -> DeckHooks.WorkSeam   ctx: Ctx below
--   seat(player, chipId, retireNpc, apart) -> boolean   a line chip (WorkConfig.Chips' line) only: true at once when the
--                                 player is on it already; once the profile accepts bookings, another shift ends (the plain
--                                 clock-out) first; then ctx.seat books it (WorkShifts.seat). Every refusal is warned
--   unseat(player, line, outcome)  a DJ shift on a line chip ends: Completed and Forfeit clock out with that
--                                 WorkNames.ClockOutWhy, Left with none (the plain clock-out); an unknown outcome is warned
--                                 and ends as Left; off one it is warned and does nothing. A player who may not work the
--                                 chip's role (ctx.mayRole: a guest without the DJ unlock, brief 61 item 79) earns nothing:
--                                 Completed ends as Left, so a completed turn never saves the shift that would unlock it
--   renew(player) -> boolean      a line chip's shift closed as Completed and a fresh one opened on the same chip and booking
--                                 (ctx.renew), the NPC DJ untouched and no stop: pays as unseat's Completed does, so a player
--                                 who may not work the role gets the plain close (nothing paid) and still renews. False,
--                                 nothing changed, off a line chip's shift (warned)
--   job(player) -> boolean        one JOB of the DECKS verb through ctx.done, on a line chip's shift by a player who may work
--                                 its role only (else false, nothing paid)
--   busy(player) -> boolean       the DJ's idle clock restarted (WorkRules.jobDone at ctx.now) with nothing paid, on a line
--                                 chip's shift only (DeckHooks.busy: the mixer's on-air tick)
--   active(player) -> boolean     on a line chip's shift
--   may(player, role) -> boolean  ctx.mayRole (WorkAccess)
-- Types: Ctx.
local WorkBookings = require("./WorkBookings")
local DeckHooks = require("./DeckHooks")
local WorkConfig = require("../../ReplicatedStorage/DalbitWork/WorkConfig")
local WorkNames = require("../../ReplicatedStorage/DalbitWork/WorkNames")
local WorkRules = require("../../ReplicatedStorage/DalbitWork/WorkRules")

export type Ctx = {
	bookings: WorkBookings.Api?,
	book: WorkRules.Book,
	chipById: { [string]: WorkConfig.Chip },
	seat: (player: Player, chip: WorkConfig.Chip, retireNpc: boolean, apart: boolean) -> boolean, -- WorkShifts.seat
	clockOut: (player: Player, line: string?, why: string?) -> (), -- WorkShifts.clockOut
	renew: (player: Player, why: string?) -> (), -- WorkShifts.renew
	canBook: (player: Player) -> boolean, -- WorkAccess.canBook, separate from DJ earnings eligibility
	mayRole: (player: Player, role: string) -> boolean, -- WorkAccess.mayRole
	done: (player: Player, verb: string) -> (), -- Work.server's: a job's stat and MOON, the idle clock restarted
	say: (key: string, message: string) -> (),
	now: () -> number, -- the shift clock (the server's time, as WorkShifts')
}

local DeckSeats = {}

local MODULE = "DalbitWork.DeckSeats: "
local Outcome, Why = DeckHooks.Outcome, WorkNames.ClockOutWhy
-- the ClockOut reason of each outcome; Left has none (the plain clock-out)
local WHY: { [string]: string } = table.freeze({ [Outcome.Completed] = Why.Completed, [Outcome.Forfeit] = Why.Forfeit })

function DeckSeats.new(ctx: Ctx): DeckHooks.WorkSeam
	-- the line chip of the player's shift, nil off one
	local function djChip(player: Player): WorkConfig.Chip?
		local shift = ctx.book.shifts[player]
		local chip = if shift ~= nil then ctx.chipById[shift.chip] else nil
		return if chip ~= nil and chip.line == true then chip else nil
	end

	-- whether the player on a line chip may work its role, so earns JOBs and SHIFT there
	local function earns(player: Player): boolean
		local chip = djChip(player)
		local role = if chip ~= nil then chip.role else nil
		return role ~= nil and ctx.mayRole(player, role)
	end

	local function seat(player: Player, chipId: string, retireNpc: boolean, apart: boolean): boolean
		if ctx.bookings ~= nil then
			return false
		end
		local chip = ctx.chipById[chipId]
		if chip == nil or chip.line ~= true then
			ctx.say("seat:" .. chipId, MODULE .. "a DJ seat asked on " .. chipId .. ", which is no line chip; refused")
			return false
		end
		local shift = ctx.book.shifts[player]
		if shift ~= nil and shift.chip == chip.id then
			return true
		elseif not ctx.canBook(player) then
			return false
		elseif shift ~= nil then
			ctx.clockOut(player, nil, nil)
		end
		return ctx.seat(player, chip, retireNpc, apart)
	end

	-- the ClockOut reason of a Completed close: none for a player who may not work the role (item 79)
	local function completedWhy(player: Player): string?
		return if earns(player) then Why.Completed else nil
	end

	local function unseat(player: Player, line: string?, outcome: DeckHooks.Outcome)
		if ctx.bookings ~= nil or djChip(player) == nil then
			ctx.say("unseat:off", MODULE .. "unseat asked of a player on no DJ shift; nothing ended")
			return
		end
		local why: string? = WHY[outcome]
		if why == Why.Completed then
			why = completedWhy(player) -- a guest without the role earns no SHIFT and saves no shift (item 79)
		elseif why == nil and outcome ~= Outcome.Left then
			ctx.say(
				"unseat:" .. tostring(outcome),
				MODULE .. "an unknown outcome " .. tostring(outcome) .. " ends as Left"
			)
		end
		ctx.clockOut(player, line, why)
	end

	local function renew(player: Player): boolean
		if ctx.bookings ~= nil or djChip(player) == nil then
			ctx.say("renew:off", MODULE .. "renew asked for a player on no DJ shift; nothing changed")
			return false
		end
		if not ctx.canBook(player) then
			return false
		end
		ctx.renew(player, completedWhy(player))
		return true
	end

	local function job(player: Player): boolean
		if ctx.bookings ~= nil or djChip(player) == nil then
			ctx.say("job:off", MODULE .. "a JOB asked for a player on no DJ shift; not paid")
			return false
		end
		if not earns(player) then
			return false -- a guest without the role earns nothing (item 79)
		end
		ctx.done(player, WorkNames.Verb.Decks)
		return true
	end

	local function busy(player: Player): boolean
		local shift = ctx.book.shifts[player]
		if ctx.bookings ~= nil or shift == nil or djChip(player) == nil then
			ctx.say("busy:off", MODULE .. "busy asked for a player on no DJ shift; no idle clock to restart")
			return false
		end
		WorkRules.jobDone(shift, ctx.now())
		return true
	end

	local function active(player: Player): boolean
		return djChip(player) ~= nil
	end

	return table.freeze({
		bookings = ctx.bookings,
		seat = seat,
		unseat = unseat,
		renew = renew,
		job = job,
		busy = busy,
		active = active,
		may = ctx.mayRole,
	})
end

return table.freeze(DeckSeats)
