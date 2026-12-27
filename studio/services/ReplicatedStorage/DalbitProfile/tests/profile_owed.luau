--!strict
-- Offline tests for ProfileOwed (the MOON owed back for a dropped gift, brief 61 item 151) and its place in
-- ProfileRules' merge. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitProfile/tests/profile_owed.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The profile's design
-- values are the tests' own; the catalogue is the real one (the najeon chopsticks' MOON price). The store's side (two servers,
-- a live and a gone giver, retries) is tested in ServerScriptService.DalbitProfile's tests/store.luau.
local Payments = require("../ProfilePayments")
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
local ITEM = "chopsticks_najeon"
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

-- a held gift's payment, charged where the store holds `balance`: the giver's session, the recipient's, the held gift
local function heldGift(balance: number): (any, any, any)
	local stored = ProfileRules.fresh()
	stored.balance = balance
	local giver = ProfileRules.session("job:1:0", stored, true, GIVER)
	local recipient = ProfileRules.session("job:2:0", ProfileRules.fresh(), true, GIVER + 1)
	local ok, paid = ProfileRules.gift(giver, recipient, ITEM, "Giver", 0, R, true)
	truthy(ok, "given")
	return giver, recipient, giver.memory.gifts[paid.id]
end

-- a save of the session onto `holds`: saved over what it covered, the stored value returned
local function saveOnto(session: any, holds: any): (any, any)
	local covered = #session.ledger.entries
	local out, _, refused = ProfileRules.merge(holds, session.ledger, R)
	return ProfileRules.saved(session, out, covered, refused), out
end

test("a held gift's payment stores its giving record where it is charged; a refused one stores none", function()
	local giver, _, g = heldGift(PRICE)
	local out = ProfileRules.merge(giver.stored, giver.ledger, R)
	local rec = out.giving[g.paid]
	truthy(rec ~= nil, "recorded with the charge")
	eq(rec.amount, PRICE, "the price")
	eq(rec.item, ITEM, "the item")
	eq(rec.session, giver.id, "the paying session")
	local back = ProfileRules.decode(ProfileRules.encode(out, R), R)
	eq(back.giving[g.paid].session, giver.id, "round-trips")
	local short = ProfileRules.fresh()
	short.balance = PRICE - 1
	eq(next(ProfileRules.merge(short, giver.ledger, R).giving), nil, "refused: no record")
end)

