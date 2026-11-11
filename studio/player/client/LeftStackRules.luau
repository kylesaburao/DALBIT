--!strict
-- LeftStackRules: where the HUD's left-edge cards stand (the hall DJ line's strip and turn cards, brief 61 item 149): under the
-- hall chat window at the screen's left edge, stacking downward, never into the screen's centre column. Pure Luau on numbers,
-- no Roblox API: the values are passed in (Kit.Display's spacing through HudLook, the chat window's box read at run time from
-- TextChatService's ChatWindowConfiguration by TopStack, an open edge panel's box from EdgeBox). Every box and length is in a
-- ScreenGui's px under the topbar's inset (IgnoreGuiInset off), at HUD scale s unless named reference px.
-- The centre column is the screen's middle band one edge disc wide (Kit.Display.ButtonSize, the house's largest control) at
-- the HUD scale; the cards keep ButtonGap clear of it, so a card's right edge never passes the centre column's left edge less
-- ButtonGap. A card wider than that room wraps its parts onto further lines (LeftStackRules.row), each line its parts'
-- one-line height, so no card's words truncate and no card reaches the centre.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.LeftStackRules. Tested by studio/player/tests/left_stack.luau.
--   LeftStackRules.x(T, s) -> number              the cards' left edge: ScreenMargin in from the screen's left
--   LeftStackRules.firstTop(chat, T, s) -> number the first card's top: RowGap under the chat window's bottom (chat: Box, nil
--                                  when there is no chat window or it has no size), and at least ScreenMargin under the
--                                  topbar's inset
--   LeftStackRules.centreColumn(screenW, T, s) -> (left, right)   the centre column's edges
--   LeftStackRules.room(screenW, T, s) -> number  the px a card may take from x to ButtonGap short of the centre column
--   LeftStackRules.row(widths, room, R) -> RowBox a card's box in reference px: its parts (widths, reference px, in order)
--                                  laid in lines no wider than `room` (reference px) less StripPaddingX each side,
--                                  SectionGap apart; a part wider than a line has a line to itself
--   LeftStackRules.kept(height, keptHeight) -> number   a card's drawn height: the taller of the height its parts need now
--                                  and the height it has kept while the stack stays up (nil: none yet), so no card gets
--                                  shorter under a press (a clock's digits flipping a line, the strip turning from ON THE
--                                  DECKS to a vote, a result or its kept place) and the cards under it never rise (item 145)
--   LeftStackRules.yields(panel, cards) -> boolean   the cards step aside (hide) while an open edge panel's box overlaps
--                                  theirs; nil panel: never
export type Spacing = { ScreenMargin: number, RowGap: number, ButtonSize: number, ButtonGap: number }
export type RowSpacing = { StripPaddingX: number, SectionGap: number, RowGap: number, ChipHeight: number }
export type Box = { x: number, y: number, w: number, h: number }
-- a card: w and h its plate, lines[i] the parts on line i (indices into widths), xs[j] part j's left from the plate's left and
-- line[j] the line it stands on
export type RowBox = { w: number, h: number, lines: { { number } }, xs: { number }, line: { number } }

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

function LeftStackRules.centreColumn(screenW: number, T: Spacing, s: number): (number, number)
	local half = T.ButtonSize * s / 2
	return screenW / 2 - half, screenW / 2 + half
end

function LeftStackRules.room(screenW: number, T: Spacing, s: number): number
	local left = LeftStackRules.centreColumn(screenW, T, s)
	return left - T.ButtonGap * s - LeftStackRules.x(T, s)
end

function LeftStackRules.row(widths: { number }, room: number, R: RowSpacing): RowBox
	local inner = room - 2 * R.StripPaddingX
	local lines: { { number } } = {}
	local xs: { number } = {}
	local lineOf: { number } = {}
	local widest = 0
	local x = 0
	for i, w in widths do
		local current = lines[#lines]
		if current == nil or x + R.SectionGap + w > inner then
			current = {}
			table.insert(lines, current)
			x = -R.SectionGap
		end
		x += R.SectionGap
		table.insert(current, i)
		xs[i] = R.StripPaddingX + x
		lineOf[i] = #lines
		x += w
		widest = math.max(widest, x)
	end
	local count = math.max(1, #lines)
	return {
		w = widest + 2 * R.StripPaddingX,
		h = count * R.ChipHeight + (count - 1) * R.RowGap + 2 * R.RowGap,
		lines = lines,
		xs = xs,
		line = lineOf,
	}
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
