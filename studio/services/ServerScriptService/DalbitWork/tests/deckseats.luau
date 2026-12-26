--!strict
-- Offline tests for the DJ line's seams: DeckHooks' shift seam (attachWork and its forwards, may's bounded wait for the
-- attach), its hall claim, its line and remove forwards and Outcome, and DeckSeats (the seam Work.server attaches) over
-- fakes of WorkShifts and WorkAccess. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitWork/tests/deckseats.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. WorkShifts, Decks and
-- Work.server need the Roblox runtime, so the wiring that calls these is checked in Studio; what they decide is here.
local Scope = require("../../../ReplicatedStorage/DalbitShared/Scope")
local DeckHooks = require("../DeckHooks")
local DeckSeats = require("../DeckSeats")
local WorkNames = require("../../../ReplicatedStorage/DalbitWork/WorkNames")
local WorkRules = require("../../../ReplicatedStorage/DalbitWork/WorkRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local warned: { string } = {}
DeckHooks.warn = function(message: string)
	table.insert(warned, message)
end

local playerA = { Name = "A", UserId = 1 } :: any
local playerB = { Name = "B", UserId = 2 } :: any
local AT = { 0, 0, 0 }
local HALL = { id = "HallDj", group = "Club", word = "HALL DJ", names = { "HallDj" }, jobs = {}, uniform = "Dj" } :: any
HALL.deck, HALL.line, HALL.role = "Dj", true, WorkNames.Role.Dj
-- a Dj chip with a deck that is not the line's (WorkConfig has none): the negative control for the line check, so a
-- check on the deck or the Dj role instead of the line fails
local SPARE = { id = "SpareDj", group = "Club", word = "SPARE DJ", names = { "SpareDj" }, jobs = {} } :: any
SPARE.uniform, SPARE.deck, SPARE.role = "Dj", "Spare", WorkNames.Role.Dj
local COOK = { id = "Cook", group = "Kitchen", word = "COOK", names = { "Cook" }, jobs = {}, uniform = "Apron" } :: any
COOK.role = "Cook"

-- a DeckSeats over a fresh book, with each ctx call recorded
local function seats()
	local book = WorkRules.new()
	local log = { seats = {}, outs = {}, renews = {}, done = {}, said = {} } :: any
	local ctx = {
		book = book,
		chipById = { HallDj = HALL, SpareDj = SPARE, Cook = COOK },
		seat = function(player: any, chip: any, retire: boolean, apart: boolean): boolean
			table.insert(log.seats, { player = player, chip = chip.id, retire = retire, apart = apart })
			local name = if retire then chip.names[1] else string.format(WorkNames.SeatName, chip.id, player.UserId)
			return WorkRules.seat(book, player, chip, name, 0, AT, apart) ~= nil
		end,
		clockOut = function(player: any, line: string?, why: string?)
			table.insert(log.outs, { player = player, line = line, why = why })
			WorkRules.clockOut(book, player)
		end,
		renew = function(player: any, why: string?)
			table.insert(log.renews, { player = player, why = why })
		end,
		canBook = function(): boolean
			return log.blocked ~= true
		end,
		mayRole = function(player: any, role: string): boolean
			return player == playerA and role == WorkNames.Role.Dj
		end,
		done = function(player: any, verb: string)
			table.insert(log.done, { player = player, verb = verb })
		end,
		say = function(key: string, _message: string)
			table.insert(log.said, key)
		end,
		now = function(): number
			return log.now or 0
		end,
	}
	return DeckSeats.new(ctx), book, log
end

-- ---------------------------------------------------------------- DeckHooks
-- DeckHooks' timer and wake swapped for ones the test runs by hand; returns the pending timers
local function handTimers(): { { seconds: number, fn: () -> () } }
	local timers: { { seconds: number, fn: () -> () } } = {}
	DeckHooks.delay = function(seconds: number, fn: () -> ())
		table.insert(timers, { seconds = seconds, fn = fn })
	end
	DeckHooks.wake = function(thread: thread, w: DeckHooks.WorkSeam?)
		coroutine.resume(thread, w)
	end
	return timers
end

-- a seam whose may answers Dj only
local function mayDjSeam(): DeckHooks.WorkSeam
	local function no(): boolean
		return false
	end
	return {
		seat = function(_p, _c, _r)
			return false
		end,
		unseat = function(_p, _l, _o) end,
		renew = no,
		job = no,
		busy = no,
		active = no,
		may = function(_p, role)
			return role == WorkNames.Role.Dj
		end,
	}
end

-- may asked in a thread of its own with nothing attached, its bound then passed by hand: its answer
local function mayAtBound(player: any, role: string): boolean?
	local timers = handTimers()
	local answer: boolean? = nil
	coroutine.resume(coroutine.create(function()
		answer = DeckHooks.may(player, role)
	end))
	for _, timer in timers do
		timer.fn()
	end
	return answer
end

test("Outcome: Completed, Forfeit and Left, distinct and frozen", function()
	-- catches a missing outcome or one the binding system could change
	local O = DeckHooks.Outcome
	assert(O.Completed ~= nil and O.Forfeit ~= nil and O.Left ~= nil, "every outcome named")
	assert(O.Completed ~= O.Forfeit and O.Forfeit ~= O.Left and O.Completed ~= O.Left, "outcomes distinct")
	assert(table.isfrozen(O), "Outcome frozen")
end)

test("shift forwards: false or a no-op with one warn each until Work attaches", function()
	-- catches a forward that throws or pays with nothing attached, or warns on every call
	table.clear(warned)
	eq(DeckHooks.seat(playerA, HALL.id, true, false), false, "seat")
	eq(DeckHooks.job(playerA), false, "job")
	eq(DeckHooks.active(playerA), false, "active")
	eq(mayAtBound(playerA, WorkNames.Role.Dj), false, "may")
	eq(DeckHooks.busy(playerA), false, "busy")
	eq(DeckHooks.renew(playerA), false, "renew")
	DeckHooks.unseat(playerA, nil, DeckHooks.Outcome.Left)
	eq(#warned, 7, "one warn per call")
	DeckHooks.seat(playerA, HALL.id, true, false)
	DeckHooks.job(playerA)
	DeckHooks.busy(playerA)
	DeckHooks.renew(playerA)
	eq(#warned, 7, "no second warn")
end)

test("awaitWork follows replacements across a deferred wake only while the venue is live", function()
	for _, gap in { false, true } do
		local timers = handTimers()
		local pending: { () -> () } = {}
		DeckHooks.wake = function(waiter, attached)
			table.insert(pending, function()
				local ok, err = coroutine.resume(waiter, attached)
				assert(ok, tostring(err))
			end)
		end
		local scope = Scope.new()
		local cancelled = Scope.new()
		local received: DeckHooks.WorkSeam? = nil
		local retired: DeckHooks.WorkSeam? = nil
		local waiter = coroutine.create(function()
			received = DeckHooks.awaitWork(scope)
		end)
		coroutine.resume(waiter)
		coroutine.resume(coroutine.create(function()
			retired = DeckHooks.awaitWork(cancelled)
		end))
		for _, timer in timers do
			timer.fn()
		end
		local detach = DeckHooks.attachWork(mayDjSeam())
		detach()
		cancelled:clean()
		local nextSeam = mayDjSeam()
		if gap then
			pending[1]()
			eq(coroutine.status(waiter), "suspended", "wait through attachment gap")
		end
		local finish = DeckHooks.attachWork(nextSeam)
		pending[2]()
		pending[if gap then 3 else 1]()
		finish()
		scope:clean()
		eq(received, nextSeam, "venue uses current attachment")
		eq(retired, nil, "cancelled startup stays closed")
		eq(coroutine.status(waiter), "dead", "startup complete")
	end
end)

test("may: asked before Work attaches, it waits and answers from the seam once attached", function()
	-- catches a staff or pass holder refused the DJ line because DalbitMix asked before Work.server attached
	local timers = handTimers()
	table.clear(warned)
	local answer: boolean? = nil
	local thread = coroutine.create(function()
		answer = DeckHooks.may(playerA, WorkNames.Role.Dj)
	end)
	coroutine.resume(thread)
	eq(answer, nil, "waiting")
	eq(#timers, 1, "one bound")
	eq(timers[1].seconds, DeckHooks.AttachWaitSeconds, "the bound")
	local detach = DeckHooks.attachWork(mayDjSeam())
	eq(answer, true, "the seam's answer")
	timers[1].fn()
	eq(coroutine.status(thread), "dead", "the late bound wakes nothing")
	eq(#warned, 0, "no warn")
	detach()
end)

test("may: the bound passes with nothing attached, so false with one warn", function()
	-- catches a wait that never ends or a refusal that is not said
	local timers = handTimers()
	table.clear(warned)
	local answer: boolean? = nil
	coroutine.resume(coroutine.create(function()
		answer = DeckHooks.may(playerA, WorkNames.Role.Dj)
	end))
	eq(answer, nil, "waiting")
	timers[1].fn()
	eq(answer, false, "refused at the bound")
	eq(#warned, 1, "one warn")
	local detach = DeckHooks.attachWork(mayDjSeam())
	eq(DeckHooks.may(playerA, WorkNames.Role.Dj), true, "attached: answered at once")
	detach()
end)

test("attachWork: forwards each call; a stale detach leaves a newer attach alone", function()
	-- catches a forward that drops its arguments, or an old detach that clears the seam Work attached after it
	local calls: { string } = {}
	local function fake(tag: string): DeckHooks.WorkSeam
		return {
			seat = function(_p, chipId, retire)
				table.insert(calls, tag .. ":seat:" .. chipId .. ":" .. tostring(retire))
				return true
			end,
			unseat = function(_p, line, outcome)
				table.insert(calls, tag .. ":unseat:" .. tostring(line) .. ":" .. outcome)
			end,
			job = function()
				table.insert(calls, tag .. ":job")
				return true
			end,
			renew = function()
				table.insert(calls, tag .. ":renew")
				return true
			end,
			busy = function()
				table.insert(calls, tag .. ":busy")
				return true
			end,
			active = function()
				return true
			end,
			may = function(_p, role)
				return role == WorkNames.Role.Dj
			end,
		}
	end
	local detachOld = DeckHooks.attachWork(fake("old"))
	local detachNew = DeckHooks.attachWork(fake("new"))
	detachOld()
	eq(DeckHooks.seat(playerA, HALL.id, false, false), true, "seat")
	DeckHooks.unseat(playerA, "BYE", DeckHooks.Outcome.Forfeit)
	eq(DeckHooks.job(playerA), true, "job")
	eq(DeckHooks.active(playerA), true, "active")
	eq(DeckHooks.may(playerA, WorkNames.Role.Dj), true, "may Dj")
	eq(DeckHooks.may(playerA, "Cook"), false, "may Cook")
	eq(calls[1], "new:seat:HallDj:false")
	eq(calls[2], "new:unseat:BYE:" .. DeckHooks.Outcome.Forfeit)
	eq(calls[3], "new:job")
	eq(DeckHooks.busy(playerA), true, "busy")
	eq(calls[4], "new:busy")
	eq(DeckHooks.renew(playerA), true, "renew")
	eq(calls[5], "new:renew")
	detachNew()
	eq(DeckHooks.active(playerA), false, "detached")
end)

test("a pending vote owns ClockOut and prevents a second DJ booking until settlement", function()
	local left = false
	local unbind = DeckHooks.bind({
		voteShift = function(player, leave)
			if player ~= playerA then
				return false
			end
			left = leave
			return true
		end,
	})
	eq(DeckHooks.voteShift(playerB, true), false, "other shifts unchanged")
	eq(DeckHooks.voteShift(playerA, false), true, "idle clock-out held")
	eq(left, false, "idle query leaves the decks alone")
	local seam = mayDjSeam()
	seam.seat = function(_player, _chip, _retire, _apart)
		return true
	end
	local detach = DeckHooks.attachWork(seam)
	eq(DeckHooks.seat(playerA, HALL.id, false, false), false, "pending shift cannot be reused")
	eq(DeckHooks.seat(playerB, HALL.id, false, false), true, "other seats unaffected")
	detach()
	eq(DeckHooks.voteShift(playerA, true), true, "ClockOut handled")
	eq(left, true, "leave requested")
	unbind()
	eq(DeckHooks.voteShift(playerA, true), false, "no hold after unbind")
end)

test("claimHall: claimed until unclaimed; a stale unclaim leaves a newer claim alone", function()
	-- catches a claim that never ends, or an old unclaim that frees the hall a newer claim holds
	eq(DeckHooks.hallClaimed(), false, "nothing claimed")
	local unclaimOld = DeckHooks.claimHall()
	eq(DeckHooks.hallClaimed(), true, "claimed")
	local unclaimNew = DeckHooks.claimHall()
	unclaimOld()
	eq(DeckHooks.hallClaimed(), true, "the newer claim holds")
	unclaimNew()
	eq(DeckHooks.hallClaimed(), false, "unclaimed")
	unclaimNew()
	eq(DeckHooks.hallClaimed(), false, "a second unclaim is a no-op")
end)

test("line and remove: forwarded to the bound handlers; refused with one warn while none is bound", function()
	-- catches a press that throws or claims success with no DJ line bound, or a remove that loses its bar flag
	table.clear(warned)
	eq(DeckHooks.line(playerA), false, "no handler")
	DeckHooks.remove(playerB, true, "venue", 7)
	DeckHooks.line(playerA)
	eq(#warned, 2, "one warn per call")
	local got: { any } = {}
	local unbind = DeckHooks.bind({
		line = function(p)
			table.insert(got, p)
		end,
		remove = function(staff, bar, zone, tenure)
			table.insert(got, staff)
			table.insert(got, bar)
			table.insert(got, zone)
			table.insert(got, tenure)
		end,
	})
	eq(DeckHooks.line(playerA), true, "bound")
	DeckHooks.remove(playerB, true, "venue", 7)
	eq(got[1], playerA)
	eq(got[2], playerB)
	eq(got[3], true, "bar")
	eq(got[4], "venue", "zone")
	eq(got[5], 7, "tenure")
	unbind()
	eq(DeckHooks.line(playerA), false, "unbound")
end)

-- ---------------------------------------------------------------- DeckSeats
test("a new DJ booking waits for the profile before replacing or renewing a shift", function()
	local s, book, log = seats()
	WorkRules.seat(book, playerA, COOK, COOK.names[1], 0, AT, false)
	log.blocked = true
	eq(s.seat(playerA, HALL.id, true, false), false, "no takeover")
	eq(s.seat(playerB, HALL.id, false, false), false, "unknown entitlement")
	eq(#log.outs, 0, "no clock-out")
	eq(#log.seats, 0, "no new seat")
	eq(book.shifts[playerA].chip, COOK.id, "retained")
	log.blocked = false
	eq(s.seat(playerA, HALL.id, true, false), true, "ready")
	log.blocked = true
	eq(s.renew(playerA), false, "no renewal while leaving")
	eq(#log.renews, 0, "no renewal events")
	s.unseat(playerA, nil, DeckHooks.Outcome.Completed)
	eq(#log.outs, 2, "clock-out allowed")
	eq(log.outs[2].why, WorkNames.ClockOutWhy.Completed, "completion retained")
end)

test("seat: the line chip only; another shift ended first; the same chip is true at once", function()
	-- catches a seat on an off-line deck's or a cook's chip, a player booked on two shifts, or a reseat that books again
	local s, book, log = seats()
	eq(s.seat(playerA, SPARE.id, true, false), false, "a deck chip off the line is untouched")
	eq(s.seat(playerA, COOK.id, true, false), false, "no deck")
	eq(s.seat(playerA, "Nowhere", true, false), false, "no chip")
	eq(#log.seats, 0, "nothing booked")
	WorkRules.seat(book, playerA, COOK, "Cook", 0, AT, false)
	eq(s.seat(playerA, HALL.id, true, false), true, "seated")
	eq(#log.outs, 1, "the cook shift ended first")
	eq(log.outs[1].why, nil, "a plain clock-out")
	eq(book.shifts[playerA].chip, HALL.id)
	eq(s.seat(playerA, HALL.id, true, false), true, "already on it")
	eq(#log.seats, 1, "not booked again")
end)

test("seat: retireNpc false books beside the stepped-aside NPC, so a second DJ never meets FULL", function()
	-- catches the one-name chip refusing the back-to-back or incoming DJ
	local s, book = seats()
	eq(s.seat(playerA, HALL.id, true, false), true, "the first DJ")
	eq(s.seat(playerB, HALL.id, false, false), true, "the second DJ")
	eq(book.shifts[playerB].name, string.format(WorkNames.SeatName, HALL.id, playerB.UserId))
	eq(book.shifts[playerB].seat, true, "a seat")
	eq(book.shifts[playerB].role, WorkNames.Role.Dj, "works as Dj")
	eq(book.shifts[playerB].apart, nil, "a seat beside at the NPC's booth is not apart")
end)

test("seat: apart reaches the shift book, so another venue's seat never takes over the NPC's name", function()
	-- catches the apart flag dropped between DeckHooks and WorkShifts (a stadium DJ inheriting the hall's NPC)
	local s, book, log = seats()
	eq(s.seat(playerA, HALL.id, true, false), true, "the hall's first DJ")
	eq(s.seat(playerB, HALL.id, false, true), true, "another venue's DJ")
	eq(log.seats[2].apart, true, "apart passed on")
	eq(book.shifts[playerB].apart, true, "booked apart")
	local ended = WorkRules.clockOut(book, playerA)
	assert(ended ~= nil, "the hall DJ ends")
	eq(WorkRules.heir(book, HALL, ended), nil, "no heir: the NPC goes back")
end)

test("unseat: Completed and Forfeit carry their ClockOut reason, Left none; off a DJ shift nothing", function()
	-- catches an outcome lost on the way to the profile (a Forfeit paid, a Completed held to the bar)
	local s, book, log = seats()
	s.unseat(playerA, nil, DeckHooks.Outcome.Completed)
	eq(#log.outs, 0, "off shift: nothing ended")
	eq(log.said[1], "unseat:off")
	local cases: { { any } } = {
		{ DeckHooks.Outcome.Completed, WorkNames.ClockOutWhy.Completed },
		{ DeckHooks.Outcome.Forfeit, WorkNames.ClockOutWhy.Forfeit },
		{ DeckHooks.Outcome.Left, nil },
		{ "Strange", nil },
	}
	for i, case in cases do
		s.seat(playerA, HALL.id, true, false)
		s.unseat(playerA, "LINE", case[1])
		eq(log.outs[i].why, case[2], tostring(case[1]))
		eq(log.outs[i].line, "LINE", "the line")
		eq(book.shifts[playerA], nil, "ended")
	end
	eq(log.said[#log.said], "unseat:Strange", "an unknown outcome is warned")
end)

test("job and active: on the line chip's shift only; job pays the DECKS verb; may is the role lock", function()
	-- catches a JOB paid off shift or to a cook, or the role lock skipped
	local s, book, log = seats()
	eq(s.job(playerA), false, "off shift")
	eq(s.active(playerA), false)
	WorkRules.seat(book, playerB, COOK, "Cook", 0, AT, false)
	eq(s.job(playerB), false, "a cook earns no DJ JOB")
	eq(s.active(playerB), false)
	WorkRules.clockOut(book, playerB)
	WorkRules.clockIn(book, playerB, SPARE, SPARE.id, 0, AT)
	eq(s.active(playerB), false, "a deck off the line is not the line's")
	eq(s.job(playerB), false, "nor paid through it")
	s.unseat(playerB, nil, DeckHooks.Outcome.Completed)
	eq(#log.outs, 0, "nor ended through it")
	s.seat(playerA, HALL.id, true, false)
	eq(s.active(playerA), true)
	eq(s.job(playerA), true)
	eq(#log.done, 1)
	eq(log.done[1].verb, WorkNames.Verb.Decks)
	eq(s.may(playerA, WorkNames.Role.Dj), true, "unlocked")
	eq(s.may(playerB, WorkNames.Role.Dj), false, "locked")
end)

test("item 79: a DJ who may not work the role earns no JOB, and a Completed turn ends as a plain clock-out", function()
	-- catches a guest without the DJ unlock paid a JOB, or paid SHIFT and saved the Dj shift that would unlock the role
	local s, _, log = seats()
	s.seat(playerB, HALL.id, false, false)
	eq(s.active(playerB), true, "the guest is on the deck")
	eq(s.job(playerB), false, "no JOB")
	eq(#log.done, 0, "nothing paid")
	s.unseat(playerB, nil, DeckHooks.Outcome.Completed)
	eq(#log.outs, 1, "the turn ends")
	eq(log.outs[1].why, nil, "as Left: no Completed reason reaches the profile")
	s.seat(playerB, HALL.id, false, false)
	s.unseat(playerB, nil, DeckHooks.Outcome.Forfeit)
	eq(log.outs[2].why, WorkNames.ClockOutWhy.Forfeit, "a forfeit is still a forfeit")
	s.seat(playerA, HALL.id, true, false)
	s.unseat(playerA, nil, DeckHooks.Outcome.Completed)
	eq(log.outs[3].why, WorkNames.ClockOutWhy.Completed, "an unlocked DJ keeps Completed")
end)

test("busy: restarts a line DJ's idle clock and pays nothing; off a line chip's shift false", function()
	-- catches a busy tick that pays a JOB, misses the idle clock, or touches a cook's or an off-line deck's shift
	local s, book, log = seats()
	eq(s.busy(playerA), false, "off shift")
	s.seat(playerB, HALL.id, false, false)
	log.now = 250
	eq(s.busy(playerB), true, "a guest DJ is kept from idling too")
	eq(book.shifts[playerB].jobAt, 250, "the idle clock restarted")
	eq(#log.done, 0, "nothing paid")
	WorkRules.clockIn(book, playerA, SPARE, SPARE.id, 0, AT)
	eq(s.busy(playerA), false, "a deck off the line is not the line's")
	eq(book.shifts[playerA].jobAt, 0, "untouched")
end)

test("renew: an active line DJ's shift renews as Completed; the NPC DJ and the booking are untouched", function()
	-- catches a renew that clocks out (the NPC returns, Decks' stopped fires), pays nothing to an unlocked DJ, or drops the booking
	local s, book, log = seats()
	s.seat(playerA, HALL.id, true, false)
	local shift = book.shifts[playerA]
	eq(s.renew(playerA), true, "renewed")
	eq(#log.outs, 0, "no clock-out: the NPC is not returned and no stop runs")
	eq(#log.seats, 1, "no new seat: the NPC is not retired again")
	eq(#log.renews, 1)
	eq(log.renews[1].player, playerA)
	eq(log.renews[1].why, WorkNames.ClockOutWhy.Completed, "pays as Completed")
	eq(book.shifts[playerA], shift, "the booking stays")
end)

test("renew: a guest without the unlock pays nothing but still renews; off a shift false", function()
	-- catches item 79's demotion lost on a renew, or a renew on no line shift that claims success
	local s, book, log = seats()
	eq(s.renew(playerB), false, "off shift")
	eq(#log.renews, 0, "nothing changed")
	eq(log.said[#log.said], "renew:off", "warned")
	s.seat(playerB, HALL.id, false, false)
	eq(s.renew(playerB), true, "renewed")
	eq(log.renews[1].why, nil, "the plain close: nothing paid")
	WorkRules.clockOut(book, playerB)
	WorkRules.clockIn(book, playerB, SPARE, SPARE.id, 0, AT)
	eq(s.renew(playerB), false, "a deck off the line is not the line's")
	eq(#log.renews, 1)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("deckseats tests failed: " .. table.concat(failed, "; "))
end
