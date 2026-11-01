--!strict
-- The words and sizes of a diner's place displays (brief 22 items 28, 29 and 38; brief 36 panel 12): the place label,
-- the switch note, the switch card's question and its two choices, and the card's size. PlaceClient reads the Dine
-- folder and draws; this module only turns plain values into words and px. Pure Luau with no Roblox API: the
-- offline test (tests/placewords.luau) drives it. P is Kit.Food.Place; D is Kit.Display (its spacing names).
--
--   PlaceWords.label(P, name, seat) -> string?   the place label: TABLE 12 | SEAT 3 (MenuLayout.where: LabelFormat,
--                                     SeatOnlyFormat at a table with no name); nil with no seat number
--   PlaceWords.note(P, name, seat) -> string?    the switch note: YOUR PLACE IS TABLE 12, SEAT 3 (NoteTableFormat;
--                                     SwitchFormat with no name); nil with no seat number
--   PlaceWords.keep(P, name, seat) -> string?    the card's keep choice: KEEP TABLE 12, SEAT 3 (KeepTableFormat;
--                                     KeepFormat with no name); nil with no seat number
--   PlaceWords.seatCard(P, seat, from) -> Card   another seat at their own table: SWITCH TO SEAT 5? with SWITCH and
--                                     KEEP SEAT 3 (AskFormat, SwitchText, KeepFormat)
--   PlaceWords.offerCard(P, offer, keepWords) -> Card   a seat at another table (the server's offer): JOIN TABLE 14,
--                                     SEAT 2? with JOIN where others sit (JoinFormat; JoinSeatFormat with no name),
--                                     else SWITCH TO TABLE 14, SEAT 2? with SWITCH (AskTableFormat; AskFormat with no
--                                     name); keep is `keepWords` (PlaceWords.keep of their place)
--   PlaceWords.cardSize(card, measure, P, D) -> CardSize   the card in design px: the question's row over the two
--                                     choices in equal halves RowGap apart (answer 9: the yes lit, the keep in the
--                                     cancel fill), PanelPadding round them, SectionGap between; its inner width the
--                                     widest of the question, two of the wider choice and P.CardMinWidth less the
--                                     padding, on the grid (Unit). measure(text, which) is a text's width as drawn,
--                                     `which` one of PlaceWords.TEXT: Choice (a choice's label), Ask (the question)
-- A Card is { ask, yes, keep, join }: join is true for JOIN (a table where others sit).
-- ModuleScript at ReplicatedStorage.DalbitFood.PlaceWords. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/PlaceWords.luau in the project folder.
local MenuLayout = require("./MenuLayout")

local PlaceWords = {}

export type Card = { ask: string, yes: string, keep: string, join: boolean }
export type Offer = { name: any, seat: number, join: boolean }
export type CardSize = { w: number, h: number, inner: number, buttonW: number, askH: number }
export type Text = "Choice" | "Ask"
export type Measure = (text: string, which: Text) -> number

-- the card's texts measure is asked about
PlaceWords.TEXT = table.freeze({ Choice = "Choice" :: Text, Ask = "Ask" :: Text })
local TEXT = PlaceWords.TEXT

local function named(name: any): boolean
	return type(name) == "string" and name ~= ""
end

-- `withName` with the table's name and the seat, else `seatOnly` with the seat; nil with no seat number
local function placed(withName: string, seatOnly: string, name: any, seat: any): string?
	if type(seat) ~= "number" then
		return nil
	end
	return if named(name) then string.format(withName, name, seat) else string.format(seatOnly, seat)
end

function PlaceWords.label(P: any, name: any, seat: any): string?
	if type(seat) ~= "number" then
		return nil
	end
	return MenuLayout.where(P, name, seat)
end

function PlaceWords.note(P: any, name: any, seat: any): string?
	return placed(P.NoteTableFormat, P.SwitchFormat, name, seat)
end

function PlaceWords.keep(P: any, name: any, seat: any): string?
	return placed(P.KeepTableFormat, P.KeepFormat, name, seat)
end

function PlaceWords.seatCard(P: any, seat: number, from: number): Card
	return {
		ask = string.format(P.AskFormat, seat),
		yes = P.SwitchText,
		keep = string.format(P.KeepFormat, from),
		join = false,
	}
end

function PlaceWords.offerCard(P: any, offer: Offer, keepWords: string): Card
	local ask = if offer.join
		then placed(P.JoinFormat, P.JoinSeatFormat, offer.name, offer.seat)
		else placed(P.AskTableFormat, P.AskFormat, offer.name, offer.seat)
	return {
		ask = if ask ~= nil then ask else "",
		yes = if offer.join then P.JoinText else P.SwitchText,
		keep = keepWords,
		join = offer.join,
	}
end

local function onGrid(px: number, unit: number): number
	return math.ceil(px / unit) * unit
end

function PlaceWords.cardSize(card: Card, measure: Measure, P: any, D: any): CardSize
	local pad, gap, unit = D.PanelPadding, D.RowGap, D.Unit
	local choice = math.max(measure(card.yes, TEXT.Choice), measure(card.keep, TEXT.Choice))
	local buttonW = onGrid(choice + 2 * D.ChipPaddingX, unit)
	local inner = math.max(measure(card.ask, TEXT.Ask), 2 * buttonW + gap, P.CardMinWidth - 2 * pad)
	inner = onGrid(inner, unit)
	-- the halves share what the question or the least width leaves: equal, RowGap apart
	buttonW = (inner - gap) / 2
	local askH = P.AskHeight
	return {
		w = inner + 2 * pad,
		h = 2 * pad + askH + D.SectionGap + D.ChipHeight,
		inner = inner,
		buttonW = buttonW,
		askH = askH,
	}
end

return PlaceWords
