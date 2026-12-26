--!strict
-- Store: MOONLIGHT's Robux store on the server, the one owner of MarketplaceService here (the profile server wires it;
-- the services come in as ports, StoreTypes). It alone sets the receipt handler (MarketplaceService.ProcessReceipt) and
-- listens to the purchase-finished events. What is sold is Kit.Store (rules in ReplicatedStorage.DalbitProfile.StoreRules);
-- what a purchase writes goes through the profile's ledger or StoreSaves (ProfileRules.record's entries).
--   Passes (StorePasses): ownership is checked at join and again when a pass purchase finishes; the held passes are saved
--     in the profile (`passes`) and the profile server publishes each as the Player attribute Kit.Store.PassAttributePrefix
--     .. key (true or false; a finished pass purchase marks it held without asking Roblox again; STAFF get none, a consumer asks staffUse itself). STAFF use every pass (canUse), never as a
--     multiplier (holds).
--   Receipts: a receipt is granted by one write that also records its PurchaseId in `receipts` (ProfileRules merge), and
--     PurchaseGranted is returned only after that write landed; any failure, an unknown or Id-less product, or a profile
--     that can't be read returns NotProcessedYet and Roblox delivers it again. A receipt already in the buyer's `receipts`
--     returns PurchaseGranted without granting. A buyer or recipient with a live profile gets the entry in their ledger
--     (`receipt:<PurchaseId>`) and a forced save, counted when that save landed; any other (left, never here, a failed
--     load) is written to their key directly (StoreSaves). Packs grant Moon MOON, never multiplied; a moment is recorded
--     in the buyer's `owedMoments` and announced on momentBought; a premium item is added to `owned` (with the giver's
--     name as the ribbon when gifted) and a live recipient is notified. A pack can be gifted to another player here (both
--     policies allow it, no Gift pass): the recipient gets the MOON and the buyer none, by the same intent.
--   An item or pack receipt reserves its immutable route on the buyer key
--     before writing either grant. A marker clears only the original intent.
--   Gifts (decision D2): before a gift prompt the buyer's profile saves the intent { recipient, from } by product id;
--     the receipt sends the grant to that recipient, then writes the buyer's receipt and clears the intent in one write (a
--     replay after that finds the receipt; the recipient's own write records the PurchaseId in their `receipts`, and a
--     retry whose recipient write already landed goes straight to the buyer's write). One intent per product: a second
--     gift prompt for the same product replaces the first (the latest wins). Without an intent the buyer is granted. A purchase cancelled clears the intent.
--     A gift whose recipient already owns the item goes to the buyer; if the buyer owns it too, the buyer gets MOON at the
--     rate of Kit.Store.MoonRate's pack (StoreRules.moonForItem). A paid receipt is never refused: every check is before
--     the prompt (canPrompt).
--   Policy (StorePolicy): mayGift and mayBuy.
--
--   Store.new(d) -> Store       d: { cfg (Kit.Store), rules (StoreRules), Rules (ProfileRules), R, market, data, sessions,
--                               policyOf, key, StoreRetry, wait, say, warn, Decision, momentOk? ((kind, buyerId) -> (boolean, reason?):
--                               the moments queue's own checks), disconnects (a list the connections' disconnects join) }
--   store.start()               sets the receipt handler and listens for the finished events
--   store.join(userId)          loads the player's policy and checks their passes (yields: spawn it); store.leave(userId)
--   store.holds(userId, key), store.canUse(userId, key), store.staffUse(userId)
--   store.mayGift(buyerId, recipientId), store.mayBuy(userId)
--   store.canPrompt(userId, kind, key, recipientId?) -> (boolean, reason?)   reasons are Store.Reason's
--   store.buy(userId, kind, key, recipientId?) -> (boolean, reason?)   the BuyRobux action: canPrompt, the gift intent saved,
--                               then the prompt
--   store.process(receipt) -> Decision value   the receipt handler's body
--   store.repay(recipientId, paid, rec) -> (landed, live)   a dropped MOON gift's debt (the recipient's `owedOut` record
--                               `paid` -> rec, ProfileOwed) forwarded through the same writes as a receipt: the giver's
--                               entry first (ProfileOwed.owe: a Refund at once when `live` here, else an owedMoon record;
--                               its receipt `owed:<paid>` makes a retry repay nothing more), then, once that landed with
--                               its receipt, the recipient's record cleared. landed is false when either write didn't land
--                               (warned; the record stays for the next try)
--   store.momentBought.connect(fn(userId, kind, purchaseId)) -> disconnect;  store.momentDone(userId, purchaseId) -> boolean
--                               removes the owed moment with a write
-- Types: Deps, Store. Owner: the profile server. Values: Kit.Store. Offline test: tests/store.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.Store. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/Store.luau.
local StorePasses = require("./StorePasses")
local StorePolicy = require("./StorePolicy")
local StoreSaves = require("./StoreSaves")
local StoreTypes = require("./StoreTypes")
local Payments = require("../../ReplicatedStorage/DalbitProfile/ProfilePayments")
local ProfileKind = require("../../ReplicatedStorage/DalbitProfile/ProfileKinds").Kind
local ProfileOwed = require("../../ReplicatedStorage/DalbitProfile/ProfileOwed")

