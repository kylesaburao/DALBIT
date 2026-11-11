--!strict
-- DeckSeats: the shift seam Work.server attaches to DeckHooks (DeckHooks.WorkSeam), so the DJ line's system (DalbitMix)
-- seats, pays and ends a player DJ's shift without the WORK panel (docs/detail-notes/61/dj-workflow.md section 5). Thin
-- glue over values passed in, no Roblox API, so the offline test drives it with fakes (tests/deckseats.luau).
-- ModuleScript at ServerScriptService.DalbitWork.DeckSeats.
--
--   DeckSeats.new(ctx) -> DeckHooks.WorkSeam   ctx: Ctx below
--   seat(player, chipId, retireNpc) -> boolean   a line chip (WorkConfig.Chips' line) only: true at once when the player is on
--                                 it already; a player on another shift is clocked out of it (the plain clock-out) first;
--                                 then ctx.seat books it (WorkShifts.seat). Every refusal is warned
--   unseat(player, line, outcome)  a DJ shift on a line chip ends: Completed and Forfeit clock out with that
--                                 WorkNames.ClockOutWhy, Left with none (the plain clock-out); an unknown outcome is warned
--                                 and ends as Left; off one it is warned and does nothing
--   job(player) -> boolean        one JOB of the DECKS verb through ctx.done, on a line chip's shift only
--   active(player) -> boolean     on a line chip's shift (ECLIPSE's deck is none of these calls')
--   may(player, role) -> boolean  ctx.mayRole (WorkAccess)
-- Types: Ctx.
local DeckHooks = require("./DeckHooks")
local WorkConfig = require("../../ReplicatedStorage/DalbitWork/WorkConfig")
local WorkNames = require("../../ReplicatedStorage/DalbitWork/WorkNames")
local WorkRules = require("../../ReplicatedStorage/DalbitWork/WorkRules")

export type Ctx = {
	book: WorkRules.Book,
	chipById: { [string]: WorkConfig.Chip },
	seat: (player: Player, chip: WorkConfig.Chip, retireNpc: boolean) -> boolean, -- WorkShifts.seat
	clockOut: (player: Player, line: string?, why: string?) -> (), -- WorkShifts.clockOut
	mayRole: (player: Player, role: string) -> boolean, -- WorkAccess.mayRole
	done: (player: Player, verb: string) -> (), -- Work.server's: a job's stat and MOON, the idle clock restarted
	say: (key: string, message: string) -> (),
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

	local function seat(player: Player, chipId: string, retireNpc: boolean): boolean
		local chip = ctx.chipById[chipId]
		if chip == nil or chip.line ~= true then
			ctx.say("seat:" .. chipId, MODULE .. "a DJ seat asked on " .. chipId .. ", which is no line chip; refused")
			return false
		end
		local shift = ctx.book.shifts[player]
		if shift ~= nil and shift.chip == chip.id then
			return true
		elseif shift ~= nil then
			ctx.clockOut(player, nil, nil)
		end
		return ctx.seat(player, chip, retireNpc)
	end

	local function unseat(player: Player, line: string?, outcome: DeckHooks.Outcome)
		if djChip(player) == nil then
			ctx.say("unseat:off", MODULE .. "unseat asked of a player on no DJ shift; nothing ended")
			return
		end
		local why = WHY[outcome]
		if why == nil and outcome ~= Outcome.Left then
			ctx.say(
				"unseat:" .. tostring(outcome),
				MODULE .. "an unknown outcome " .. tostring(outcome) .. " ends as Left"
			)
		end
		ctx.clockOut(player, line, why)
	end

	local function job(player: Player): boolean
		if djChip(player) == nil then
			ctx.say("job:off", MODULE .. "a JOB asked for a player on no DJ shift; not paid")
			return false
		end
		ctx.done(player, WorkNames.Verb.Decks)
		return true
	end

	local function active(player: Player): boolean
		return djChip(player) ~= nil
	end

	return table.freeze({ seat = seat, unseat = unseat, job = job, active = active, may = ctx.mayRole })
end

return table.freeze(DeckSeats)
