--!strict
-- StoreRules: what the Robux store sells and how a purchase resolves, pure Luau on plain values (no Roblox API), read by
-- the server's Store and by clients (the shop panels, through Kit.Store). The values come in through `new` (Kit.Store), so
-- the offline tests drive it with their own.
--
--   StoreRules.new(cfg) -> Rules            cfg: Kit.Store. Asserts that no pass id and no product id is used twice
--   rules.entry(kind, key) -> Entry?        the Kit.Store entry of a kind (Kit.Store.Kinds) and key, nil when none
--   rules.available(kind, key) -> boolean   the entry exists and has an Id (an entry with no Id is unavailable)
--   rules.passOf(passId) -> string?         the pass key of a game pass id
--   rules.productOf(productId) -> Product?  what a developer product id sells: { kind = Pack | Moment | Item, key }
--   rules.passKeys() -> { string }          the passes in Kit.Store.PassOrder
--   rules.giftable(kind) -> boolean         premium items and MOON packs can be gifted
--   rules.moonForItem(key) -> number        the MOON a premium item is worth when it can't be granted: the MOON per Robux of
--                                           Kit.Store.MoonRate's pack times the item's Robux, rounded down
--   rules.resolveItem(buyerOwns, recipientOwns, gifted) -> Resolution
--       where a bought premium item goes: a gift whose recipient doesn't own it goes to the recipient as the item; one whose
--       recipient owns it goes to the buyer as the item; and when the buyer owns it too, to the buyer as MOON
-- Types: Entry, Product, Resolution (to: Buyer | Recipient, as: Item | Moon). Names: StoreRules.To, StoreRules.As.
-- Owner: the profile server's store. Values: Kit.Store. Offline test: tests/store_rules.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.StoreRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/StoreRules.luau.
local StoreRules = {}

export type Entry = { Name: string?, Robux: number, Description: string, Id: number?, Moon: number? }
export type Product = { kind: string, key: string }
export type Resolution = { to: string, as: string }
export type Rules = {
	To: { Buyer: string, Recipient: string },
	As: { Item: string, Moon: string },
	entry: (kind: string, key: string) -> Entry?,
	available: (kind: string, key: string) -> boolean,
	passOf: (passId: number) -> string?,
	productOf: (productId: number) -> Product?,
	passKeys: () -> { string },
	giftable: (kind: string) -> boolean,
	moonForItem: (key: string) -> number,
	resolveItem: (buyerOwns: boolean, recipientOwns: boolean, gifted: boolean) -> Resolution,
}

StoreRules.To = table.freeze({ Buyer = "Buyer", Recipient = "Recipient" })
StoreRules.As = table.freeze({ Item = "Item", Moon = "Moon" })

-- the Kit.Store group (a field of cfg) each kind lives in
local GROUP: { [string]: string } =
	table.freeze({ Pass = "Passes", Pack = "Packs", Moment = "Moments", Item = "Items" })

function StoreRules.new(cfg: any): Rules
	local kinds = cfg.Kinds
	local passes: { [number]: string } = {}
	local products: { [number]: Product } = {}
	for kind, groupName in GROUP do
		for key, entry in cfg[groupName] do
			local id = entry.Id
			if id ~= nil then
				local taken = if kind == kinds.Pass then passes[id] ~= nil else products[id] ~= nil
				assert(not taken, "StoreRules: id " .. tostring(id) .. " used twice (" .. key .. ")")
				if kind == kinds.Pass then
					passes[id] = key
				else
					products[id] = { kind = kind, key = key }
				end
			end
		end
	end

	local function entry(kind: string, key: string): Entry?
		local group = GROUP[kind]
		return if group ~= nil then cfg[group][key] else nil
	end

	local function moonForItem(key: string): number
		local rate = cfg.Packs[cfg.MoonRate]
		local item = cfg.Items[key]
		return math.floor(rate.Moon / rate.Robux * item.Robux)
	end

	return {
		To = StoreRules.To,
		As = StoreRules.As,
		entry = entry,
		available = function(kind: string, key: string): boolean
			local e = entry(kind, key)
			return e ~= nil and e.Id ~= nil
		end,
		passOf = function(passId: number): string?
			return passes[passId]
		end,
		productOf = function(productId: number): Product?
			return products[productId]
		end,
		passKeys = function(): { string }
			return table.clone(cfg.PassOrder)
		end,
		giftable = function(kind: string): boolean
			return kind == kinds.Item or kind == kinds.Pack
		end,
		moonForItem = moonForItem,
		resolveItem = function(buyerOwns: boolean, recipientOwns: boolean, gifted: boolean): Resolution
			if not gifted then
				return { to = StoreRules.To.Buyer, as = if buyerOwns then StoreRules.As.Moon else StoreRules.As.Item }
			end
			if not recipientOwns then
				return { to = StoreRules.To.Recipient, as = StoreRules.As.Item }
			end
			return { to = StoreRules.To.Buyer, as = if buyerOwns then StoreRules.As.Moon else StoreRules.As.Item }
		end,
	}
end

return table.freeze(StoreRules)
