--!strict
-- ProfileShop: the shop rules of the player profile (decisions 26 and 28), pure Luau with no Roblox API: BUY a priced item,
-- GIFT one to another player (the sender pays, the item lands in the recipient's ledger with the sender's name; held
-- in the sender's memory until the payment's save settles when the server has a store), and the delivery or refund of a
-- held gift. Each adds a ledger entry through ProfileRules' own `add`.
-- With versioned settlement the recipient decision and giver finalization
-- go through ProfilePayments. The ledger delivery helpers serve legacy fixtures.
-- A held gift is the sender's (memory.gifts, by the payment's id); the recipient's memory.incoming names it (the
-- payment's id -> the item) until it settles, so a held item counts as owned (`owns`) for a second gift, the recipient's
-- own BUY and GiftTargets. A legacy held gift's entry carries `refundTo` (the
-- sender's session has a userId), so a save that drops it owes the sender the MOON back (ProfileOwed). A held gift's
-- payment carries `giving` (the item, the sender's session id), so the merge that charges it stores the sender's
-- `giving` record; the entry that settles the gift clears it (the delivery's GiftDone in the sender's ledger, or the
-- Refund), and a record never cleared is refunded at the sender's next session (ProfileOwed).
--
--   ProfileShop.owns(view, incoming, id) -> boolean   owned in the view, or held for the session (its memory.incoming)
--   ProfileShop.new(deps) -> Shop
--     deps.add(session, entry)       appends an entry to the session's ledger -> (true, entry)
--     deps.newId(session, kind)      a session-unique grant id
--     deps.view(session, R)          the session's merged view
--   shop.buy(session, id, now, R) / shop.gift(sender, recipient, id, fromName, now, R, hold?) /
--   shop.settle(sender, paidId) -> g?   a held gift's hold ended (its payment saved or refused, or its giver gone): taken
--                                       from the sender's memory and the recipient's, and returned
--   shop.deliver(sender, g, R) -> (true, entry) or (false, Why.Owned)   a settled gift's entry into its recipient's
--                                       ledger and its GiftDone into the sender's; a recipient who owns the item
--                                       already (another path, another server) gets nothing and the sender is refunded
--                                       instead (refund)
--   shop.refund(sender, g)
-- Reasons: ProfileShop.Why (Item, Sale, Earned, Owned, Balance, Self). Types: Deps, Shop, Held.
-- Owner: ProfileRules (re-exports buy, gift, deliver and refund). Values: Catalogue items through R. Offline test:
-- tests/profile.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileShop. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileShop.luau.
local ProfileKinds = require("./ProfileKinds")
local Payments = require("./ProfilePayments")
local ProfileOwed = require("./ProfileOwed")

local ProfileShop = {}

local KIND = ProfileKinds.Kind
ProfileShop.Why = table.freeze({
	Item = "item",
	Sale = "sale",
	Earned = "earned",
	Owned = "owned",
	Balance = "balance",
	Self = "self",
})
local Why = ProfileShop.Why

-- a held gift (the sender's memory.gifts value): its recipient's session, their entry, the price paid and the
-- payment's id
export type Held = { recipient: any, entry: any, price: number, paid: string }
export type Deps = {
	add: (session: any, e: any) -> (boolean, any),
	newId: (session: any, kind: string) -> string,
	view: (session: any, R: any) -> any,
}
export type Shop = {
	buy: (session: any, id: string, now: number, R: any) -> (boolean, any),
	gift: (
		sender: any,
		recipient: any,
		id: string,
		fromName: string,
		now: number,
		R: any,
		hold: boolean?
	) -> (boolean, any, any?, boolean?),
	settle: (sender: any, paidId: string) -> Held?,
	deliver: (sender: any, g: Held, R: any) -> (boolean, any),
	refund: (sender: any, g: Held) -> (boolean, any),
}

function ProfileShop.owns(view: any, incoming: { [string]: string }, id: string): boolean
	if view.owned[id] ~= nil then
		return true
	end
	for _, item in incoming do
		if item == id then
			return true
		end
	end
	return false
end

function ProfileShop.new(deps: Deps): Shop
	-- an item that can be bought: known and priced
	local function priced(id, R): (any, any)
		local item = R.items[id]
		if not item then
			return nil, Why.Item
		end
		if not item.price then
			return nil, if item.sale ~= nil then Why.Sale else Why.Earned
		end
		return item
	end

	-- BUY (decision 26): a priced item not owned, with the balance to cover it
	local function buy(session, id: string, _now: number, R)
		local item, why = priced(id, R)
		if not item then
			return false, why
		end
		local v = deps.view(session, R)
		if ProfileShop.owns(v, session.memory.incoming, id) then
			return false, Why.Owned
		end
		if v.balance < item.price then
			return false, Why.Balance
		end
		local blind = not session.ledger.loaded -- bought while the load had failed: merge keeps it (b25-15)
		return deps.add(
			session,
			{ id = deps.newId(session, "buy"), kind = KIND.Buy, item = id, price = item.price, blind = blind }
		)
	end

	-- GIFT (decision 28): the sender pays; the item lands in the recipient's ledger with the sender's name (the ribbon);
	-- never to oneself, never an item the recipient owns or has held for them (owns). With `hold` (the server has a store) and a sender whose load
	-- succeeded, the recipient's entry is held in the sender's memory until the payment's save settles (saved): delivered
	-- when the payment lands, cancelled when the stored balance refuses it (review F3-03, the user's answer: a refused
	-- gift is cancelled, no payment and no item). Otherwise (no store, or a failed load, whose payment merge never
	-- refuses) it lands at once. Returns (true, the sender's entry, the recipient's entry, whether it is held).
	local function gift(sender, recipient, id: string, fromName: string, _now: number, R, hold: boolean?)
		if sender == recipient then
			return false, Why.Self
		end
		local item, why = priced(id, R)
		if not item then
			return false, why
		end
		if ProfileShop.owns(deps.view(recipient, R), recipient.memory.incoming, id) then
			return false, Why.Owned
		end
		if deps.view(sender, R).balance < item.price then
			return false, Why.Balance
		end
		if hold == true and R.settlement ~= nil and not Payments.available(recipient.stored, R) then
			return false, Why.Sale
		end
		local blind = not sender.ledger.loaded -- paid while the sender's load had failed: merge keeps it (b25-15)
		local _, paid = deps.add(
			sender,
			{ id = deps.newId(sender, "gave"), kind = KIND.Gift, price = item.price, gave = id, blind = blind }
		)
		local got = { id = deps.newId(recipient, "gift"), kind = KIND.Gifted, item = id, from = fromName }
		if hold == true and (not blind or Payments.enabled(R)) then
			if Payments.enabled(R) then
				paid.payment = Payments.new(sender, recipient, id, item.price, fromName)
			else
				if sender.userId ~= nil then
					got.refundTo = ProfileOwed.tag(paid.id, sender.userId, item.price) -- owed back if a save drops it
				end
				paid.giving = { item = id, session = sender.id } -- stored with the charge until the gift settles
			end
			sender.memory.gifts[paid.id] = { recipient = recipient, entry = got, price = item.price, paid = paid.id }
			recipient.memory.incoming[paid.id] = id
			return true, paid, got, true
		end
		deps.add(recipient, got)
		return true, paid, got, false
	end

	local function settle(sender, paidId: string): Held?
		local g = sender.memory.gifts[paidId]
		if g == nil then
			return nil
		end
		sender.memory.gifts[paidId] = nil
		g.recipient.memory.incoming[paidId] = nil
		return g
	end

	local refund: (sender: any, g: Held) -> (boolean, any)

	-- a held gift whose payment landed (saved's deliver), its hold settled: its entry into the recipient's ledger, or the
	-- price back to the sender when the recipient owns the item already (the merge would drop the entry: claim)
	local function deliver(sender, g: Held, R)
		if deps.view(g.recipient, R).owned[g.entry.item] ~= nil then
			refund(sender, g)
			return false, Why.Owned
		end
		deps.add(sender, { id = deps.newId(sender, "giftdone"), kind = KIND.GiftDone, givingDone = g.paid })
		return deps.add(g.recipient, g.entry)
	end

	-- A held gift whose payment landed after its recipient left (the user: the gift is cancelled): the payment comes
	-- back to the giver as a ledger entry of its own, `refund` MOON added to the balance and not to `earned`, counted once
	-- by its grant id like any entry, and clearing the payment's `giving` record in the same merge. `g` is saved's deliver
	-- record.
	function refund(sender, g: Held)
		local e = { id = deps.newId(sender, "refund"), kind = KIND.Refund, refund = g.price, givingDone = g.paid }
		return deps.add(sender, e)
	end
	return { buy = buy, gift = gift, settle = settle, deliver = deliver, refund = refund }
end

-- A save settled the covered prefix. Only accepted debits can proceed.
function ProfileShop.saved(shop: Shop, session: any, stored: any, covered: number, refused: { any }?)
	local entries = session.ledger.entries
	local outcome = { notEnough = false, deliver = {}, cancelled = {}, buys = {} }
	local refusedIds = {}
	local rejections: { any } = refused or {}
	for _, e in rejections do
		refusedIds[e.id] = true
		outcome.notEnough = true
	end
	for i = 1, covered do
		local e = entries[i]
		local g = shop.settle(session, e.id)
		if g ~= nil then
			table.insert(if refusedIds[e.id] then outcome.cancelled else outcome.deliver, g)
		elseif e.kind == KIND.Buy and not refusedIds[e.id] then
			table.insert(outcome.buys, { id = e.id, item = e.item })
		end
	end
	session.ledger.entries = table.move(entries, covered + 1, #entries, 1, {})
	session.stored = stored
	session.ledger.loaded = true
	return outcome
end
return ProfileShop
