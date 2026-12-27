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
-- Ledger sessions submit immutable events. A refresh replaces the projection without saving.
-- Legacy sessions pay fixed rewards with api.grantFixed, WITH FRIENDS with
-- api.grantPlay. The saved section is { state, hidden, flight, purchases? } (GoalsNames.Field). Types: Deps, Run.
local Sections = require("../../ReplicatedStorage/DalbitProfile/ProfileSections")
local Ledger = require("../../ReplicatedStorage/DalbitGoals/GoalLedger")
local Decode = require("../../ReplicatedStorage/DalbitGoals/GoalDecode")
local GoalsContext = require("./GoalsContext")
local GoalsFriends = require("./GoalsFriends")
local GoalsSignals = require("./GoalsSignals")
local GoalsText = require("./GoalsText")
local GoalsTypes = require("./GoalsTypes")

type Source = GoalsTypes.Source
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
	refresh: (player: Who) -> (),
	granted: (player: Who, grant: GoalsTypes.Grant) -> (),
	stat: (player: Who, stat: string, delta: number, source: Source?) -> (),
	fed: (worker: Who, diner: Who, ticket: number, source: Source?) -> (),
	purchased: (player: Who, currency: string, gift: boolean, paymentId: string?, source: Source?) -> (),
	song: (player: Who, source: Source?) -> (),
	setRated: (player: Who, source: Source?) -> (),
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

