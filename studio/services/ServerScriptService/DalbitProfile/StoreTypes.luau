--!strict
-- StoreTypes: the types the Robux store's modules share (Store, StoreSaves, StorePolicy, StorePasses): the ports the
-- profile server and Roblox's services pass in. A port is a table of functions, never a service, so the store loads
-- under plain luau and the offline tests drive it with fakes (the way StoreRetry takes closures). No values here.
--
--   Live       a player in this server whose profile is loaded (ready, load succeeded, not leaving): { session, view }
--              session: the ProfileRules session; view(): the profile as it is now (ProfileRules.view, STAFF aside)
--   Sessions   the profile server's side: live(userId) -> Live?, player(userId) -> any (the Player, nil if none),
--              flush(userId) -> boolean (save that player's ledger now and wait: true when it landed), changed(userId)
--              (save due and State published), notify(userId, event) (the toasts), isStaff(userId) -> boolean,
--              nameOf(userId) -> the display name or nil, userId(player) -> the player's UserId
--   Data       the DataStore: get(key) -> any, update(key, transform) -> any; both throw on failure
--   Market     MarketplaceService: userOwnsPass(userId, passId) -> boolean, promptProduct(player, productId),
--              promptPass(player, passId), onPassFinished(cb(player, passId, purchased)) and onProductFinished(cb(userId,
--              productId, purchased)) each returning a disconnect function, setReceiptHandler(cb(info) -> decision)
--   Receipt    the receipt info Roblox passes: { PurchaseId, PlayerId, ProductId }
--   Decision   the two answers to a receipt: { Granted, NotProcessedYet } (ProductPurchaseDecision's values)
--   Event      what notify is told: { receiptId (ledger identity of PurchaseId), kind = Item | Moon, item = id? (the premium item, or the pack's key), from = giver's
--              name?, buyer = the gift buyer's UserId?, moon = number? }
-- Owner: the profile server's store. Offline test: none (types only).
-- ModuleScript at ServerScriptService.DalbitProfile.StoreTypes. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/StoreTypes.luau.
local StoreTypes = {}

export type Live = { session: any, view: () -> any }
export type Event = { receiptId: string, kind: string, item: string?, from: string?, buyer: number?, moon: number? }
export type Sessions = {
	live: (userId: number) -> Live?,
	player: (userId: number) -> any,
	flush: (userId: number) -> boolean,
	changed: (userId: number) -> (),
	notify: (userId: number, event: Event) -> (),
	isStaff: (userId: number) -> boolean,
	nameOf: (userId: number) -> string?,
	userId: (player: any) -> number,
}
export type Data = {
	get: (key: string) -> any,
	update: (key: string, transform: (old: any) -> any) -> any,
}
export type Receipt = { PurchaseId: string, PlayerId: number, ProductId: number }
export type Decision = { Granted: any, NotProcessedYet: any }
export type Market = {
	userOwnsPass: (userId: number, passId: number) -> boolean,
	promptProduct: (player: any, productId: number) -> (),
	promptPass: (player: any, passId: number) -> (),
	onPassFinished: (cb: (player: any, passId: number, purchased: boolean) -> ()) -> () -> (),
	onProductFinished: (cb: (userId: number, productId: number, purchased: boolean) -> ()) -> () -> (),
	setReceiptHandler: (cb: (info: Receipt) -> any) -> (),
}

return table.freeze(StoreTypes)
