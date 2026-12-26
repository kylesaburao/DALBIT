--!strict
-- ProfileResultRules: what the profile server answers on the Result remote (ReplicatedStorage.DalbitProfile's
-- ProfileResult, the contract), as pure rules on values passed in: a refusal's reason from the shop's or the store's,
-- the GiftTargets request's checks, and who a gift can go to (brief 61 item 123: never an owner of the item). No Roblox
-- API, so the offline tests drive it; the profile server's ProfileResultRuntime sends what it decides.
--
--   ProfileResultRules.canGiftMoon(sessionOnly, settlementEnabled) -> boolean   the server accepts MOON item gifts
--   ProfileResultRules.shopReason(why, gift) -> string   a refused MOON Buy (gift false) or Gift (gift true): the
--                         ProfileShop.Why it gave as a ProfileResult.Reason. A gift's Owned is the recipient's
--                         (RecipientOwns); anything unknown is Unknown
--   ProfileResultRules.storeAnswer(reason) -> (status, reason?)   a BuyRobux the store didn't prompt: its Store.Reason as
--                         Failed with a ProfileResult.Reason, or Left (no reason) when the recipient isn't here
--   ProfileResultRules.giftQuery(key, kind, q) -> (Query?, reason?)   a GiftTargets request's arguments checked: key a
--                         string, kind nil (a MOON item: q.moonItem(key)) or one of q.kinds (Kit.Store.Kinds) that
--                         q.giftable(kind) allows with an entry (q.storeEntry(kind, key)). Unknown for a bad key or
--                         kind, NotGiftable for a kind that can't be gifted
--   ProfileResultRules.robuxGate(g) -> reason?   whether the asker may gift for Robux at all: GiftOff when their own
--                         policy refuses, NoGiftPass for a premium item without the GIFT PASS and not STAFF; nil when
--                         they may (Store.canPrompt's checks, before any recipient)
--   ProfileResultRules.giftTargets(askerId, candidates) -> { number }   the candidates' UserIds a gift can go to, in their
--                         order: never the asker, only a ready one, never one that owns the item, never one the
--                         policy refuses (allowed false)
-- Types: Query, Gate, Candidate. Owner: the profile server. Offline test: tests/profile_result_rules.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileResultRules. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileResultRules.luau.
local ProfileResult = require("../../ReplicatedStorage/DalbitProfile/ProfileResult")
local ProfileShop = require("../../ReplicatedStorage/DalbitProfile/ProfileShop")
local Store = require("./Store")

local ProfileResultRules = {}

function ProfileResultRules.canGiftMoon(sessionOnly: boolean, settlementEnabled: boolean): boolean
	return sessionOnly or settlementEnabled
end

local REASON = ProfileResult.Reason
local STATUS = ProfileResult.Status
local WHY = ProfileShop.Why
local STORE = Store.Reason

export type Query = { key: string, kind: string? }
export type QueryDeps = {
	kinds: { [string]: string },
	moonItem: (key: string) -> boolean,
	storeEntry: (kind: string, key: string) -> boolean,
	giftable: (kind: string) -> boolean,
}
export type Gate = { isItem: boolean, mayGift: boolean, hasPass: boolean, isStaff: boolean }
export type Candidate = { userId: number, ready: boolean, owns: boolean, allowed: boolean }

-- ProfileShop.Why to ProfileResult.Reason
local FROM_SHOP: { [string]: string } = table.freeze({
	[WHY.Item] = REASON.Unknown,
	[WHY.Sale] = REASON.NotSold,
	[WHY.Earned] = REASON.NotSold,
	[WHY.Owned] = REASON.Owned,
	[WHY.Balance] = REASON.Short,
	[WHY.Self] = REASON.Self,
})

-- Store.Reason to ProfileResult.Reason (NoRecipient is the Left status, below)
local FROM_STORE: { [string]: string } = table.freeze({
	[STORE.Unknown] = REASON.Unknown,
	[STORE.Unavailable] = REASON.NotSold,
	[STORE.NoSession] = REASON.NotReady,
	[STORE.BuyOff] = REASON.BuyOff,
	[STORE.Owned] = REASON.Owned,
	[STORE.NotGiftable] = REASON.NotGiftable,
	[STORE.Self] = REASON.Self,
	[STORE.NoGiftPass] = REASON.NoGiftPass,
	[STORE.GiftOff] = REASON.GiftOff,
	[STORE.RecipientOwns] = REASON.RecipientOwns,
	[STORE.Saving] = REASON.NotSaving,
	[STORE.Moment] = REASON.MomentFull,
})

function ProfileResultRules.shopReason(why: unknown, gift: boolean): string
	if gift and why == WHY.Owned then
		return REASON.RecipientOwns
	end
	local reason = if type(why) == "string" then FROM_SHOP[why] else nil
	return if reason ~= nil then reason else REASON.Unknown
end

function ProfileResultRules.storeAnswer(reason: string?): (string, string?)
	if reason == STORE.NoRecipient then
		return STATUS.Left, nil
	end
	local mapped = if reason ~= nil then FROM_STORE[reason] else nil
	return STATUS.Failed, if mapped ~= nil then mapped else REASON.Unknown
end

function ProfileResultRules.giftQuery(key: unknown, kind: unknown, q: QueryDeps): (Query?, string?)
	if type(key) ~= "string" then
		return nil, REASON.Unknown
	end
	if kind == nil then
		if not q.moonItem(key) then
			return nil, REASON.Unknown
		end
		return { key = key, kind = nil }, nil
	end
	if type(kind) ~= "string" or q.kinds[kind] ~= kind then
		return nil, REASON.Unknown
	end
	if not q.giftable(kind) then
		return nil, REASON.NotGiftable
	end
	if not q.storeEntry(kind, key) then
		return nil, REASON.Unknown
	end
	return { key = key, kind = kind }, nil
end

function ProfileResultRules.robuxGate(g: Gate): string?
	if not g.mayGift then
		return REASON.GiftOff
	end
	if g.isItem and not (g.hasPass or g.isStaff) then
		return REASON.NoGiftPass
	end
	return nil
end

function ProfileResultRules.giftTargets(askerId: number, candidates: { Candidate }): { number }
	local out = {}
	for _, c in candidates do
		if c.userId ~= askerId and c.ready and not c.owns and c.allowed then
			table.insert(out, c.userId)
		end
	end
	return out
end

return table.freeze(ProfileResultRules)
