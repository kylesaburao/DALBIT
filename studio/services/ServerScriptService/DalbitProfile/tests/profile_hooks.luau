--!strict
-- Offline tests for ProfileHooks' food handlers (the tablet order and the perfectly grilled piece) on fake server
-- functions and the real ProfileRules. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/profile_hooks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ProfileHooks = require("../ProfileHooks")
local ProfileKinds = require("../../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local ProfileRules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local ProfileState = require("../ProfileState")
local Catalogue = require("../../../../build/Catalogue")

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

local STAT = ProfileKinds.Stat.PerfectPieces
local K = {
	Version = 1,
	DaySeconds = 86400,
	GrantMemory = 1000,
	Earn = { Welcome = 100 },
	Spend = { Spill = 5 },
	Chef = { MinPieces = 3 },
	Spill = { Free = 2 },
	Meal = { MinBites = 3, AwaySeconds = 120 },
	Shift = { MinMinutes = 15, MinJobs = 3 },
	VisitAreas = { "HwaMain" },
	Stats = { Table = { STAT } },
	StatGroups = { "Table" },
	Counters = { STAT, "meals", "toasts", "nightsOut", "skyGardenNights" },
	Best = { "toastTable" },
}
local STORE = { Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 }, VipPass = "Vip", DoublePass = "DoubleMoon" }
local R = ProfileRules.new(K, Catalogue, {}, STORE.VipPass, STORE)
local ORDER_PATH, PERFECT_PATH = "order.path", "perfect.path"

type Rig = {
	deps: ProfileHooks.Deps,
	s: ProfileState.State,
	orders: { any },
	stats: { any },
	grants: number,
	said: { string },
}

-- a hooks rig: grantState gives the state (or nil when `loaded` is false); grant records the stats a landed entry carries
local function rig(loaded: boolean): Rig
	local s = ProfileState.new(ProfileRules.session("sid", ProfileRules.decode({}, R), true))
	local r: any = { s = s, orders = {}, stats = {}, grants = 0, said = {} }
	r.deps = {
		H = {},
		foodEvents = { Order = ORDER_PATH, Perfect = PERFECT_PATH },
		watch = function() end,
		say = function(_key: string, message: string)
			table.insert(r.said, message)
		end,
		scope = nil,
		Rules = ProfileRules,
		R = R,
		now = function()
			return 1000000
		end,
		grantState = function(_p: any, _hook: string): ProfileState.State?
			return if loaded then s else nil
		end,
		grant = function(_p: Player, _s: ProfileState.State, ok: boolean, e: any): boolean
			if ok then
				r.grants += 1
				for name, n in e.stats do
					table.insert(r.stats, { name = name, n = n })
				end
			end
			return ok
		end,
		order = function(_p: Player, _s: ProfileState.State, tableKey: string)
			table.insert(r.orders, tableKey)
		end,
		met = function() end,
	}
	return r :: Rig
end

local player: any = { Name = "p" }

test("an order publishes one Order grant with the table key and counts no stat", function()
	local r = rig(true)
	ProfileHooks.onOrder(r.deps, player, "t1")
	eq(#r.orders, 1, "one order published")
	eq(r.orders[1], "t1", "the table key")
	eq(r.grants, 0, "no ledger grant and no stat")
end)

test("an order with a non-string table key is dropped, not published", function()
	local r = rig(true)
	ProfileHooks.onOrder(r.deps, player, 5)
	eq(#r.orders, 0, "a bad key publishes nothing")
	eq(#r.said, 1, "and says why")
end)

test("an order for a player with no profile is dropped", function()
	local r = rig(false)
	ProfileHooks.onOrder(r.deps, player, "t1")
	eq(#r.orders, 0, "no profile, no grant")
end)

test("a perfect piece counts perfectPieces once, through the grant path", function()
	local r = rig(true)
	ProfileHooks.onPerfect(r.deps, player)
	eq(r.grants, 1, "one grant landed")
	eq(r.stats[1].name, STAT, "the stat's name")
	eq(r.stats[1].n, 1, "one piece")
	ProfileHooks.onPerfect(r.deps, player)
	eq(#r.stats, 2, "each piece its own entry")
	eq(ProfileRules.view(r.s.session, R).stats[STAT], 2, "the session's count")
end)

test("a perfect piece for a player with no profile counts nothing", function()
	local r = rig(false)
	ProfileHooks.onPerfect(r.deps, player)
	eq(r.grants, 0, "no profile, no count")
end)

test("GRILL MASTER unlocks at its threshold from the hook's perfect pieces, and not one piece before", function()
	local r = rig(true)
	local TITLE = "title_grill_master"
	local rule: any = nil
	for _, item in Catalogue.Items do
		if item.id == TITLE then
			rule = item.earn
		end
	end
	assert(rule ~= nil and rule.stat == STAT, "its earn rule reads the hook's stat")
	for _ = 1, rule.at - 1 do
		ProfileHooks.onPerfect(r.deps, player)
	end
	eq(ProfileRules.view(r.s.session, R).owned[TITLE], nil, "locked one piece short")
	ProfileHooks.onPerfect(r.deps, player)
	eq(ProfileRules.view(r.s.session, R).owned[TITLE] ~= nil, true, "unlocked at the threshold")
end)

test("eventPath joins the service, folder and event with dots", function()
	eq(ProfileHooks.eventPath("F", "E"), "ServerStorage.F.E", "path")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
