--!strict
-- The MOON panel's STORE tab, the pure part (brief 61 items 15 and 126, S5; the boards Store, StoreToday, PhoneStore
-- and States C, E, L, M and O): what MOONLIGHT sells for Robux as icon tiles in three groups, the tile lane's rows and
-- a tile as the item pane shows it. Plain values, no Roblox API, so the offline test
-- (studio/player/tests/moon_store.luau) drives it and MoonStoreTab draws from it. `T` is Kit.MoonPanel (words and
-- formats, read by name) and `S` the store's values (Kit.Store: Passes, Packs, Moments, Kinds, the orders).
--   MoonStoreRules.sections(view, S, T, order, inEclipse) -> Sections
--       order: { packs, moments, eclipse } key lists (orderOf Kit.Store); inEclipse: the player is in ECLIPSE (a client
--       hint: the server checks)
--       passes: a Tile per Kit.Store.PassOrder pass, marked OWNED while held (no BUY then)
--       packs: a Tile per pack, marked with its bonus (StoreBonusFormat of StoreBonus_<key>); GIFT with view.canGift
--       moments: a Tile per moment; while the server's queue is full its mark is FULL, and a moment in order.eclipse
--         reads ECLIPSE ONLY outside ECLIPSE: either status stands in for the price on the tile (the pane shows it) and
--         the moment can't be bought from the tile's pane
--       now: the name of the moment on show (State's moments.now is its kind), nil with none; next: the queued
--         moments as "NAME BUYER" (StoreMomentFormat); free: the VIP's daily confetti while unused (FREE when the
--         player is in ECLIPSE and the queue has room, else its status); offSale: no product has an id yet (StoreToday)
--   MoonStoreRules.groups(s, T) -> { Group }   PASSES (tag YOURS FOR GOOD), MOON PACKS (FOR YOU OR SOMEONE HERE) and
--       MOMENTS (NOW and the moment on show at the right while one is)
--   MoonStoreRules.lane(s, groups, columns, H) -> { LaneRow }   the tile lane's rows top to bottom: the off-sale notice
--       (offSale), each group's heading then its tiles `columns` across; after MOMENTS' tiles the free row (free) and,
--       while any moment waits, the queue (NEXT, then a line per waiting moment)
--   MoonStoreRules.tileRow(rows, key) -> number?   the lane row holding tile `key` (a STORE hand-off's scroll)
--   MoonStoreRules.find(s, key?) -> Tile?   the tile `key` in any group (nil: none)
--   MoonStoreRules.targetKey(target, S) -> string   the tile a STORE hand-off opens on (MoonPaneRules.Store): GET MOON
--       the first pack, VIEW PASS the GIFT PASS
--   MoonStoreRules.source(kind) -> MoonPreviewRules.Source   the preview source of a tile's kind
--   MoonStoreRules.paneItem(tile, T, spec, extras) -> MoonPaneRules.PaneItem   a tile as the pane shows it: its kind's
--       word as the tag, its Line, its R$ price (none once a pass is held), BUY a Robux spend, GIFT on a pack
--   MoonStoreRules.extras(tile, s, set, vipPass) -> Extras   the pane's STORE extras (plan section 5.5): the VIP set's
--       slot words (`set`, vipSet's) on the VIP pass (Kit.Store.VipPass), the queue and the free row on a moment
--   MoonStoreRules.vipSet(cat, vipSale) -> { string }   the VIP set's slots, in the catalogue's slot order
--   MoonStoreRules.shopStore(store, sale) -> MoonRules.Store   what SHOP and OWNED read of the store: store Kit.Store,
--       sale Catalogue.Sale
--   MoonStoreRules.orderOf(store) -> Order    Kit.Store's PackOrder, MomentOrder and EclipseMoments
-- Types: Tile, Free, Sections, Group, RowKind, LaneRow, Heights, Extras, Order, Entry, Config.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStoreRules. Mirror of studio/player/client/MoonStoreRules.luau in
-- the project folder.
local MoonPaneRules = require("./MoonPaneRules")
local MoonPreviewRules = require("./MoonPreviewRules")
local MoonRules = require("./MoonRules")

local MoonStoreRules = {}

-- a thing STORE sells, as its tile shows it: chip its R$ price; price the tile's price words (nil while a status stands
-- in for it); mark at the tile's right (OWNED, a pack's bonus, FULL, ECLIPSE ONLY); dim: no product id yet; sale: it
-- can be bought now; gift: GIFT shows (a pack on sale and the player's policy lets them gift)
export type Tile = {
	kind: MoonPaneRules.Kind,
	key: string,
	name: string,
	line: string,
	robux: number,
	chip: string,
	price: string?,
	mark: string?,
	dim: boolean,
	owned: boolean,
	sale: boolean,
	gift: boolean,
}
-- the VIP's daily confetti while unused: ready (FREE) or the status that stands in for FREE
export type Free = { ready: boolean, status: string? }
export type Sections = {
	passes: { Tile },
	packs: { Tile },
	moments: { Tile },
	now: string?,
	next: { string },
	free: Free?,
	offSale: boolean,
}
export type Group = { heading: string, tag: string?, now: string?, tiles: { Tile } }
export type RowKind = "Notice" | "Heading" | "Tiles" | "Free" | "Next" | "Queued"
-- a row of the tile lane: its kind, height, group (Heading, Tiles), tiles (Tiles) and words (Queued)
export type LaneRow = { kind: RowKind, height: number, group: number?, tiles: { Tile }, words: string? }
-- the lane rows' heights, reference px: a line of words, a tile, the free row (a button's)
export type Heights = { line: number, tile: number, free: number }
-- the pane's STORE extras: the VIP set's slot words, and a moment's queue and free row
export type Extras = { set: { string }?, now: string?, next: { string }?, free: Free? }
-- an entry of Kit.Store's Passes, Packs or Moments, and Kit.Store as far as the STORE tab reads it
export type Entry = { Name: string, Robux: number, Line: string, Id: number? }
export type Config = {
	Kinds: { Pass: string, Pack: string, Moment: string, Item: string },
	PassOrder: { string },
	PackOrder: { string },
	MomentOrder: { string },
	EclipseMoments: { string },
	VipPass: string,
	GiftPass: string,
	Passes: { [string]: Entry },
	Packs: { [string]: Entry },
	Moments: { [string]: Entry },
	Items: { [string]: { Robux: number, Id: number? } },
}
export type Order = { packs: { string }, moments: { string }, eclipse: { string } }

