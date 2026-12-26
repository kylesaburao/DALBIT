--!strict
-- Offline tests for the profile's writes ProfileSaves (ServerScriptService.DalbitProfile.ProfileSaves) on ProfileRules,
-- ProfileLeave and StoreRetry, as the profile server composes them, in a fake world: a DataStore whose UpdateAsync
-- yields until the test lets it land (and can commit then lose its reply), and a task library whose threads run when
-- the test steps them. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/profile_saves.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The profile's design
-- values and the save values are the tests' own; the catalogue is the real one (the najeon chopsticks' MOON price).
local ProfileLocks = require("../../../ReplicatedStorage/DalbitProfile/ProfileLocks")
local ProfileSaves = require("../ProfileSaves")
local ProfileState = require("../ProfileState")
local ProfileRules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local StoreRetry = require("../../../ReplicatedStorage/DalbitShared/StoreRetry")
local Catalogue = require("../../../../build/Catalogue")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

-- ---------------------------------------------------------------- the tests' values
local K = {
	Version = 1,
	DaySeconds = 86400,
	GrantMemory = 1000,
	Earn = { Welcome = 100, Meal = 20, Toast = 5, Job = 5, Shift = 50, Visit = 25, Daily = 10, Celeb = 15, Umbra = 100 },
	Spend = { Spill = 5 },
	Chef = { MinPieces = 3 },
	Spill = { Free = 2 },
	Meal = { MinBites = 3, AwaySeconds = 120 },
	Shift = { MinMinutes = 15, MinJobs = 3 },
	FirstShift = { MinMinutes = 5, MinJobs = 3 },
	VisitAreas = { "HwaMain" },
	Stats = { Table = { "meals" } },
	StatGroups = { "Table" },
	Counters = { "meals", "toasts", "nightsOut", "skyGardenNights" },
	Best = { "toastTable" },
}
local SAVES = { SaveTries = 1, AutosaveEvery = 120, LeaveGrace = 1, LeaveTries = 3, LeaveGap = 5, LeaveRounds = 2 }
local R = ProfileRules.new(K, Catalogue, {})
local ITEM = "chopsticks_najeon"
local PRICE: number = Catalogue.Items[ITEM].price
local GIVER = "giver"
local T0 = 1000

local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local t = {}
	for k, x in v do
		t[k] = copy(x)
	end
	return t
end

-- ---------------------------------------------------------------- the fake world
type Fake = {
	db: { [string]: any },
	queue: { thread }, -- the threads waiting to run: a wait, a delay, an UpdateAsync in flight, in order
	failWrites: number,
	lostReplies: number, -- the next UpdateAsyncs that commit and then fail
	failLanded: boolean, -- the landed callback errors
	warned: { string },
	outcomes: { ProfileSaves.Outcome },
	world: ProfileSaves.World,
}

local function resume(thread: thread)
	local ok, err = coroutine.resume(thread)
	if not ok then
		error("a thread failed: " .. tostring(err), 0)
	end
end

local function newFake(): Fake
	local f: Fake
	local function later()
		table.insert(f.queue, coroutine.running())
		coroutine.yield()
	end
	f = {
		db = {},
		queue = {},
		failWrites = 0,
		lostReplies = 0,
		failLanded = false,
		warned = {},
		outcomes = {},
		world = {
			update = function(key: string, transform: (old: any) -> any)
				later() -- the request in flight
				if f.failWrites > 0 then
					f.failWrites -= 1
					error("write failed")
				end
				f.db[key] = copy(transform(copy(f.db[key])))
				if f.lostReplies > 0 then
					f.lostReplies -= 1
					error("committed, reply lost")
				end
			end,
			resume = resume,
			delay = function(_seconds: number, fn: () -> ())
				table.insert(f.queue, coroutine.create(fn))
			end,
			wait = function(_seconds: number)
				later()
			end,
			warn = function(message: string)
				table.insert(f.warned, message)
			end,
		},
	}
	return f
end

-- the oldest waiting thread run; false when none waits
local function step(f: Fake): boolean
	local thread = table.remove(f.queue, 1)
	if thread == nil then
		return false
	end
	resume(thread)
	return true
end

local function drain(f: Fake)
	local steps = 0
	while step(f) do
		steps += 1
		assert(steps < 100, "the fake world never settles")
	end
end

-- a thread of the profile server's (a scheduled save, a leave), run until its first yield
local function go(fn: () -> ())
	resume(coroutine.create(fn))
