--!strict
-- Offline tests for the retention runtime (ServerScriptService/DalbitGoals: GoalsSignals, GoalsRun, GoalsFriends,
-- GoalsText, GoalsRequests, GoalsContext) with a stand-in ProfileApi. Expected numbers come from GoalsConfig.
-- Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ProfileApi = require("../../DalbitProfile/ProfileApi")
local GoalsContext = require("../GoalsContext")
local GoalsDance = require("../GoalsDance")
local GoalsFriends = require("../GoalsFriends")
local GoalsRequests = require("../GoalsRequests")
local GoalsRun = require("../GoalsRun")
local GoalsSignals = require("../GoalsSignals")
local GoalsText = require("../GoalsText")
local GoalsTypes = require("../GoalsTypes")

local rules: GoalsTypes.Rules = {
	GoalRules = require("../../../ReplicatedStorage/DalbitGoals/GoalRules"),
	FirstNightRules = require("../../../ReplicatedStorage/DalbitGoals/FirstNightRules"),
	MilestoneRules = require("../../../ReplicatedStorage/DalbitGoals/MilestoneRules"),
	FlightRules = require("../../../ReplicatedStorage/DalbitGoals/FlightRules"),
	Config = require("../../../ReplicatedStorage/DalbitGoals/GoalsConfig"),
	Names = require("../../../ReplicatedStorage/DalbitGoals/GoalsNames"),
}
local C, N = rules.Config, rules.Names
local G = N.Grant
-- stand-in stat spellings, keyed as Kit.Profile.SkyCounters is (the runtime is passed the table, never a spelling)
local FLIGHT_STATS: { [string]: string } = {
	[N.Flight.FirstFlight] = "statA",
	[N.Flight.RooftopLanding] = "statB",
	[N.Flight.CarriedFive] = "statC",
}

local passed, failed = 0, 0
local function expect(cond: any, what: string?)
	if not cond then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local identity: { [string]: string } = {}
local spellings: { [string]: string } = N.Grant
for _, spelling in spellings do
	identity[spelling] = spelling
end
identity.Fixed = "Fixed"

-- ---------------------------------------------------------------- the stand-ins
local DAY = 86400
local NOW = (4 + 5000 * 7) * DAY + 3600
local celeb: GoalsContext.Celeb = {
	Stars = { a = {}, b = {}, c = {}, d = {} },
	Groups = { [C.SetGroups[N.Set.Unbroken]] = { members = { "a", "b" } } },
}
local sets = GoalsContext.sets(rules, celeb)

type Env = {
	run: GoalsRun.Run,
	reads: number,
	writes: number,
	reject: boolean?,
	failPublish: boolean?,
	failHint: boolean?,
	paid: { { kind: string, id: string, points: number, word: string } },
	sections: { [string]: { [string]: any } },
	view: GoalsTypes.View,
	now: number,
	published: { GoalsTypes.Payload },
	work: { string },
	workIds: { { id: string? } },
	said: { string },
	at: { Player },
	friends: { [string]: boolean | string },
}

local function newEnv(meals: number, roles: { string }?): Env
	local kinds = table.clone(identity)
	local env: Env = {
		run = nil :: any,
		now = NOW,
		reads = 0,
		writes = 0,
		paid = {},
		sections = {},
		view = {
			nightsOut = 0,
			meals = meals,
			album = {},
			roles = roles or {},
			umbraFound = false,
			ranks = {},
		},
		published = {},
		work = {},
		workIds = {},
		said = {},
		at = {},
		friends = {},
	}
	local api: GoalsTypes.Api = {
		Kind = kinds,
		grantFixed = function(_, id, points, word)
			table.insert(env.paid, { kind = "fixed", id = id, points = points, word = word })
			return true
		end,
		grantPlay = function(_, id, points, word)
			table.insert(env.paid, { kind = "play", id = id, points = points, word = word })
			return true
		end,
		section = function(_, name)
			return env.sections[name]
		end,
		setSection = function(_, name, data)
			env.writes += 1
			if env.reject ~= true then
				env.sections[name] = data
			end
		end,
		read = function(_)
			env.reads += 1
			return env.view
		end,
	}
	env.run = GoalsRun.new(rules, {
		api = api,
		now = function()
			return env.now
		end,
		daySeconds = DAY,
		sets = sets,
		flightStats = FLIGHT_STATS,
		playersAt = function(_)
			return env.at
		end,
		isFriend = function(_, other)
			local answer = env.friends[tostring(other.UserId)]
			if answer == "error" then
				error("IsFriendsWithAsync failed")
			end
			return answer == true
		end,
		publish = function(_, payload)
			assert(env.failPublish ~= true, "publish failed")
			table.insert(env.published, payload)
		end,
		setWork = function(_, text, id)
			assert(env.failHint ~= true, "hint failed")
			table.insert(env.work, text)
			table.insert(env.workIds, { id = id })
		end,
		spawn = function(fn)
			fn()
		end,
		say = function(reason, _)
			table.insert(env.said, reason)
		end,
	})
	return env
