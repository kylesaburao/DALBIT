--!strict
-- The STAFF panel's SKY CARS rows as boxes (brief 69 item 60; the accepted board
-- docs/ui-spec/player-sky-car/Staff.dc.html): pure Luau on measured widths, no Roblox API. Where the pane is wide enough
-- for the longest pilot's name every row is one line, as the desktop board draws it: the name at the left (the room
-- that is left), then the plate, the riders and the action in columns the same width on every row, right-aligned to the
-- pane's edge. Where it isn't (the phone board), every row is stacked: the name left and the plate and riders at the
-- right on the first line, the action across the full width under them. One decision for the whole section, so a row's
-- phase never changes its layout.
--   SkyCarRowLayout.compute(m, pair) -> Row
--     m: Measure, the section's measures: width (the pane's content width), name (the longest pilot's name), plate (the
--     widest plate's tag), riders (the widest riders text), single (the widest single action's chip: SEND AWAY or
--     SENT), half (the widest of NO and YES, a pair's chip), gap (between inline columns), tight (between stacked lines
--     and inside a pair), chip (a chip's height), line (a label line's height). `pair`: the row asks (NO | YES).
--     Row: stacked, height, and the boxes name, plate (its tag's column; the tag stands at its right), riders, and
--     either action (a single) or pair (two, NO then YES), each x and y from the row's top left.
-- Test: tests/skycarrowlayout.luau. ModuleScript at ReplicatedStorage.DalbitSky.SkyCarRowLayout. Mirror of
-- studio/sky/client/SkyCarRowLayout.luau in the project folder.
local SkyCarRowLayout = {}

export type Measure = {
	width: number,
	name: number,
	plate: number,
	riders: number,
	single: number,
	half: number,
	gap: number,
	tight: number,
	chip: number,
	line: number,
}
export type Rect = { x: number, y: number, w: number, h: number }
export type Row = {
	stacked: boolean,
	height: number,
	name: Rect,
	plate: Rect,
	riders: Rect,
	action: Rect?,
	pair: { Rect }?,
}

local HALF = 0.5

-- the action column's width inline: wide enough for a single action and for a pair, so a phase never moves a column
local function actionWidth(m: Measure): number
	return math.max(m.single, 2 * m.half + m.tight)
end

-- the name's room inline: what the columns at the right leave it
local function inlineRoom(m: Measure): number
	return m.width - actionWidth(m) - m.riders - m.plate - 3 * m.gap
end

-- the rects of a pair across `w` from `x`, `y` down
local function pairAt(x: number, y: number, w: number, m: Measure): { Rect }
	local each = (w - m.tight) * HALF
	return { { x = x, y = y, w = each, h = m.chip }, { x = x + each + m.tight, y = y, w = each, h = m.chip } }
end

function SkyCarRowLayout.compute(m: Measure, pair: boolean): Row
	if inlineRoom(m) >= m.name then
		local aw = actionWidth(m)
		local ax = m.width - aw
		local rx = ax - m.gap - m.riders
		local px = rx - m.gap - m.plate
		local mid = (m.chip - m.line) * HALF
		return {
			stacked = false,
			height = m.chip,
			name = { x = 0, y = mid, w = px - m.gap, h = m.line },
			plate = { x = px, y = mid, w = m.plate, h = m.line },
			riders = { x = rx, y = mid, w = m.riders, h = m.line },
			action = if pair then nil else { x = ax, y = 0, w = aw, h = m.chip },
			pair = if pair then pairAt(ax, 0, aw, m) else nil,
		}
	end
	local rx = m.width - m.riders
	local px = rx - m.tight - m.plate
	local ay = m.line + m.tight
	return {
		stacked = true,
		height = ay + m.chip,
		name = { x = 0, y = 0, w = px - m.tight, h = m.line },
		plate = { x = px, y = 0, w = m.plate, h = m.line },
		riders = { x = rx, y = 0, w = m.riders, h = m.line },
		action = if pair then nil else { x = 0, y = ay, w = m.width, h = m.chip },
		pair = if pair then pairAt(0, ay, m.width, m) else nil,
	}
end

return table.freeze(SkyCarRowLayout)
