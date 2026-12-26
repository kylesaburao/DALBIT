--!strict
-- VD-12, real profile reads, producer and writes on a disposable encoded store.
-- python3 -B studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/wrap_recovery.luau kit studio/npc/tests/kit.luau
local src, stubs = ...
local Kit = require("../../../../npc/tests/kitload").load(src, stubs, require("../../../../build/Plan"))
local Catalogue = require("../../../../build/Catalogue")
local Names = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local WrapRules = require("../../../ReplicatedStorage/DalbitFood/WrapRules")
local Rules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local Sections = require("../../../ReplicatedStorage/DalbitProfile/ProfileSections")
local StoreRetry = require("../../../ReplicatedStorage/DalbitShared/StoreRetry")
local Api = require("../../DalbitProfile/ProfileApi")
local Runtime = require("../../DalbitProfile/ProfileApiRuntime")
local Signal = require("../../DalbitProfile/ProfileSignal")
local State = require("../../DalbitProfile/ProfileState")
local Saves = require("../../DalbitProfile/ProfileSaves")
local Discovery = require("../../DalbitProfile/WrapDiscovery")
local FoodWraps = require("../FoodWraps")
local Session = require("../../DalbitProfile/ProfileSession")
local StoreSaves = require("../../DalbitProfile/StoreSaves")
local World = require("../EatMomentsWorld")
local Scope = require("../../../ReplicatedStorage/DalbitFood/Scope")

local K = Kit.Profile
local R = Rules.new(K, Catalogue, Kit.Celeb.Stars, Kit.Store.VipPass, Kit.Store)
local classics: { WrapRules.Classic } = Kit.Food.Wraps.Classics
local A, B, C, D = classics[1].id, classics[2].id, classics[3].id, classics[4].id
local BOOK, FOUND, COUNT = Names.SECTION.Wraps, Names.SECTION.Found, Names.STAT.WrapsFound
local POINTS = K.Earn.Wrap

local function bite(c: WrapRules.Classic): any
	local tokens = table.clone(c.meats)
	for _, token in c.extras do
		table.insert(tokens, token)
	end
	local info = {
		kind = Hand.ITEM.Wrap,
		first = true,
		contents = WrapRules.encode(tokens),
		sauce = if c.sauce == Names.NONE then nil else c.sauce,
	}
	assert(
		WrapRules.match(WrapRules.decode(info.contents), info.sauce :: Names.Sauce?, classics) == c.id,
		"invalid fixture recipe"
	)
	return info
end

local function freeze(value: any): any
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value do
			freeze(child)
		end
		table.freeze(value)
	end
	return value
end

local function seed(): any
	local profile = Rules.fresh()
	profile.sections[BOOK] = { [FOUND] = { [A] = true, [B] = true } }
	profile.stats[COUNT] = 2
	return freeze(Rules.encode(profile, R))
end

local function check(raw: any, ids: { string }, total: number, count: number)
	local profile = Rules.decode(Sections.copy(raw), R)
	local expected = {}
	for _, id in ids do
		expected[id] = true
	end
	assert(Sections.equal(profile.sections[BOOK][FOUND], expected), "saved membership")
	assert(profile.balance == total and profile.earned == total, "saved balance and earned")
	assert(profile.stats[COUNT] == count, "saved count")
end

type Key = { raw: any, fail: boolean?, lost: boolean? }
local function update(key: Key, transform: (any) -> any)
	if key.fail then
		error("failed before commit")
	end
	local encoded = transform(Sections.copy(key.raw))
	if encoded ~= nil then
		key.raw = freeze(encoded)
	end
	if key.lost then
		error("lost reply")
	end
end

local function config(marked: boolean): any
	local cfg = table.clone(R)
	Session.configure(cfg, Kit)
	if marked then
		cfg.wraps = Discovery.new(classics, true)
	end
	return cfg
end