end

local me = (({ UserId = 7 }) :: any) :: Player -- a stand-in: the runtime reads only the UserId
local pal = (({ UserId = 8 }) :: any) :: Player
test("a delayed rated set cannot rewind the new week in snapshot mode", function()
	local env = newEnv(1, { N.Role.Dj })
	env.now = math.floor(NOW / DAY) * DAY + 2
	env.run.load(me)
	env.run.granted(me, { kind = G.Shift, role = N.Role.Dj, id = "shift", points = 0 })
	env.run.setRated(me, { token = "outgoing", at = env.now - 4 })
	local state: GoalsTypes.State = env.sections[N.Section.Saved][N.Field.State]
	for _, row in state.week.goals do
		if row.id == N.Week.Shifts then
			expect(row.have == 1, "current shift progress")
			return
		end
	end
	error("missing shifts row")
end)

local function meal(id: string, tableKey: string?): GoalsTypes.Grant
	return { kind = G.Meal, points = 20, id = id, tableKey = tableKey }
end
local function paidIds(env: Env, kind: string): { string }
	local out = {}
	for _, p in env.paid do
		if p.kind == kind then
			table.insert(out, p.id)
		end
	end
	return out
end

-- ---------------------------------------------------------------- the signals
test("signals: each mapped grant kind is one event of delta 1 whatever its points", function()
	local e =
		GoalsSignals.eventOfGrant(rules, identity, { kind = G.Enter, points = 0, id = "x", area = N.Area.Eclipse })
	expect(e ~= nil and e.kind == N.Kind.Enter and e.delta == 1 and e.area == N.Area.Eclipse, "an Enter is one event")
	local t = GoalsSignals.eventOfGrant(rules, identity, { kind = G.Toast, points = 5, id = "x", count = 3 })
	expect(t ~= nil and t.kind == N.Kind.Toast and t.count == 3, "a Toast carries its people")
	local s = GoalsSignals.eventOfGrant(rules, identity, { kind = G.Shift, points = 50, id = "x", role = N.Role.Cook })
	expect(s ~= nil and s.role == N.Role.Cook, "a Shift carries its role")
end)
test("signals: Fixed, Daily and unknown kinds make no event (our own grants never feed back)", function()
	expect(GoalsSignals.eventOfGrant(rules, identity, { kind = "Fixed", points = 20, id = "x" }) == nil, "Fixed")
	expect(GoalsSignals.eventOfGrant(rules, identity, { kind = G.Daily, points = 10, id = "x" }) == nil, "Daily")
	expect(GoalsSignals.eventOfGrant(rules, identity, { kind = "Nonsense", points = 1, id = "x" }) == nil, "unknown")
end)
test("signals: stat and purchase events carry their fields; bad ones make none", function()
	local s = GoalsSignals.eventOfStat(rules, N.Stat.PhotoTaken, 1)
	expect(s ~= nil and s.kind == N.Kind.Stat and s.stat == N.Stat.PhotoTaken, "a stat")
	expect(GoalsSignals.eventOfStat(rules, N.Stat.PhotoTaken, 0) == nil, "no delta")
	local p = GoalsSignals.eventOfPurchase(rules, N.Currency.Moon, true)
	expect(p ~= nil and p.kind == N.Kind.Purchase and p.gift == true and p.currency == N.Currency.Moon, "a purchase")
	expect(GoalsSignals.eventOfPurchase(rules, "Gold", false) == nil, "an unknown currency")
end)
test("signals: kindsMissing names a Kind table that lacks a spelling", function()
	local all: { [string]: string } = {}
	for _, v in spellings do
		all[v] = v
	end
	expect(#GoalsSignals.kindsMissing(rules, all) == 0, "complete")
	all[G.Rank] = nil
	expect(GoalsSignals.kindsMissing(rules, all)[1] == G.Rank, "Rank missing")
end)

-- ---------------------------------------------------------------- the run
test("unchanged JOB and Enter grants still read and save without disturbing a SWAP review", function()
	local env = newEnv(3)
	env.run.load(me)
	expect(#env.work == 1 and env.work[1] == "" and env.workIds[1].id == nil, "initial empty hint")
	local function batch(id: string)
		env.run.granted(me, { kind = G.Job, points = 0, id = "job" .. id, role = N.Role.Host })
		env.run.granted(me, { kind = G.Enter, points = 0, id = "enter" .. id, area = N.Area.Eclipse })
	end
	batch("first")
	local before = #env.published
	local reads, writes, paid = env.reads, env.writes, #env.paid
	for i = 1, 10 do
		batch(tostring(i))
	end
	expect(env.reads == reads + 20 and env.writes == writes + 20, "private processing retained")
	expect(#env.published == before and #env.work == 1 and #env.paid == paid, "no redundant delivery or reward")
	print(
		"unchanged batch reads/writes/views/hints",
		env.reads - reads,
		env.writes - writes,
		#env.published - before,
		#env.work - 1
	)
	reads, writes = env.reads, env.writes
	env.run.granted(me, meal("mixed", nil))
	batch("last")
	expect(env.reads == reads + 3 and env.writes == writes + 3, "mixed batch processed")
	expect(#env.published == before + 1 and #env.work == 1, "one changed row, unchanged hint")
	env.run.leave(me)
	expect(env.run.load(me) and #env.published == before + 2 and #env.work == 2, "reload resends both")
	env.view.sessionId = "another"
	batch("new")
	expect(#env.published == before + 3 and #env.work == 3, "new session resets delivery history")
end)

test("private flight and purchase updates retry independently of the public rows", function()
	local env = newEnv(3)
	env.run.load(me)
	env.reject = true
	env.run.purchased(me, N.Currency.Moon, false, "payment")
	expect(env.sections[N.Section.Saved][N.Field.Purchases] == nil, "rejected write")
	env.reject = false
	env.run.stat(me, FLIGHT_STATS[N.Flight.FirstFlight], 1)
	local saved = env.sections[N.Section.Saved]
	expect(saved[N.Field.Purchases].payment and saved[N.Field.Flight][N.Flight.FirstFlight], "private changes saved")
	expect(#env.paid == 1 and env.writes == 3 and #env.published == 1 and #env.work == 1, "only flight pays")
end)

test("failed deliveries retry only the missing output, with snapshots isolated from recipients", function()
	local env = newEnv(3)
	env.failPublish = true
	expect(not pcall(env.run.load, me), "failed initial payload")
	env.failPublish = false
	env.failHint = true
	expect(not pcall(env.run.load, me), "failed hint")
	expect(#env.published == 1 and #env.work == 0, "only payload delivered")
	env.published[1].view.day += 1
	env.failHint = false
	expect(env.run.load(me), "retry load")
	expect(#env.published == 1 and #env.work == 1, "only hint retried")
end)

test("run: a new player starts FIRST NIGHT; their first meal pays its step with grantFixed", function()
	local env = newEnv(0)
	expect(env.run.load(me), "loads")
	expect(#env.published == 1, "one initial payload")
	local section = env.sections[N.Section.Saved]
	expect(section ~= nil and (section[N.Field.State] :: any).first ~= nil, "FIRST NIGHT started")
	env.run.granted(me, meal("m1", nil))
	local ids = paidIds(env, "fixed")
	expect(table.find(ids, string.format(N.RewardId.First, N.First.Meal)) ~= nil, "the EAT A MEAL step paid")
	expect(env.published[#env.published].pill ~= "", "the pill shows")
end)
test("run: a player with meals or a section never starts FIRST NIGHT", function()
	local env = newEnv(3)
	env.run.load(me)
	expect((env.sections[N.Section.Saved][N.Field.State] :: any).first == nil, "no FIRST NIGHT with meals")
end)
test("run: a goal done pays once, as grantFixed with the GoalsConfig points", function()
	local env = newEnv(3)
	env.run.load(me)
	local state = (env.sections[N.Section.Saved][N.Field.State] :: any) :: GoalsTypes.State
	local week = state.week.goals[1]
	for n = 1, 10 do
		env.run.granted(me, meal("m" .. tostring(n), nil))
		env.run.stat(me, N.Stat.PerfectPieces, 6)
	end
	local seen: { [string]: number } = {}
	for _, id in paidIds(env, "fixed") do
		seen[id] = (seen[id] or 0) + 1
		expect(seen[id] == 1, "a reward id is paid once: " .. id)
	end
	expect(#paidIds(env, "play") == 0, "no goal is a play grant")
	expect(week ~= nil, "a week goal drawn")
end)
test("run: a grant before load loads first and counts; a missing view defers progress", function()
	local env = newEnv(3)
	local real = env.view
	env.view = nil :: any
	env.run.granted(me, meal("m1", nil))
	env.run.granted(me, meal("m2", nil))
	expect(#env.said == 2 and env.said[1] == GoalsRun.reasons.NoView, "said")
	env.view = real
	env.run.granted(me, meal("m3", nil))
	expect(env.sections[N.Section.Saved] ~= nil, "now loaded")
end)
test("buffered meals retain the original day and grant identity across midnight", function()
	local env = newEnv(3)
	env.run.load(me)
	local section = env.sections[N.Section.Saved]
	local state = section[N.Field.State]
	local goal = rules.Names.Tonight.Meals
	state.tonight.slots[N.Slot.Table] =
		{ goals = { { id = goal, have = 0, done = false } }, done = false, swapped = false }
	local mealsIndex = 0
	for index, row in state.week.goals do
		if row.id == N.Week.Meals then
			mealsIndex = index
		end
	end
	expect(mealsIndex > 0, "weekly meal draw")
	local day = state.tonight.day
	env.run.leave(me)
	env.view.authoritative = false
	env.run.granted(me, meal("before", nil))
	env.run.granted(me, meal("before", nil))
	env.now += DAY
	env.run.granted(me, meal("after", nil))
	env.view.authoritative = true
	env.run.load(me)
	local saved = env.sections[N.Section.Saved][N.Field.State]
	expect(saved.tonight.day == day + 1, "new day")
	expect(saved.week.goals[mealsIndex].have == 2, "each distinct meal once")
	expect(
		table.find(paidIds(env, "fixed"), string.format(N.RewardId.Slot, day, N.Slot.Table)) == nil,
		"no duplicate yesterday"
	)
end)
test("a settled purchase id survives leave and suppresses duplicate credit", function()
	local env = newEnv(0)
	env.run.purchased(me, N.Currency.Moon, true, "paid")
	local before = #env.paid
	expect(before > 0, "first purchase paid")
	env.run.leave(me)
	env.run.purchased(me, N.Currency.Moon, true, "paid")
	expect(#env.paid == before, "same payment")
	expect(env.sections[N.Section.Saved][N.Field.Purchases].paid == true, "acknowledged")
end)
test("leaving during a total outage drops pending signals without a section", function()
	local env = newEnv(0)
	env.view.authoritative = false
	env.run.granted(me, meal("outage", nil))
	env.run.leave(me)
	expect(next(env.sections) == nil, "no unknown data overwritten")
	env.view.authoritative = true
	env.run.load(me)
	expect(#env.paid == 0, "old meal not replayed on rejoin")
end)
test("run: NIGHTS OUT pays from the profile's absolute count on a Daily", function()
	local env = newEnv(3)
	env.run.load(me)
	env.view.nightsOut = C.Nights[1].nights
	env.run.granted(me, { kind = G.Daily, points = 10, id = "daily:1" })
	expect(
		table.find(paidIds(env, "fixed"), string.format(N.RewardId.Nights, C.Nights[1].nights)) ~= nil,
		"milestone paid"
	)
end)
test("run: a set pays when the signal's card completes it before the album holds it", function()
	local env = newEnv(3)
	env.view.album = { "a" }
	env.run.load(me)
	env.run.granted(me, { kind = G.Card, points = 0, id = "c1", item = "b" })
	expect(table.find(paidIds(env, "fixed"), string.format(N.RewardId.Set, N.Set.Unbroken)) ~= nil, "set paid")
end)

-- ---------------------------------------------------------------- WITH FRIENDS
local function friendsPaid(env: Env): number
	return #paidIds(env, "play")
end
test("friends: a friend at the table pays WITH FRIENDS once a meal, as a play grant", function()
	local env = newEnv(3)
	env.at = { me, pal }
	env.friends["8"] = true
	env.run.granted(me, meal("m1", "T1"))
	env.run.granted(me, meal("m1", "T1"))
	expect(friendsPaid(env) == 1, "once for the meal")
	local p = paidIds(env, "play")[1]
	expect(p == string.format(C.Friends.Id, "m1"), "its id")
	env.run.granted(me, meal("m2", "T1"))
	expect(friendsPaid(env) == 2, "a second meal pays again")
end)
test("friends: nobody else at the table, or no friend, pays nothing", function()
	local env = newEnv(3)
	env.at = { me }
	env.run.granted(me, meal("m1", "T1"))
	env.at = { me, pal }
	env.friends["8"] = false
	env.run.granted(me, meal("m2", "T1"))
	expect(friendsPaid(env) == 0, "nothing")
end)
test("friends: a meal with no table key asks nobody", function()
	local env = newEnv(3)
	env.at = { me, pal }
	env.friends["8"] = true
	env.run.granted(me, meal("m1", nil))
	expect(friendsPaid(env) == 0, "nothing")
end)
test("friends: a failed check pays nothing and is said once", function()
	local env = newEnv(3)
	env.at = { me, pal }
	env.friends["8"] = "error"
	env.run.granted(me, meal("m1", "T1"))
	expect(friendsPaid(env) == 0, "nothing")
	expect(table.find(env.said, GoalsFriends.reasons.Check) ~= nil, "said")
	local said: { string } = {}
	local yes = GoalsFriends.anyFriend({ 1, 2 }, function(x: number): boolean
		if x == 1 then
			error("boom")
		end
		return true
	end, function(reason)
		table.insert(said, reason)
	end)
	expect(yes and #said == 1, "a later yes still counts")
end)

type Pal = { UserId: number }
test("friends: a check for a pair whose ask is out waits for it and shares the answer (real FriendCache)", function()
	local FriendCache = require("../../../../npc/FriendCache")
	local cache = FriendCache.new()
	local asked = 0
	local release: thread? = nil
	local check = GoalsFriends.checker(cache, FriendCache, {
		ask = function(_a: Pal, _b: Pal): boolean
			asked += 1
			release = coroutine.running()
			return coroutine.yield() == true
		end,
		idOf = function(who: Pal): number
			return who.UserId
		end,
		now = function()
			return 0
		end,
		retry = 30,
	})
	local first: boolean? = nil
	local second: boolean? = nil
	local t1 = coroutine.create(function()
		first = check({ UserId = 7 }, { UserId = 8 })
	end)
	local t2 = coroutine.create(function()
		second = check({ UserId = 8 }, { UserId = 7 })
	end)
	coroutine.resume(t1)
	coroutine.resume(t2)
	expect(first == nil and second == nil, "both wait on the one ask")
	coroutine.resume(release :: thread, true)
	expect(first == true and second == true and asked == 1, "one ask, both answered yes")
	expect(check({ UserId = 7 }, { UserId = 8 }), "then the cache answers")
end)
test("friends: a failed ask answers no to the waiter and raises to the asker only", function()
	local FriendCache = require("../../../../npc/FriendCache")
	local cache = FriendCache.new()
	local check = GoalsFriends.checker(cache, FriendCache, {
		ask = function(_a: Pal, _b: Pal): boolean
			error("down")
		end,
		idOf = function(who: Pal): number
			return who.UserId
		end,
		now = function()
			return 0
		end,
		retry = 30,
	})
	expect(not pcall(check, { UserId = 1 }, { UserId = 2 }), "the asker raises")
	expect(check({ UserId = 1 }, { UserId = 2 }) == false, "a later check reads no inside the retry gap")
end)
test("run: a profile view without a meals count starts no FIRST NIGHT and says so once", function()
	local env = newEnv(0);
	(env.view :: any).meals = nil
	env.run.load(me)
	expect((env.sections[N.Section.Saved][N.Field.State] :: any).first == nil, "no FIRST NIGHT")
	expect(table.find(env.said, GoalsRun.reasons.Meals) ~= nil, "said")
end)

-- ---------------------------------------------------------------- requests, work text, context
local function admit(action: unknown, slot: unknown, allow: boolean?): (string?, string?, { string })
	local said: { string } = {}
	local a, s, day = GoalsRequests.admit(rules, action, slot, rules.GoalRules.dayKey(NOW, DAY), function(_)
		return allow ~= false
	end, function(reason)
		table.insert(said, reason)
	end)
	if a == N.Action.Swap then
		expect(day == rules.GoalRules.dayKey(NOW, DAY), "admitted the displayed day")
	else
		expect(day == nil, "no day for other actions")
	end
	return a, s, said
end
test("requests: a valid SWAP and HIDE pass; HIDE drops its slot", function()
	local a, s = admit(N.Action.Swap, C.SlotOrder[1])
	expect(a == N.Action.Swap and s == C.SlotOrder[1], "swap")
	local h, hs = admit(N.Action.Hide, "junk")
	expect(h == N.Action.Hide and hs == nil, "hide")
end)
test("requests: bad types, actions and slots are dropped and said, before the limiter", function()
	local reached = false
	local said: { string } = {}
	local bads: { { any } } = {
		{ 5, nil },
		{ "Rob", nil },
		{ N.Action.Swap, nil },
		{ N.Action.Swap, "Nope" },
		{ N.Action.Swap, 3 },
		{ N.Action.Swap, N.Slot.Night },
		{ N.Action.Swap, N.Slot.Night, "today" },
		{ N.Action.Swap, N.Slot.Night, -1 },
		{ N.Action.Swap, N.Slot.Night, 0.5 },
	}
	for _, bad in bads do
		local a = GoalsRequests.admit(rules, bad[1], bad[2], bad[3], function(_)
			reached = true
			return true
		end, function(reason)
			table.insert(said, reason)
		end)
		expect(a == nil, "dropped")
	end
	expect(not reached and #said == #bads, "never reaches the limiter")
end)
test("requests: a limited request is dropped", function()
	local a, _, said = admit(N.Action.Hide, nil, false)
	expect(a == nil and said[1] == GoalsRequests.Dropped.Limited, "limited")
	local gaps = GoalsRequests.gaps(rules)
	expect(gaps[N.Action.Swap] == C.Request.Gap and gaps[N.Action.Hide] == C.Request.Gap, "gaps")
end)
test("run: HIDE is saved and hides the pill; SWAP redraws once", function()
	local env = newEnv(0)
	env.run.load(me)
	env.run.request(me, N.Action.Hide, nil)
	expect(env.sections[N.Section.Saved][N.Field.Hidden] == true, "saved")
	expect(env.published[#env.published].pill == "", "pill hidden")
	env.run.request(me, N.Action.Swap, N.Slot.Night, env.published[1].view.day)
	env.run.request(me, N.Action.Swap, N.Slot.Night, env.published[1].view.day)
	expect(table.find(env.said, GoalsRun.reasons.Swap) ~= nil, "the second swap refused and said")
end)
test("run: stale SWAP refreshes the draw and preserves today's allowance even on replay", function()
	local env = newEnv(0)
	env.run.load(me)
	local yesterday = env.published[1].view.day
	env.now += DAY
	env.run.request(me, N.Action.Swap, N.Slot.Night, yesterday)
	local today = env.published[#env.published].view.day
	expect(today == yesterday + 1, "published today's draw")
	local state: GoalsTypes.State = env.sections[N.Section.Saved][N.Field.State]
	local slot = state.tonight.slots[N.Slot.Night]
	expect(not slot.swapped, "first draw still available")
	local before = #env.published
	env.run.request(me, N.Action.Swap, N.Slot.Night, yesterday)
	expect(not slot.swapped and #env.published == before + 1, "late request refreshes again without spending")
	env.run.request(me, N.Action.Swap, N.Slot.Night, today)
	expect(slot.swapped, "current draw can swap")
end)
test("run: leaving drops the state; a later signal loads again from the section", function()
	local env = newEnv(0)
	env.run.load(me)
	env.run.leave(me)
	local before = #env.published
	env.run.granted(me, meal("m1", nil))
	expect(#env.published > before, "reloaded")
	expect((env.sections[N.Section.Saved][N.Field.State] :: any).first ~= nil, "FIRST NIGHT kept through the section")
end)
test("work text: the open work goal reads words, have and need; done or none reads empty", function()
	local env = newEnv(3, { N.Role.Server })
	env.run.load(me)
	local state = (env.sections[N.Section.Saved][N.Field.State] :: any) :: GoalsTypes.State
	local slot = state.tonight.slots[N.Slot.Work]
	expect(slot ~= nil, "a work goal drawn for a server")
	local def = C.Tonight[slot.goals[1].id]
	expect(GoalsText.work(rules, state) == string.format(C.Words.WorkText, def.words, 0, def.need), "text")
	local _, openId = GoalsText.work(rules, state)
	expect(openId == slot.goals[1].id, "id of the open work goal")
	slot.done = true
	local doneText, doneId = GoalsText.work(rules, state)
	expect(doneText == "" and doneId == nil, "done")
	slot.done = false
	state.tonight.slots[N.Slot.Work] = nil
	local noneText, noneId = GoalsText.work(rules, state)
	expect(noneText == "" and noneId == nil, "none")
	expect(#env.work >= 1, "published through setWork")
end)
test("pill text: steps done over total and the next step's words", function()
	local env = newEnv(0)
	env.run.load(me)
	local state = (env.sections[N.Section.Saved][N.Field.State] :: any) :: GoalsTypes.State
	expect(
		GoalsText.pill(rules, state, false)
			== string.format(C.Words.Pill, C.Words.First, 0, #C.FirstOrder, C.First[C.FirstOrder[1]].words),
		"first step"
	)
	expect(GoalsText.pill(rules, state, true) == "", "hidden")
end)
test("context: next rank is the nearest role's next name; empty ranks give none; a missing card shows", function()
	local view: GoalsTypes.View = {
		nightsOut = 0,
		meals = 1,
		album = { "a" },
		roles = {},
		umbraFound = true,
		ranks = {
			[N.Role.Cook] = { shifts = 2, rank = N.Rank.New, nextAt = 5, nextName = N.Rank.Crew },
			[N.Role.Host] = { shifts = 3, rank = N.Rank.New, nextAt = 5, nextName = N.Rank.Crew },
			[N.Role.Pass] = { shifts = 30, rank = N.Rank.Lead, nextAt = nil },
		},
	}
	local ctx = GoalsContext.build(rules, view, 7, NOW, 86400, sets)
	expect(ctx.nextRank == N.Rank.Crew and ctx.shiftsToRank == 2, "nearest")
	expect(ctx.missingCard and ctx.seed == 7, "missing card and seed")
	view.ranks = {}
	expect(GoalsContext.build(rules, view, 7, NOW, 86400, sets).nextRank == nil, "none")
end)

test("run: a seated delivery pays FEED and the last-slot bonus once to the worker", function()
	local env = newEnv(3, { N.Role.Server })
	env.run.load(me)
	local tonight = env.sections[N.Section.Saved][N.Field.State].tonight
	local work = tonight.slots[N.Slot.Work]
	work.goals = { { id = N.Tonight.Feed, have = 0, done = false } }
	tonight.slots[N.Slot.Table].done = true
	tonight.slots[N.Slot.Night].done = true
	env.run.granted(me, { kind = "Play", points = 5, id = "team" })
	env.run.granted(me, { kind = G.Job, role = N.Role.Server, points = 5, id = "carry" })
	env.run.fed(me, me, 7)
	expect(not work.done, "no self, generic TEAM or job credit")
	local conn = ProfileApi.fed:Connect(env.run.fed)
	ProfileApi.fed:Fire(me, pal, 8)
	ProfileApi.fed:Fire(me, pal, 8)
	conn:Disconnect()
	expect(work.done and tonight.allPaid, "FEED closed the day")
	local expected = {
		[string.format(N.RewardId.Slot, tonight.day, N.Slot.Work)] = C.Points.Tonight,
		[string.format(N.RewardId.TonightAll, tonight.day)] = C.Points.TonightAll,
	}
	for _, pay in env.paid do
		expect(pay.kind == "fixed" and pay.points == expected[pay.id], "unexpected pay " .. pay.id)
		expected[pay.id] = nil
	end
	expect(next(expected) == nil, "slot and bonus")
end)

test("run: finishing the work goal pays its slot once and clears GoalsWork", function()
	local env = newEnv(3, { N.Role.Server, N.Role.Host })
	env.run.load(me)
	local state = (env.sections[N.Section.Saved][N.Field.State] :: any) :: GoalsTypes.State
	local entry = state.tonight.slots[N.Slot.Work].goals[1]
	entry.id = N.Tonight.Carry
	local def = C.Tonight[entry.id]
	local role = (def.roles :: { string })[1]
	for n = 1, def.need + 2 do
		env.run.granted(me, { kind = G.Job, points = 5, id = "j" .. tostring(n), role = role })
		local expected = math.min(n, def.need) + 1
		expect(#env.published == expected and #env.work == expected, "send once per progress change")
		if n < def.need then
			expect(env.workIds[expected].id == entry.id, "active hint id")
			expect(env.work[expected] == string.format(C.Words.WorkText, def.words, n, def.need), "hint count")
		end
	end
	local slotId = string.format(N.RewardId.Slot, state.tonight.day, N.Slot.Work)
	local count = 0
	for _, id in paidIds(env, "fixed") do
		if id == slotId then
			count += 1
		end
	end
	expect(count == 1, "the slot paid once, got " .. tostring(count))
	expect(env.work[#env.work] == "", "GoalsWork clear")
	expect(env.workIds[#env.workIds].id == nil, "GoalsWorkId clear with it")
end)

-- ---------------------------------------------------------------- dancing in ECLIPSE and orders
local ECLIPSE = N.Area.Eclipse
test("dance: a song counts only when dancing was seen, the player is in ECLIPSE and the track changed", function()
	for _, seen in { true, false } do
		for _, inEclipse in { true, false } do
			for _, changed in { true, false } do
				expect(
					GoalsDance.counts(seen, inEclipse, changed) == (seen and inEclipse and changed),
					"the truth table"
				)
			end
		end
	end
end)
test("dance: dancing in ECLIPSE through a track change counts once; the next track needs new dancing", function()
	local t = GoalsDance.new(ECLIPSE)
	t.setArea(ECLIPSE)
	t.setDancing(true)
	t.setDancing(false)
	expect(t.trackChanged(), "danced during the track, stopped before the change")
	expect(not t.trackChanged(), "no dancing in the next track")
end)
test("dance: dancing still on at a change carries into the next track", function()
	local t = GoalsDance.new(ECLIPSE)
	t.setArea(ECLIPSE)
	t.setDancing(true)
	expect(t.trackChanged(), "first song")
	expect(t.trackChanged(), "still dancing: second song")
end)
test("dance: dancing outside ECLIPSE, or leaving before the change, counts nothing", function()
	local t = GoalsDance.new(ECLIPSE)
	t.setArea(N.Area.Umbra)
	t.setDancing(true)
	expect(not t.trackChanged(), "danced elsewhere")
	t.setArea(ECLIPSE)
	expect(t.trackChanged(), "dancing carried in on entry counts")
	t.setArea(N.Area.Umbra)
	expect(not t.trackChanged(), "left ECLIPSE")
	t.setArea(nil)
	expect(not t.trackChanged(), "no area")
end)
test("dance: the goal is in the night pool and takes two Song events", function()
	local def = C.Tonight[N.Tonight.Dance]
	expect(table.find(C.Pools[N.Slot.Night], N.Tonight.Dance) ~= nil, "in Pools.Night")
	expect(def.need == 2 and def.kinds[1] == N.Kind.Song, "two songs")
	local e = GoalsSignals.eventOfSong(rules)
	expect(e.kind == N.Kind.Song and e.delta == 1, "a song is one event")
end)
test("sets: a rated set is one Set event, and PLAY A GOOD SET takes it", function()
	local def = C.Week[N.Week.Set]
	expect(def.need == 1 and def.kinds[1] == N.Kind.Set, "one Set event")
	local e = GoalsSignals.eventOfSet(rules)
	expect(e.kind == N.Kind.Set and e.delta == 1, "a set is one event")
end)
test("orders: an accepted order pays SIT AND ORDER, with the meal fallback kept", function()
	local env = newEnv(0)
	env.run.granted(me, { kind = G.Order, points = 0, id = "o1", tableKey = "T1" })
	expect(table.find(paidIds(env, "fixed"), string.format(N.RewardId.First, N.First.Order)) ~= nil, "the step paid")
	expect(table.find(C.First[N.First.Order].kinds, N.Kind.Meal) ~= nil, "a meal also counts")
end)

local function flightIds(): { string }
	local ids: { string } = {}
	for _, key in C.Flight.Order do
		table.insert(ids, string.format(N.RewardId.Flight, C.Flight.Goals[key].id))
	end
	return ids
end
test("flight: each sky car stat pays its goal Points.Step once as grantFixed, with its words", function()
	local env = newEnv(3)
	env.run.load(me)
	for i, key in C.Flight.Order do
		local before = #env.paid
		env.run.stat(me, FLIGHT_STATS[key], 1)
		expect(#env.paid == before + 1, "one payment for " .. key)
		local p = env.paid[#env.paid]
		expect(p.kind == "fixed" and p.points == C.Points.Step, "fixed, Points.Step")
		expect(p.id == flightIds()[i], "the goal's id")
		expect(p.word == C.Flight.Goals[key].words, "the toast's word is the goal's words")
		env.run.stat(me, FLIGHT_STATS[key], 3)
		expect(#env.paid == before + 1, "a second bump pays nothing")
	end
end)
test("flight: other stats and no count pay nothing", function()
	local env = newEnv(3)
	env.run.load(me)
	local before = #env.paid
	env.run.stat(me, N.Stat.PerfectPieces, 1)
	env.run.stat(me, N.Stat.PhotoTaken, 1)
	env.run.stat(me, FLIGHT_STATS[N.Flight.FirstFlight], 0)
	expect(#env.paid == before, "nothing paid")
end)
test("flight: done flags are saved and a reload or re-join never pays again", function()
	local env = newEnv(3)
	env.run.load(me)
	env.run.stat(me, FLIGHT_STATS[N.Flight.CarriedFive], 1)
	local saved = env.sections[N.Section.Saved][N.Field.Flight] :: { [string]: boolean }
	expect(saved[N.Flight.CarriedFive] == true and saved[N.Flight.FirstFlight] == nil, "only that goal saved")
	env.run.leave(me)
	local before = #env.paid
	env.run.stat(me, FLIGHT_STATS[N.Flight.CarriedFive], 1)
	expect(#env.paid == before, "paid once across a re-join")
	env.run.stat(me, FLIGHT_STATS[N.Flight.FirstFlight], 1)
	expect(#env.paid == before + 1, "another goal still pays")
end)
test("flight: a saved section without the field (older saves) loads with none done", function()
	local env = newEnv(3)
	env.run.load(me)
	env.sections[N.Section.Saved][N.Field.Flight] = nil
	env.run.leave(me)
	env.run.stat(me, FLIGHT_STATS[N.Flight.FirstFlight], 1)
	expect(table.find(paidIds(env, "fixed"), flightIds()[1]) ~= nil, "pays")
end)
test("flight: no view rows, no pill words, FIRST NIGHT's steps and bonus unchanged", function()
	local env = newEnv(0)
	env.run.load(me)
	local function rowCount(payload: GoalsTypes.Payload): number
		local n = 0
		for _, section in payload.view.sections do
			n += #section.rows
		end
		return n
	end
	local rowsBefore = rowCount(env.published[#env.published])
	local pillBefore = env.published[#env.published].pill
	for _, key in C.Flight.Order do
		env.run.stat(me, FLIGHT_STATS[key], 1)
	end
	local payload = env.published[#env.published]
	expect(rowCount(payload) == rowsBefore and payload.pill == pillBefore, "view and pill unchanged")
	local first = (env.sections[N.Section.Saved][N.Field.State] :: any).first
	expect(first ~= nil and first.allPaid == false, "no all-done bonus")
	for _, id in paidIds(env, "fixed") do
		expect(id ~= N.RewardId.FirstAll, "no FIRST NIGHT bonus")
	end
end)

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("tests failed")
end