end

-- Saves for one registered player. The landed callback refunds held gifts when the recipient is gone.
local function playerSaves(f: Fake, giver: ProfileState.State)
	local states: { [string]: ProfileState.State } = { [GIVER] = giver }
	local saves = ProfileSaves.new({
		store = nil,
		world = f.world,
		key = function(player: string): string
			return player
		end,
		publish = function(_player: string, _s: ProfileState.State) end,
		landed = function(_player: string, s: ProfileState.State, outcome: ProfileSaves.Outcome)
			if f.failLanded then
				error("landed failed")
			end
			table.insert(f.outcomes, outcome)
			for _, g in outcome.deliver do
				ProfileRules.refund(s.session, g)
			end
		end,
		states = states,
		Rules = ProfileRules,
		StoreRetry = { save = StoreRetry.save },
		R = R,
		K = SAVES,
	})
	return saves, giver, states
end

local function giverSaves(f: Fake, balance: number)
	local stored = ProfileRules.fresh()
	stored.balance = balance
	f.db[GIVER] = ProfileRules.encode(stored, R)
	local giver = ProfileState.new(ProfileRules.session("job:1:0", ProfileRules.decode(f.db[GIVER], R), true, 1))
	local recipient = ProfileRules.session("job:2:0", nil, true, 2)
	local ok, _, _, held = ProfileRules.gift(giver.session, recipient, ITEM, "JUN", T0, R, true)
	truthy(ok and held, "the gift held for its payment")
	return playerSaves(f, giver)
end

