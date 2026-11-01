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
--   PartyLayout.cardScale(s, cardW, menuLeft, gap, margin, minScale) -> number   a bottom card's UIScale: the HUD
--       scale s, or less while the MENU panel is open (menuLeft its left edge in px, its ring included; nil when closed)
--       and the card (cardW design px wide, its ring included) would not fit between the screen's margin and gap left
--       of the panel at s; never under minScale
--   PartyLayout.cardX(screenW, cardW, menuLeft, gap, margin) -> number   a bottom card's centre x in px: the screen's
--       middle, moved left while the MENU panel is open (menuLeft its left edge, its ring included; nil when closed) so
--       the card's right edge stands gap clear of it, and never past margin from the screen's left edge
--   PartyLayout.clears(centreX, cardW, menuLeft, gap) -> boolean   whether a card at centreX stands gap clear of the
--       MENU panel (always, when menuLeft is nil)
--   PartyLayout.promptRise(capSize, rowGap, ringWidth) -> number   design px a prompt's pill moves up to stand over
--       another prompt's at the same point: the house pill's height (its key cap, RowGap over and under, its ring
--       outside top and bottom) and a RowGap between the two
--   PartyLayout.stroke(design, floor, scale) -> number   a line's width in design px under a UIScale of scale: its
--       design width, or wider so it draws at least floor screen px
--   PartyLayout.barPx(design, floor, scale) -> number   a stroke drawn as a Frame's integer offset size: stroke's
--       width rounded up to whole design px, so the truncating offset never draws it under floor screen px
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

function PartyLayout.cardScale(
	s: number,
	cardW: number,
	menuLeft: number?,
	gap: number,
	margin: number,
	minScale: number
): number
	if menuLeft == nil or cardW <= 0 then
		return s
	end
	return math.max(minScale, math.min(s, (menuLeft - gap - margin) / cardW))
end

function PartyLayout.cardX(screenW: number, cardW: number, menuLeft: number?, gap: number, margin: number): number
	local centre = screenW / 2
	if menuLeft == nil then
		return centre
	end
	return math.max(margin + cardW / 2, math.min(centre, menuLeft - gap - cardW / 2))
end

function PartyLayout.clears(centreX: number, cardW: number, menuLeft: number?, gap: number): boolean
	return menuLeft == nil or centreX + cardW / 2 + gap <= menuLeft
end

function PartyLayout.promptRise(capSize: number, rowGap: number, ringWidth: number): number
	return capSize + 2 * rowGap + 2 * ringWidth + rowGap
end

function PartyLayout.stroke(design: number, floor: number, scale: number): number
	if scale <= 0 then
		return design
	end
	return math.max(design, floor / scale)
end

function PartyLayout.barPx(design: number, floor: number, scale: number): number
	return math.ceil(PartyLayout.stroke(design, floor, scale))
end

return table.freeze(PartyLayout)
