--!strict
-- ProfilePayments owns the versioned MOON debit, recipient decision, finalization
-- and purchase obligation. ProfileRules.merge calls apply inside UpdateAsync.
-- The sender moves from pending to a terminal outcome only with evidence from
-- the recipient. Terminal IDs survive grant trimming. ProfileOwedRun retries pending IDs.
-- The policy is off until all older writers drain and a storage budget is assigned.
-- Offline tests: tests/profile_owed.luau and ServerScriptService/DalbitProfile/tests/store.luau.

local Sections = require("./ProfileSections")
local Payments = {}
Payments.fields = table.freeze({ "giving", "payments", "received", "purchaseCredits", "routes" })
local VERSION = 1
local State = table.freeze({ Delivered = "delivered", Cancelled = "cancelled", Owned = "owned", Refused = "refused" })
Payments.State = State

export type Payment = {
	version: number,
	giver: number,
	recipient: number,
	amount: number,
	item: string,
	session: string,
	from: string,
}
type Result = { payment: Payment, state: string }

function Payments.decode(raw: any, p: any)
	for _, key in Payments.fields do
		if type(raw[key]) == "table" then
			p[key] = Sections.copy(raw[key])
		elseif raw[key] ~= nil then
			p.extra[key] = raw[key]
		end
	end
end

function Payments.encode(t: any, p: any)
	for _, key in Payments.fields do
		if next(t[key]) == nil then
			t[key] = p.extra[key]
		end
	end
end

function Payments.enabled(R: any): boolean
	return R.settlement == true and type(R.settlementLimit) == "number" and R.settlementLimit > 0
end

function Payments.new(sender: any, recipient: any, item: string, amount: number, from: string): Payment
	return {
		version = VERSION,
		giver = sender.userId,
		recipient = recipient.userId,
		amount = amount,
		item = item,
		session = sender.id,
		from = from,
	}
end

local function positive(n: any): boolean
	return type(n) == "number" and n > 0 and n < math.huge and n % 1 == 0
end

function Payments.valid(p: any): boolean
	return type(p) == "table"
		and p.version == VERSION
		and positive(p.giver)
		and positive(p.recipient)
		and p.recipient ~= p.giver
		and positive(p.amount)
		and type(p.item) == "string"
		and p.item ~= ""
		and type(p.from) == "string"
		and type(p.session) == "string"
		and p.session ~= ""
end

function Payments.matches(p: any, other: any): boolean
	return Payments.valid(p) and Sections.equal(p, other)
end

local function room(map: any, R: any): boolean
	local count = 0
	for _ in map do
		count += 1
		if count >= R.settlementLimit then
			return false
		end
	end
	return true
end

-- Each sender retains a slot from debit through finalization. Capacity refusals
-- remain refusals because terminal evidence never expires.
function Payments.available(profile: any, R: any): boolean
	return Payments.enabled(R)
		and (
			profile == nil
			or (profile.extra.receivedSealed == nil and profile.extra.received == nil and room(profile.received, R))
		)
end
local function debit(out: any, e: any, balance: number, R: any, refused: { any }): number
	local p = e.payment
	local prior = out.payments[e.id]
	if not Payments.valid(p) or p.amount ~= e.price or p.item ~= e.gave then
		table.insert(refused, e)
		return 0
	end
	if prior ~= nil or out.giving[e.id] ~= nil then
		if type(prior) ~= "table" or not Payments.matches(p, prior.payment) or prior.state == State.Refused then
			table.insert(refused, e)
		end
	elseif
		not Payments.enabled(R)
		or out.extra.paymentsSealed ~= nil
		or out.extra.payments ~= nil
		or out.extra.giving ~= nil
		or not room(out.payments, R)
	then
		if Payments.enabled(R) and out.extra.paymentsSealed == nil then
			out.extra.paymentsSealed = true
		end
		table.insert(refused, e)
	elseif balance < p.amount then
		out.payments[e.id] = { payment = table.clone(p), state = State.Refused }
		table.insert(refused, e)
	else
		out.payments[e.id] = { payment = table.clone(p) }
		out.giving[e.id] = table.clone(p)
		return -p.amount
	end
	return 0
