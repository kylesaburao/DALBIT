--!strict
-- TopStackRules: where the rows of the HUD's two stacks stand. Pure Luau on numbers, no Roblox API: the values are passed in
-- (TopStack reads them from Kit.Display, the chat window and the rows' sizes). Each slot stands in a Column: Top, the status
-- pills centred at the top (ON SHIFT, its work goal, the work line, FIRST NIGHT), which starts under the band the MOON toast,
-- the pilot's pill and the staff's banner take (ScreenMargin, a ChipHeight row and a RowGap; HudToastStack slides the block
-- lower when they need more) and whose rows stand from the block's top; or Left, the cards with buttons at the left edge
-- under the chat window (the DJ line's cards, brief 61 item 149), which starts where LeftStackRules.firstTop says. Each slot is
-- a Control (a row a player acts on: the ON SHIFT pill, one row, the FIRST NIGHT pill, the DJ line's cards) or a Message (a
-- line that comes and goes: the shift's work goal, the work line). In each column the shown Controls stand first, in Slot
-- order, RowGap apart, placed by that column's Controls alone, so a message's arrival or departure never moves one; the
-- column's shown Messages stack among themselves under its lowest shown Control, in Slot order, RowGap apart. A hidden row
-- takes no space, and no row moves a row of the other column. ModuleScript at ReplicatedStorage.DalbitPlayer.TopStackRules.
--   TopStackRules.Slot             the slots' names: Shift, WorkGoal, WorkLine, Goals, Dj (the hall DJ line's cards)
--   TopStackRules.Order            the slot names top to bottom
--   TopStackRules.Kind             the kinds' names: Control, Message
--   TopStackRules.KindOf           each slot's kind by slot name
--   TopStackRules.Column           the columns' names: Top, Left
--   TopStackRules.ColumnOf         each slot's column by slot name
--   TopStackRules.firstTop(T, s) -> number   the band's bottom, where the Top column starts at rest, screen px at HUD
--                                  scale s (T: Spacing)
--   TopStackRules.gap(T, s) -> number        the gap between rows, screen px
--   TopStackRules.block(rows, gap) -> Block?  the Top column's shown rows as one block: as wide as the widest and as tall as
--                                  all stacked with `gap` between; nil with none shown
--   TopStackRules.tops(rows, firsts, gap) -> { [string]: number }   each shown row's top by slot name; rows is
--                                  { [slot]: Row } (a slot with no row is absent from the result), firsts each column's
--                                  first top by column name (a column with no first top places nothing)
-- Both columns hide while a panel covers the screen: the MOON panel (its client holds them hidden, TopStack.hide) or the hall
-- DJ panel (the LocalPlayer's Kit.Display.EdgeOpenAttribute naming the DECKS disc, Kit.Display.EdgeDecks), brief 61 item 155,
-- or a panel covering the rail on a phone (Kit.Display.EdgeCoverAttribute set: the DJ LINE panel reaches the screen's middle
-- there, item 165.1).
--   TopStackRules.hidden(held, open, decks, cover) -> boolean   the stacks hide: held (a client holds them hidden), `open`
--                                  (the EdgeOpenAttribute's value, any type) is `decks`, or `cover` (the EdgeCoverAttribute's
--                                  value, any type) names a disc
export type Spacing = { ScreenMargin: number, ChipHeight: number, RowGap: number }
export type Row = { visible: boolean, width: number, height: number }
export type Block = { w: number, h: number }

local TopStackRules = {}

TopStackRules.Slot = table.freeze({
	Shift = "Shift",
	WorkGoal = "WorkGoal",
	WorkLine = "WorkLine",
	Goals = "Goals",
	Dj = "Dj",
})
TopStackRules.Order = table.freeze({ "Shift", "WorkGoal", "WorkLine", "Goals", "Dj" })
TopStackRules.Kind = table.freeze({ Control = "Control", Message = "Message" })
TopStackRules.KindOf = table.freeze({
	Shift = TopStackRules.Kind.Control,
	WorkGoal = TopStackRules.Kind.Message,
	WorkLine = TopStackRules.Kind.Message,
	Goals = TopStackRules.Kind.Control,
	Dj = TopStackRules.Kind.Control,
})
TopStackRules.Column = table.freeze({ Top = "Top", Left = "Left" })
TopStackRules.ColumnOf = table.freeze({
	Shift = TopStackRules.Column.Top,
	WorkGoal = TopStackRules.Column.Top,
	WorkLine = TopStackRules.Column.Top,
	Goals = TopStackRules.Column.Top,
	Dj = TopStackRules.Column.Left,
})

function TopStackRules.firstTop(T: Spacing, s: number): number
	return (T.ScreenMargin + T.ChipHeight + T.RowGap) * s
end

function TopStackRules.gap(T: Spacing, s: number): number
	return T.RowGap * s
end

-- the shown rows of one kind in one column placed from y down, into out; returns the top the next row would take
local function place(
	rows: { [string]: Row },
	column: string,
	kind: string,
	y: number,
	gap: number,
	out: { [string]: number }
): number
	local kinds: { [string]: string } = TopStackRules.KindOf
	local columns: { [string]: string } = TopStackRules.ColumnOf
	for _, slot in TopStackRules.Order do
		local row = rows[slot]
		if columns[slot] == column and kinds[slot] == kind and row ~= nil and row.visible then
			out[slot] = y
			y += row.height + gap
		end
	end
	return y
end

function TopStackRules.tops(rows: { [string]: Row }, firsts: { [string]: number }, gap: number): { [string]: number }
	local out: { [string]: number } = {}
	local K = TopStackRules.Kind
	local columns: { [string]: string } = TopStackRules.Column
	for _, column in columns do
		local first = firsts[column]
		if first ~= nil then
			place(rows, column, K.Message, place(rows, column, K.Control, first, gap, out), gap, out)
		end
	end
	return out
end

function TopStackRules.block(rows: { [string]: Row }, gap: number): Block?
	local top = TopStackRules.Column.Top
	local w, h, any = 0, 0, false
	for slot, y in TopStackRules.tops(rows, { [top] = 0 }, gap) do
		local row = rows[slot]
		w, h, any = math.max(w, row.width), math.max(h, y + row.height), true
	end
	return if any then { w = w, h = h } else nil
end

function TopStackRules.hidden(held: boolean, open: unknown, decks: string, cover: unknown): boolean
	return held or open == decks or type(cover) == "string"
end

return table.freeze(TopStackRules)