function GoalsRun.new(rules: Rules, deps: Deps): Run
	local api, N, C = deps.api, rules.Names, rules.Config
	local entries: { [Who]: Entry } = {}
	-- Last successful deliveries belong to this run and session, independent of private saves.
	type Display = { session: string?, payload: GoalsTypes.Payload?, text: string?, id: string? }
	local sent: { [Who]: Display } = {}
	type Input = {
		sourceAt: number?, -- a deferred rating targets its original period only in ledger mode
		at: number,
		event: Event?,
		grantId: string?,
		paymentId: string?,
		token: string?,
		swap: string?,
		hide: boolean?,
		context: GoalsTypes.Ctx?,
	}
	local accepted: { [Who]: { [string]: boolean } } = {}
	local sessions: { [Who]: string } = {}
	local closed: { [Who]: boolean } = {}
	setmetatable(closed, { __mode = "k" })
	local serial = 0
	local pending: { [Who]: { Input } } = {}
	local bufferedIds: { [Who]: { [string]: boolean } } = {}
	local countedStats: { [string]: boolean } = {}
	-- Daily already consumes the absolute nights count. Forward only stats a goal or flight reads.
	for _, definitions in { C.Tonight, C.Week, C.First } do
		for _, def in definitions do
			if def.stat ~= nil and table.find(def.kinds, N.Kind.Stat) ~= nil then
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

	local function needsInitialDisplay(player: Who): boolean
		local last = sent[player]
		return last.payload == nil or last.text == nil
	end

	local function display(player: Who, entry: Entry, forceReply: boolean?)
		local last = assert(sent[player], "missing goals display session")
		local payload = GoalsText.payload(rules, entry.state, entry.hidden)
		if forceReply == true or not Sections.equal(payload, last.payload) then
			local snapshot = Sections.copy(payload)
			deps.publish(player, payload)
			last.payload = snapshot
		end
		local text, id = GoalsText.work(rules, entry.state)
		if text ~= last.text or id ~= last.id then
			deps.setWork(player, text, id)
			last.text, last.id = text, id
		end
	end

	local function save(player: Who, entry: Entry, forceReply: boolean?)
		api.setSection(player, N.Section.Saved, {
			[N.Field.State] = entry.state,
			[N.Field.Hidden] = entry.hidden,
			[N.Field.Flight] = entry.flight,
			[N.Field.Purchases] = if next(entry.purchases) ~= nil then entry.purchases else nil,
		})
		display(player, entry, forceReply)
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

	local function restore(player: Who, view: GoalsTypes.View, at: number, interimMeals: number): Entry?
		local section = api.section(player, N.Section.Saved)
		local state: State? = nil
		local hidden = false
		local flight = rules.FlightRules.new()
		if section ~= nil then
			local ok, decoded = pcall(Decode.read, section)
			if not ok or Ledger.marked(section) then
				deps.say(REASON.Decode, "DalbitGoals.GoalsRun: refusing incompatible section")
				return nil
			end
			state = decoded.state
			hidden = decoded.hidden
			flight = decoded.flight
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

	local function projection(player: Who): Decode.Section?
		local raw = api.section(player, N.Section.Saved)
		return if raw ~= nil and raw.pendingPaid == nil then Decode.read(raw) else nil
	end

	local function refresh(player: Who): Entry?
		local page = projection(player)
		if page == nil then
			return nil
		end
		local entry: Entry =
			{ state = page.state, hidden = page.hidden, flight = page.flight, purchases = page.purchases }
		entries[player] = entry
		display(player, entry)
		return entry
	end

	-- The source set lasts for one active player. Persisted witnesses belong to unfinished rows only.
	local function submit(player: Who, view: GoalsTypes.View, signal: Input, interim: number): boolean
		local goal = assert(api.goal, "missing Profile goal capability")
		local session = assert(view.sessionId, "missing goal session")
		local token = signal.token
		if token == nil then
			if signal.event ~= nil then
				deps.say(REASON.Decode, "DalbitGoals.GoalsRun: missing event source")
				return false
			end
			serial += 1
			token = string.format("%s:request:%d", session, serial)
		end
		local album = table.clone(view.album)
		if signal.event ~= nil and signal.event.item ~= nil then
			table.insert(album, signal.event.item)
		end
		local op = Ledger.bind(projection(player), {
			token = assert(token, "missing operation key"),
			context = signal.context or context(player, view, signal.sourceAt or signal.at),
			event = signal.event,
			paymentId = signal.paymentId,
			swap = signal.swap,
			hide = signal.hide,
			meals = math.max(0, view.meals - interim),
			nights = view.nightsOut,
			album = album,
			sets = deps.sets,
			flightStats = deps.flightStats,
		})
		if signal.swap ~= nil and op.replacement == nil then
			deps.say(REASON.Swap, "DalbitGoals.GoalsRun: unavailable SWAP")
			return false
		end
		if not goal(player, op) then
			deps.say(REASON.Pay, "DalbitGoals.GoalsRun: profile refused goal operation")
			return false
		end
		return true
	end

	local function ledgerReceive(player: Who, view: GoalsTypes.View, queue: { Input }): Entry?
		local session = assert(view.sessionId, "missing goal session")
		sessions[player] = session
		local sources: { [string]: boolean } = accepted[player] or {}
		accepted[player] = sources
		local interim = 0
		for _, signal in queue do
			if signal.event ~= nil and signal.event.kind == N.Kind.Meal then
				interim += 1
			end
		end
		local now = deps.now()
		local today = rules.GoalRules.dayKey(now, deps.daySeconds)
		local page = projection(player)
		local advance = page == nil or page.state.tonight.day < today
		if #queue == 0 and entries[player] ~= nil and not advance then
			if needsInitialDisplay(player) then
				return refresh(player)
			end
			return entries[player]
		end
		for _, signal in queue do
			local key = signal.token
			if key ~= nil and sources[key] then
				continue
			end
			if submit(player, view, signal, interim) and key ~= nil then
				sources[key] = true
			end
		end
		if #queue == 0 or rules.GoalRules.dayKey(queue[#queue].at, deps.daySeconds) < today then
			submit(player, view, { at = now }, interim)
		end
		return refresh(player)
	end

	-- A failed read still permits earnings. With a backing store, only a successful read or merge can initialize this section.
	-- Replay in signal order before advancing the draw to today and publishing the whole batch.
	local function receive(player: Who, input: Input?): Entry?
		if closed[player] then
			return nil
		end
		local entry: Entry? = entries[player]
		if entry ~= nil and input == nil and sessions[player] == nil then
			if needsInitialDisplay(player) then
				display(player, entry)
			end
			return entry
		end
		local view = api.read(player)
		local queue: { Input } = pending[player] or {}
		local deferred = view == nil or (view.authoritative == false and view.sessionOnly ~= true)
		if input ~= nil then
			if view ~= nil and view.goalLedger == true then
				if input.event ~= nil and input.event.kind == N.Kind.Delivery and input.token ~= nil then
					input.token = assert(view.sessionId, "missing delivery session") .. ":" .. input.token
				end
				local original = context(player, view, input.sourceAt or input.at)
				original.roles = table.clone(original.roles)
				input.context = original
				if input.token ~= nil and (#input.token == 0 or #input.token > Decode.MaxToken) then
					deps.say(REASON.Decode, "DalbitGoals.GoalsRun: invalid source length")
					return nil
				end
			end
			if
				not deferred
				and view ~= nil
				and view.goalLedger == true
				and input.token ~= nil
				and accepted[player] ~= nil
				and accepted[player][input.token]
			then
				return entry
			end
			local bufferedId = if view ~= nil and view.goalLedger == true then input.token else input.grantId
			if deferred and bufferedId ~= nil then
				local ids: { [string]: boolean } = bufferedIds[player] or {}
				if ids[bufferedId] then
					return nil
				end
				ids[bufferedId] = true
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
		local last = sent[player]
		if last == nil or last.session ~= view.sessionId then
			sent[player] = { session = view.sessionId }
		end
		if view.goalLedger == true then
			return ledgerReceive(player, view, queue)
		end
		local now = deps.now()
		if entry == nil then
			local interimMeals = 0
			for _, signal in queue do
				if signal.event ~= nil and signal.event.kind == N.Kind.Meal then
					interimMeals += 1
				end
			end
			entry = restore(player, view, if #queue > 0 then queue[1].at else now, interimMeals)
		end
		if entry == nil then
			return nil
		end
		entries[player] = entry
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
		if closed[player] or tableKey == nil or seen[grant.id] then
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

	function run.refresh(player: Who)
		local session = sessions[player]
		if session == nil then
			return
		end
		local view = api.read(player)
		if view ~= nil and view.sessionId == session and view.goalLedger == true then
			refresh(player)
		end
	end
	function run.load(player: Who): boolean
		return receive(player, nil) ~= nil
	end

	function run.granted(player: Who, grant: GoalsTypes.Grant)
		local event = GoalsSignals.eventOfGrant(rules, api.Kind, grant)
		if event == nil and grant.kind ~= api.Kind[N.Grant.Daily] then
			return
		end
		receive(
			player,
			{ at = grant.at or deps.now(), event = event, grantId = grant.id, token = grant.kind .. ":" .. grant.id }
		)
		if grant.kind == api.Kind[N.Grant.Meal] then
			withFriends(player, grant)
		end
	end

	function run.stat(player: Who, stat: string, delta: number, source: Source?)
		if countedStats[stat] ~= true then
			return
		end
		local event = GoalsSignals.eventOfStat(rules, stat, delta)
		if event ~= nil then
			receive(player, {
				at = if source ~= nil then source.at else deps.now(),
				event = event,
				token = if source ~= nil then N.Kind.Stat .. ":" .. stat .. ":" .. source.token else nil,
			})
		end
	end

	function run.fed(worker: Who, diner: Who, ticket: number, source: Source?)
		local event = GoalsSignals.eventOfDelivery(rules, worker, diner)
		if event ~= nil then
			receive(worker, {
				at = if source ~= nil then source.at else deps.now(),
				event = event,
				token = N.Kind.Delivery .. ":" .. tostring(ticket),
			})
		end
	end

	function run.purchased(player: Who, currency: string, gift: boolean, paymentId: string?, source: Source?)
		local event = GoalsSignals.eventOfPurchase(rules, currency, gift)
		if event ~= nil then
			receive(player, {
				at = if source ~= nil then source.at else deps.now(),
				event = event,
				paymentId = paymentId,
				token = if paymentId ~= nil then paymentId elseif source ~= nil then source.token else nil,
			})
		end
	end

	function run.song(player: Who, source: Source?)
		receive(player, {
			at = if source ~= nil then source.at else deps.now(),
			event = GoalsSignals.eventOfSong(rules),
			token = if source ~= nil then N.Kind.Song .. ":" .. source.token else nil,
		})
	end

	function run.setRated(player: Who, source: Source?)
		receive(player, {
			at = deps.now(),
			sourceAt = if source ~= nil then source.at else nil,
			event = GoalsSignals.eventOfSet(rules),
			token = if source ~= nil then N.Kind.Set .. ":" .. source.token else nil,
		})
	end

	function run.request(player: Who, action: string, slot: string?, shownDay: number?)
		local entry = receive(player, nil)
		if entry == nil then
			return
		end
		if sessions[player] ~= nil then
			if action == N.Action.Hide then
				receive(player, { at = deps.now(), hide = true })
			elseif action == N.Action.Swap and slot ~= nil then
				if shownDay ~= entry.state.tonight.day then
					deps.say(REASON.Stale, "DalbitGoals.GoalsRun: stale SWAP")
					display(player, entry, true)
					return
				end
				receive(player, { at = deps.now(), swap = slot })
			end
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
					save(player, entry, true)
				else
					display(player, entry, true)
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
		if sessions[player] ~= nil then
			closed[player] = true
		end
		accepted[player] = nil
		sessions[player] = nil
		entries[player] = nil
		sent[player] = nil
		pending[player] = nil
		bufferedIds[player] = nil
		meals[player] = nil
	end

	return run
end

GoalsRun.reasons = REASON

return table.freeze(GoalsRun)
