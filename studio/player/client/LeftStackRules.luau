--!strict
-- LeftStackRules: where the HUD's left-edge cards stand (the hall DJ line's cards, brief 61 item 149): under the
-- hall chat window at the screen's left edge, stacking downward, never into the screen's centre column. Pure Luau on numbers,
-- no Roblox API: the values are passed in (Kit.Display's spacing through HudLook, the chat's boxes read at run time from
-- TextChatService's ChatWindowConfiguration and ChatInputBarConfiguration by TopStack, an open edge panel's box from EdgeBox). Every box and length is in a
-- ScreenGui's px under the topbar's inset (IgnoreGuiInset off), at HUD scale s unless named reference px.
-- The centre column is the screen's middle band one edge disc wide (Kit.Display.ButtonSize, the house's largest control) at
-- the HUD scale; the cards keep ButtonGap clear of it, so a card's right edge never passes the centre column's left edge less
-- ButtonGap. A card wider than that room wraps its parts onto further lines (LeftStackRules.row), each line its parts'
-- one-line height, so no card's words truncate and no card reaches the centre.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.LeftStackRules. Tested by studio/player/tests/left_stack.luau.
--   LeftStackRules.x(T, s) -> number              the cards' left edge: ScreenMargin in from the screen's left
--   LeftStackRules.firstTop(chat, T, s) -> number the first card's top: RowGap under the chat's bottom (chat: chatBox's Box,
--                                  nil when there is no chat to clear), and at least ScreenMargin under the topbar's inset
--   LeftStackRules.chatBox(window, bar, enabled, active) -> Box?   the chat's box the cards clear: the union of the chat
--                                  window's box (ChatWindowConfiguration's AbsolutePosition and AbsoluteSize: the message
--                                  list only) and the input bar's (ChatInputBarConfiguration's); nil when either is
--                                  missing or has no size, when the window is not enabled, or when `active` is false
--                                  (StarterGui's ChatActive core value: chat collapsed). `active` nil (the core value could
--                                  not be read) keeps the box, so the cards never rise over a chat that may be open
--   LeftStackRules.centreColumn(screenW, T, s) -> (left, right)   the centre column's edges
--   LeftStackRules.room(screenW, T, s) -> number  the px a card may take from x to ButtonGap short of the centre column
--   LeftStackRules.wrap(widths, room, R) -> { number }   the line each part stands on: the parts (widths, reference px, in
--                                  order) laid in lines no wider than `room` (reference px) less PadLeft and PadEnd,
--                                  SectionGap apart; a part wider than a line has a line to itself. A card's lines are
--                                  wrapped once, from the widest words each part takes (its reserve), when it is built, so
--                                  its words being measured or changing never wraps it again (item 154.3)
--   LeftStackRules.row(widths, room, R, buttons?, lineOf?) -> RowBox   a card's plate in reference px (the HallStrip
--                                  board's): its parts on the lines `lineOf` gives (default wrap's), each line ChipHeight
--                                  with RowGap between, PadY above and below them all, PadLeft before each line and after
--                                  it PadRight when its last part is a button (buttons[i] true: it nests in the plate's
--                                  round end) or PadEnd after words; `round` while it is one line (its corners fully round,
--                                  else CornerRadius)
--   LeftStackRules.card(C, head, pay, action, room) -> CardBox   the turn-end card's box (the Moments board), reference px:
--                                  head the headline's word and detail widths (no detail: one width), pay each pay line's
--                                  least width (its label, HeadGap and its value), action the button's least Size (nil:
--                                  none); the word and detail on one line while they fit the room less PadX each side, else
--                                  the detail on a second line; as wide as its widest content and its padding, never wider
--                                  than the room, and as tall as its fixed rows (PadY, the word's line, Gap between rows, the
--                                  hairline while it has a pay line, each pay line, the button), so it never changes height
--                                  while it shows; `rule` whether it draws the hairline (a pay line under it)
--   LeftStackRules.kept(height, keptHeight) -> number   a card's drawn height: the taller of the height its parts need now
--                                  and the height it has kept while the stack stays up (nil: none yet), so no card gets
--                                  shorter under a press (a clock's digits flipping a line, the vote card turning from SKIP
--                                  DJ to a vote or its result) and the cards under it never rise (item 145)
--   LeftStackRules.yields(panel, cards) -> boolean   the cards step aside (hide) while an open edge panel's box overlaps
--                                  theirs; nil panel: never
export type Spacing = { ScreenMargin: number, RowGap: number, ButtonSize: number, ButtonGap: number }
-- a card plate's spacing (Kit.Display): PadLeft PanelPadding, PadRight Unit (after a last button), PadEnd PanelPadding (after
-- last words), PadY Unit, SectionGap between parts, RowGap between lines, ChipHeight a line
export type RowSpacing = {
	PadLeft: number,
	PadRight: number,
	PadEnd: number,
	PadY: number,
	SectionGap: number,
	RowGap: number,
	ChipHeight: number,
}
-- the turn-end card's spacing (Kit.Display): PadX PanelPadding, PadY SectionGap, Gap RowGap between its rows, HeadGap
-- SectionGap between the word and its detail, WordHeight MessageTextSize (the word's line), RowHeight LabelHeight (a detail
-- or pay line), Hairline (the rule under the headline)
export type CardSpacing = {
	PadX: number,
	PadY: number,
	Gap: number,
	HeadGap: number,
	WordHeight: number,
	RowHeight: number,
	Hairline: number,
}
-- a width and height, reference px
export type Size = { w: number, h: number }
-- the card's box: w and h, whether its detail stands on a second line and whether it draws the hairline
export type CardBox = { w: number, h: number, split: boolean, rule: boolean }
export type Box = { x: number, y: number, w: number, h: number }
-- a card: w and h its plate, lines[i] the parts on line i (indices into widths), xs[j] part j's left from the plate's left and
-- line[j] the line it stands on
export type RowBox = { w: number, h: number, lines: { { number } }, xs: { number }, line: { number }, round: boolean }