local RowKind: {
	Notice: RowKind,
	Heading: RowKind,
	Tiles: RowKind,
	Free: RowKind,
	Next: RowKind,
	Queued: RowKind,
} =
	table.freeze({
		Notice = "Notice" :: RowKind,
		Heading = "Heading" :: RowKind,
		Tiles = "Tiles" :: RowKind,
		Free = "Free" :: RowKind,
		Next = "Next" :: RowKind,
		Queued = "Queued" :: RowKind,
	})
MoonStoreRules.RowKind = RowKind

local KIND = MoonPaneRules.Kind
local SOURCE = MoonPreviewRules.Source
-- the Kit.MoonPanel key prefix of a pack's bonus MOON (StoreBonus_<pack key>)
local BONUS_KEY = "StoreBonus_"

local function has(list: { string }, key: string): boolean
	return table.find(list, key) ~= nil
end

local function tile(kind: MoonPaneRules.Kind, key: string, entry: Entry, T: MoonRules.Words): Tile
	local chip = MoonRules.robux(entry.Robux, T)
	return {
		kind = kind,
		key = key,
		name = entry.Name,
		line = entry.Line,
		robux = entry.Robux,
		chip = chip,
		price = chip,
		mark = nil,
		dim = entry.Id == nil,
		owned = false,
		sale = entry.Id ~= nil,
		gift = false,
	}
end

local function passTiles(view: MoonRules.View, S: Config, T: MoonRules.Words): { Tile }
	local tiles: { Tile } = {}
	for _, key in S.PassOrder do
		local t = tile(KIND.Pass, key, S.Passes[key], T)
		if view.passes[key] == true then
			t.owned, t.sale, t.mark = true, false, T.Owned
		end
		table.insert(tiles, t)
	end
	return tiles
end

