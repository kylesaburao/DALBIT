--!strict
-- Offline tests for the role ladders and the role locks (brief 61 items 34 and 35): ProfileRanks, ProfileLocks and the
-- profile rules they ride on (the unlocked field, the refused unlock at the merge). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitProfile/tests/roles.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The ladder's steps and the
-- locks are the tests' own values, so a change to Kit's never changes what the code is held to (profile.luau holds Kit's
-- to the design).
local ProfileKinds = require("../ProfileKinds")
local ProfileLocks = require("../ProfileLocks")
local ProfileRanks = require("../ProfileRanks")
local ProfileRules = require("../ProfileRules")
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

local RANKS: ProfileRanks.Config = {
	Roles = { "Host", "Server", "Dj" },
	Steps = {
		{ Name = "NEW", At = 0 },
		{ Name = "CREW", At = 5 },
		{ Name = "SENIOR", At = 15 },
		{ Name = "LEAD", At = 30 },
	},
	Piping = { SENIOR = "Brass", LEAD = "Gold" },
}
local LOCKS: ProfileLocks.Config = {
	Bartender = { Moon = 1000, Roles = { "Bartender" } },
	Chef = { Moon = 1500, Roles = { "Cook", "Pass" } },
	Dj = { Moon = 2500, Roles = { "Dj" } },
}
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
	VisitAreas = { "HwaMain" },
	Stats = { Table = { "meals" } },
	StatGroups = { "Table" },
	Counters = { "meals", "toasts", "nightsOut", "skyGardenNights" },
	Best = { "toastTable" },
}
local R = ProfileRules.new(
	K,
	Catalogue,
	{},
	"Vip",
	{ Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 }, VipPass = "Vip", DoublePass = "DoubleMoon" }
)
local ranks = ProfileRanks.new(RANKS)
local locks = ProfileLocks.new(LOCKS, ProfileRules)

test(
	"rankOf: each step begins at its count and not a shift before (a boundary off by one pays a rank early or late)",
	function()
		eq(ranks.rankOf(0), "NEW", "0")
		eq(ranks.rankOf(4), "NEW", "4")
		eq(ranks.rankOf(5), "CREW", "5")
		eq(ranks.rankOf(14), "CREW", "14")
		eq(ranks.rankOf(15), "SENIOR", "15")
		eq(ranks.rankOf(29), "SENIOR", "29")
		eq(ranks.rankOf(30), "LEAD", "30")
		eq(ranks.rankOf(400), "LEAD", "400")
	end
)

test(
	"risen: names a rank only when the shift crossed a step, once (a rank-up granted twice, or never, pays wrong)",
	function()
		eq(ranks.risen(4, 5), "CREW", "4 to 5")
		eq(ranks.risen(5, 6), nil, "5 to 6")
		eq(ranks.risen(14, 15), "SENIOR", "14 to 15")
		eq(ranks.risen(29, 30), "LEAD", "29 to 30")
		eq(ranks.risen(30, 31), nil, "past LEAD")
		eq(ranks.risen(0, 1), nil, "first shift")
		eq(ranks.risen(5, 5), nil, "no change")
	end
)

test("word and piping: NEW shows no word; only SENIOR and LEAD wear piping", function()
	eq(ranks.word("NEW"), nil, "NEW")
	eq(ranks.word("CREW"), "CREW", "CREW")
	eq(ranks.piping("CREW"), nil, "CREW piping")
	eq(ranks.piping("SENIOR"), "Brass", "SENIOR piping")
	eq(ranks.piping("LEAD"), "Gold", "LEAD piping")
end)

test("read: a ladder for each listed role with its shifts, rank and the count of the next step", function()
	local r = ranks.read({ Server = 7, Cook = 99 })
	eq(r.Host.rank, "NEW", "Host")
	eq(r.Host.nextAt, 5, "Host next")
	eq(r.Host.nextName, "CREW", "first promotion")
	eq(r.Server.rank, "CREW", "Server")
	eq(r.Server.nextAt, 15, "Server next")
	eq(r.Server.nextName, "SENIOR", "second promotion")
	eq(r.Server.shifts, 7, "Server shifts")
	eq(r.Cook, nil, "a role with no ladder is left out")
	eq(ranks.read({ Dj = 30 }).Dj.nextAt, nil, "LEAD has none")
	eq(ranks.read({ Dj = 30 }).Dj.nextName, nil, "no promotion at maximum")
	eq(ranks.has("Host"), true, "has")
	eq(ranks.has("Cook"), false, "has not")
end)