local function rig(key: Key, id: string, marked: boolean, localOnly: boolean?)
	local cfg = config(marked)
	local player: any = { UserId = 7, Name = id }
	local s = State.new(Rules.session(id, nil, false, player.UserId))
	local states: { [Player]: State.State } = { [player] = s }
	local backend: Api.Backend
	local api = table.clone(Api)
	api.bind = function(b)
		backend = b
	end
	api.loaded = Signal.new()
	api.closed = Signal.new()
	api.refreshed = Signal.new()
	api.granted = Signal.new()
	api.stat = Signal.new()
	local log = { grants = 0, stats = 0, badges = 0, toasts = 0, loaded = 0 }
	local sent: { { string } } = {}
	local pending: { () -> () } = {}
	local saves: Saves.Saves<Player>
	local runtime: Runtime.Runtime
	runtime = Runtime.new({
		api = api,
		Rules = Rules,
		R = cfg,
		Catalogue = Catalogue,
		sessionOnly = localOnly,
		canGiftMoon = false,
		now = function()
			return K.DaySeconds
		end,
		usable = function()
			return {}
		end,
		ranksOf = function()
			return {}
		end,
		isStaff = function()
			return false
		end,
		stateOf = function(p)
			return if states[p] == s and s.ready then s else nil
		end,
		viewOf = function()
			return Rules.view(s.session, cfg)
		end,
		grant = function(p, _, ok, e)
			if ok then
				runtime.landed(p, e)
			end
			return ok
		end,
		notify = function()
			log.toasts += 1
		end,
		changed = function(p, st)
			if not localOnly then
				saves.schedule(p, st, K.SaveDelay)
			end
		end,
		say = function() end,
	})
	local book = FoodWraps.new({
		classics = classics,
		read = backend.read,
		discoverWrap = backend.discoverWrap,
		section = function(p)
			return backend.section(p, BOOK)
		end,
		badge = function()
			log.badges += 1
		end,
		send = function(_, ids)
			table.insert(sent, ids)
		end,
		say = function() end,
	})
	local scope = Scope.new()
	World.watchProfile(scope, api, book)
	scope:add(api.loaded:Connect(function()
		log.loaded += 1
	end))
	scope:add(api.granted:Connect(function(_, g)
		if g.kind == Api.Kind.Play then
			log.grants += 1
		end
	end))
	scope:add(api.stat:Connect(function(_, stat, n)
		if stat == COUNT then
			log.stats += n
		end
	end))
	saves = Saves.new({
		states = states,
		Rules = Rules,
		R = cfg,
		K = K,
		StoreRetry = { save = StoreRetry.save },
		key = function(p: Player)
			return tostring(p.UserId)
		end,
		world = {
			update = function(_, transform)
				update(key, transform)
			end,
			resume = function()
				error("unexpected resume")
			end,
			delay = function(_, fn)
				table.insert(pending, fn)
			end,
			wait = function() end,
			warn = function(message)
				error(message)
			end,
		},
		publish = function() end,
		landed = function(p, st, result)
			runtime.refreshed(p, st, result)
			runtime.loaded(p, st)
		end,
		closed = function(p)
			api.closed:Fire(p)
		end,
	})
	assert(not book.discover(player, bite(classics[3])) and #s.session.ledger.entries == 0, "no session")
	local available = false
	local loader = Session.loader({
		Rules = { loaded = Rules.loaded, decode = Rules.decode },
		R = cfg,
		K = K,
		key = function(p)
			return tostring(p.UserId)
		end,
		read = function()
			if not available then
				error("offline")
			end
			return Sections.copy(key.raw)
		end,
		states = states,
		wait = function() end,
		rejected = function(_, why)
			error(why)
		end,
	})
	assert(not loader.initial(player, s), "outage")
	s.ready = true
	local function load()
		available = true
		assert(loader.retry(player, s), "expected load")
		runtime.loaded(player, s)
	end
	local function quiet()
		assert(
			#sent == 0 and log.grants == 0 and log.stats == 0 and log.badges == 0 and log.toasts == 0,
			"premature effects"
		)
	end
	local function flush(): boolean
		return (saves.flush(player, s))
	end
	return {
		player = player,
		s = s,
		api = backend,
		runtime = runtime,
		saves = saves,
		book = book,
		sent = sent,
		quiet = quiet,
		log = log,
		load = load,
		tryInitial = function()
			available = true
			return loader.initial(player, s)
		end,
		flush = flush,
		pending = pending,
		close = function()
			scope:clean()
		end,
		eat = function(index: number)
			return book.discover(player, bite(classics[index]))
		end,
	}
end

local function recovery(marked: boolean, saveFirst: boolean)
	local key: Key = { raw = seed() }
	local h = rig(key, "outage", marked)
	local p, s = h.player, h.s
	local multiplier = Kit.Store.Multiplier.DoubleMoon
	Rules.setFactor(s.session, function()
		return multiplier
	end)
	h.book.send(p)
	assert(not h.eat(3), "uncertain novelty")
	assert(not h.eat(3), "repeat outage discovery")
	assert(#s.session.ledger.entries == 1 and #h.pending == 1, "one pending operation and save")
	assert(table.isfrozen(s.session.ledger.entries[1].wrap), "mutable discovery")
	h.quiet()
	multiplier = 1
	if saveFirst then
		assert(h.api.grantFixed(p, "unrelated", 1, "control"), "unrelated grant")
	else
		h.load()
		assert(Sections.equal(h.sent, { { A, B } }) and h.log.grants == 0, "load published pending discovery")
		assert(Rules.view(s.session, config(marked)).balance == 0, "provisional funds")
	end
	h.pending[1]()
	h.runtime.loaded(p, s)
	assert(h.log.loaded == 1 and h.log.grants == 1 and h.log.stats == 1 and h.log.toasts == 1, "recovery effects")
	assert(#h.sent == (if saveFirst then 1 else 2) and Sections.equal(h.sent[#h.sent], { A, B, C }), "committed order")
	check(key.raw, { A, B, C }, POINTS * Kit.Store.Multiplier.DoubleMoon + (if saveFirst then 1 else 0), 3)
	assert(not h.eat(3) and #s.session.ledger.entries == 0, "duplicate")
	h.close()
end

local function race(marked: boolean, other: number, reverse: boolean)
	local key: Key = { raw = seed() }
	local left, right = rig(key, "left", marked), rig(key, "right", marked)
	left.load()
	right.load()
	assert(left.eat(3) and right.eat(other), "authoritative novelty")
	local first, second = if reverse then right else left, if reverse then left else right
	assert(first.flush() and second.flush(), "writer failed")
	local n = if other == 3 then 1 else 2
	assert(first.log.grants == 1 and second.log.grants == n - 1, "writer effects")
	check(key.raw, if other == 3 then { A, B, C } else { A, B, C, D }, n * POINTS, 2 + n)
	left.close()
	right.close()
end

local function lostReply(marked: boolean)
	local key: Key = { raw = seed(), fail = true }
	local h = rig(key, "retry", marked)
	h.eat(3)
	local id = h.s.session.ledger.entries[1].wrap.grantId
	assert(not h.flush(), "failed write acknowledged")
	check(key.raw, { A, B }, 0, 2)
	key.fail = false
	key.lost = true
	assert(not h.flush(), "lost reply acknowledged")
	h.quiet()
	check(key.raw, { A, B, C }, POINTS, 3)
	key.lost = false
	local other = rig(key, "evict", marked)
	other.load()
	for i = 1, R.grantMemory + 1 do
		assert(other.api.grantFixed(other.player, tostring(i), 1, "other"), "eviction grant")
	end
	assert(other.flush() and table.find(key.raw.grants, id) == nil, "grant retained")
	assert(h.flush() and Sections.equal(h.sent, { { A, B, C } }), "lost reply retry")
	local effects = if marked then 1 else 0
	assert(h.log.toasts == effects and h.log.grants == effects and h.log.stats == effects, "unproven award")
	check(key.raw, { A, B, C }, POINTS + R.grantMemory + 1, 3)
	h.close()
	other.close()
end

for _, marked in { false, true } do
	for _, reverse in { false, true } do
		recovery(marked, reverse)
		race(marked, 3, reverse)
		race(marked, 4, reverse)
	end
	lostReply(marked)
	local key: Key = { raw = seed() }
	local known = rig(key, "known", marked)
	known.eat(1)
	assert(known.flush() and known.log.grants == 0, "known classic paid")
	check(key.raw, { A, B }, 0, 2)
	known.close()
	local repair = rig(key, "repair", marked)
	repair.eat(3)
	local missing = Sections.copy(seed())
	table.insert(missing.grants, repair.s.session.ledger.entries[1].wrap.grantId)
	key.raw = freeze(missing)
	assert(repair.flush() and repair.log.stats == 0 and repair.log.grants == 0, "repair paid")
	check(key.raw, { A, B, C }, 0, 2)
	repair.close()
end

do
	local h = rig({ raw = seed() }, "local", false, true)
	assert(h.eat(3) and not h.eat(3), "local novelty")
	assert(h.log.grants == 1 and h.log.stats == 1 and #h.sent == 1 and #h.pending == 0, "session only")
	h.close()
end

do
	local almost = Sections.copy(seed())
	local expected = {}
	for i, row in classics do
		table.insert(expected, row.id)
		if i ~= #classics then
			almost.sections[BOOK][FOUND][row.id] = true
		end
	end
	almost.stats[COUNT] = #classics - 1
	local key: Key = { raw = freeze(almost) }
	local old = rig(key, "depart", false)
	old.eat(#classics)
	old.quiet()
	old.saves.leave(old.player, old.s)
	assert(old.s.left and old.log.badges == 1, "leave save badge eligibility")
	check(key.raw, expected, POINTS, #classics)
	local replacement = rig(key, "return", false)
	replacement.load()
	old.pending[1]()
	old.runtime.refreshed(old.player, old.s, {})
	replacement.book.refresh(replacement.player)
	assert(replacement.player ~= old.player and replacement.player.UserId == old.player.UserId, "replacement fixture")
	assert(
		replacement.log.badges == 1 and #replacement.sent == 1 and replacement.log.grants == 0,
		"complete book refresh"
	)
	assert(not replacement.eat(#classics), "replacement paid twice")
	old.close()
	replacement.close()
end

local function direct(key: Key, cfg: any)
	local deps: StoreSaves.Deps = {
		data = {
			get = function()
				return Sections.copy(key.raw)
			end,
			update = function(_, transform)
				update(key, transform)
				return key.raw
			end,
		},
		key = function(id: number)
			return tostring(id)
		end,
		Rules = { decode = Rules.decode, merge = Rules.merge, encode = Rules.encode },
		R = cfg,
		retry = { tries = Kit.Store.Retry.Tries, gap = Kit.Store.Retry.Gap },
		StoreRetry = { attempt = StoreRetry.attempt },
		wait = function() end,
	}
	return StoreSaves.new(deps)
end
do
	local base = seed()
	local key: Key = { raw = base }
	local stale = rig(key, "stale", false)
	stale.eat(4)
	local writer = rig(key, "winner", true)
	writer.eat(3)
	assert(writer.flush(), "marked write")
	local marked = key.raw
	local legacy = direct(key, config(false))
	assert(not legacy.read(writer.player.UserId), "unrecognized marker loaded")
	assert(not stale.flush() and #stale.s.session.ledger.entries == 1, "stale prefix lost")
	stale.quiet()
	assert(not legacy.write(writer.player.UserId, function()
		return {}
	end), "incompatible direct writer")
	assert(key.raw == marked, "incompatible writer changed key")
	local snapshot = { id = "stale", sections = base.sections }
	local compatible = direct(key, config(true))
	assert(not compatible.write(writer.player.UserId, function()
		return { snapshot }
	end), "marked snapshot accepted")
	assert(
		compatible.write(writer.player.UserId, function()
			return {}
		end),
		"compatible rollback"
	)
	assert(Sections.equal(key.raw.sections, marked.sections), "rollback stripped evidence")
	-- Demonstrate why an unfenced legacy server cannot share a marked key.
	local unfenced = Rules.merge(Rules.decode(marked, R), { entries = { snapshot }, equips = {} }, R)
	assert(Sections.equal(unfenced.sections[BOOK], base.sections[BOOK]), "legacy replacement control")
	key.raw = base
	assert(stale.flush(), "compatible retry")
	assert(
		legacy.write(writer.player.UserId, function()
			return { snapshot }
		end),
		"preserve union refused"
	)
	check(key.raw, { A, B, D }, POINTS, 3)
	local malformed = Sections.copy(base)
	malformed.sections[BOOK][FOUND][C] = "bad"
	key.raw = freeze(malformed)
	assert(not legacy.read(writer.player.UserId), "malformed membership accepted")
	local future = Sections.copy(base)
	future.v = R.version + 1
	key.raw = freeze(future)
	assert(not legacy.read(writer.player.UserId), "future profile accepted")
	writer.close()
	stale.close()
end
print("PASS wrap_recovery: both orders, writers, retries, leave, replacement and rollback")

-- A server running the unmarked format must refuse unreadable data before
-- announcing authority and before either writer commits even unrelated work.
local GoalRules = require("../../../ReplicatedStorage/DalbitGoals/GoalRules")
local Goals = require("../../../ReplicatedStorage/DalbitGoals/GoalsNames")
local GOALS = Goals.Section.Saved
local function legacyPage(): any
	local now = K.DaySeconds
	local state = GoalRules.ensure(nil, now, {
		now = now,
		daySeconds = K.DaySeconds,
		seed = 13,
		roles = { Goals.Role.Host, Goals.Role.Server },
		umbraFound = false,
		missingCard = false,
		canGiftMoon = false,
	})
	return { state = state, hidden = false, flight = {} }
end

local function legacyProtection()
	local valid = Sections.copy(seed())
	local original = legacyPage()
	original.extension = { owner = "latest" }
	valid.sections[GOALS] = original
	local key: Key = { raw = freeze(valid) }
	local h = rig(key, "legacy", false)
	h.load()
	local incoming = legacyPage()
	incoming.hidden = true
	assert(h.api.setSection(h.player, GOALS, incoming), "valid legacy write")
	h.eat(3)
	local store = direct(key, config(false))
	local future = legacyPage()
	future.state.v += 1
	local broken = legacyPage()
	broken.state.week.goals[1].have = -1
	local marked = legacyPage()
	marked.goalLedgerVersion = true
	for _, page in { future, broken, marked } do
		local record = Sections.copy(seed())
		record.sections[GOALS] = page
		key.raw = freeze(record)
		assert(not store.read(h.player.UserId), "incompatible page read")
		local join = rig(key, "reject", false)
		local accepted, why = join.tryInitial()
		assert(
			not accepted and why ~= nil and not join.s.session.ledger.loaded,
			"incompatible load became authoritative"
		)
		join.quiet()
		join.close()
		assert(not h.api.setSection(h.player, GOALS, page), "invalid snapshot queued")
		assert(not h.flush() and #h.s.session.ledger.entries == 2, "incompatible write acknowledged")
		assert(not store.write(h.player.UserId, function()
			return {}
		end), "direct write accepted")
		assert(key.raw == record and h.log.grants == 0, "incompatible save changed data or paid")
	end
	key.raw = valid
	assert(h.flush(), "retry failed")
	local saved = key.raw.sections[GOALS]
	assert(
		saved.hidden and saved.goalLedgerVersion == nil and Sections.equal(saved.extension, original.extension),
		"legacy sibling lost"
	)
	local stale = legacyPage()
	stale.extension = { owner = "stale" }
	assert(
		store.write(h.player.UserId, function()
			return { { id = "direct", sections = { [GOALS] = stale } } }
		end),
		"legacy direct snapshot"
	)
	local page = key.raw.sections[GOALS]
	assert(
		page.hidden == false and page.goalLedgerVersion == nil and Sections.equal(page.extension, original.extension),
		"direct snapshot lost sibling"
	)
	h.close()
end
legacyProtection()
print("PASS legacy goals preflight and sibling preservation on both writers")
