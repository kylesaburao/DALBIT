--!strict
-- TopStackRules: where the rows of the top-centre HUD stack stand. Pure Luau on numbers, no Roblox API: the values are
-- passed in (TopStack reads them from Kit.Display and the rows' sizes). The stack starts under the band the MOON toast and
-- the staff's banner take (ScreenMargin, a ChipHeight row and a RowGap). Each slot is a Control (a row a player acts on:
-- the ON SHIFT pill, the FIRST NIGHT pill, the DJ line's cards) or a Message (a passing line: the work line). The shown
-- Controls stand first, in Slot order, RowGap apart, placed by the Controls alone, so a message's arrival or departure never
-- moves one; the shown Messages stack among themselves under the lowest shown Control, in Slot order, RowGap apart. A
-- hidden row takes no space. ModuleScript at ReplicatedStorage.DalbitPlayer.TopStackRules.
--   TopStackRules.Slot             the slots' names: Shift, WorkLine, Goals, Dj (the hall DJ line's strip and its rows)
--   TopStackRules.Order            the slot names top to bottom
--   TopStackRules.Kind             the kinds' names: Control, Message
--   TopStackRules.KindOf           each slot's kind by slot name
--   TopStackRules.firstTop(T, s) -> number   the first row's top, screen px at HUD scale s (T: Spacing)
--   TopStackRules.gap(T, s) -> number        the gap between rows, screen px
--   TopStackRules.tops(rows, first, gap) -> { [string]: number }   each shown row's top by slot name; rows is
--                                  { [slot]: Row } (a slot with no row is absent from the result)
-- A control keeps its height while it is up: a row inside it that comes and goes with a passing state (the ON SHIFT pill's goal
-- row) is reserved, shown for as long as the control is and drawn empty when it has nothing to say.
--   TopStackRules.reserved(words) -> Reserved   a reserved row: shown, its words or "" for none
--   TopStackRules.stackedHeight(P, rows) -> number   a stacked pill's height, px before the HUD scale: the shown rows each a
--                                  ChipHeight, RowGap apart, inside a RowGap inset and a RingWidth edge (P: PillSpacing)
export type Spacing = { ScreenMargin: number, ChipHeight: number, RowGap: number }
export type Row = { visible: boolean, height: number }
export type PillSpacing = { ChipHeight: number, RowGap: number, RingWidth: number }
export type Reserved = { shown: boolean, text: string }

local TopStackRules = {}

TopStackRules.Slot = table.freeze({
	Shift = "Shift",
	WorkLine = "WorkLine",
	Goals = "Goals",
	Dj = "Dj",
})
TopStackRules.Order = table.freeze({ "Shift", "WorkLine", "Goals", "Dj" })
TopStackRules.Kind = table.freeze({ Control = "Control", Message = "Message" })
TopStackRules.KindOf = table.freeze({
	Shift = TopStackRules.Kind.Control,
	WorkLine = TopStackRules.Kind.Message,
	Goals = TopStackRules.Kind.Control,
	Dj = TopStackRules.Kind.Control,
})

function TopStackRules.firstTop(T: Spacing, s: number): number
	return (T.ScreenMargin + T.ChipHeight + T.RowGap) * s
end

function TopStackRules.gap(T: Spacing, s: number): number
	return T.RowGap * s
end

-- the shown rows of one kind placed from y down, into out; returns the top the next row would take
local function place(rows: { [string]: Row }, kind: string, y: number, gap: number, out: { [string]: number }): number
	local kinds: { [string]: string } = TopStackRules.KindOf
	for _, slot in TopStackRules.Order do
		local row = rows[slot]
		if kinds[slot] == kind and row ~= nil and row.visible then
			out[slot] = y
			y += row.height + gap
		end
	end
	return y
end

function TopStackRules.tops(rows: { [string]: Row }, first: number, gap: number): { [string]: number }
	local out: { [string]: number } = {}
	local K = TopStackRules.Kind
	place(rows, K.Message, place(rows, K.Control, first, gap, out), gap, out)
	return out
end

function TopStackRules.reserved(words: string?): Reserved
	return { shown = true, text = if words ~= nil then words else "" }
end

function TopStackRules.stackedHeight(P: PillSpacing, rows: { Reserved }): number
	local shown = 0
	for _, row in rows do
		if row.shown then
			shown += 1
		end
	end
	local inner = shown * P.ChipHeight + math.max(0, shown - 1) * P.RowGap
	return inner + 2 * (P.RowGap + P.RingWidth)
end

return table.freeze(TopStackRules)
