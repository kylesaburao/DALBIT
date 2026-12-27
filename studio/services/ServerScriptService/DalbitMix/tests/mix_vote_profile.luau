--!strict
-- MixLine -> DeckSeats -> default shift events or WorkBookings -> ProfileRoles -> ProfileSaves with a controlled clock and store.
-- Run: luau studio/services/ServerScriptService/DalbitMix/tests/mix_vote_profile.luau
local Rig = require("./fixtures/MixVoteRig")
local Types = require("../MixLineTypes")
local Config = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local Names = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local Line = require("../../../ReplicatedStorage/DalbitMix/MixLineNames")
local WorkRules = require("../../../ReplicatedStorage/DalbitWork/WorkRules")
local WorkNames = require("../../../ReplicatedStorage/DalbitWork/WorkNames")
local DeckHooks = require("../../DalbitWork/DeckHooks")
local WorkAccess = require("../../DalbitWork/WorkAccess")
local DeckSeats = require("../../DalbitWork/DeckSeats")
local Bookings = require("../../DalbitWork/WorkBookings")
local Rules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local ProfileBookings = require("../../DalbitProfile/ProfileBookings")
local ProfileApi = require("../../DalbitProfile/ProfileApi")
local Runtime = require("../../DalbitProfile/ProfileApiRuntime")
local Roles = require("../../DalbitProfile/ProfileRoles")
local State = require("../../DalbitProfile/ProfileState")
local Saves = require("../../DalbitProfile/ProfileSaves")
local Retry = require("../../../ReplicatedStorage/DalbitShared/StoreRetry")
local Scope = require("../../../ReplicatedStorage/DalbitShared/Scope")
local Catalogue = require("../../../../build/Catalogue")

local function eq(a: unknown, b: unknown, label: string)
	assert(a == b, label .. " expected " .. tostring(b) .. ", got " .. tostring(a))
end
local role = WorkNames.Role.Dj
local great = Line.Stat.GreatSets
local track = "testTrack"
local zone = "testVenue"
-- Independent fixture economy. The very first completion crosses a rank threshold.
local K = {
	Version = 1,
	DaySeconds = 86400,
	GrantMemory = 100,
	Earn = { Welcome = 0, Job = 7, Shift = 29 },
	Spend = {},
	Chef = {},
	Spill = {},
	Meal = {},
	Shift = { MinMinutes = 3, MinJobs = 2 },
	FirstShift = { MinMinutes = 1, MinJobs = 1 },
	VisitAreas = {},
	Stats = {},
	StatGroups = {},
	Counters = { great, track, "meals", "toasts", "nightsOut", "skyGardenNights" },
	Best = { "toastTable" },
	Ranks = {
		Roles = { role },
		Steps = { { Name = "BASE", At = 0 }, { Name = "UP", At = 1 } },
		UpMoon = 11,
		UpWord = "UP",
		Piping = {},
	},
	RoleLocks = { [role] = { Moon = 10, Roles = { role } } },
	RefusedToast = "TEST",
	SaveTries = 1,
	AutosaveEvery = 30,
	LeaveGrace = 1,
	LeaveTries = 2,
	LeaveGap = 1,
	LeaveRounds = 2,
}
local R = Rules.new(
	K,
	Catalogue,
	{},
	"Vip",
	{ Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 }, VipPass = "Vip", DoublePass = "DoubleMoon" }
)
local clock = { now = 0 }
local function now()
	return clock.now
end
local states: { [Player]: State.State } = {}
local joined: { [Player]: boolean } = {}
local function stateOf(p: Player): State.State?
	return states[p]
end
local function present(p: Player): boolean
	return joined[p] == true
end
local function resume(t: thread)
	local ok, err = coroutine.resume(t)
	assert(ok, tostring(err))
end
local timers: { { at: number, run: () -> () } } = {}
local available = true
local function schedule(at: number, run: () -> ()): boolean
	if not available then
		return false
	end
	table.insert(timers, { at = at, run = run })
	return true
end
local function advance(at: number)
	clock.now = at
	local pending = timers
	timers = {}
	for _, timer in pending do
		if timer.at <= at then
			timer.run()
		else
			table.insert(timers, timer)
		end
	end
end
local warnings: { string } = {}
local function note(message: string)
	table.insert(warnings, message)
end
local function say(_key: string, message: string)
	note(message)
end
local function staff()
	return false