local Store = {}

Store.Reason = table.freeze({
	Unknown = "Unknown",
	Unavailable = "Unavailable",
	NoSession = "NoSession",
	BuyOff = "BuyOff",
	Owned = "Owned",
	NotGiftable = "NotGiftable",
	Self = "Self",
	NoRecipient = "NoRecipient",
	NoGiftPass = "NoGiftPass",
	GiftOff = "GiftOff",
	RecipientOwns = "RecipientOwns",
	Saving = "Saving",
	Moment = "Moment",
})
local REASON = Store.Reason

-- the ledger kinds of the store's entries (Kit.Profile.ToastWords has Pack)
local KIND = table.freeze({
	Pack = "Pack",
	Moment = "Moment",
	Premium = "Premium",
	Receipt = "Receipt",
	Intent = "Intent",
	MomentDone = "MomentDone",
})
local EVENT = table.freeze({ Item = "Item", Moon = "Moon" }) -- StoreTypes.Event's kinds

export type Deps = {
	cfg: any,
	rules: any,
	Rules: any,
	R: any,
	market: StoreTypes.Market,
	data: StoreTypes.Data,
	sessions: StoreTypes.Sessions,
	policyOf: (userId: number) -> { [string]: any },
	key: (userId: number) -> string,
	StoreRetry: any,
	wait: (seconds: number) -> (),
	say: (reason: string, message: string) -> (),
	Decision: StoreTypes.Decision,
	momentOk: ((kind: string, userId: number) -> (boolean, string?))?,
	disconnects: { () -> () },
}
export type Store = {
	start: () -> (),
	join: (userId: number) -> (),
	leave: (userId: number) -> (),
	holds: (userId: number, key: string) -> boolean,
	canUse: (userId: number, key: string) -> boolean,
	staffUse: (userId: number) -> boolean,
	mayGift: (buyerId: number, recipientId: number) -> boolean,
	mayBuy: (userId: number) -> boolean,
	canPrompt: (userId: number, kind: string, key: string, recipientId: number?) -> (boolean, string?),
	buy: (userId: number, kind: string, key: string, recipientId: number?) -> (boolean, string?),
	process: (receipt: StoreTypes.Receipt) -> any,
	momentBought: { connect: (fn: (userId: number, kind: string, purchaseId: string) -> ()) -> () -> () },
	momentDone: (userId: number, purchaseId: string) -> boolean,
	settleGift: (giver: number, paid: string, p: Payments.Payment, deliver: boolean) -> (boolean, boolean, boolean),
	repay: (recipientId: number, paid: string, rec: ProfileOwed.OwedOut) -> (boolean, boolean),
}

local function receiptId(purchaseId: string): string
	return "receipt:" .. purchaseId
end

