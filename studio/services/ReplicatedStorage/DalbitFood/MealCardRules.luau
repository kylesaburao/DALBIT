--!strict
-- The meal card's size and life (brief 74 item 13), pure Luau with no Roblox API.
--
--   MealCardRules.height(rowCount, S) -> number   the card's design px down: the padding round it, the title row, a gap,
--       then rowCount rows with a row gap between (a card with no rows is the title alone)
--   MealCardRules.remaining(now, at, seconds) -> number   the seconds a card for the summary written at `at` has left at
--       `now` when it lives `seconds`: 0 once it is over (the moment it ends counts as over), the whole life before `at`
--   MealCardRules.fit(designW, designH, widthStuds, lift, clearance) -> (w, h)   the card's size in studs: widthStuds across
--       and designH/designW of that tall (the design's proportions), scaled down when its top (lift + h) would pass
--       `clearance` studs over the grill, so the card never rises into the hood
--   MealCardRules.fade(left, fadeSeconds) -> number   the card's transparency 0 to 1: clear until `left` seconds remain
--       within the last fadeSeconds, then rising to 1 at the end
-- Types: Sizes: { padding, rowHeight (also the title's), rowGap, gap (title to rows) }, all design px (Kit.Display's
-- PanelPadding, LabelHeight, RowGap and SectionGap; the card's design width is Kit.Food.Eat.Summary.CardDesignWidth).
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

function MealCardRules.fit(
	designW: number,
	designH: number,
	widthStuds: number,
	lift: number,
	clearance: number
): (number, number)
	local h = widthStuds * designH / designW
	local room = math.max(0, clearance - lift)
	if h > room then
		return widthStuds * room / h, room
	end
	return widthStuds, h
end

function MealCardRules.fade(left: number, fadeSeconds: number): number
	if left >= fadeSeconds then
		return 0
	end
	return math.clamp(1 - math.max(0, left) / fadeSeconds, 0, 1)
end

return table.freeze(MealCardRules)
