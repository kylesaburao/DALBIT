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

local function addCounts(session: any, n: number)
	for _ = 1, n do
		assert(ProfileRules.count(session, "meals", 1, T0, R))
	end
end

-- Commit a refusal without acknowledging the snapshot, then replenish the key
-- after unrelated grants from this snapshot or a concurrent session.
local function retryRefusal(f: Fake, saves: ProfileSaves.Saves<string>, player: ProfileState.State, newer: number)
	local session = player.session
	local pending = table.clone(session.ledger.entries)
	local purchase = pending[1]
	local function flush(expected: boolean)
		local result: boolean? = nil
		go(function()
			result = saves.flush(GIVER, player)
		end)
		drain(f)
		eq(result, expected, "write acknowledged")
	end
	local poor = ProfileRules.fresh()
	if purchase.blind == true then
		poor.owned[ITEM] = true -- the BUY claim fails even without a balance check
	end
	f.db[GIVER] = ProfileRules.encode(poor, R)
	f.lostReplies = 1
	flush(false)
	eq(#f.outcomes, 0, "no publication after lost reply")
	eq(#session.ledger.entries, #pending, "whole snapshot retained")
	for i, entry in pending do
		eq(session.ledger.entries[i], entry, "entry still pending")
	end

	local stored = ProfileRules.decode(f.db[GIVER], R)
	eq(stored.refusals[1], purchase.id, "committed refusal")
	local other = ProfileRules.session("other", stored, true)
	addCounts(other, newer)
	local funded = ProfileRules.merge(stored, other.ledger, R)
	funded.balance = PRICE
	f.db[GIVER] = ProfileRules.encode(funded, R)
	local before = ProfileRules.decode(f.db[GIVER], R)
	eq(table.find(before.grants, purchase.id) ~= nil, newer + #pending <= R.grantMemory, "grant retention")
	eq(table.find(before.refusals, purchase.id), 1, "refusal retained")
	local warnings = #f.warned
	flush(true)
	eq(#f.outcomes, 1, "one final outcome")
	eq(#f.warned - warnings, 1, "one refusal warning")
	local outcome = f.outcomes[1]
	eq(outcome.notEnough, true, "refused again")
	eq(#assert(outcome.buys, "BUY outcomes"), 0, "no BUY acknowledgement")
	eq(#assert(outcome.unlocks, "unlock outcomes"), 0, "no unlock confirmation")
	eq(#outcome.deliver, 0, "no delivery")
	eq(#session.ledger.entries, 0, "pending snapshot retired")
	local after = ProfileRules.decode(f.db[GIVER], R)
	eq(after.balance, PRICE, "funds untouched")
	eq(after.owned[ITEM], poor.owned[ITEM], "independent ownership unchanged")
	eq(after.unlocked.Bartender, nil, "lock stays closed")
	eq(after.giving[purchase.id], nil, "no outstanding gift")
	eq(after.purchaseCredits[purchase.id], nil, "no purchase credit")
	eq(after.stats.meals, before.stats.meals, "trailing counts applied once")
	assert(table.concat(after.grants, ",") == table.concat(before.grants, ","), "grant history unchanged")
	eq(table.concat(after.refusals, ","), table.concat(before.refusals, ","), "refusal history unchanged")
end

for _, newer in { R.grantMemory - 1, R.grantMemory } do
	test("BUY refusal after " .. newer .. " intervening grants still allows a fresh purchase", function()
		local f = newFake()
		local stored = ProfileRules.fresh()
		stored.balance = PRICE
		local player = ProfileState.new(ProfileRules.session("buyer", stored, true))
		local saves = playerSaves(f, player)
		assert(ProfileRules.buy(player.session, ITEM, T0, R))
		retryRefusal(f, saves, player, newer)
		assert(ProfileRules.buy(player.session, ITEM, T0, R))
		go(function()
			assert(saves.flush(GIVER, player))
		end)
		drain(f)
		eq(#assert(f.outcomes[2].buys, "BUY outcomes"), 1, "new purchase acknowledged")
		eq(player.session.stored.balance, 0, "new purchase charged")
		eq(player.session.stored.owned[ITEM], true, "new purchase owned")
	end)
end

test("the lost snapshot itself can evict a refused BUY", function()
	local f = newFake()
	local stored = ProfileRules.fresh()
	stored.balance = PRICE
	local player = ProfileState.new(ProfileRules.session("buyer", stored, true))
	assert(ProfileRules.buy(player.session, ITEM, T0, R))
	addCounts(player.session, R.grantMemory)
	retryRefusal(f, playerSaves(f, player), player, 0)
end)

test("a failed blind BUY claim keeps separate ownership without refreshing its refusal", function()
	local f = newFake()
	local stored = ProfileRules.fresh()
	stored.balance = PRICE
	local session = ProfileRules.session("blind", stored, false)
	assert(ProfileRules.buy(session, ITEM, T0, R))
	assert(session.ledger.entries[1].blind, "blind BUY")
	local player = ProfileState.new(session)
	local saves = playerSaves(f, player)
	retryRefusal(f, saves, player, R.grantMemory)
end)

test("an evicted unlock debit stays refused", function()
	local f = newFake()
	local stored = ProfileRules.fresh()
	stored.balance = PRICE
	local player = ProfileState.new(ProfileRules.session("role", stored, true))
	local locks = ProfileLocks.new({ Bartender = { Moon = PRICE, Roles = { "Bartender" } } }, ProfileRules)
	assert(locks.unlock(player.session, "Bartender", R))
	retryRefusal(f, playerSaves(f, player), player, R.grantMemory)
end)

test("an evicted held debit cancels the gift once", function()
	local f = newFake()
	local saves, player = giverSaves(f, PRICE)
	retryRefusal(f, saves, player, R.grantMemory)
	eq(#f.outcomes[1].cancelled, 1, "one cancellation")
end)

test("a stray refusal cannot suppress a pending count after a refused BUY", function()
	local stored = ProfileRules.fresh()
	stored.balance = PRICE
	local session = ProfileRules.session("buyer", stored, true)
	assert(ProfileRules.buy(session, ITEM, T0, R))
	addCounts(session, 1)
	local entries = session.ledger.entries
	stored.refusals = { entries[1].id, entries[1].id, entries[2].id }
	local out, _, refused = ProfileRules.merge(stored, session.ledger, R)
	eq(#refused, 1, "one refused purchase")
	eq(refused[1].id, entries[1].id, "exact transaction")
	eq(out.stats.meals, 1, "count applied")
	local replay = ProfileRules.merge(out, session.ledger, R)
	eq(replay.stats.meals, 1, "count applied once")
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

local ProfileLoad = require("../ProfileLoad")
local StoreSaves = require("../StoreSaves")

test("reads reject validation errors before authority and recheck pending state after the read", function()
	local s = ProfileState.new(ProfileRules.session("read", nil, false))
	local player: any = {}
	local attempts, reports = 0, 0
	local loader = ProfileLoad.new({
		K = { LoadTries = 1, LoadRetry = 0, RetryEvery = 0 },
		key = function()
			return GIVER
		end,
		wait = function() end,
		active = function()
			return true
		end,
		read = function()
			attempts += 1
			if attempts == 5 then
				ProfileRules.loaded(s.session, ProfileRules.fresh())
			elseif attempts == 6 then
				s.leaving = true
			end
			return nil
		end,
		load = function(session, raw)
			assert(not session.ledger.loaded and not s.leaving, "load must still be pending")
			if attempts == 1 then
				return false, "unsupported"
			elseif attempts < 4 then
				error("malformed")
			end
			ProfileRules.loaded(session, ProfileRules.decode(raw, R))
			return true, nil
		end,
		rejected = function(_, reason)
			assert(string.find(reason, "malformed", 1, true))
			reports += 1
		end,
	})
	local ok, reason = loader.initial(player, s)
	eq(ok, false, "rejection")
	eq(reason, "unsupported", "diagnostic")
	eq(s.session.ledger.loaded, false, "no authority")
	assert(loader.retry(player, s))
	eq(reports, 1, "retry warning bounded")
	eq(s.session.ledger.loaded, true, "fresh after successful nil read")
	eq(s.session.stored, nil, "new account")
	s = ProfileState.new(ProfileRules.session("racing", nil, false))
	eq(loader.initial(player, s), false, "save won")
	assert(s.session.stored ~= nil, "save retained")
	s = ProfileState.new(ProfileRules.session("leaving", nil, false))
	eq(loader.initial(player, s), false, "leave won")
	eq(s.session.ledger.loaded, false, "no late authority")
end)

-- Inject section validation at the same decode and merge boundaries for both writers.
local function rejection(direct: boolean, rerun: boolean, lost: boolean, conflict: boolean?)
	local f = newFake()
	local s = ProfileState.new(ProfileRules.session("pending", nil, false))
	local entry = { id = "test", receipt = "paid", bought = 1 }
	table.insert(s.session.ledger.entries, entry)
	s.equipsDirty = true
	local invalid = table.freeze({ malformed = true })
	local db: any = invalid
	local calls, published = 0, 0
	local recovering = false
	local function update(_key: string, transform: (any) -> any): any
		calls += 1
		if lost and calls == 1 then
			assert(transform(nil) ~= nil, "valid first callback")
			error("transport")
		end
		if not recovering and not rerun then
			return nil
		end
		if rerun then
			assert(transform(nil) ~= nil, "valid first callback")
		end
		local value = transform(db)
		if value ~= nil then
			db = value
		end
		return value
	end
	f.world.update = update
	f.world.wait = function() end
	local function key(): string
		return GIVER
	end
	local rules = {
		decode = function(raw: any, config: any): any
			assert(config == R, "server configuration forwarded")
			if raw == invalid and conflict then
				return ProfileRules.fresh()
			end
			assert(raw ~= invalid, "unsafe record")
			return ProfileRules.decode(raw, config)
		end,
		merge = function(stored: any, snap: any, config: any)
			assert(config == R, "server configuration forwarded")
			assert(not conflict or recovering or stored == nil, "unsafe record at merge")
			local out, welcomed, refused = ProfileRules.merge(stored, snap, config)
			return out, welcomed, refused, { welcomed }
		end,
		encode = ProfileRules.encode,
		saved = ProfileRules.saved,
		release = ProfileRules.release,
	}
	local k = table.clone(SAVES)
	k.SaveTries = 2
	local saves = ProfileSaves.new({
		world = f.world,
		key = key,
		states = { [GIVER] = s },
		Rules = rules,
		R = R,
		K = k,
		StoreRetry = { save = StoreRetry.save },
		publish = function()
			published += 1
		end,
		landed = function(_, _, outcome)
			table.insert(f.outcomes, outcome)
		end,
	})
	local store = StoreSaves.new({
		data = {
			get = function()
				return db
			end,
			update = update,
		},
		key = key,
		Rules = rules,
		R = R,
		StoreRetry = { attempt = StoreRetry.attempt },
		wait = f.world.wait,
		retry = { tries = k.SaveTries, gap = k.LeaveGap },
	})
	local function write(): (boolean, any, string?)
		if direct then
			return store.write(1, function()
				return { entry }
			end)
		end
		local ok, why = saves.flush(GIVER, s)
		return ok, s.session.stored, why
	end
	if direct and not conflict then
		local ok, record, why = store.read(1)
		assert(not ok and record == nil and why ~= nil, "refusal with diagnostic")
	end
	local ok, record, why = write()
	assert(not ok and record == nil and why ~= nil, "refusal with diagnostic")
	assert(string.find(why, if rerun then "unsafe record" else "without running", 1, true))
	eq(calls, if lost then 2 else 1, "retry attempts")
	eq(db, invalid, "key unchanged")
	eq(s.session.ledger.loaded, false, "no authority")
	eq(s.session.ledger.entries[1], entry, "pending prefix")
	assert(s.equipsDirty and not s.saving and not s.welcomeSaved, "dirty flag restored without welcome")
	eq(#f.outcomes + published, 0, "no effects")
	recovering = true
	db = ProfileRules.encode(ProfileRules.fresh(), R)
	local accepted, saved, diagnostic = write()
	assert(accepted and diagnostic == nil and saved.receipts[entry.receipt], "receipt acknowledged")
	assert(ProfileRules.decode(db, R).receipts[entry.receipt], "receipt persisted")
	if not direct then
		eq(#s.session.ledger.entries, 0, "prefix settled")
		assert(s.session.ledger.loaded and not s.equipsDirty and not s.welcomeSaved, "existing profile settled")
		eq(published, 1, "one publish")
		eq(#f.outcomes, 1, "one outcome")
		eq(assert(f.outcomes[1].effects)[1], false, "final candidate only")
	end
end

for _, direct in { false, true } do
	local label = if direct then "StoreSaves" else "ProfileSaves"
	test(label .. " cancels a rejected final callback and recovers", function()
		rejection(direct, true, false)
	end)
	test(label .. " cancels a merge conflict on changed old data", function()
		rejection(direct, true, false, true)
	end)
	test(label .. " fails without a transform and recovers", function()
		rejection(direct, false, false)
	end)
	test(label .. " forgets a candidate after transport failure even when retry skips the callback", function()
		rejection(direct, false, true)
	end)
end

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