local function packTiles(view: MoonRules.View, S: Config, T: MoonRules.Words, keys: { string }): { Tile }
	local tiles: { Tile } = {}
	for _, key in keys do
		local t = tile(KIND.Pack, key, S.Packs[key], T)
		local bonus = T[BONUS_KEY .. key]
		if type(bonus) == "number" then
			t.mark = string.format(T.StoreBonusFormat, MoonRules.number(bonus, T.Thousands))
		end
		t.gift = t.sale and view.canGift
		table.insert(tiles, t)
	end
	return tiles
end

-- a moment's status: FULL while the queue is full, ECLIPSE ONLY for an ECLIPSE moment outside it, else nil
local function momentStatus(view: MoonRules.View, T: MoonRules.Words, eclipseOnly: boolean, inEclipse: boolean): string?
	if view.moments.full then
		return T.StoreFull
	elseif eclipseOnly and not inEclipse then
		return T.StoreEclipseOnly
	end
	return nil
end

local function momentTiles(
	view: MoonRules.View,
	S: Config,
	T: MoonRules.Words,
	order: Order,
	inEclipse: boolean
): { Tile }
	local tiles: { Tile } = {}
	for _, key in order.moments do
		local t = tile(KIND.Moment, key, S.Moments[key], T)
		local status = momentStatus(view, T, has(order.eclipse, key), inEclipse)
		if status ~= nil and not t.dim then
			t.mark, t.price, t.sale = status, nil, false
		end
		table.insert(tiles, t)
	end
	return tiles
end

local function nextLines(view: MoonRules.View, S: Config, T: MoonRules.Words): { string }
	local lines: { string } = {}
	for _, m in view.moments.next do
		local entry = S.Moments[m.kind]
		local name = if entry ~= nil then entry.Name else m.kind
		table.insert(lines, string.format(T.StoreMomentFormat, name, m.name))
	end
	return lines
end

-- the VIP's free confetti of the day: nil when used (or no ECLIPSE moment is sold)
local function freeOf(view: MoonRules.View, T: MoonRules.Words, order: Order, inEclipse: boolean): Free?
	if not view.moments.freeConfetti or #order.eclipse == 0 then
		return nil
	end
	local status = momentStatus(view, T, true, inEclipse)
	return { ready = status == nil, status = status }
end

local function allDim(lists: { { Tile } }): boolean
	for _, list in lists do
		for _, t in list do
			if not t.dim then
				return false
			end
		end
	end
	return true
end

function MoonStoreRules.sections(
	view: MoonRules.View,
	S: Config,
	T: MoonRules.Words,
	order: Order,
	inEclipse: boolean
): Sections
	local kind = view.moments.now
	local entry = if kind ~= nil then S.Moments[kind] else nil
	local passes = passTiles(view, S, T)
	local packs = packTiles(view, S, T, order.packs)
	local moments = momentTiles(view, S, T, order, inEclipse)
	return {
		passes = passes,
		packs = packs,
		moments = moments,
		now = if entry ~= nil then entry.Name else kind, -- State's now is the moment's kind (a Kit.Store.Moments key)
		next = nextLines(view, S, T),
		free = freeOf(view, T, order, inEclipse),
		offSale = allDim({ passes, packs, moments }),
	}
end

function MoonStoreRules.groups(s: Sections, T: MoonRules.Words): { Group }
	return {
		{ heading = T.StoreHeadingPasses, tag = T.StoreTagPasses, now = nil, tiles = s.passes },
		{ heading = T.StoreHeadingPacks, tag = T.StoreTagPacks, now = nil, tiles = s.packs },
		{
			heading = T.StoreHeadingMoments,
			tag = if s.now ~= nil then T.StoreNow else nil,
			now = s.now,
			tiles = s.moments,
		},
	}
end

local function laneRow(kind: RowKind, height: number, group: number?, words: string?): LaneRow
	return { kind = kind, height = height, group = group, tiles = {}, words = words }
end

-- the rows after MOMENTS' tiles: the free row, then NEXT and a line per waiting moment while any waits
local function queueRows(rows: { LaneRow }, s: Sections, H: Heights)
	if s.free ~= nil then
		table.insert(rows, laneRow(RowKind.Free, H.free))
	end
	if #s.next == 0 then
		return
	end
	table.insert(rows, laneRow(RowKind.Next, H.line))
	for _, words in s.next do
		table.insert(rows, laneRow(RowKind.Queued, H.line, nil, words))
	end
