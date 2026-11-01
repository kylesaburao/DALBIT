--!strict
-- The party HUD's and the DESK panel's geometry (PartyHud, DeskPanel, PartyLook), pure: no Roblox API, every value
-- passed in (Kit.Party's and Kit.Display's px at ReferenceHeight), so the offline test drives it
-- (studio/npc/tests/partylayout.luau).
--   PartyLayout.inner(panelW, ringW, padding) -> number   a panel's content width: its width with the edge line
--       (ringW, drawn outside the frame) and the padding taken off both sides
--   PartyLayout.frame(inner, padding) -> number           the panel frame's width (or height) round a content of inner
--   PartyLayout.grid(n, columns, maxRows, contentW, gap, gutter) -> Grid   n buttons in equal columns across contentW,
--       gap apart; more rows than maxRows scroll, and then the cells give up gutter of the width to the scrollbar
--   PartyLayout.stack(heights, gap) -> number            rows of these heights stacked gap apart (0 for none)
--   PartyLayout.halves(contentW, gap) -> number           the width of each of two equal halves gap apart
--   PartyLayout.units(px, unit) -> number                 px rounded up to whole units
--   PartyLayout.segment(x1, y1, x2, y2, scale) -> Segment a drawn line's centre, length and rotation (degrees),
--       scaled from its grid's units to px
-- Types: Grid, Segment.
-- ModuleScript at ReplicatedStorage.DalbitNpcs.PartyLayout. Mirror of studio/npc/client/PartyLayout.luau in the
-- project folder.

local PartyLayout = {}

export type Grid = {
	columns: number, -- columns in use (fewer than asked when there are fewer buttons)
	rows: number, -- rows of buttons in all
	shownRows: number, -- rows shown before the grid scrolls
	cellWidth: number, -- each button's width
	scrolls: boolean, -- more rows than shown
}

export type Segment = { x: number, y: number, length: number, rotation: number }

function PartyLayout.inner(panelW: number, ringW: number, padding: number): number
	return panelW - 2 * ringW - 2 * padding
end

function PartyLayout.frame(inner: number, padding: number): number
	return inner + 2 * padding
end

function PartyLayout.grid(
	n: number,
	columns: number,
	maxRows: number,
	contentW: number,
	gap: number,
	gutter: number
): Grid
	assert(columns >= 1 and maxRows >= 1, "PartyLayout.grid: needs a column and a row")
	local rows = math.ceil(n / columns)
	local scrolls = rows > maxRows
	local width = if scrolls then contentW - gutter else contentW
	return {
		columns = math.min(n, columns),
		rows = rows,
		shownRows = math.min(rows, maxRows),
		cellWidth = (width - (columns - 1) * gap) / columns,
		scrolls = scrolls,
	}
end

function PartyLayout.stack(heights: { number }, gap: number): number
	local total = 0
	for i, h in heights do
		total += h + (if i > 1 then gap else 0)
	end
	return total
end

function PartyLayout.halves(contentW: number, gap: number): number
	return (contentW - gap) / 2
end

function PartyLayout.units(px: number, unit: number): number
	return math.ceil(px / unit) * unit
end

function PartyLayout.segment(x1: number, y1: number, x2: number, y2: number, scale: number): Segment
	local dx, dy = x2 - x1, y2 - y1
	return {
		x = (x1 + x2) / 2 * scale,
		y = (y1 + y2) / 2 * scale,
		length = math.sqrt(dx * dx + dy * dy) * scale,
		rotation = math.deg(math.atan2(dy, dx)),
	}
end

return table.freeze(PartyLayout)