end
local roles = Roles.new({
	K = K,
	Rules = Rules,
	R = R,
	sessionOnly = false,
	isStaff = staff,
	roster = K.Ranks.Roles,
	now = now,
	say = say,
})
local limit = Config.Vote.Seconds * 2
local rated: { [Player]: ProfileApi.Source } = {}
local counted: { [Player]: ProfileApi.Source } = {}
local profile = roles.bookings({
	now = now,
	at = schedule,
	wake = resume,
	limit = limit,
	warn = note,
	rated = function(player, state, _, venue, source)
		eq(venue, zone, "venue")
		eq(state, states[player], "pinned state")
		eq(rated[player], nil, "single rating")
		rated[player] = source
	end,
})
local runtime: Runtime.Runtime
local function grant(player: Player, state: State.State, ok: boolean, e: any): boolean
	eq(states[player], state, "grant session")
	if ok then
		runtime.landed(player, e)
	end
	return ok
end
local scope = Scope.new()
local startRoles: Roles.Start =
	{ H = {}, scope = scope, watch = function() end, toast = function() end, stateOf = stateOf, grant = grant }
roles.start(startRoles)
local workSelection: ProfileBookings.Selection? = nil
scope:add(ProfileApi.onBookingsReady(function(choice)
	workSelection = choice
end))
eq(workSelection, nil, "pending Profile")
runtime = Runtime.new({
	api = ProfileApi,
	bookings = profile,
	canGiftMoon = false,
	Rules = Rules,
	R = R,
	Catalogue = Catalogue,
	now = now,
	usable = roles.usable,
	ranksOf = roles.ranksOf,
	stateOf = stateOf,
	isStaff = staff,
	grant = grant,
	viewOf = function(_, state)
		return (Rules.view(state.session, R))
	end,
	changed = function() end,
	say = say,
})
scope:add(ProfileApi.stat:Connect(function(p, name, _, source)
	if name == great then
		eq(counted[p], nil, "single GreatSets")
		counted[p] = assert(source, "GreatSets source")
	end
end))
local grants: { [Player]: { [string]: number } } = {}
scope:add(ProfileApi.granted:Connect(function(p, g)
	local log = grants[p]
	log[g.kind] = (log[g.kind] or 0) + 1
end))
local sequence = 0
local function token(): string
	sequence += 1
	return "fixture-" .. sequence
end
local function join(id: number, unlocked: boolean): (Player, State.State)
	local p = ({ UserId = id, Name = token(), GetAttribute = staff } :: unknown) :: Player
	local stored = Rules.fresh()
	stored.unlocked[role] = unlocked
	local state = State.new(Rules.session(token(), stored, true, id))
	state.ready = true
	states[p] = state
	grants[p] = {}
	joined[p] = true
	Rules.setFactor(state.session, function()
		return 2
	end)
	return p, state
end
local function legacy(): never
	error("unexpected legacy Shift")
end
local chip = {
	id = Rig.chipId,
	role = role,
	line = true,
	names = { "roster" },
	jobs = {},
	group = "test",
	word = "test",
	uniform = "test",
}
local chips = { [chip.id] = chip }
-- Synchronous Shift dispatch isolates the default booking and grant order.
local access = WorkAccess.new({
	api = ProfileApi,
	kit = {
		Profile = {
			RoleLocks = K.RoleLocks,
			Ranks = { Roles = K.Ranks.Roles, Steps = K.Ranks.Steps, Piping = K.Ranks.Piping },
		},
		Store = { Passes = {}, PassOrder = {} },
		Atmosphere = { Staff = { attribute = "Staff" } },
	},
	say = say,
})
local function defaultVenue(players: { [number]: Player }, fallback: boolean): Rig.Rig
	local book = WorkRules.new()
	local event = WorkNames.ShiftEvent
	local function enter(p: Player)
		roles.handle(startRoles, p, event.ClockIn, role)
	end
	local seats = DeckSeats.new({
		book = book,
		chipById = chips,
		canBook = access.canBook,
		mayRole = access.mayRole,
		now = now,
		say = say,
		seat = function(p, c, _, apart)
			assert(WorkRules.seat(book, p, c, p.Name, now(), { 0, 0, 0 }, apart))
			enter(p)
			return true
		end,
		done = function(p)
			roles.handle(startRoles, p, event.Job, track)
		end,
		clockOut = function(p, _, why)
			WorkRules.clockOut(book, p)
			roles.handle(startRoles, p, event.ClockOut, why)
		end,
		renew = function(p, why)
			roles.handle(startRoles, p, event.ClockOut, why)
			enter(p)
		end,
	})
	local hooks: Types.Hooks = {
		seat = function(id, key, retire, apart)
			return seats.seat(players[id], key, retire, apart)
		end,
		may = function(id)
			return seats.may(players[id], role)
		end,
		busy = function(id)
			return seats.busy(players[id])
		end,
		job = function(id)
			return seats.job(players[id])
		end,
		unseat = function(id, word, outcome)
			seats.unseat(players[id], word, outcome)
		end,
		renew = function(id)
			return not fallback and seats.renew(players[id])
		end,
	}
	return Rig.new(nil, clock, hooks, {
		job = function()
			return K.Earn.Job * 2
		end,
		shift = function()
			return K.Earn.Shift * 2
		end,
	})