test("only an unlock charged by this save confirms a debit", function()
	local price = 1000
	local locks = ProfileLocks.new({ Bartender = { Moon = price, Roles = { "Bartender" } } }, ProfileRules)
	for _, mode in { "accepted", "refused", "already opened" } do
		local f = newFake()
		local original = ProfileRules.fresh()
		original.balance = price
		local s = ProfileState.new(ProfileRules.session("later", original, true))
		local saves = playerSaves(f, s)
		assert(locks.unlock(s.session, "Bartender", R))
		go(function()
			saves.flush(GIVER, s)
		end)
		eq(s.session.stored.unlocked.Bartender, nil, "not acknowledged in flight")
		eq(#f.outcomes, 0, "no early publication")
		local latest = ProfileRules.fresh()
		latest.balance = if mode == "accepted" then price else 0
		if mode == "already opened" then
			latest.unlocked.Bartender = true
		end
		f.db[GIVER] = ProfileRules.encode(latest, R)
		drain(f)
		eq(#f.outcomes, 1, "one save outcome")
		local outcome = f.outcomes[1]
		eq(outcome.notEnough, mode == "refused", "refusal toast")
		eq(#assert(outcome.unlocks, "unlock outcomes"), if mode == "accepted" then 1 else 0, "debit toast")
		eq(s.session.stored.unlocked.Bartender == true, mode ~= "refused", "published ownership")
		eq(#s.session.ledger.entries, 0, "no repeated debit")
	end
end)

test("leave waits through an equip-only save and retries a failure", function()
	local f = newFake()
	local stored = ProfileRules.fresh()
	stored.owned[ITEM] = true
	f.db[GIVER] = ProfileRules.encode(stored, R)
	local player = ProfileState.new(ProfileRules.session("job:1:0", stored, true, 1))
	local saves, _, states = playerSaves(f, player)
	local slot = Catalogue.Items[ITEM].slot
	truthy(ProfileRules.equip(player.session, slot, ITEM, T0, R), "owned equip")
	player.equipsDirty = true
	saves.schedule(GIVER, player, 0)
	step(f)
	local active = assert(table.remove(f.queue, 1))
	go(function()
		saves.leave(GIVER, player)
	end)
	step(f)
	eq(states[GIVER], player, "still registered after grace")
	f.failWrites = SAVES.SaveTries
	resume(active)
	drain(f)
	eq(#f.outcomes, 1, "retry confirmed")
	eq(ProfileRules.decode(f.db[GIVER], R).equipped[slot], ITEM, "equip saved")
	eq(player.left, true, "settled")
	eq(states[GIVER], nil, "released")
end)

local function storedBalance(f: Fake): number
	local p = ProfileRules.decode(f.db[GIVER], R)
	return p.balance
end

-- ---------------------------------------------------------------- the tests
-- brief 70 item 10, case 1: the leave waited on a save in flight; that save's outcome (the refund) must reach the store
test("leave: a refund made by the save the leave waited on is saved before the leave settles", function()
	local f = newFake()
	local saves, giver, states = giverSaves(f, 500)
	go(function()
		saves.leave(GIVER, giver)
	end) -- waits LeaveGrace
	go(function()
		saves.flush(GIVER, giver)
	end) -- the payment's write, in flight
	step(f) -- the grace ends: the leave's first round waits on the write in flight
	drain(f)
	truthy(giver.left, "the leave settled")
	eq(states[GIVER], nil, "the state gone")
	eq(#f.outcomes >= 1 and #f.outcomes[1].deliver, 1, "the payment landed: its gift settled")
	eq(#giver.session.ledger.entries, 0, "nothing left unsaved")
	eq(storedBalance(f), 500, "paid, then refunded in full")
	eq(#f.warned, 0, "no warning")
end)

-- brief 70 item 10, case 2: a refused payment committed, its reply lost; the next write must not deliver the gift
test("write: a refused payment whose committed reply was lost is cancelled at the next write", function()
	local f = newFake()
	local saves, giver = giverSaves(f, PRICE)
	local spent = ProfileRules.decode(f.db[GIVER], R)
	spent.balance = PRICE - 1 -- another server spent some meanwhile
	f.db[GIVER] = ProfileRules.encode(spent, R)
	f.lostReplies = 1
	local first: boolean? = nil
	go(function()
		first = saves.flush(GIVER, giver)
	end)
	drain(f)
	eq(first, false, "the first write's reply lost")
	eq(#f.outcomes, 0, "no outcome without a reply")
	local second: boolean? = nil
	go(function()
		second = saves.flush(GIVER, giver)
	end)
	drain(f)
	eq(second, true, "the second write landed")
	eq(#f.outcomes, 1, "one outcome")
	eq(#f.outcomes[1].cancelled, 1, "the gift cancelled")
	eq(#f.outcomes[1].deliver, 0, "never delivered")
	truthy(f.outcomes[1].notEnough, "the NOT ENOUGH MOON toast")
	eq(storedBalance(f), PRICE - 1, "never charged")
end)

test("write: a paid payment whose committed reply was lost is delivered once at the next write", function()
	local f = newFake()
	local saves, giver = giverSaves(f, PRICE)
	f.lostReplies = 1
	go(function()
		saves.flush(GIVER, giver)
	end)
	drain(f)
	go(function()
		saves.flush(GIVER, giver)
	end)
	drain(f)
	eq(#f.outcomes, 1, "one outcome")
	eq(#f.outcomes[1].deliver, 1, "delivered")
	eq(#f.outcomes[1].cancelled, 0, "not cancelled")
end)

-- brief 70 item 4: a landed callback that errors is warned once and never strands the leave
test("leave: a landed that errors is warned once, and the leave still settles", function()
	local f = newFake()
	local saves, giver, states = giverSaves(f, 500)
	f.failLanded = true
	go(function()
		saves.leave(GIVER, giver)
	end)
	drain(f)
	truthy(giver.left, "the leave settled")
	eq(states[GIVER], nil, "the state gone")
	eq(#f.warned, 1, "one warning")
	truthy(string.find(f.warned[1], GIVER, 1, true) ~= nil, "naming the player")
end)

-- brief 70 item 4: the payment committed but every leave write lost its reply, so the leave released the gift and
-- nobody delivers it; the giver's next session gets the MOON back
test("leave: a paid gift whose every reply was lost is refunded once at the giver's next session", function()
	local f = newFake()
	local saves, giver = giverSaves(f, 500)
	f.lostReplies = SAVES.LeaveTries
	go(function()
		saves.leave(GIVER, giver)
	end)
	drain(f)
	truthy(giver.left, "the leave gave up")
	eq(#f.outcomes, 0, "no reply, no outcome: the gift released undelivered")
	eq(storedBalance(f), 500 - PRICE, "the payment committed")
	local later = ProfileRules.session("job:9:0", ProfileRules.decode(f.db[GIVER], R), true, 1)
	eq(#ProfileRules.settleOwed(later), 1, "the next session settles it")
	local back = ProfileRules.merge(later.stored, later.ledger, R)
	eq(back.balance, 500, "refunded in full")
	eq(next(back.giving), nil, "nothing still owed")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
