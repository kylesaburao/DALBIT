--!strict
-- Two independent server sessions, one encoded key. Run from the repo root:
-- python3 -B studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitProfile/tests/goal_overlap_probe.luau kit studio/npc/tests/kit.luau
local kit, stubs = ...
local Kit = require("../../../../npc/tests/kitload").load(kit, stubs, require("../../../../build/Plan"))
local Catalogue = require("../../../../build/Catalogue")
local P = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local Kinds = require("../../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local Sections = require("../../../ReplicatedStorage/DalbitProfile/ProfileSections")
local Retry = require("../../../ReplicatedStorage/DalbitShared/StoreRetry")
local Ledger = require("../../../ReplicatedStorage/DalbitGoals/GoalLedger")
local DanceWatch = require("../../DalbitGoals/GoalsDanceWatch")
local Scope = require("../../../ReplicatedStorage/DalbitShared/Scope")
local Direct = require("../StoreSaves")
local WrapDiscovery = require("../WrapDiscovery")
local Api = require("../ProfileApi")
local Runtime = require("../ProfileApiRuntime")
local State = require("../ProfileState")
local Signal = require("../ProfileSignal")
local Saves = require("../ProfileSaves")
local Context = require("../../DalbitGoals/GoalsContext")
local GoalsRun = require("../../DalbitGoals/GoalsRun")
local Types = require("../../DalbitGoals/GoalsTypes")
local rules: Types.Rules = {
	GoalRules = require("../../../ReplicatedStorage/DalbitGoals/GoalRules"),
	FirstNightRules = require("../../../ReplicatedStorage/DalbitGoals/FirstNightRules"),
	MilestoneRules = require("../../../ReplicatedStorage/DalbitGoals/MilestoneRules"),
	FlightRules = require("../../../ReplicatedStorage/DalbitGoals/FlightRules"),
	Config = require("../../../ReplicatedStorage/DalbitGoals/GoalsConfig"),
	Names = require("../../../ReplicatedStorage/DalbitGoals/GoalsNames"),
}
local C, N, K = rules.Config, rules.Names, Kit.Profile
local S, D = N.Slot, N.Tonight
local R = P.new(K, Catalogue, Kit.Celeb.Stars, Kit.Store.VipPass, Kit.Store)
R.goals = Ledger
R.purchaseSection = N.Section.Saved
R.purchaseField = N.Field.Purchases
local USER, DAY = 13, 20813
local offset = 0
local function now(): number
	return (DAY + offset) * K.DaySeconds
end
local function unexpected(message: string)
	error(message, 2)
end
local function freeze(value: any)
	if type(value) == "table" and not table.isfrozen(value) then
		for _, v in value do
			freeze(v)
		end
		table.freeze(value)
	end
end
type Store = { raw: any, writes: number, fail: boolean, lost: boolean, pause: boolean }
local function read(store: Store): any
	return P.decode(Sections.copy(store.raw), R)
end
local function world(store: Store): Saves.World
	return {
		update = function(key, transform)
			assert(key == tostring(USER), "shared user key")
			if store.pause then
				store.pause = false
				coroutine.yield()
			end
			local function attempt()
				return transform(Sections.copy(store.raw))
			end
			attempt() -- discard a callback result, as on contention
			if store.fail then
				store.fail = false
				error("before commit")
			end
			local nextRaw = attempt()
			if nextRaw == nil then
				return
			end
			freeze(nextRaw)
			store.raw = nextRaw
			store.writes += 1
			assert(Sections.equal(read(store).sections, nextRaw.sections))
			if store.lost then
				store.lost = false
				error("reply lost")
			end
		end,
		resume = function(t)
			assert(coroutine.resume(t))
		end,
		wait = function()
			error("unexpected wait")
		end,
		delay = function()
			error("unexpected delay")
		end,
		warn = unexpected,
	}
end
local function join(store: Store, id: string, outage: boolean?, localOnly: boolean?)
	local player: Player = ({ UserId = USER, Name = id } :: unknown) :: Player
	local state = State.new(P.session(id, if outage then nil else read(store), not outage))
	state.ready = true
	local states = { [player] = state }
	local api = table.clone(Api)
	api.granted = Signal.new(unexpected)
	api.refreshed = Signal.new(unexpected)
	api.loaded = Signal.new(unexpected)
	api.fed = Signal.new(unexpected)
	api.stat = Signal.new(unexpected)
	api.purchased = Signal.new(unexpected)
	local backend: Api.Backend
	api.bind = function(b)
		backend = b
	end
	local runtime: Runtime.Runtime
	runtime = Runtime.new({
		api = api,
		sessionOnly = localOnly,
		canGiftMoon = false,
		Rules = P,
		R = R,
		Catalogue = Catalogue,
		now = now,
		usable = function()
			return { N.Role.Host, N.Role.Server }
		end,
		ranksOf = function()
			return {}
		end,
		stateOf = function(who)
			return states[who]
		end,
		viewOf = function(_, s)
			return P.view(s.session, R)
		end,
		isStaff = function()
			return false
		end,
		grant = function(who, _, ok, entry)
			assert(ok, "accepted grant")
			runtime.landed(who, entry)
			return true
		end,
		changed = function() end,
		say = function(reason, message)
			if outage and reason == GoalsRun.reasons.NoView then
				return
			end
			unexpected(message)
		end,
	})
	local payloads: { Types.Payload } = {}
	local hints: { string } = {}
	local expectingStale = false
	local run = GoalsRun.new(rules, {
		api = {
			Kind = Api.Kind,
			goal = backend.goal,
			grantFixed = backend.grantFixed,
			grantPlay = backend.grantPlay,
			section = backend.section,
			setSection = function(who, name, data)
				backend.setSection(who, name, data)
			end,
			read = backend.read,
		},
		now = now,
		daySeconds = K.DaySeconds,
		sets = Context.sets(rules, { Stars = {}, Groups = {} }),
		flightStats = K.SkyCounters,
		playersAt = function()
			return {}
		end,
		isFriend = function()
			return false
		end,
		publish = function(who, payload)
			assert(who == player, "published player")
			table.insert(payloads, payload)
		end,
		setWork = function(who, text)
			assert(who == player, "hint player")
			table.insert(hints, text)
		end,
		spawn = function(fn)
			fn()
		end,
		say = function(reason, message)
			if expectingStale and reason == GoalsRun.reasons.Stale then
				expectingStale = false
				return
			end
			if outage and reason == GoalsRun.reasons.NoView then
				return
			end
			unexpected(message)
		end,
	})
	local connections = {
		api.refreshed:Connect(run.refresh),
		api.granted:Connect(run.granted),
		api.stat:Connect(run.stat),
		api.fed:Connect(run.fed),
		api.loaded:Connect(function(who)
			assert(run.load(who))
		end),
		api.purchased:Connect(function(who, _, currency, gift, paymentId, source)
			run.purchased(who, currency, gift, paymentId, source)
		end),
	}
	local landed = 0
	local deps: Saves.Deps<Player> = {
		world = world(store),
		key = function(who: Player)
			return tostring(who.UserId)
		end,
		publish = function() end,
		landed = function(who, s, outcome)
			runtime.refreshed(who, s, outcome)
			runtime.loaded(who, s)
			landed += 1
		end,
		states = states,
		Rules = P,
		StoreRetry = {
			save = function(update, retry, waitFor)
				return Retry.save(update, retry, waitFor)
			end,
		},
		R = R,
		K = K,
	}
	local saves = Saves.new(deps)
	runtime.loaded(player, state)
	assert(#payloads == (if outage then 0 else 1) and #hints == #payloads, "single load publish")
	return {
		player = player,
		backend = backend,
		runtime = runtime,
		api = api,
		state = state,
		run = run,
		payloads = payloads,
		hints = hints,
		staleSwap = function(day: number)
			expectingStale = true
			run.request(player, N.Action.Swap, S.Night, day)
			assert(not expectingStale, "stale SWAP warned")
		end,
		flush = function()
			return saves.flush(player, state)
		end,
		landed = function()
			return landed
		end,
		close = function()
			for _, connection in connections do
				connection:Disconnect()
			end
			run.leave(player)
		end,
		meals = function(n: number, real: boolean?)
			for i = 1, n do
				local key = id .. tostring(i)
				if real then
					local ok, entry = P.meal(
						state.session,
						{ id = key, seat = key, bites = K.Meal.MinBites, start = now(), left = now() },
						now(),
						R
					)
					assert(ok, entry)
					runtime.landed(player, entry)
				else
					runtime.landed(player, { id = key, kind = Api.Kind.Meal })
				end
			end
		end,
		work = function()
			for i = 1, C.Tonight[D.Carry].need do
				runtime.landed(player, { id = id .. tostring(i), kind = Api.Kind.Job, role = N.Role.Server })
			end
		end,
		trim = function()
			for i = 1, R.grantMemory + 1 do
				assert(backend.grantFixed(player, "noise" .. tostring(i), 1, "noise"))
			end
		end,
	}
end
local function newStore(): Store
	local profile = P.fresh()
	profile.stats[Kinds.Stat.Meals] = 1
	local store: Store = { raw = P.encode(profile, R), writes = 0, fail = false, lost = false, pause = false }
	freeze(store.raw)
	local seed = join(store, "seed")
	assert(seed.flush())
	seed.close()
	local draw = read(store).sections[N.Section.Saved].state
	local slots = draw.tonight.slots
	assert(
		slots[S.Table].goals[1].id == D.Meals
			and slots[S.Work].goals[1].id == D.Carry
			and slots[S.Night].goals[1].id == D.Dance,
		"daily draw"
	)
	local weekly = {}
	for _, e in draw.week.goals do
		weekly[e.id] = true
	end
	assert(weekly[N.Week.Meals] and weekly[N.Week.Venues] and draw.first == nil, "weekly draw")
	return store
end
local NEED = C.Tonight[D.Meals].need
local function scenario(reverse: boolean, lost: boolean, trim: boolean, real: boolean?)
	local store = newStore()
	local a, b = join(store, "A"), join(store, "B")
	assert(a.player ~= b.player and a.state.session ~= b.state.session, "independent sessions")
	a.meals(NEED, real)
	b.work()
	assert(P.view(b.state.session, R).balance == 0, "no provisional Work funds")
	local first, last = if reverse then b else a, if reverse then a else b
	store.lost = lost
	local ok, reason = first.flush()
	assert(ok ~= lost and (ok or string.find(tostring(reason), "reply lost") ~= nil), reason)
	if trim then
		last.trim()
	end
	assert(last.flush())
	local before = read(store)
	if lost then
		assert(first.flush())
	end
	assert(first.landed() == 1 and last.landed() == 1, "one landing per writer")
	local after = read(store)
	local state = after.sections[N.Section.Saved].state
	local slots = state.tonight.slots
	local weekly = nil
	for _, e in state.week.goals do
		if e.id == N.Week.Meals then
			weekly = e.have
		end
	end
	assert(weekly ~= nil, "weekly meals")
	if not trim then
		for _, slot in { S.Table, S.Work } do
			assert(
				table.find(
					after.grants,
					string.lower(Api.Kind.Fixed) .. ":" .. string.format(N.RewardId.Slot, DAY, slot)
				) ~= nil,
				"both fixed rewards"
			)
		end
	end
	a.close()
	b.close()
	print(
		"overlap reverse/lost/trim/real",
		reverse,
		lost,
		trim,
		real == true,
		"Table/Work/week",
		slots[S.Table].goals[1].have,
		slots[S.Work].goals[1].have,
		weekly,
		"balance/earned/meals",
		before.balance,
		after.balance,
		before.earned,
		after.earned,
		before.stats[Kinds.Stat.Meals],
		after.stats[Kinds.Stat.Meals]
	)
	local extraMeals = after.stats[Kinds.Stat.Meals] - before.stats[Kinds.Stat.Meals]
	local extraBase = extraMeals * K.Earn.Meal
	if real then
		print("source meal replay excluding fixed goals", extraMeals, extraBase)
	else
		assert(extraMeals == 0, "synthetic meal control")
	end
	return slots[S.Table].done
		and slots[S.Work].done
		and weekly == NEED
		and before.balance + extraBase == after.balance
		and before.earned + extraBase == after.earned
end
local store = newStore()
local a = join(store, "control")
a.meals(1)
local original = store.raw
store.fail = true
assert(not a.flush() and original == store.raw, "failed save keeps original")
store.pause = true
local inFlight = coroutine.create(function()
	assert(a.flush())
end)
assert(coroutine.resume(inFlight))
assert(a.state.saving, "paused write")
local song = { token = "boundary", at = now() }
a.run.song(a.player, song)
a.run.song(a.player, song)
local b = join(store, "other")
b.work()
assert(b.flush())
b.close()
assert(coroutine.resume(inFlight))
assert(coroutine.status(inFlight) == "dead", "save resumed")
local covered = read(store).sections[N.Section.Saved].state.tonight.slots
assert(covered[S.Table].goals[1].have == 1 and covered[S.Night].goals[1].have == 0, "covered prefix only")
assert(covered[S.Work].done and a.hints[#a.hints] == "", "Work refresh")
local projected = a.payloads[#a.payloads].view.sections[1].rows
assert(
	projected[1].have == 1 and projected[2].done and projected[3].have == 1,
	"projection includes tail and other writer"
)
assert(a.flush())
assert(read(store).sections[N.Section.Saved].state.tonight.slots[S.Night].goals[1].have == 1, "uncovered song flushed")
assert(#a.hints == 2 and a.hints[1] ~= "", "only open and cleared Work hints")
assert(#a.payloads == 4, "initial, meal, song and other writer projections")
a.close()
print("PASS goal save failure, callback rerun and uncovered song")
local results = {
	scenario(false, false, false),
	scenario(true, false, false),
	scenario(false, true, false),
	scenario(false, true, true),
	scenario(false, true, true, true),
}

for index, ok in results do
	assert(ok, "goal replay failed " .. index)
	print("PASS goal overlap scenario", index)
end

local function joint()
	R.wraps = WrapDiscovery.new(Kit.Food.Wraps.Classics, false)
	local key = newStore()
	local delayed = join(key, "offline", true)
	local writer = join(key, "writer")
	local recipe = Kit.Food.Wraps.Classics[1].id
	assert(not delayed.backend.discoverWrap(delayed.player, recipe), "uncertain novelty")
	delayed.meals(1)
	assert(#delayed.payloads == 0, "pending meal waits for load")
	writer.work()
	assert(writer.flush())
	assert(delayed.flush())
	assert(#delayed.payloads == 1 and delayed.hints[1] == "", "save-first publishes current Work")
	local saved = read(key)
	assert(saved.sections[R.wraps.name][R.wraps.found][recipe], "wrap survives overlapping Work")
	assert(saved.balance == K.Earn.Wrap + C.Points.Tonight, "one Work and wrap award")
	local fake = world(key)
	local update = assert(fake.update, "missing fake store")
	local direct = Direct.new({
		data = {
			get = function()
				return key.raw
			end,
			update = function(k, cb)
				update(k, cb)
				return key.raw
			end,
		},
		key = function(id)
			return tostring(id)
		end,
		Rules = P,
		R = R,
		StoreRetry = { attempt = Retry.attempt },
		wait = fake.wait,
		retry = { tries = K.SaveTries, gap = K.LeaveGap },
	})
	local other = join(key, "other-meal")
	key.pause = true
	local pending = coroutine.create(function()
		assert(delayed.flush())
	end)
	assert(coroutine.resume(pending))
	assert(delayed.state.saving, "queued meal covered")
	delayed.run.song(delayed.player, { token = "track", at = now() })
	other.meals(1)
	assert(other.flush())
	local ok, _, reason = direct.write(USER, function()
		return { { id = "direct", points = 1, kind = Api.Kind.Fixed } }
	end)
	assert(ok, reason)
	assert(coroutine.resume(pending))
	assert(delayed.flush())
	local final = read(key)
	local rows = final.sections[Ledger.name].state.tonight.slots
	assert(rows[S.Table].done and rows[S.Work].done and rows[S.Night].goals[1].have == 1, "joint progress")
	assert(final.balance == saved.balance + C.Points.Tonight + 1, "unrelated write and Table")
	assert(final.sections[R.wraps.name][R.wraps.found][recipe], "joint membership")
	assert(
		delayed.hints[#delayed.hints] == "" and delayed.payloads[#delayed.payloads].view.sections[1].rows[1].done,
		"joint refresh"
	)
	print("PASS joint outage, direct update and uncovered tail, writes", key.writes)
	delayed.close()
	writer.close()
	other.close()
	R.wraps = nil
end
joint()

local function retries()
	local key = newStore()
	local one = join(key, "one")
	local two = join(key, "two")
	one.meals(1)
	key.lost = true
	assert(not one.flush(), "partial reply lost")
	two.trim()
	assert(two.flush())
	assert(one.flush())
	local row = read(key).sections[Ledger.name].state.tonight.slots[S.Table]
	assert(row.goals[1].have == 1 and not row.done, "one partial despite trim")
	two.meals(1)
	assert(two.flush())
	local endBalance = read(key).balance
	assert(endBalance == R.grantMemory + 1 + C.Points.Tonight, "one fixed payment after trim")
	assert(one.backend.grantFixed(one.player, "another", 1, "unrelated"))
	assert(one.flush())
	assert(one.payloads[#one.payloads].view.sections[1].rows[1].done, "unrelated save refreshes completion")
	one.close()
	two.close()
	for i = 1, 20 do
		local nextSession = join(key, "rejoin" .. i)
		nextSession.meals(1)
		assert(nextSession.flush())
		nextSession.close()
	end
	assert(read(key).balance == endBalance + 1 + C.Points.Week, "weekly paid once across joins")
	print("PASS partial retry after trim, unrelated refresh, repeated joins, writes", key.writes)
end
retries()

local function localReplay()
	local key = newStore()
	local session = join(key, "solo", false, true)
	session.meals(NEED)
	session.meals(NEED)
	local view = P.view(session.state.session, R)
	assert(view.balance == C.Points.Tonight and read(key).balance == 0, "one local-only fixed reward")
	session.close()
	print("PASS session-only goal replay")
end
localReplay()

local function sources()
	local key = newStore()
	local performer = join(key, "performer")
	local diner = join(key, "diner")
	local player, run = performer.player, performer.run
	local booking = { token = "booking", at = now() }
	local function deliver()
		performer.meals(1)
		performer.runtime.landed(player, { id = "flight", stats = { [K.SkyCounters[N.Flight.FirstFlight]] = 1 } })
		performer.api.fed:Fire(player, diner.player, 1, nil)
		run.setRated(player, booking)
		run.song(player, booking)
	end
	deliver()
	local entries = performer.state.session.ledger.entries
	local count = #entries
	deliver()
	assert(#entries == count, "repeated delivery before rollover")
	assert(performer.flush())
	offset = C.Day.WeekDays
	local yesterday = performer.payloads[#performer.payloads].view.day
	assert(run.load(player), "week advanced")
	assert(performer.flush())
	local views, hints = #performer.payloads, #performer.hints
	performer.staleSwap(yesterday)
	assert(#performer.payloads == views + 1 and #performer.hints == hints, "only stale reply forced")
	assert(performer.payloads[views + 1].view.day == yesterday + offset, "current draw")
	deliver()
	assert(#performer.state.session.ledger.entries == 0, "no duplicate source rebound after rollover")
	run.setRated(player, { token = "next-booking", at = now() })
	assert(#performer.state.session.ledger.entries == 1, "later booking accepted")
	local published = #performer.payloads
	performer.close()
	run.refresh(player)
	run.setRated(player, booking)
	assert(#performer.state.session.ledger.entries == 1, "closed session cannot receive verdict")
	assert(#performer.payloads == published, "closed player's refresh suppressed")
	offset = 0
	diner.close()
	print("PASS grant, stat, delivery, booking and song duplicate across UTC week")
end
sources()

local function purchase()
	local profile = P.fresh()
	local item = Catalogue.List[1].id
	profile.purchaseCredits.receipt = { item = item, gift = true }
	local key: Store = { raw = P.encode(profile, R), writes = 0, fail = false, lost = false, pause = false }
	freeze(key.raw)
	local left, right = join(key, "left"), join(key, "right")
	for _, buyer in { left, right } do
		buyer.runtime.purchased(buyer.player, item, Api.Currency.Moon, true, "receipt")
	end
	assert(left.flush())
	assert(right.flush())
	local record = read(key)
	assert(record.purchaseCredits.receipt == nil and record.sections[Ledger.name].purchases.receipt, "atomic receipt")
	assert(record.balance == C.Points.Step, "one FIRST NIGHT purchase")
	left.close()
	right.close()
	print("PASS concurrent purchase credit consumption")
end
purchase()

local function dance()
	local track = Signal.new(unexpected)
	local changed = Signal.new(unexpected)
	local respawn = Signal.new(unexpected)
	local current = "first"
	local function instance(value: () -> any): any
		return {
			GetAttribute = function()
				return value()
			end,
			GetAttributeChangedSignal = function()
				return changed
			end,
		}
	end
	local sync = instance(function()
		return current
	end)
	sync.GetAttributeChangedSignal = function()
		return track
	end
	local function player(name: string): Player
		return (
			{ Name = name, CharacterAdded = respawn, Character = instance(function()
				return true
			end) } :: unknown
		) :: Player
	end
	local first, second = player("one"), player("two")
	local songs: { [Player]: { Types.Source } } = { [first] = {}, [second] = {} }
	local watch = DanceWatch.new({
		sync = sync,
		trackAttribute = "track",
		dancingAttribute = "dance",
		eclipse = N.Area.Eclipse,
		newScope = Scope.new,
		now = now,
		session = function(who)
			return who.Name
		end,
		onSong = function(who, event)
			assert(event ~= nil, "missing song source")
			table.insert(songs[who], event)
		end,
	})
	for _, who in { first, second } do
		watch.add(who)
		watch.area(who, N.Area.Eclipse)
	end
	current = "next"
	track:Fire()
	track:Fire()
	watch.remove(second)
	current = "first"
	track:Fire()
	watch.destroy()
	assert(#songs[first] == 2 and #songs[second] == 1, "one callback per transition and player")
	assert(
		songs[first][1].token ~= songs[first][2].token and songs[first][1].token ~= songs[second][1].token,
		"distinct members and repeats"
	)
	assert(table.isfrozen(songs[first][1]) and songs[first][1].at == now(), "frozen original song metadata")
	print("PASS real dance watch: distinct players, duplicate signal, repeated track")
end
dance()

local function firstAuthoritativeUpdate()
	for _, missing in { false, true } do
		local profile = P.fresh()
		profile.stats[Kinds.Stat.Meals] = 1
		if not missing then
			local ctx = Context.build(
				rules,
				{ meals = 1, nightsOut = 0, album = {}, roles = { N.Role.Host, N.Role.Server }, ranks = {} },
				USER,
				now() - K.DaySeconds,
				K.DaySeconds,
				{}
			)
			profile.sections[Ledger.name] = { state = rules.GoalRules.ensure(nil, ctx.now, ctx) }
		end
		local id = string.lower(Api.Kind.Fixed) .. ":" .. string.format(N.RewardId.Slot, DAY, S.Table)
		profile.grants = { id }
		local key: Store = { raw = P.encode(profile, R), writes = 0, fail = false, lost = false, pause = false }
		freeze(key.raw)
		local entries = {}
		for i = 1, R.grantMemory + 1 do
			table.insert(entries, { id = "unrelated" .. i, kind = Api.Kind.Fixed, points = 1 })
		end
		local unrelated = P.merge(read(key), { entries = entries, equips = {} }, R)
		key.raw = P.encode(unrelated, R)
		freeze(key.raw)
		assert(
			table.find(key.raw.grants, id) == nil and Ledger.marked(key.raw.sections[Ledger.name]),
			"first write imports before trim"
		)
		local player = join(key, "returning")
		player.meals(NEED)
		assert(player.flush())
		local result = read(key)
		assert(
			result.balance == unrelated.balance and result.sections[Ledger.name].state.tonight.slots[S.Table].done,
			"imported payment survives trim"
		)
		player.close()
	end
	print("PASS first unrelated write imports payment evidence before trim")
end
firstAuthoritativeUpdate()

local function giftedReceipt()
	local key = newStore()
	local buyer = join(key, "gift-buyer")
	local receipt = "gift-source"
	local recipient: Player = ({ UserId = USER + 1 } :: unknown) :: Player
	local recipientState = State.new(P.session("recipient", P.fresh(), true))
	local function notify(session: typeof(buyer), token: string)
		session.runtime.storeItem(recipient, recipientState, Catalogue.List[1].id, true, session.player, token)
	end
	notify(buyer, receipt)
	local beforeRetry = #buyer.state.session.ledger.entries
	notify(buyer, receipt)
	assert(#buyer.state.session.ledger.entries == beforeRetry, "retry keeps gift source")
	assert(buyer.flush())
	buyer.close()
	local stored = read(key).sections[Ledger.name]
	assert(stored.purchases[receipt], "receipt acknowledged")
	local replacement = join(key, "gift-retry")
	notify(replacement, receipt)
	assert(replacement.flush())
	assert(Sections.equal(read(key).sections[Ledger.name], stored), "same receipt after rejoin")
	notify(replacement, "another")
	assert(replacement.flush())
	assert(read(key).sections[Ledger.name].purchases.another, "separate purchase keeps its own identity")
	replacement.close()
	print("PASS gift source reused across buyer marker retries and rejoin")
end
giftedReceipt()

-- Default preflight runs before the player's context exists. Leave retired
-- NIGHT choices for ensure to repair without altering the stored SWAP flag.
local Session = require("../ProfileSession")
local Match = require("../../../ReplicatedStorage/DalbitGoals/GoalMatch")
local function retiredNight()
	local profile = P.fresh()
	profile.stats[Kinds.Stat.Meals] = 1
	local ctx = Context.build(
		rules,
		{ meals = 1, nightsOut = 0, album = {}, roles = { N.Role.Host, N.Role.Server }, ranks = {} },
		USER,
		now(),
		K.DaySeconds,
		{}
	)
	local state = rules.GoalRules.ensure(nil, now(), ctx)
	profile.sections[Ledger.name] = { state = state }
	local slot = state.tonight.slots[S.Night]
	local removed = Match.newEntry("retired-night")
	local partner = Match.newEntry(D.Dance)
	partner.have = 1
	Session.configure(R, Kit)
	for _, candidate in { false, true } do
		R.goals = if candidate then Ledger else nil
		for _, paired in { false, true } do
			slot.swapped = paired
			slot.goals = if paired then { Match.newEntry(D.Photo), partner } else { removed }
			local key: Store = { raw = P.encode(profile, R), writes = 0, fail = false, lost = false, pause = false }
			freeze(key.raw)
			local player = join(key, "repair")
			assert(player.flush())
			local stored = read(key)
			local night = stored.sections[Ledger.name].state.tonight.slots[S.Night]
			assert(
				stored.balance == 0 and not night.done and night.swapped == paired,
				"repair cannot award or change swap"
			)
			assert(C.Tonight[night.goals[1].id] ~= nil, "removed NIGHT definition redrawn")
			if paired then
				assert(
					#night.goals == 1 and night.goals[1].id == D.Dance and night.goals[1].have == partner.have,
					"partner progress kept"
				)
				player.run.song(player.player, { token = "later", at = now() })
				assert(player.flush())
				assert(read(key).balance == C.Points.Tonight, "legitimate completion pays once")
			end
			player.close()
		end
		slot.goals = { removed }
		local invalid = P.encode(profile, R)
		invalid.sections[Ledger.name].state.v += 1
		assert(not pcall(P.decode, invalid, R), "unknown version refused")
		invalid = P.encode(profile, R)
		local ambiguous = invalid.sections[Ledger.name].state.tonight.slots[S.Night]
		ambiguous.done = true
		ambiguous.goals[1].done = true
		assert(not pcall(P.decode, invalid, R), "unknown completed reward refused")
		invalid = P.encode(profile, R)
		invalid.sections[Ledger.name].state.tonight.slots[S.Night].goals[1].have = -1
		assert(not pcall(P.decode, invalid, R), "malformed retired count refused")
		invalid = P.encode(profile, R)
		invalid.sections[Ledger.name].state.tonight.slots[S.Table].goals = { removed }
		assert(not pcall(P.decode, invalid, R), "other pools stay strict")
	end
	print("PASS default and candidate preflight retain repairable NIGHT entries")
end
retiredNight()
