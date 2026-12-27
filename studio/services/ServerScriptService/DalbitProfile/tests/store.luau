--!strict
-- Offline tests for the Robux store (Store, StoreSaves, StorePolicy, StorePasses on StoreRules and ProfileRules): a fake
-- MarketplaceService, DataStore (deep-copying in and out, so aliasing shows) and profile server. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/store.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values (the store's
-- ids and prices, the profile's design values) are the tests' own. Each test names the failure it catches.
local ProfileRules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local ProfileOwed = require("../../../ReplicatedStorage/DalbitProfile/ProfileOwed")
local StoreRules = require("../../../ReplicatedStorage/DalbitProfile/StoreRules")
local StoreRetry = require("../../../ReplicatedStorage/DalbitShared/StoreRetry")
local Catalogue = require("../../../../build/Catalogue")
local Store = require("../Store")
local ProfileOwedRun = require("../ProfileOwedRun")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local err: unknown = nil
	local ok = xpcall(fn, function(message: unknown)
		err = message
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

-- ---------------------------------------------------------------- the tests' values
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
	VisitAreas = { "HwaMain", "Umbra" },
	Stats = { Table = { "meals" } },
	StatGroups = { "Table" },
	Counters = { "meals", "toasts", "nightsOut", "skyGardenNights" },
	Best = { "toastTable" },
}
local CFG = {
	Kinds = { Pass = "Pass", Pack = "Pack", Moment = "Moment", Item = "Item" },
	PassOrder = { "Vip", "GiftItems" },
	VipPass = "Vip",
	GiftPass = "GiftItems",
	MoonRate = "Moon500",
	Retry = { Tries = 2, Gap = 1 },
	PolicyKeys = { Gift = "IsPaidItemTradingAllowed", Buy = "IsEligibleToPurchaseCommerceProduct" },
	Passes = {
		Vip = { Name = "VIP", Robux = 499, Description = "d", Id = 1 },
		GiftItems = { Name = "GIFT PASS", Robux = 99, Description = "d", Id = 2 },
	},
	Packs = { Moon500 = { Name = "500", Robux = 99, Moon = 500, Description = "d", Id = 11 } },
	Moments = { Confetti = { Name = "CONFETTI", Robux = 25, Description = "d", Id = 21 } },
	Items = {
		obsidian_chopsticks = { Robux = 49, Description = "d", Id = 31 },
		aurora_scarf = { Robux = 99, Description = "d", Id = 32 },
		neon_fan = { Robux = 79, Description = "d" },
		chopsticks_najeon = { Robux = 49, Description = "d", Id = 33 }, -- also sold for MOON (the catalogue's price)
	},
}
local R = ProfileRules.new(K, Catalogue, {}, CFG.VipPass)
R.settlement = true
R.settlementLimit = K.GrantMemory
local rules = StoreRules.new(CFG)
local KEY = "key"
local DECISION = { Granted = "GRANTED", NotProcessedYet = "LATER" }
local PREMIUM_PRODUCT, SCARF_PRODUCT, PACK_PRODUCT, MOMENT_PRODUCT = 31, 32, 11, 21
local NAJEON_PRODUCT = CFG.Items.chopsticks_najeon.Id
local BUYER, FRIEND, STRANGER = 100, 200, 300

local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local t = {}
	for k, x in v do
		t[k] = copy(x)
	end
	return t
end

-- ---------------------------------------------------------------- the fake world
local function newWorld()
	local w: any = {
		db = {},
		live = {},
		failUpdates = 0,
		failGets = 0,
		failFlushes = 0,
		passOwned = {},
		failOwns = false,
		failNotify = false,
		prompts = {},
		notes = {},
		said = {},
		policy = {},
		moments = {},
		outcome = {},
		handler = nil,
		finishedProduct = nil,
		finishedPass = nil,
	}
	local function key(userId: number): string
		return KEY .. userId
	end
	local data = {
		get = function(k: string): any
			if w.failGets > 0 then
				w.failGets -= 1
				error("get failed")
			end
			return copy(w.db[k])
		end,
		update = function(k: string, transform: (any) -> any): any
			if w.failUpdates > 0 then
				w.failUpdates -= 1
				error("update failed")
			end
			local new = transform(copy(w.db[k]))
			assert(new ~= nil, "transform returned nothing")
			w.db[k] = copy(new)
			return copy(new)
		end,
	}
	-- a live player: the session loaded from the stored value (as the profile server's join does)
	function w.join(userId: number)
		local stored = ProfileRules.decode(copy(w.db[key(userId)]), R)
		local session = ProfileRules.session("job:" .. userId, stored, true, userId)
		w.live[userId] = session
		return session
	end
	-- a player whose load failed: a session that never loaded
	function w.joinBlind(userId: number)
		w.live[userId] = ProfileRules.session("job:" .. userId, nil, false)
	end
	local sessions = {
		live = function(userId: number): any
			local session = w.live[userId]
			if session == nil or not session.ledger.loaded then
				return nil
			end
			return {
				session = session,
				view = function()
					return (ProfileRules.view(session, R))
				end,
			}
		end,
		player = function(userId: number): any
			return { UserId = userId }
		end,
		flush = function(userId: number): boolean
			local session = w.live[userId]
			if w.failAt ~= nil then
				w.failAt -= 1
				if w.failAt == 0 then
					return false
				end
			end
			if w.failFlushes > 0 then
				w.failFlushes -= 1
				return false
			end
			local ledger = session.ledger
			local covered = #ledger.entries
			local snap =
				{ loaded = ledger.loaded, entries = table.move(ledger.entries, 1, covered, 1, {}), equips = {} }
			local out, _, refused = ProfileRules.merge(ProfileRules.decode(copy(w.db[key(userId)]), R), snap, R)
			w.db[key(userId)] = copy(ProfileRules.encode(out, R))
			if w.loseAt ~= nil then
				w.loseAt -= 1
				if w.loseAt == 0 then
					return false
				end
			end
			w.outcome[userId] = ProfileRules.saved(session, out, covered, refused)
			return true
		end,
		changed = function(_: number) end,
		notify = function(userId: number, event: any)
			if w.failNotify then
				error("notify failed")
			end
			table.insert(w.notes, { userId = userId, event = event })
		end,
		isStaff = function(_: number): boolean
			return false
		end,
		nameOf = function(userId: number): string?
			return "name" .. userId
		end,
		userId = function(player: any): number
			return player.UserId
		end,
	}
	local market = {
		userOwnsPass = function(userId: number, passId: number): boolean
			if w.failOwns then
				error("ownership failed")
			end
			return w.passOwned[userId .. ":" .. passId] == true
		end,
		promptProduct = function(player: any, productId: number)
			table.insert(w.prompts, { userId = player.UserId, product = productId })
		end,
		promptPass = function(player: any, passId: number)
			table.insert(w.prompts, { userId = player.UserId, pass = passId })
		end,
		onPassFinished = function(cb: any): () -> ()
			w.finishedPass = cb
			return function() end
		end,
		onProductFinished = function(cb: any): () -> ()
			w.finishedProduct = cb
			return function() end
		end,
		setReceiptHandler = function(cb: any)
			w.handler = cb
		end,
	}
	w.store = Store.new({
		cfg = CFG,
		rules = rules,
		Rules = ProfileRules,
		R = R,
		market = market,
		data = data,
		sessions = sessions,
		policyOf = function(userId: number): { [string]: any }
			local p = w.policy[userId]
			if p == nil then
				error("policy failed")
			end
			return p
		end,
		key = key,
		StoreRetry = StoreRetry,
		wait = function(_: number) end,
		say = function(reason: string, message: string)
			w.said[reason] = message
		end,
		Decision = DECISION,
		momentOk = function(kind: string, _: number): (boolean, string?)
			return w.moments[kind] ~= false, nil
		end,
		disconnects = {},
	})
	w.store.start()
	-- the buyer's gift intent saved, as the server does before a gift prompt
	function w.intent(buyer: number, product: number, recipient: number)
		ProfileRules.record(
			w.live[buyer],
			"Intent",
			{ intent = { product = tostring(product), recipient = recipient, from = "Giver" } }
		)
		assert(sessions.flush(buyer), "the intent's save")
	end
	function w.receipt(buyer: number, product: number, purchaseId: string): any
		return w.handler({ PurchaseId = purchaseId, PlayerId = buyer, ProductId = product })
	end
	w.flush = sessions.flush
	function w.stored(userId: number): any
		return ProfileRules.decode(copy(w.db[key(userId)]), R)
	end
	return w
end

-- the buyer's stored balance
local function balanceOf(w: any, userId: number): number
	return w.stored(userId).balance
end

-- ---------------------------------------------------------------- the tests
test("a PurchaseId delivered twice grants once (a double grant of paid MOON)", function()
	local w = newWorld()
	w.join(BUYER)
	eq(w.receipt(BUYER, PACK_PRODUCT, "p1"), DECISION.Granted, "first")
	local after = balanceOf(w, BUYER)
	eq(w.receipt(BUYER, PACK_PRODUCT, "p1"), DECISION.Granted, "second")
	eq(balanceOf(w, BUYER), after, "balance unchanged by the replay")
	eq(after, K.Earn.Welcome + CFG.Packs.Moon500.Moon, "welcome plus the pack, once")
	eq(w.stored(BUYER).earned, K.Earn.Welcome, "bought MOON is never earned")
end)

test("a failed save returns NotProcessedYet and the retry grants once (PurchaseGranted before the write)", function()
	local w = newWorld()
	w.join(BUYER)
	w.failFlushes = 1
	eq(w.receipt(BUYER, PACK_PRODUCT, "p2"), DECISION.NotProcessedYet, "the failed save")
	eq(w.db[KEY .. BUYER], nil, "nothing stored")
	eq(w.receipt(BUYER, PACK_PRODUCT, "p2"), DECISION.Granted, "the delivery after")
	eq(w.receipt(BUYER, PACK_PRODUCT, "p2"), DECISION.Granted, "and again")
	eq(balanceOf(w, BUYER), K.Earn.Welcome + CFG.Packs.Moon500.Moon, "granted once")
end)

test("a direct write that fails twice returns NotProcessedYet, then grants once (retry bounded, no double)", function()
	local w = newWorld() -- the buyer is not in this server: a direct write
	w.failUpdates = CFG.Retry.Tries
	eq(w.receipt(BUYER, PACK_PRODUCT, "p3"), DECISION.NotProcessedYet, "every try failed")
	eq(w.receipt(BUYER, PACK_PRODUCT, "p3"), DECISION.Granted, "next delivery")
	eq(w.stored(BUYER).balance, K.Earn.Welcome + CFG.Packs.Moon500.Moon, "once")
end)

test("a gift to a recipient who left lands in their stored profile and the replay grants nothing more", function()
	local w = newWorld()
	w.db[KEY .. FRIEND] = ProfileRules.encode(ProfileRules.fresh(), R) -- a stored profile, the friend not here
	w.join(BUYER)
	w.intent(BUYER, PREMIUM_PRODUCT, FRIEND)
	truthy(w.live[BUYER], "buyer live")
	eq(
		w.store.process({ PurchaseId = "g1", PlayerId = BUYER, ProductId = PREMIUM_PRODUCT }),
		DECISION.Granted,
		"the gift"
	)
	local friend = w.stored(FRIEND)
	truthy(friend.owned.obsidian_chopsticks, "the friend owns the item")
	eq(friend.gifts.obsidian_chopsticks, "Giver", "the ribbon")
	truthy(friend.receipts.g1, "the receipt in the recipient's profile")
	local buyer = w.stored(BUYER)
	truthy(buyer.receipts.g1, "the receipt in the buyer's profile")
	eq(buyer.pendingGifts[tostring(PREMIUM_PRODUCT)], nil, "the intent cleared")
	truthy(not buyer.owned.obsidian_chopsticks, "the buyer does not get it too")
	eq(w.receipt(BUYER, PREMIUM_PRODUCT, "g1"), DECISION.Granted, "the replay")
	truthy(not w.stored(BUYER).owned.obsidian_chopsticks, "the replay grants the buyer nothing (intent already gone)")
end)

test("a gift whose first write landed but whose buyer write did not replays to the recipient once", function()
	for _, restart in { false, true } do
		local w = newWorld()
		w.db[KEY .. FRIEND] = ProfileRules.encode(ProfileRules.fresh(), R)
		w.join(BUYER)
		w.intent(BUYER, PREMIUM_PRODUCT, FRIEND)
		w.failAt = 2 -- the buyer's write fails after the recipient's landed (the buyer is live, the friend direct)
		eq(w.receipt(BUYER, PREMIUM_PRODUCT, "g2"), DECISION.NotProcessedYet, "the buyer's write failed")
		truthy(w.stored(FRIEND).owned.obsidian_chopsticks, "the recipient already has it")
		if restart then
			w.join(BUYER).id = "restart" -- no in-memory marker to finish on the next route write
		end
		eq(w.receipt(BUYER, PREMIUM_PRODUCT, "g2"), DECISION.Granted, "the delivery after")
		if restart then
			eq(#w.notes, 2, "both gift notifications delivered")
			eq(w.notes[1].event.receiptId, w.notes[2].event.receiptId, "gift receipt source survives marker retry")
		end
		truthy(w.stored(FRIEND).receipts.g2, "recipient receipt durable")
		truthy(table.find(w.stored(FRIEND).grants, w.notes[1].event.receiptId), "source uses recipient ledger identity")
		local friend = w.stored(FRIEND)
		eq(friend.stats.meals, nil, "no stray stats")
		eq(w.stored(BUYER).pendingGifts[tostring(PREMIUM_PRODUCT)], nil, "intent cleared by the second delivery")
		truthy(not w.stored(BUYER).owned.obsidian_chopsticks, "the buyer was not granted the gift too")
	end
end)

test("a gift to a recipient with nothing stored credits the welcome once and keeps the receipt", function()
	local w = newWorld()
	w.join(BUYER)
	w.intent(BUYER, SCARF_PRODUCT, STRANGER)
	eq(w.db[KEY .. STRANGER], nil, "nothing stored for the stranger")
	eq(w.receipt(BUYER, SCARF_PRODUCT, "g3"), DECISION.Granted, "the gift")
	local p = w.stored(STRANGER)
	truthy(p.owned.aurora_scarf, "the item")
	eq(p.balance, K.Earn.Welcome, "the welcome MOON credited once, in that write")
	eq(p.earned, K.Earn.Welcome, "and earned")
	eq(w.receipt(BUYER, SCARF_PRODUCT, "g3"), DECISION.Granted, "replay")
	eq(w.stored(STRANGER).balance, K.Earn.Welcome, "the welcome not doubled")
end)

test("an unknown, nil or Id-less product is never granted (a receipt for an id Kit.Store doesn't hold)", function()
	local w = newWorld()
	w.join(BUYER)
	eq(w.receipt(BUYER, 999, "u1"), DECISION.NotProcessedYet, "unknown id")
	eq(w.receipt(BUYER, 0, "u2"), DECISION.NotProcessedYet, "zero id")
	truthy(w.said["product:999"], "warned")
	eq(w.db[KEY .. BUYER], nil, "nothing stored")
	local ok, reason = w.store.canPrompt(BUYER, "Item", "neon_fan", nil)
	truthy(not ok and reason == Store.Reason.Unavailable, "an Id-less item is unavailable")
	ok, reason = w.store.canPrompt(BUYER, "Item", "no_such", nil)
	truthy(not ok and reason == Store.Reason.Unknown, "an unknown key")
end)

test("a buyer whose profile failed to load (blind session) is written to their key directly", function()
	local w = newWorld()
	w.joinBlind(BUYER)
	eq(w.receipt(BUYER, PACK_PRODUCT, "b1"), DECISION.Granted, "the pack")
	truthy(w.stored(BUYER).receipts.b1, "the receipt in the stored profile")
	eq(w.stored(BUYER).balance, K.Earn.Welcome + CFG.Packs.Moon500.Moon, "stored balance")
	eq(#w.live[BUYER].ledger.entries, 0, "the blind ledger is untouched")
end)

test("a gift whose recipient owns the item goes to the buyer, and as MOON when the buyer owns it too", function()
	local w = newWorld()
	local friend = ProfileRules.fresh()
	friend.owned.obsidian_chopsticks = true
	w.db[KEY .. FRIEND] = ProfileRules.encode(friend, R)
	w.join(BUYER)
	w.intent(BUYER, PREMIUM_PRODUCT, FRIEND)
	eq(w.receipt(BUYER, PREMIUM_PRODUCT, "o1"), DECISION.Granted, "recipient owns")
	truthy(w.stored(BUYER).owned.obsidian_chopsticks, "the buyer gets the item")
	eq(w.stored(BUYER).gifts.obsidian_chopsticks, nil, "no ribbon on their own item")
	-- the buyer owns it now: another gift of it falls to MOON at the Moon500 rate
	w.intent(BUYER, PREMIUM_PRODUCT, FRIEND)
	local before = balanceOf(w, BUYER)
	eq(w.receipt(BUYER, PREMIUM_PRODUCT, "o2"), DECISION.Granted, "both own")
	eq(balanceOf(w, BUYER) - before, rules.moonForItem("obsidian_chopsticks"), "MOON at the pack rate")
	eq(rules.moonForItem("obsidian_chopsticks"), math.floor(500 / 99 * 49), "the rate worked by hand")
end)

test("a cancelled purchase clears the gift intent (a stale intent would send a later self-purchase away)", function()
	local w = newWorld()
	w.join(BUYER)
	w.join(FRIEND)
	w.policy[BUYER] = { IsPaidItemTradingAllowed = true }
	w.policy[FRIEND] = { IsPaidItemTradingAllowed = true }
	w.store.join(BUYER)
	w.store.join(FRIEND)
	ProfileRules.record(w.live[BUYER], "Pass", { passes = { GiftItems = true } })
	local ok, reason = w.store.buy(BUYER, "Item", "obsidian_chopsticks", FRIEND)
	truthy(ok, "the gift prompt: " .. tostring(reason))
	eq(w.prompts[#w.prompts].product, PREMIUM_PRODUCT, "prompted")
	eq(
		w.stored(BUYER).pendingGifts[tostring(PREMIUM_PRODUCT)].recipient,
		FRIEND,
		"the intent is saved before the prompt"
	)
	w.finishedProduct(BUYER, PREMIUM_PRODUCT, false)
	eq(ProfileRules.view(w.live[BUYER], R).pendingGifts[tostring(PREMIUM_PRODUCT)], nil, "cleared on cancel")
	-- a self purchase after a stale intent
	w.store.buy(BUYER, "Item", "obsidian_chopsticks", FRIEND)
	local ok2 = w.store.buy(BUYER, "Item", "obsidian_chopsticks", nil)
	truthy(ok2, "a purchase for oneself")
	eq(
		ProfileRules.view(w.live[BUYER], R).pendingGifts[tostring(PREMIUM_PRODUCT)],
		nil,
		"the stale intent cleared before the prompt"
	)
end)

test("a gift prompt is refused without the gift pass, with trading off, to oneself, or for an owned item", function()
	local w = newWorld()
	w.join(BUYER)
	w.join(FRIEND)
	local function why(recipient: number?): string?
		local _, reason = w.store.canPrompt(BUYER, "Item", "obsidian_chopsticks", recipient)
		return reason
	end
	eq(why(FRIEND), Store.Reason.NoGiftPass, "no pass")
	ProfileRules.record(w.live[BUYER], "Pass", { passes = { GiftItems = true } })
	eq(why(FRIEND), Store.Reason.GiftOff, "policy unknown: gifting off")
	eq(why(BUYER), Store.Reason.Self, "oneself")
	eq(why(STRANGER), Store.Reason.NoRecipient, "not in this server")
	w.policy[BUYER] = { IsPaidItemTradingAllowed = true }
	w.policy[FRIEND] = { IsPaidItemTradingAllowed = true, IsEligibleToPurchaseCommerceProduct = false }
	w.passOwned[BUYER .. ":2"] = true
	w.store.join(BUYER)
	w.store.join(FRIEND)
	eq(why(FRIEND), nil, "all clear")
	ProfileRules.record(w.live[FRIEND], "Premium", { item = "obsidian_chopsticks" })
	eq(why(FRIEND), Store.Reason.RecipientOwns, "the recipient owns it")
	truthy(w.store.mayBuy(BUYER) and not w.store.mayBuy(FRIEND), "the buy policy key")
end)

test("a pass ownership call that fails keeps the cached pass and warns; a success updates it", function()
	local w = newWorld()
	local stored = ProfileRules.fresh()
	stored.passes.Vip = true
	w.db[KEY .. BUYER] = ProfileRules.encode(stored, R)
	w.join(BUYER)
	w.failOwns = true
	w.store.join(BUYER)
	truthy(w.store.holds(BUYER, "Vip"), "the cached pass kept")
	truthy(next(w.said) ~= nil, "warned")
	w.failOwns = false
	w.passOwned[BUYER .. ":1"] = false
	w.passOwned[BUYER .. ":2"] = true
	w.store.join(BUYER)
	truthy(not w.store.holds(BUYER, "Vip"), "a refunded pass is dropped")
	truthy(w.store.holds(BUYER, "GiftItems"), "a new pass found")
	truthy(not w.store.staffUse(BUYER), "not staff")
end)

test("a finished pass purchase rechecks that pass", function()
	local w = newWorld()
	w.join(BUYER)
	w.passOwned[BUYER .. ":1"] = true
	w.finishedPass({ UserId = BUYER }, 1, true)
	truthy(w.store.holds(BUYER, "Vip"), "Vip held after the purchase")
end)

test("a moment is owed, announced once, and removed by momentDone", function()
	local w = newWorld()
	w.join(BUYER)
	local heard = {}
	w.store.momentBought.connect(function(userId: number, kind: string, purchaseId: string)
		table.insert(heard, userId .. kind .. purchaseId)
	end)
	eq(w.receipt(BUYER, MOMENT_PRODUCT, "m1"), DECISION.Granted, "the moment")
	eq(w.receipt(BUYER, MOMENT_PRODUCT, "m1"), DECISION.Granted, "replayed")
	eq(#heard, 1, "announced once")
	eq(#w.stored(BUYER).owedMoments, 1, "owed once")
	truthy(w.store.momentDone(BUYER, "m1"), "done")
	eq(#w.stored(BUYER).owedMoments, 0, "removed")
end)

test(
	"VIP set items are usable while VIP is held, owned titles stay equippable, and STAFF may use sale items",
	function()
		local p = ProfileRules.fresh()
		truthy(not ProfileRules.usable(p, "title_vip", false, R), "no pass, no use")
		p.passes.Vip = true
		truthy(ProfileRules.usable(p, "title_vip", false, R), "VIP held")
		p.passes.Vip = nil
		p.owned.title_vip = true
		truthy(ProfileRules.usable(p, "title_vip", false, R), "owned keeps it")
		truthy(ProfileRules.usable(ProfileRules.fresh(), "title_vip", true, R), "staff")
		local ok, why = ProfileRules.buy(ProfileRules.session("s", nil, true), "title_vip", 0, R)
		truthy(not ok and why == "sale", "not buyable with MOON")
	end
)

test(
	"a gift retried after the recipient's write landed but the buyer's did not never grants the buyer (crash, empty ledger)",
	function()
		-- the recipient's saved profile holds the item and the PurchaseId; the buyer is not live (a new server) and has only
		-- the intent saved. Without the receipt check the recipient "owns it", so the buyer is granted the item too
		local w = newWorld()
		local friend = ProfileRules.fresh()
		friend.owned.obsidian_chopsticks = true
		friend.receipts.g9 = true
		table.insert(friend.grants, "receipt:g9")
		w.db[KEY .. FRIEND] = ProfileRules.encode(friend, R)
		local buyer = ProfileRules.fresh()
		buyer.pendingGifts[tostring(PREMIUM_PRODUCT)] = { recipient = FRIEND, from = "Giver" }
		w.db[KEY .. BUYER] = ProfileRules.encode(buyer, R)
		eq(w.receipt(BUYER, PREMIUM_PRODUCT, "g9"), DECISION.Granted, "the retry")
		local after = w.stored(BUYER)
		truthy(not after.owned.obsidian_chopsticks, "the buyer is not granted the item too")
		eq(after.balance, buyer.balance, "nor its MOON")
		truthy(after.receipts.g9, "the buyer's receipt recorded")
		eq(after.pendingGifts[tostring(PREMIUM_PRODUCT)], nil, "the intent cleared")
	end
)

test(
	"a premium item another server granted meanwhile gives MOON, not a consumed receipt with nothing (stale session)",
	function()
		local w = newWorld()
		w.join(BUYER) -- the session loaded before the other server's grant
		local other = ProfileRules.fresh()
		other.owned.obsidian_chopsticks = true
		w.db[KEY .. BUYER] = ProfileRules.encode(other, R)
		local before = w.stored(BUYER).balance
		eq(w.receipt(BUYER, PREMIUM_PRODUCT, "s1"), DECISION.Granted, "the receipt")
		eq(w.stored(BUYER).balance - before, rules.moonForItem("obsidian_chopsticks"), "MOON at the pack rate")
		truthy(w.stored(BUYER).receipts.s1, "the receipt recorded")
	end
)

test(
	"a gift whose recipient owns it in their stored profile (stale live view) goes to the buyer, no receipt for the recipient",
	function()
		local w = newWorld()
		w.join(BUYER)
		w.join(FRIEND) -- loaded before the friend got it elsewhere
		local other = ProfileRules.fresh()
		other.owned.obsidian_chopsticks = true
		w.db[KEY .. FRIEND] = ProfileRules.encode(other, R)
		w.intent(BUYER, PREMIUM_PRODUCT, FRIEND)
		eq(w.receipt(BUYER, PREMIUM_PRODUCT, "s2"), DECISION.Granted, "the gift")
		truthy(w.stored(BUYER).owned.obsidian_chopsticks, "the buyer gets the item")
		eq(w.stored(FRIEND).receipts.s2, nil, "the recipient has no receipt for it")
	end
)

test("a finished pass purchase holds the pass without a fresh ownership answer, and a failed check keeps it", function()
	local w = newWorld()
	w.join(BUYER)
	w.passOwned[BUYER .. ":1"] = false -- Roblox's cached answer after the purchase
	w.finishedPass({ UserId = BUYER }, 1, true)
	truthy(w.store.holds(BUYER, "Vip"), "held after the purchase")
	w.failOwns = true
	w.store.join(BUYER)
	truthy(w.store.holds(BUYER, "Vip"), "a failed check does not clear it")
	w.finishedPass({ UserId = BUYER }, 1, false)
	truthy(w.store.holds(BUYER, "Vip"), "a cancelled purchase changes nothing")
end)

test(
	"a notification that throws after a landed write, or a throwing receipt, still answers (never an error)",
	function()
		local w = newWorld()
		w.join(BUYER)
		w.failNotify = true
		eq(w.receipt(BUYER, PACK_PRODUCT, "n1"), DECISION.Granted, "the write landed")
		eq(w.stored(BUYER).balance, K.Earn.Welcome + CFG.Packs.Moon500.Moon, "granted once")
		eq(w.handler(nil), DECISION.NotProcessedYet, "a malformed receipt")
		truthy(next(w.said) ~= nil, "warned")
	end
)

test("a recipient on a pass or moment request is refused (it would be silently ignored)", function()
	local w = newWorld()
	w.join(BUYER)
	w.join(FRIEND)
	local ok, reason = w.store.canPrompt(BUYER, "Pass", "Vip", FRIEND)
	truthy(not ok and reason == Store.Reason.NotGiftable, "a pass")
	ok, reason = w.store.canPrompt(BUYER, "Moment", "Confetti", FRIEND)
	truthy(not ok and reason == Store.Reason.NotGiftable, "a moment")
	ok = w.store.canPrompt(BUYER, "Moment", "Confetti", nil)
	truthy(ok, "without one it is fine")
end)

test("a pack gift prompts without the gift pass and grants the recipient the MOON, with the gift toast", function()
	local w = newWorld()
	w.join(BUYER)
	w.join(FRIEND)
	w.policy[BUYER] = { IsPaidItemTradingAllowed = true }
	w.policy[FRIEND] = { IsPaidItemTradingAllowed = true }
	w.store.join(BUYER)
	w.store.join(FRIEND)
	local ok, reason = w.store.buy(BUYER, "Pack", "Moon500", FRIEND)
	truthy(ok, "the pack gift prompt: " .. tostring(reason))
	eq(w.prompts[#w.prompts].product, PACK_PRODUCT, "prompted")
	eq(w.store.process({ PurchaseId = "pg1", PlayerId = BUYER, ProductId = PACK_PRODUCT }), DECISION.Granted, "granted")
	eq(w.stored(FRIEND).balance, K.Earn.Welcome + CFG.Packs.Moon500.Moon, "the recipient has the MOON")
	eq(w.stored(BUYER).balance, K.Earn.Welcome, "the buyer none")
	eq(w.stored(BUYER).pendingGifts[tostring(PACK_PRODUCT)], nil, "the intent cleared")
	local note = w.notes[#w.notes]
	truthy(note.userId == FRIEND and note.event.from == "name" .. BUYER, "the recipient's gift toast")
	truthy(not w.store.canPrompt(BUYER, "Pack", "Moon500", BUYER), "not to oneself")
	w.policy[FRIEND] = { IsPaidItemTradingAllowed = false }
	w.store.join(FRIEND)
	truthy(not w.store.canPrompt(BUYER, "Pack", "Moon500", FRIEND), "refused when a policy is off")
end)

-- ---------------------------------------------------------------- MOON owed back (brief 61 item 151)
-- A held MOON gift whose recipient's stored profile gained the same item from a Robux gift on another server: the
-- recipient's save drops the gift (claim), and the giver is repaid exactly once, live or at their next load.
local NAJEON_PRICE: number = Catalogue.Items.chopsticks_najeon.price
local LINE = "the owed line" -- the tests' own stand-ins for Kit.MoonPanel.Reason_RecipientOwns and Reason_Cancelled
local CANCELLED_LINE = "the cancelled line"

-- this server's ProfileOwedRun on the fake world: forwards run at once, toasts and warnings are kept
local function owedRun(w: any): any
	w.toasts = {}
	local function stateOf(userId: number): any
		local session = w.live[userId]
		if session == nil or not session.ledger.loaded then
			return nil
		end
		return { session = session, leaving = false }
	end
	local run = ProfileOwedRun.new({
		settleOwed = ProfileRules.settleOwed,
		settleGift = w.store.settleGift,
		giftResult = function(g, delivered, owned)
			w.result = { g, delivered, owned }
		end,
		repay = w.store.repay,
		userIdOf = function(player: any): number
			return player.UserId
		end,
		liveState = function(userId: number): (any, any)
			local s = stateOf(userId)
			return if s ~= nil then { UserId = userId } else nil, s
		end,
		changed = function(player: any, _: any)
			assert(w.flush(player.UserId), "the changed save")
		end,
		toast = function(player: any, words: string)
			table.insert(w.toasts, { userId = player.UserId, words = words })
		end,
		lines = { owns = LINE, cancelled = CANCELLED_LINE },
		spawn = function(fn: () -> ())
			fn()
		end,
		say = function(reason: string, message: string)
			w.said[reason] = message
		end,
	})
	return {
		check = function(userId: number, held: { any }?)
			run.check({ UserId = userId }, (assert(stateOf(userId), "a live state")), held)
		end,
	}
end

local function toastsTo(w: any, userId: number): number
	local n = 0
	for _, t in w.toasts do
		if t.userId == userId and t.words == LINE then
			n += 1
		end
	end
	return n
end

-- the giver (BUYER, NAJEON_PRICE MOON) gives the najeon chopsticks to FRIEND on this server; the payment lands and the gift is
-- delivered onto FRIEND's stale view; then a Robux gift of the same item from STRANGER on another server is written to
-- FRIEND's key (FRIEND isn't live there); FRIEND's save drops the MOON gift. Returns the world and the gift's paid id.
local function droppedGift(loseGiftDone: boolean?): (any, string)
	local w = newWorld()
	local other = newWorld() -- another server, on the same DataStore
	other.db = w.db
	local giverStart = ProfileRules.fresh()
	giverStart.balance = NAJEON_PRICE
	w.db[KEY .. BUYER] = ProfileRules.encode(giverStart, R)
	w.db[KEY .. FRIEND] = ProfileRules.encode(ProfileRules.fresh(), R)
	local giver, friend = w.join(BUYER), w.join(FRIEND)
	local legacy = table.clone(R)
	legacy.settlement = nil
	local gave, _, _, held = ProfileRules.gift(giver, friend, "chopsticks_najeon", "Giver", 0, legacy, true)
	truthy(gave and held, "the MOON gift held for its payment")
	assert(w.flush(BUYER), "the payment's save")
	eq(w.stored(BUYER).balance, 0, "the payment landed")
	local g = w.outcome[BUYER].deliver[1]
	truthy(g ~= nil, "the gift to deliver")
	truthy(ProfileRules.deliver(giver, g, R), "delivered onto the recipient's view (it shows no Robux gift yet)")
	if loseGiftDone then
		w.live[BUYER] = ProfileRules.session("rejoined", w.stored(BUYER), true, BUYER)
	else
		assert(w.flush(BUYER), "the delivery's GiftDone saved (the giver's giving record cleared)")
	end
	other.join(STRANGER)
	other.intent(STRANGER, NAJEON_PRODUCT, FRIEND)
	eq(other.receipt(STRANGER, NAJEON_PRODUCT, "rg1"), DECISION.Granted, "the Robux gift on the other server")
	truthy(w.stored(FRIEND).owned.chopsticks_najeon, "written to the recipient's key")
	assert(w.flush(FRIEND), "the recipient's save")
	return w, g.entry.refundTo.paid
end

test(
	"owed: a dropped MOON gift is recorded on its recipient in the same save (it survives any later failure)",
	function()
		local w, paid = droppedGift()
		local friend = w.stored(FRIEND)
		eq(friend.gifts.chopsticks_najeon, "Giver", "the Robux gift's ribbon stays (no duplicate)")
		local rec = friend.owedOut[paid]
		truthy(rec ~= nil, "the debt recorded on the recipient")
		eq(rec.giver, BUYER, "owed to the giver")
		eq(rec.amount, NAJEON_PRICE, "the price paid")
	end
)

test("owed: giver recovery survives a failed recipient clear and forwarding after grant eviction", function()
	for _, live in { false, true } do
		local w, paid = droppedGift(true)
		local run = owedRun(w)
		local rec = w.stored(FRIEND).owedOut[paid]
		run.check(BUYER)
		local recovered = w.stored(BUYER)
		eq(recovered.balance, NAJEON_PRICE, "giver recovered first")
		eq(recovered.giving[paid], nil, "payment consumed")
		recovered.grants = {}
		w.db[KEY .. BUYER] = ProfileRules.encode(recovered, R)
		w.live[BUYER] = if live then w.join(BUYER) else nil
		w.failAt = if live then 2 else 1
		run.check(FRIEND)
		truthy(w.stored(FRIEND).owedOut[paid] ~= nil, "clear failed")
		run.check(FRIEND)
		eq(w.stored(FRIEND).owedOut[paid], nil, "retry cleared the debt")
		truthy(w.store.repay(FRIEND, paid, rec), "stale forward acknowledged")
		local after = w.stored(BUYER)
		eq(after.balance, NAJEON_PRICE, "only one refund")
		eq(after.earned, 0, "no earnings")
		eq(after.owedMoon[paid], nil, "no second refund queued")
		truthy(after.receipts[ProfileOwed.receipt(paid)], "receipt retained")
	end
end)

test("owed: a giver live here is refunded at once, exactly once, with the line", function()
	local w, paid = droppedGift(true)
	local run = owedRun(w)
	run.check(FRIEND)
	eq(w.stored(BUYER).balance, NAJEON_PRICE, "the giver's MOON back")
	eq(w.stored(BUYER).earned, 0, "a refund isn't earned")
	eq(toastsTo(w, BUYER), 1, "the giver hears the line once")
	eq(w.stored(FRIEND).owedOut[paid], nil, "the recipient's record cleared")
	run.check(FRIEND)
	run.check(BUYER)
	local rec = { giver = BUYER, amount = NAJEON_PRICE, item = "chopsticks_najeon" }
	truthy(w.store.repay(FRIEND, paid, rec), "a repeated forward lands")
	eq(w.stored(BUYER).balance, NAJEON_PRICE, "and refunds nothing more")
	eq(toastsTo(w, BUYER), 1, "no second line from the checks")
end)

test("owed: a giver gone is owed a record, settled once at their next load", function()
	local w, paid = droppedGift(true)
	w.live[BUYER] = nil -- the giver left
	local run = owedRun(w)
	run.check(FRIEND)
	local giver = w.stored(BUYER)
	eq(giver.balance, 0, "nothing refunded yet")
	eq(giver.giving[paid], nil, "forwarding retired the payment")
	eq(giver.owedMoon[paid].amount, NAJEON_PRICE, "the owed record on the giver")
	eq(w.stored(FRIEND).owedOut[paid], nil, "the recipient's record cleared")
	local rec = { giver = BUYER, amount = NAJEON_PRICE, item = "chopsticks_najeon" }
	truthy(w.store.repay(FRIEND, paid, rec), "a repeated forward lands")
	w.join(BUYER)
	run.check(BUYER)
	giver = w.stored(BUYER)
	eq(giver.balance, NAJEON_PRICE, "the giver's MOON back at their load")
	eq(giver.earned, 0, "a refund isn't earned")
	eq(giver.owedMoon[paid], nil, "the record cleared in the same save")
	eq(toastsTo(w, BUYER), 1, "the line once")
	run.check(BUYER)
	truthy(w.store.repay(FRIEND, paid, rec), "a forward after the settle lands")
	w.join(BUYER)
	run.check(BUYER)
	eq(w.stored(BUYER).balance, NAJEON_PRICE, "nothing repaid twice")
	eq(toastsTo(w, BUYER), 1, "and no second line")
end)

test("owed: two sessions settling the same record refund it once", function()
	local w, paid = droppedGift()
	w.live[BUYER] = nil
	owedRun(w).check(FRIEND)
	local first = w.join(BUYER)
	local stale = ProfileRules.session("job:stale", w.stored(BUYER), true, BUYER) -- loaded from the same value
	eq(#ProfileRules.settleOwed(first), 1, "the first session settles")
	eq(#ProfileRules.settleOwed(first), 0, "and doesn't add it twice")
	assert(w.flush(BUYER), "the first save")
	eq(#ProfileRules.settleOwed(stale), 1, "the stale session tries too")
	eq(ProfileRules.view(stale, R).balance, NAJEON_PRICE, "its view counts the refund once")
	w.live[BUYER] = stale
	assert(w.flush(BUYER), "the stale save")
	eq(w.stored(BUYER).balance, NAJEON_PRICE, "refunded once")
	eq(w.stored(BUYER).owedMoon[paid], nil, "no record left")
end)

test("owed: a forward that fails keeps the recipient's record and repays once when it is tried again", function()
	local w, paid = droppedGift()
	w.live[BUYER] = nil
	local run = owedRun(w)
	w.failUpdates = CFG.Retry.Tries -- the giver's direct write fails every try
	run.check(FRIEND)
	truthy(w.said["repay:" .. paid] ~= nil, "warned")
	truthy(w.stored(FRIEND).owedOut[paid] ~= nil, "the record kept")
	eq(w.stored(BUYER).owedMoon[paid], nil, "nothing owed yet")
	w.failFlushes = 1 -- the giver's write lands, the recipient's clear doesn't
	run.check(FRIEND)
	truthy(w.stored(BUYER).owedMoon[paid] ~= nil, "owed")
	truthy(w.stored(FRIEND).owedOut[paid] ~= nil, "the record kept until its clear lands")
	run.check(FRIEND)
	eq(w.stored(FRIEND).owedOut[paid], nil, "cleared")
	w.join(BUYER)
	run.check(BUYER)
	eq(w.stored(BUYER).balance, NAJEON_PRICE, "repaid once")
end)

test("immediate self prompt flushes a cancelled gift for either product", function()
	for _, product in { PREMIUM_PRODUCT, PACK_PRODUCT } do
		local w = newWorld()
		w.join(BUYER)
		w.join(FRIEND)
		w.policy[BUYER] = { IsPaidItemTradingAllowed = true }
		w.store.join(BUYER)
		w.intent(BUYER, product, FRIEND)
		w.finishedProduct(BUYER, product, false)
		local info = assert(rules.productOf(product))
		w.failFlushes = 1
		truthy(not w.store.buy(BUYER, info.kind, info.key, nil), "clear failure blocks the prompt")
		eq(#w.prompts, 0, "no prompt")
		truthy(w.store.buy(BUYER, info.kind, info.key, nil), "self prompt")
		eq(w.stored(BUYER).pendingGifts[tostring(product)], nil, "clear landed")
		eq(w.receipt(BUYER, product, "self"), DECISION.Granted, "self receipt")
		eq(w.stored(FRIEND), nil, "cancelled target untouched")
	end
end)

test("pack receipt keeps its first destination across a restart and new intent", function()
	local w = newWorld()
	w.join(BUYER)
	w.intent(BUYER, PACK_PRODUCT, FRIEND)
	w.failAt = 2
	eq(w.receipt(BUYER, PACK_PRODUCT, "sticky"), DECISION.NotProcessedYet, "marker failed")
	eq(w.stored(FRIEND).balance, K.Earn.Welcome + CFG.Packs.Moon500.Moon, "gift arrived")
	w.join(BUYER).id = "restart"
	w.intent(BUYER, PACK_PRODUCT, STRANGER)
	eq(w.receipt(BUYER, PACK_PRODUCT, "sticky"), DECISION.Granted, "retry")
	eq(w.stored(BUYER).pendingGifts[tostring(PACK_PRODUCT)].recipient, STRANGER, "new intent remains")
	eq(#w.notes, 2, "both pack notifications delivered")
	eq(w.notes[1].event.receiptId, w.notes[2].event.receiptId, "pack receipt source survives marker retry")
	truthy(
		table.find(w.stored(FRIEND).grants, w.notes[1].event.receiptId),
		"pack source uses recipient ledger identity"
	)
	eq(w.stored(STRANGER), nil, "no redirection")
	eq(w.stored(BUYER).balance, K.Earn.Welcome, "no self grant")
	eq(w.stored(FRIEND).balance, K.Earn.Welcome + CFG.Packs.Moon500.Moon, "one grant")
end)

local function paymentWorld()
	local w = newWorld()
	local p = ProfileRules.fresh()
	p.balance = NAJEON_PRICE
	w.db[KEY .. BUYER] = ProfileRules.encode(p, R)
	local sender = w.join(BUYER)
	local recipient = w.join(FRIEND)
	local ok, e = ProfileRules.gift(sender, recipient, "chopsticks_najeon", "Giver", 0, R, true)
	truthy(ok, "gift held")
	return w, e.id
end

test("MOON recovery survives interruption before and after each commit", function()
	for _, fault in { "failAt", "loseAt" } do
		for at = 1, 3 do
			for _, first in { BUYER, FRIEND } do
				local w, id = paymentWorld()
				w[fault] = at
				if w.flush(BUYER) then
					owedRun(w).check(BUYER, w.outcome[BUYER].deliver)
				end
				w.live = {}
				local run = owedRun(w)
				for _, userId in { first, if first == BUYER then FRIEND else BUYER } do
					w.join(userId).id = "rejoin" .. userId
					run.check(userId, nil)
				end
				run.check(BUYER, nil)
				local buyer, friend = w.stored(BUYER), w.stored(FRIEND)
				local received = friend ~= nil and friend.owned.chopsticks_najeon == true
				eq(received, at == 3 or (at == 2 and fault == "loseAt"), "only durable delivery counts")
				eq(buyer.balance, if received then 0 else NAJEON_PRICE, "charge or refund")
				eq(buyer.giving[id], nil, "no pending charge")
				eq(
					ProfileRules.purchaseCredits(w.live[BUYER])[id] ~= nil,
					received,
					"only a completed purchase earns credit"
				)
			end
		end
	end
end)

test("recipient fills during debit and permanently cancels absent IDs", function()
	local w, id = paymentWorld()
	truthy(w.flush(BUYER), "paid before the competing commit")
	local p = w.stored(BUYER).giving[id]
	local full = ProfileRules.fresh()
	for i = 1, R.settlementLimit do
		full.received[tostring(i)] = { other = true }
	end
	w.db[KEY .. FRIEND] = ProfileRules.encode(full, R)
	owedRun(w).check(BUYER, w.outcome[BUYER].deliver)
	eq(w.stored(BUYER).balance, NAJEON_PRICE, "refund after durable seal")
	local stored = w.stored(FRIEND)
	truthy(stored.extra.receivedSealed, "seal persisted")
	local larger = table.clone(R)
	larger.settlementLimit = K.GrantMemory + 1
	local late =
		ProfileRules.merge(stored, { entries = { { paid = id, decide = p, deliver = true } }, equips = {} }, larger)
	eq(late.owned.chopsticks_najeon, nil, "late delivery cannot reopen")
	eq(next(w.stored(BUYER).purchaseCredits), nil, "no purchase credit")
end)

test("MOON live delivery returns success after both commits", function()
	local w, id = paymentWorld()
	truthy(w.flush(BUYER), "paid")
	local p = w.stored(BUYER).giving[id]
	owedRun(w).check(BUYER, w.outcome[BUYER].deliver)
	truthy(w.result[2], "delivered")
	truthy(w.stored(FRIEND).owned.chopsticks_najeon, "durable item")
	local ok, delivered = w.store.settleGift(BUYER, id, p, false)
	truthy(ok and delivered, "late cancellation reads delivery")
	eq(w.stored(BUYER).balance, 0, "no refund")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
