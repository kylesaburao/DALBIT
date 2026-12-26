--!strict
-- Offline tests for the profile server's Result answers: ProfileResultRules (the reasons, GiftTargets' checks and who a
-- gift can go to) and ProfileResultRuntime on fake players and a recorded fire (ServerScriptService.DalbitProfile).
-- Every reason the shop and the store give is mapped; a recipient who left answers Left; GiftTargets never lists the
-- asker or an owner; inputs of the wrong type are refused or never echoed. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/profile_result_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The kinds, items and
-- players are the tests' own.
local ProfileResult = require("../../../ReplicatedStorage/DalbitProfile/ProfileResult")
local ProfileRules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local ProfileShop = require("../../../ReplicatedStorage/DalbitProfile/ProfileShop")
local ProfileResultRules = require("../ProfileResultRules")
local ProfileResultRuntime = require("../ProfileResultRuntime")
local Store = require("../Store")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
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

local S, R, N = ProfileResult.Status, ProfileResult.Reason, ProfileResult.Names
local KINDS = table.freeze({ Pass = "Pass", Pack = "Pack", Moment = "Moment", Item = "Item" })
local ACTIONS = table.freeze({ Buy = "Buy", Gift = "Gift", BuyRobux = "BuyRobux" })
local HAT, TITLE, HALO, PACK, GIFT_PASS = "hat", "title", "halo", "moon500", "GiftItems"

-- ---------------------------------------------------------------- the rules

test("every shop reason has an answer", function()
	for _, value in ProfileShop.Why do
		local why = tostring(value)
		eq(R[ProfileResultRules.shopReason(why, false)] ~= nil, true, "buy " .. why)
		eq(R[ProfileResultRules.shopReason(why, true)] ~= nil, true, "gift " .. why)
	end
	eq(ProfileResultRules.shopReason(ProfileShop.Why.Balance, false), R.Short, "balance")
	eq(ProfileResultRules.shopReason(ProfileShop.Why.Sale, false), R.NotSold, "a Robux item")
	eq(ProfileResultRules.shopReason(ProfileShop.Why.Owned, false), R.Owned, "a buy of an owned item")
	eq(ProfileResultRules.shopReason(ProfileShop.Why.Owned, true), R.RecipientOwns, "a gift the recipient owns")
	eq(ProfileResultRules.shopReason(ProfileShop.Why.Self, true), R.Self, "a gift to oneself")
	eq(ProfileResultRules.shopReason(nil, false), R.Unknown, "no reason")
	eq(ProfileResultRules.shopReason(7, false), R.Unknown, "a number")
end)

test("every store reason has an answer, and no recipient is Left", function()
	for _, value in Store.Reason do
		local reason = tostring(value)
		local status, mapped = ProfileResultRules.storeAnswer(reason)
		if reason == Store.Reason.NoRecipient then
			eq(status, S.Left, "no recipient")
			eq(mapped, nil, "Left has no reason")
		else
			eq(status, S.Failed, reason)
			eq(mapped ~= nil and R[mapped] == mapped, true, reason .. " mapped")
		end
	end
	eq(select(2, ProfileResultRules.storeAnswer(Store.Reason.Saving)), R.NotSaving, "the intent not saved")
	eq(select(2, ProfileResultRules.storeAnswer(Store.Reason.Moment)), R.MomentFull, "the moments' queue")
	eq(select(2, ProfileResultRules.storeAnswer(nil)), R.Unknown, "no reason")
end)

local function queryDeps(): ProfileResultRules.QueryDeps
	return {
		kinds = KINDS,
		moonItem = function(key: string): boolean
			return key == HAT
		end,
		storeEntry = function(kind: string, key: string): boolean
			return (kind == KINDS.Item and key == HALO) or (kind == KINDS.Pack and key == PACK)
		end,
		giftable = function(kind: string): boolean
			return kind == KINDS.Item or kind == KINDS.Pack
		end,
	}
end

test("GiftTargets' arguments are checked", function()
	local q = queryDeps()
	local moon = ProfileResultRules.giftQuery(HAT, nil, q)
	eq(moon ~= nil and moon.key == HAT and moon.kind == nil, true, "a MOON item")
	local robux = ProfileResultRules.giftQuery(HALO, KINDS.Item, q)
	eq(robux ~= nil and robux.kind == KINDS.Item, true, "a Robux item")
	eq(select(2, ProfileResultRules.giftQuery(TITLE, nil, q)), R.Unknown, "an item MOON can't buy")
	eq(select(2, ProfileResultRules.giftQuery(42, nil, q)), R.Unknown, "a number key")
	eq(select(2, ProfileResultRules.giftQuery(HALO, 3, q)), R.Unknown, "a number kind")
	eq(select(2, ProfileResultRules.giftQuery(HALO, "Hat", q)), R.Unknown, "no such kind")
	eq(select(2, ProfileResultRules.giftQuery("Vip", KINDS.Pass, q)), R.NotGiftable, "a pass")
	eq(select(2, ProfileResultRules.giftQuery(HAT, KINDS.Item, q)), R.Unknown, "not sold for Robux")
end)

