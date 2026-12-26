--!strict
-- Offline tests for the retention rules (ReplicatedStorage/DalbitGoals: GoalRules, FirstNightRules, MilestoneRules,
-- GoalMatch). Every expected number is read from GoalsConfig; each test names the failure it catches.
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitGoals/tests/goals.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local FirstNightRules = require("../FirstNightRules")
local GoalMatch = require("../GoalMatch")
local GoalRules = require("../GoalRules")
local GoalsConfig = require("../GoalsConfig")
local GoalsNames = require("../GoalsNames")
local FlightRules = require("../FlightRules")
local MilestoneRules = require("../MilestoneRules")

local K, S, T, W, F = GoalsNames.Kind, GoalsNames.Slot, GoalsNames.Tonight, GoalsNames.Week, GoalsNames.First
local DAY = 86400 -- a stand-in for Kit.Profile.DaySeconds, which the runtime passes
local MONDAY = (4 + 5000 * 7) * DAY -- day 4 is a Monday

local passed, failed = 0, 0
local function expect(cond: any, what: string?)
	if not cond then
		error(what or "expectation failed", 2)
	end
end
local function must<T>(value: T?, what: string?): T
	if value == nil then
		error(what or "a value was expected", 2)
	end
	return value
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

local ALL_ROLES = {}
for _, role in GoalsNames.Role do
	table.insert(ALL_ROLES, role)
end

local function ctx(now: number, extra: { [string]: any }?): GoalRules.Ctx
	local c: { [string]: any } = {
		now = now,
		daySeconds = DAY,
		seed = 12345,
		roles = ALL_ROLES,
		umbraFound = true,
		missingCard = true,
		canGiftMoon = false,
		nextRank = GoalsNames.Rank.Senior,
		shiftsToRank = 1,
	}
	if extra ~= nil then
		for k, v in extra do
			c[k] = v
		end
	end
	return c :: any
end

local function ev(kind: string, extra: { [string]: any }?): GoalMatch.Event
	local e: { [string]: any } = { kind = kind, delta = 1 }
	if extra ~= nil then
		for k, v in extra do
			e[k] = v
		end
	end
	return e :: any
end

-- finish a goal by id with the events that advance it
local function eventsFor(id: string): { GoalMatch.Event }
	local def = GoalsConfig.Tonight[id] or GoalsConfig.Week[id]
	local out = {}
	local extra: { [string]: any } = {
		stat = def.stat,
		area = def.area,
		role = if def.roles then def.roles[1] else nil,
		count = def.minCount,
		gift = def.gift,
		currency = def.currency,
	}
	if def.distinct == "area" then
		return {
			ev(K.Visit, { area = "A" }),
			ev(K.Visit, { area = "B" }),
			ev(K.Visit, { area = "C" }),
			ev(K.Visit, { area = "D" }),
		}
	elseif def.distinct == "role" then
		return { ev(K.Shift, { role = ALL_ROLES[1] }), ev(K.Shift, { role = ALL_ROLES[2] }) }
	end
	for _ = 1, def.need do
		table.insert(out, ev(def.kinds[1], extra))
	end
	return out
end

local function drain(state: GoalRules.State, id: string, c: GoalRules.Ctx): { string }
	local got = {}
	for _, e in eventsFor(id) do
		local _, rewards = GoalRules.apply(state, e, c)
		for _, r in rewards do
			table.insert(got, r.id)
		end
	end
	return got
end

test("dayKey and weekKey turn at 00:00 UTC, and the week on Monday (Sunday 23:59:59 to Monday 00:00)", function()
	expect(GoalRules.dayKey(MONDAY, DAY) == GoalRules.dayKey(MONDAY + DAY - 1, DAY))
	expect(GoalRules.dayKey(MONDAY + DAY, DAY) == GoalRules.dayKey(MONDAY, DAY) + 1)
	expect(GoalRules.weekKey(MONDAY - 1, DAY) + 1 == GoalRules.weekKey(MONDAY, DAY), "Sunday night is the old week")
	expect(GoalRules.weekKey(MONDAY + 7 * DAY - 1, DAY) == GoalRules.weekKey(MONDAY, DAY), "Sunday is the same week")
	expect(GoalRules.weekKey(0, DAY) == GoalRules.weekKey(3 * DAY, DAY), "Thursday to Sunday of the epoch week")
end)

test("ensure draws one goal per pool, from its pool, with the day's key", function()
	local s = GoalRules.ensure(nil, MONDAY, ctx(MONDAY))
	for _, name in GoalsConfig.SlotOrder do
		local slot = must(s.tonight.slots[name])
		expect(table.find(GoalsConfig.Pools[name], slot.goals[1].id) ~= nil, name)
	end
	expect(s.tonight.day == GoalRules.dayKey(MONDAY, DAY))
end)