local LeftStackRules = {}

function LeftStackRules.x(T: Spacing, s: number): number
	return T.ScreenMargin * s
end

function LeftStackRules.firstTop(chat: Box?, T: Spacing, s: number): number
	local top = T.ScreenMargin * s
	if chat ~= nil and chat.w > 0 and chat.h > 0 then
		top = math.max(top, chat.y + chat.h + T.RowGap * s)
	end
	return top
end

local function sized(box: Box?): boolean
	return box ~= nil and box.w > 0 and box.h > 0
end

function LeftStackRules.chatBox(window: Box?, bar: Box?, enabled: boolean, active: boolean?): Box?
	if not enabled or active == false or window == nil or bar == nil or not sized(window) or not sized(bar) then
		return nil
	end
	local x, y = math.min(window.x, bar.x), math.min(window.y, bar.y)
	local right = math.max(window.x + window.w, bar.x + bar.w)
	local bottom = math.max(window.y + window.h, bar.y + bar.h)
	return { x = x, y = y, w = right - x, h = bottom - y }
end

function LeftStackRules.centreColumn(screenW: number, T: Spacing, s: number): (number, number)
	local half = T.ButtonSize * s / 2
	return screenW / 2 - half, screenW / 2 + half
end

function LeftStackRules.room(screenW: number, T: Spacing, s: number): number
	local left = LeftStackRules.centreColumn(screenW, T, s)
	return left - T.ButtonGap * s - LeftStackRules.x(T, s)
end

function LeftStackRules.wrap(widths: { number }, room: number, R: RowSpacing): { number }
	local inner = room - R.PadLeft - R.PadEnd
	local lineOf: { number } = {}
	local line, x = 0, 0
	for i, w in widths do
		if line == 0 or x + R.SectionGap + w > inner then
			line += 1
			x = w
		else
			x += R.SectionGap + w
		end
		lineOf[i] = line
	end
	return lineOf
end

function LeftStackRules.row(
	widths: { number },
	room: number,
	R: RowSpacing,
	buttons: { boolean }?,
	lineOf: { number }?
): RowBox
	local on = if lineOf ~= nil then lineOf else LeftStackRules.wrap(widths, room, R)
	local lines: { { number } } = {}
	local xs: { number } = {}
	local placed: { number } = {}
	local ends: { number } = {} -- each line's right edge so far
	for i, w in widths do
		local n = math.max(1, if on[i] ~= nil then on[i] else 1)
		while #lines < n do
			table.insert(lines, {})
			table.insert(ends, R.PadLeft - R.SectionGap)
		end
		local x = ends[n] + R.SectionGap
		table.insert(lines[n], i)
		xs[i], placed[i] = x, n
		ends[n] = x + w
	end
	local widest = 0
	for n, line in lines do
		local last = line[#line]
		local isButton = last ~= nil and buttons ~= nil and buttons[last] == true
		widest = math.max(widest, ends[n] + (if isButton then R.PadRight else R.PadEnd))
	end
	local count = math.max(1, #lines)
	return {
		w = widest,
		h = count * R.ChipHeight + (count - 1) * R.RowGap + 2 * R.PadY,
		lines = lines,
		xs = xs,
		line = placed,
		round = count == 1,
	}
end

function LeftStackRules.card(C: CardSpacing, head: { number }, pay: { number }, action: Size?, room: number): CardBox
	local word = if head[1] ~= nil then head[1] else 0
	local detail = if head[2] ~= nil then head[2] else 0
	local inner = room - 2 * C.PadX
	local split = detail > 0 and word + C.HeadGap + detail > inner
	local widest = if split then math.max(word, detail) elseif detail > 0 then word + C.HeadGap + detail else word
	local h = 2 * C.PadY + C.WordHeight
	if split then
		h += C.Gap + C.RowHeight
	end
	local rule = #pay > 0
	if rule then
		h += C.Gap + C.Hairline
	end
	for _, w in pay do
		widest = math.max(widest, w)
		h += C.Gap + C.RowHeight
	end
	if action ~= nil then
		widest = math.max(widest, action.w)
		h += C.Gap + action.h
	end
	return { w = math.min(room, widest + 2 * C.PadX), h = h, split = split, rule = rule }
end

function LeftStackRules.kept(height: number, keptHeight: number?): number
	return if keptHeight ~= nil then math.max(height, keptHeight) else height
end

function LeftStackRules.yields(panel: Box?, cards: Box): boolean
	if panel == nil or cards.w <= 0 or cards.h <= 0 then
		return false
	end
	return panel.x < cards.x + cards.w
		and cards.x < panel.x + panel.w
		and panel.y < cards.y + cards.h
		and cards.y < panel.y + panel.h
end

return table.freeze(LeftStackRules)