test("the Robux gate: policy first, then the GIFT PASS for an item", function()
	local function gate(isItem: boolean, mayGift: boolean, hasPass: boolean, isStaff: boolean): string?
		return ProfileResultRules.robuxGate({ isItem = isItem, mayGift = mayGift, hasPass = hasPass, isStaff = isStaff })
	end
	eq(gate(true, false, true, false), R.GiftOff, "policy off")
	eq(gate(true, true, false, false), R.NoGiftPass, "no pass")
	eq(gate(true, true, false, true), nil, "STAFF")
	eq(gate(true, true, true, false), nil, "the pass")
	eq(gate(false, true, false, false), nil, "a pack needs no pass")
end)

test("gift targets leave out the asker, owners, the unready and the refused", function()
	local out = ProfileResultRules.giftTargets(1, {
		{ userId = 1, ready = true, owns = false, allowed = true },
		{ userId = 2, ready = true, owns = false, allowed = true },
		{ userId = 3, ready = true, owns = true, allowed = true },
		{ userId = 4, ready = false, owns = false, allowed = true },
		{ userId = 5, ready = true, owns = false, allowed = false },
		{ userId = 6, ready = true, owns = false, allowed = true },
	})
	eq(table.concat(out, ","), "2,6", "the targets")
end)

-- ---------------------------------------------------------------- the runtime on fakes

type Fake = { UserId: number, ready: boolean, live: boolean, owned: { [string]: boolean }, staff: boolean }
type Rig = {
	rt: ProfileResultRuntime.Runtime<Fake>,
	sent: { { to: number, p: ProfileResult.Payload } },
	said: { string },
	players: { Fake },
	policy: { [number]: boolean },
	pass: { [number]: boolean },
}

local function fake(id: number, owned: { [string]: boolean }?): Fake
	return { UserId = id, ready = true, live = true, owned = owned or {}, staff = false }
end

local function rig(canGiftMoon: boolean?): Rig
	local r: Rig
	local function find(userId: number): Fake?
		for _, p in r.players do
			if p.UserId == userId then
				return p
			end
		end
		return nil
	end
	local rt = ProfileResultRuntime.new({
		canGiftMoon = canGiftMoon ~= false,
		actions = ACTIONS,
		kinds = KINDS,
		fire = function(player: Fake, payload: ProfileResult.Payload)
			assert(ProfileResult.valid(payload), "a malformed payload sent")
			table.insert(r.sent, { to = player.UserId, p = payload })
		end,
		playerOf = find,
		userIdOf = function(player: Fake): number
			return player.UserId
		end,
		players = function(): { Fake }
			assert(canGiftMoon ~= false, "disabled gifts must not enumerate players")
			return r.players
		end,
		ready = function(player: Fake): boolean
			return player.ready
		end,
		robuxLive = function(userId: number): boolean
			local p = find(userId)
			return p ~= nil and p.live
		end,
		owns = function(player: Fake, key: string): boolean
			return player.owned[key] == true
		end,
		isStaff = function(player: Fake): boolean
			return player.staff
		end,
		items = { [HAT] = { price = 450 }, [TITLE] = {}, [HALO] = {} },
		rules = {
			entry = function(kind: string, key: string): any
				return if (kind == KINDS.Item and key == HALO) or (kind == KINDS.Pack and key == PACK) then {} else nil
			end,
			giftable = function(kind: string): boolean
				return kind == KINDS.Item or kind == KINDS.Pack
			end,
		},
		store = {
			mayGift = function(buyerId: number, recipientId: number): boolean
				return r.policy[buyerId] ~= false and r.policy[recipientId] ~= false
			end,
			holds = function(userId: number, key: string): boolean
				return key == GIFT_PASS and r.pass[userId] == true
			end,
		},
		giftPass = GIFT_PASS,
		say = function(_: string, message: string)
			table.insert(r.said, message)
		end,
	})
	r = { rt = rt, sent = {}, said = {}, players = {}, policy = {}, pass = {} }
	return r
end

