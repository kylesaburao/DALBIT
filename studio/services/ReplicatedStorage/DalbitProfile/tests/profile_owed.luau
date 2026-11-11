--!strict
-- Offline tests for ProfileOwed (the MOON owed back for a dropped gift, brief 61 item 151) and its place in
-- ProfileRules' merge. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitProfile/tests/profile_owed.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The profile's design
-- values are the tests' own; the catalogue is the real one (the gilt tongs' MOON price). The store's side (two servers,
-- a live and a gone giver, retries) is tested in ServerScriptService.DalbitProfile's tests/store.luau.
local ProfileOwed = require("../ProfileOwed")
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
local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local K = {
	Version = 1,
	DaySeconds = 86400,
	GrantMemory = 1000,
	Earn = { Welcome = 100, Meal = 20, Toast = 5, Job = 5, Shift = 50, Visit = 25, Daily = 10, Celeb = 15, Umbra = 100 },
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
local R = ProfileRules.new(K, Catalogue, {})
local ITEM = "tongs_gilt"
local PRICE: number = Catalogue.Items[ITEM].price
local GIVER = 100

local function ledger(entries: { any }): any
	return { loaded = true, entries = entries, equips = {} }
end

-- a stored profile that owns the item (a Robux gift landed there)
local function owning(): any
	local p = ProfileRules.fresh()
	p.owned[ITEM] = true
	return p
end

local function gifted(paid: string, refundTo: boolean): any
	local e: any = { id = "r:gift:1", kind = "Gifted", item = ITEM, from = "Giver" }
	if refundTo then
		e.refundTo = ProfileOwed.tag(paid, GIVER, PRICE)
	end
	return e
end

test("a gift dropped onto an owned item is recorded for its giver; a delivered one is not", function()
	local out = ProfileRules.merge(owning(), ledger({ gifted("p1", true) }), R)
	local rec = out.owedOut.p1
	truthy(rec ~= nil, "recorded")
	eq(rec.giver, GIVER, "the giver")
	eq(rec.amount, PRICE, "the price")
	eq(rec.item, ITEM, "the item")
	eq(out.balance, 0, "the recipient gains nothing")
	local landed = ProfileRules.merge(ProfileRules.fresh(), ledger({ gifted("p2", true) }), R)
	truthy(landed.owned[ITEM], "delivered")
	eq(next(landed.owedOut), nil, "nothing owed")
	local untagged = ProfileRules.merge(owning(), ledger({ gifted("p3", false) }), R)
	eq(next(untagged.owedOut), nil, "a gift with no payment to return records nothing")
end)

test("the records round-trip through encode and decode; malformed ones are dropped", function()
	local out = ProfileRules.merge(owning(), ledger({ gifted("p1", true) }), R)
	out.owedMoon.p9 = { amount = PRICE, item = ITEM }
	local back = ProfileRules.decode(ProfileRules.encode(out, R), R)
	eq(back.owedOut.p1.amount, PRICE, "owedOut kept")
	eq(back.owedMoon.p9.amount, PRICE, "owedMoon kept")
	local raw = ProfileRules.encode(ProfileRules.fresh(), R)
	raw.owedOut = { bad = { giver = "x", amount = 1, item = ITEM }, [1] = { giver = 1, amount = 1, item = ITEM } }
	raw.owedMoon = { neg = { amount = -1, item = ITEM }, noItem = { amount = 1 } }
	local p = ProfileRules.decode(raw, R)
	eq(next(p.owedOut), nil, "malformed owedOut dropped")
	eq(next(p.owedMoon), nil, "malformed owedMoon dropped")
	eq(p.extra.owedOut, nil, "a known field, never kept as extra")
end)

test("the giver's record and refund-now entries count once by their receipt", function()
	local rec = { giver = GIVER, amount = PRICE, item = ITEM }
	local function asEntry(x: any): any
		local e = table.clone(x.fields)
		e.kind, e.id = x.kind, x.id
		return e
	end
	local owe = asEntry(ProfileOwed.owe("p1", rec, false))
	local once = ProfileRules.merge(ProfileRules.fresh(), ledger({ owe }), R)
	eq(once.owedMoon.p1.amount, PRICE, "the record")
	eq(once.balance, 0, "no MOON yet")
	truthy(once.receipts[ProfileOwed.receipt("p1")], "its receipt")
	-- the same write again after the record was settled and cleared: the receipt keeps it from coming back
	once.owedMoon.p1 = nil
	once.grants = {}
	local again = ProfileRules.merge(once, ledger({ owe }), R)
	eq(again.owedMoon.p1, nil, "not owed again")
	local now = asEntry(ProfileOwed.owe("p2", rec, true))
	local paid = ProfileRules.merge(ProfileRules.fresh(), ledger({ now }), R)
	eq(paid.balance, PRICE, "refunded at once")
	eq(paid.earned, 0, "not earned")
	paid.grants = {}
	eq(ProfileRules.merge(paid, ledger({ now }), R).balance, PRICE, "once")
end)

test("a settle refunds the stored record's amount once and clears it in the same merge", function()
	local stored = ProfileRules.fresh()
	stored.owedMoon.p1 = { amount = PRICE, item = ITEM }
	local session = ProfileRules.session("job:1", stored, true, GIVER)
	eq(#ProfileRules.settleOwed(session), 1, "one settle entry")
	eq(#ProfileRules.settleOwed(session), 0, "not added twice")
	local out = ProfileRules.merge(stored, session.ledger, R)
	eq(out.balance, PRICE, "refunded")
	eq(out.earned, 0, "not earned")
	eq(out.owedMoon.p1, nil, "cleared")
	out.grants = {}
	eq(ProfileRules.merge(out, session.ledger, R).balance, PRICE, "merged again onto the cleared record: nothing more")
	eq(
		#ProfileRules.settleOwed(ProfileRules.session("job:2", nil, false, GIVER)),
		0,
		"a session not loaded settles nothing"
	)
end)

test("a sent entry clears the recipient's record", function()
	local stored = ProfileRules.merge(owning(), ledger({ gifted("p1", true) }), R)
	local sent = ProfileOwed.sent("p1")
	local e = table.clone(sent.fields)
	e.kind, e.id = sent.kind, sent.id
	eq(ProfileRules.merge(stored, ledger({ e }), R).owedOut.p1, nil, "cleared")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
