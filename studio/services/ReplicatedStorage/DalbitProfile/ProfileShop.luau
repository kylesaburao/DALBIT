--!strict
-- ProfileShop: the shop rules of the player profile (decisions 26 and 28), pure Luau with no Roblox API: BUY a priced item,
-- GIFT one to another player (the sender pays, the item lands in the recipient's ledger with the sender's name; held
-- in the sender's memory until the payment's save settles when the server has a store), and the delivery or refund of a
-- held gift. Each adds a ledger entry through ProfileRules' own `add`.
--
--   ProfileShop.new(deps) -> Shop
--     deps.add(session, entry)       appends an entry to the session's ledger -> (true, entry)
--     deps.newId(session, kind)      a session-unique grant id
--     deps.view(session, R)          the session's merged view
--   shop.buy(session, id, now, R) / shop.gift(sender, recipient, id, fromName, now, R, hold?) /
--   shop.deliver(recipient, entry) / shop.refund(sender, g)
-- Reasons: ProfileShop.Why (Item, Sale, Earned, Owned, Balance, Self). Types: Deps, Shop.
-- Owner: ProfileRules (re-exports buy, gift, deliver and refund). Values: Catalogue items through R. Offline test:
-- tests/profile.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileShop. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileShop.luau.
local ProfileKinds = require("./ProfileKinds")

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
	deliver: (recipient: any, entry: any) -> (boolean, any),
	refund: (sender: any, g: any) -> (boolean, any),
}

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
		if v.owned[id] then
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
	-- never to oneself, never an item the recipient owns. With `hold` (the server has a store) and a sender whose load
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
		if deps.view(recipient, R).owned[id] then
			return false, Why.Owned
		end
		if deps.view(sender, R).balance < item.price then
			return false, Why.Balance
		end
		local blind = not sender.ledger.loaded -- paid while the sender's load had failed: merge keeps it (b25-15)
		local _, paid = deps.add(
			sender,
			{ id = deps.newId(sender, "gave"), kind = KIND.Gift, price = item.price, gave = id, blind = blind }
		)
		local got = { id = deps.newId(recipient, "gift"), kind = KIND.Gifted, item = id, from = fromName }
		if hold == true and not blind then
			sender.memory.gifts[paid.id] = { recipient = recipient, entry = got, price = item.price }
			return true, paid, got, true
		end
		deps.add(recipient, got)
		return true, paid, got, false
	end

	-- a held gift whose payment landed (saved's deliver): its entry into the recipient's ledger
	local function deliver(recipient, entry)
		return deps.add(recipient, entry)
	end

	-- A held gift whose payment landed after its recipient left (the user: the gift is cancelled): the payment comes
	-- back to the giver as a ledger entry of its own, `refund` MOON added to the balance and not to `earned`, counted once
	-- by its grant id like any entry. `g` is saved's deliver record.
	local function refund(sender, g)
		return deps.add(sender, { id = deps.newId(sender, "refund"), kind = KIND.Refund, refund = g.price })
	end
	return { buy = buy, gift = gift, deliver = deliver, refund = refund }
end

return ProfileShop