end

function MoonStoreRules.lane(s: Sections, groups: { Group }, columns: number, H: Heights): { LaneRow }
	local rows: { LaneRow } = {}
	if s.offSale then
		table.insert(rows, laneRow(RowKind.Notice, H.line))
	end
	for i, g in groups do
		table.insert(rows, laneRow(RowKind.Heading, H.line, i))
		local current: LaneRow? = nil
		for _, t in g.tiles do
			if current == nil or #current.tiles >= columns then
				local fresh = laneRow(RowKind.Tiles, H.tile, i)
				table.insert(rows, fresh)
				current = fresh
			end
			table.insert((current :: LaneRow).tiles, t)
		end
		if g.tiles == s.moments then
			queueRows(rows, s, H)
		end
	end
	return rows
end

function MoonStoreRules.tileRow(rows: { LaneRow }, key: string): number?
	for i, r in rows do
		for _, t in r.tiles do
			if t.key == key then
				return i
			end
		end
	end
	return nil
end

function MoonStoreRules.find(s: Sections, key: string?): Tile?
	for _, list in { s.passes, s.packs, s.moments } do
		for _, t in list do
			if t.key == key then
				return t
			end
		end
	end
	return nil
end

function MoonStoreRules.targetKey(target: MoonPaneRules.Store, S: Config): string
	if target == MoonPaneRules.Store.Packs then
		return S.PackOrder[1]
	end
	return S.GiftPass
end

function MoonStoreRules.source(kind: MoonPaneRules.Kind): MoonPreviewRules.Source
	if kind == KIND.Pass then
		return SOURCE.Pass
	elseif kind == KIND.Pack then
		return SOURCE.Pack
	elseif kind == KIND.Moment then
		return SOURCE.Moment
	end
	return SOURCE.Item
end

local function kindWord(kind: MoonPaneRules.Kind, T: MoonRules.Words): string
	if kind == KIND.Pass then
		return T.StorePass
	elseif kind == KIND.Pack then
		return T.StorePack
	end
	return T.StoreMoment
end

function MoonStoreRules.paneItem(
	t: Tile,
	T: MoonRules.Words,
	spec: MoonPreviewRules.Spec?,
	extras: Extras?
): MoonPaneRules.PaneItem
	return {
		key = t.key,
		kind = t.kind,
		name = t.name,
		slot = nil,
		slotWord = kindWord(t.kind, T),
		line = t.line,
		price = if t.owned then nil else t.robux,
		priceText = if t.owned then nil else t.chip,
		currency = MoonPaneRules.Currency.Robux,
		owned = t.owned,
		worn = false,
		saleable = t.sale,
		giftable = t.gift,
		needsPass = false,
		equippable = false,
		equipWord = nil,
		from = nil,
		isNew = false,
		preview = spec,
		extras = extras,
	}
end

function MoonStoreRules.extras(t: Tile, s: Sections, set: { string }, vipPass: string): Extras
	if t.kind == KIND.Pass and t.key == vipPass then
		return { set = set, now = nil, next = nil, free = nil }
	elseif t.kind == KIND.Moment then
		return { set = nil, now = s.now, next = s.next, free = s.free }
	end
	return { set = nil, now = nil, next = nil, free = nil }
end

function MoonStoreRules.vipSet(cat: MoonRules.Catalogue, vipSale: string): { string }
	local held: { [string]: boolean } = {}
	for _, item in cat.list do
		if item.sale == vipSale then
			held[item.slot] = true
		end
	end
	local set: { string } = {}
	for _, slot in cat.slots do
		if held[slot] == true then
			table.insert(set, slot)
		end
	end
	return set
end

function MoonStoreRules.shopStore(store: Config, sale: { Robux: string, Vip: string }): MoonRules.Store
	return { sale = sale, items = store.Items, vipPass = store.VipPass, giftPass = store.GiftPass }
end

function MoonStoreRules.orderOf(store: Config): Order
	return { packs = store.PackOrder, moments = store.MomentOrder, eclipse = store.EclipseMoments }
end

return table.freeze(MoonStoreRules)