test("the gift's delivery and its refund each clear the giving record; the refund pays back once", function()
	local giver, recipient, g = heldGift(PRICE)
	local outcome, out = saveOnto(giver, giver.stored)
	eq(#outcome.deliver, 1, "the payment landed")
	truthy(ProfileRules.deliver(giver, outcome.deliver[1], R), "delivered")
	truthy(ProfileRules.view(recipient, R).owned[ITEM], "the recipient has it")
	local cleared = ProfileRules.merge(out, giver.ledger, R)
	eq(cleared.giving[g.paid], nil, "delivered: cleared")
	eq(cleared.balance, 0, "charged once")
	local stale = ProfileRules.session("later", out, true, GIVER)
	eq(#ProfileRules.settleOwed(stale), 1, "recovery proposed before GiftDone")
	local after = ProfileRules.merge(cleared, stale.ledger, R)
	eq(after.receipts[ProfileOwed.receipt(g.paid)], nil, "no refund receipt after GiftDone")
	eq(after.balance, 0, "no stale refund")
	local giver2, _, g2 = heldGift(PRICE)
	local outcome2, out2 = saveOnto(giver2, giver2.stored)
	ProfileRules.refund(giver2, outcome2.deliver[1])
	local refunded = ProfileRules.merge(out2, giver2.ledger, R)
	eq(refunded.giving[g2.paid], nil, "refunded: cleared")
	eq(refunded.balance, PRICE, "paid back")
end)

test("a giving record never cleared is refunded once by a later session, never by its own", function()
	local giver, _, g = heldGift(PRICE)
	local _, out = saveOnto(giver, giver.stored)
	ProfileRules.release(giver) -- the leave gave up: nobody delivers it
	eq(#ProfileRules.settleOwed(giver), 0, "its own session settles nothing")
	local later = ProfileRules.session("job:9:0", ProfileRules.decode(ProfileRules.encode(out, R), R), true, GIVER)
	local settled = ProfileRules.settleOwed(later)
	eq(#settled, 1, "the next session settles it")
	truthy(ProfileOwed.anyGiving(settled), "as a giving record")
	local back = ProfileRules.merge(later.stored, later.ledger, R)
	eq(back.balance, PRICE, "paid back")
	eq(back.earned, 0, "not earned")
	eq(back.giving[g.paid], nil, "cleared")
	truthy(back.receipts[ProfileOwed.receipt(g.paid)], "recovery recorded for future forwarding")
	local small = table.clone(R)
	small.grantMemory = 1
	local trimmed = ProfileRules.merge(back, ledger({ { id = "next" } }), small)
	local reloaded = ProfileRules.decode(ProfileRules.encode(trimmed, R), R)
	eq(#reloaded.grants, 1, "older grants evicted")
	truthy(reloaded.receipts[ProfileOwed.receipt(g.paid)], "receipt outlives grant history")
	eq(ProfileRules.merge(reloaded, later.ledger, R).balance, PRICE, "merged again: nothing more")
end)

test("a repayment for a dropped gift clears the payment's giving record, so the gift is never repaid twice", function()
	local giver, _, g = heldGift(PRICE)
	local _, out = saveOnto(giver, giver.stored)
	truthy(out.giving[g.paid] ~= nil, "paid and not settled")
	local x = ProfileOwed.owe(g.paid, { giver = GIVER, amount = PRICE, item = ITEM }, false)
	local e = table.clone(x.fields)
	e.kind, e.id = x.kind, x.id
	local repaid = ProfileRules.merge(out, ledger({ e }), R)
	eq(repaid.giving[g.paid], nil, "cleared by the repayment")
	eq(repaid.owedMoon[g.paid].amount, PRICE, "owed once, through owedMoon")
end)

test("only a queued refund can pay after forwarding recorded its receipt", function()
	for _, queued in { false, true } do
		local stored = ProfileRules.fresh()
		stored.giving.p = { amount = PRICE, item = ITEM, session = "old" }
		stored.receipts[ProfileOwed.receipt("p")] = true
		if queued then
			stored.owedMoon.p = { amount = PRICE, item = ITEM }
		end
		local session = ProfileRules.session(if queued then "old" else "new", stored, true, GIVER)
		eq(#ProfileRules.settleOwed(session), 1, "one settlement proposed")
		local _, out = saveOnto(session, stored)
		eq(out.balance, if queued then PRICE else 0, "only the queue pays")
		eq(out.giving.p, nil, "overlapping legacy record retired")
		eq(out.owedMoon.p, nil, "queue consumed")
	end
end)

test("stale recovery preserves a replaced record and unrelated payments", function()
	local stored = ProfileRules.fresh()
	stored.giving.p = { amount = PRICE, item = ITEM, session = "old" }
	local stale = ProfileRules.session("later", stored, true, GIVER)
	eq(#ProfileRules.settleOwed(stale), 1, "recovery proposed")
	stored.giving.other = stored.giving.p
	local replacements: { any } = { false, { amount = PRICE, item = ITEM, session = "old", version = 99 } }
	for _, replacement in replacements do
		stored.giving.p = replacement
		local out = ProfileRules.merge(stored, stale.ledger, R)
		eq(out.balance, 0, "no refund")
		eq(out.receipts[ProfileOwed.receipt("p")], nil, "no receipt")
		eq(out.giving.other.amount, PRICE, "unrelated payment intact")
		if type(replacement) == "table" then
			eq(out.giving.p.version, replacement.version, "version retained")
		else
			eq(out.giving.p, replacement, "malformed value retained")
		end
	end
end)

test("mixed giving schemas preserve unknown records and refund only unambiguous legacy entries", function()
	local raw = ProfileRules.encode(ProfileRules.fresh(), R)
	local old = { session = "old", amount = PRICE, item = ITEM }
	raw.giving = {
		old = old,
		unknown = { version = 99, session = "old", item = ITEM, amount = PRICE },
		malformed = false,
		partial = { recipient = GIVER, session = "old", item = ITEM, amount = PRICE },
	}
	local session = ProfileRules.session("new", ProfileRules.decode(raw, R), true, GIVER)
	eq(#ProfileRules.settleOwed(session), 1, "only exact legacy")
	local _, out = saveOnto(session, session.stored)
	eq(out.balance, PRICE, "only one refund")
	eq(out.giving.unknown.version, 99, "unknown kept")
	eq(out.giving.malformed, false, "malformed retained")
	eq(out.giving.partial.recipient, GIVER, "partial retained")
end)

test(
	"payment retries cannot change identity, reverse a terminal decision, or earn duplicate purchase credit",
	function()
		local cfg = table.clone(R)
		cfg.settlement = true
		cfg.settlementLimit = 1
		cfg.purchaseSection = "testSection"
		cfg.purchaseField = "testField"
		cfg.grantMemory = 1
		local giver, recipient = heldGift(PRICE)
		ProfileRules.release(giver)
		giver.ledger.entries = {}
		local ok, e = ProfileRules.gift(giver, recipient, ITEM, "Giver", 0, cfg, true)
		truthy(ok, "held")
		local pending = ProfileRules.merge(giver.stored, giver.ledger, cfg)
		eq(pending.balance, 0, "one charge")
		local retry = ProfileRules.merge(pending, giver.ledger, cfg)
		eq(retry.balance, 0, "retry harmless")
		local mismatch = table.clone(e)
		mismatch.payment = table.clone(e.payment)
		mismatch.payment.recipient = GIVER + 2
		local _, _, refused = ProfileRules.merge(pending, ledger({ mismatch }), cfg)
		eq(#refused, 1, "mismatch refused")
		local another = table.clone(e)
		another.id = "different"
		local _, _, full = ProfileRules.merge(pending, ledger({ another }), cfg)
		eq(#full, 1, "full map refuses")
		for _, deliver in { true, false } do
			local request = { paid = e.id, decide = e.payment, deliver = deliver }
			local receiver = ProfileRules.merge(recipient.stored, ledger({ request }), cfg)
			request.deliver = not deliver
			local after = ProfileRules.merge(receiver, ledger({ request }), cfg)
			eq(after.owned[ITEM] ~= nil, deliver, "first commit wins")
			local finish = { paid = e.id, finalize = after.received[e.id] }
			local final = ProfileRules.merge(pending, ledger({ finish, finish, e }), cfg)
			eq(final.balance, if deliver then 0 else PRICE, "exactly one outcome")
			eq(final.purchaseCredits[e.id] ~= nil, deliver, "credit iff delivered")
			local ack =
				{ id = "ack", sections = { [cfg.purchaseSection] = { [cfg.purchaseField] = { [e.id] = true } } } }
			local stale = { id = "stale", sections = { [cfg.purchaseSection] = {} } }
			local clean = ProfileRules.merge(final, ledger({ ack, stale, finish, e }), cfg)
			eq(clean.purchaseCredits[e.id], nil, "acknowledged obligation stays cleared")
			eq(clean.sections[cfg.purchaseSection][cfg.purchaseField][e.id], true, "ack retained")
			eq(clean.balance, final.balance, "retry after trimming")
		end
		local short = ProfileRules.fresh()
		local rejected = ProfileRules.merge(short, giver.ledger, cfg)
		eq(rejected.payments[e.id].state, Payments.State.Refused, "rejection stored")
		rejected.balance = PRICE
		eq(ProfileRules.merge(rejected, giver.ledger, cfg).balance, PRICE, "refused never charged")
		eq(next(rejected.purchaseCredits), nil, "no credit")
	end
)

test("rollout blocks a held debit before a compatible budget is selected", function()
	local cfg = table.clone(R)
	cfg.settlement = true
	local giver, recipient = heldGift(PRICE)
	ProfileRules.release(giver)
	giver.ledger.entries = {}
	truthy(not ProfileRules.gift(giver, recipient, ITEM, "Giver", 0, cfg, true), "disabled")
	eq(#giver.ledger.entries, 0, "no debit")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