end

local function defaultGuest(eligible: boolean, fallback: boolean, revoke: boolean, forfeit: boolean)
	local host = join(1, true)
	local guest, state = join(5, false)
	local rig = defaultVenue({ [1] = host, [5] = guest }, fallback)
	local line = rig.line
	local paid: { [string]: number } = {}
	local connection = ProfileApi.granted:Connect(function(p, g)
		if p == guest then
			paid[g.kind] = (paid[g.kind] or 0) + g.points
		end
	end)
	line.setInHall(1, true)
	line.setInHall(5, true)
	line.join(1)
	line.takeDecks(1)
	state.ready = false
	line.invite(1, 5)
	line.accept(5)
	eq(line.seatOf(5).phase, Line.SeatPhase.Off, "loading guest refused")
	eq(state.session.memory.shift, nil, "no early shift")
	line.invite(1, 5)
	state.ready = true
	state.session.stored.unlocked[role] = eligible
	line.accept(5)
	local seat = line.seatOf(5)
	eq(seat.earns, eligible, "paid at ACCEPT")
	eq(state.session.memory.shift ~= nil, eligible, "ClockIn")
	state.session.stored.unlocked[role] = not revoke
	for _ = 1, Config.Turn.Songs do
		line.onRated(Names.Deck.A, Names.Rating.Clean, { 1, 5 })
		line.onLouder(Names.Deck.A)
		clock.now += Config.Turn.OnAirSeconds
		line.tick()
	end
	if forfeit then
		line.remove(false)
	else
		line.onLouder(Names.Deck.B)
	end
	local card = rig.seen.mine[5]
	local paidJobs = eligible and not revoke
	local completed = paidJobs and not forfeit
	eq(card.setJobs, paid[ProfileApi.Kind.Job] or 0, "JOB grant parity")
	eq(card.setShift, paid[ProfileApi.Kind.Shift] or 0, "SHIFT grant parity")
	eq(card.setJobs, if paidJobs then Config.Turn.Songs * K.Earn.Job * 2 else 0, "JOB total")
	eq(card.setShift, if completed then K.Earn.Shift * 2 else 0, "SHIFT total")
	eq(Rules.view(state.session, R).shifts[role] or 0, if completed then 1 else 0, "saved shifts")
	eq(#rig.seen.bumps, if forfeit then 0 elseif completed then 2 else 1, "paid sets")
	if not forfeit then
		local nextSeat = line.seatOf(5)
		eq(nextSeat.slot, seat.slot, "same slot")
		assert(nextSeat.token ~= nil and nextSeat.token ~= seat.token, "new booking")
		eq(nextSeat.earns, not revoke, "renewal access")
		local before = paid[ProfileApi.Kind.Job] or 0
		line.onRated(Names.Deck.B, Names.Rating.Clean, { 1, 5 })
		eq((paid[ProfileApi.Kind.Job] or 0) - before, if revoke then 0 else K.Earn.Job * 2, "next JOB")
		line.remove(false)
	end
	connection:Disconnect()
	states[host], states[guest] = nil, nil
end
for _, fallback in { false, true } do
	defaultGuest(false, fallback, false, false)
	defaultGuest(true, fallback, true, false)
	defaultGuest(true, fallback, false, false)
end
defaultGuest(true, false, false, true)
print("PASS default guest readiness, renewal, reseat, forfeit and grant parity")

local work = WorkRules.new()
local npcs, uniforms = 0, 0
local function reserve()
	npcs += 1
	return chip.names[1]
end
local function release()
	npcs -= 1
end
local function canBook(p: Player)
	return present(p)
end
local api = Bookings.new({
	profile = assert(assert(workSelection, "Profile startup").bookings, "Profile binding"),
	book = work,
	chips = chips,
	stat = track,
	token = token,
	now = now,
	present = present,
	canBook = canBook,
	at = function()
		return { 0, 0, 0 }
	end,
	nameFor = reserve,
	releaseNpc = release,
	begin = function()
		uniforms += 1
	end,
	finish = function(_, shift)
		uniforms -= 1
		if shift.name == chip.names[1] then
			release()
		end
	end,
	switch = legacy,
	stopped = DeckHooks.stopped,
	say = say,
})
local seamCtx: DeckSeats.Ctx = {
	bookings = api,
	book = work,
	chipById = chips,
	seat = legacy,
	clockOut = legacy,
	renew = legacy,
	canBook = canBook,
	mayRole = function()
		return true
	end,
	done = legacy,
	say = say,
	now = now,
}
local seam = DeckSeats.new(seamCtx)
-- Run each startup order against the real Profile selection and Work attach. Wake timers
-- after binding to prove they cannot replace a selected capability or admit a second time.
local function startupOrders()
	local oldDelay, oldWake, oldWarn = DeckHooks.delay, DeckHooks.wake, DeckHooks.warn
	local startupTimers: { () -> () } = {}
	DeckHooks.delay = function(seconds, fn)
		eq(seconds, DeckHooks.AttachWaitSeconds, "startup deadline")
		table.insert(startupTimers, fn)
	end
	DeckHooks.wake = function(waiter, attached)
		local ok, err = coroutine.resume(waiter, attached)
		assert(ok, tostring(err))
	end
	DeckHooks.warn = note
	local function fireTimers()
		for _, fn in startupTimers do
			fn()
		end
		table.clear(startupTimers)
	end
	for _, injected in { false, true } do
		for _, order in { "PWM", "PMW", "WPM", "WMP", "MPW", "MWP" } do
			local binding = ProfileBookings.startup()
			local selected: DeckHooks.WorkSeam? = nil
			local cleanup = Scope.new()
			local calls = 0
			local stages: { [string]: () -> () } = {
				P = function()
					binding.bind(if injected then profile else nil)
				end,
				W = function()
					cleanup:add(binding.watch(function(choice)
						eq(choice.bookings, if injected then profile else nil, "Work choice " .. order)
						local attached = table.clone(seamCtx)
						attached.seat = function()
							return true
						end
						attached.bookings = if choice.bookings ~= nil then api else nil
						cleanup:add(DeckHooks.attachWork(DeckSeats.new(attached)))
					end))
				end,
				M = function()
					selected = DeckHooks.awaitWork(cleanup)
					calls += 1
				end,
			}
			for i = 1, #order do
				resume(coroutine.create(stages[string.sub(order, i, i)]))
				eq(calls, if i == #order then 1 else 0, "no admission while pending " .. order)
			end
			fireTimers()
			eq(calls, 1, "single construction")
			eq(
				assert(selected, "Mix selection " .. order).bookings,
				if injected then api else nil,
				"Mix choice " .. order
			)
			local p = join(1, true)
			eq(DeckHooks.seat(p, chip.id, true, false), not injected, "legacy seat access " .. order)
			if injected then
				local handle = assert(api.seat(p, chip.id, true, false, false), "admission " .. order)
				api.detach(handle, Line.Outcome.Left, false)
				api.resolve(handle, false, nil, zone, now())
			end
			states[p] = nil
			cleanup:clean()
		end
	end

	-- No Profile binding and no attached Work by the request deadline. Ordinary Work can
	-- keep its book while the DJ seam is pending, and the late attachment initializes Mix once.
	for _, injected in { false, true } do
		local cleanup = Scope.new()
		local binding = ProfileBookings.startup()
		local calls = 0
		local mix = coroutine.create(function()
			local selected = assert(DeckHooks.awaitWork(cleanup), "late Work")
			eq(selected.bookings, if injected then api else nil, "late selection")
			calls += 1
		end)
		resume(mix)
		local worker = join(2, true)
		local ordinary = table.clone(chip)
		ordinary.id = "ordinary"
		ordinary.line = false
		ordinary.role = "Server"
		ordinary.names = { "roster2" }
		cleanup:add(binding.watch(function(choice)
			local attached = table.clone(seamCtx)
			attached.seat = function()
				return true
			end
			attached.bookings = if choice.bookings ~= nil then api else nil
			cleanup:add(DeckHooks.attachWork(DeckSeats.new(attached)))
		end))
		local pending = coroutine.create(function()
			eq(DeckHooks.may(worker, role), false, "individual request expires")
		end)
		resume(pending)
		fireTimers()
		eq(coroutine.status(pending), "dead", "bounded request")
		eq(coroutine.status(mix), "suspended", "startup still listening")
		eq(DeckHooks.seat(worker, chip.id, true, false), false, "no premature admission")
		local saved =
			assert(WorkRules.clockIn(work, worker, ordinary, ordinary.names[1], now(), { 0, 0, 0 }), "ordinary ready")
		binding.bind(if injected then profile else nil)
		eq(calls, 1, "late Mix initialization")
		eq(work.shifts[worker], saved, "ordinary session survives DJ startup")
		eq(WorkRules.clockOut(work, worker), saved, "ordinary close")
		eq(DeckHooks.seat(worker, chip.id, true, false), not injected, "late legacy access")
		if injected then
			local handle = assert(api.seat(worker, chip.id, true, false, false), "late candidate admission")
			api.detach(handle, Line.Outcome.Left, false)
			api.resolve(handle, false, nil, zone, now())
		end
		cleanup:clean()
		states[worker] = nil
	end
	DeckHooks.delay, DeckHooks.wake, DeckHooks.warn = oldDelay, oldWake, oldWarn
	print("PASS all six startup orders in both modes and late binding with ordinary work")
end
startupOrders()
scope:add(DeckHooks.attachWork(seam))
local function venue(p: Player): Rig.Rig
	local candidate = Types.bind(
		assert(assert(DeckHooks.awaitWork(scope), "Work startup").bookings, "Work binding"),
		zone,
		function(id: number): Player?
			return if id == p.UserId then p else nil
		end
	)
	local rig = Rig.new(candidate, clock)
	scope:add(DeckHooks.bind({
		stopped = function(player, handle)
			if handle ~= nil and api.matches(handle, player) then
				rig.line.seatEnded(player.UserId, Line.SeatEnd.ShiftEnded, handle)
			end
		end,
	}))
	for id = 1, 4 do
		rig.line.setInHall(id, true)
	end
	rig.line.join(1)
	rig.line.takeDecks(1)
	return rig
end

local function voting(rollover: boolean): (Player, State.State, Rig.Rig, string, number)
	local p, state = join(1, true)
	local rig = venue(p)
	local line = rig.line
	local original = assert(api.current(p), "original")
	local start = now() + Config.Vote.NotBeforeSeconds
	local turns = Config.Turn
	local function song()
		line.onRated(Names.Deck.A, Names.Rating.Clean, { 1 })
		line.onLouder(Names.Deck.A)
	end
	if rollover then
		for _ = 1, turns.Songs - 1 do
			song()
			clock.now += turns.OnAirSeconds
			line.tick()
		end
		clock.now = start - turns.OnAirSeconds + 1
		song()
	end
	clock.now = start
	line.voteStart(2)
	line.vote(3, true)
	if rollover then
		clock.now += 1
		line.tick()
		clock.now += 2
		line.onLouder(Names.Deck.B)
		eq(npcs, 1, "same NPC")
		eq(uniforms, 1, "same uniform")
		assert(api.current(p) ~= original, "renewed")
		eq(api.job(original), nil, "stale job")
		DeckHooks.stopped(p, original)
		eq(seam.renew(p), false, "no legacy renewal")
		eq(seam.job(p), false, "no legacy job")
		seam.unseat(p, nil, DeckHooks.Outcome.Completed)
		Rules.setFactor(state.session, nil)
	end
	return p, state, rig, original, start + Config.Vote.Seconds
end

local jobs = Config.Turn.Songs * K.Earn.Job * 2
local function verify(p: Player, state: State.State, amount: number, handle: string)
	local v = Rules.view(state.session, R)
	eq(v.stats[track], Config.Turn.Songs, "credited JOBs")
	eq(v.shifts[role] or 0, amount, "role shifts")
	eq(v.stats[great] or 0, amount, "GreatSets")
	eq(grants[p][ProfileApi.Kind.Shift] or 0, amount, "SHIFT grants")
	eq(grants[p][ProfileApi.Kind.Rank] or 0, amount, "rank effects")
	eq(v.balance, jobs + amount * (K.Earn.Shift * 2 + K.Ranks.UpMoon), "balance")
	if amount == 1 then
		eq(rated[p].token, handle, "original rated")
		eq(counted[p].token, handle, "original GreatSets")
		eq(counted[p].at, rated[p].at, "same completion")
	else
		eq(rated[p], nil, "no rating")
		eq(counted[p], nil, "no GreatSets signal")
	end
end

for _, pass in { false, true } do
	local p, state, rig, handle, deadline = voting(true)
	local successor = state.session.memory.shift
	verify(p, state, 0, handle)
	if pass then
		clock.now += 2
		rig.line.vote(4, true)
	end
	if not pass then
		advance(deadline)
	end
	rig.line.tick()
	verify(p, state, if pass then 0 else 1, handle)
	eq(rig.seen.mine[1].setJobs, jobs, "card JOBs")
	if not pass then
		eq(rig.seen.mine[1].setShift, K.Earn.Shift * 2, "card SHIFT")
		eq(state.session.memory.shift, successor, "successor intact")
		api.stop(assert(api.current(p), "continuing"), nil)
	end
	eq(api.resolve(handle, false, nil, zone, now()), 0, "repeated verdict")
	eq(uniforms, 0, "uniform released")
	states[p] = nil
	print("PASS rollover", pass)
end

do
	local p, state = join(5, false)
	local refused = api.seat(p, chip.id, true, false, false)
	eq(refused, nil, "locked host refused")
	eq(work.shifts[p], nil, "book rolled back")
	eq(npcs, 0, "NPC restored")
	local guest, paid = api.seat(p, chip.id, false, false, true)
	assert(guest ~= nil and not paid, "playable unpaid guest")
	eq(state.session.memory.shift, nil, "no paid slot")
	eq(api.job(guest), nil, "unpaid JOB refused")
	api.detach(guest, Line.Outcome.Completed, false)
	eq(api.resolve(guest, false, Names.SetWord.GreatSet, zone, now()), 0, "unpaid close")
	eq(rated[p], nil, "no unpaid rating")
	state.session.stored.unlocked[role] = true
	local paidGuest, earns = api.seat(p, chip.id, false, false, true)
	assert(paidGuest ~= nil and earns, "paid guest")
	eq(api.job(paidGuest), K.Earn.Job * 2, "paid guest JOB")
	state.ready = false
	eq(api.detach(paidGuest, Line.Outcome.Completed, true), nil, "renewal refused")
	eq(work.shifts[p], nil, "seat released")
	eq(uniforms, 0, "uniform released")
	eq(state.session.memory.shift, nil, "no reopened shift")
	eq(api.resolve(paidGuest, true, nil, zone, now()), 0, "forfeit")
	states[p] = nil
	print("PASS locked admission, unpaid and unlocked guest, failed renewal")
end

local function start(fn: () -> ()): thread
	local t = coroutine.create(fn)
	resume(t)
	return t
end
local function storage(backed: boolean)
	local db: { [string]: any } = {}
	local queue: { thread } = {}
	local attempts = 0
	local function later()
		table.insert(queue, coroutine.running())
		coroutine.yield()
	end
	local function update(key: string, transform: (any) -> any)
		later()
		db[key] = transform(db[key])
		attempts += 1
		if attempts == 1 then
			error("reply lost after commit")
		end
	end
	local function run()
		for _ = 1, 20 do
			local t = table.remove(queue, 1)
			if t == nil then
				return
			end
			resume(t)
		end
		error("leave exceeded fixture budget")
	end
	local saves = Saves.new({
		bookings = ProfileApi.bookings,
		world = {
			update = if backed then update else nil,
			resume = resume,
			delay = function(seconds, fn)
				schedule(now() + seconds, fn)
			end,
			wait = later,
			warn = note,
		},
		key = function(p: Player)
			return tostring(p.UserId)
		end,
		publish = function() end,
		landed = function() end,
		states = states,
		Rules = Rules,
		StoreRetry = { save = Retry.save },
		K = K,
		R = R,
	})
	return saves, run, db
end

for _, profileFirst in { true, false } do
	local p, state, rig, handle, deadline = voting(true)
	local nextToken = assert(api.current(p), "successor")
	local saves, run, db = storage(true)
	if profileFirst then
		start(function()
			saves.flush(p, state)
		end)
	end
	joined[p] = nil
	if not profileFirst then
		api.stop(nextToken, nil)
	end
	local leave = start(function()
		saves.leave(p, state)
	end)
	local close = start(saves.closeAll)
	api.stop(nextToken, nil)
	verify(p, state, 0, handle)
	run()
	eq(coroutine.status(leave), "suspended", "leave waiting for vote")
	eq(coroutine.status(close), "suspended", "shutdown joined leave")
	eq(states[p], state, "state retained")
	local replacement, newState = join(p.UserId, true)
	local fresh = assert(api.seat(replacement, chip.id, true, false, false), "replacement")
	DeckHooks.stopped(p, nextToken)
	advance(deadline)
	verify(p, state, 1, handle)
	eq(state.left, false, "verdict before final write")
	eq(api.current(replacement), fresh, "new Player unaffected")
	eq(newState.session.memory.shift ~= nil, true, "new session intact")
	local mine = rig.seen.mine[p.UserId]
	eq(if mine ~= nil then mine.setShift else nil, nil, "no disconnected card")
	run()
	eq(coroutine.status(close), "dead", "shutdown complete")
	eq(state.left, true, "released")
	eq(states[p], nil, "left original slot")
	local stored = Rules.decode(db[tostring(p.UserId)], R)
	eq(stored.balance, jobs + K.Earn.Shift * 2 + K.Ranks.UpMoon, "reload after lost reply")
	eq(stored.stats[great], 1, "one set after retry")
	eq(stored.shifts[role], 1, "one shift after retry")
	api.stop(fresh, nil)
	states[replacement] = nil
	print("PASS leave, rejoin, shutdown, lost reply; Profile first", profileFirst)
end

do
	local _p, state, rig, handle, deadline = voting(false)
	local saves = storage(false)
	local closing = start(saves.closeAll)
	eq(state.left, false, "no-store shutdown waits")
	eq(api.active(handle), false, "active work ended")
	rig.line.shutdown()
	advance(deadline)
	eq(state.left, true, "no-store released after verdict")
	eq(coroutine.status(closing), "dead", "no-store shutdown returned")
	print("PASS no-store shutdown at vote start, venue teardown")
end

for _, pass in { false, true } do
	local p, state, rig, handle, deadline = voting(false)
	-- A JOB and elapsed first-shift time qualify a plain close independently of deck grades.
	eq(api.job(handle), K.Earn.Job * 2, "plain JOB")
	api.stop(handle, "idle")
	eq(state.session.memory.shift, nil, "detached on idle")
	eq(grants[p][ProfileApi.Kind.Shift], nil, "plain held")
	if pass then
		rig.line.vote(4, true)
	end
	advance(deadline)
	eq(grants[p][ProfileApi.Kind.Shift] or 0, if pass then 0 else 1, "plain close")
	eq(rated[p], nil, "no grade")
	states[p] = nil
	print("PASS eligible plain close, pass", pass)
end

do
	local p, state, rig, _, deadline = voting(false)
	local saves = storage(false)
	local before = #warnings
	available = false
	start(function()
		saves.leave(p, state)
	end)
	eq(state.left, false, "no release on failed drain")
	assert(#warnings > before, "missing failure signal")
	available = true
	rig.line.shutdown()
	advance(deadline)
	states[p] = nil
	print("PASS unavailable drain reported, activation withheld")
end
do
	local p, state, rig, handle, deadline = voting(false)
	local replacement = assert(api.seat(p, chip.id, true, false, false), "switch")
	eq(api.active(handle), false, "switch ends previous control")
	eq(api.matches(handle, p), true, "original retained")
	DeckHooks.stopped(p, handle)
	rig.line.vote(4, true)
	advance(deadline)
	eq(api.current(p), replacement, "switch remains active")
	eq(state.session.memory.shift ~= nil, true, "replacement shift remains")
	api.stop(replacement, nil)
	states[p] = nil
	print("PASS switch isolates active shift from old verdict")
end

do
	local _, state, _, _, deadline = voting(true)
	local saves, run = storage(true)
	local before = #warnings
	local closing = start(saves.closeAll)
	local endAt = now() + limit
	advance(deadline)
	advance(endAt)
	eq(coroutine.status(closing), "dead", "shutdown bound")
	eq(state.left, false, "no early release during slow write")
	assert(#warnings > before, "missing shutdown failure")
	run()
	eq(state.left, true, "slow write finally settled")
	print("PASS insufficient shutdown budget reported, activation withheld")
end
scope:clean()
