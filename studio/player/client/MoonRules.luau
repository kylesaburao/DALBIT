--!strict
-- The MOON panel's rules (phase 6c1; docs/detail-notes/6c-design.md decisions 17, 20, 21, 22, 26, 28 and 29; README
-- section 30): pure Luau on plain values, so MoonHud draws from it and the offline tests (studio/player/tests/moon.luau)
-- drive it. `T` is Kit.MoonPanel (read by name: its words, formats and the spacing system; the type Words).
--   MoonRules.number(n, sep)               -- a whole number with `sep` between its groups of three digits ("1,240")
--   MoonRules.price(price, T)              -- a price chip's words: PriceFormat with the price ("MOON 300")
--   MoonRules.robux(price, T)              -- a Robux price chip's words: RobuxFormat with the price ("R$ 49")
--   MoonRules.header(view, T)              -- the header's row: { label (ButtonText, "MOON"), figure (the balance as
--                                          -- MoonRules.number gives it, drawn at TitleTextSize) or unavailable
--                                          -- (Unavailable in its place without a view), warn (State isn't saving:
--                                          -- the warn icon) and savingOff (SavingOff, its words beside the icon) }
--   MoonRules.state(raw)                   -- the one decoding of State's JSON (after JSONDecode; the profile server's
--                                          -- shape: balance, owned [{ id, from? }], equipped [{ slot, id }], album
--                                          -- [{ star, at }], statRows [{ group, name, value }], saving, welcome,
--                                          -- staff, passes [key] or { [key] = true }, canGift, multiplier, moments { now,
--                                          -- next [{ kind, name }], full, freeConfetti }): the view, each field checked,
--                                          -- a missing or wrongly typed one its default; nil when raw isn't a table
--   MoonRules.catalogue(raw)               -- Config's catalogue JSON ({ slots, title, played, items [{ id, name,
--                                          -- slot, price?, earned }] }): { slots, title, played, list, byId }; nil
--                                          -- when it isn't one
--   MoonRules.stars(raw)                   -- Config's star roster JSON ([{ id, name, group? }]): id -> { name,
--                                          -- group }; empty when it isn't one
--   MoonRules.tabs(order, ready, always)   -- the tab chips in order: { name, enabled }; `always` (the EVENTS tab) is
--                                          -- enabled always, the profile tabs once a State has arrived (`ready`)
--   MoonRules.tab(chosen, order, ready, always)
--                                          -- the tab shown: the player's chosen tab while it is enabled, else the
--                                          -- first enabled one
--   MoonRules.track(chosen, order, ready, always, T)
--                                          -- the tab track: { names (in order), labels (each Tab_<name>), selected
--                                          -- (the index of MoonRules.tab's tab, nil when none), enabled (by index) }
--   MoonRules.usable(view, id, sold)      -- whether the player may use item `id`: owned, or `sold` (it has a price)
--                                          -- with STAFF (view.staff, ProfileRules.usable's rule); false without a view
--   MoonRules.playable(view, slice)        -- a DANCE panel or emote wheel slice (EmoteList's): a free one (no item)
--                                          -- always, a shop one (item, price) while MoonRules.usable
--   MoonRules.shop(cat, view, T, S?)       -- SHOP's rows by slot: { heading = slot } then its priced items
--                                          -- { item, name, slot, price, robux, priceText, chip, owned, buy, gift, equip,
--                                          -- worn }. S (a Store: Catalogue.Sale's words, Kit.Store.Items, the VIP and
--                                          -- GIFT passes' keys) adds the premium items (sale Robux) with their Robux
--                                          -- price: BUY while it has a product id and isn't owned, GIFT while it has
--                                          -- one, the player's policy allows gifting (view.canGift) and the GIFT PASS
--                                          -- is held (or STAFF); without S they are left out. MOON items: BUY
--                                          -- while not owned and affordable, GIFT while affordable (the server refuses
--                                          -- a gift its recipient owns), EQUIP for STAFF (view.staff: every sold item
--                                          -- usable, ProfileRules.usable) outside a played slot; an earned title (no
--                                          -- price) isn't sold
--   MoonRules.owned(cat, view, T, S?)      -- OWNED's rows by slot: { heading = slot } then the items the player may
--                                          -- use (owned, sold to STAFF, or the VIP set with the VIP pass held (S))
--                                          -- { item, name, slot, worn, equip, from }:
--                                          -- `equip` false in a played slot (MOVE, EMOTE: played, never equipped),
--                                          -- `from` the gift's tag (GiftFrom with the sender's name)
--   MoonRules.opened(r, giftOpen, targets, T)
--                                          -- the opened SHOP item's highlight row (r a MoonRules.shop item): { title
--                                          -- (its name), price (its price Lit, Close; OWNED as Status when owned),
--                                          -- lines: FOR YOU with BUY (OWNED as Status when owned; Unavailable when
--                                          -- it can't be bought), FOR SOMEONE HERE with GIFT (Lit while giftOpen,
--                                          -- Unavailable when it can't be given), FOR STAFF with EQUIP or WORN (Lit)
--                                          -- for STAFF; giftTo while giftOpen and it can be given: { heading
--                                          -- (GiftHeading), lines (each target's name, typed, with SEND to its id),
--                                          -- empty (NoPlayers with nobody to pick) } }. A premium item's BUY and SEND
--                                          -- are Robux spends (MoonRules.robuxAction, its priceText)
--   MoonRules.robuxAction(act, word, price, look, T)
--                                          -- a Robux spend's Action: its text the word and the R$ price
--                                          -- (RobuxActionFormat), `robux` true
--   MoonRules.giftTo(targets, T, robuxPrice?)
--                                          -- GIFT TO's rows: each target with SEND (a Robux spend with robuxPrice)
--   MoonRules.ownedAction(r, T)            -- an OWNED row's row action: WORN (Lit) on what's worn, EQUIP otherwise;
--                                          -- nil in a played slot
--   An Action is { act (MoonRules.Act: what a tap does), text, look (MoonRules.Look: Rest, Lit, Unavailable, or
--   Status: plain text in the row actions' column, no button), target (SEND's user id), robux (true: a Robux spend,
--   the Robux button role; nil a MOON one or no spend) }; a Line { label, typed
--   (the label is a player's DisplayName in its own case), action }.
--   MoonRules.heldCard(kind, item, T)      -- the star whose photocard the character holds: its HeldItem attribute
--                                          -- while its HeldKind is HeldCard (Kit.Profile.Held); nil otherwise
--   MoonRules.album(stars, view, held, T)
--                                          -- ALBUM's sections: the stars without a group, then each group's members
--                                          -- as a set { group, set (SetFormat), cards }; each card { id, name, group,
--                                          -- collected, date (DateFormat of its time), held (its star is `held`,
--                                          -- MoonRules.heldCard's) }, ordered by name
--   MoonRules.stats(rows, T)               -- STATS' lines from State's statRows: { heading } at each group, then
--                                          -- { label, value }
--   MoonRules.disc(open, live, welcome, still)
--                                          -- the disc's EdgeDisc look: lit (the panel is open) and its motion
--                                          -- (MoonRules.Motion): Still with reduce motion (`still`) or while open;
--                                          -- Pulse while something is new (an event is on, the welcome runs); else
--                                          -- Breathe, MOON at rest
--   MoonRules.welcomeUntil(now, T)         -- when the welcome pulse ends: PulseBreaths breaths of PulsePeriod
--   MoonRules.queue(), MoonRules.push(q, words, now, busy, T, seconds?)
--                                          -- the points toasts, one at a time: each starts when the one before has
--                                          -- faded and the top of the screen is free (`busy`, MoonRules.bannerUntil),
--                                          -- shows `seconds` (nil: ToastSeconds), then fades over ToastFade: { words,
--                                          -- start, hide, gone }
--   MoonRules.bannerUntil(at, T)           -- when the staff banner sent at `at` (SkySync's BannerAt) has faded: at +
--                                          -- BannerHold + BannerFade; 0 without one
--   MoonRules.baselineLift(descent, big, small)
--                                          -- px to lift a `small` text bottom-aligned beside a `big` one onto its
--                                          -- baseline: descent (Kit.Display.HudFontDescent) of the sizes' difference
--   MoonRules.chipWidth(textW, T)          -- a chip round words textW px wide: ChipPaddingX each side, up to Unit
--   MoonRules.grid(contentW, T)            -- an ALBUM card's width and height: AlbumColumns across contentW RowGap
--                                          -- apart, CardAspect tall, each down to Unit; and the row's width, which
--                                          -- the panel centres (under contentW by less than AlbumColumns Units)
--   MoonRules.toastX(screenW, w, panelLeft, s, T)
--                                          -- the toast's centre x (screen px): the screen's middle, or with an edge
--                                          -- panel open (its left edge panelLeft) the middle of the strip left of it
--                                          -- less ButtonGap, its left end at least ScreenMargin in; w the pill's width
--                                          -- and s the HUD scale
--   MoonRules.toastRoom(screenW, panelLeft, s, T)
--                                          -- the screen px a pill has that toastX keeps clear of everything: the screen
--                                          -- less ScreenMargin each side, or with an edge panel open the strip from
--                                          -- ScreenMargin to ButtonGap left of it (negative: the panel covers the screen)
--   MoonRules.toastWidth(textW, padX, ring, s)
--                                          -- a large pill's width in screen px as MoonToast wraps it: its one-row words
--                                          -- textW, padX each side and the wrapper's ring inset each side, at the HUD scale
--   MoonRules.giftTargets(players, self)   -- the gift picker's players ({ id, name }): everyone but `self`, by name
--   MoonRules.scrollTo(rowY, topY, canvasH, windowH, px)
--                                          -- the scrolling body's CanvasPosition.Y that puts a row's top at its top:
--                                          -- the row's AbsolutePosition.Y less the canvas's top (topY: the shown tab's
--                                          -- box, the first thing on the canvas), so it holds wherever the canvas is
--                                          -- scrolled and wherever the panel stands; canvasH and windowH the body's
--                                          -- AbsoluteCanvasSize.Y and AbsoluteWindowSize.Y; all four screen px (under
--                                          -- the HUD's UIScale). px: screen px per CanvasPosition unit. Clamped to the
--                                          -- canvas: 0 to its height less the window's, never past its end
--   MoonRules.settled(was, now)            -- whether two frames' readings ({ at, canvas, window }: the row's place on
--                                          -- the canvas, the canvas's and the window's heights) are the same, so the
--                                          -- layout has settled; false without the earlier one
--   MoonRules.spendWidth(price, T, rowActionWidth, advance)
--                                          -- the px of a Robux spend's row action at `price` (Robux): rowActionWidth
--                                          -- (Kit.Display's RowActionWidth), or wider to fit BUY or SEND with that R$
--                                          -- price at ChipTextSize, by HudLayout.estimateWidth at `advance`
--                                          -- (Kit.Display's TextAdvanceEstimate, a bound above the HUD face's
--                                          -- advance), as MoonRules.chipWidth rounds it
--   MoonRules.pricedWidth(nameW, priceW, T)
--                                          -- a dimmed shop item's chip (a DANCE panel chip): its name nameW px wide,
--                                          -- RowGap, then its smaller price priceW px wide on the same row, as
--                                          -- MoonRules.chipWidth rounds them
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonRules. Mirror of studio/player/client/MoonRules.luau in the
-- project folder.
local HudLayout = require("./HudLayout")

local MoonRules = {}

local GROUP = 3 -- digits between a number's separators

-- Kit.MoonPanel (or a test's own table of its shape), read by name
export type Words = { [string]: any }

-- the disc's motions (MoonRules.disc; EdgeDisc's HudNames.Motion)
MoonRules.Motion = table.freeze({ Still = "Still", Breathe = "Breathe", Pulse = "Pulse" })
-- what a row action's tap does, and how it looks (an Action's act and look)
MoonRules.Act = table.freeze({
	None = "None",
	Close = "Close",
	Buy = "Buy",
	Gift = "Gift",
	Equip = "Equip",
	Send = "Send",
	Free = "Free",
})
MoonRules.Look = table.freeze({ Rest = "Rest", Lit = "Lit", Unavailable = "Unavailable", Status = "Status" })

-- ---------------------------------------------------------------- numbers

function MoonRules.number(n: number, sep: string): string
	local digits = tostring(math.floor(math.max(0, n)))
	local head = #digits % GROUP
	local parts = {}
	if head > 0 then
		table.insert(parts, string.sub(digits, 1, head))
	end
	for i = head + 1, #digits, GROUP do
		table.insert(parts, string.sub(digits, i, i + GROUP - 1))
	end
	return table.concat(parts, sep)
end

function MoonRules.price(price: number, T: Words): string
	return string.format(T.PriceFormat, MoonRules.number(price, T.Thousands))
end

function MoonRules.robux(price: number, T: Words): string
	return string.format(T.RobuxFormat, MoonRules.number(price, T.Thousands))
end

export type Header = { label: string, figure: string?, unavailable: string?, warn: boolean, savingOff: string? }

function MoonRules.header(view: View?, T: Words): Header
	if view == nil then
		return { label = T.ButtonText, figure = nil, unavailable = T.Unavailable, warn = false, savingOff = nil }
	end
	return {
		label = T.ButtonText,
		figure = MoonRules.number(view.balance, T.Thousands),
		unavailable = nil,
		warn = not view.saving,
		savingOff = if view.saving then nil else T.SavingOff,
	}
end

-- ---------------------------------------------------------------- decoding

-- a finite number at or above 0, else nil
local function count(x: any): number?
	if type(x) == "number" and x == x and x >= 0 and x ~= math.huge then
		return x
	end
	return nil
end
local function isString(v: any): string?
	return if type(v) == "string" then v else nil
end
-- the strings of a list, in order
local function strings(raw: any): { string }?
	if type(raw) ~= "table" then
		return nil
	end
	local out: { string } = {}
	for _, v in ipairs(raw) do
		if type(v) ~= "string" then
			return nil
		end
		table.insert(out, v)
	end
	return out
end

export type StatRow = { group: string, name: string, value: number }

export type QueuedMoment = { kind: string, name: string }
-- State's moments: the one on show (its kind, a Kit.Store.Moments key), the ones waiting, whether the server's queue is full, and whether the
-- VIP's free confetti of the day is unused
export type Moments = { now: string?, next: { QueuedMoment }, full: boolean, freeConfetti: boolean }

export type View = {
	balance: number,
	owned: { [string]: boolean },
	gifts: { [string]: string },
	equipped: { [string]: string },
	album: { [string]: number }, -- star -> the card's time
	statRows: { StatRow },
	saving: boolean,
	welcome: boolean,
	staff: boolean,
	passes: { [string]: boolean }, -- the game passes held, by Kit.Store.Passes key
	canGift: boolean, -- the player's own policy lets them gift Robux items
	multiplier: number, -- the MOON multiplier on play earnings (1 until State says)
	moments: Moments,
}

-- the tables of a JSON array, in order
local function records(raw: any): { { [string]: any } }
	local out: { { [string]: any } } = {}
	if type(raw) == "table" then
		for _, r: any in ipairs(raw) do
			if type(r) == "table" then
				table.insert(out, r)
			end
		end
	end
	return out
end

-- State's passes into `into`: the server sends the keys held as a list; a table of key = true is read too
local function readPasses(raw: any, into: { [string]: boolean })
	if type(raw) ~= "table" then
		return
	end
	for k, v in raw do
		if type(v) == "string" then
			into[v] = true
		elseif type(k) == "string" and v == true then
			into[k] = true
		end
	end
end

-- State's moments into `into`; a missing or wrongly typed part keeps the default
local function readMoments(raw: any, into: Moments)
	if type(raw) ~= "table" then
		return
	end
	into.now = isString(raw.now)
	into.full = raw.full == true
	into.freeConfetti = raw.freeConfetti == true
	for _, r in records(raw.next) do
		if isString(r.kind) ~= nil and isString(r.name) ~= nil then
			table.insert(into.next, { kind = r.kind, name = r.name })
		end
	end
end

function MoonRules.state(raw: any): View?
	if type(raw) ~= "table" then
		return nil
	end
	local v: View = {
		balance = count(raw.balance) or 0,
		owned = {},
		gifts = {},
		equipped = {},
		album = {},
		statRows = {},
		saving = raw.saving ~= false, -- saving unless State says it is off
		welcome = raw.welcome == true,
		staff = raw.staff == true,
		passes = {},
		canGift = raw.canGift == true,
		multiplier = count(raw.multiplier) or 1,
		moments = { now = nil, next = {}, full = false, freeConfetti = false },
	}
	readPasses(raw.passes, v.passes)
	readMoments(raw.moments, v.moments)
	for _, r in records(raw.owned) do
		if isString(r.id) then
			v.owned[r.id] = true
			local from = isString(r.from)
			if from ~= nil then
				v.gifts[r.id] = from
			else
				v.gifts[r.id] = nil -- no ribbon: none kept from an earlier record of the item
			end
		end
	end
	for _, r in records(raw.equipped) do
		if isString(r.slot) and isString(r.id) then
			v.equipped[r.slot] = r.id
		end
	end
	for _, r in records(raw.album) do
		if isString(r.star) then
			v.album[r.star] = count(r.at) or 0
		end
	end
	for _, r in records(raw.statRows) do
		local value = count(r.value)
		if isString(r.group) and isString(r.name) and value then
			table.insert(v.statRows, { group = r.group, name = r.name, value = value })
		end
	end
	return v
end

export type Item = { id: string, name: string, slot: string, price: number?, sale: string? }
export type Catalogue = {
	slots: { string },
	title: string?,
	played: { [string]: boolean },
	list: { Item },
	byId: { [string]: Item },
}

function MoonRules.catalogue(raw: any): Catalogue?
	if type(raw) ~= "table" then
		return nil
	end
	local slots = strings(raw.slots)
	if slots == nil or type(raw.items) ~= "table" then
		return nil
	end
	local played: { [string]: boolean } = {}
	local playedSlots = strings(raw.played)
	if playedSlots ~= nil then
		for _, slot in playedSlots do
			played[slot] = true
		end
	end
	local list: { Item }, byId: { [string]: Item } = {}, {}
	for _, item in records(raw.items) do
		if isString(item.id) and isString(item.name) and isString(item.slot) then
			local it: Item = {
				id = item.id,
				name = item.name,
				slot = item.slot,
				price = count(item.price),
				sale = isString(item.sale),
			}
			table.insert(list, it)
			byId[it.id] = it
		end
	end
	return { slots = slots, title = isString(raw.title), played = played, list = list, byId = byId }
end

export type Star = { name: string, group: string? }

function MoonRules.stars(raw: any): { [string]: Star }
	local out: { [string]: Star } = {}
	for _, star in records(raw) do
		if isString(star.id) and isString(star.name) then
			out[star.id] = { name = star.name, group = isString(star.group) }
		end
	end
	return out
end

-- ---------------------------------------------------------------- the tabs

export type Tab = { name: string, enabled: boolean }

function MoonRules.tabs(order: { string }, ready: boolean, always: string): { Tab }
	local out: { Tab } = {}
	for _, name in order do
		table.insert(out, { name = name, enabled = ready or name == always })
	end
	return out
end

function MoonRules.tab(chosen: string?, order: { string }, ready: boolean, always: string): string?
	local first: string? = nil
	for _, t in MoonRules.tabs(order, ready, always) do
		if t.enabled then
			if t.name == chosen then
				return chosen
			end
			first = first or t.name
		end
	end
	return first
end

export type Track = { names: { string }, labels: { string }, selected: number?, enabled: { boolean } }

function MoonRules.track(chosen: string?, order: { string }, ready: boolean, always: string, T: Words): Track
	local shown = MoonRules.tab(chosen, order, ready, always)
	local track: Track = { names = {}, labels = {}, selected = nil, enabled = {} }
	for i, t in MoonRules.tabs(order, ready, always) do
		track.names[i] = t.name
		track.labels[i] = T["Tab_" .. t.name]
		track.enabled[i] = t.enabled
		if t.name == shown then
			track.selected = i
		end
	end
	return track
end

-- ---------------------------------------------------------------- SHOP and OWNED

function MoonRules.usable(view: View?, id: string, sold: boolean): boolean
	return view ~= nil and (view.owned[id] == true or (view.staff and sold))
end

function MoonRules.playable(view: View?, slice: { item: string?, price: number? }): boolean
	return slice.item == nil or MoonRules.usable(view, slice.item, slice.price ~= nil)
end

export type Heading = { heading: string }
export type ShopItem = {
	item: string,
	name: string,
	slot: string,
	price: number, -- MOON, or Robux when `robux`
	robux: boolean, -- a premium item: sold for Robux, never MOON
	priceText: string, -- the price chip's words ("MOON 300", "R$ 49")
	chip: string,
	owned: boolean,
	buy: boolean,
	gift: boolean,
	equip: boolean,
	worn: boolean,
}
export type ShopRow = Heading | ShopItem

-- What the shop needs of the Robux store: Catalogue.Sale's words, Kit.Store.Items (the premium items' prices and ids) and
-- the two passes that matter to it (Kit.Store.VipPass and GiftPass)
export type Store = {
	sale: { Robux: string, Vip: string },
	items: { [string]: { Robux: number, Id: number? } },
	vipPass: string,
	giftPass: string,
}

-- the premium item `item` as the store sells it, nil for any other
local function premiumOf(item: Item, S: Store?): { Robux: number, Id: number? }?
	if S == nil or item.price ~= nil or item.sale ~= S.sale.Robux then
		return nil
	end
	return S.items[item.id]
end

local function shopItem(item: Item, slot: string, view: View, cat: Catalogue, T: Words, S: Store?): ShopItem?
	local owned = view.owned[item.id] == true
	local price, premium = item.price, premiumOf(item, S)
	local robux = price == nil
	local cost: number, text: string, buy: boolean, gift: boolean
	if price ~= nil then
		local affordable = view.balance >= price
		cost, text, buy, gift = price, MoonRules.price(price, T), affordable and not owned, affordable
	elseif premium ~= nil and S ~= nil then
		local available = premium.Id ~= nil
		cost, text, buy = premium.Robux, MoonRules.robux(premium.Robux, T), available and not owned
		gift = available and view.canGift and (view.passes[S.giftPass] == true or view.staff)
	else
		return nil
	end
	return {
		item = item.id,
		name = item.name,
		slot = slot,
		price = cost,
		robux = robux,
		priceText = text,
		chip = if owned then T.Owned else text,
		owned = owned,
		buy = buy,
		gift = gift,
		equip = view.staff and not cat.played[slot],
		worn = view.equipped[slot] == item.id,
	}
end

function MoonRules.shop(cat: Catalogue, view: View, T: Words, S: Store?): { ShopRow }
	local rows: { ShopRow } = {}
	for _, slot in cat.slots do
		local headed = false
		for _, item in cat.list do
			local r = if item.slot == slot then shopItem(item, slot, view, cat, T, S) else nil
			if r ~= nil then
				if not headed then
					table.insert(rows, { heading = slot })
					headed = true
				end
				table.insert(rows, r)
			end
		end
	end
	return rows
end

export type OwnedItem = { item: string, name: string, slot: string, worn: boolean, equip: boolean, from: string? }
export type OwnedRow = Heading | OwnedItem

-- whether the player may use a catalogue item (ProfileRules.usable): owned, sold to STAFF, or in the VIP set with the VIP
-- pass held
local function usableItem(view: View, item: Item, S: Store?): boolean
	if MoonRules.usable(view, item.id, item.price ~= nil or item.sale ~= nil) then
		return true
	end
	return S ~= nil and item.sale == S.sale.Vip and view.passes[S.vipPass] == true
end

function MoonRules.owned(cat: Catalogue, view: View, T: Words, S: Store?): { OwnedRow }
	local rows: { OwnedRow } = {}
	for _, slot in cat.slots do
		local headed = false
		for _, item in cat.list do
			if item.slot == slot and usableItem(view, item, S) then
				if not headed then
					table.insert(rows, { heading = slot })
					headed = true
				end
				local from = view.gifts[item.id]
				table.insert(rows, {
					item = item.id,
					name = item.name,
					slot = slot,
					worn = view.equipped[slot] == item.id,
					equip = not cat.played[slot],
					from = if from ~= nil then string.format(T.GiftFrom, from) else nil,
				})
			end
		end
	end
	return rows
end

-- ---------------------------------------------------------------- row actions: the opened item and OWNED's

export type Action = { act: string, text: string, look: string, target: number?, robux: boolean? }
export type Line = { label: string, typed: boolean, action: Action }
export type GiftTo = { heading: string, lines: { Line }, empty: string? }
export type Opened = { title: string, price: Action, lines: { Line }, giftTo: GiftTo? }

local ACT, LOOK = MoonRules.Act, MoonRules.Look

local function action(act: string, text: string, look: string, target: number?): Action
	return { act = act, text = text, look = look, target = target }
end

-- an Action as the other modules make one (MoonStoreRules' rows)
function MoonRules.action(act: string, text: string, look: string): Action
	return action(act, text, look, nil)
end

-- a Robux spend: its word and its R$ price on the button
local function robuxAction(act: string, word: string, price: string, look: string, target: number?, T: Words): Action
	local a = action(act, string.format(T.RobuxActionFormat, word, price), look, target)
	a.robux = true
	return a
end

function MoonRules.robuxAction(act: string, word: string, price: string, look: string, T: Words): Action
	return robuxAction(act, word, price, look, nil, T)
end

local function line(label: string, a: Action): Line
	return { label = label, typed = false, action = a }
end

-- GIFT TO under the opened item: each other player with SEND (a Robux spend at robuxPrice when given), or NO ONE ELSE
-- HERE
local function giftTo(targets: { Target }, T: Words, robuxPrice: string?): GiftTo
	local lines: { Line } = {}
	for _, p in targets do
		local send = if robuxPrice ~= nil
			then robuxAction(ACT.Send, T.Send, robuxPrice, LOOK.Rest, p.id, T)
			else action(ACT.Send, T.Send, LOOK.Rest, p.id)
		table.insert(lines, { label = p.name, typed = true, action = send })
	end
	return { heading = T.GiftHeading, lines = lines, empty = if #targets == 0 then T.NoPlayers else nil }
end

-- GIFT TO's rows for `targets` (the other players), as under an opened shop item: each name with SEND, or NoPlayers
function MoonRules.giftTo(targets: { Target }, T: Words, robuxPrice: string?): GiftTo
	return giftTo(targets, T, robuxPrice)
end

function MoonRules.opened(r: ShopItem, giftOpen: boolean, targets: { Target }, T: Words): Opened
	local owned = action(ACT.None, T.Owned, LOOK.Status)
	local buyLook = if r.buy then LOOK.Rest else LOOK.Unavailable
	local buy = if r.robux
		then robuxAction(ACT.Buy, T.Buy, r.priceText, buyLook, nil, T)
		else action(ACT.Buy, T.Buy, buyLook)
	local lines: { Line } = {
		line(T.ForYou, if r.owned then owned else buy),
		line(
			T.ForSomeoneHere,
			action(ACT.Gift, T.Gift, if not r.gift then LOOK.Unavailable elseif giftOpen then LOOK.Lit else LOOK.Rest)
		),
	}
	if r.equip then
		table.insert(
			lines,
			line(
				T.ForStaff,
				action(ACT.Equip, if r.worn then T.Worn else T.Equip, if r.worn then LOOK.Lit else LOOK.Rest)
			)
		)
	end
	return {
		title = r.name,
		price = if r.owned then owned else action(ACT.Close, r.priceText, LOOK.Lit),
		lines = lines,
		giftTo = if giftOpen and r.gift then giftTo(targets, T, if r.robux then r.priceText else nil) else nil,
	}
end

function MoonRules.ownedAction(r: OwnedItem, T: Words): Action?
	if not r.equip then
		return nil
	end
	return action(ACT.Equip, if r.worn then T.Worn else T.Equip, if r.worn then LOOK.Lit else LOOK.Rest)
end

-- ---------------------------------------------------------------- ALBUM

export type Card = {
	id: string,
	name: string,
	group: string?,
	collected: boolean,
	date: string?,
	held: boolean,
}
export type AlbumSection = { group: string?, set: string?, cards: { Card } }

local function card(id: string, star: Star, view: View, held: string?, T: Words): Card
	local at = view.album[id]
	local date: string? = if at ~= nil then os.date(T.DateFormat :: string, at) else nil
	return {
		id = id,
		name = star.name,
		group = star.group,
		collected = at ~= nil,
		date = date,
		held = at ~= nil and held == id,
	}
end
local function byName(a: Card, b: Card): boolean
	if a.name ~= b.name then
		return a.name < b.name
	end
	return a.id < b.id
end

function MoonRules.heldCard(kind: any, item: any, T: Words): string?
	if kind == T.HeldCard and type(item) == "string" then
		return item
	end
	return nil
end

function MoonRules.album(stars: { [string]: Star }, view: View, held: string?, T: Words): { AlbumSection }
	local solo: { Card }, groups: { [string]: { Card } }, names: { string } = {}, {}, {}
	for id, star in stars do
		local c = card(id, star, view, held, T)
		local group = star.group
		if group ~= nil then
			local members = groups[group]
			if members == nil then
				members = {}
				groups[group] = members
				table.insert(names, group)
			end
			table.insert(members, c)
		else
			table.insert(solo, c)
		end
	end
	table.sort(solo, byName)
	table.sort(names)
	local sections: { AlbumSection } = {}
	if #solo > 0 then
		table.insert(sections, { cards = solo })
	end
	for _, group in names do
		local cards = groups[group]
		table.sort(cards, byName)
		local have = 0
		for _, c in cards do
			have += if c.collected then 1 else 0
		end
		table.insert(sections, { group = group, set = string.format(T.SetFormat, have, #cards), cards = cards })
	end
	return sections
end

-- ---------------------------------------------------------------- STATS

export type StatLine = { heading: string } | { label: string, value: string }

function MoonRules.stats(rows: { StatRow }, T: Words): { StatLine }
	local yesNo: { [string]: boolean } = {}
	for _, name in string.split(T.YesNoStats, ",") do
		yesNo[name] = true
	end
	local lines: { StatLine }, group: string? = {}, nil
	for _, r in rows do
		if r.group ~= group then
			group = r.group
			table.insert(lines, { heading = T["Group_" .. r.group] })
		end
		local value = if yesNo[r.name]
			then (if r.value > 0 then T.Yes else T.No)
			else MoonRules.number(r.value, T.Thousands)
		table.insert(lines, { label = T["Stat_" .. r.name], value = value })
	end
	return lines
end

-- ---------------------------------------------------------------- the disc and the toast

function MoonRules.disc(open: boolean, live: boolean, welcome: boolean, still: boolean): (boolean, string)
	local motion = if still or open
		then MoonRules.Motion.Still
		elseif live or welcome then MoonRules.Motion.Pulse
		else MoonRules.Motion.Breathe
	return open, motion
end

function MoonRules.welcomeUntil(now: number, T: Words): number
	return now + T.PulseBreaths * T.PulsePeriod
end

export type Toast = { words: string, start: number, hide: number, gone: number }
export type Queue = { free: number }

function MoonRules.queue(): Queue
	return { free = -math.huge }
end

function MoonRules.push(q: Queue, words: string, now: number, busy: number, T: Words, seconds: number?): Toast
	local start = math.max(now, q.free, busy)
	local hide = start + (if seconds ~= nil then seconds else T.ToastSeconds)
	local gone = hide + T.ToastFade
	q.free = gone
	return { words = words, start = start, hide = hide, gone = gone }
end

function MoonRules.bannerUntil(at: any, T: Words): number
	if type(at) ~= "number" then
		return 0
	end
	return at + T.BannerHold + T.BannerFade
end

-- ---------------------------------------------------------------- layout

function MoonRules.baselineLift(descent: number, big: number, small: number): number
	return descent * (big - small)
end

function MoonRules.chipWidth(textW: number, T: Words): number
	return math.ceil((textW + 2 * T.ChipPaddingX) / T.Unit) * T.Unit
end

function MoonRules.spendWidth(robux: number, T: Words, rowActionWidth: number, advance: number): number
	local price = MoonRules.robux(robux, T)
	local widest = 0
	for _, word in { T.Buy, T.Send } do
		local text = string.format(T.RobuxActionFormat, word, price)
		widest = math.max(widest, HudLayout.estimateWidth(text, T.ChipTextSize, advance))
	end
	return math.max(rowActionWidth, MoonRules.chipWidth(widest, T))
end

function MoonRules.grid(contentW: number, T: Words): (number, number, number)
	local cols = T.AlbumColumns
	local w = math.floor((contentW - (cols - 1) * T.RowGap) / cols / T.Unit) * T.Unit
	local h = math.floor(w * T.CardAspect / T.Unit) * T.Unit
	return w, h, cols * w + (cols - 1) * T.RowGap
end

function MoonRules.toastX(screenW: number, w: number, panelLeft: number?, s: number, T: Words): number
	if panelLeft == nil then
		return screenW / 2
	end
	return math.max((panelLeft - T.ButtonGap * s) / 2, T.ScreenMargin * s + w / 2)
end

function MoonRules.toastRoom(screenW: number, panelLeft: number?, s: number, T: Words): number
	if panelLeft == nil then
		return screenW - 2 * T.ScreenMargin * s
	end
	return panelLeft - (T.ButtonGap + T.ScreenMargin) * s
end

function MoonRules.toastWidth(textW: number, padX: number, ring: number, s: number): number
	return (textW + 2 * padX + 2 * ring) * s
end

export type Target = { id: number, name: string }

function MoonRules.giftTargets(players: { Target }, self: number): { Target }
	local out: { Target } = {}
	for _, p in players do
		if p.id ~= self then
			table.insert(out, p)
		end
	end
	table.sort(out, function(a: Target, b: Target): boolean
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.id < b.id
	end)
	return out
end

function MoonRules.scrollTo(rowY: number, topY: number, canvasH: number, windowH: number, px: number): number
	local last = math.max(0, (canvasH - windowH) / px)
	return math.clamp((rowY - topY) / px, 0, last)
end

export type Reading = { at: number, canvas: number, window: number }

function MoonRules.settled(was: Reading?, now: Reading): boolean
	return was ~= nil and was.at == now.at and was.canvas == now.canvas and was.window == now.window
end

function MoonRules.pricedWidth(nameW: number, priceW: number, T: Words): number
	return MoonRules.chipWidth(nameW + T.RowGap + priceW, T)
end

return MoonRules
