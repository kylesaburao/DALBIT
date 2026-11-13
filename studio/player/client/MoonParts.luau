--!strict
-- The MOON panel's parts' arithmetic (brief 61 S2; the boards docs/detail-notes/61/moon-ui, Shop, Store and Focus):
-- the slot index's options, the item cards and STORE's tiles, and a scroller's rows. Pure Luau on plain values, no
-- Roblox API, so the offline tests drive it (studio/player/tests/moon_parts.luau); MoonCard, MoonScroller and
-- MoonLook.track draw from it. `D` is Kit.Display (or a block that copies its spacing), `V` Kit.MoonPanel; sizes are px
-- at ReferenceHeight ("reference px").
--   MoonParts.CardState.<s>   a card's or tile's state: Rest, Hover (the ring lifted to CardHoverRingTransparency),
--                             Selected (the lit ring over the highlight face), Focus (as Rest: the gamepad focus ring is
--                             its SelectionImageObject), Dim (its name and price Disabled)
--   MoonParts.scrollInner(laneW, V, flush?) -> px   the content's width in a scroller over a lane laneW wide: the
--                             scroller reaches ScrollPad out past the lane's left edge (so a focus ring is never clipped
--                             and the content shares the lane's edge), pads its content ScrollPad all round and keeps its
--                             bar's ScrollLane on the right; a flush scroller (the slot index, its focus rings drawn
--                             inside its options) keeps only the bar's lane
--   MoonParts.cells(inner, columns, gap) -> px   one cell's width when `columns` cells share `inner` px, gap apart
--   MoonParts.cardWidth(gridW, V), MoonParts.tileWidth(gridW, V) -> px   a card's (CardColumns across) or a tile's
--                             (TileColumns across) width in the grid lane gridW wide, CardGap apart
--   MoonParts.cardRows(D, V, picture?) -> CardRows   a card's rows top to bottom: the picture CardPicture tall (or
--                             `picture` px: a phone's Card, PhoneCardPicture), CardGap in from the card's ring (`inset`: RingWidth + CardGap from its box: the boards' border and padding);
--                             the name (an ITEM line) RowGap under it; the price row (a VALUE line, LabelHeight) one Unit
--                             under that; `bottom` where the price row ends (inside CardHeight, or PhoneCardHeight);
--                             padX (ChipPaddingX) the words' inset from the card's sides
--   MoonParts.cardNameRoom(cardW, D) -> px   the room a card's name has across: its width less padX each side
--   MoonParts.tileRows(D, V) -> TileRows   a tile's parts left to right: the icon TileIcon square, inset Unit from the
--                             tile's left, top and bottom; the words ChipPaddingX after it; RowGap kept at the right
--   MoonParts.tileTextRoom(tileW, D, V) -> px   the room a tile's words (name, price, mark) have across
--   MoonParts.tileNameRoom(textRoom, pillW, D) -> px   a tile's name's room beside its NEW pill (pillW px, at the row's
--                             right): the words' room less the pill and RowGap; the name truncates there (board-check
--                             R3-2)
--   MoonParts.indexOptionWidth(V) -> px   a slot option's width: the index lane's flush scroller's content
--   MoonParts.indexPillWidth(newW, V) -> px   the NEW pill beside a slot word: its word newW px wide and
--                             NewPillIndexPaddingX inside each round end
--   MoonParts.indexSpare(wordW, pillW, V, D) -> px   the room between a slot word and its NEW pill in the option: the
--                             word ChipPaddingX in from the option's left, the pill RowGap in from its right
--   MoonParts.stack(heights, gap) -> ({ top }, total)   rows of these heights one under another, gap apart: each row's
--                             top and the stack's total height
--   MoonParts.inView(tops, heights, scroll, window, ahead) -> (first, last)   the rows any part of which shows in a
--                             window `window` tall scrolled `scroll` down, and `ahead` more rows each side (V.RowsAhead);
--                             (1, 0) when there are none
--   MoonParts.follow(top, height, scroll, window, canvas, pad) -> scroll   the least scroll that shows a child `top` to
--                             `top + height` with `pad` to spare above and below (its focus ring), within 0..canvas -
--                             window; a child taller than the window shows its top
--   MoonParts.fades(position, canvas, window) -> (start, finish)   a scroller's fades (BC-MOON-18): the start one while
--                             it is scrolled past its start, the end one while more of the canvas lies past the window,
--                             each within half a px
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonParts. Mirror of studio/player/client/MoonParts.luau in the
-- project folder.

export type CardState = "Rest" | "Hover" | "Selected" | "Focus" | "Dim"

-- Kit.Display's spacing, as far as the parts read it
export type Display = {
	Unit: number,
	RingWidth: number,
	RowGap: number,
	ChipPaddingX: number,
	ChipTextSize: number,
	LabelHeight: number,
	LineHeight: number,
}