test("usable: free roles always; a locked one by its unlock, its pass, a saved shift or STAFF", function()
	local roster = { "Host", "Cook", "Pass", "Bartender", "Dj" }
	local none = { unlocked = {}, passes = {}, shifts = {}, staff = false }
	eq(table.concat(locks.usable(roster, none), ","), "Host", "only the free role")
	eq(
		table.concat(locks.usable(roster, { unlocked = { Chef = true }, passes = {}, shifts = {}, staff = false }), ","),
		"Host,Cook,Pass",
		"one Chef unlock opens Cook and Pass"
	)
	eq(
		table.concat(locks.usable(roster, { unlocked = {}, passes = { Dj = true }, shifts = {}, staff = false }), ","),
		"Host,Dj",
		"a pass"
	)
	eq(
		table.concat(
			locks.usable(roster, { unlocked = {}, passes = {}, shifts = { Bartender = 1 }, staff = false }),
			","
		),
		"Host,Bartender",
		"a saved shift keeps its role"
	)
	eq(
		table.concat(locks.usable(roster, { unlocked = {}, passes = {}, shifts = {}, staff = true }), ","),
		"Host,Cook,Pass,Bartender,Dj",
		"STAFF"
	)
	eq(locks.keyOf("Pass"), "Chef", "Pass is under Chef")
	eq(locks.keyOf("Host"), nil, "Host is free")
end)

local function session(balance: number): any
	local p = ProfileRules.fresh()
	p.balance = balance
	return ProfileRules.session("sid", p, true)
end

test("unlock: spends the price, opens the lock in the view and in the saved merge", function()
	local s = session(1500)
	local ok, e = locks.unlock(s, "Chef", R)
	eq(ok, true, "granted")
	eq(e.kind, ProfileKinds.Kind.Unlock, "kind")
	eq(e.price, 1500, "price")
	local v = ProfileRules.view(s, R)
	eq(v.unlocked.Chef, true, "unlocked")
	eq(v.balance, 0, "spent")
	local again = ProfileRules.decode(ProfileRules.encode(v, R), R)
	eq(again.unlocked.Chef, true, "round-trips through the stored value")
end)

test("unlock refusals: unknown key, owned, held pass, short of MOON, load failed (each charged nothing)", function()
	local s = session(100)
	local ok1, why1 = locks.unlock(s, "Chef", R)
	eq(ok1, false, "short")
	eq(why1, ProfileLocks.Why.Balance, "short why")
	local ok2, why2 = locks.unlock(s, "Nope", R)
	eq(why2, ProfileLocks.Why.Lock, "unknown")
	eq(ok2, false, "unknown ok")
	local rich = session(5000)
	locks.unlock(rich, "Dj", R)
	local ok3, why3 = locks.unlock(rich, "Dj", R)
	eq(why3, ProfileLocks.Why.Owned, "twice")
	eq(ok3, false, "twice ok")
	local held = ProfileRules.fresh()
	held.balance = 5000
	held.passes = { Bartender = true }
	local ok4, why4 = locks.unlock(ProfileRules.session("sid", held, true), "Bartender", R)
	eq(why4, ProfileLocks.Why.Owned, "its pass is held")
	eq(ok4, false, "pass ok")
	local blind = ProfileRules.session("sid", nil, false)
	local _, why5 = locks.unlock(blind, "Dj", R)
	eq(why5, ProfileLocks.Why.Loaded, "balance unknown")
	eq(#s.ledger.entries, 0, "nothing was recorded for a refusal")
end)

test(
	"merge: an unlock the stored balance can't cover is refused there and opens nothing (another server spent the MOON)",
	function()
		local s = session(1500)
		locks.unlock(s, "Chef", R)
		local poorer = ProfileRules.fresh()
		poorer.balance = 100
		local out, _, refused = ProfileRules.merge(poorer, s.ledger, R)
		eq(#refused, 1, "refused")
		eq(out.unlocked.Chef, nil, "not opened")
		eq(out.balance, 100, "not charged")
		local rich = ProfileRules.fresh()
		rich.balance = 1500
		local paid = ProfileRules.merge(rich, s.ledger, R)
		eq(paid.unlocked.Chef, true, "opened where it is covered")
		eq(paid.balance, 0, "charged once")
		local twice = ProfileRules.merge(paid, s.ledger, R)
		eq(twice.balance, 0, "an entry merged again charges nothing")
	end
)

test("an unlock already saved as opened is not charged again by a second server's entry", function()
	local a, b = session(3000), session(3000)
	locks.unlock(a, "Dj", R)
	locks.unlock(b, "Dj", R)
	local stored = ProfileRules.fresh()
	stored.balance = 3000
	local first = ProfileRules.merge(stored, a.ledger, R)
	local second = ProfileRules.merge(first, b.ledger, R)
	eq(second.balance, 500, "charged once")
	eq(second.unlocked.Dj, true, "opened")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, "; "))
end