test("ensure is deterministic for a player and period, and differs between players or days", function()
	local a = GoalRules.ensure(nil, MONDAY, ctx(MONDAY))
	local b = GoalRules.ensure(nil, MONDAY, ctx(MONDAY))
	local same = true
	for _, name in GoalsConfig.SlotOrder do
		same = same and a.tonight.slots[name].goals[1].id == b.tonight.slots[name].goals[1].id
	end
	expect(same, "same seed and day draw the same")
	local varied = false
	for seed = 1, 40 do
		local c = GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { seed = seed }))
		local d = GoalRules.ensure(nil, MONDAY + DAY, ctx(MONDAY + DAY, { seed = seed }))
		varied = varied or c.tonight.slots[S.Table].goals[1].id ~= a.tonight.slots[S.Table].goals[1].id
		varied = varied or d.tonight.slots[S.Table].goals[1].id ~= c.tonight.slots[S.Table].goals[1].id
	end
	expect(varied, "the draw depends on seed and day")
end)

test("ensure resets TONIGHT on a new day and keeps it on the same day; THIS WEEK waits for Monday", function()
	local c = ctx(MONDAY)
	local s = GoalRules.ensure(nil, MONDAY, c)
	local tonight, week = s.tonight, s.week
	GoalRules.ensure(s, MONDAY + DAY - 1, ctx(MONDAY + DAY - 1))
	expect(s.tonight == tonight and s.week == week, "same day keeps both")
	GoalRules.ensure(s, MONDAY + DAY, ctx(MONDAY + DAY))
	expect(s.tonight ~= tonight and s.week == week, "next day: new TONIGHT, same week")
	local sunday = MONDAY + 6 * DAY
	GoalRules.ensure(s, sunday, ctx(sunday))
	expect(s.week == week, "Sunday is still the week")
	GoalRules.ensure(s, sunday + DAY, ctx(sunday + DAY))
	expect(s.week ~= week and s.week.week == GoalRules.weekKey(sunday + DAY, DAY), "Monday draws the new week")
end)

test("WORK goals are drawn only for usable roles", function()
	for seed = 1, 60 do
		local c = ctx(MONDAY, { seed = seed, roles = { GoalsNames.Role.Cook } })
		local s = GoalRules.ensure(nil, MONDAY, c)
		local id = s.tonight.slots[S.Work].goals[1].id
		expect(id == T.Cook, "only COOK for a cook, got " .. id)
	end
	local none = GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { roles = {} }))
	expect(none.tonight.slots[S.Work] == nil, "no role, no WORK slot")
	expect(none.tonight.slots[S.Table] ~= nil)
end)

test("EAT IN UMBRA is drawn only once UMBRA is found", function()
	for seed = 1, 80 do
		local s = GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { seed = seed, umbraFound = false }))
		expect(s.tonight.slots[S.Table].goals[1].id ~= T.UmbraMeal)
	end
end)

