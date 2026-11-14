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
--   run.purchased(player, currency, gift)   a ProfileApi.purchased payload
--   run.song(player)                a danced ECLIPSE song (GoalsDance): a Song event
--   run.setRated(player)            a set rated GOOD or better (DalbitMix): a Set event
--   run.request(player, action, slot?)   an admitted request (GoalsRequests.admit): SWAP a TONIGHT slot, or HIDE the pill
--   run.leave(player)               drops the player's state; every change was saved as it happened
-- Every goal, FIRST NIGHT, NIGHTS OUT and set reward is paid with api.grantFixed (never multiplied), WITH FRIENDS with
-- api.grantPlay. The saved section is { state, hidden, flight } (GoalsNames.Field). Types: Deps, Run.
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
	purchased: (player: Who, currency: string, gift: boolean) -> (),
	song: (player: Who) -> (),
	setRated: (player: Who) -> (),
	request: (player: Who, action: string, slot: string?) -> (),
	leave: (player: Who) -> (),
}

type Entry = { state: State, hidden: boolean, flight: { [string]: boolean }, meals: { [string]: boolean } }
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

	local function context(player: Who, view: GoalsTypes.View): GoalsTypes.Ctx
		return GoalsContext.build(rules, view, player.UserId, deps.now(), deps.daySeconds, deps.sets)
	end

	local function save(player: Who, entry: Entry)
		api.setSection(player, N.Section.Saved, {
			[N.Field.State] = entry.state,
			[N.Field.Hidden] = entry.hidden,
			[N.Field.Flight] = entry.flight,
		})
		deps.publish(player, GoalsText.payload(rules, entry.state, entry.hidden))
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

	local function settle(player: Who, entry: Entry, rewards: { Reward })
		pay(player, rewards)
		save(player, entry)
	end

	local function entryOf(player: Who): Entry?
		local entry = entries[player]
		if entry ~= nil then
			return entry
		end
		local view = api.read(player)
		if view == nil then
			deps.say(
				REASON.NoView,
				"DalbitGoals.GoalsRun: ProfileApi.read has no view yet, a goal signal is not counted"
			)
			return nil
		end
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
		local ctx = context(player, view)
		local fresh = rules.GoalRules.ensure(state, ctx.now, ctx)
		if section == nil then
			if type(view.meals) == "number" then
				fresh.first = rules.FirstNightRules.start({ hasSection = false, meals = view.meals })
			else
				deps.say(
					REASON.Meals,
					"DalbitGoals.GoalsRun: ProfileApi.read gives no meals count, FIRST NIGHT does not start"
				)
			end
		end
		local made: Entry = { state = fresh, hidden = hidden, flight = flight, meals = {} }
		entries[player] = made
		settle(player, made, milestones(fresh, view, nil))
		return made
	end

	local function advance(player: Who, event: Event)
		local entry = entryOf(player)
		if entry == nil then
			return
		end
		local view = api.read(player)
		if view == nil then
			return
		end
		local state = entry.state
		local ctx = context(player, view)
		rules.GoalRules.ensure(state, ctx.now, ctx)
		local _, rewards = rules.GoalRules.apply(state, event, ctx)
		if state.first ~= nil then
			local _, first = rules.FirstNightRules.apply(state.first, event)
			append(rewards, first)
		end
		append(rewards, milestones(state, view, event.item))
		settle(player, entry, rewards)
	end

	local function withFriends(player: Who, entry: Entry, grant: GoalsTypes.Grant)
		local tableKey = grant.tableKey
		if tableKey == nil or entry.meals[grant.id] then
			return
		end
		entry.meals[grant.id] = true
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
			if friend and entries[player] == entry then
				local F = C.Friends
				if not api.grantPlay(player, string.format(F.Id, grant.id), F.Points, F.Word) then
					deps.say(REASON.Friends, "DalbitGoals.GoalsRun: ProfileApi refused a WITH FRIENDS grant")
				end
			end
		end)
	end

	local run = {} :: Run

	function run.load(player: Who): boolean
		local entry = entryOf(player)
		if entry == nil then
			return false
		end
		save(player, entry) -- saves and publishes, so the client has its goals from the load on
		return true
	end

	function run.granted(player: Who, grant: GoalsTypes.Grant)
		local event = GoalsSignals.eventOfGrant(rules, api.Kind, grant)
		local isDaily = grant.kind == api.Kind[N.Grant.Daily]
		if event == nil and not isDaily then
			return
		end
		local entry = entryOf(player)
		if entry == nil then
			return
		end
		if grant.kind == api.Kind[N.Grant.Meal] then
			withFriends(player, entry, grant)
		end
		if event ~= nil then
			advance(player, event)
		else
			local view = api.read(player)
			if view ~= nil then
				settle(player, entry, milestones(entry.state, view, nil))
			end
		end
	end

	function run.stat(player: Who, stat: string, delta: number)
		local entry = entryOf(player)
		if entry ~= nil then
			local _, rewards = rules.FlightRules.apply(entry.flight, deps.flightStats, stat, delta)
			if #rewards > 0 then
				settle(player, entry, rewards)
			end
		end
		local event = GoalsSignals.eventOfStat(rules, stat, delta)
		if event ~= nil then
			advance(player, event)
		end
	end

	function run.purchased(player: Who, currency: string, gift: boolean)
		local event = GoalsSignals.eventOfPurchase(rules, currency, gift)
		if event ~= nil then
			advance(player, event)
		end
	end

	function run.song(player: Who)
		advance(player, GoalsSignals.eventOfSong(rules))
	end

	function run.setRated(player: Who)
		advance(player, GoalsSignals.eventOfSet(rules))
	end

	function run.request(player: Who, action: string, slot: string?)
		local entry = entryOf(player)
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
			local ctx = context(player, view)
			local _, ok = rules.GoalRules.swap(entry.state, slot, ctx.now, ctx)
			if ok then
				save(player, entry)
			else
				deps.say(
					"swap",
					"DalbitGoals.GoalsRun: a SWAP was refused (done, already swapped, or nothing else to draw)"
				)
			end
		end
	end

	function run.leave(player: Who)
		entries[player] = nil
	end

	return run
end

GoalsRun.reasons = REASON

return table.freeze(GoalsRun)