local function last(r: Rig): ProfileResult.Payload
	local entry = r.sent[#r.sent]
	assert(entry ~= nil, "nothing sent")
	return entry.p
end

test("a MOON buy answers Ok, or Failed with its reason, never echoing an unknown item", function()
	local r = rig()
	local me = fake(1)
	r.players = { me }
	r.rt.moonBuy(me, HAT, true, nil)
	eq(last(r).status, S.Ok, "ok")
	eq(last(r).item, HAT, "ok's item")
	r.rt.moonBuy(me, HAT, false, ProfileShop.Why.Balance)
	eq(last(r).reason, R.Short, "short")
	r.rt.moonBuy(me, TITLE, false, ProfileShop.Why.Earned)
	eq(last(r).reason, R.NotSold, "an earned title")
	r.rt.moonBuy(me, "junk", false, ProfileShop.Why.Item)
	eq(last(r).item, nil, "an unknown item is not echoed")
	eq(last(r).reason, R.Unknown, "unknown")
end)

test("a MOON gift: sent at once, or pending then sent, left or refused", function()
	local r = rig()
	local me, friend = fake(1), fake(2)
	r.players = { me, friend }
	r.rt.moonGift(me, HAT, 2, true, nil, false, nil)
	eq(last(r).status, S.Sent, "landed at once")
	eq(last(r).recipient, 2, "the recipient")
	type Case = { settle: (entry: unknown) -> (), status: string, reason: string? }
	local cases: { Case } = {
		{ settle = r.rt.giftDelivered, status = S.Sent },
		{ settle = r.rt.giftRefunded, status = S.Left },
		{ settle = r.rt.giftOwned, status = S.Failed, reason = R.RecipientOwns },
		{ settle = r.rt.giftRefused, status = S.Failed, reason = R.Short },
	}
	for _, case in cases do
		local entry = {}
		r.rt.moonGift(me, HAT, 2, true, nil, true, entry)
		eq(last(r).status, S.Pending, "held")
		case.settle(entry)
		eq(last(r).status, case.status, "settled " .. case.status)
		eq(last(r).item, HAT, "the settled item")
		eq(last(r).recipient, 2, "the settled recipient")
		eq(last(r).reason, case.reason, "the settled reason")
	end
	local count = #r.sent
	r.rt.giftDelivered({})
	eq(#r.sent, count, "an unknown held gift sends nothing")
	eq(#r.said, 1, "and warns")
end)

test("a MOON gift whose recipient left answers Left; a refused one its reason", function()
	local r = rig()
	local me = fake(1)
	r.players = { me }
	r.rt.giftLeft(me, HAT, 9)
	eq(last(r).status, S.Left, "left")
	eq(last(r).recipient, 9, "who left")
	r.rt.moonGift(me, HAT, 2, false, ProfileShop.Why.Owned, false, nil)
	eq(last(r).reason, R.RecipientOwns, "the recipient owns it")
end)

test("a held gift's giver who left is told nothing", function()
	local r = rig()
	local me = fake(1)
	r.players = { me }
	local entry = {}
	r.rt.moonGift(me, HAT, 2, true, nil, true, entry)
	r.players = {}
	local count = #r.sent
	r.rt.giftDelivered(entry)
	eq(#r.sent, count, "nobody to tell")
end)

test("BuyRobux: pending, refused, landed, sent, cancelled", function()
	local r = rig()
	local me, friend = fake(1), fake(2)
	r.players = { me, friend }
	r.rt.robuxAsked(me, KINDS.Item, HALO, nil, true, nil)
	eq(last(r).status, S.Pending, "the prompt is open")
	eq(last(r).kind, KINDS.Item, "its kind")
	r.rt.robuxAsked(me, KINDS.Item, HALO, 2, false, Store.Reason.NoRecipient)
	eq(last(r).status, S.Left, "the recipient left")
	r.rt.robuxAsked(me, KINDS.Item, HALO, nil, false, Store.Reason.Owned)
	eq(last(r).reason, R.Owned, "owned")
	r.rt.robuxAsked(me, "junk", "x", nil, false, Store.Reason.Unknown)
	eq(last(r).kind == nil and last(r).item == nil, true, "an unknown product is not echoed")
	r.rt.robuxLanded(1, PACK, nil)
	eq(last(r).status, S.Ok, "a pack landed")
	eq(last(r).kind, KINDS.Pack, "a pack's kind")
	r.rt.robuxLanded(2, HALO, 1)
	eq(last(r).status, S.Sent, "a gift landed")
	eq(r.sent[#r.sent].to, 1, "told to the buyer")
	eq(last(r).recipient, 2, "the gift's recipient")
	r.rt.momentLanded(1, "Confetti")
	eq(last(r).kind, KINDS.Moment, "a moment")
	r.rt.passFinished(me, "Vip", true)
	eq(last(r).status, S.Ok, "a pass bought")
	r.rt.passFinished(me, "Vip", false)
	eq(last(r).reason, R.Cancelled, "a pass prompt closed")
	r.rt.productFinished(1, { kind = KINDS.Item, key = HALO }, false)
	eq(last(r).reason, R.Cancelled, "a product prompt closed")
	local count = #r.sent
	r.rt.productFinished(1, { kind = KINDS.Item, key = HALO }, true)
	r.rt.productFinished(1, nil, false)
	r.rt.passFinished(me, nil, false)
	r.rt.robuxLanded(7, HALO, nil)
	eq(#r.sent, count, "a bought product, a product or pass not ours, an absent buyer: no answer")
end)

test("refused requests: Limited and NotReady name only what the server knows", function()
	local r = rig()
	local me = fake(1)
	r.players = { me }
	r.rt.refused(me, ACTIONS.Buy, HAT, nil, R.Limited)
	eq(last(r).reason, R.Limited, "limited")
	eq(last(r).item, HAT, "a known item")
	r.rt.refused(me, ACTIONS.Gift, { 1 }, 2, R.NotReady)
	eq(last(r).item, nil, "a table item is not echoed")
	eq(last(r).reason, R.NotReady, "not ready")
	r.rt.refused(me, ACTIONS.BuyRobux, KINDS.Item, HALO, R.Limited)
	eq(last(r).kind, KINDS.Item, "a Robux kind")
	r.rt.refused(me, ACTIONS.BuyRobux, KINDS.Item, 5, R.Limited)
	eq(last(r).item, nil, "a number key is not echoed")
	r.rt.refused(me, N.GiftTargets, HALO, KINDS.Item, R.Limited)
	eq(last(r).item, HALO, "a GiftTargets item")
	local count = #r.sent
	r.rt.refused(me, "Equip", "HEAD", HAT, R.Limited)
	eq(#r.sent, count, "an action with no answer")
end)

test("disabled MOON gifts reject target and direct requests without looking up players", function()
	local function allowed(sessionOnly: boolean, rules: { [string]: any }): boolean
		return ProfileResultRules.canGiftMoon(sessionOnly, ProfileRules.settlementEnabled(rules))
	end
	local me = fake(1)
	local r = rig(allowed(false, {}))
	me.staff = true
	r.rt.giftTargets(me, HAT, nil)
	eq(last(r).reason, R.NotReady, "no targets")
	eq(last(r).targets, nil, "no disclosure")
	r.rt.giftTargets(me, HAT, {})
	eq(last(r).reason, R.Unknown, "invalid kind validated first")
	eq(r.rt.admitMoonGift(me, HAT, 2), false, "refused before debit")
	eq(last(r).action, ACTIONS.Gift, "gift result")
	eq(last(r).reason, R.NotReady, "unavailable")
	eq(allowed(true, {}), true, "no store")
	eq(allowed(false, { settlement = true, settlementLimit = 1 }), true, "enabled fixture")
	eq(rig(true).rt.admitMoonGift(me, HAT, 2), true, "available")
end)

test("GiftTargets: a MOON item leaves out the asker and owners", function()
	local r = rig()
	local me, a, b, c = fake(1), fake(2), fake(3, { [HAT] = true }), fake(4)
	c.ready = false
	r.players = { me, a, b, c }
	r.rt.giftTargets(me, HAT, nil)
	eq(last(r).status, S.Ok, "answered")
	eq(table.concat(last(r).targets :: { number }, ","), "2", "only the one without it")
	r.policy[2] = false
	r.rt.giftTargets(me, HAT, nil)
	eq(table.concat(last(r).targets :: { number }, ","), "2", "a MOON gift is not policy-gated")
end)

test("GiftTargets: a Robux item needs policy and the pass; owners and the refused are left out", function()
	local r = rig()
	local me, a, b, c = fake(1), fake(2), fake(3, { [HALO] = true }), fake(4)
	r.players = { me, a, b, c }
	r.rt.giftTargets(me, HALO, KINDS.Item)
	eq(last(r).reason, R.NoGiftPass, "no pass")
	eq(last(r).targets, nil, "no targets on a failure")
	r.pass[1] = true
	r.policy[4] = false
	r.rt.giftTargets(me, HALO, KINDS.Item)
	eq(table.concat(last(r).targets :: { number }, ","), "2", "the owner and the refused left out")
	r.rt.giftTargets(me, PACK, KINDS.Pack)
	eq(table.concat(last(r).targets :: { number }, ","), "2,3", "a pack has no owners")
	r.policy[1] = false
	r.rt.giftTargets(me, HALO, KINDS.Item)
	eq(last(r).reason, R.GiftOff, "the asker's policy")
end)

test("GiftTargets: wrong inputs fail without echoing them", function()
	local r = rig()
	local me = fake(1)
	r.players = { me }
	r.rt.giftTargets(me, 42, nil)
	eq(last(r).reason, R.Unknown, "a number key")
	eq(last(r).item, nil, "not echoed")
	r.rt.giftTargets(me, "Vip", KINDS.Pass)
	eq(last(r).reason, R.NotGiftable, "a pass")
	r.rt.giftTargets(me, HAT, {})
	eq(last(r).reason, R.Unknown, "a table kind")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
