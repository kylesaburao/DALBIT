--!strict
-- SHOP's and OWNED's rows, the pure part (brief 61 S4; items 108 and 123; the boards Shop, Owned, Inputs, Worst,
-- Tablet and the Phone* shop and owned boards): the items by slot as sections of cards, the slot index, the slot the
-- tab opens on, the grid's rows and an item as the pane shows it. Plain values, no Roblox API, so the offline test
-- (studio/player/tests/moon_shop.luau) drives it; MoonShopTab and MoonOwnedTab draw from it. `T` is Kit.MoonPanel (its
-- words and formats), S the Robux store's shape (MoonRules.Store).
--   MoonShopRules.shop(cat, view, T, S?, isNew) -> { Section }   SHOP's sections in the catalogue's slot order, each
--       slot's priced items (MOON, and the premium Robux items with S) as Cards; isNew(id) marks the month's new items
--   MoonShopRules.owned(cat, view, T, S?) -> { Section }   OWNED's: the items the player may use (owned, sold to STAFF,
--       the VIP set with the VIP pass held), a played slot's count reading PLAYED, NOT WORN
--   MoonShopRules.count(n, T) -> string        a slot's count ("7 ITEMS", "1 ITEM")
--   MoonShopRules.index(sections) -> (labels, pills)   the slot index's words in order and the slots with a NEW item
--   MoonShopRules.slotFor(sections, picked?, remembered?) -> number?   the section the tab opens on: the picked item's
--       slot, else the remembered slot (metric 12: the panel reopens where it was), else the first
--   MoonShopRules.keepPick(sections, index, picked?) -> string?   the pick that stands once slot `index` is chosen on a
--       phone's slot track (the grid holds that slot alone): `picked` while it is in that slot, else nil, so slotFor
--       opens on the slot chosen rather than the picked item's
--   MoonShopRules.lane(sections, columns, cardH, headH, spacer) -> { LaneRow }   the grid's rows top to bottom (a
--       `spacer` row, no heading or cards, before each heading after the first: the Shop board's 24 px); each section's
--       heading row (headH) then its cards `columns` across (cardH each row)
--   MoonShopRules.strip(D) -> (height, taken)   the compact slot strip's height (a TargetHeight track in its
--       TrackPadding and line) and the room the grid under it gives up (the strip and RowGap)
--   MoonShopRules.stripPills(D) -> (padX, gap)   the slot strip's Pills (PhoneShop; components.md "Pill"): each its
--       words' measured width (HudFontMetrics, the track's `widths`) with ChipPaddingX inside each side, never under
--       TargetHeight, TrackPadding apart, so neighbouring slot words stand 2 ChipPaddingX + TrackPadding apart
--   MoonShopRules.headingRow(rows, sectionIndex) -> number?   the lane row of a section's heading (the index's jump)
--   MoonShopRules.cardRow(rows, key) -> number?   the lane row holding item `key` (a shop request's scroll)
--   MoonShopRules.paneItem(card, look, spec, T, place) -> MoonPaneRules.PaneItem   a card as the pane shows it, with
--       its preview spec (MoonPreviewRules.spec): its line (MoonPaneRules.line: the catalogue's look, or the preview
--       kind's words), EQUIP's label by the preview kind
--       (a table item AT YOUR TABLE, else ON ME); place "Owned" drops the price row and the gift row
--   MoonShopRules.kinds(K, isGlow) -> MoonPreviewRules.Kinds   the preview's kinds from Kit (the dances, the emotes, the
--       finishes isGlow(finish) calls lit, PHOTO EXTRAS' pass)
-- Types: Card, Section, LaneRow, Place.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonShopRules. Mirror of studio/player/client/MoonShopRules.luau in
-- the project folder.
local MoonPaneRules = require("./MoonPaneRules")
local MoonPreviewRules = require("./MoonPreviewRules")
local MoonRules = require("./MoonRules")

export type Place = "Shop" | "Owned"

-- an item on a card (SHOP's grid, OWNED's): price is MOON or Robux by `robux` (nil: an OWNED card with no price);
-- mark OWNED or WORN; dim when it can't be bought (no product yet) and isn't owned; sale whether it can be bought now;
-- gift whether GIFT shows; needsPass a premium gift without the GIFT PASS; equip whether EQUIP applies; from the gift's
-- tag (OWNED)
export type Card = {
	key: string,
	name: string,
	slot: string,
	price: number?,
	robux: boolean,
	priceText: string?,
	mark: string?,
	owned: boolean,
	worn: boolean,
	isNew: boolean,
	dim: boolean,
	sale: boolean,
	gift: boolean,
	needsPass: boolean,
	equip: boolean,
	from: string?,
}
-- a slot: its word (the catalogue's slot), its count words, whether it holds a new item, its cards
export type Section = { slot: string, count: string, isNew: boolean, cards: { Card } }
-- a row of the grid lane: a section's heading, or a row of its cards
export type LaneRow = { height: number, section: number, heading: boolean, cards: { Card } }

local Place: { Shop: Place, Owned: Place } = table.freeze({ Shop = "Shop" :: Place, Owned = "Owned" :: Place })

local MoonShopRules = {}

MoonShopRules.Place = Place

function MoonShopRules.count(n: number, T: MoonRules.Words): string
	return string.format(if n == 1 then T.ItemFormat else T.ItemsFormat, n)
end

-- the premium item `item` as the store sells it, nil for any other
local function premiumOf(item: MoonRules.Item, S: MoonRules.Store?): { Robux: number, Id: number? }?
	if S == nil or item.price ~= nil or item.sale ~= S.sale.Robux then
		return nil
	end
	return S.items[item.id]
end

local function mark(owned: boolean, worn: boolean, T: MoonRules.Words): string?
	return if worn then T.Worn elseif owned then T.Owned else nil
end

-- a SHOP card: MOON items sold, giftable when the server allows it (NEEDS MOON shows when short); a premium item sold while it has a
-- product id, giftable with the player's gifting policy on and the GIFT PASS (or STAFF)
local function shopCard(
	item: MoonRules.Item,
	view: MoonRules.View,
	cat: MoonRules.Catalogue,
	T: MoonRules.Words,
	S: MoonRules.Store?,
	isNew: (id: string) -> boolean
): Card?
	local owned = view.owned[item.id] == true
	local worn = view.equipped[item.slot] == item.id
	local card: Card = {
		key = item.id,
		name = item.name,
		slot = item.slot,
		price = item.price,
		robux = false,
		priceText = nil,
		mark = mark(owned, worn, T),
		owned = owned,
		worn = worn,
		isNew = isNew(item.id),
		dim = false,
		sale = true,
		gift = view.canGiftMoon == true,
		needsPass = false,
		equip = not cat.played[item.slot] and (owned or view.staff),
		from = nil,
	}
	local premium = premiumOf(item, S)
	if item.price ~= nil then
		card.priceText = MoonRules.price(item.price, T)
		return card
	elseif premium == nil or S == nil then
		return nil
	end
	local onSale = premium.Id ~= nil
	local passOk = view.passes[S.giftPass] == true or view.staff
	card.price, card.robux, card.priceText = premium.Robux, true, MoonRules.robux(premium.Robux, T)
	card.sale, card.dim = onSale, not onSale and not owned
	card.gift = onSale and view.canGift and passOk
	card.needsPass = onSale and view.canGift and not passOk
	return card
end

-- sections from the catalogue's slots, each holding the cards `cardOf` makes for its items
local function sections(
	cat: MoonRules.Catalogue,
	cardOf: (item: MoonRules.Item) -> Card?,
	countOf: (slot: string, n: number) -> string
): { Section }
	local out: { Section } = {}
	for _, slot in cat.slots do
		local cards: { Card } = {}
		local fresh = false
		for _, item in cat.list do
			local c = if item.slot == slot then cardOf(item) else nil
			if c ~= nil then
				table.insert(cards, c)
				fresh = fresh or c.isNew
			end
		end
		if #cards > 0 then
			table.insert(out, { slot = slot, count = countOf(slot, #cards), isNew = fresh, cards = cards })
		end
	end
	return out
end

function MoonShopRules.shop(
	cat: MoonRules.Catalogue,
	view: MoonRules.View,
	T: MoonRules.Words,
	S: MoonRules.Store?,
	isNew: (id: string) -> boolean
): { Section }
	return sections(cat, function(item: MoonRules.Item): Card?
		return shopCard(item, view, cat, T, S, isNew)
	end, function(_slot: string, n: number): string
		return MoonShopRules.count(n, T)
	end)
end

-- whether the player may use a catalogue item: owned, sold to STAFF, or in the VIP set with the VIP pass held
local function usable(view: MoonRules.View, item: MoonRules.Item, S: MoonRules.Store?): boolean
	if MoonRules.usable(view, item.id, item.price ~= nil or item.sale ~= nil) then
		return true
	end
	return S ~= nil and item.sale == S.sale.Vip and view.passes[S.vipPass] == true
end

function MoonShopRules.owned(
	cat: MoonRules.Catalogue,
	view: MoonRules.View,
	T: MoonRules.Words,
	S: MoonRules.Store?
): { Section }
	return sections(cat, function(item: MoonRules.Item): Card?
		if not usable(view, item, S) then
			return nil
		end
		local worn = view.equipped[item.slot] == item.id
		local from = view.gifts[item.id]
		return {
			key = item.id,
			name = item.name,
			slot = item.slot,
			price = nil,
			robux = false,
			priceText = nil,
			mark = if worn then T.Worn else nil,
			owned = true,
			worn = worn,
			isNew = false,
			dim = false,
			sale = false,
			gift = false,
			needsPass = false,
			equip = not cat.played[item.slot],
			from = if from ~= nil then string.format(T.GiftFrom, from) else nil,
		}
	end, function(slot: string, n: number): string
		return if cat.played[slot] then T.PlayedNotWorn else MoonShopRules.count(n, T)
	end)
end

function MoonShopRules.index(list: { Section }): ({ string }, { [string]: boolean })
	local labels: { string } = {}
	local pills: { [string]: boolean } = {}
	for _, s in list do
		table.insert(labels, s.slot)
		if s.isNew then
			pills[s.slot] = true
		end
	end
	return labels, pills
end

function MoonShopRules.slotFor(list: { Section }, picked: string?, remembered: string?): number?
	local bySlot: number? = nil
	for i, s in list do
		for _, c in s.cards do
			if c.key == picked then
				return i
			end
		end
		if s.slot == remembered then
			bySlot = i
		end
	end
	if bySlot ~= nil then
		return bySlot
	end
	return if #list > 0 then 1 else nil
end

function MoonShopRules.keepPick(list: { Section }, index: number, picked: string?): string?
	local s = list[index]
	if s == nil or picked == nil then
		return nil
	end
	for _, c in s.cards do
		if c.key == picked then
			return picked
		end
	end
	return nil
end

function MoonShopRules.lane(
	list: { Section },
	columns: number,
	cardH: number,
	headH: number,
	spacer: number
): { LaneRow }
	local rows: { LaneRow } = {}
	for i, s in list do
		if i > 1 then
			table.insert(rows, { height = spacer, section = i, heading = false, cards = {} })
		end
		table.insert(rows, { height = headH, section = i, heading = true, cards = {} })
		local current: LaneRow? = nil
		for _, c in s.cards do
			if current == nil or #current.cards >= columns then
				local fresh: LaneRow = { height = cardH, section = i, heading = false, cards = {} }
				table.insert(rows, fresh)
				current = fresh
			end
			table.insert((current :: LaneRow).cards, c)
		end
	end
	return rows
end

export type StripDisplay = { TargetHeight: number, TrackPadding: number, RingWidth: number, RowGap: number }

function MoonShopRules.strip(D: StripDisplay): (number, number)
	local h = D.TargetHeight + 2 * (D.TrackPadding + D.RingWidth)
	return h, h + D.RowGap
end

export type PillDisplay = { ChipPaddingX: number, TrackPadding: number }

function MoonShopRules.stripPills(D: PillDisplay): (number, number)
	return D.ChipPaddingX, D.TrackPadding
end

function MoonShopRules.headingRow(rows: { LaneRow }, sectionIndex: number): number?
	for i, r in rows do
		if r.heading and r.section == sectionIndex then
			return i
		end
	end
	return nil
end

function MoonShopRules.cardRow(rows: { LaneRow }, key: string): number?
	for i, r in rows do
		for _, c in r.cards do
			if c.key == key then
				return i
			end
		end
	end
	return nil
end

function MoonShopRules.paneItem(
	card: Card,
	look: string?,
	spec: MoonPreviewRules.Spec?,
	T: MoonRules.Words,
	place: Place
): MoonPaneRules.PaneItem
	local kind: MoonPreviewRules.Kind? = if spec ~= nil then spec.kind else nil
	local inShop = place == Place.Shop
	return {
		key = card.key,
		kind = MoonPaneRules.Kind.Item,
		name = card.name,
		slot = card.slot,
		slotWord = card.slot,
		line = MoonPaneRules.line(look, kind, T),
		price = if inShop then card.price else nil,
		priceText = if inShop then card.priceText else nil,
		currency = if card.robux then MoonPaneRules.Currency.Robux else MoonPaneRules.Currency.Moon,
		owned = card.owned,
		worn = card.worn,
		saleable = card.sale,
		giftable = inShop and card.gift,
		needsPass = inShop and card.needsPass,
		equippable = card.equip,
		equipWord = if kind == MoonPreviewRules.Kind.TableItem then T.AtYourTable else T.OnMe,
		from = card.from,
		isNew = card.isNew,
		preview = spec,
	}
end

-- Kit as far as the preview's kinds read it
export type KindsKit = {
	ClubLife: { Anim: { [string]: number } },
	Profile: { Emotes: { [string]: number }, Finish: { [string]: any } },
	PhotoMode: { PassKey: string },
}

function MoonShopRules.kinds(K: KindsKit, isGlow: (finish: any) -> boolean): MoonPreviewRules.Kinds
	local glow: { [string]: boolean } = {}
	for name, finish in K.Profile.Finish do
		if isGlow(finish) then
			glow[name] = true
		end
	end
	return {
		dances = K.ClubLife.Anim,
		emotes = K.Profile.Emotes,
		glowFinishes = glow,
		photoPass = K.PhotoMode.PassKey,
	}
end

return table.freeze(MoonShopRules)
