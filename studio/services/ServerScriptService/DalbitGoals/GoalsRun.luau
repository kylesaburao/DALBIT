--!strict
-- GoalsRun: the retention runtime's logic for each player (brief 61 item 45): their goals' state, every ProfileApi signal
-- turned into a goal event, every reward paid, the state saved and published. Pure Luau, no Roblox API: ProfileApi, the
-- clock, the table's players, the friendship check, the publishing and the spawner are all passed in, so the offline tests
-- drive it with stand-ins. Goals.server wires it. ModuleScript at ServerScriptService.DalbitGoals.GoalsRun.
--
--   GoalsRun.reasons                   the warnings' reasons (each said once)
--   GoalsRun.new(rules, deps) -> Run
--   run.load(player) -> boolean     the player's state read from their "goals" section (a new player starts FIRST NIGHT:
--                                   no section and no meals), TONIGHT and THIS WEEK drawn, milestones paid, then saved and
--                                   published; false (said once) while ProfileApi.read has no view yet. Idempotent. Every
--                                   other entry point loads first, so a signal before load still counts
--   run.granted(player, grant)      a ProfileApi.granted payload: its event to GoalRules.apply, FirstNightRules.apply, then
--                                   the milestones; a Meal at a table also checks WITH FRIENDS (once per meal)
--   run.stat(player, stat, delta)   a ProfileApi.stat payload: the first count of a sky car stat (deps.flightStats) pays that
--                                   one-time goal (FlightRules) with a toast, then the stat is an event as any other
--   run.fed(worker, diner, ticket)   a ProfileApi.fed payload, credited to the worker only
--   run.purchased(player, currency, gift, paymentId?)   a ProfileApi.purchased payload
--   run.song(player)                a danced ECLIPSE song (GoalsDance): a Song event
--   run.setRated(player)            a set rated GOOD or better (DalbitMix): a Set event
--   run.request(player, action, slot?, shownDay?)   an admitted request (GoalsRequests.admit): SWAP a TONIGHT slot, or HIDE the pill
--   run.leave(player)               drops the player's state; every change was saved as it happened
-- Every goal, FIRST NIGHT, NIGHTS OUT and set reward is paid with api.grantFixed (never multiplied), WITH FRIENDS with
-- api.grantPlay. The saved section is { state, hidden, flight, purchases? } (GoalsNames.Field). Types: Deps, Run.
local GoalsContext = require("./GoalsContext")
local GoalsFriends = require("./GoalsFriends")
local GoalsSignals = require("./GoalsSignals")
local GoalsText = require("./GoalsText")
local GoalsTypes = require("./GoalsTypes")

type Who = GoalsTypes.Who
type Rules = GoalsTypes.Rules
type State = GoalsTypes.State
type Event = GoalsSignals.Event

export type Deps = {
	api: GoalsTypes.Api,
	now: () -> number,
	daySeconds: number,
	sets: GoalsContext.Sets,
	flightStats: { [string]: string }, -- GoalsNames.Flight -> stat (Kit.Profile.SkyCounters)
	playersAt: (tableKey: string) -> { Who },
	isFriend: (a: Who, b: Who) -> boolean,
	publish: (player: Who, payload: GoalsTypes.Payload) -> (),
	setWork: (player: Who, text: string, id: string?) -> (),
	spawn: (fn: () -> ()) -> (),
	say: (reason: string, message: string) -> (),
}

export type Run = {
	load: (player: Who) -> boolean,
	granted: (player: Who, grant: GoalsTypes.Grant) -> (),
	stat: (player: Who, stat: string, delta: number) -> (),
	fed: (worker: Who, diner: Who, ticket: number) -> (),
	purchased: (player: Who, currency: string, gift: boolean, paymentId: string?) -> (),
	song: (player: Who) -> (),
	setRated: (player: Who) -> (),
	request: (player: Who, action: string, slot: string?, shownDay: number?) -> (),
	leave: (player: Who) -> (),
}

