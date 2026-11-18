--!strict
-- Offline tests for ProfileApi and its parts (ProfileSignal, ProfileGrant, ProfileApiRuntime): the signals' payloads,
-- grantFixed and grantPlay (idempotence, the multiplier), sections, read and titles on fake server functions. Run from
-- the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ProfileApi = require("../ProfileApi")
local ProfileApiRuntime = require("../ProfileApiRuntime")
local ProfileGrant = require("../ProfileGrant")
local ProfileSignal = require("../ProfileSignal")
local ProfileState = require("../ProfileState")
local ProfileRules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local Catalogue = require("../../../../build/Catalogue")

-- the luau CLI has no warn: the signal's failures go to the tests' own, which counts them
local warned = 0
local function count()
	warned += 1
end

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local err: any = nil
	local ok = xpcall(fn, function(e: any)
		err = e
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local K = {
	Version = 1,
	DaySeconds = 86400,
	GrantMemory = 1000,
	Earn = {
		Welcome = 100,
		Meal = 20,
		Toast = 5,
		Job = 5,
		Shift = 50,
		Visit = 25,
		Daily = 10,
		Celeb = 15,
		Umbra = 100,
		Chef = 10,
	},
	Spend = { Spill = 5 },
	Chef = { MinPieces = 3 },
	Spill = { Free = 2 },
	Meal = { MinBites = 3, AwaySeconds = 120 },
	Shift = { MinMinutes = 15, MinJobs = 3 },
	FirstShift = { MinMinutes = 5, MinJobs = 3 },
	VisitAreas = { "HwaMain", "Umbra" },
	Stats = { Table = { "meals" } },
	StatGroups = { "Table" },
	Counters = { "meals", "toasts", "greatSets", "nightsOut", "skyGardenNights" },
	Best = { "toastTable" },
}
local STORE = { Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 }, VipPass = "Vip", DoublePass = "DoubleMoon" }
local R = ProfileRules.new(K, Catalogue, { star_a = { group = "g" } }, STORE.VipPass, STORE)
local NOW = 1000000

-- the Grant of an entry that is one
local function grantOf(e: any): ProfileGrant.Grant
	return assert(ProfileGrant.of(e), "the entry is no grant")
end

type Log = {
	loaded: number,
	granted: { any },
	stat: { any },
	purchased: { any },
	toasts: { any },
	warns: { string },
	saves: number,
	quiet: boolean?, -- the quiet argument the last grant that landed received
}

-- a runtime on one fake player with the given factor; `loaded` false gives no state
local function rig(factor: number, loaded: boolean)
	local player: any = { Name = "p" }
	local s = ProfileState.new(ProfileRules.session("sid", ProfileRules.decode({}, R), true))
	ProfileRules.setFactor(s.session, function(): number
		return factor
	end)
	local log: Log = { loaded = 0, granted = {}, stat = {}, purchased = {}, toasts = {}, warns = {}, saves = 0 }
	local api = {
		loaded = ProfileSignal.new() :: ProfileSignal.Signal<Player>,
		granted = ProfileSignal.new() :: ProfileSignal.Signal<Player, ProfileGrant.Grant>,
		stat = ProfileSignal.new() :: ProfileSignal.Signal<Player, string, number>,
		purchased = ProfileSignal.new() :: ProfileSignal.Signal<Player, string, string, boolean>,
		Currency = ProfileApi.Currency,
		bind = ProfileApi.bind,
	}
	api.loaded:Connect(function()
		log.loaded += 1
	end)
	api.granted:Connect(function(_p, g)
		table.insert(log.granted, g)
	end)
	api.stat:Connect(function(_p, name, n)
		table.insert(log.stat, { name = name, n = n })
	end)
	api.purchased:Connect(function(_p, item, currency, gift)
		table.insert(log.purchased, { item = item, currency = currency, gift = gift })
	end)
	local backend: any = nil
	local fake: any = setmetatable({
		bind = function(b: any)
			backend = b
		end,
	}, { __index = api })
	local runtime
	runtime = ProfileApiRuntime.new({
		api = fake,
		Rules = ProfileRules,
		R = R,
		Catalogue = Catalogue,
		now = function(): number
			return NOW
		end,
		usable = function(_v: any, _staff: boolean): { string }
			return { "Host", "Server" }
		end,
		ranksOf = function(_v: any): { [string]: ProfileApi.Rank }
			return { Host = { shifts = 0, rank = "NEW", nextAt = 5 } }
		end,
		stateOf = function(_p: Player): ProfileState.State?
			return if loaded then s else nil
		end,
		viewOf = function(_p: Player, st: ProfileState.State): any
			return (ProfileRules.view(st.session, R))
		end,
		isStaff = function(_p: Player): boolean
			return false
		end,
		grant = function(p: Player, _st: ProfileState.State, ok: boolean, e: any, quiet: boolean?): boolean
			if ok then
				log.quiet = quiet
				if quiet ~= true then
					table.insert(log.toasts, { points = e.points, word = e.word })
				end
				log.saves += 1
				runtime.landed(p, e)
			end
			return ok
		end,
		changed = function() end,
		say = function(_key: string, message: string)
			table.insert(log.warns, message)
		end,
	})
	return player, s, backend, runtime, log