end

local function decide(out: any, e: any, R: any)
	local p, paid = e.decide, e.paid
	if
		not Payments.valid(p)
		or out.received[paid] ~= nil
		or not Payments.enabled(R)
		or out.extra.receivedSealed ~= nil
		or out.extra.received ~= nil
	then
		return
	end
	-- Saturation cancels every ID outside the immutable set. The seal must
	-- survive later budget changes, otherwise delayed deliveries could reopen.
	if not room(out.received, R) then
		out.extra.receivedSealed = true
		return
	end
	local state = State.Cancelled
	if e.deliver == true then
		if out.owned[p.item] ~= nil then
			state = State.Owned
		else
			out.owned[p.item] = true
			out.gifts[p.item] = p.from
			state = State.Delivered
		end
	end
	out.received[paid] = { payment = table.clone(p), state = state }
end

function Payments.decision(profile: any, paid: string, p: Payment): Result?
	local record = profile.received[paid]
	if record == nil and profile.extra.received == nil and profile.extra.receivedSealed == true then
		return { payment = p, state = State.Cancelled }
	end
	return record
end

local function finalize(out: any, paid: string, result: Result): number
	local p = out.giving[paid]
	local prior = out.payments[paid]
	if
		type(prior) ~= "table"
		or prior.state ~= nil
		or not Payments.matches(p, prior.payment)
		or not Payments.matches(p, result.payment)
	then
		return 0
	end
	local refund = 0
	if result.state == State.Delivered then
		out.purchaseCredits[paid] = { item = p.item, gift = true }
	elseif result.state == State.Cancelled or result.state == State.Owned then
		refund = p.amount
	else
		return 0
	end
	out.giving[paid] = nil
	prior.state = result.state
	return refund
end

-- nil delegates an ordinary entry to the ledger. A number is the complete
-- balance change for a handled operation, including zero for a replay.
function Payments.apply(out: any, e: any, balance: number, R: any, refused: { any }): number?
	if e.payment ~= nil then
		return debit(out, e, balance, R, refused)
	elseif e.decide ~= nil then
		decide(out, e, R)
		return 0
	elseif e.finalize ~= nil then
		return finalize(out, e.paid, e.finalize)
	elseif e.reserve ~= nil then
		local pid = e.reserve.pid
		if
			out.extra.routes == nil
			and out.routes[pid] == nil
			and out.receipts[pid] == nil
			and Payments.enabled(R)
			and room(out.routes, R)
		then
			local intent = out.pendingGifts[e.reserve.product]
			out.routes[pid] = {
				product = e.reserve.product,
				recipient = if intent ~= nil then intent.recipient else e.reserve.buyer,
				from = if intent ~= nil then intent.from else nil,
				intentId = if intent ~= nil then intent.id else nil,
			}
		end
		return 0
	end
	return nil
end

function Payments.credits(session: any): { [string]: { item: string, gift: boolean } }
	local credits = {}
	if session.stored ~= nil then
		for id, credit in session.stored.purchaseCredits do
			if
				type(id) == "string"
				and type(credit) == "table"
				and type(credit.item) == "string"
				and type(credit.gift) == "boolean"
			then
				credits[id] = credit
			end
		end
	end
	return credits
end

-- A stale Goals section cannot drop an acknowledgement. Commit the section
-- and consume its obligations in the same profile update.
function Payments.sections(out: any, e: any, R: any): { [string]: boolean }?
	if e.sections == nil or R.purchaseSection == nil or R.purchaseField == nil then
		return nil
	end
	local data = e.sections[R.purchaseSection]
	if data == nil then
		return nil
	end
	local old = out.sections[R.purchaseSection]
	local paid = if old ~= nil then old[R.purchaseField] else nil
	local incoming = data[R.purchaseField]
	if paid == nil and incoming == nil then
		return nil
	end
	local union = if type(paid) == "table" then table.clone(paid) else {}
	if type(incoming) == "table" then
		for id, ok in incoming do
			if ok == true then
				union[id] = true
				out.purchaseCredits[id] = nil
			end
		end
	end
	return union
end

return table.freeze(Payments)