-- Kit.MoonPanel's parts, as far as they read it
export type Panel = {
	IndexWidth: number,
	ScrollPad: number,
	ScrollLane: number,
	CardColumns: number,
	CardGap: number,
	CardHeight: number,
	CardPicture: number,
	NewPillIndexPaddingX: number,
	TileColumns: number,
	TileHeight: number,
	TileIcon: number,
}

export type CardRows = {
	inset: number,
	picture: number,
	nameTop: number,
	nameHeight: number,
	priceTop: number,
	priceHeight: number,
	bottom: number,
	padX: number,
}

export type TileRows = { inset: number, icon: number, gap: number, right: number }

local CardState: { Rest: CardState, Hover: CardState, Selected: CardState, Focus: CardState, Dim: CardState } =
	table.freeze({
		Rest = "Rest" :: CardState,
		Hover = "Hover" :: CardState,
		Selected = "Selected" :: CardState,
		Focus = "Focus" :: CardState,
		Dim = "Dim" :: CardState,
	})

local MoonParts = {}

MoonParts.CardState = CardState

function MoonParts.scrollInner(laneW: number, V: Panel, flush: boolean?): number
	if flush == true then
		return laneW - V.ScrollLane
	end
	return laneW - V.ScrollPad - V.ScrollLane
end

function MoonParts.cells(inner: number, columns: number, gap: number): number
	return (inner - (columns - 1) * gap) / columns
end

function MoonParts.cardWidth(gridW: number, V: Panel): number
	return MoonParts.cells(MoonParts.scrollInner(gridW, V), V.CardColumns, V.CardGap)
end

function MoonParts.tileWidth(gridW: number, V: Panel): number
	return MoonParts.cells(MoonParts.scrollInner(gridW, V), V.TileColumns, V.CardGap)
end

function MoonParts.cardRows(D: Display, V: Panel, picture: number?): CardRows
	local pictureH = if picture ~= nil then picture else V.CardPicture
	local inset = V.CardGap + D.RingWidth
	local nameTop = inset + pictureH + D.RowGap
	local nameHeight = D.ChipTextSize * D.LineHeight
	local priceTop = nameTop + nameHeight + D.Unit
	return {
		inset = inset,
		picture = pictureH,
		nameTop = nameTop,
		nameHeight = nameHeight,
		priceTop = priceTop,
		priceHeight = D.LabelHeight,
		bottom = priceTop + D.LabelHeight,
		padX = D.ChipPaddingX,
	}
end

function MoonParts.cardNameRoom(cardW: number, D: Display): number
	return cardW - 2 * D.ChipPaddingX
end

function MoonParts.tileRows(D: Display, V: Panel): TileRows
	return { inset = D.Unit, icon = V.TileIcon, gap = D.ChipPaddingX, right = D.RowGap }
end

function MoonParts.tileTextRoom(tileW: number, D: Display, V: Panel): number
	local t = MoonParts.tileRows(D, V)
	return tileW - t.inset - t.icon - t.gap - t.right
end

function MoonParts.tileNameRoom(textRoom: number, pillW: number, D: Display): number
	return textRoom - pillW - D.RowGap
end

function MoonParts.indexOptionWidth(V: Panel): number
	return MoonParts.scrollInner(V.IndexWidth, V, true)
end

function MoonParts.indexPillWidth(newW: number, V: Panel): number
	return newW + 2 * V.NewPillIndexPaddingX
end

function MoonParts.indexSpare(wordW: number, pillW: number, V: Panel, D: Display): number
	return MoonParts.indexOptionWidth(V) - D.ChipPaddingX - wordW - pillW - D.RowGap
end

function MoonParts.stack(heights: { number }, gap: number): ({ number }, number)
	local tops = table.create(#heights)
	local y = 0
	for i, h in heights do
		tops[i] = y
		y += h + (if i < #heights then gap else 0)
	end
	return tops, y
end

function MoonParts.inView(
	tops: { number },
	heights: { number },
	scroll: number,
	window: number,
	ahead: number
): (number, number)
	local first, last = 0, 0
	local bottom = scroll + window
	for i, top in tops do
		if top < bottom and top + heights[i] > scroll then
			if first == 0 then
				first = i
			end
			last = i
		end
	end
	if first == 0 then
		return 1, 0
	end
	return math.max(1, first - ahead), math.min(#tops, last + ahead)
end

-- how far past an edge the canvas must reach before its fade shows: under half a px is a rounding of the layout
local FADE_SLACK = 0.5

function MoonParts.fades(position: number, canvas: number, window: number): (boolean, boolean)
	return position > FADE_SLACK, position + window < canvas - FADE_SLACK
end

function MoonParts.follow(
	top: number,
	height: number,
	scroll: number,
	window: number,
	canvas: number,
	pad: number
): number
	local want = scroll
	if top + height + pad > scroll + window then
		want = top + height + pad - window
	end
	if top - pad < want then
		want = top - pad
	end
	return math.clamp(want, 0, math.max(0, canvas - window))
end

return table.freeze(MoonParts)
