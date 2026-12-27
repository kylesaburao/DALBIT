--!strict
-- ProfileOwed: the MOON owed back to a gift's giver when the gift is dropped at its recipient's save (brief 61 item 151),
-- pure Luau with no Roblox API. A held MOON gift's entry (ProfileShop.gift) carries `refundTo` { paid, giver, amount }:
-- the giver's payment id, UserId and the MOON paid. When the recipient's save merges it onto a stored profile that owns
-- the item already (a Robux gift written there by another server: ProfileRules' claim drops it), the same merge records
-- the debt in the recipient's `owedOut`, so it survives whatever fails next. The profile server forwards each record
-- (Store.repay): the giver's write carries the receipt `owed:<paid>` in their `receipts`, so a retry never repays twice; a
-- giver live on that server gets the MOON back at once (a Refund entry), any other gets an `owedMoon` record, which their
-- next loaded session settles once (a Refund entry taking the amount from the stored record and clearing it in the same
-- merge). Once the giver's write landed, the recipient's record is cleared. A refund is never `earned` and never
-- multiplied.
-- Versioned giving records belong to ProfilePayments and never qualify for
-- legacy recovery. Unknown and malformed giving entries survive unchanged.
-- A legacy held gift's payment also records, in the same merge that charges it, the giver's `giving` record: paid and not yet
-- settled. The giver's session clears it in the entry that settles the gift (its delivery's GiftDone, or its Refund),
-- so a payment whose every reply was lost (the leave released the gift: nobody delivers it) is still stored there, and
-- the giver's next session refunds it once (a Refund taking the record, as for `owedMoon`): the giver is never charged
-- for a gift nobody got. Recovery records the same receipt as forwarding, so either can arrive first.
-- A session never recovers its own giving record independently.
--   Stored fields: `owedOut` { [paid] = { giver, amount, item } } (the recipient's records still to forward), `owedMoon`
--   { [paid] = { amount, item } } (the giver's records still to settle) and `giving` { [paid] = { amount, item, session } }
--   (the giver's held gifts paid and not yet settled, with the paying session's id).
--
--   ProfileOwed.decode(raw, p)           reads both fields of a stored value into the decoded profile (missing or malformed:
--                                        empty)
--   ProfileOwed.apply(out, e)            an entry's `owedIn` { paid, amount, item } adds a giver's record; `owedSent` (a paid
--                                        id) clears a recipient's record; a payment's `giving` { item, session } adds its
--                                        `giving` record (by the entry's id) and `givingDone` (a paid id) clears one
--   ProfileOwed.dropped(out, e)          merge's: an entry claim dropped, recorded in `owedOut` when it carries `refundTo`
--   ProfileOwed.settling(e) -> boolean   whether an entry settles a stored record (take's)
--   ProfileOwed.anyGiving(entries) -> boolean   whether any of these ledger entries settles a `giving` record
--   ProfileOwed.take(out, e) -> e?       merge's: a settle entry (`settleOwed` or `settleGiving`, a paid id) with its `refund`
--                                        from the stored record, which goes; nil if missing or giving was already repaid
--   ProfileOwed.tag(paid, giver, amount) -> RefundTo
--   ProfileOwed.receipt(paid) -> string  the receipt id of a giver's repayment
--   ProfileOwed.owe(paid, rec, live) -> Entry   the giver's entry: a Refund at once (live) or an `owedMoon` record; either
--                                        clears the payment's `giving` record (the gift is settled by this repayment)
--   ProfileOwed.sent(paid) -> Entry      the recipient's entry clearing its record
--   ProfileOwed.settles(stored, session) -> { Entry }   a loaded giver's settle entries, one per `owedMoon` record and one
--                                        per `giving` record another session paid, each in paid-id order
-- Entries are { kind, id, fields } (ProfileRules.record's arguments). Types: RefundTo, OwedOut, OwedIn, Entry.
-- Owner: ProfileRules (the merge), the profile server and its Store. Offline test: tests/profile_owed.luau, and the
-- store's (ServerScriptService.DalbitProfile tests/store.luau).
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileOwed. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileOwed.luau.
local ProfileKinds = require("./ProfileKinds")

local ProfileOwed = {}

local KIND = ProfileKinds.Kind
-- the id prefixes: a giver's repayment (its grant id and receipt), a giver's settles (an `owedMoon` record, a `giving`
-- one), a recipient's clear
local PREFIX = table.freeze({ Owed = "owed:", Settle = "owedpaid:", Sent = "owedsent:", Giving = "givingpaid:" })

export type RefundTo = { paid: string, giver: number, amount: number }
export type OwedOut = { giver: number, amount: number, item: string }
export type OwedIn = { amount: number, item: string }
export type Giving = { amount: number, item: string, session: string }
export type Entry = { kind: string, id: string, fields: { [string]: any } }

local function isCount(x: any): boolean
	return type(x) == "number" and x == x and x >= 0 and x ~= math.huge
end

-- a stored map's records with a count `amount` and a text `item`, each as `make` reads it (nil: malformed, dropped)
local function recordsOf(raw: any, make: (r: any) -> any): { [string]: any }
	local out = {}
	if type(raw) ~= "table" then
		return out
	end
	for paid, r in raw do
		if type(paid) == "string" and type(r) == "table" and isCount(r.amount) and type(r.item) == "string" then
			out[paid] = make(r)
		end
	end
	return out
end

local function owedOutOf(r: any): OwedOut?
	return if isCount(r.giver) then { giver = r.giver, amount = r.amount, item = r.item } else nil
end
local function owedInOf(r: any): OwedIn
	return { amount = r.amount, item = r.item }
end
-- Only the exact legacy shape can use the historical refund policy.
local function legacy(r: any): boolean
	if
		type(r) ~= "table"
		or not isCount(r.amount)
		or r.amount <= 0
		or r.amount % 1 ~= 0
		or type(r.item) ~= "string"
		or r.item == ""
		or type(r.session) ~= "string"
		or r.session == ""
	then
		return false
	end
	for key in r do
		if key ~= "amount" and key ~= "item" and key ~= "session" then
			return false
		end
	end
	return true
end

function ProfileOwed.decode(raw: any, p: any)
	p.owedOut = recordsOf(raw.owedOut, owedOutOf)
	p.owedMoon = recordsOf(raw.owedMoon, owedInOf)
	-- ProfileRules preserves giving together with its versioned payment evidence.
end

function ProfileOwed.apply(out: any, e: any)
	if e.owedIn ~= nil then
		out.owedMoon[e.owedIn.paid] = { amount = e.owedIn.amount, item = e.owedIn.item }
	end
	if e.owedSent ~= nil then
		out.owedOut[e.owedSent] = nil
	end
	if e.giving ~= nil then
		out.giving[e.id] = { amount = e.price, item = e.giving.item, session = e.giving.session }
	end
	if e.givingDone ~= nil and legacy(out.giving[e.givingDone]) then
		out.giving[e.givingDone] = nil
	end
end

function ProfileOwed.dropped(out: any, e: any)
	local to = e.refundTo
	if to ~= nil and e.item ~= nil then
		out.owedOut[to.paid] = { giver = to.giver, amount = to.amount, item = e.item }
	end
end

function ProfileOwed.settling(e: any): boolean
	return e.settleOwed ~= nil or e.settleGiving ~= nil
end

function ProfileOwed.anyGiving(entries: { any }): boolean
	for _, e in entries do
		if e.settleGiving ~= nil then
			return true
		end
	end
	return false
end

function ProfileOwed.take(out: any, e: any): any
	local records, paid = out.owedMoon, e.settleOwed
	if paid == nil then
		records, paid = out.giving, e.settleGiving
	end
	local rec = records[paid]
	if rec == nil or (e.settleGiving ~= nil and not legacy(rec)) then
		return nil
	end
	records[paid] = nil
	if e.settleGiving ~= nil then
		-- A stale proposal can outlive GiftDone. Only consuming the payment proves a refund is due.
		local receipt = ProfileOwed.receipt(paid)
		if out.receipts[receipt] ~= nil then
			return nil
		end
		out.receipts[receipt] = true
	else
		-- Forwarding records the receipt when queuing. Redemption still pays the queue once.
		local giving = out.giving[paid]
		if legacy(giving) and giving.amount == rec.amount and giving.item == rec.item then
			out.giving[paid] = nil
		end
	end
	local settled = table.clone(e)
	settled.refund = rec.amount
	return settled
end

function ProfileOwed.tag(paid: string, giver: number, amount: number): RefundTo
	return { paid = paid, giver = giver, amount = amount }
end

function ProfileOwed.receipt(paid: string): string
	return PREFIX.Owed .. paid
end

function ProfileOwed.owe(paid: string, rec: OwedOut, live: boolean): Entry
	local fields: { [string]: any } = { receipt = ProfileOwed.receipt(paid), givingDone = paid }
	if live then
		fields.refund = rec.amount
		return { kind = KIND.Refund, id = ProfileOwed.receipt(paid), fields = fields }
	end
	fields.owedIn = { paid = paid, amount = rec.amount, item = rec.item }
	return { kind = KIND.Owed, id = ProfileOwed.receipt(paid), fields = fields }
end

function ProfileOwed.sent(paid: string): Entry
	return { kind = KIND.OwedSent, id = PREFIX.Sent .. paid, fields = { owedSent = paid } }
end

-- the paid ids of a record map, sorted, skipping the records `session` paid (its own, still settled in play)
local function sortedIds(records: { [string]: any }, session: string?): { string }
	local ids = {}
	for paid, rec in records do
		if session == nil or (type(paid) == "string" and legacy(rec) and rec.session ~= session) then
			table.insert(ids, paid)
		end
	end
	table.sort(ids)
	return ids
end

function ProfileOwed.settles(stored: any, session: string): { Entry }
	local list: { Entry } = {}
	if stored == nil then
		return list
	end
	for _, paid in sortedIds(stored.owedMoon, nil) do
		table.insert(list, { kind = KIND.Refund, id = PREFIX.Settle .. paid, fields = { settleOwed = paid } })
	end
	for _, paid in sortedIds(stored.giving, session) do
		table.insert(list, { kind = KIND.Refund, id = PREFIX.Giving .. paid, fields = { settleGiving = paid } })
	end
	return list
end

return table.freeze(ProfileOwed)
