--!strict
-- The meal card's size and life (brief 74 item 13), pure Luau with no Roblox API.
--
--   MealCardRules.height(rowCount, S) -> number   the card's design px down: the padding round it, the title row, a gap,
--       then rowCount rows with a row gap between (a card with no rows is the title alone)
--   MealCardRules.remaining(now, at, seconds) -> number   the seconds a card for the summary written at `at` has left at
--       `now` when it lives `seconds`: 0 once it is over (the moment it ends counts as over), the whole life before `at`
-- Types: Sizes: { padding, rowHeight (also the title's), rowGap, gap (title to rows) }, all design px (Kit.Display's
-- PanelPadding, LabelHeight, RowGap and SectionGap; the width is Kit.Food.Eat.Summary.CardWidth).
-- ModuleScript at ReplicatedStorage.DalbitFood.MealCardRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MealCardRules.luau.
export type Sizes = { padding: number, rowHeight: number, rowGap: number, gap: number }

local MealCardRules = {}

function MealCardRules.height(rowCount: number, S: Sizes): number
	local rows = if rowCount > 0 then S.gap + rowCount * S.rowHeight + (rowCount - 1) * S.rowGap else 0
	return 2 * S.padding + S.rowHeight + rows
end

function MealCardRules.remaining(now: number, at: number, seconds: number): number
	return math.max(0, math.min(seconds, at + seconds - now))
end

return table.freeze(MealCardRules)
