--!strict
-- The MOON panel's GOALS tab as a grid (brief 61 item 45; BC-MOON-3; the Tabs board's GOALS and PhoneGoals): which
-- column group each section stands in, and each group's columns. Pure Luau on plain values, no Roblox API, so the
-- offline test (studio/player/tests/moon_content.luau) drives it; MoonGoalsTab draws from it. Sizes are px at
-- ReferenceHeight.
--   MoonGoalsGrid.split(ids, wide, timed) -> { { number } }   the sections (their ids, in the payload's order) as column
--       groups of their indices: wide, two groups side by side (the timed ones, TONIGHT and THIS WEEK, in the second; the
--       rest and BRING A FRIEND in the first), a group with no section dropped; compact, one group of all
--   MoonGoalsGrid.sideBySide(widths, room, gap) -> boolean   whether column groups `widths` px wide stand side by side,
--       gap apart, in `room` px: the wide panel, and a compact one with the room (the native 1115 x 658), takes two
--       groups; a phone takes one (PhoneGoals; board-check R3-6). One group always stands
--   MoonGoalsGrid.columns(lines, headings, measure, T) -> Columns   a group's grid: the goals' words, their counts, their
--       rewards and the action column (never under GoalsActionMin), GoalsColumnGap apart, as wide as each column's
--       widest text (`measure` gives a text's width); the group is never narrower than its widest heading with its bonus
--       GoalsHeadingGap after it
--   MoonGoalsGrid.rowHeight(line, H) -> number   a row's height: a row with a button (line.chip: SWAP, INVITE) its
--       ChipHeight plus RowGap, so the buttons clear each other and the heading (board-check R2-3); else FactHeight
-- Types: Line (a row's texts: words, count, reward, action; nil: an empty cell), Heading (words, bonus?), Columns
-- (words, count, reward, action, width: px; x: each column's left edge), Tokens (Kit.MoonPanel's GOALS grid values).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonGoalsGrid. Mirror of studio/player/client/MoonGoalsGrid.luau in
-- the project folder.

export type Line = { words: string, count: string?, reward: string?, action: string?, chip: boolean? }
export type Heading = { words: string, bonus: string? }
export type Columns = {
	words: number,
	count: number,
	reward: number,
	action: number,
	width: number,
	x: { words: number, count: number, reward: number, action: number },
}
export type Tokens = { GoalsColumnGap: number, GoalsActionMin: number, GoalsHeadingGap: number }
-- Kit.MoonPanel's row heights (FactHeight, and the spacing system's ChipHeight and RowGap)
export type Heights = { FactHeight: number, ChipHeight: number, RowGap: number }

local MoonGoalsGrid = {}

function MoonGoalsGrid.split(ids: { string }, wide: boolean, timed: { string }): { { number } }
	local all: { number } = {}
	for i in ids do
		table.insert(all, i)
	end
	if not wide then
		return { all }
	end
	local first, second: { number } = {}, {}
	for i, id in ids do
		table.insert(if table.find(timed, id) ~= nil then second else first, i)
	end
	local groups: { { number } } = {}
	for _, g in { first, second } do
		if #g > 0 then
			table.insert(groups, g)
		end
	end
	return groups
end

function MoonGoalsGrid.sideBySide(widths: { number }, room: number, gap: number): boolean
	local total = math.max(#widths - 1, 0) * gap
	for _, w in widths do
		total += w
	end
	return #widths <= 1 or total <= room
end

local function widest(lines: { Line }, pick: (Line) -> string?, measure: (text: string) -> number): number
	local w = 0
	for _, l in lines do
		local text = pick(l)
		if text ~= nil then
			w = math.max(w, measure(text))
		end
	end
	return math.ceil(w)
end

function MoonGoalsGrid.columns(
	lines: { Line },
	headings: { Heading },
	measure: (text: string) -> number,
	T: Tokens
): Columns
	local gap = T.GoalsColumnGap
	local words = widest(lines, function(l: Line): string?
		return l.words
	end, measure)
	local count = widest(lines, function(l: Line): string?
		return l.count
	end, measure)
	local reward = widest(lines, function(l: Line): string?
		return l.reward
	end, measure)
	local action = math.max(
		T.GoalsActionMin,
		widest(lines, function(l: Line): string?
			return l.action
		end, measure)
	)
	local width = words + count + reward + action + 3 * gap
	for _, h in headings do
		local w = measure(h.words) + (if h.bonus ~= nil then T.GoalsHeadingGap + measure(h.bonus) else 0)
		width = math.max(width, math.ceil(w))
	end
	-- a heading wider than the columns widens the words' column, so the other columns keep the right edge
	words = width - (count + reward + action + 3 * gap)
	return {
		words = words,
		count = count,
		reward = reward,
		action = action,
		width = width,
		x = {
			words = 0,
			count = words + gap,
			reward = words + count + 2 * gap,
			action = words + count + reward + 3 * gap,
		},
	}
end

function MoonGoalsGrid.rowHeight(line: Line, H: Heights): number
	return if line.chip == true then H.ChipHeight + H.RowGap else H.FactHeight
end

return table.freeze(MoonGoalsGrid)
