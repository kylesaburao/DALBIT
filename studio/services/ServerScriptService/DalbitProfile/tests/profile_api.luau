--!strict
-- Offline tests for ProfileApi and its parts (ProfileSignal, ProfileGrant, ProfileApiRuntime): the signals' payloads,
-- grantFixed and grantPlay (idempotence, the multiplier), sections, read and titles on fake server functions. Run from
-- the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ProfileApi = require("../ProfileApi")
local Sections = require("../../../ReplicatedStorage/DalbitProfile/ProfileSections")
local ProfileRoles = require("../ProfileRoles")
local WorkNames = require("../../../ReplicatedStorage/DalbitWork/WorkNames")
local ProfileApiRuntime = require("../ProfileApiRuntime")
local ProfileGrant = require("../ProfileGrant")
local ProfileSignal = require("../ProfileSignal")
local ProfileState = require("../ProfileState")
local ProfileRules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local Catalogue = require("../../../../build/Catalogue")

-- the luau CLI has no warn: the signal's failures go to the tests' own, which counts them
local warned = 0
local function count()
	warned += 1
end

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local err: any = nil
	local ok = xpcall(fn, function(e: any)
		err = e
	end)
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

local K = {
	Ranks = {
		Roles = { "Host", "Server", "Bartender" },
		Steps = { { Name = "NEW", At = 0 }, { Name = "CREW", At = 5 } },
		Piping = {},
		UpMoon = 25,
		UpWord = "RANK UP",
	},
	RoleLocks = { Bartender = { Moon = 1000, Roles = { "Bartender" } } },
	RefusedToast = "NOT ENOUGH MOON",
	Version = 1,
	DaySeconds = 86400,
	GrantMemory = 1000,
	Earn = {
		Welcome = 100,
		Meal = 20,
		Toast = 5,
		Job = 5,
		Shift = 50,
		Visit = 25,
		Daily = 10,
		Celeb = 15,
		Umbra = 100,
		Chef = 10,
	},
	Spend = { Spill = 5 },
	Chef = { MinPieces = 3 },
	Spill = { Free = 2 },
	Meal = { MinBites = 3, AwaySeconds = 120 },
	Shift = { MinMinutes = 15, MinJobs = 3 },
	FirstShift = { MinMinutes = 5, MinJobs = 3 },
	VisitAreas = { "HwaMain", "Umbra" },
	Stats = { Table = { "meals" } },
	StatGroups = { "Table" },
	Counters = {
		"meals",
		"toasts",
		"greatSets",
		"nightsOut",
		"skyGardenNights",
		WorkNames.JobStat.Mix,
		WorkNames.JobStat.Decks,
	},
	Best = { "toastTable" },
}
local STORE = { Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 }, VipPass = "Vip", DoublePass = "DoubleMoon" }
local R = ProfileRules.new(K, Catalogue, { star_a = { group = "g" } }, STORE.VipPass, STORE)
local NOW = 1000000

-- the Grant of an entry that is one
local function grantOf(e: any): ProfileGrant.Grant
	return assert(ProfileGrant.of(e), "the entry is no grant")
end

type Log = {
	loaded: number,
	granted: { any },
	stat: { any },
	purchased: { any },
	toasts: { any },
	warns: { string },
	saves: number,
	quiet: boolean?, -- the quiet argument the last grant that landed received
}

-- a runtime on one fake player with the given factor; `loaded` false gives no state
local function rig(factor: number, loaded: boolean, sessionOnly: boolean?)
	local player: any = { Name = "p", UserId = 7 }
	local s = ProfileState.new(ProfileRules.session("sid", ProfileRules.decode({}, R), true))
	s.ready = loaded
	ProfileRules.setFactor(s.session, function(): number
		return factor
	end)
	local log: Log = { loaded = 0, granted = {}, stat = {}, purchased = {}, toasts = {}, warns = {}, saves = 0 }
	local api = {
		loaded = ProfileSignal.new() :: ProfileSignal.Signal<Player>,
		granted = ProfileSignal.new() :: ProfileSignal.Signal<Player, ProfileGrant.Grant>,
		stat = ProfileSignal.new() :: ProfileSignal.Signal<Player, string, number>,
		purchased = ProfileSignal.new() :: ProfileSignal.Signal<Player, string, string, boolean, string?, ProfileApi.Source?>,
		Currency = ProfileApi.Currency,
		bind = ProfileApi.bind,
	}
	api.loaded:Connect(function()
		log.loaded += 1
	end)
	api.granted:Connect(function(_p, g)
		table.insert(log.granted, g)
	end)
	api.stat:Connect(function(_p, name, n)
		table.insert(log.stat, { name = name, n = n })
	end)
	api.purchased:Connect(function(_p, item, currency, gift, id, source)
		table.insert(log.purchased, { item = item, currency = currency, gift = gift, id = id, source = source })
	end)
	local backend: any = nil
	local fake: any = setmetatable({
		bind = function(b: any)
			backend = b
		end,
	}, { __index = api })
	local roles = ProfileRoles.new({
		K = K,
		sessionOnly = sessionOnly == true,
		isStaff = function()
			return player.staff == true
		end,
		Rules = ProfileRules,
		R = R,
		roster = K.Ranks.Roles,
		now = function()
			return NOW
		end,
		say = function() end,
	})
	local probes = { views = 0, displayOnly = false }
	local function forbidden()
		error("display enumerated unrelated profile data")
	end
	local catalogue = setmetatable({}, {
		__index = function(_: any, k: string)
			if probes.displayOnly and k == "List" then
				forbidden()
			end
			return Catalogue[k]
		end,
	})
	local runtime
	runtime = ProfileApiRuntime.new({
		api = fake,
		sessionOnly = sessionOnly,
		canGiftMoon = sessionOnly == true,
		Rules = ProfileRules,
		R = R,
		Catalogue = catalogue,
		now = function(): number
			return NOW
		end,
		usable = roles.usable,
		ranksOf = roles.ranksOf,
		stateOf = function(_p: Player): ProfileState.State?
			return if s.ready then s else nil
		end,
		viewOf = function(_p: Player, st: ProfileState.State): any
			probes.views += 1
			local v = ProfileRules.view(st.session, R)
			if probes.displayOnly then
				v.album = setmetatable({}, { __iter = forbidden })
				v.owned = setmetatable({}, { __iter = forbidden })
			end
			return v
		end,
		isStaff = function(_p: Player): boolean
			return player.staff == true
		end,
		grant = function(p: Player, _st: ProfileState.State, ok: boolean, e: any, quiet: boolean?): boolean
			if ok then
				log.quiet = quiet
				if quiet ~= true then
					table.insert(log.toasts, { points = e.points, word = e.word })
				end
				log.saves += 1
				runtime.landed(p, e)
			end
			return ok
		end,
		changed = function() end,
		say = function(_key: string, message: string)
			table.insert(log.warns, message)
		end,
	})
	return player, s, backend, runtime, log, api, roles, probes
