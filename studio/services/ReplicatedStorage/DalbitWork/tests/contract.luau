-- Offline contract test between the shift server and the shift HUDs (brief 61 item 34). It builds the State the server
-- sends (WorkViewRules.build over the pure rules' own views: WorkRules.view, JobRules), reads it with the
-- client's rules (studio/player/client/WorkView.luau), and checks that every Request the client can then send, with the
-- arguments it takes from what it read, passes the server's WorkArgs. It catches a client and server that drifted
-- apart: a State field renamed on one side, a verb or id the server would drop as malformed, or a
-- server gap so tight that requests sent one RequestGap apart are dropped. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitWork/tests/contract.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local JobRules = require("../JobRules")
local WorkArgs = require("../WorkArgs")
local WorkConfig = require("../WorkConfig")
local WorkLocks = require("../WorkLocks")
local WorkNames = require("../WorkNames")
local WorkRules = require("../WorkRules")
local WorkViewRules = require("../WorkViewRules")
local ClientView = require("../../../../player/client/WorkView")
local WorkKit = require("./WorkKit")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")
local Kit, Plan = WorkKit.load(planSrc, kitSrc)

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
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

local W = WorkConfig.build(Kit, Plan)
local T = W.Client
local R = ClientView.new(WorkNames, T, W.Chips)
local Request = WorkNames.Request
local args = WorkArgs.new({
	request = WorkNames.Request,
	panel = WorkNames.Panel,
	offer = WorkNames.Offer,
	maxTaps = W.Bar.MaxTaps,
	maxText = T.MaxText,
	separator = ":",
})

-- a send the server must accept
local function sends(verb: string, a: any, b: any)
	local act = args.check(verb, a, b)
	if act == nil then
		error(string.format("the server drops %s(%s, %s)", verb, tostring(a), tostring(b)), 2)
	end
end

local chips = WorkRules.chips(W, Kit.Npc.Staff)
local now = 1000
local seat: WorkViewRules.Seat = { line = nil, lineAt = 0 }
local function state(player: any, book: any, open: boolean, job: any, host: any, locks: any?): any
	local held = locks or { locked = {}, rows = {}, rank = nil }
	return R.state(WorkViewRules.build({
		acceptingWork = held.acceptingWork ~= false,
		panel = WorkRules.view(book, chips, player, open),
		seat = seat,
		now = now,
		seconds = T.LineSeconds,
		locked = held.locked,
		locks = held.rows,
		rank = held.rank,
		job = job,
		host = host,
	}))
end
local function onShift(chipId: string): (any, any)
	local book, player = WorkRules.new(), {}
	local chip
	for _, c in chips do
		if c.id == chipId then
			chip = c
		end
	end
	assert(chip ~= nil, "no chip " .. chipId)
	assert(WorkRules.clockIn(book, player, chip, chip.names[1], now, { 0, 0, 0 }))
	return book, player
end

test("the WORK panel shows LOADING until the ledger accepts work, then allows retry", function()
	local book, player = WorkRules.new(), {}
	local view = state(player, book, true, nil, nil, { acceptingWork = false, locked = {}, rows = {} })
	eq(#view.chips, #chips, "chips retained")
	for _, group in R.groups(view) do
		for _, chip in group.chips do
			eq(chip.tap, nil, "no booking")
			eq(chip.state, T.Loading, "loading")
		end
	end
	local ready = state(player, book, true, nil, nil)
	assert(R.groups(ready)[1].chips[1].tap ~= nil, "retry available on the next State")
end)

test("the WORK panel: every OPEN chip's tap sends a ClockIn the server accepts", function()
	local book, player = WorkRules.new(), {}
	local view = state(player, book, true, nil, nil)
	assert(view ~= nil and view.open, "the State reads as open")
	eq(#view.chips, #chips, "every chip arrives")
	local taps = 0
	for _, g in R.groups(view) do
		for _, c in g.chips do
			if c.tap ~= nil then
				taps += 1
				sends(Request.ClockIn, c.id, nil)
			end
		end
	end
	assert(taps > 0, "some chip is OPEN")
	sends(Request.ClockOut, nil, nil)
	sends(Request.Ready, nil, nil)
	for _, panel in WorkNames.Panel do
		sends(Request.Close, panel, nil)
	end
end)

test("on shift the State names the chip and a switch sends ClockOut then ClockIn", function()
	local book, player = onShift(chips[1].id)
	local view = state(player, book, false, nil, nil)
	assert(view ~= nil and view.shift ~= nil, "shift is present")
	eq(view.shift.chip, chips[1].id)
	eq(view.shift.since, now)
	for _, g in R.groups(view) do
		for _, c in g.chips do
			if c.tap == "Switch" then
				sends(Request.ClockOut, nil, nil)
				sends(Request.ClockIn, c.id, nil)
			end
		end
	end
end)

test(
	"role locks: a locked chip reads LOCKED with no tap, its row reads whole, and the rank word joins the pill's role",
	function()
		local locked = WorkLocks.chipLocks(chips, function(role: string): string?
			return if role == "Bartender" then "Bartender" else nil
		end, {})
		local expected = 0
		for _ in locked do
			expected += 1
		end
		assert(expected > 0, "a bartender chip is locked")
		local rows = WorkLocks.rows(
			locked,
			{ Bartender = { Moon = 1000, Roles = { "Bartender" } } },
			{ Bartender = { Robux = 149, Id = nil } },
			{ "Bartender" }
		)
		local book, player = WorkRules.new(), {}
		local loading = state(player, book, true, nil, nil, { acceptingWork = false, locked = locked, rows = rows })
		eq(#loading.locks, 0, "no unlock rows before readiness")
		for _, chip in loading.chips do
			eq(chip.state, WorkNames.State.Loading, chip.id)
			eq(chip.lock, nil, "no lock hint before readiness")
		end
		local view = state(player, book, true, nil, nil, { locked = locked, rows = rows, rank = nil })
		assert(view ~= nil, "panel is available")
		eq(#view.locks, 1, "one row")
		eq(view.locks[1].key, "Bartender", "its key")
		eq(view.locks[1].moon, 1000, "its MOON")
		eq(view.locks[1].robux, 149, "its Robux")
		eq(view.locks[1].pass, false, "a pass with no Id is unavailable")
		local lockedChips = 0
		for _, g in R.groups(view) do
			for _, c in g.chips do
				if locked[c.id] ~= nil then
					lockedChips += 1
					eq(c.state, T.Locked, c.id .. " reads LOCKED")
					eq(c.tap, nil, c.id .. " takes no tap")
				end
			end
		end
		eq(lockedChips, expected, "every locked chip is in a group")
		local on, p2 = onShift(chips[1].id)
		local ranked = state(p2, on, false, nil, nil, { locked = {}, rows = {}, rank = "SENIOR" })
		eq(
			R.shiftWord(ranked),
			string.format(T.RankFormat, "SENIOR", chips[1].word),
			"the pill's role word carries the rank"
		)
		eq(R.shiftWord(state(p2, on, false, nil, nil)), chips[1].word, "NEW shows the role word alone")
		eq(R.shiftWord(state(player, book, false, nil, nil)), nil, "no shift, no word")
	end
)

local places = { rail = { 1, 2, 3 }, lift = { 4, 5, 6 }, pickup = { 7, 8, 9 }, bar = { 1, 1, 1 }, desk = { 2, 2, 2 } }
local function stationOf(_: string): any
	return { 3, 3, 3 }
end
local function offersFor(s: any): any
	local all = JobRules.offers(s, W)
	local view = { offers = all }
	local read = state({}, WorkRules.new(), false, view, nil)
	assert(read ~= nil and read.job ~= nil, "job is present")
	eq(#read.job.offers, #all, "every offer is read")
	return read.job.offers
end

test("every station prompt the server offers is read and its press is accepted", function()
	local verbs = { Cook = true, Run = true, Carry = true, Mix = true, Greet = true }
	local open = { Cook = true, Lift = true, Carry = true }
	local seen = {}
	local free = offersFor({ verbs = verbs, open = open, glow = true, at = places })
	for _, o in free do
		seen[o.verb] = true
		sends(Request.Do, o.verb, o.id)
		assert(R.offerWord(o) ~= nil, "offer has a label")
	end
	for _, name in { "Cook", "Run", "Carry", "Mix", "Greet" } do
		assert(seen[name], "no " .. name .. " offer")
	end
	local cook = { kind = "Cook", ticket = 7 }
	local step = offersFor({
		verbs = verbs,
		job = cook,
		cook = JobRules.newCook("Meat"),
		at = { station = stationOf },
	})
	eq(step[1].verb, "Step")
	sends(Request.Do, step[1].verb, step[1].id)
	local deliver = offersFor({ verbs = verbs, job = { kind = "Carry", ticket = 7 }, at = { table = { 1, 2, 3 } } })
	eq(deliver[1].verb, "Deliver")
	sends(Request.Do, deliver[1].verb, deliver[1].id)
	local mix = offersFor({ verbs = verbs, job = { kind = "Plate", ticket = 7 }, at = { bar = places.bar } })
	sends(Request.Do, mix[1].verb, mix[1].id)
end)

test("the job card and the PASS card are read; MATCH and CALL are accepted", function()
	local ticket = { id = 7, key = "grill_1", items = { MeatSet = 1 } }
	local card = JobRules.card({ kind = "Cook", ticket = 7 }, ticket, JobRules.newCook("Meat"), {}, W, 12, nil)
	local pass = JobRules.passCard(
		{ ticket, { id = 9, key = "grill_2", items = { Drink = 1 }, isPlayer = true } },
		{},
		55,
		function()
			return 3
		end,
		nil,
		{ 9 }
	)
	local book, player = onShift("Pass")
	local view = state(player, book, false, { offers = {}, card = card, pass = pass, mix = {}, line = "x" }, nil)
	assert(view ~= nil and view.job ~= nil and view.job.card ~= nil, "the card is read")
	local shown = R.card(view.job.card, {})
	assert(shown ~= nil and #shown.steps > 0 and shown.dish ~= nil and shown.table ~= nil, "the card has its parts")
	local passView = R.pass(view.job.pass, nil, {})
	assert(passView ~= nil, "pass card is readable")
	eq(#passView.plates, 2)
	eq(#passView.tickets, 2)
	eq(passView.tickets[1].player, false, "the party's ticket")
	eq(passView.tickets[2].player, true, "the player's ticket reads its moon")
	local called = 0
	for _, t in passView.tickets do
		called += if t.called then 1 else 0
		sends(Request.Call, t.id, nil)
		for _, p in passView.plates do
			sends(Request.Match, p.id, t.id)
		end
	end
	eq(called, 1, "the called tray is read")
end)

test("the mixer: a free mix and a drink's mix read, and the taps and a method are accepted", function()
	local book, player = onShift("GlassBar")
	for _, mix in { {}, { drink = next(W.Bar.Recipes) } } do
		local view = state(player, book, false, { offers = {}, mix = mix }, nil)
		assert(view ~= nil and view.job ~= nil and view.job.mix ~= nil, "the mixer opens")
		local taps = {}
		for _, key in R.list(T.BackBar) do
			taps = R.tap(taps, key)
		end
		for _, method in R.list(T.Methods) do
			sends(Request.Mix, taps, method)
		end
	end
end)

test("the HOST panel reads the pending parties and an ASSIGN is accepted", function()
	local host =
		{ open = true, pending = { { id = 3, party = "Ann", size = 2, tables = { { key = "grill_1", number = 4 } } } } }
	local view = state({}, WorkRules.new(), false, nil, host)
	local read = R.host(view ~= nil and view.host or nil)
	assert(read ~= nil and read.open and #read.parties == 1, "host sees one party")
	for _, p in read.parties do
		eq(p.party, "Ann")
		for _, t in p.tables do
			sends(Request.Assign, p.id, t.key)
		end
	end
end)

test("the server's gap is under the client's send gap, so queued requests are not dropped", function()
	assert(T.ServerGap < T.RequestGap, "ServerGap must be under RequestGap")
	assert(T.ServerGap > 0, "server gap must be positive")
end)

test("a malformed request is still refused", function()
	eq(args.check(Request.Do, "Nope", "x"), nil)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("contract tests failed: " .. table.concat(failed, "; "))
end