type Entry = { state: State, hidden: boolean, flight: { [string]: boolean }, purchases: { [string]: boolean } }
type Reward = { id: string, points: number, word: string }

local GoalsRun = {}

-- the warnings' reasons, each said once
local REASON = table.freeze({
	NoView = "noview",
	Decode = "decode",
	Meals = "meals",
	Umbra = "umbra",
	Friends = "friends",
	Swap = "swap",
	Stale = "stale",
	Pay = "pay:",
})

local function append(into: { Reward }, more: { Reward })
	for _, r in more do
		table.insert(into, r)
	end
end

-- a saved state that is this format's, or nil
local function decode(rules: Rules, raw: unknown): State?
	if type(raw) ~= "table" then
		return nil
	end
	local t = raw :: { [string]: unknown }
	if
		t.v ~= rules.Config.Version
		or type(t.tonight) ~= "table"
		or type(t.week) ~= "table"
		or type(t.milestones) ~= "table"
	then
		return nil
	end
	return raw :: State
end

function GoalsRun.new(rules: Rules, deps: Deps): Run
	local api, N, C = deps.api, rules.Names, rules.Config
	local entries: { [Who]: Entry } = {}
	type Input = { at: number, event: Event?, grantId: string?, paymentId: string? }
	local pending: { [Who]: { Input } } = {}
	local bufferedIds: { [Who]: { [string]: boolean } } = {}
	local countedStats: { [string]: boolean } = {}
	-- Daily already consumes the absolute nights count. Forward only stats a goal or flight reads.
	for _, definitions in { C.Tonight, C.Week, C.First } do
		for _, def in definitions do
			if def.stat ~= nil then
				countedStats[def.stat] = true
			end
		end
	end
	for _, name in deps.flightStats do
		countedStats[name] = true
	end
	local meals: { [Who]: { [string]: boolean } } = {}

	local function context(player: Who, view: GoalsTypes.View, at: number): GoalsTypes.Ctx
		return GoalsContext.build(rules, view, player.UserId, at, deps.daySeconds, deps.sets)
	end

	local function publish(player: Who, entry: Entry)
		deps.publish(player, GoalsText.payload(rules, entry.state, entry.hidden))
	end

	local function save(player: Who, entry: Entry)
		api.setSection(player, N.Section.Saved, {
			[N.Field.State] = entry.state,
			[N.Field.Hidden] = entry.hidden,
			[N.Field.Flight] = entry.flight,
			[N.Field.Purchases] = if next(entry.purchases) ~= nil then entry.purchases else nil,
		})
		publish(player, entry)
		local workText, workId = GoalsText.work(rules, entry.state)
		deps.setWork(player, workText, workId)
	end

	local function pay(player: Who, rewards: { Reward })
		for _, r in rewards do
			if not api.grantFixed(player, r.id, r.points, r.word) then
				deps.say(REASON.Pay .. r.id, "DalbitGoals.GoalsRun: ProfileApi refused the reward " .. r.id)
			end
		end
	end

	-- the lifetime rewards the profile's figures now earn (NIGHTS OUT; the sets, with `extra` cards the album may not hold yet)
	local function milestones(state: State, view: GoalsTypes.View, extra: string?): { Reward }
		local rewards: { Reward } = {}
		local _, nights = rules.MilestoneRules.nightsOut(state.milestones, view.nightsOut)
		append(rewards, nights)
		local album = table.clone(view.album)
		if extra ~= nil then
			table.insert(album, extra)
		end
		local _, sets = rules.MilestoneRules.sets(state.milestones, album, deps.sets)
		append(rewards, sets)
		return rewards
	end

	local function restore(player: Who, view: GoalsTypes.View, at: number, interimMeals: number): Entry
		local section = api.section(player, N.Section.Saved)
		local state: State? = nil
		local hidden = false
		local flight = rules.FlightRules.new()
		if section ~= nil then
			state = decode(rules, section[N.Field.State])
			hidden = section[N.Field.Hidden] == true
			flight = rules.FlightRules.decode(section[N.Field.Flight])
			if state == nil then
				deps.say(
					REASON.Decode,
					"DalbitGoals.GoalsRun: a saved goals section is not this format, goals start afresh"
				)
			end
		end
		if view.umbraFound == nil then
			deps.say(
				REASON.Umbra,
				"DalbitGoals.GoalsRun: ProfileApi.read gives no umbraFound, the UMBRA goal is not offered"
			)
		end
		local ctx = context(player, view, at)
		local fresh = rules.GoalRules.ensure(state, ctx.now, ctx)
		if section == nil then
			if type(view.meals) == "number" then
				fresh.first =
					rules.FirstNightRules.start({ hasSection = false, meals = math.max(0, view.meals - interimMeals) })
			else
				deps.say(
					REASON.Meals,
					"DalbitGoals.GoalsRun: ProfileApi.read gives no meals count, FIRST NIGHT does not start"
				)
			end
		end
		local paid = if section ~= nil then section[N.Field.Purchases] else nil
		return {
			state = fresh,
			hidden = hidden,
			flight = flight,
			purchases = if type(paid) == "table" then paid else {},
		}
	end

	local function apply(player: Who, entry: Entry, input: Input, view: GoalsTypes.View, rewards: { Reward })
		local event = input.event
		if event == nil then
			return
		end
		local id = input.paymentId
		if id ~= nil then
			if entry.purchases[id] then
				return
			end
			entry.purchases[id] = true
		end
		if event.stat ~= nil then
			local _, flight = rules.FlightRules.apply(entry.flight, deps.flightStats, event.stat, event.delta)
			append(rewards, flight)
		end
		local state = entry.state
		local ctx = context(player, view, input.at)
		rules.GoalRules.ensure(state, ctx.now, ctx)
		local _, earned = rules.GoalRules.apply(state, event, ctx)
		append(rewards, earned)
		if state.first ~= nil then
			local _, first = rules.FirstNightRules.apply(state.first, event)
			append(rewards, first)
		end
		if event.item ~= nil then
			append(rewards, milestones(state, view, event.item))
		end
	end

	-- A failed read still permits earnings. With a backing store, only a successful read or merge can initialize this section.
	-- Replay in signal order before advancing the draw to today and publishing the whole batch.
	local function receive(player: Who, input: Input?): Entry?
		local entry = entries[player]
		if entry ~= nil and input == nil then
			return entry
		end
		local view = api.read(player)
		local queue: { Input } = pending[player] or {}
		local deferred = view == nil or (view.authoritative == false and view.sessionOnly ~= true)
		if input ~= nil then
			if deferred and input.grantId ~= nil then
				local ids: { [string]: boolean } = bufferedIds[player] or {}
				if ids[input.grantId] then
					return nil
				end
				ids[input.grantId] = true
				bufferedIds[player] = ids
			end
			table.insert(queue, input)
		end
		if view == nil or deferred then
			pending[player] = queue
			deps.say(REASON.NoView, "DalbitGoals.GoalsRun: awaiting saved progress, goal events queued")
			return nil
		end
		pending[player] = nil
		bufferedIds[player] = nil
		local now = deps.now()
		if entry == nil then
			local interimMeals = 0
			for _, signal in queue do
				if signal.event ~= nil and signal.event.kind == N.Kind.Meal then
					interimMeals += 1
				end
			end
			entry = restore(player, view, if #queue > 0 then queue[1].at else now, interimMeals)
			entries[player] = entry
		end
		local rewards = milestones(entry.state, view, nil)
		for _, signal in queue do
			apply(player, entry, signal, view, rewards)
		end
		rules.GoalRules.ensure(entry.state, now, context(player, view, now))
		pay(player, rewards)
		save(player, entry)
		return entry
	end

	local function withFriends(player: Who, grant: GoalsTypes.Grant)
		local seen: { [string]: boolean } = meals[player] or {}
		local tableKey = grant.tableKey
		if tableKey == nil or seen[grant.id] then
			return
		end
		meals[player] = seen
		seen[grant.id] = true
		deps.spawn(function()
			local others: { Who } = {}
			for _, other in deps.playersAt(tableKey) do
				if other ~= player then
					table.insert(others, other)
				end
			end
			local friend = GoalsFriends.anyFriend(others, function(other: Who): boolean
				return deps.isFriend(player, other)
			end, deps.say)
			if friend and meals[player] == seen then
				local F = C.Friends
				if not api.grantPlay(player, string.format(F.Id, grant.id), F.Points, F.Word) then
					deps.say(REASON.Friends, "DalbitGoals.GoalsRun: ProfileApi refused a WITH FRIENDS grant")
				end
			end
		end)
	end

	local run = {} :: Run

	function run.load(player: Who): boolean
		return receive(player, nil) ~= nil
	end

	function run.granted(player: Who, grant: GoalsTypes.Grant)
		local event = GoalsSignals.eventOfGrant(rules, api.Kind, grant)
		if event == nil and grant.kind ~= api.Kind[N.Grant.Daily] then
			return
		end
		receive(player, { at = deps.now(), event = event, grantId = grant.id })
		if grant.kind == api.Kind[N.Grant.Meal] then
			withFriends(player, grant)
		end
	end

	function run.stat(player: Who, stat: string, delta: number)
		if countedStats[stat] ~= true then
			return
		end
		local event = GoalsSignals.eventOfStat(rules, stat, delta)
		if event ~= nil then
			receive(player, { at = deps.now(), event = event })
		end
	end

	function run.fed(worker: Who, diner: Who, _ticket: number)
		local event = GoalsSignals.eventOfDelivery(rules, worker, diner)
		if event then
			receive(worker, { at = deps.now(), event = event })
		end
	end

	function run.purchased(player: Who, currency: string, gift: boolean, paymentId: string?)
		local event = GoalsSignals.eventOfPurchase(rules, currency, gift)
		if event ~= nil then
			receive(player, { at = deps.now(), event = event, paymentId = paymentId })
		end
	end

	function run.song(player: Who)
		receive(player, { at = deps.now(), event = GoalsSignals.eventOfSong(rules) })
	end

	function run.setRated(player: Who)
		receive(player, { at = deps.now(), event = GoalsSignals.eventOfSet(rules) })
	end

	function run.request(player: Who, action: string, slot: string?, shownDay: number?)
		local entry = receive(player, nil)
		if entry == nil then
			return
		end
		if action == N.Action.Hide then
			entry.hidden = true
			save(player, entry)
		elseif action == N.Action.Swap and slot ~= nil then
			local view = api.read(player)
			if view == nil then
				return
			end
			local ctx = context(player, view, deps.now())
			-- A request can outlive its draw even if another event advanced the server first.
			local today = rules.GoalRules.dayKey(ctx.now, ctx.daySeconds)
			if entry.state.tonight.day ~= today or shownDay ~= today then
				deps.say(REASON.Stale, "DalbitGoals.GoalsRun: refreshed an expired SWAP without spending it")
				if entry.state.tonight.day ~= today then
					rules.GoalRules.ensure(entry.state, ctx.now, ctx)
					save(player, entry)
				else
					publish(player, entry)
				end
				return
			end
			local _, ok = rules.GoalRules.swap(entry.state, slot, ctx.now, ctx)
			if ok then
				save(player, entry)
			else
				deps.say(
					REASON.Swap,
					"DalbitGoals.GoalsRun: a SWAP was refused (done, already swapped, or nothing else to draw)"
				)
			end
		end
	end

	function run.leave(player: Who)
		entries[player] = nil
		pending[player] = nil
		bufferedIds[player] = nil
		meals[player] = nil
	end

	return run
end

GoalsRun.reasons = REASON

return table.freeze(GoalsRun)
