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
--   Stored fields: `owedOut` { [paid] = { giver, amount, item } } (the recipient's records still to forward) and `owedMoon`
--   { [paid] = { amount, item } } (the giver's records still to settle).
--
--   ProfileOwed.decode(raw, p)           reads both fields of a stored value into the decoded profile (missing or malformed:
--                                        empty)
--   ProfileOwed.apply(out, e)            an entry's `owedIn` { paid, amount, item } adds a giver's record; `owedSent` (a paid
--                                        id) clears a recipient's record
--   ProfileOwed.dropped(out, e)          merge's: an entry claim dropped, recorded in `owedOut` when it carries `refundTo`
--   ProfileOwed.take(out, e) -> e?       merge's: a settle entry (`settleOwed`, a paid id) with its `refund` from the stored
--                                        record, which goes; nil when no record is there (settled already)
--   ProfileOwed.tag(paid, giver, amount) -> RefundTo
--   ProfileOwed.receipt(paid) -> string  the receipt id of a giver's repayment
--   ProfileOwed.owe(paid, rec, live) -> Entry   the giver's entry: a Refund at once (live) or an `owedMoon` record
--   ProfileOwed.sent(paid) -> Entry      the recipient's entry clearing its record
--   ProfileOwed.settles(stored) -> { Entry }   a loaded giver's settle entries, one per record, in paid-id order
-- Entries are { kind, id, fields } (ProfileRules.record's arguments). Types: RefundTo, OwedOut, OwedIn, Entry.
-- Owner: ProfileRules (the merge), the profile server and its Store. Offline test: tests/profile_owed.luau, and the
-- store's (ServerScriptService.DalbitProfile tests/store.luau).
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileOwed. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileOwed.luau.
local ProfileKinds = require("./ProfileKinds")

local ProfileOwed = {}

local KIND = ProfileKinds.Kind
-- the id prefixes: a giver's repayment (its grant id and receipt), a giver's settle, a recipient's clear
local PREFIX = table.freeze({ Owed = "owed:", Settle = "owedpaid:", Sent = "owedsent:" })

export type RefundTo = { paid: string, giver: number, amount: number }
export type OwedOut = { giver: number, amount: number, item: string }
export type OwedIn = { amount: number, item: string }
export type Entry = { kind: string, id: string, fields: { [string]: any } }

local function isCount(x: any): boolean
	return type(x) == "number" and x == x and x >= 0 and x ~= math.huge
end

local function recordsOf(raw: any, withGiver: boolean): { [string]: any }
	local out = {}
	if type(raw) ~= "table" then
		return out
	end
	for paid, r in raw do
		if
			type(paid) == "string"
			and type(r) == "table"
			and isCount(r.amount)
			and type(r.item) == "string"
			and (not withGiver or isCount(r.giver))
		then
			out[paid] = if withGiver
				then { giver = r.giver, amount = r.amount, item = r.item }
				else { amount = r.amount, item = r.item }
		end
	end
	return out
end

function ProfileOwed.decode(raw: any, p: any)
	p.owedOut = recordsOf(raw.owedOut, true)
	p.owedMoon = recordsOf(raw.owedMoon, false)
end

function ProfileOwed.apply(out: any, e: any)
	if e.owedIn ~= nil then
		out.owedMoon[e.owedIn.paid] = { amount = e.owedIn.amount, item = e.owedIn.item }
	end
	if e.owedSent ~= nil then
		out.owedOut[e.owedSent] = nil
	end
end

function ProfileOwed.dropped(out: any, e: any)
	local to = e.refundTo
	if to ~= nil and e.item ~= nil then
		out.owedOut[to.paid] = { giver = to.giver, amount = to.amount, item = e.item }
	end
end

function ProfileOwed.take(out: any, e: any): any
	local rec = out.owedMoon[e.settleOwed]
	if rec == nil then
		return nil
	end
	out.owedMoon[e.settleOwed] = nil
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
	local fields: { [string]: any } = { receipt = ProfileOwed.receipt(paid) }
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

function ProfileOwed.settles(stored: any): { Entry }
	local list: { Entry } = {}
	if stored == nil then
		return list
	end
	local ids = {}
	for paid in stored.owedMoon do
		table.insert(ids, paid)
	end
	table.sort(ids)
	for _, paid in ids do
		table.insert(list, { kind = KIND.Refund, id = PREFIX.Settle .. paid, fields = { settleOwed = paid } })
	end
	return list
end

return table.freeze(ProfileOwed)