end

local GoalsRun = require("../../DalbitGoals/GoalsRun")
local GoalsSignals = require("../../DalbitGoals/GoalsSignals")
local GoalsContext = require("../../DalbitGoals/GoalsContext")
local ProfileHooks = require("../ProfileHooks")
local FoodRules = require("../../DalbitFood/FoodRules")
local GoalMatch = require("../../../ReplicatedStorage/DalbitGoals/GoalMatch")
local WorkAccess = require("../../DalbitWork/WorkAccess")
local ProfileLoad = require("../ProfileLoad")
local ProfileSaves = require("../ProfileSaves")
local StoreRetry = require("../../../ReplicatedStorage/DalbitShared/StoreRetry")
local rules = {
	GoalRules = require("../../../ReplicatedStorage/DalbitGoals/GoalRules"),
	FirstNightRules = require("../../../ReplicatedStorage/DalbitGoals/FirstNightRules"),
	MilestoneRules = require("../../../ReplicatedStorage/DalbitGoals/MilestoneRules"),
	FlightRules = require("../../../ReplicatedStorage/DalbitGoals/FlightRules"),
	Config = require("../../../ReplicatedStorage/DalbitGoals/GoalsConfig"),
	Names = require("../../../ReplicatedStorage/DalbitGoals/GoalsNames"),
}
local N = rules.Names

