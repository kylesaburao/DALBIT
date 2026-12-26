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
R.purchaseSection = N.Section.Saved
R.purchaseField = N.Field.Purchases
local USER, DAY = 13, 20813
local function now(): number
	return DAY * K.DaySeconds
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
local function join(store: Store, id: string)
	local player: Player = ({ UserId = USER, Name = id } :: unknown) :: Player
	local state = State.new(P.session(id, read(store), true))
	state.ready = true
	local states = { [player] = state }
	local api = table.clone(Api)
	api.granted = Signal.new(unexpected)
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
		say = function(_, message)
			unexpected(message)
		end,
	})
	local payloads: { Types.Payload } = {}
	local hints: { string } = {}
	local run = GoalsRun.new(rules, {
		api = {
			Kind = Api.Kind,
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
		say = function(_, message)
			unexpected(message)
		end,
	})
	local connections = {
		api.granted:Connect(run.granted),
		api.stat:Connect(run.stat),
		api.fed:Connect(run.fed),
		api.loaded:Connect(function(who)
			assert(run.load(who))
		end),
		api.purchased:Connect(function(who, _, currency, gift, paymentId)
			run.purchased(who, currency, gift, paymentId)
		end),
	}
	local landed = 0
	local deps: Saves.Deps<Player> = {
		world = world(store),
		key = function(who: Player)
			return tostring(who.UserId)
		end,
		publish = function() end,
		landed = function()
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
	assert(#payloads == 1 and #hints == 1, "single load publish")
	return {
		player = player,
		state = state,
		run = run,
		payloads = payloads,
		hints = hints,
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
	return slots[S.Table].done
		and slots[S.Work].done
		and weekly == NEED
		and before.balance == after.balance
		and before.earned == after.earned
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
a.run.song(a.player)
assert(coroutine.resume(inFlight))
assert(coroutine.status(inFlight) == "dead", "save resumed")
local covered = read(store).sections[N.Section.Saved].state.tonight.slots
assert(covered[S.Table].goals[1].have == 1 and covered[S.Night].goals[1].have == 0, "covered prefix only")
assert(a.flush())
assert(read(store).sections[N.Section.Saved].state.tonight.slots[S.Night].goals[1].have == 1, "uncovered song flushed")
assert(#a.payloads == #a.hints and #a.hints >= 3, "published payload and work hint")
a.close()
print("PASS goal save failure, callback rerun and uncovered song")
local results = {
	scenario(false, false, false),
	scenario(true, false, false),
	scenario(false, true, false),
	scenario(false, true, true),
	scenario(false, true, true, true),
}
-- Report unresolved scenarios independently of the passing save controls.
for index, ok in results do
	print(if ok then "PASS" else "OPEN", "goal overlap scenario", index)
end