function Store.new(d: Deps): Store
	local cfg, rules, Rules, kinds = d.cfg, d.rules, d.Rules, d.cfg.Kinds
	local retry = { tries = cfg.Retry.Tries, gap = cfg.Retry.Gap }
	local saves = StoreSaves.new({
		data = d.data,
		key = d.key,
		Rules = Rules,
		R = d.R,
		retry = retry,
		StoreRetry = d.StoreRetry,
		wait = d.wait,
	})
	local policy = StorePolicy.new({
		cfg = cfg,
		policyOf = d.policyOf,
		StoreRetry = d.StoreRetry,
		wait = d.wait,
		say = d.say,
	})
	local passes = StorePasses.new({
		cfg = cfg,
		rules = rules,
		Rules = Rules,
		market = d.market,
		sessions = d.sessions,
		StoreRetry = d.StoreRetry,
		wait = d.wait,
		say = d.say,
	})
	local listeners: { (userId: number, kind: string, purchaseId: string) -> () } = {}

	-- the profile of a player as it is saved: a live session's stored value, else the key's (nil when none is stored);
	-- false when the store can't be read. Receipts and gift intents are read from here, never from the view: the view
	-- counts entries not yet saved, and a receipt or an intent cleared there has not landed
	local function savedOf(userId: number): (boolean, any)
		local live = d.sessions.live(userId)
		if live ~= nil then
			return true, live.session.stored
		end
		local ok, stored = saves.read(userId)
		return ok, stored
	end

	-- whether a player owns an item now: a live view counts unsaved grants; else the saved profile `saved`
	local function owns(userId: number, key: string, saved: any): boolean
		local live = d.sessions.live(userId)
		if live ~= nil then
			return live.view().owned[key] ~= nil
		end
		return saved ~= nil and saved.owned[key] ~= nil
	end

	-- a ledger entry from the { kind, id, fields } the entry builders give (ProfileRules.record's arguments)
	local function toEntry(e: any): any
		local entry = table.clone(e.fields)
		entry.kind = e.kind
		entry.id = e.id
		return entry
	end

	-- a notification after a landed write (toast, publish): a failure is warned and never reaches the receipt handler
	local function tell(userId: number, event: StoreTypes.Event)
		local reason = ""
		local ok = xpcall(function()
			d.sessions.notify(userId, event)
		end, function(err: any)
			reason = tostring(err)
		end)
		if not ok then
			d.say("notify:" .. userId, "Store: notifying " .. userId .. " failed (" .. reason .. ")")
		end
	end

	-- the entries (each { kind, id?, fields }) written to a player: into the live ledger and flushed, or straight to their
	-- key. Returns (landed, recorded): the write landed, and `pid` (when given) is in the profile's saved receipts. A write
	-- that landed without recording it was skipped by the merge (a gift the stored profile already owns)
	local function writeEntries(userId: number, entries: { any }, pid: string?): (boolean, boolean, any)
		local live = d.sessions.live(userId)
		if live ~= nil then
			for _, e in entries do
				Rules.record(live.session, e.kind, e.fields, e.id)
			end
			local ok = d.sessions.flush(userId)
			d.sessions.changed(userId)
			if not ok then
				return false, false, nil
			end
			local stored = live.session.stored
			return true, pid == nil or (stored ~= nil and stored.receipts[pid] ~= nil), stored
		end
		local ok, written, err = saves.write(userId, function(): { any }
			local out = {}
			for _, e in entries do
				table.insert(out, toEntry(e))
			end
			return out
		end)
		if not ok then
			d.say("write:" .. userId, "Store: write to " .. userId .. " failed (" .. tostring(err) .. ")")
			return false, false, nil
		end
		return true, pid == nil or (written ~= nil and written.receipts[pid] ~= nil), written
	end

	-- Read the committed debit before touching the recipient. The only
	-- authority for finalization is the result of the recipient's saved merge.
	local function settleGift(
		giver: number,
		paid: string,
		p: Payments.Payment,
		deliver: boolean
	): (boolean, boolean, boolean)
		local ok, buyer = savedOf(giver)
		if not ok or buyer == nil or not Payments.valid(p) or giver ~= p.giver then
			return false, false, false
		end
		local payment = buyer.payments[paid]
		if type(payment) ~= "table" or not Payments.matches(p, payment.payment) then
			return false, false, false
		end
		local state = payment.state
		if state == nil then
			if not Payments.matches(p, buyer.giving[paid]) then
				return false, false, false
			end
			local entry = {
				id = "decision:" .. paid,
				kind = ProfileKind.Gifted,
				fields = {
					paid = paid,
					decide = p,
					deliver = deliver,
				},
			}
			local landed, _, recipient = writeEntries(p.recipient, { entry }, nil)
			if not landed or recipient == nil then
				return false, false, false
			end
			local decision = Payments.decision(recipient, paid, p)
			if type(decision) ~= "table" or not Payments.matches(p, decision.payment) then
				return false, false, false
			end
			local finish =
				{ id = "final:" .. paid, kind = ProfileKind.GiftDone, fields = { paid = paid, finalize = decision } }
			local finalized, _, sender = writeEntries(giver, { finish }, nil)
			if not finalized or sender == nil then
				return false, false, false
			end
			local final = sender.payments[paid]
			if type(final) ~= "table" or not Payments.matches(p, final.payment) or decision.state ~= final.state then
				return false, false, false
			end
			state = final.state
		end
		return state == Payments.State.Delivered or state == Payments.State.Owned or state == Payments.State.Cancelled,
			state == Payments.State.Delivered,
			state == Payments.State.Owned
	end

	local function grant(userId: number, entry: any, pid: string): boolean
		local ok, recorded = writeEntries(userId, { entry }, pid)
		return ok and recorded
	end

	local function repay(recipientId: number, paid: string, rec: ProfileOwed.OwedOut): (boolean, boolean)
		local live = d.sessions.live(rec.giver) ~= nil
		local landed, recorded =
			writeEntries(rec.giver, { ProfileOwed.owe(paid, rec, live) }, ProfileOwed.receipt(paid))
		if not (landed and recorded) then
			d.say(
				"repay:" .. paid,
				"Store: MOON owed to " .. rec.giver .. " for " .. paid .. " not written: kept to retry"
			)
			return false, live
		end
		if not writeEntries(recipientId, { ProfileOwed.sent(paid) }, nil) then
			d.say(
				"repaid:" .. paid,
				"Store: repaid " .. paid .. ", its record on " .. recipientId .. " not cleared yet"
			)
			return false, live
		end
		return true, live
	end

	-- a premium item's entry: the item (a gift ribbon `from`), and, when the stored profile owns it already, its MOON
	-- instead (`ownedBought`) or, for a gift (`skipOwned`), nothing: both decided by the merge against the stored profile
	local function itemEntry(
		key: string,
		pid: string,
		from: string?,
		gift: boolean,
		clearProduct: string?,
		route: any?
	): any
		local fields: { [string]: any } =
			{ route = route, receipt = pid, intentClear = clearProduct, item = key, from = from }
		if gift then
			fields.skipOwned = true
		else
			fields.ownedBought = rules.moonForItem(key)
		end
		return { kind = KIND.Premium, id = receiptId(pid), fields = fields }
	end

	-- the buyer's side of a premium item: the item, or its MOON when they own it
	local function grantBuyer(info: StoreTypes.Receipt, key: string, buyerP: any, product: string): boolean
		local pid, buyerId = info.PurchaseId, info.PlayerId
		local hadIt = owns(buyerId, key, buyerP)
		if not grant(buyerId, itemEntry(key, pid, nil, false, product, buyerP.routes[pid]), pid) then
			return false
		end
		local moon = if hadIt then rules.moonForItem(key) else nil
		tell(buyerId, {
			receiptId = receiptId(pid),
			kind = if moon ~= nil then EVENT.Moon else EVENT.Item,
			item = key,
			moon = moon,
		})
		return true
	end

	-- a gift: the recipient's write decides against their saved profile (a PurchaseId already in their saved receipts, a
	-- retry after it landed, is recorded and grants nothing again); one that owns the item goes to the buyer
	local function grantGift(info: StoreTypes.Receipt, key: string, buyerP: any, intent: any, product: string): boolean
		local pid, buyerId = info.PurchaseId, info.PlayerId
		local landed, recorded =
			writeEntries(intent.recipient, { itemEntry(key, pid, intent.from, true, nil, nil) }, pid)
		if not landed then
			return false
		end
		if not recorded then
			return grantBuyer(info, key, buyerP, product)
		end
		tell(
			intent.recipient,
			{ receiptId = receiptId(pid), kind = EVENT.Item, item = key, from = intent.from, buyer = buyerId }
		)
		-- the buyer's receipt and the intent cleared in one write: a replay finds the receipt
		local marker = {
			kind = KIND.Receipt,
			id = receiptId(pid),
			fields = { receipt = pid, intentClear = product, route = buyerP.routes[pid] },
		}
		return grant(buyerId, marker, pid)
	end

	local function grantItem(info: StoreTypes.Receipt, key: string, buyerP: any): boolean
		local product = tostring(info.ProductId)
		local intent = buyerP.routes[info.PurchaseId]
		if intent ~= nil and intent.recipient ~= info.PlayerId then
			return grantGift(info, key, buyerP, intent, product)
		end
		return grantBuyer(info, key, buyerP, product)
	end

	-- a pack: MOON to the buyer, or to the recipient of a gift (never multiplied, no Gift pass), with the buyer's receipt
	-- and the intent cleared in one write
	local function grantPack(info: StoreTypes.Receipt, key: string, buyerP: any): boolean
		local pid, buyerId = info.PurchaseId, info.PlayerId
		local product = tostring(info.ProductId)
		local moon: number = cfg.Packs[key].Moon
		local intent = buyerP.routes[info.PurchaseId]
		if intent == nil or intent.recipient == buyerId then
			local fields = { receipt = pid, bought = moon, intentClear = product, route = buyerP.routes[pid] }
			if not grant(buyerId, { kind = KIND.Pack, id = receiptId(pid), fields = fields }, pid) then
				return false
			end
			tell(buyerId, { receiptId = receiptId(pid), kind = EVENT.Moon, item = key, moon = moon })
			return true
		end
		local fields = { receipt = pid, bought = moon }
		if not grant(intent.recipient, { kind = KIND.Pack, id = receiptId(pid), fields = fields }, pid) then
			return false
		end
		tell(intent.recipient, {
			receiptId = receiptId(pid),
			kind = EVENT.Moon,
			item = key,
			moon = moon,
			from = intent.from,
			buyer = buyerId,
		})
		local marker = {
			kind = KIND.Receipt,
			id = receiptId(pid),
			fields = { receipt = pid, intentClear = product, route = buyerP.routes[pid] },
		}
		return grant(buyerId, marker, pid)
	end

	local function processBody(info: StoreTypes.Receipt): any
		local D = d.Decision
		local pid, buyerId = info.PurchaseId, info.PlayerId
		local product = rules.productOf(info.ProductId)
		if product == nil or type(pid) ~= "string" then
			d.say(
				"product:" .. tostring(info.ProductId),
				"Store: receipt for an unknown product " .. tostring(info.ProductId) .. ": not processed"
			)
			return D.NotProcessedYet
		end
		local ok, buyerP = savedOf(buyerId)
		if not ok then
			d.say("read:" .. buyerId, "Store: profile of " .. buyerId .. " not read: receipt " .. pid .. " waits")
			return D.NotProcessedYet
		end
		if buyerP ~= nil and buyerP.receipts[pid] ~= nil then
			return D.Granted
		end
		if product.kind == kinds.Pack or product.kind == kinds.Item then
			local productId = tostring(info.ProductId)
			local entry = {
				kind = KIND.Intent,
				id = "route:" .. pid,
				fields = {
					reserve = { pid = pid, product = productId, buyer = buyerId },
				},
			}
			local saved, _, profile = writeEntries(buyerId, { entry }, nil)
			if not saved or profile == nil then
				return D.NotProcessedYet
			end
			if profile.receipts[pid] ~= nil then
				return D.Granted
			end
			local route = profile.routes[pid]
			if type(route) ~= "table" or route.product ~= productId or type(route.recipient) ~= "number" then
				return D.NotProcessedYet
			end
			buyerP = profile
		end
		local landed = false
		if product.kind == kinds.Pack then
			landed = grantPack(info, product.key, buyerP)
		elseif product.kind == kinds.Moment then
			local fields = { receipt = pid, owed = { kind = product.key, purchaseId = pid } }
			landed = writeEntries(buyerId, { { kind = KIND.Moment, id = receiptId(pid), fields = fields } }, pid)
			if landed then
				for _, fn in table.clone(listeners) do
					local heard = pcall(fn, buyerId, product.key, pid)
					if not heard then
						d.say("moment", "Store: a moment listener failed for purchase " .. pid)
					end
				end
			end
		else
			landed = grantItem(info, product.key, buyerP)
		end
		return if landed then D.Granted else D.NotProcessedYet
	end

	-- the receipt handler: any error is warned and answered NotProcessedYet, so Roblox delivers the receipt again
	local function process(info: StoreTypes.Receipt): any
		local ok, result = pcall(processBody, info)
		if not ok then
			local pid = if type(info) == "table" then tostring(info.PurchaseId) else "?"
			d.say("process:" .. pid, "Store: receipt " .. pid .. " failed (" .. tostring(result) .. "): not processed")
			return d.Decision.NotProcessedYet
		end
		return result
	end

	-- a pack for oneself always; as a gift to another player here when both players' policies allow gifts (no Gift pass)
	local function canPromptPack(userId: number, recipientId: number?): (boolean, string?)
		if recipientId == nil then
			return true, nil
		end
		if recipientId == userId then
			return false, REASON.Self
		end
		if d.sessions.live(recipientId) == nil then
			return false, REASON.NoRecipient
		end
		if not policy.mayGift(userId, recipientId) then
			return false, REASON.GiftOff
		end
		return true, nil
	end

	local function canPrompt(userId: number, kind: string, key: string, recipientId: number?): (boolean, string?)
		local entry = rules.entry(kind, key)
		if entry == nil then
			return false, REASON.Unknown
		end
		if entry.Id == nil or ((kind == kinds.Item or kind == kinds.Pack) and not Payments.enabled(d.R)) then
			return false, REASON.Unavailable
		end
		local live = d.sessions.live(userId)
		if live == nil then
			return false, REASON.NoSession
		end
		if not policy.mayBuy(userId) then
			return false, REASON.BuyOff
		end
		local view = live.view()
		if recipientId ~= nil and (kind == kinds.Pass or kind == kinds.Moment) then
			return false, REASON.NotGiftable
		end
		if kind == kinds.Pack then
			return canPromptPack(userId, recipientId)
		end
		if kind == kinds.Pass then
			return view.passes[key] == nil, if view.passes[key] ~= nil then REASON.Owned else nil
		elseif kind == kinds.Moment then
			if d.momentOk ~= nil then
				local ok = d.momentOk(key, userId)
				return ok, if ok then nil else REASON.Moment
			end
			return true, nil
		elseif kind ~= kinds.Item then
			return recipientId == nil, if recipientId == nil then nil else REASON.NotGiftable
		end
		if recipientId == nil then
			return view.owned[key] == nil, if view.owned[key] ~= nil then REASON.Owned else nil
		end
		if recipientId == userId then
			return false, REASON.Self
		end
		local recipient = d.sessions.live(recipientId)
		if recipient == nil then
			return false, REASON.NoRecipient
		end
		if not (passes.holds(userId, cfg.GiftPass) or d.sessions.isStaff(userId)) then
			return false, REASON.NoGiftPass
		end
		if not policy.mayGift(userId, recipientId) then
			return false, REASON.GiftOff
		end
		if recipient.view().owned[key] ~= nil then
			return false, REASON.RecipientOwns
		end
		return true, nil
	end

	-- the buyer's intent saved (a gift) or a stale one cleared (a purchase for oneself) before the prompt: false when it didn't land
	local function saveIntent(userId: number, productId: number, recipientId: number?, from: string?): boolean
		local live = d.sessions.live(userId)
		if live == nil then
			return false
		end
		local product = tostring(productId)
		local fields: { [string]: any }
		if recipientId ~= nil then
			fields = { intent = { product = product, recipient = recipientId, from = from } }
		elseif
			live.view().pendingGifts[product] ~= nil
			or (live.session.stored ~= nil and live.session.stored.pendingGifts[product] ~= nil)
		then
			fields = { intentClear = product }
		else
			return true
		end
		Rules.record(live.session, KIND.Intent, fields)
		return d.sessions.flush(userId)
	end

	local function buy(userId: number, kind: string, key: string, recipientId: number?): (boolean, string?)
		local ok, reason = canPrompt(userId, kind, key, recipientId)
		if not ok then
			return false, reason
		end
		local id: number = rules.entry(kind, key).Id
		local player = d.sessions.player(userId)
		if kind == kinds.Pass then
			d.market.promptPass(player, id)
			return true, nil
		end
		if
			(kind == kinds.Item or kind == kinds.Pack)
			and not saveIntent(userId, id, recipientId, d.sessions.nameOf(userId))
		then
			d.say("intent:" .. userId, "Store: gift intent of " .. userId .. " not saved: no prompt")
			return false, REASON.Saving
		end
		d.market.promptProduct(player, id)
		return true, nil
	end

	local function start()
		d.market.setReceiptHandler(process)
		table.insert(
			d.disconnects,
			d.market.onPassFinished(function(player: any, passId: number, purchased: boolean)
				local key = rules.passOf(passId)
				if purchased and key ~= nil then
					-- Roblox may still answer "not owned" for a pass just bought: the purchase itself is the proof
					passes.markHeld(d.sessions.userId(player), key)
				end
			end)
		)
		table.insert(
			d.disconnects,
			d.market.onProductFinished(function(userId: number, productId: number, purchased: boolean)
				local product = rules.productOf(productId)
				if purchased or product == nil or (product.kind ~= kinds.Item and product.kind ~= kinds.Pack) then
					return
				end
				-- cancelled: the intent goes
				local live = d.sessions.live(userId)
				if live ~= nil and live.view().pendingGifts[tostring(productId)] ~= nil then
					Rules.record(live.session, KIND.Intent, { intentClear = tostring(productId) })
					d.sessions.changed(userId)
				end
			end)
		)
	end

	return {
		start = start,
		join = function(userId: number)
			policy.load(userId)
			passes.refresh(userId, nil)
		end,
		leave = function(userId: number)
			policy.forget(userId)
		end,
		holds = passes.holds,
		canUse = function(userId: number, key: string): boolean
			return passes.holds(userId, key) or d.sessions.isStaff(userId)
		end,
		staffUse = d.sessions.isStaff,
		mayGift = policy.mayGift,
		mayBuy = policy.mayBuy,
		canPrompt = canPrompt,
		buy = buy,
		repay = repay,
		settleGift = settleGift,
		process = process,
		momentBought = {
			connect = function(fn: (userId: number, kind: string, purchaseId: string) -> ()): () -> ()
				table.insert(listeners, fn)
				return function()
					local at = table.find(listeners, fn)
					if at ~= nil then
						table.remove(listeners, at)
					end
				end
			end,
		},
		momentDone = function(userId: number, purchaseId: string): boolean
			local fields = { owedDone = purchaseId }
			return (
				writeEntries(userId, { { kind = KIND.MomentDone, id = "done:" .. purchaseId, fields = fields } }, nil)
			)
		end,
	}
end

return table.freeze(Store)
