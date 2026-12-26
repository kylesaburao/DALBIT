--!strict
-- Candidate work effects for MixLineApply. A detached snapshot is consumed once by
-- token, independently of a successor's seat and a later callback's user lookup.
local Config = require("../../ReplicatedStorage/DalbitMix/MixLineConfig")
local Judge = require("../../ReplicatedStorage/DalbitMix/MixJudge")
local Names = require("../../ReplicatedStorage/DalbitMix/MixNames")
local Rules = require("../../ReplicatedStorage/DalbitMix/MixLineRules")
local Types = require("./MixLineTypes")

type Ctx = Types.Ctx
type Event = Rules.Event
local Kind, Outcome = Rules.Kind, Rules.Outcome
local Bookings = {}

-- The incoming DJ already owns the mixer before the outgoing turn closes.
-- Partners share one set, with individual JOB limits and credited amounts.
function Bookings.score(ctx: Ctx, id: number): Types.LiveScore
	local seat = ctx.line.seats[id]
	local score = if seat ~= nil and seat.token ~= nil then ctx.scores[seat.token] else nil
	if score ~= nil then
		return score
	end
	-- Default active sets live on the line through external seat closes.
	assert(ctx.candidate == nil, "MixLine: missing live score")
	return ctx
end

function Bookings.newScore(): Types.LiveScore
	return { ratings = {}, jobs = {}, jobsMoon = {} }
end

function Bookings.admit(ctx: Ctx, id: number, token: string, earns: boolean, partner: Types.LiveScore?): Types.LiveScore
	Rules.seated(ctx.line, id, earns)
	ctx.line.seats[id].token = token
	local score: Types.LiveScore = if partner ~= nil then partner else Bookings.newScore()
	ctx.scores[token] = score
	return score
end

local function show(ctx: Ctx, receipt: Types.Receipt, outcome: string, word: string?, paid: number, now: number)
	local id = receipt.id
	local completed = outcome == Outcome.Completed
	local ratings = receipt.score.ratings
	local endsAt = now + Config.SetWord.Seconds
	ctx.results[id] = { word = outcome, endsAt = endsAt }
	ctx.sets[id] = {
		word = if word ~= nil
			then word
			elseif outcome == Outcome.Forfeit then Names.Words.Skipped
			else Names.Words.LeftEarly,
		endsAt = endsAt,
		outcome = outcome,
		grades = if completed and #ratings > 0 then table.concat(ratings, Names.Words.GradeSeparator) else nil,
		shift = paid,
		jobs = receipt.score.jobsMoon[id] or 0,
	}
end

local function resolve(ctx: Ctx, token: string, forfeit: boolean, now: number)
	local book = assert(ctx.candidate, "MixLine: missing booking capability")
	local receipt = assert(ctx.receipts[token], "MixLine: missing booking receipt")
	ctx.receipts[token] = nil
	local outcome = if forfeit then Outcome.Forfeit else receipt.outcome
	local word = if outcome == Outcome.Completed then Judge.setWord(receipt.score.ratings) else nil
	local grade = if receipt.goodSet
			and receipt.earns
			and (word == Names.SetWord.GreatSet or word == Names.SetWord.GoodSet)
		then word
		else nil
	local visible = receipt.show and book.present(token)
	local paid = book.resolve(token, forfeit, grade, book.zone, receipt.at)
	if visible then
		show(ctx, receipt, outcome, word, paid, now)
	end
end

function Bookings.verdict(ctx: Ctx, event: Event, now: number)
	local book, verdicts = ctx.candidate, event.verdicts
	if book == nil or verdicts == nil then
		return
	end
	for _, member in verdicts do
		if member.detached then
			resolve(ctx, member.token, event.kind == Kind.VotePassed, now)
		end
		book.release(member.token)
	end
end

local function snapshot(ctx: Ctx, id: number, event: Event, earns: boolean, now: number): Types.Receipt
	local outcome = event.outcome or Outcome.Left
	local live = Bookings.score(ctx, id)
	local score: Types.Score = {
		ratings = table.freeze(table.clone(live.ratings)),
		jobsMoon = table.freeze({ [id] = live.jobsMoon[id] or 0 }),
	}
	local card = event.gone ~= true and event.suppressCard ~= true
	local receipt: Types.Receipt = {
		id = id,
		at = now,
		earns = earns,
		count = event.count or 0,
		outcome = outcome,
		score = table.freeze(score),
		goodSet = event.kind == Kind.TurnEnd,
		show = card and (event.kind == Kind.TurnEnd or outcome == Outcome.Forfeit),
	}
	if
		card
		and event.kind == Kind.HostLeft
		and outcome ~= Outcome.Forfeit
		and assert(ctx.candidate, "MixLine: missing booking capability").present(
			(assert(ctx.line.seats[id].token, "MixLine: missing seat token"))
		)
	then
		show(ctx, receipt, Outcome.Left, nil, 0, now)
	end
	return table.freeze(receipt)
end

function Bookings.close(ctx: Ctx, event: Event, now: number, more: { Event })
	local book = assert(ctx.candidate, "MixLine: missing booking capability")
	local renewed: Types.LiveScore? = nil
	for _, close in assert(event.closes, "MixLine: missing booking closures") do
		local id, token = close.id, close.token
		local was = Rules.seatOf(ctx.line, id)
		if was.token ~= token or not Rules.closing(ctx.line, id) then
			continue
		end
		local receipt = snapshot(ctx, id, event, was.earns, now)
		ctx.receipts[token] = receipt
		local outcome = receipt.outcome
		local nextToken, earns =
			book.detach(token, if outcome == Outcome.Short then Outcome.Left else outcome, event.carryOn == true)
		if not close.pending then
			resolve(ctx, token, outcome == Outcome.Forfeit, now)
		end
		if close.release then
			book.release(token)
		end
		Rules.closed(ctx.line, id)
		local live = ctx.scores[token]
		live.jobs[id], live.jobsMoon[id] = nil, nil
		ctx.scores[token] = nil
		if nextToken ~= nil then
			renewed = Bookings.admit(ctx, id, nextToken, earns, renewed)
			if was.slot ~= nil then
				Rules.placed(ctx.line, id, was.slot)
			end
		elseif event.carryOn == true then
			ctx.deps.say("renewed", "DalbitMix.MixLineBookings: renewal refused for " .. ctx.deps.nameOf(id))
			for _, follow in Rules.leaveDecks(ctx.line, id, now) do
				table.insert(more, follow)
			end
		end
	end
end

function Bookings.busy(ctx: Ctx, id: number)
	local book = ctx.candidate
	if book == nil then
		ctx.deps.hooks.busy(id)
		return
	end
	local seat = ctx.line.seats[id]
	if seat ~= nil and seat.token ~= nil then
		book.busy(seat.token)
	end
end

return table.freeze(Bookings)
