--!strict
-- ProfileResultRuntime: the profile server's Result remote (ReplicatedStorage.DalbitProfile's ProfileResult, the
-- contract): it makes the remote and tells the requesting player how each MOON Buy, MOON Gift, BuyRobux and
-- GiftTargets request went, at the points the profile server and its store reach (ProfileResultRules decides the words).
--   MOON Buy: Ok, or Failed with the shop's reason (ProfileResultRules.shopReason).
--   MOON Gift: Left when the recipient isn't here; Failed with the shop's reason; Sent when it lands at once; Pending
--     when it is held for its payment's save (ProfileShop.gift's hold), then Sent when it is delivered, Left when the
--     recipient left first (the MOON came back), Failed RecipientOwns when the recipient came to own the item meanwhile
--     (the MOON came back), Failed Short when the stored balance refused the payment.
--   BuyRobux: Pending while Roblox's prompt is open, or the store's refusal (ProfileResultRules.storeAnswer); then Ok
--     when the receipt landed for the buyer (a pack, an item, MOON for an item owned, a moment) or the pass was bought,
--     Sent when a gift landed with its recipient, Failed Cancelled when the prompt was closed. A gift whose recipient
--     came to own the item answers Ok: the buyer has it (Store's grantGift).
--   Refused before it applies: a Buy, Gift, BuyRobux or GiftTargets the limiter held back (Limited) or sent before the
--     profile is ready (NotReady), Failed with that reason.
-- An answer names an item or kind only when the server knows it, never the client's raw value. An answer for a player
-- who isn't here is dropped quietly: nobody is waiting for it. A settled gift with no held record warns once.
--
--   ProfileResultRuntime.remote(folder, name) -> RemoteEvent   the remote made fresh (an old one destroyed), Parent last
--   ProfileResultRuntime.new(d) -> Runtime   d: Deps<P> (P the player type: Player on the server, a fake offline)
--   rt.moonBuy(player, item, ok, why)                   a MOON Buy applied (ok) or refused (why: ProfileShop.Why)
--   rt.moonGift(player, item, recipientId, gave, why, held, entry)   a MOON Gift: gave and why ProfileShop.gift's, held
--                                         whether it waits for the save, entry the recipient's entry (the held key)
--   rt.giftLeft(player, item, recipientId)             a MOON Gift whose recipient has no state here
--   rt.giftDelivered(entry), rt.giftRefunded(entry), rt.giftOwned(entry), rt.giftRefused(entry)   a held gift's end
--                                         (its recipient's entry): Sent, Left (the recipient left, the MOON came back),
--                                         Failed RecipientOwns (the MOON came back), Failed Short
--   rt.robuxAsked(player, kind, key, recipientId, ok, reason)   a BuyRobux: store.buy's answer
--   rt.robuxLanded(userId, item, buyer)                Store's notify of a landed item or MOON (buyer for a gift)
--   rt.momentLanded(userId, kind)                      a bought moment's receipt landed
--   rt.passFinished(player, passKey, purchased)        Roblox's pass prompt closed (passKey nil: not ours)
--   rt.productFinished(userId, product, purchased)     Roblox's product prompt closed (product nil: not ours)
--   rt.refused(player, action, a, b, reason)           a request refused before it applied (Limited, NotReady)
--   rt.admitMoonGift(player, item, recipient) -> boolean   refuses unavailable gifts before recipient lookup
--   rt.giftTargets(player, key, kind)                  answers GiftTargets
-- Types: Deps, Product, Runtime. Owner: the profile server (ServerScriptService.DalbitProfile.Profile wires it). Offline
-- test: tests/profile_result_rules.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileResultRuntime. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau.
local ProfileResult = require("../../ReplicatedStorage/DalbitProfile/ProfileResult")
local ProfileResultRules = require("./ProfileResultRules")

local ProfileResultRuntime = {}

local STATUS, REASON, NAMES = ProfileResult.Status, ProfileResult.Reason, ProfileResult.Names

export type Product = { kind: string, key: string }
export type Deps<P> = {
	canGiftMoon: boolean,
	actions: { Buy: string, Gift: string, BuyRobux: string },
	kinds: { [string]: string }, -- Kit.Store.Kinds
	fire: (player: P, payload: ProfileResult.Payload) -> (),
	playerOf: (userId: number) -> P?,
	userIdOf: (player: P) -> number,
	players: () -> { P },
	ready: (player: P) -> boolean, -- a MOON gift could go to them: their profile's state is ready and not leaving
	robuxLive: (userId: number) -> boolean, -- a Robux gift could go to them: the store's live
	owns: (player: P, key: string) -> boolean, -- their own (non-STAFF) view owns the item
	isStaff: (player: P) -> boolean,
	items: { [string]: { price: number? } }, -- the catalogue's items by id (ProfileRules' R.items)
	rules: { entry: (kind: string, key: string) -> any, giftable: (kind: string) -> boolean }, -- StoreRules'
	store: { -- the server's Store
		mayGift: (buyerId: number, recipientId: number) -> boolean,
		holds: (userId: number, key: string) -> boolean,
	},
	giftPass: string, -- Kit.Store.GiftPass
	say: (reason: string, message: string) -> (),
}
export type Runtime<P> = {
	admitMoonGift: (player: P, item: string, recipient: number) -> boolean,
	moonBuy: (player: P, item: string, ok: boolean, why: unknown) -> (),
	moonGift: (
		player: P,
		item: string,
		recipientId: number,
		gave: boolean,
		why: unknown,
		held: boolean,
		entry: unknown
	) -> (),
	giftLeft: (player: P, item: string, recipientId: number) -> (),
	giftDelivered: (entry: unknown) -> (),
	giftRefunded: (entry: unknown) -> (),
	giftOwned: (entry: unknown) -> (),
	giftRefused: (entry: unknown) -> (),
	robuxAsked: (player: P, kind: string, key: string, recipientId: number?, ok: boolean, reason: string?) -> (),
	robuxLanded: (userId: number, item: string?, buyer: number?) -> (),
	momentLanded: (userId: number, kind: string) -> (),
	passFinished: (player: P, passKey: string?, purchased: boolean) -> (),
	productFinished: (userId: number, product: Product?, purchased: boolean) -> (),
	refused: (player: P, action: string, a: unknown, b: unknown, reason: string) -> (),
	giftTargets: (player: P, key: unknown, kind: unknown) -> (),
}

function ProfileResultRuntime.remote(folder: Instance, name: string): RemoteEvent
	local old = folder:FindFirstChild(name)
	if old ~= nil then
		old:Destroy()
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

type Held = { giver: number, recipient: number, item: string }
local WEAK_KEYS = table.freeze({ __mode = "k" })

function ProfileResultRuntime.new<P>(d: Deps<P>): Runtime<P>
	local A, KINDS = d.actions, d.kinds
	-- the held MOON gifts by the recipient's entry (ProfileShop.gift's), weak so a gift its session drops goes too
	local held: { [unknown]: Held } = {}
	setmetatable(held, WEAK_KEYS)
	local function known(key: string): boolean
		return d.items[key] ~= nil
	end
	local function priced(key: string): boolean
		return d.items[key] ~= nil and d.items[key].price ~= nil
	end
	local function storeEntry(kind: string, key: string): boolean
		return d.rules.entry(kind, key) ~= nil
	end

	local function send(player: P, p: ProfileResult.Payload)
		d.fire(player, ProfileResult.payload(p))
	end
	local function toUser(userId: number, p: ProfileResult.Payload)
		local player = d.playerOf(userId)
		if player ~= nil then
			send(player, p)
		end
	end
	local function query(): ProfileResultRules.QueryDeps
		return { kinds = KINDS, moonItem = priced, storeEntry = storeEntry, giftable = d.rules.giftable }
	end
	-- a Robux kind and key the store sells
	local function sold(kind: unknown, key: unknown): boolean
		return type(kind) == "string" and type(key) == "string" and KINDS[kind] == kind and storeEntry(kind, key)
	end

	local function moonGift(
		player: P,
		item: string,
		to: number,
		gave: boolean,
		why: unknown,
		isHeld: boolean,
		e: unknown
	)
		local p: ProfileResult.Payload = { action = A.Gift, status = STATUS.Sent, item = item, recipient = to }
		if not gave then
			p.status, p.reason = STATUS.Failed, ProfileResultRules.shopReason(why, true)
			p.item = if known(item) then item else nil
		elseif isHeld and e ~= nil then
			held[e] = { giver = d.userIdOf(player), recipient = to, item = item }
			p.status = STATUS.Pending
		end
		send(player, p)
	end

	local function settle(entry: unknown, status: string, reason: string?)
		local h = if entry ~= nil then held[entry] else nil
		if h == nil then
			d.say("settled", "ProfileResultRuntime: a held gift settled with no record: its giver is not told")
			return
		end
		held[entry] = nil
		toUser(h.giver, { action = A.Gift, status = status, item = h.item, recipient = h.recipient, reason = reason })
	end

	local function robuxAsked(player: P, kind: string, key: string, to: number?, ok: boolean, reason: string?)
		local p: ProfileResult.Payload = { action = A.BuyRobux, status = STATUS.Pending, recipient = to }
		if sold(kind, key) then
			p.kind, p.item = kind, key
		end
		if not ok then
			p.status, p.reason = ProfileResultRules.storeAnswer(reason)
		end
		send(player, p)
	end

	local function robuxLanded(userId: number, item: string?, buyer: number?)
		if item == nil then
			return
		end
		local kind = if storeEntry(KINDS.Pack, item) then KINDS.Pack else KINDS.Item
		if buyer ~= nil then
			toUser(buyer, { action = A.BuyRobux, status = STATUS.Sent, kind = kind, item = item, recipient = userId })
		else
			toUser(userId, { action = A.BuyRobux, status = STATUS.Ok, kind = kind, item = item })
		end
	end

	local function refused(player: P, action: string, a: unknown, b: unknown, reason: string)
		local p: ProfileResult.Payload = { action = action, status = STATUS.Failed, reason = reason }
		if action == A.Buy or action == A.Gift then
			p.item = if type(a) == "string" and known(a) then a else nil
		elseif action == A.BuyRobux then
			if type(a) == "string" and type(b) == "string" and sold(a, b) then
				p.kind, p.item = a, b
			end
		elseif action == NAMES.GiftTargets then
			local q = ProfileResultRules.giftQuery(a, b, query())
			if q ~= nil then
				p.item, p.kind = q.key, q.kind
			end
		else
			return -- an action with no answer (Equip, Hold, FreeMoment, UnlockRole)
		end
		send(player, p)
	end

	local function candidates(askerId: number, key: string, kind: string?): { ProfileResultRules.Candidate }
		local out: { ProfileResultRules.Candidate } = {}
		local robux = kind ~= nil
		for _, other in d.players() do
			local id = d.userIdOf(other)
			table.insert(out, {
				userId = id,
				ready = if robux then d.robuxLive(id) else d.ready(other),
				owns = kind ~= KINDS.Pack and d.owns(other, key),
				allowed = not robux or d.store.mayGift(askerId, id),
			})
		end
		return out
	end

	local function giftTargets(player: P, key: unknown, kind: unknown)
		local q, why = ProfileResultRules.giftQuery(key, kind, query())
		local p: ProfileResult.Payload = { action = NAMES.GiftTargets, status = STATUS.Failed, reason = why }
		if q ~= nil then
			local askerId = d.userIdOf(player)
			p.item, p.kind = q.key, q.kind
			if q.kind ~= nil then
				p.reason = ProfileResultRules.robuxGate({
					isItem = q.kind == KINDS.Item,
					mayGift = d.store.mayGift(askerId, askerId),
					hasPass = d.store.holds(askerId, d.giftPass),
					isStaff = d.isStaff(player),
				})
			elseif not d.canGiftMoon then
				p.reason = REASON.NotReady
			end
			if p.reason == nil then
				p.status = STATUS.Ok
				p.targets = ProfileResultRules.giftTargets(askerId, candidates(askerId, q.key, q.kind))
			end
		end
		send(player, p)
	end

	return {
		moonBuy = function(player: P, item: string, ok: boolean, why: unknown)
			local p: ProfileResult.Payload = { action = A.Buy, status = STATUS.Ok, item = item }
			if not ok then
				p.status, p.reason = STATUS.Failed, ProfileResultRules.shopReason(why, false)
				p.item = if known(item) then item else nil
			end
			send(player, p)
		end,
		admitMoonGift = function(player: P, item: string, recipient: number): boolean
			if not d.canGiftMoon then
				refused(player, A.Gift, item, recipient, REASON.NotReady)
				return false
			end
			return true
		end,
		moonGift = moonGift,
		giftLeft = function(player: P, item: string, to: number)
			local named = if known(item) then item else nil
			send(player, { action = A.Gift, status = STATUS.Left, item = named, recipient = to })
		end,
		giftDelivered = function(entry: unknown)
			settle(entry, STATUS.Sent, nil)
		end,
		giftRefunded = function(entry: unknown)
			settle(entry, STATUS.Left, nil)
		end,
		giftOwned = function(entry: unknown)
			settle(entry, STATUS.Failed, REASON.RecipientOwns)
		end,
		giftRefused = function(entry: unknown)
			settle(entry, STATUS.Failed, REASON.Short)
		end,
		robuxAsked = robuxAsked,
		robuxLanded = robuxLanded,
		momentLanded = function(userId: number, kind: string)
			toUser(userId, { action = A.BuyRobux, status = STATUS.Ok, kind = KINDS.Moment, item = kind })
		end,
		passFinished = function(player: P, passKey: string?, purchased: boolean)
			if passKey == nil then
				return -- not a pass of ours: no request of ours is waiting on it
			end
			local p: ProfileResult.Payload =
				{ action = A.BuyRobux, status = STATUS.Ok, kind = KINDS.Pass, item = passKey }
			if not purchased then
				p.status, p.reason = STATUS.Failed, REASON.Cancelled
			end
			send(player, p)
		end,
		productFinished = function(userId: number, product: Product?, purchased: boolean)
			if purchased or product == nil then
				return -- a bought product answers when its receipt lands (robuxLanded, momentLanded)
			end
			local p: ProfileResult.Payload =
				{ action = A.BuyRobux, status = STATUS.Failed, kind = product.kind, item = product.key }
			p.reason = REASON.Cancelled
			toUser(userId, p)
		end,
		refused = refused,
		giftTargets = giftTargets,
	}
end

return table.freeze(ProfileResultRuntime)
