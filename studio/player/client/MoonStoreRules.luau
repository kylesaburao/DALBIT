--!strict
-- The MOON panel's STORE tab, as rows (brief 61 item 15; README section 30): pure Luau on plain values, so MoonStoreTab
-- draws from it and the offline test (studio/player/tests/moon_store.luau) drives it. `T` is Kit.MoonPanel (words and
-- formats, read by name) and `S` the store's values (Kit.Store: Passes, Packs, Moments, Kinds, PassOrder).
--   MoonStoreRules.sections(view, S, T, order, inEclipse) -> Sections
--       order: { packs, moments, eclipse } key lists (orderOf Kit.Store); inEclipse: the player is in ECLIPSE (a client hint: the server checks)
--       passes: one Row per Kit.Store.PassOrder pass: its chip (RobuxFormat), and for `main` OWNED (Status) while held,
--         BUY while it has a product id, nothing without one (dim)
--       packs: a Row per pack, `main` BUY and `gift` GIFT (the second row's action: only with view.canGift), each
--         nothing without an id (dim)
--       moments: a Row per moment, `main` BUY, or FULL (Status) while the server's queue is full; a moment in
--         order.eclipse reads BUY Unavailable outside ECLIPSE; `free` (the VIP's daily confetti) FREE on the moment in
--         order.eclipse while view.moments.freeConfetti, lit as `main` is
--       now: the name of the moment on show (State's moments.now is its kind), or NONE; next: the queued moments as "NAME BUYER" (StoreMomentFormat)
--   MoonStoreRules.shopStore(store, sale) -> MoonRules.Store
--       what SHOP and OWNED read of the store: store Kit.Store, sale Catalogue.Sale
--   MoonStoreRules.orderOf(store) -> Order    Kit.Store's PackOrder, MomentOrder and EclipseMoments
-- A Row is { kind (Kit.Store.Kinds), key, name, blurb (Kit.Store's Line), chip, dim, main?, gift?, free? }; an action is a
-- MoonRules.Action. Every BUY is a Robux spend (MoonRules.robuxAction: its chip's R$ price on the button).
-- Types: Row, Sections, Order, Entry, Config. Test: studio/player/tests/moon_store.luau. ModuleScript at
-- ReplicatedStorage.DalbitPlayer.MoonStoreRules. Mirror of studio/player/client/MoonStoreRules.luau in the project folder.
local MoonRules = require("./MoonRules")

local MoonStoreRules = {}

type Action = MoonRules.Action

export type Row = {
	kind: string,
	key: string,
	name: string,
	blurb: string,
	chip: string,
	dim: boolean,
	main: Action?,
	gift: Action?,
	free: Action?,
}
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
export type Sections = { passes: { Row }, packs: { Row }, moments: { Row }, now: string, next: { string } }

local ACT, LOOK = MoonRules.Act, MoonRules.Look

local function has(list: { string }, key: string): boolean
	return table.find(list, key) ~= nil
end

local function row(kind: string, key: string, entry: Entry, T: MoonRules.Words): Row
	return {
		kind = kind,
		key = key,
		name = entry.Name,
		blurb = entry.Line,
		chip = MoonRules.robux(entry.Robux, T),
		dim = entry.Id == nil,
		main = nil,
		gift = nil,
		free = nil,
	}
end

local function passRows(view: MoonRules.View, S: Config, T: MoonRules.Words): { Row }
	local rows: { Row } = {}
	for _, key in S.PassOrder do
		local entry = S.Passes[key]
		local r = row(S.Kinds.Pass, key, entry, T)
		if view.passes[key] == true then
			r.main = MoonRules.action(ACT.None, T.Owned, LOOK.Status)
		elseif entry.Id ~= nil then
			r.main = MoonRules.robuxAction(ACT.Buy, T.Buy, r.chip, LOOK.Rest, T)
		end
		table.insert(rows, r)
	end
	return rows
end

local function packRows(view: MoonRules.View, S: Config, T: MoonRules.Words, keys: { string }): { Row }
	local rows: { Row } = {}
	for _, key in keys do
		local entry = S.Packs[key]
		local r = row(S.Kinds.Pack, key, entry, T)
		if entry.Id ~= nil then
			r.main = MoonRules.robuxAction(ACT.Buy, T.Buy, r.chip, LOOK.Rest, T)
			if view.canGift then
				r.gift = MoonRules.action(ACT.Gift, T.Gift, LOOK.Rest)
			end
		end
		table.insert(rows, r)
	end
	return rows
end

local function momentRows(
	view: MoonRules.View,
	S: Config,
	T: MoonRules.Words,
	order: Order,
	inEclipse: boolean
): { Row }
	local rows: { Row } = {}
	local moments = view.moments
	for _, key in order.moments do
		local entry = S.Moments[key]
		local r = row(S.Kinds.Moment, key, entry, T)
		local here = inEclipse or not has(order.eclipse, key)
		if entry.Id ~= nil then
			if moments.full then
				r.main = MoonRules.action(ACT.None, T.StoreFull, LOOK.Status)
			else
				r.main = MoonRules.robuxAction(ACT.Buy, T.Buy, r.chip, if here then LOOK.Rest else LOOK.Unavailable, T)
			end
		end
		if moments.freeConfetti and has(order.eclipse, key) then
			local ready = here and not moments.full
			r.free = MoonRules.action(ACT.Free, T.StoreFree, if ready then LOOK.Rest else LOOK.Unavailable)
		end
		table.insert(rows, r)
	end
	return rows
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

function MoonStoreRules.sections(
	view: MoonRules.View,
	S: Config,
	T: MoonRules.Words,
	order: Order,
	inEclipse: boolean
): Sections
	local kind = view.moments.now
	local entry = if kind ~= nil then S.Moments[kind] else nil
	local now = if entry ~= nil then entry.Name else kind -- State's now is the moment's kind (a Kit.Store.Moments key)
	return {
		passes = passRows(view, S, T),
		packs = packRows(view, S, T, order.packs),
		moments = momentRows(view, S, T, order, inEclipse),
		now = if now ~= nil then now else T.StoreNone,
		next = nextLines(view, S, T),
	}
end

function MoonStoreRules.shopStore(store: Config, sale: { Robux: string, Vip: string }): MoonRules.Store
	return { sale = sale, items = store.Items, vipPass = store.VipPass, giftPass = store.GiftPass }
end

function MoonStoreRules.orderOf(store: Config): Order
	return { packs = store.PackOrder, moments = store.MomentOrder, eclipse = store.EclipseMoments }
end

return table.freeze(MoonStoreRules)
