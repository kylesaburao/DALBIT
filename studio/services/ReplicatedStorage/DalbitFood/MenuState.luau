--!strict
-- The MENU panel's state (README section 15 "House UI kit"; ReplicatedStorage.DalbitFood.MenuPanel owns the one State it
-- makes): which table the panel is open at and what it shows, and what the server last sent for each table. Pure Luau on
-- plain values, so the offline test (tests/menustate.luau) drives it. The basket is MenuBasket's.
--
--   MenuState.Mode                   the list's modes: Order (the list is the menu), GiftItem (pick a gift's item),
--                                    GiftTable (pick the table it goes to)
--   MenuState.new(place, category) -> State   closed, ordering, at `place` (Kit.Food.Menu's DefaultPlace) on `category`
--   MenuState.openAt(S, key, place, where)    the panel opens at table `key`, serving `place`, the player sitting at
--                                    `where` (MenuLayout.where's words, or nil): ordering, no gift, no note
--   MenuState.close(S)               the panel closed: no table, ordering, no gift, no note
--   MenuState.openHere(S) -> Open?   the open items the server last sent for the table the panel is open at
--   MenuState.received(S, key, orders, checked, open)   the server's Orders for table `key`
--   MenuState.chooseCategory(S, name)   a category chip: the list shows it (a gift's table pick goes back to its item)
--   MenuState.toggleSend(S)          the SEND chip: starts picking a gift's item, or cancels a gift being picked
--   MenuState.pickGift(S, key)       a gift's item picked: on to its table
--   MenuState.endGift(S)             back to ordering (a gift sent, or gift orders gone off)
--   MenuState.sendGift(S, target) -> string?   a gift table's SEND: the picked item's key (nil with none), kept with the
--                                    table's name until the server's GiftResult; back to ordering
--   MenuState.giftResult(S, sent, words) -> number   the server's GiftResult: a note of kind Sent (the gift that went is
--                                    `sent` until the note goes) or Refused, holding the title; returns its token
--   MenuState.gifts(S, on, targets)  the server's Gifts: whether gift orders are on and the tables a gift may go to; a
--                                    gift being picked ends when they go off
--   MenuState.Note                   a note's kinds: Sent (GIFT SENT), Refused (a refusal's strip)
--   MenuState.note(S, words, kind?) -> number   a note (Refused when no kind) holds the title; returns its token, so an
--                                    older note's timer does not clear a newer one (MenuState.clearNote)
--   MenuState.clearNote(S, token) -> boolean   the note of `token` goes (and the gift it reports), unless a newer one
--                                    holds the title (false); a refusal's CANCEL passes S.noteToken
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuState. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuState.luau in the project folder.
local MenuData = require("./MenuData")

local MenuState = {}

MenuState.Mode = table.freeze({
	Order = "Order",
	GiftItem = "GiftItem",
	GiftTable = "GiftTable",
})

MenuState.Note = table.freeze({
	Sent = "Sent",
	Refused = "Refused",
})

-- a table a gift may go to, as the server's Gifts lists it
export type Target = { key: string, name: string, seated: number }
-- an open order as the server's Orders sends it (MenuServer)
export type Entry = { id: number, items: { [string]: number }, state: string, step: string? }
-- a gift sent: its item's key and the name of the table it went to
export type Gift = { item: string, target: string }

export type State = {
	tableKey: string?, -- the table the panel is open at
	place: string, -- the place that table serves: its items are the ones listed
	category: string, -- the chosen category
	mode: string, -- one of MenuState.Mode
	giftItem: string?, -- the item picked for a gift
	giftsOn: boolean, -- whether the server has gift orders on
	targets: { Target }, -- the tables a gift may go to
	note: string?, -- a message holding the title (a gift's result)
	noteKind: string?, -- the note's kind (one of MenuState.Note)
	pending: Gift?, -- the gift sent to the server, until its GiftResult
	sent: Gift?, -- the gift the server took, while its GIFT SENT note holds the title
	where: string?, -- where the player sits as OpenMenu named it, for a place with no Dine folder
	noteToken: number, -- counts notes
	ordersAt: { [string]: { Entry } }, -- table key -> its open orders as last sent
	checkedAt: { [string]: boolean }, -- table key -> whether its check was asked for
	openAt: { [string]: MenuData.Open? }, -- table key -> its open items as last sent
	lastState: { [number]: string }, -- order id -> the state last shown, to light a change
}

function MenuState.new(place: string, category: string): State
	return {
		tableKey = nil,
		place = place,
		category = category,
		mode = MenuState.Mode.Order,
		giftItem = nil,
		giftsOn = false,
		targets = {},
		note = nil,
		noteKind = nil,
		pending = nil,
		sent = nil,
		where = nil,
		noteToken = 0,
		ordersAt = {},
		checkedAt = {},
		openAt = {},
		lastState = {},
	}
end

function MenuState.openAt(S: State, key: string, place: string, where: string?)
	S.tableKey, S.mode, S.giftItem = key, MenuState.Mode.Order, nil
	S.note, S.noteKind, S.sent = nil, nil, nil
	S.place, S.where = place, where
end

function MenuState.close(S: State)
	S.tableKey, S.mode, S.giftItem = nil, MenuState.Mode.Order, nil
	S.note, S.noteKind, S.sent = nil, nil, nil
end

function MenuState.openHere(S: State): MenuData.Open?
	return if S.tableKey ~= nil then S.openAt[S.tableKey] else nil
end

function MenuState.received(S: State, key: string, orders: { Entry }, checked: boolean, open: MenuData.Open?)
	S.ordersAt[key] = orders
	S.checkedAt[key] = checked
	S.openAt[key] = open
end

function MenuState.chooseCategory(S: State, name: string)
	S.category = name
	if S.mode == MenuState.Mode.GiftTable then
		S.mode = MenuState.Mode.GiftItem
	end
end

function MenuState.toggleSend(S: State)
	S.mode = if S.mode == MenuState.Mode.Order then MenuState.Mode.GiftItem else MenuState.Mode.Order
	S.giftItem = nil
	S.note, S.noteKind, S.sent = nil, nil, nil
end

function MenuState.pickGift(S: State, key: string)
	S.giftItem, S.mode = key, MenuState.Mode.GiftTable
end

function MenuState.endGift(S: State)
	S.mode, S.giftItem = MenuState.Mode.Order, nil
end

function MenuState.sendGift(S: State, target: Target): string?
	local item = S.giftItem
	S.pending = if item ~= nil then { item = item, target = target.name } else nil
	MenuState.endGift(S)
	return item
end

function MenuState.gifts(S: State, on: boolean, targets: { Target })
	S.giftsOn = on
	S.targets = targets
	if not on and S.mode ~= MenuState.Mode.Order then
		MenuState.endGift(S)
	end
end

function MenuState.note(S: State, words: string, kind: string?): number
	S.noteToken += 1
	S.note = words
	S.noteKind = if kind ~= nil then kind else MenuState.Note.Refused
	return S.noteToken
end

function MenuState.giftResult(S: State, sent: boolean, words: string): number
	S.sent = if sent then S.pending else nil
	S.pending = nil
	return MenuState.note(S, words, if sent then MenuState.Note.Sent else MenuState.Note.Refused)
end

function MenuState.clearNote(S: State, token: number): boolean
	if S.noteToken ~= token then
		return false
	end
	S.note, S.noteKind, S.sent = nil, nil, nil
	return true
end

return table.freeze(MenuState)