test("a concurrent spend cannot turn a pending Bartender debit into a paid or grandfathered shift", function()
	local player, s, b, _, _, _, roles, probe = rig(1, true)
	local lock = WorkNames.Role.Bartender
	local price = K.RoleLocks.Bartender.Moon
	local initial = ProfileRules.fresh()
	initial.balance = price
	s.session = ProfileRules.session("later", initial, true)
	local other = ProfileRules.session("earlier", initial, true)
	local shift = WorkNames.ShiftEvent
	local start: ProfileRoles.Start = {
		H = {},
		watch = function() end,
		scope = nil :: any,
		stateOf = function()
			return s
		end,
		grant = function(_, _, ok)
			return ok
		end,
		toast = function() end,
	}
	roles.start(start)
	player.GetAttribute = function()
		return player.staff
	end
	local access = WorkAccess.new({
		api = b,
		say = function() end,
		kit = { Profile = K, Atmosphere = { Staff = { attribute = "staff" } }, Store = { Passes = {}, PassOrder = {} } } :: any,
	})
	local function check(open: boolean, merges: number?)
		local read = b.read(player)
		local before = probe.views
		local panel = b.workRead(player)
		eq(probe.views - before, merges or 0, "work merges")
		eq(Sections.equal(panel.roles, read.roles), true, "roles")
		eq(Sections.equal(panel.ranks, read.ranks), true, "ranks")
		local ctx = GoalsContext.build(rules, read, player.UserId, NOW, K.DaySeconds, {})
		eq(table.find(ctx.roles, lock) ~= nil, open, "goals")
		eq(access.mayRole(player, lock), open, "work admission")
		local locked = access.locks(read, { { id = "bar", role = lock } } :: any)
		eq(locked.bar == nil, open, "lock panel")
	end
	check(false)
	assert(roles.unlock(player, s, lock, false))
	eq(roles.unlock(player, s, lock, false), false, "repeat pending spend")
	eq(#s.session.ledger.entries, 1, "one debit")
	check(false, 1)
	roles.handle(start, player, shift.ClockIn, lock)
	eq(s.session.memory.shift, nil, "not clocked in")
	assert(ProfileRules.record(other, ProfileApi.Kind.Unlock, { unlock = "other", price = price }))
	local spent = ProfileRules.merge(initial, other.ledger, R)
	local refused, _, errors = ProfileRules.merge(spent, s.session.ledger, R)
	eq(#errors, 1, "stored balance refusal")
	ProfileRules.saved(s.session, refused, 1, errors)
	check(false)
	-- An old provisional clock-in cannot bank jobs or even a completed close.
	assert(ProfileRules.clockIn(s.session, lock, NOW - 3600))
	for _ = 1, 3 do
		roles.handle(start, player, shift.Job, nil)
	end
	roles.handle(start, player, shift.ClockOut, WorkNames.ClockOutWhy.Completed)
	eq(s.session.memory.shift, nil, "cleared on final credit check")
	local final = ProfileRules.merge(refused, s.session.ledger, R)
	s.session = ProfileRules.session("rejoin", ProfileRules.decode(ProfileRules.encode(final, R), R), true)
	check(false)
	eq(final.balance, 0, "no pay")
	eq(final.shifts[lock], nil, "no grandfathering")
	eq(b.read(player).ranks[lock].shifts, 0, "no rank progress")
	player.staff = true
	check(true)
	player.staff = false
	s.session.stored.passes[lock] = true
	check(true)
	s.session.stored.passes[lock] = nil
	s.session.stored.shifts[lock] = 1
	check(true)
	s.session = ProfileRules.session("accepted", initial, true)
	assert(roles.unlock(player, s, lock, false))
	check(false, 1)
	local paid, _, declined = ProfileRules.merge(initial, s.session.ledger, R)
	ProfileRules.saved(s.session, paid, 1, declined)
	check(true)
	roles.handle(start, player, shift.ClockIn, lock)
	roles.handle(start, player, shift.Job, nil)
	s.leaving = true
	roles.handle(start, player, shift.ClockOut, WorkNames.ClockOutWhy.Completed)
	eq(ProfileRules.view(s.session, R).shifts[lock], 1, "accepted shift settled on leave")
end)

test("real job entries carry each qualifying role through the matcher", function()
	local countJobs = 0
	for _, def in rules.Config.Tonight do
		if table.find(def.kinds, N.Kind.Job) ~= nil and def.roles ~= nil then
			countJobs += 1
			for _, role in def.roles do
				local function amount(active: string, stat: string?): number
					local _, s = rig(1, true)
					assert(ProfileRules.clockIn(s.session, active, NOW))
					local ok, e = ProfileRules.job(s.session, { stat = stat }, NOW, R)
					assert(ok, "grant accepted")
					ProfileRules.clockOut(s.session, NOW, R)
					local event = assert(GoalsSignals.eventOfGrant(rules, ProfileApi.Kind, grantOf(e)))
					return GoalMatch.amount(def, event)
				end
				eq(amount(role, def.stat), 1, role)
				eq(amount("other", def.stat), 0, "wrong role")
				if def.stat ~= nil then
					eq(amount(role, nil), 0, "generic job")
				end
			end
		end
	end
	eq(countJobs, 9, "role-filtered job definitions")
end)

test("meal assignment reaches the matcher and discovery gates UMBRA", function()
	local player, s, b = rig(1, true)
	local function canDraw(): boolean
		for seed = 1, 100 do
			local ctx = GoalsContext.build(rules, b.read(player), seed, NOW, K.DaySeconds, {})
			local state = rules.GoalRules.ensure(nil, NOW, ctx)
			if state.tonight.slots[N.Slot.Table].goals[1].id == N.Tonight.UmbraMeal then
				return true
			end
		end
		return false
	end
	eq(canDraw(), false, "undiscovered")
	assert(ProfileRules.umbra(s.session, NOW, R))
	eq(canDraw(), true, "discovered")
	local areas = { N.Area.Umbra, N.Area.Terrace }
	local positions: { [string]: string } = {}
	for _, area in areas do
		positions["seat:" .. area] = area
	end
	for _, area in areas do
		local entry
		local deps: any = {
			H = {},
			R = R,
			Rules = ProfileRules,
			now = function()
				return NOW
			end,
			grantState = function()
				return s
			end,
			mealArea = function(key: string)
				return positions[key]
			end,
			grant = function(_, _, ok, e)
				assert(ok, "grant accepted")
				entry = e
				return true
			end,
		}
		ProfileHooks.onMeal(
			deps,
			player,
			FoodRules.mealId("seat:" .. area, player.UserId, NOW * 1000),
			{ bites = K.Meal.MinBites }
		)
		local event = assert(GoalsSignals.eventOfGrant(rules, ProfileApi.Kind, grantOf(entry)))
		for _, id in { N.Tonight.UmbraMeal, N.Tonight.TerraceMeal } do
			local def = rules.Config.Tonight[id]
			eq(GoalMatch.amount(def, event), if def.area == area then 1 else 0, id)
		end
	end
end)

test("new work waits for the initial read, pays one job after readiness and closes during leave", function()
	for _, mode in { "loaded", "failed", "session" } do
		local player, s, backend = rig(1, false, mode == "session")
		s.session = ProfileRules.session("work", nil, false, player.UserId)
		local loader = ProfileLoad.new({
			K = { LoadTries = 1, LoadRetry = 0, RetryEvery = 0 },
			key = function()
				return player.Name
			end,
			wait = function() end,
			active = function()
				return true
			end,
			read = if mode == "session"
				then nil
				else function()
					coroutine.yield()
					if mode == "failed" then
						error("offline")
					end
					return ProfileRules.fresh()
				end,
			load = function(session, raw)
				ProfileRules.loaded(session, raw)
				return true, nil
			end,
		})
		local initial = coroutine.create(function()
			loader.initial(player, s)
			s.ready = true
		end)
		local function book(): boolean
			local read = backend.read(player)
			if not WorkAccess.accepting(read) then
				return false
			end
			return (ProfileRules.clockIn(s.session, read.roles[1], NOW))
		end
		assert(coroutine.resume(initial))
		if mode ~= "session" then
			eq(book(), false, "load held")
			eq(s.session.memory.shift, nil, "no clock-in")
			assert(coroutine.resume(initial))
		end
		eq(backend.read(player).authoritative, mode == "loaded", "read outcome")
		eq(book(), true, "clocked in")
		local before = ProfileRules.view(s.session, R).balance
		assert(ProfileRules.job(s.session, {}, NOW, R))
		eq(ProfileRules.view(s.session, R).balance, before + K.Earn.Job, "one job")
		s.leaving = true
		ProfileRules.clockOut(s.session, NOW, R)
		eq(s.session.memory.shift, nil, "clock-out")
		eq(book(), false, "no new shift while leaving")
	end
end)

local function recovery(byRead: boolean, leaving: boolean, sessionOnly: boolean?)
	local player, s, b, rt, log, signals = rig(1, true, sessionOnly)
	s.session = ProfileRules.session("outage", nil, false, player.UserId)
	local stored = ProfileRules.fresh()
	local clock = NOW
	local ctx = GoalsContext.build(rules, b.read(player), player.UserId, clock, K.DaySeconds, {})
	eq(ctx.canGiftMoon, sessionOnly == true, "MOON gift availability reaches goals")
	local state = rules.GoalRules.ensure(nil, clock, ctx)
	local mealsIndex = 0
	for index, row in state.week.goals do
		if row.id == N.Week.Meals then
			mealsIndex = index
		end
	end
	assert(mealsIndex > 0, "recovery draw requires weekly meals")
	state.week.goals[mealsIndex].have = 1
	state.milestones.paidSets[N.Set.All] = true
	local original: { [string]: any } = {
		[N.Field.Hidden] = true,
		[N.Field.State] = state,
		[N.Field.Flight] = { [N.Flight.FirstFlight] = true },
	}
	stored.sections[N.Section.Saved] = original
	local db = ProfileRules.encode(stored, R)
	local tries = 0
	local config = { LoadTries = 3, LoadRetry = 1, RetryEvery = 2 }
	local loader = ProfileLoad.new({
		K = config,
		key = function(p)
			return p.Name
		end,
		wait = function() end,
		active = function(_, current)
			return current == s
		end,
		read = if sessionOnly
			then nil
			else function()
				tries += 1
				if tries <= config.LoadTries then
					error("unavailable")
				end
				return db
			end,
		load = function(session, raw)
			ProfileRules.loaded(session, ProfileRules.decode(raw, R))
			return true, nil
		end,
	})
	eq(loader.initial(player, s), false, "initial outage")
	eq(tries, if sessionOnly then 0 else config.LoadTries, "all reads failed")
	s.ready = true
	local sends = 0
	b.Kind = ProfileApi.Kind
	local run = GoalsRun.new(rules, {
		api = b,
		now = function()
			return clock
		end,
		daySeconds = K.DaySeconds,
		sets = {},
		flightStats = {},
		playersAt = function()
			return {}
		end,
		isFriend = function()
			return false
		end,
		publish = function()
			sends += 1
		end,
		setWork = function() end,
		spawn = function(fn)
			fn()
		end,
		say = function() end,
	})
	local load = signals.loaded:Connect(function(p)
		run.load(p)
	end)
	local grants = signals.granted:Connect(run.granted)
	local stats = signals.stat:Connect(run.stat)
	local saves = ProfileSaves.new({
		states = { [player] = s },
		Rules = ProfileRules,
		R = R,
		StoreRetry = { save = StoreRetry.save },
		K = { SaveTries = 1, AutosaveEvery = 1, LeaveGrace = 1, LeaveTries = 1, LeaveGap = 1, LeaveRounds = 2 },
		key = function()
			return player.Name
		end,
		publish = function() end,
		landed = function(p, st)
			rt.loaded(p, st)
		end,
		world = {
			update = function(_, transform)
				db = transform(db)
			end,
			resume = function() end,
			delay = function() end,
			wait = function() end,
			warn = function(message)
				error(message)
			end,
		},
	})
	if sessionOnly then
		state.tonight.slots[N.Slot.Night].goals = { GoalMatch.newEntry(N.Tonight.Gift) }
		assert(ProfileRules.setSection(s.session, N.Section.Saved, original, R))
	end
	local ok, daily = ProfileRules.daily(s.session, clock, R)
	assert(ok, "grant accepted")
	rt.landed(player, daily)
	if sessionOnly then
		eq(sends, 1, "no store still publishes goals")
		eq(log.loaded, 0, "no authoritative load")
		local purchases = signals.purchased:Connect(function(p, _, currency, gift, id)
			run.purchased(p, currency, gift, id)
		end)
		rt.purchased(player, "item", ProfileApi.Currency.Moon, false)
		local function giftDone(): boolean
			return ProfileRules.section(s.session, N.Section.Saved, R)[N.Field.State].tonight.slots[N.Slot.Night].done
		end
		eq(giftDone(), false, "ordinary purchase is not a gift")
		eq(sends, 1, "ordinary purchase leaves goals unchanged")
		local item = Catalogue.Items.chopsticks_lacquer
		local recipient = ProfileRules.session("recipient", nil, false)
		assert(ProfileRules.fixed(s.session, { id = "funds", points = item.price, word = item.name }, R))
		local gave, _, _, held = ProfileRules.gift(s.session, recipient, item.id, player.Name, clock, R, false)
		assert(gave and not held, "session gift delivered")
		eq(ProfileRules.owns(recipient, item.id, R), true, "recipient owns it")
		rt.purchased(player, item.id, ProfileApi.Currency.Moon, true)
		eq(giftDone(), true, "confirmed session gift completes NIGHT")
		eq(sends, 2, "gift completion updates goals once")
		eq(ProfileRules.section(s.session, N.Section.Saved, R) ~= nil, true, "session progress")
		eq(loader.retry(player, s), false, "no background retries")
		purchases:Disconnect()
		load:Disconnect()
		grants:Disconnect()
		stats:Disconnect()
		run.leave(player)
		return
	end
	local ate, meal = ProfileRules.meal(s.session, { id = "one", seat = "seat", bites = K.Meal.MinBites }, clock, R)
	assert(ate, "meal accepted")
	rt.landed(player, meal)
	eq(sends, 0, "no section before authority")
	eq(ProfileRules.section(s.session, N.Section.Saved, R), nil, "no provisional section")
	if byRead then
		assert(loader.retry(player, s))
		rt.loaded(player, s)
	end
	if leaving then
		saves.leave(player, s)
	else
		assert(saves.flush(player, s))
		assert(saves.flush(player, s))
	end
	eq(loader.retry(player, s), false, "retry stops once loaded")
	eq(log.loaded, 1, "one authoritative load")
	eq(sends, 1, "one replay payload")
	local saved = ProfileRules.decode(db, R).sections[N.Section.Saved]
	eq(saved[N.Field.Hidden], true, "hidden")
	eq(saved[N.Field.Flight][N.Flight.FirstFlight], true, "flight")
	eq(saved[N.Field.State].milestones.paidSets[N.Set.All], true, "milestone")
	eq(saved[N.Field.State].milestones.nights, 1, "daily")
	eq(saved[N.Field.State].week.goals[mealsIndex].id, N.Week.Meals, "stable weekly meal position")
	eq(saved[N.Field.State].week.goals[mealsIndex].have, 2, "one interim meal")
	load:Disconnect()
	grants:Disconnect()
	stats:Disconnect()
	run.leave(player)
end
test("no store keeps session goals and purchases", function()
	recovery(false, false, true)
end)
test("failed load recovers by read", function()
	recovery(true, false)
end)
test("failed load recovers by write", function()
	recovery(false, false)
end)
test("leave save recovers and persists replay", function()
	recovery(false, true)
end)

test("the signal runs handlers in order, stops after Disconnect, and one that errors does not stop the rest", function()
	local sig = ProfileSignal.new(count) :: ProfileSignal.Signal<number>
	local seen: { string } = {}
	sig:Connect(function(n)
		table.insert(seen, "a" .. n)
	end)
	sig:Connect(function()
		error("boom")
	end)
	local c = sig:Connect(function(n)
		table.insert(seen, "c" .. n)
	end)
	sig:Fire(1)
	c:Disconnect()
	sig:Fire(2)
	eq(table.concat(seen, ","), "a1,c1,a2", "order and disconnect")
	eq(c.Connected, false, "connected flag")
	eq(warned, 2, "the failing handler was warned on each fire")
end)

test(
	"grantFixed: toast words, never multiplied, a repeat id counts once, granted fires with the final points",
	function()
		local player, s, b, _, log = rig(3, true)
		eq(b.grantFixed(player, "first_night", 40, "FIRST NIGHT"), true, "first")
		eq(b.grantFixed(player, "first_night", 40, "FIRST NIGHT"), false, "repeat")
		eq(ProfileRules.view(s.session, R).balance, 40, "balance once, unscaled")
		eq(log.toasts[1].word, "FIRST NIGHT", "word")
		eq(#log.granted, 1, "one grant")
		eq(log.granted[1].kind, "Fixed", "kind")
		eq(log.granted[1].points, 40, "points")
		eq(log.granted[1].id, "fixed:first_night", "id")
		eq(#log.warns, 0, "a repeat is quiet")
	end
)

test("grantPlay is multiplied: 5 at 1.5 is 8 in the toast, the grant and the balance", function()
	local player, s, b, _, log = rig(1.5, true)
	eq(b.grantPlay(player, "team", 5, "TEAM"), true, "granted")
	eq(log.toasts[1].points, 8, "toast")
	eq(log.granted[1].points, 8, "grant")
	eq(ProfileRules.view(s.session, R).balance, 8, "balance")
	eq(b.grantPlay(player, "team", 5, "TEAM"), false, "repeat")
end)

test("grantPlay quiet: the points land, count and fire granted (multiplied), with no toast", function()
	local player, s, b, _, log = rig(1.5, true)
	eq(b.grantPlay(player, "perfect", 5, "PERFECT", true), true, "granted")
	eq(log.quiet, true, "quiet reaches the server's grant")
	eq(#log.toasts, 0, "no toast")
	eq(#log.granted, 1, "granted fired")
	eq(log.granted[1].kind, "Play", "kind")
	eq(log.granted[1].points, 8, "grant points, multiplied")
	eq(ProfileRules.view(s.session, R).balance, 8, "balance")
	eq(log.saves, 1, "counted for the save")
	eq(b.grantPlay(player, "perfect", 5, "PERFECT", true), false, "a repeat id still counts once")
end)

test("grantPlay without quiet is unchanged: it toasts and passes quiet as nil", function()
	local player, _, b, _, log = rig(1, true)
	eq(b.grantPlay(player, "bite", 5, "BITE"), true, "granted")
	eq(log.quiet, nil, "no quiet")
	eq(#log.toasts, 1, "toast")
	eq(log.toasts[1].points, 5, "toast points")
	eq(b.grantFixed(player, "fx", 7, "FX"), true, "fixed")
	eq(log.quiet, nil, "fixed has no quiet")
	eq(#log.toasts, 2, "fixed toast")
end)

test("no loaded profile: false or nil with a warning, nothing fired", function()
	local player, _, b, _, log = rig(1, false)
	eq(b.grantFixed(player, "x", 5, "W"), false, "fixed")
	eq(b.grantPlay(player, "x", 5, "W"), false, "play")
	eq(b.grantTitle(player, "title_head_chef"), false, "title")
	eq(b.section(player, "q"), nil, "section")
	eq(b.setSection(player, "q", { a = 1 }), false, "setSection")
	eq(b.read(player), nil, "read")
	eq(#log.warns > 0, true, "warned")
	eq(#log.granted, 0, "nothing fired")
end)

test("a malformed grant warns once with its reason and gives false", function()
	local player, _, b, _, log = rig(1, true)
	eq(b.grantFixed(player, "x", 2.5, "W"), false, "fraction")
	eq(#log.warns, 1, "warned")
end)

test("sections: save, read a copy, same data is false, round trip through the profile", function()
	local player, s, b = rig(1, true)
	eq(b.setSection(player, "q", { n = 1 }), true, "saved")
	eq(b.setSection(player, "q", { n = 1 }), false, "same")
	eq(b.section(player, "q").n, 1, "read")
	local stored = ProfileRules.decode(ProfileRules.encode(ProfileRules.view(s.session, R), R), R)
	eq(stored.sections.q.n, 1, "stored")
end)

test("a section save publishes no grant (bookkeeping) but is saved", function()
	local player, _, b, _, log = rig(1, true)
	b.setSection(player, "q", { n = 1 })
	eq(#log.granted, 0, "no grant")
	eq(log.saves, 1, "saved")
end)

test("workRead matches an isolated full read and skips album, ownership and catalogue scans", function()
	local player, s, b, _, log, _, _, probe = rig(1, false)
	local other, reference, full = rig(1, false)
	probe.displayOnly = true
	eq(b.workRead(player), nil, "loading")
	eq(#log.warns, 1, "missing ready state warns")
	eq(probe.views, 0, "no loading merge")
	local role = WorkNames.Role.Bartender
	local function check(merges: number)
		local before = probe.views
		local actual = b.workRead(player)
		local expected = full.read(other)
		eq(probe.views - before, merges, "work merges")
		eq(actual.acceptingWork, expected.acceptingWork, "acceptance")
		eq(Sections.equal(actual.roles, expected.roles), true, "roles")
		eq(Sections.equal(actual.ranks, expected.ranks), true, "ranks")
		table.clear(actual.roles)
		table.clear(actual.ranks)
	end
	for _, state in { s, reference } do
		state.ready = true
		state.session = ProfileRules.session("loading", nil, false)
	end
	check(1)
	for _, state in { s, reference } do
		state.session.ledger.loaded = true
	end
	check(1)
	for _, state in { s, reference } do
		state.session.stored = ProfileRules.fresh()
		assert(ProfileRules.equip(state.session, Catalogue.Slots[1], nil, NOW, R))
	end
	check(0)
	check(0)
	for _, state in { s, reference } do
		assert(ProfileRules.record(state.session, ProfileApi.Kind.Receipt, { passes = { [role] = true } }))
	end
	check(1)
	for _, state in { s, reference } do
		assert(ProfileRules.record(state.session, ProfileApi.Kind.Shift, { shifts = { [role] = K.Ranks.Steps[2].At } }))
		state.leaving = true
	end
	check(1)
	for _, state in { s, reference } do
		ProfileRules.saved(state.session, ProfileRules.merge(state.session.stored, state.session.ledger, R), 2)
	end
	check(0)
end)

test("grantTitle gives an earned title once and read lists it; roles and ranks are the roles module's", function()
	local player, _, b = rig(1, true)
	eq(b.grantTitle(player, "title_head_chef"), true, "given")
	eq(b.grantTitle(player, "title_head_chef"), false, "again")
	local r = b.read(player)
	eq(table.find(r.titles, "title_head_chef") ~= nil, true, "listed")
	eq(table.concat(r.roles, ","), "Host,Server", "roles")
	eq(r.ranks.Host.rank, "NEW", "ranks come from the roles module")
	eq(r.nightsOut, 0, "nights out")
end)

test("bump: a known counter lands and fires stat, no MOON; an unknown stat or a bad delta is refused", function()
	local player, s, b, _, log = rig(1, true)
	eq(b.bump(player, "toasts", 2), true, "known counter")
	eq(ProfileRules.view(s.session, R).stats.toasts, 2, "counted")
	eq(ProfileRules.view(s.session, R).balance, 0, "no MOON")
	eq(log.stat[1].name, "toasts", "stat name fired")
	eq(log.stat[1].n, 2, "stat delta fired")
	eq(b.bump(player, "balance", 1), false, "unknown stat")
	eq(b.bump(player, "toasts", 0), false, "zero")
	eq(b.bump(player, "toasts", -1), false, "negative")
	eq(b.bump(player, "toasts", 1.5), false, "fraction")
	eq(ProfileRules.view(s.session, R).stats.toasts, 2, "refusals counted nothing")
	eq(#log.warns, 4, "each refusal warned")
	local gone, _, gb = rig(1, false)
	eq(gb.bump(gone, "toasts", 1), false, "no profile")
end)

test("bump: HEADLINER is earned at the Catalogue's greatSets count, not before", function()
	local player, s, b = rig(1, true)
	local rule = assert(Catalogue.Items.title_headliner.earn, "HEADLINER has no earn rule")
	eq(b.bump(player, rule.stat, rule.at - 1), true, "one short")
	eq(ProfileRules.view(s.session, R).owned.title_headliner, nil, "not yet")
	eq(b.bump(player, rule.stat, 1), true, "the last")
	eq(ProfileRules.view(s.session, R).owned.title_headliner, true, "earned")
end)

test("read: nightsOut counts, album lists the star ids sorted", function()
	local player, s, b = rig(1, true)
	ProfileRules.daily(s.session, NOW, R)
	ProfileRules.card(s.session, "star_a", NOW, R)
	local r = b.read(player)
	eq(r.nightsOut, 1, "nightsOut")
	eq(table.concat(r.album, ","), "star_a", "album")
end)

test(
	"ProfileGrant: a Meal's tableKey, a Toast's count, a Visit's area, a Shift's role, a Celeb's and Card's star",
	function()
		local player, s, b, _, log = rig(1, true)
		ProfileRules.setFactor(s.session, nil)
		local _ = b
		local meal = grantOf(
			select(
				2,
				ProfileRules.meal(s.session, { id = "t1:1:100", seat = "t1", bites = 5, start = NOW - 600 }, NOW, R)
			)
		)
		eq(meal.kind, "Meal", "meal kind")
		eq(meal.tableKey, "t1", "table key")
		eq(meal.points, 20, "points")
		local toast = grantOf(select(2, ProfileRules.toast(s.session, { meal = nil, atTable = 4 }, NOW, R)))
		eq(toast.count, 4, "people")
		eq(grantOf(select(2, ProfileRules.visit(s.session, "Umbra", NOW, R))).area, "Umbra", "area")
		eq(grantOf(select(2, ProfileRules.celeb(s.session, "star_a", "j", 1, NOW, R))).star, "star_a", "celeb star")
		eq(grantOf(select(2, ProfileRules.card(s.session, "star_a", NOW, R))).star, "star_a", "card star")
		ProfileRules.clockIn(s.session, "Server", NOW - 3600)
		for _ = 1, 3 do
			ProfileRules.job(s.session, {}, NOW, R)
		end
		eq(grantOf(select(2, ProfileRules.clockOut(s.session, NOW, R))).role, "Server", "role")
		eq(ProfileGrant.of({ id = "x", stats = { meals = 1 } }), nil, "a stat-only entry is no grant")
		eq(ProfileGrant.of({ id = "x", kind = "Receipt" }), nil, "bookkeeping")
		eq(grantOf({ id = "x", kind = "Gifted", item = "i" }).kind, "GiftReceived", "gift received")
		local _ = player
		local _ = log
	end
)

test("landed fires granted and a stat signal per counter; Enter has points 0 and the area", function()
	local player, s, _, rt, log = rig(1, true)
	local _, e = ProfileRules.meal(s.session, { id = "t1:1:100", seat = "t1", bites = 5, start = NOW - 600 }, NOW, R)
	rt.landed(player, e)
	eq(log.stat[1].name, "meals", "stat name")
	eq(log.stat[1].n, 1, "delta")
	rt.enter(player, s, "Umbra")
	rt.enter(player, s, "Umbra")
	local enter = log.granted[#log.granted]
	eq(enter.kind, "Enter", "kind")
	eq(enter.points, 0, "points")
	eq(enter.area, "Umbra", "area")
	eq(enter.id ~= log.granted[#log.granted - 1].id, true, "each entry its own id")
end)

test("order fires granted with an Order grant: points 0, the table, an id of its own, no stat", function()
	local player, s, _, rt, log = rig(1, true)
	rt.order(player, s, "t7")
	rt.order(player, s, "t7")
	local g = log.granted[1]
	eq(g.kind, "Order", "kind")
	eq(g.points, 0, "points")
	eq(g.tableKey, "t7", "table")
	eq(g.id ~= log.granted[2].id, true, "each order its own id")
	eq(#log.stat, 0, "no stat")
end)

test("purchased and the store's events: Robux item for the buyer, gift for the buyer, pack", function()
	local player, s, _, rt, log = rig(1, true)
	rt.purchased(player, "obsidian_chopsticks", "Moon", false)
	eq(log.purchased[1].currency, "Moon", "currency")
	rt.storeItem(player, s, "aurora_scarf", false, nil, "self")
	eq(log.granted[1].kind, "Premium", "premium")
	eq(log.purchased[2].currency, "Robux", "robux")
	local buyer: any = { Name = "b" }
	rt.storeItem(player, s, "neon_fan", true, buyer, "gift")
	eq(log.granted[2].kind, "GiftReceived", "gift received")
	eq(log.purchased[3].gift, true, "gift flag")
	rt.storeMoon(player, s, 500, "Moon500", "pack")
	eq(log.granted[3].kind, "Pack", "pack")
	eq(log.granted[3].points, 500, "pack points")
	eq(log.purchased[4].item, "Moon500", "pack key")
	eq(log.purchased[4].source.token, "pack", "pack receipt")
	rt.storeItem(player, s, "neon_fan", true, buyer, "gift")
	eq(log.purchased[5].source.token, log.purchased[3].source.token, "stable gift receipt")
	eq(log.purchased[5].id, nil, "legacy purchase acknowledgment unchanged")
	eq(log.purchased[5].source.token, "gift", "gift receipt")
end)

test(
	"loaded fires once per state, however often the server announces it (a double fire would double a listener's work)",
	function()
		local player, s, _, rt, log = rig(1, true)
		rt.loaded(player, s)
		rt.loaded(player, s)
		eq(log.loaded, 1, "fired once")
	end
)

test(
	"loaded fires again for a new session's state (a repeat of the guard across sessions would silence a rejoin)",
	function()
		local player, s, _, rt, log = rig(1, true)
		local other = ProfileState.new(ProfileRules.session("sid2", ProfileRules.decode({}, R), true))
		rt.loaded(player, s)
		rt.loaded(player, other)
		eq(log.loaded, 2, "once per state")
	end
)

test("read: meals is the saved meals-eaten stat (0 before a meal, then each counted meal)", function()
	local player, s, b, rt = rig(1, true)
	eq(b.read(player).meals, 0, "none yet")
	local _, e = ProfileRules.meal(s.session, { id = "t1:1:100", seat = "t1", bites = 5, start = NOW - 600 }, NOW, R)
	rt.landed(player, e)
	eq(b.read(player).meals, 1, "one meal")
end)

test(
	"read: umbraFound is false until UMBRA is found, then true (a goal offered before would be unreachable)",
	function()
		local player, s, b, rt = rig(1, true)
		eq(b.read(player).umbraFound, false, "not found yet")
		local _, e = ProfileRules.umbra(s.session, NOW, R)
		rt.landed(player, e)
		eq(b.read(player).umbraFound, true, "found")
	end
)

test("read: owns is ownership as of the read (stored or earned), never a VIP pass's use, false for a bad id", function()
	local player, s, b = rig(1, true)
	local stored = ProfileRules.decode({ owned = { obsidian_chopsticks = true } }, R)
	stored.passes[STORE.VipPass] = true
	s.session.stored = stored
	local before = b.read(player)
	eq(before.owns("obsidian_chopsticks"), true, "stored as owned")
	eq(before.owns("chopsticks_lacquer"), false, "not owned")
	eq(ProfileRules.usable(ProfileRules.view(s.session, R), "gold_moon_chopsticks", false, R), true, "VIP usable")
	eq(before.owns("gold_moon_chopsticks"), false, "usable through the pass is not owned")
	eq(before.owns((nil :: any) :: string), false, "a non-string id")
	eq(b.grantTitle(player, "title_head_chef"), true, "earned this session")
	eq(before.owns("title_head_chef"), false, "an earlier read keeps its moment")
	eq(b.read(player).owns("title_head_chef"), true, "a later read sees the session's grant")
end)

test("rolesOf lists distinct roles in the roster's order", function()
	eq(
		table.concat(ProfileApiRuntime.rolesOf({ { role = "Host" }, { role = "Server" }, { role = "Host" } }), ","),
		"Host,Server",
		"roles"
	)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
