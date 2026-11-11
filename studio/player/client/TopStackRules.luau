--!strict
-- TopStackRules: where the rows of the top-centre HUD stack stand. Pure Luau on numbers, no Roblox API: the values are
-- passed in (TopStack reads them from Kit.Display and the rows' sizes). The stack starts under the band the MOON toast and
-- the staff's banner take (ScreenMargin, a ChipHeight row and a RowGap), its rows in Slot order, RowGap apart; a hidden
-- row takes no space. ModuleScript at ReplicatedStorage.DalbitPlayer.TopStackRules.
--   TopStackRules.Slot             the slots' names: Shift, WorkLine, Goals, Dj (the hall DJ line's strip and its rows)
--   TopStackRules.Order            the slot names top to bottom
--   TopStackRules.firstTop(T, s) -> number   the first row's top, screen px at HUD scale s (T: Spacing)
--   TopStackRules.gap(T, s) -> number        the gap between rows, screen px
--   TopStackRules.tops(rows, first, gap) -> { [string]: number }   each shown row's top by slot name; rows is
--                                  { [slot]: Row } (a slot with no row is absent from the result)
export type Spacing = { ScreenMargin: number, ChipHeight: number, RowGap: number }
export type Row = { visible: boolean, height: number }

local TopStackRules = {}

TopStackRules.Slot = table.freeze({
	Shift = "Shift",
	WorkLine = "WorkLine",
	Goals = "Goals",
	Dj = "Dj",
})
TopStackRules.Order = table.freeze({ "Shift", "WorkLine", "Goals", "Dj" })

function TopStackRules.firstTop(T: Spacing, s: number): number
	return (T.ScreenMargin + T.ChipHeight + T.RowGap) * s
end

function TopStackRules.gap(T: Spacing, s: number): number
	return T.RowGap * s
end

function TopStackRules.tops(rows: { [string]: Row }, first: number, gap: number): { [string]: number }
	local out: { [string]: number } = {}
	local y = first
	for _, slot in TopStackRules.Order do
		local row = rows[slot]
		if row ~= nil and row.visible then
			out[slot] = y
			y += row.height + gap
		end
	end
	return out
end

return table.freeze(TopStackRules)
