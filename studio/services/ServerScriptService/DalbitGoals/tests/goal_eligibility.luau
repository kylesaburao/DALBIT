--!strict
-- Real roster, jobs and rank promotions in isolated profile sessions.
-- python3 -B studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitGoals/tests/goal_eligibility.luau kit studio/npc/tests/kit.luau
local kit, stubs = ...
local Plan = require("../../../../build/Plan")
local Kit = require("../../../../npc/tests/kitload").load(kit, stubs, Plan)
local Catalogue = require("../../../../build/Catalogue")
local P = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local Kinds = require("../../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local Locks = require("../../../ReplicatedStorage/DalbitProfile/ProfileLocks")
local Sections = require("../../../ReplicatedStorage/DalbitProfile/ProfileSections")
local Ledger = require("../../../ReplicatedStorage/DalbitGoals/GoalLedger")
local Match = require("../../../ReplicatedStorage/DalbitGoals/GoalMatch")
local Work = require("../../../ReplicatedStorage/DalbitWork/WorkNames")
local Mix = require("../../../ReplicatedStorage/DalbitMix/MixLineNames")
local Scope = require("../../../ReplicatedStorage/DalbitShared/Scope")
local Api = require("../../DalbitProfile/ProfileApi")
local Grant = require("../../DalbitProfile/ProfileGrant")
local Runtime = require("../../DalbitProfile/ProfileApiRuntime")
local Roles = require("../../DalbitProfile/ProfileRoles")
local State = require("../../DalbitProfile/ProfileState")
local Context = require("../GoalsContext")
local GoalsRun = require("../GoalsRun")
local Types = require("../GoalsTypes")
local rules: Types.Rules = {
	GoalRules = require("../../../ReplicatedStorage/DalbitGoals/GoalRules"),
	FirstNightRules = require("../../../ReplicatedStorage/DalbitGoals/FirstNightRules"),
	MilestoneRules = require("../../../ReplicatedStorage/DalbitGoals/MilestoneRules"),
	FlightRules = require("../../../ReplicatedStorage/DalbitGoals/FlightRules"),
	Config = require("../../../ReplicatedStorage/DalbitGoals/GoalsConfig"),
	Names = require("../../../ReplicatedStorage/DalbitGoals/GoalsNames"),
}
local C, N, K = rules.Config, rules.Names, Kit.Profile
local R = P.new(K, Catalogue, Kit.Celeb.Stars, Kit.Store.VipPass, Kit.Store)
local G, T, W, Role = rules.GoalRules, N.Tonight, N.Week, N.Role
local sets = Context.sets(rules, Kit.Celeb)
local function now(): number
	return K.DaySeconds * C.Day.WeekDays
end
local function unexpected(reason: string, message: string)
	error(reason .. message)
end
local function guest(): boolean
	return false
end
local roles = Roles.new({
	K = K,
	Rules = P,
	R = R,
	roster = Runtime.rolesOf(Kit.Npc.Staff),
	sessionOnly = false,
	isStaff = guest,
	now = now,
	say = unexpected,
})
local function profile(): any
	local p = P.fresh()
	p.stats[Kinds.Stat.Meals] = 1 -- returning profile, no FIRST NIGHT rewards
	for id in Kit.Celeb.Stars do
		p.album[id] = 1
	end
	return p
end
local function context(p: any, staff: boolean?): Types.Ctx
	return Context.build(rules, {
		nightsOut = 0,
		meals = 0,
		album = sets[N.Set.All],
		roles = roles.usable(p, staff == true, { stored = p }),
		ranks = roles.ranksOf(p),
	}, 1, now(), K.DaySeconds, sets)
end
local function weekly(state: Types.State, id: string): Match.Entry?
	for _, row in state.week.goals do
		if row.id == id then
			return row
		end
	end
	return nil
end
local function work(state: Types.State)
	return state.tonight.slots[N.Slot.Work].goals[1]
end

local function ranks()
	local p = profile()
	local steps, near = K.Ranks.Steps, C.RankWithinShifts
	for i = 2, #steps do
		local step = steps[i]
		for _, left in { near + 1, near, 1 } do
			p.shifts[Role.Host] = step.At - left
			local ctx = context(p)
			assert(ctx.nextRank == step.Name and ctx.shiftsToRank == left, step.Name)
			assert((weekly(G.ensure(nil, now(), ctx), W.Rank) ~= nil) == (left <= near), step.Name)
		end
	end
	p.shifts[Role.Host] = steps[2].At
	assert(weekly(G.ensure(nil, now(), context(p)), W.Rank) == nil, "new crew")
	p.shifts[Role.Host] = steps[3].At - 1
	p.shifts[Role.Server] = steps[2].At - near
	assert(context(p).nextRank == steps[3].Name, "nearest ladder")
	p.shifts[Role.Host] = steps[#steps].At
	p.shifts[Role.Server] = 0
	local ctx = context(p)
	assert(ctx.nextRank == steps[2].Name and weekly(G.ensure(nil, now(), ctx), W.Rank) == nil, "max and new")
	for _, role in K.Ranks.Roles do
		p.shifts[role] = steps[#steps].At
	end
	assert(context(p).nextRank == nil, "all max")
end
ranks()

local function drawSeed(ctx: Types.Ctx, id: string): number?
	-- Search a bounded range of synthetic user IDs for a natural draw.
	for seed = 1, 100 do
		ctx.seed = seed
		local slot = G.ensure(nil, now(), ctx).tonight.slots[N.Slot.Work]
		if slot ~= nil and slot.goals[1].id == id then
			return seed
		end
	end
	return nil
end
local function eligibility()
	local locks = Locks.new(K.RoleLocks, P)
	for id, role in { [T.Mix] = Role.Bartender, [T.Play] = Role.Dj } do
		local key = assert(locks.keyOf(role))
		local p = profile()
		local locked = context(p)
		assert(#G.ensure(nil, now(), locked).week.goals == C.WeekGoals - 1, "short weekly pool")
		assert(drawSeed(locked, id) == nil and drawSeed(context(p, true), id) ~= nil, "locked or staff " .. role)
		local chips = context(p)
		chips.roles = assert(C.Tonight[id].hintChips, id)
		assert(drawSeed(chips, id) == nil and weekly(G.ensure(nil, now(), chips), W.Set) == nil, "station alone " .. id)
		p.balance = K.RoleLocks[key].Moon
		local s = P.session(key, p, true)
		assert(locks.unlock(s, key, R))
		assert(table.find(roles.usable(P.view(s, R), false, s), role) == nil, "pending")
		local refused = P.merge(profile(), s.ledger, R)
		assert(drawSeed(context(refused), id) == nil, "refused")
		local opened = context(P.merge(p, s.ledger, R))
		assert(drawSeed(opened, id) ~= nil, "saved unlock")
		p.passes[key] = true
		assert(drawSeed(context(p), id) ~= nil, "pass")
		local first = G.ensure(nil, now(), locked)
		local later = now() + C.Day.WeekDays * K.DaySeconds
		local eligible = G.ensure(first, later, opened)
		assert((weekly(eligible, W.Set) ~= nil) == (role == Role.Dj), "weekly DJ role")
		local swapped = false
		for seed = 1, 100 do
			locked.seed, opened.seed = seed, seed
			local state = G.ensure(nil, now(), locked)
			local before = Sections.copy(state)
			assert(Sections.equal(before, G.ensure(state, now(), opened)), "no redraw")
			local _, ok = G.swap(state, N.Slot.Work, now(), opened)
			if ok and work(state).id == id then
				swapped = true
				break
			end
		end
		assert(swapped, "swap to " .. id)
	end
end
eligibility()
local mixStat, deckStat = Work.JobStat.Mix, Work.JobStat.Decks
for _, stats in { { [mixStat] = 1, [deckStat] = 1 }, { [mixStat] = 2 }, {} } do
	assert(assert(Grant.of({ kind = Api.Kind.Job, stats = stats })).jobStat == nil, "ambiguous job")
end
assert(assert(Grant.of({ kind = Api.Kind.Shift, stats = { [mixStat] = 1 } })).jobStat == nil, "non-job")
print("PASS roster, locks, swaps and rank boundaries")

local scope = Scope.new()
local states: { [Player]: State.State } = {}
local function stateOf(player: Player): State.State?
	return states[player]
end
local runtime: Runtime.Runtime
local function grant(player: Player, _s: State.State, ok: boolean, e: any): boolean
	assert(ok, "landed grant")
	runtime.landed(player, e)
	return true
end
runtime = Runtime.new({
	api = Api,
	canGiftMoon = false,
	Rules = P,
	R = R,
	Catalogue = Catalogue,
	now = now,
	usable = roles.usable,
	ranksOf = roles.ranksOf,
	stateOf = stateOf,
	viewOf = function(_, s)
		return P.view(s.session, R)
	end,
	isStaff = guest,
	grant = grant,
	changed = function() end,
	say = unexpected,
})
local start: Roles.Start =
	{ H = {}, watch = function() end, scope = scope, stateOf = stateOf, grant = grant, toast = function() end }
local run = GoalsRun.new(rules, {
	api = {
		Kind = Api.Kind,
		goal = Api.goal,
		grantFixed = Api.grantFixed,
		grantPlay = Api.grantPlay,
		section = Api.section,
		setSection = function(player, name, data)
			Api.setSection(player, name, data)
		end,
		read = Api.read,
	},
	now = now,
	daySeconds = K.DaySeconds,
	sets = sets,
	flightStats = K.SkyCounters,
	playersAt = function()
		return {}
	end,
	isFriend = guest,
	publish = function() end,
	setWork = function() end,
	spawn = function(fn)
		fn()
	end,
	say = unexpected,
})
scope:add(Api.granted:Connect(run.granted))
scope:add(Api.stat:Connect(run.stat))

local function join(p: any, seed: number): Player
	local player = ({ UserId = seed, Name = tostring(seed) } :: unknown) :: Player
	local state = State.new(P.session("session" .. tostring(seed), p, true))
	state.ready = true
	states[player] = state
	assert(run.load(player))
	return player
end
local function saved(player: Player): any
	local session = states[player].session
	return P.merge(session.stored, session.ledger, R)
end
local function rows(player: Player): Types.State
	return saved(player).sections[N.Section.Saved][N.Field.State]
end
local function leave(player: Player)
	run.leave(player)
	states[player] = nil
end

local shift = Work.ShiftEvent
local function worker(id: string, role: string): Player
	local p = profile()
	p.unlocked[role] = true
	local seed = assert(drawSeed(context(p), id))
	local player = join(p, seed)
	assert(work(rows(player)).id == id, id)
	roles.handle(start, player, shift.ClockIn, role)
	roles.handle(start, player, shift.Job, nil)
	roles.handle(start, player, shift.Job, Work.JobStat.Carry)
	assert(work(rows(player)).have == 0, "generic and carry")
	local stat = assert(C.Tonight[id].stat, id)
	local session = states[player].session
	local before = #session.ledger.entries
	roles.handle(start, player, shift.Job, stat)
	assert(work(rows(player)).have == 1, "one matching job")
	if R.goals ~= nil then
		assert(#session.ledger.entries == before + 2, "one job, one goal operation")
	end
	run.stat(player, stat, 1, { token = "parallel", at = now() })
	assert(work(rows(player)).have == 1, "stat alone")
	return player
end

local function verifySet()
	local dj = worker(T.Play, Role.Dj)
	local other = worker(T.Mix, Role.Bartender)
	local source = { token = "rating", at = now() - 1 }
	run.song(dj, source)
	run.stat(dj, Mix.Stat.GreatSets, 1, source)
	assert(not assert(weekly(rows(dj), W.Set)).done, "only rated events")
	local before = saved(dj).balance
	run.setRated(dj, source)
	run.setRated(dj, source)
	local result = saved(dj)
	if R.goals ~= nil then
		local entries = states[dj].session.ledger.entries
		local rating = entries[#entries].goal
		assert(rating.context.now == source.at and rating.event.role == nil, "ledger retains roleless source time")
	end
	assert(assert(weekly(rows(dj), W.Set)).done and result.balance == before + C.Points.Week, "set pays once")
	assert(work(rows(other)).have == 1 and weekly(rows(other), W.Set) == nil, "isolated worker")
	local snapshot = rows(dj)
	leave(dj)
	result.unlocked[Role.Dj] = nil
	local back = join(result, dj.UserId)
	assert(Sections.equal(rows(back), snapshot), "saved rows and counts survive lost eligibility")
	leave(back)
	leave(other)
end
local function promotion()
	local p = profile()
	p.shifts[Role.Host] = K.Ranks.Steps[2].At - 1
	local player = join(p, 1)
	assert(not assert(weekly(rows(player), W.Rank)).done, "rank pending")
	local before = saved(player).balance
	roles.handle(start, player, shift.ClockIn, Role.Host)
	roles.handle(start, player, shift.ClockOut, Work.ClockOutWhy.Completed)
	local result = saved(player)
	assert(assert(weekly(rows(player), W.Rank)).done, "rank grant")
	assert(result.balance == before + K.Earn.Shift + K.Ranks.UpMoon + C.Points.Week, "promotion pays once")
	leave(player)
end
assert(R.goals == nil, "snapshot default")
verifySet()
promotion()
print("PASS snapshot job, rated set and promotion")
R.goals = Ledger
verifySet()
promotion()
print("PASS ledger job, rated set and promotion")
scope:clean()