end

test("the signal runs handlers in order, stops after Disconnect, and one that errors does not stop the rest", function()
	local sig = ProfileSignal.new(count) :: ProfileSignal.Signal<number>
	local seen: { string } = {}
	sig:Connect(function(n)
		table.insert(seen, "a" .. n)
	end)
	sig:Connect(function()
		error("boom")
	end)
	local c = sig:Connect(function(n)
		table.insert(seen, "c" .. n)
	end)
	sig:Fire(1)
	c:Disconnect()
	sig:Fire(2)
	eq(table.concat(seen, ","), "a1,c1,a2", "order and disconnect")
	eq(c.Connected, false, "connected flag")
	eq(warned, 2, "the failing handler was warned on each fire")
end)

test(
	"grantFixed: toast words, never multiplied, a repeat id counts once, granted fires with the final points",
	function()
		local player, s, b, _, log = rig(3, true)
		eq(b.grantFixed(player, "first_night", 40, "FIRST NIGHT"), true, "first")
		eq(b.grantFixed(player, "first_night", 40, "FIRST NIGHT"), false, "repeat")
		eq(ProfileRules.view(s.session, R).balance, 40, "balance once, unscaled")
		eq(log.toasts[1].word, "FIRST NIGHT", "word")
		eq(#log.granted, 1, "one grant")
		eq(log.granted[1].kind, "Fixed", "kind")
		eq(log.granted[1].points, 40, "points")
		eq(log.granted[1].id, "fixed:first_night", "id")
		eq(#log.warns, 0, "a repeat is quiet")
	end
)

test("grantPlay is multiplied: 5 at 1.5 is 8 in the toast, the grant and the balance", function()
	local player, s, b, _, log = rig(1.5, true)
	eq(b.grantPlay(player, "team", 5, "TEAM"), true, "granted")
	eq(log.toasts[1].points, 8, "toast")
	eq(log.granted[1].points, 8, "grant")
	eq(ProfileRules.view(s.session, R).balance, 8, "balance")
	eq(b.grantPlay(player, "team", 5, "TEAM"), false, "repeat")
end)

test("grantPlay quiet: the points land, count and fire granted (multiplied), with no toast", function()
	local player, s, b, _, log = rig(1.5, true)
	eq(b.grantPlay(player, "perfect", 5, "PERFECT", true), true, "granted")
	eq(log.quiet, true, "quiet reaches the server's grant")
	eq(#log.toasts, 0, "no toast")
	eq(#log.granted, 1, "granted fired")
	eq(log.granted[1].kind, "Play", "kind")
	eq(log.granted[1].points, 8, "grant points, multiplied")
	eq(ProfileRules.view(s.session, R).balance, 8, "balance")
	eq(log.saves, 1, "counted for the save")
	eq(b.grantPlay(player, "perfect", 5, "PERFECT", true), false, "a repeat id still counts once")
end)

test("grantPlay without quiet is unchanged: it toasts and passes quiet as nil", function()
	local player, _, b, _, log = rig(1, true)
	eq(b.grantPlay(player, "bite", 5, "BITE"), true, "granted")
	eq(log.quiet, nil, "no quiet")
	eq(#log.toasts, 1, "toast")
	eq(log.toasts[1].points, 5, "toast points")
	eq(b.grantFixed(player, "fx", 7, "FX"), true, "fixed")
	eq(log.quiet, nil, "fixed has no quiet")
	eq(#log.toasts, 2, "fixed toast")
end)

test("no loaded profile: false or nil with a warning, nothing fired", function()
	local player, _, b, _, log = rig(1, false)
	eq(b.grantFixed(player, "x", 5, "W"), false, "fixed")
	eq(b.grantPlay(player, "x", 5, "W"), false, "play")
	eq(b.grantTitle(player, "title_head_chef"), false, "title")
	eq(b.section(player, "q"), nil, "section")
	eq(b.setSection(player, "q", { a = 1 }), false, "setSection")
	eq(b.read(player), nil, "read")
	eq(#log.warns > 0, true, "warned")
	eq(#log.granted, 0, "nothing fired")
end)

test("a malformed grant warns once with its reason and gives false", function()
	local player, _, b, _, log = rig(1, true)
	eq(b.grantFixed(player, "x", 2.5, "W"), false, "fraction")
	eq(#log.warns, 1, "warned")
end)

test("sections: save, read a copy, same data is false, round trip through the profile", function()
	local player, s, b = rig(1, true)
	eq(b.setSection(player, "q", { n = 1 }), true, "saved")
	eq(b.setSection(player, "q", { n = 1 }), false, "same")
	eq(b.section(player, "q").n, 1, "read")
	local stored = ProfileRules.decode(ProfileRules.encode(ProfileRules.view(s.session, R), R), R)
	eq(stored.sections.q.n, 1, "stored")
end)

test("a section save publishes no grant (bookkeeping) but is saved", function()
	local player, _, b, _, log = rig(1, true)
	b.setSection(player, "q", { n = 1 })
	eq(#log.granted, 0, "no grant")
	eq(log.saves, 1, "saved")
end)

test("grantTitle gives an earned title once and read lists it; roles and ranks are the roles module's", function()
	local player, _, b = rig(1, true)
	eq(b.grantTitle(player, "title_head_chef"), true, "given")
	eq(b.grantTitle(player, "title_head_chef"), false, "again")
	local r = b.read(player)
	eq(table.find(r.titles, "title_head_chef") ~= nil, true, "listed")
	eq(table.concat(r.roles, ","), "Host,Server", "roles")
	eq(r.ranks.Host.rank, "NEW", "ranks come from the roles module")
	eq(r.nightsOut, 0, "nights out")
end)

test("bump: a known counter lands and fires stat, no MOON; an unknown stat or a bad delta is refused", function()
	local player, s, b, _, log = rig(1, true)
	eq(b.bump(player, "toasts", 2), true, "known counter")
	eq(ProfileRules.view(s.session, R).stats.toasts, 2, "counted")
	eq(ProfileRules.view(s.session, R).balance, 0, "no MOON")
	eq(log.stat[1].name, "toasts", "stat name fired")
	eq(log.stat[1].n, 2, "stat delta fired")
	eq(b.bump(player, "balance", 1), false, "unknown stat")
	eq(b.bump(player, "toasts", 0), false, "zero")
	eq(b.bump(player, "toasts", -1), false, "negative")
	eq(b.bump(player, "toasts", 1.5), false, "fraction")
	eq(ProfileRules.view(s.session, R).stats.toasts, 2, "refusals counted nothing")
	eq(#log.warns, 4, "each refusal warned")
	local gone, _, gb = rig(1, false)
	eq(gb.bump(gone, "toasts", 1), false, "no profile")
end)

test("bump: HEADLINER is earned at the Catalogue's greatSets count, not before", function()
	local player, s, b = rig(1, true)
	local rule = assert(Catalogue.Items.title_headliner.earn, "HEADLINER has no earn rule")
	eq(b.bump(player, rule.stat, rule.at - 1), true, "one short")
	eq(ProfileRules.view(s.session, R).owned.title_headliner, nil, "not yet")
	eq(b.bump(player, rule.stat, 1), true, "the last")
	eq(ProfileRules.view(s.session, R).owned.title_headliner, true, "earned")
end)

test("read: nightsOut counts, album lists the star ids sorted", function()
	local player, s, b = rig(1, true)
	ProfileRules.daily(s.session, NOW, R)
	ProfileRules.card(s.session, "star_a", NOW, R)
	local r = b.read(player)
	eq(r.nightsOut, 1, "nightsOut")
	eq(table.concat(r.album, ","), "star_a", "album")
end)

test(
	"ProfileGrant: a Meal's tableKey, a Toast's count, a Visit's area, a Shift's role, a Celeb's and Card's star",
	function()
		local player, s, b, _, log = rig(1, true)
		ProfileRules.setFactor(s.session, nil)
		local _ = b
		local meal = grantOf(
			select(
				2,
				ProfileRules.meal(s.session, { id = "t1:1:100", seat = "t1", bites = 5, start = NOW - 600 }, NOW, R)
			)
		)
		eq(meal.kind, "Meal", "meal kind")
		eq(meal.tableKey, "t1", "table key")
		eq(meal.points, 20, "points")
		local toast = grantOf(select(2, ProfileRules.toast(s.session, { meal = nil, atTable = 4 }, NOW, R)))
		eq(toast.count, 4, "people")
		eq(grantOf(select(2, ProfileRules.visit(s.session, "Umbra", NOW, R))).area, "Umbra", "area")
		eq(grantOf(select(2, ProfileRules.celeb(s.session, "star_a", "j", 1, NOW, R))).star, "star_a", "celeb star")
		eq(grantOf(select(2, ProfileRules.card(s.session, "star_a", NOW, R))).star, "star_a", "card star")
		ProfileRules.clockIn(s.session, "Server", NOW - 3600)
		for _ = 1, 3 do
			ProfileRules.job(s.session, {}, NOW, R)
		end
		eq(grantOf(select(2, ProfileRules.clockOut(s.session, NOW, R))).role, "Server", "role")
		eq(ProfileGrant.of({ id = "x", stats = { meals = 1 } }), nil, "a stat-only entry is no grant")
		eq(ProfileGrant.of({ id = "x", kind = "Receipt" }), nil, "bookkeeping")
		eq(grantOf({ id = "x", kind = "Gifted", item = "i" }).kind, "GiftReceived", "gift received")
		local _ = player
		local _ = log
	end
)

test("landed fires granted and a stat signal per counter; Enter has points 0 and the area", function()
	local player, s, _, rt, log = rig(1, true)
	local _, e = ProfileRules.meal(s.session, { id = "t1:1:100", seat = "t1", bites = 5, start = NOW - 600 }, NOW, R)
	rt.landed(player, e)
	eq(log.stat[1].name, "meals", "stat name")
	eq(log.stat[1].n, 1, "delta")
	rt.enter(player, s, "Umbra")
	rt.enter(player, s, "Umbra")
	local enter = log.granted[#log.granted]
	eq(enter.kind, "Enter", "kind")
	eq(enter.points, 0, "points")
	eq(enter.area, "Umbra", "area")
	eq(enter.id ~= log.granted[#log.granted - 1].id, true, "each entry its own id")
end)

test("order fires granted with an Order grant: points 0, the table, an id of its own, no stat", function()
	local player, s, _, rt, log = rig(1, true)
	rt.order(player, s, "t7")
	rt.order(player, s, "t7")
	local g = log.granted[1]
	eq(g.kind, "Order", "kind")
	eq(g.points, 0, "points")
	eq(g.tableKey, "t7", "table")
	eq(g.id ~= log.granted[2].id, true, "each order its own id")
	eq(#log.stat, 0, "no stat")
end)

test("purchased and the store's events: Robux item for the buyer, gift for the buyer, pack", function()
	local player, s, _, rt, log = rig(1, true)
	rt.purchased(player, "obsidian_chopsticks", "Moon", false)
	eq(log.purchased[1].currency, "Moon", "currency")
	rt.storeItem(player, s, "aurora_scarf", false, nil)
	eq(log.granted[1].kind, "Premium", "premium")
	eq(log.purchased[2].currency, "Robux", "robux")
	local buyer: any = { Name = "b" }
	rt.storeItem(player, s, "neon_fan", true, buyer)
	eq(log.granted[2].kind, "GiftReceived", "gift received")
	eq(log.purchased[3].gift, true, "gift flag")
	rt.storeMoon(player, s, 500, "Moon500")
	eq(log.granted[3].kind, "Pack", "pack")
	eq(log.granted[3].points, 500, "pack points")
	eq(log.purchased[4].item, "Moon500", "pack key")
end)

test(
	"loaded fires once per state, however often the server announces it (a double fire would double a listener's work)",
	function()
		local player, s, _, rt, log = rig(1, true)
		rt.loaded(player, s)
		rt.loaded(player, s)
		eq(log.loaded, 1, "fired once")
	end
)

test(
	"loaded fires again for a new session's state (a repeat of the guard across sessions would silence a rejoin)",
	function()
		local player, s, _, rt, log = rig(1, true)
		local other = ProfileState.new(ProfileRules.session("sid2", ProfileRules.decode({}, R), true))
		rt.loaded(player, s)
		rt.loaded(player, other)
		eq(log.loaded, 2, "once per state")
	end
)

test("read: meals is the saved meals-eaten stat (0 before a meal, then each counted meal)", function()
	local player, s, b, rt = rig(1, true)
	eq(b.read(player).meals, 0, "none yet")
	local _, e = ProfileRules.meal(s.session, { id = "t1:1:100", seat = "t1", bites = 5, start = NOW - 600 }, NOW, R)
	rt.landed(player, e)
	eq(b.read(player).meals, 1, "one meal")
end)

test(
	"read: umbraFound is false until UMBRA is found, then true (a goal offered before would be unreachable)",
	function()
		local player, s, b, rt = rig(1, true)
		eq(b.read(player).umbraFound, false, "not found yet")
		local _, e = ProfileRules.umbra(s.session, NOW, R)
		rt.landed(player, e)
		eq(b.read(player).umbraFound, true, "found")
	end
)

test("read: owns is ownership as of the read (stored or earned), never a VIP pass's use, false for a bad id", function()
	local player, s, b = rig(1, true)
	local stored = ProfileRules.decode({ owned = { obsidian_chopsticks = true } }, R)
	stored.passes[STORE.VipPass] = true
	s.session.stored = stored
	local before = b.read(player)
	eq(before.owns("obsidian_chopsticks"), true, "stored as owned")
	eq(before.owns("chopsticks_lacquer"), false, "not owned")
	eq(ProfileRules.usable(ProfileRules.view(s.session, R), "gold_moon_chopsticks", false, R), true, "VIP usable")
	eq(before.owns("gold_moon_chopsticks"), false, "usable through the pass is not owned")
	eq(before.owns((nil :: any) :: string), false, "a non-string id")
	eq(b.grantTitle(player, "title_head_chef"), true, "earned this session")
	eq(before.owns("title_head_chef"), false, "an earlier read keeps its moment")
	eq(b.read(player).owns("title_head_chef"), true, "a later read sees the session's grant")
end)

test("rolesOf lists distinct roles in the roster's order", function()
	eq(
		table.concat(ProfileApiRuntime.rolesOf({ { role = "Host" }, { role = "Server" }, { role = "Host" } }), ","),
		"Host,Server",
		"roles"
	)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