test(
	"MEET A STAR is only ever drawn as an either-goal with another NIGHT goal, and either completes the slot",
	function()
		local star, checked = nil, 0
		for seed = 1, 200 do
			local s = GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { seed = seed }))
			local goals = s.tonight.slots[S.Night].goals
			local hasStar = false
			for _, g in goals do
				hasStar = hasStar or g.id == T.Star
			end
			if hasStar then
				expect(#goals == 2 and goals[1].id ~= goals[2].id, "paired with a different goal")
				star = star or s
				checked += 1
			else
				expect(#goals == 1)
			end
		end
		expect(star ~= nil and checked > 0, "a star slot came up")
		local s = star :: GoalRules.State
		local c = ctx(MONDAY)
		local _, rewards = GoalRules.apply(s, ev(K.Celeb, { star = "x" }), c)
		if s.tonight.slots[S.Night].goals[1].id == T.Star or s.tonight.slots[S.Night].goals[2].id == T.Star then
			expect(s.tonight.slots[S.Night].done, "the star completes the slot")
			expect(#rewards == 1 and rewards[1].points == GoalsConfig.Points.Tonight)
		end
	end
)

test("the other half of an either-goal also completes the slot, paid once", function()
	for seed = 1, 200 do
		local s = GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { seed = seed }))
		local goals = s.tonight.slots[S.Night].goals
		if #goals == 2 then
			local other = if goals[1].id == T.Star then goals[2].id else goals[1].id
			local got = drain(s, other, ctx(MONDAY))
			expect(#got == 1 and got[1] == string.format(GoalsNames.RewardId.Slot, s.tonight.day, S.Night))
			local _, more = GoalRules.apply(s, ev(K.Celeb), ctx(MONDAY))
			expect(#more == 0, "the finished slot pays nothing more")
			return
		end
	end
	error("no either-goal found")
end)

test("NIGHT draw, either partner and one free swap use only reachable producers", function()
	local at = 20813 * DAY
	for _, enabled in { false, true } do
		local seen, partners = {}, {}
		local function check(slot: GoalRules.Slot)
			local goals = slot.goals
			local star = goals[1].id == T.Star
			expect(#goals == (if star then 2 else 1), "star must have an alternative")
			local plain = goals[#goals].id
			expect(plain == T.Dance or plain == T.SkyGarden or (plain == T.Gift and enabled), "unreachable " .. plain)
			seen[goals[1].id] = true
			if star then
				partners[plain] = true
			end
		end
		for seed = 10033, 10233 do
			local c =
				ctx(at, { seed = seed, roles = {}, missingCard = false, umbraFound = false, canGiftMoon = enabled })
			c.nextRank, c.shiftsToRank = nil, nil
			local s = GoalRules.ensure(nil, at, c)
			local slot = s.tonight.slots[S.Night]
			check(slot)
			local first = slot.goals
			local _, swapped = GoalRules.swap(s, S.Night, at, c)
			expect(swapped, "one free swap")
			check(slot)
			for _, old in first do
				for _, new in slot.goals do
					expect(old.id ~= new.id, "swap repeated an option")
				end
			end
			local _, again = GoalRules.swap(s, S.Night, at, c)
			expect(not again, "second swap refused")
		end
		for _, id in { T.Dance, T.SkyGarden, T.Gift } do
			if id ~= T.Gift or enabled then
				expect(seen[id] and partners[id], "missing draw or pairing for " .. id)
			end
		end
	end
end)

test("same-day NIGHT repair preserves progress, either choices, swap use and payment identity", function()
	local c = ctx(MONDAY)
	local s = GoalRules.ensure(nil, MONDAY, c)
	local slot = s.tonight.slots[S.Night]
	slot.goals = { GoalMatch.newEntry("removed-night-goal") }
	GoalRules.ensure(s, MONDAY, c)
	expect(GoalsConfig.Tonight[slot.goals[1].id] ~= nil and not slot.swapped, "retired NIGHT id replaced for free")
	local dance = GoalMatch.newEntry(T.Dance)
	dance.have = 1
	slot.goals = { GoalMatch.newEntry(T.Photo), dance }
	GoalRules.ensure(s, MONDAY, c)
	expect(#slot.goals == 1 and slot.goals[1] == dance and dance.have == 1, "preserve valid progress")
	local star = GoalMatch.newEntry(T.Star)
	slot.goals = { star, GoalMatch.newEntry(T.Gift) }
	slot.swapped = true
	GoalRules.ensure(s, MONDAY, c)
	expect(slot.goals[1] == star and #slot.goals == 2, "replace only the unavailable partner")
	local other = slot.goals[2].id
	expect(other == T.Dance or other == T.SkyGarden, "reachable replacement")
	slot.goals = { GoalMatch.newEntry(T.Gift) }
	GoalRules.ensure(s, MONDAY, c)
	local replacement = slot.goals[#slot.goals].id
	expect(slot.swapped and (replacement == T.Dance or replacement == T.SkyGarden), "spent swap stays spent")
	slot.goals = { GoalMatch.newEntry(T.Photo) }
	GoalRules.ensure(s, MONDAY, c)
	expect(slot.goals[#slot.goals].id == replacement, "deterministic repair")
	local paid = drain(s, replacement, c)
	expect(#paid == 1 and paid[1] == string.format(GoalsNames.RewardId.Slot, s.tonight.day, S.Night), "same reward")
	slot.goals = { GoalMatch.newEntry(T.Photo) }
	s.tonight.allPaid = true
	GoalRules.ensure(s, MONDAY, c)
	expect(slot.done and slot.goals[1].id == T.Photo and s.tonight.allPaid, "completed row and paid bonus survive")
end)

test("a goal pays at its need, not before, with a stable unique id", function()
	local s = GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { seed = 7 }))
	s.tonight.slots[S.Table].goals = { GoalMatch.newEntry(T.Meals) }
	local c = ctx(MONDAY)
	local _, r1 = GoalRules.apply(s, ev(K.Meal), c)
	expect(#r1 == 0)
	local _, r2 = GoalRules.apply(s, ev(K.Meal), c)
	expect(#r2 == 1 and r2[1].id == string.format(GoalsNames.RewardId.Slot, s.tonight.day, S.Table))
	expect(r2[1].points == GoalsConfig.Points.Tonight and r2[1].word == GoalsConfig.Words.Goal)
end)

test("matching: toast needs the people, Umbra meal the area, gift the flag, a job its role, a stat its name", function()
	local d = GoalsConfig.Tonight
	expect(GoalMatch.amount(d[T.ToastThree], ev(K.Toast, { count = 2 })) == 0)
	expect(GoalMatch.amount(d[T.ToastThree], ev(K.Toast, { count = 3 })) == 1)
	expect(GoalMatch.amount(d[T.UmbraMeal], ev(K.Meal, { area = GoalsNames.Area.Terrace })) == 0)
	expect(GoalMatch.amount(d[T.UmbraMeal], ev(K.Meal, { area = GoalsNames.Area.Umbra })) == 1)
	expect(GoalMatch.amount(d[T.Gift], ev(K.Purchase, { gift = false })) == 0)
	expect(GoalMatch.amount(d[T.Gift], ev(K.Purchase, { gift = true, currency = GoalsNames.Currency.Moon })) == 1)
	expect(GoalMatch.amount(d[T.Gift], ev(K.Purchase, { gift = true, currency = GoalsNames.Currency.Robux })) == 0)
	expect(GoalMatch.amount(d[T.Photo], ev(K.Stat, { stat = GoalsNames.Stat.PhotoTaken })) == 0)
	expect(GoalMatch.amount(d[T.Coats], ev(K.Job, { role = GoalsNames.Role.Host })) == 0)
	expect(GoalMatch.amount(d[T.Coats], ev(K.Job, { role = GoalsNames.Role.CoatCheck })) == 1)
	expect(GoalMatch.amount(d[T.Perfect], ev(K.Stat, { stat = GoalsNames.Stat.PhotoTaken, delta = 3 })) == 0)
	expect(GoalMatch.amount(d[T.Perfect], ev(K.Stat, { stat = GoalsNames.Stat.PerfectPieces, delta = 3 })) == 3)
end)

test("swap works once a slot a day, not on a finished slot and lands on a different goal", function()
	local c = ctx(MONDAY, { seed = 99 })
	local s = GoalRules.ensure(nil, MONDAY, c)
	local before = s.tonight.slots[S.Table].goals[1].id
	local _, ok = GoalRules.swap(s, S.Table, MONDAY, c)
	expect(ok and s.tonight.slots[S.Table].goals[1].id ~= before, "swapped to another goal")
	expect(s.tonight.slots[S.Table].goals[1].have == 0)
	local _, again = GoalRules.swap(s, S.Table, MONDAY, c)
	expect(not again, "a second swap in the day is refused")
	local _, other = GoalRules.swap(s, S.Night, MONDAY, c)
	expect(other, "each slot has its own swap")
	s.tonight.slots[S.Work].done = true
	local _, finished = GoalRules.swap(s, S.Work, MONDAY, c)
	expect(not finished, "a finished goal is kept")
	local _, unknown = GoalRules.swap(s, "Nope", MONDAY, c)
	expect(not unknown)
	local nextDay = ctx(MONDAY + DAY, { seed = 99 })
	local _, newDay = GoalRules.swap(s, S.Table, MONDAY + DAY, nextDay)
	expect(newDay, "the swap is back on the next day")
end)

test("all three TONIGHT goals pay the bonus once, then never again", function()
	local c = ctx(MONDAY)
	local s = GoalRules.ensure(nil, MONDAY, c)
	local got = {}
	for _, name in GoalsConfig.SlotOrder do
		for _, id in drain(s, s.tonight.slots[name].goals[1].id, c) do
			table.insert(got, id)
		end
	end
	local allId = string.format(GoalsNames.RewardId.TonightAll, s.tonight.day)
	local count = 0
	for _, id in got do
		if id == allId then
			count += 1
		end
	end
	expect(count == 1 and #got == 4, "three goals and one bonus: " .. table.concat(got, ","))
	for _, e in { ev(K.Meal), ev(K.Job), ev(K.Stat), ev(K.Celeb) } do
		local _, more = GoalRules.apply(s, e, c)
		for _, r in more do
			expect(r.id ~= allId, "bonus repeated")
		end
	end
	expect(s.tonight.allPaid)
end)

test("a goal finished in a previous period pays again under a new id after the reset", function()
	local c = ctx(MONDAY)
	local s = GoalRules.ensure(nil, MONDAY, c)
	local id = s.tonight.slots[S.Table].goals[1].id
	local first = drain(s, id, c)
	local c2 = ctx(MONDAY + DAY)
	GoalRules.ensure(s, MONDAY + DAY, c2)
	local second = drain(s, s.tonight.slots[S.Table].goals[1].id, c2)
	expect(first[1] ~= second[1], "the id carries the day")
end)

test("THIS WEEK draws five of what qualifies, and fewer when fewer qualify", function()
	local full = GoalRules.ensure(nil, MONDAY, ctx(MONDAY))
	expect(#full.week.goals == GoalsConfig.WeekGoals)
	local few = GoalRules.ensure(
		nil,
		MONDAY,
		ctx(
			MONDAY,
			{ missingCard = false, shiftsToRank = GoalsConfig.RankWithinShifts + 1, roles = { GoalsNames.Role.Cook } }
		)
	)
	expect(
		#GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { roles = { GoalsNames.Role.Cook, GoalsNames.Role.Host } })).week.goals
			== GoalsConfig.WeekGoals
	)
	expect(#few.week.goals == 4, "shifts, meals, venues and the cook's PERFECT DISHES")
	for _, g in few.week.goals do
		expect(g.id ~= W.Card and g.id ~= W.Rank and g.id ~= W.Roles)
	end
	local noRole = GoalRules.ensure(
		nil,
		MONDAY,
		ctx(MONDAY, { missingCard = false, shiftsToRank = GoalsConfig.RankWithinShifts + 1, roles = {} })
	)
	expect(#noRole.week.goals == 3, "shifts, meals, venues only without a usable role")
	local far = GoalRules.ensure(
		nil,
		MONDAY,
		ctx(MONDAY, { shiftsToRank = GoalsConfig.RankWithinShifts + 1, missingCard = false })
	)
	for _, g in far.week.goals do
		expect(g.id ~= W.Rank, "a rank beyond the window is not offered")
	end
end)

test("VISIT 4 VENUES counts distinct areas within one day, not across days", function()
	local c = ctx(MONDAY)
	local s = GoalRules.ensure(nil, MONDAY, c)
	s.week.goals = { GoalMatch.newEntry(W.Venues) }
	for _, area in { "A", "A", "B", "C" } do
		GoalRules.apply(s, ev(K.Visit, { area = area }), c)
	end
	expect(s.week.goals[1].have == 3 and not s.week.goals[1].done, "a repeat is not a new venue")
	local c2 = ctx(MONDAY + DAY)
	GoalRules.apply(s, ev(K.Enter, { area = "D" }), c2)
	expect(s.week.goals[1].have == 1 and not s.week.goals[1].done, "a new night starts the count again")
	for _, area in { "E", "F", "G" } do
		GoalRules.apply(s, ev(K.Visit, { area = area }), c2)
	end
	expect(s.week.goals[1].done)
end)

test("WORK 2 DIFFERENT ROLES needs two roles, not two shifts", function()
	local c = ctx(MONDAY)
	local s = GoalRules.ensure(nil, MONDAY, c)
	s.week.goals = { GoalMatch.newEntry(W.Roles) }
	GoalRules.apply(s, ev(K.Shift, { role = GoalsNames.Role.Cook }), c)
	GoalRules.apply(s, ev(K.Shift, { role = GoalsNames.Role.Cook }), c)
	expect(not s.week.goals[1].done)
	local _, r = GoalRules.apply(s, ev(K.Shift, { role = GoalsNames.Role.Host }), c)
	expect(
		s.week.goals[1].done and #r == 2 and r[1].points == GoalsConfig.Points.Week,
		"the goal, then the week's bonus (it was the only goal)"
	)
end)

-- catches: COOK 3 PERFECT DISHES drawn for a player with no usable cook role, or a perfectDishes stat not advancing it
test("COOK 3 PERFECT DISHES is drawn only with the cook role usable and counts perfectDishes stat events", function()
	local def = GoalsConfig.Week[W.PerfectDishes]
	local function offered(roles: { string }): boolean
		local ids = GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { missingCard = false, roles = roles })).week.goals
		for _, g in ids do
			if g.id == W.PerfectDishes then
				return true
			end
		end
		return false
	end
	expect(not offered({}), "no role, not offered")
	expect(not offered({ GoalsNames.Role.Host }), "a host's roles, not offered")
	expect(offered({ GoalsNames.Role.Cook }), "the cook role, offered")
	local s = GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { roles = { GoalsNames.Role.Cook } }))
	s.week.goals = { GoalMatch.newEntry(W.PerfectDishes) }
	local stat = GoalsNames.Stat.PerfectDishes
	expect(
		GoalMatch.amount(def, ev(K.Stat, { stat = GoalsNames.Stat.PerfectPieces, delta = 3 })) == 0,
		"pieces are not dishes"
	)
	GoalRules.apply(s, ev(K.Stat, { stat = stat, delta = 2 }), ctx(MONDAY, { roles = { GoalsNames.Role.Cook } }))
	expect(s.week.goals[1].have == 2 and not s.week.goals[1].done)
	GoalRules.apply(s, ev(K.Stat, { stat = stat, delta = 1 }), ctx(MONDAY, { roles = { GoalsNames.Role.Cook } }))
	expect(s.week.goals[1].done, "three perfectDishes finish it")
end)

test("all five week goals pay the weekly bonus once, ids unique", function()
	local c = ctx(MONDAY)
	local s = GoalRules.ensure(nil, MONDAY, c)
	local got = {}
	for _, g in { table.unpack(s.week.goals) } do
		for _, id in drain(s, g.id, c) do
			table.insert(got, id)
		end
	end
	local seen, bonus = {}, 0
	for _, id in got do
		expect(not seen[id], "duplicate " .. id)
		seen[id] = true
		if id == string.format(GoalsNames.RewardId.WeekAll, s.week.week) then
			bonus += 1
		end
	end
	expect(bonus == 1 and #got == GoalsConfig.WeekGoals + 1, table.concat(got, ","))
	local _, more = GoalRules.apply(s, ev(K.Meal), c)
	expect(#more == 0)
end)

test("the state survives a JSON round trip with string keys and behaves the same", function()
	local HttpLike = function(v: any): any
		local function copy(x: any): any
			if type(x) ~= "table" then
				return x
			end
			local out = {}
			for k, val in x do
				expect(type(k) == "string" or type(k) == "number", "key type")
				out[k] = copy(val)
			end
			return out
		end
		return copy(v)
	end
	local c = ctx(MONDAY)
	local s = GoalRules.ensure(nil, MONDAY, c)
	s.first = FirstNightRules.start({ hasSection = false, meals = 0 })
	local t = HttpLike(s)
	local view = GoalRules.view(t)
	expect(#view.sections == 4)
	for _, sec in { s.tonight.slots :: any, s.first :: any, s.milestones.paidNights :: any } do
		local arrays, maps = 0, 0
		for k in sec do
			if type(k) == "number" then
				arrays += 1
			else
				maps += 1
			end
		end
		expect(arrays == 0 or maps == 0, "mixed table")
	end
end)

test("FIRST NIGHT starts only for a new player", function()
	expect(FirstNightRules.start({ hasSection = false, meals = 0 }) ~= nil)
	expect(FirstNightRules.start({ hasSection = true, meals = 0 }) == nil)
	expect(FirstNightRules.start({ hasSection = false, meals = 1 }) == nil)
end)

test("FIRST NIGHT steps finish in any order, each pays once, the finish pays once, current moves on", function()
	local s = must(FirstNightRules.start({ hasSection = false, meals = 0 }))
	expect(FirstNightRules.current(s) == GoalsConfig.First[F.Order].words)
	local order = {
		ev(K.Visit, { area = GoalsNames.Area.Eclipse }),
		ev(K.Purchase, { currency = GoalsNames.Currency.Moon }),
		ev(K.Toast),
		ev(K.Shift),
	}
	local total, all = 0, 0
	for _, e in order do
		local _, rewards = FirstNightRules.apply(s, e)
		for _, r in rewards do
			total += r.points
			expect(r.word == GoalsConfig.Words.First)
		end
	end
	expect(FirstNightRules.current(s) == GoalsConfig.First[F.Order].words, "SIT AND ORDER is still first")
	expect(total == 4 * GoalsConfig.Points.Step)
	local _, ordered = FirstNightRules.apply(s, ev(K.Order))
	expect(#ordered == 1 and ordered[1].points == GoalsConfig.Points.Step, "an order pays its step only")
	local _, last = FirstNightRules.apply(s, ev(K.Meal))
	expect(#last == 2 and last[1].points == GoalsConfig.Points.Step and last[2].points == GoalsConfig.Points.FirstAll)
	expect(FirstNightRules.finished(s) and FirstNightRules.current(s) == nil)
	table.insert(order, ev(K.Order))
	table.insert(order, ev(K.Meal))
	for _, e in order do
		local _, more = FirstNightRules.apply(s, e)
		all += #more
	end
	expect(all == 0, "nothing pays twice")
end)

test("FIRST NIGHT: only a MOON purchase counts as the first item, only ECLIPSE as the visit", function()
	local s = must(FirstNightRules.start({ hasSection = false, meals = 0 }))
	FirstNightRules.apply(s, ev(K.Purchase, { currency = GoalsNames.Currency.Robux }))
	FirstNightRules.apply(s, ev(K.Visit, { area = GoalsNames.Area.Umbra }))
	expect(not s.steps[F.Buy].done and not s.steps[F.Eclipse].done)
end)

test("NIGHTS OUT milestones pay at 3, 7, 14 and 30 once, across repeated calls and jumps", function()
	local s = MilestoneRules.new()
	local paid = {}
	for _, n in { 1, 2, 3, 3, 3, 8, 8, 20, 30, 30, 31 } do
		local _, rewards = MilestoneRules.nightsOut(s, n)
		for _, r in rewards do
			paid[r.id] = (paid[r.id] or 0) + r.points
			expect(r.word == GoalsConfig.Words.NightsOut)
		end
	end
	local count = 0
	for _, m in GoalsConfig.Nights do
		expect(paid[string.format(GoalsNames.RewardId.Nights, m.nights)] == m.points, tostring(m.nights))
		count += 1
	end
	expect(count == 4)
	expect(MilestoneRules.nextNights(s) == nil, "all paid")
	local fresh = MilestoneRules.new()
	MilestoneRules.nightsOut(fresh, 4)
	local row = must(MilestoneRules.nextNights(fresh))
	expect(row.need == GoalsConfig.Nights[2].nights and row.have == 4 and row.points == GoalsConfig.Nights[2].points)
end)

test("photocard sets pay once: UNBROKEN's five, then all eleven", function()
	local unbroken = { "u1", "u2", "u3", "u4", "u5" }
	local all = { "u1", "u2", "u3", "u4", "u5", "s1", "s2", "s3", "s4", "s5", "s6" }
	local sets = { [GoalsNames.Set.Unbroken] = unbroken, [GoalsNames.Set.All] = all }
	local s = MilestoneRules.new()
	local _, none = MilestoneRules.sets(s, { "u1", "u2", "u3", "u4", "s1" }, sets)
	expect(#none == 0, "four of five is not the set")
	local _, r1 = MilestoneRules.sets(s, unbroken, sets)
	expect(
		#r1 == 1
			and r1[1].points == GoalsConfig.Points.Set[GoalsNames.Set.Unbroken]
			and r1[1].word == GoalsConfig.Words.Set
	)
	local _, r2 = MilestoneRules.sets(s, unbroken, sets)
	expect(#r2 == 0, "paid once")
	local _, r3 = MilestoneRules.sets(s, all, sets)
	expect(#r3 == 1 and r3[1].points == GoalsConfig.Points.Set[GoalsNames.Set.All])
	local both = MilestoneRules.sets(MilestoneRules.new(), all, sets)
	local _, r4 = MilestoneRules.sets(MilestoneRules.new(), all, sets)
	expect(#r4 == 2 and both ~= nil, "all eleven includes UNBROKEN's five")
end)

test("view lists FIRST NIGHT only while unfinished, swap per open slot, THIS WEEK and the next milestone", function()
	local c = ctx(MONDAY)
	local s = GoalRules.ensure(nil, MONDAY, c)
	local v = GoalRules.view(s)
	expect(#v.sections == 3 and v.sections[1].id == GoalsNames.Section.Tonight)
	for _, row in v.sections[1].rows do
		expect(row.swap == true and row.done == false and row.points == GoalsConfig.Points.Tonight)
	end
	s.first = FirstNightRules.start({ hasSection = false, meals = 0 })
	v = GoalRules.view(s)
	expect(
		#v.sections == 4
			and v.sections[1].id == GoalsNames.Section.First
			and #v.sections[1].rows == #GoalsConfig.FirstOrder
	)
	GoalRules.swap(s, S.Table, MONDAY, c)
	local first = GoalRules.view(s).sections[2].rows[1]
	expect(first.swap == false, "swap is spent")
	for _, e in
		{
			ev(K.Order),
			ev(K.Meal),
			ev(K.Toast),
			ev(K.Purchase, { currency = GoalsNames.Currency.Moon }),
			ev(K.Shift),
			ev(K.Visit, { area = GoalsNames.Area.Eclipse }),
		}
	do
		FirstNightRules.apply(s.first :: any, e)
	end
	v = GoalRules.view(s)
	expect(v.sections[1].id == GoalsNames.Section.Tonight, "FIRST NIGHT hides once finished")
	local nights = v.sections[#v.sections]
	expect(nights.id == GoalsNames.Section.Nights and nights.rows[1].need == GoalsConfig.Nights[1].nights)
end)

test("no goal text carries the middle dot or lower case", function()
	for _, defs in { GoalsConfig.Tonight, GoalsConfig.Week, GoalsConfig.First } do
		for _, def in defs do
			expect(def.words == string.upper(def.words) and not string.find(def.words, "\u{00B7}"))
		end
	end
end)

test("PLAY A GOOD SET is drawn only with the Dj role usable and takes one Set event", function()
	local def = GoalsConfig.Week[W.Set]
	expect(def.need == 1 and def.kinds[1] == GoalsNames.Kind.Set, "one Set event")
	local function drawnWith(roles: { string }): boolean
		for seed = 1, 40 do
			for _, g in GoalRules.ensure(nil, MONDAY, ctx(MONDAY, { seed = seed, roles = roles })).week.goals do
				if g.id == W.Set then
					return true
				end
			end
		end
		return false
	end
	expect(not drawnWith({}), "no role")
	expect(not drawnWith({ GoalsNames.Role.Cook, GoalsNames.Role.Host }), "other roles")
	expect(not drawnWith({ GoalsNames.Role.HallDj }), "chip alone")
	expect(drawnWith({ GoalsNames.Role.Dj }), "roster DJ")
end)

local FLIGHT_STATS: { [string]: string } = {
	[GoalsNames.Flight.FirstFlight] = "statA",
	[GoalsNames.Flight.RooftopLanding] = "statB",
	[GoalsNames.Flight.CarriedFive] = "statC",
}
test("flight: each goal pays Points.Step once on its stat's first count", function()
	local done = FlightRules.new()
	for _, key in GoalsConfig.Flight.Order do
		local _, rewards = FlightRules.apply(done, FLIGHT_STATS, FLIGHT_STATS[key], 1)
		expect(#rewards == 1, "one reward for " .. key)
		local def = GoalsConfig.Flight.Goals[key]
		expect(rewards[1].points == GoalsConfig.Points.Step, "Points.Step")
		expect(rewards[1].id == string.format(GoalsNames.RewardId.Flight, def.id), "id")
		expect(rewards[1].word == def.words, "words")
		local _, again = FlightRules.apply(done, FLIGHT_STATS, FLIGHT_STATS[key], 5)
		expect(#again == 0, "a second count pays nothing")
	end
end)
test("flight: other stats and a delta of nothing pay nothing", function()
	local done = FlightRules.new()
	local _, a = FlightRules.apply(done, FLIGHT_STATS, "meals", 1)
	local _, b = FlightRules.apply(done, FLIGHT_STATS, FLIGHT_STATS[GoalsNames.Flight.FirstFlight], 0)
	expect(#a == 0 and #b == 0 and next(done) == nil, "nothing")
end)
test("flight: decode keeps known done goals only", function()
	local saved: { [string]: any } = {
		[GoalsNames.Flight.FirstFlight] = true,
		junk = true,
		[GoalsNames.Flight.CarriedFive] = "yes",
	}
	local done = FlightRules.decode(saved)
	expect(
		done[GoalsNames.Flight.FirstFlight] == true and done.junk == nil and done[GoalsNames.Flight.CarriedFive] == nil,
		"kept"
	)
	expect(next(FlightRules.decode(nil)) == nil and next(FlightRules.decode(3)) == nil, "bad input is none")
	local _, rewards = FlightRules.apply(done, FLIGHT_STATS, FLIGHT_STATS[GoalsNames.Flight.FirstFlight], 1)
	expect(#rewards == 0, "a saved goal never pays again")
end)
test("flight: the goals are not FIRST NIGHT steps and add no GOALS rows", function()
	local state = FirstNightRules.start({ hasSection = false, meals = 0 })
	expect(state ~= nil, "starts")
	local count = #GoalsConfig.FirstOrder
	FlightRules.apply(FlightRules.new(), FLIGHT_STATS, FLIGHT_STATS[GoalsNames.Flight.FirstFlight], 1)
	expect(#FirstNightRules.rows(state :: FirstNightRules.State) == count, "FIRST NIGHT's steps unchanged")
	for _, key in GoalsConfig.Flight.Order do
		expect(GoalsConfig.First[key] == nil and GoalsConfig.Flight.Goals[key].id ~= nil, "separate from the steps")
	end
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("%d tests failed", failed))
end
