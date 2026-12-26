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

local K = Kit.Profile
local R = Rules.new(K, Catalogue, Kit.Celeb.Stars, Kit.Store.VipPass, Kit.Store)
local classics: { WrapRules.Classic } = Kit.Food.Wraps.Classics
local A, B, C, D = classics[1].id, classics[2].id, classics[3].id, classics[4].id
local BOOK, FOUND, COUNT = Names.SECTION.Wraps, Names.SECTION.Found, Names.STAT.WrapsFound
local POINTS, WORD = K.Earn.Wrap, K.ToastWords.Wrap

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

local function rig(localOnly: boolean)
	local db = seed()
	local player: any = { UserId = 7, Name = "diner" }
	local s = State.new(Rules.session("diner", nil, false, player.UserId))
	local states: { [Player]: State.State } = { [player] = s }
	local backend: Api.Backend
	local api = table.clone(Api)
	api.bind = function(b)
		backend = b
	end
	api.loaded = Signal.new()
	api.granted = Signal.new()
	api.stat = Signal.new()
	local grants, stats, badges = 0, 0, 0
	local sent: { { string } } = {}
	local runtime: Runtime.Runtime
	runtime = Runtime.new({
		api = api,
		Rules = Rules,
		R = R,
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
			return if p == player and s.ready then s else nil
		end,
		viewOf = function()
			return Rules.view(s.session, R)
		end,
		grant = function(p, _, ok, e)
			if ok then
				runtime.landed(p, e)
			end
			return ok
		end,
		changed = function() end,
		say = function() end,
	})
	local book = FoodWraps.new({
		classics = classics,
		points = POINTS,
		word = WORD,
		read = backend.read,
		section = function(p)
			return backend.section(p, BOOK)
		end,
		setSection = function(p, data)
			return backend.setSection(p, BOOK, data)
		end,
		grant = backend.grantPlay,
		bump = backend.bump,
		badge = function()
			badges += 1
		end,
		send = function(_, ids)
			table.insert(sent, ids)
		end,
		say = function() end,
	})
	local listeners = {
		api.loaded:Connect(book.send),
		api.granted:Connect(function()
			grants += 1
		end),
		api.stat:Connect(function(_, stat, n)
			if stat == COUNT then
				stats += n
			end
		end),
	}
	local saves = Saves.new({
		states = states,
		Rules = Rules,
		R = R,
		K = K,
		StoreRetry = { save = StoreRetry.save },
		key = function(p: Player)
			return tostring(p.UserId)
		end,
		world = {
			update = function(_, transform)
				db = freeze(transform(Sections.copy(db)))
			end,
			resume = function()
				error("unexpected resume")
			end,
			delay = function()
				error("unexpected delay")
			end,
			wait = function() end,
			warn = function(message)
				error(message)
			end,
		},
		publish = function() end,
		landed = runtime.loaded,
	})
	assert(not book.discover(player, bite(classics[3])) and #s.session.ledger.entries == 0, "no session")
	s.ready = true
	local function quiet()
		assert(#sent == 0 and grants == 0 and stats == 0 and badges == 0, "premature effects")
	end
	local function close()
		for _, c in listeners do
			c:Disconnect()
		end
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
		close = close,
		db = function()
			return db
		end,
		effects = function()
			return grants, stats, badges
		end,
	}
end

for _, saveFirst in { false, true } do
	local h = rig(false)
	local p, s = h.player, h.s
	h.book.send(p)
	local result = h.book.discover(p, bite(classics[3]))
	h.quiet()
	print("VD-12 producer", saveFirst, result, #s.session.ledger.entries)
	if saveFirst then
		assert(h.api.grantFixed(p, "unrelated", 1, "control"))
		assert(h.saves.flush(p, s))
	else
		Rules.loaded(s.session, Rules.decode(h.db(), R))
	end
	h.runtime.loaded(p, s)
	assert(#h.sent == 1 and h.sent[1][1] == A and h.sent[1][2] == B, "saved book lost")
	print("VD-12 C recovered", table.find(h.sent[1], C) ~= nil)
	check(h.db(), { A, B }, if saveFirst then 1 else 0, 2)
	h.close()
end

do
	local h = rig(true)
	assert(h.book.discover(h.player, bite(classics[3])))
	local grants, stats, badges = h.effects()
	assert(grants == 1 and stats == 1 and badges == 0 and #h.sent == 1, "session only")
	h.close()
end

-- Isolated candidate. No claim that the producer queued this operation.
local function operation(token: string, id: string, factor: number): Discovery.Operation
	local session = Rules.session(token, nil, false)
	Rules.setFactor(session, function()
		return factor
	end)
	local ok, grant = Rules.play(session, { id = Names.GRANT.Wrap .. id, word = WORD, points = POINTS }, R)
	assert(ok, "fixture play rejected")
	return table.freeze({ token = token, classic = id, grantId = grant.id, points = grant.points, word = grant.word })
end

local function commit(reducer: Discovery.Reducer, raw: any, op: Discovery.Operation)
	local profile = Rules.decode(Sections.copy(raw), R)
	local paid = {}
	for _, id in profile.grants do
		paid[id] = true
	end
	local book, award, ack = reducer.apply(profile.sections[BOOK], op, paid)
	profile.sections[BOOK] = book
	local session = Rules.session(op.token, profile, true)
	if award then
		assert(Rules.play(session, { id = Names.GRANT.Wrap .. op.classic, points = op.points, word = op.word }, R))
		assert(Rules.count(session, COUNT, 1, K.DaySeconds, R))
	end
	return freeze(Rules.encode(Rules.view(session, R), R)), award, ack
end

for _, marked in { false, true } do
	local reducer = Discovery.new(classics, marked)
	local left = operation("left", C, Kit.Store.Multiplier.DoubleMoon)
	local base = seed()
	local prize = POINTS * Kit.Store.Multiplier.DoubleMoon
	for _, other in { C, D } do
		local right = operation("right", other, 1)
		for _, reverse in { false, true } do
			local first, second = if reverse then right else left, if reverse then left else right
			local one, won = commit(reducer, base, first)
			assert(won, "first classic")
			local two, added, ack = commit(reducer, one, second)
			assert(added == (other == D) and ack == added, "concurrent winners")
			if other == D then
				check(two, { A, B, C, D }, prize + POINTS, 4)
			else
				check(two, { A, B, C }, if reverse then POINTS else prize, 3)
			end
		end
	end
	local known, won = commit(reducer, base, operation("known", A, 1))
	assert(not won, "known classic paid")
	check(known, { A, B }, 0, 2)
	local repaired = Sections.copy(base)
	table.insert(repaired.grants, left.grantId)
	local fixed, paid, ack = commit(reducer, repaired, left)
	assert(not paid and not ack, "repair paid")
	check(fixed, { A, B, C }, 0, 2)
	local durable = commit(reducer, base, left)
	local session = Rules.session("evict", Rules.decode(durable, R), true)
	for i = 1, R.grantMemory + 1 do
		assert(Rules.fixed(session, { id = tostring(i), points = 1, word = "other" }, R))
	end
	local trimmed = Rules.encode(Rules.view(session, R), R)
	assert(table.find(trimmed.grants, left.grantId) == nil, "grant retained")
	local replay, again, recovered = commit(reducer, trimmed, left)
	assert(not again and recovered == marked, "retry outcome")
	check(replay, { A, B, C }, prize + R.grantMemory + 1, 3)
	check(base, { A, B }, 0, 2)
	local legacy = Discovery.new(classics, false)
	if marked then
		assert(not pcall(legacy.prepare, replay.sections[BOOK]), "legacy accepted marked book")
	else
		local merged = legacy.preserve(replay.sections[BOOK], base.sections[BOOK])
		assert(Sections.equal(merged, { [FOUND] = { [A] = true, [B] = true, [C] = true } }), "legacy union lost member")
	end
end
print("PASS wrap recovery safety and isolated reducer")
