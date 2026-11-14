--!strict
-- The DANCE HUD's geometry (DanceHud): pure Luau on plain numbers, so DanceHudView and DanceHudSlider place the panel
-- with it and the offline test (studio/club/tests/dancehud.luau) drives it. Every value comes in from the caller
-- (Kit.ClubLife.Client's, as ReplicatedStorage.ClubLife publishes them).
--
--   DanceHudLayout.inBox(x, y, z, lo, hi) -> boolean    the point inside the box lo..hi (edges included)
--   DanceHudLayout.inClub(x, y, z, club) -> boolean     the point in the club: inside ClubMin..ClubMax and not inside
--                                                       the vestibule VestibuleMin..VestibuleMax
--   DanceHudLayout.point(x, y, z) -> Point              a box corner as plain numbers
--   DanceHudLayout.contentWidth(panelW, border, pad, gutter) -> number
--                                                       the panel's content width: its PanelWidth less its edge line
--                                                       each side, PanelPadding each side and the ScrollGutter on the
--                                                       right
--   DanceHudLayout.columnWidth(contentW, columns, gap) -> number    one of `columns` equal columns, gap apart
--   DanceHudLayout.scrollBarInset(padRight, gap, bar) -> number
--                                                       how far in from the glass's right the scrolling body ends, so
--                                                       its scrollbar (bar wide, at the body's right) stands gap right of
--                                                       the content, inside the panel's right padding
--   DanceHudLayout.flow(spans, columns) -> ({ Place }, number)
--                                                       a grid: a cell per entry, the single cells first in their
--                                                       order, filling each row, then each spanning entry (spans[i]
--                                                       true) alone across a fresh row of its own, in their order, so
--                                                       the only empty cell is beside the last single of an odd count;
--                                                       the places (by entry) and the row count
--   DanceHudLayout.cellBox(place, colW, rowH, gap, border) -> (x, y, w, h)
--                                                       a place's box, inset by its outward ring (border) each side
--   DanceHudLayout.gridHeight(rows, rowH, gap) -> number     a grid's height
--   DanceHudLayout.scale(viewH, referenceH, minScale, maxScale) -> number   the UIScale by the viewport's height
--   DanceHudLayout.bodyHeight(screenH, margin, stroke, headH, contentH, panelPad) -> number
--                                                       how much of the body (its content and bottom padding) fits
--                                                       under the head inside the screen's margins and the panel's
--                                                       inset
--   DanceHudLayout.fit(screenH, margin, stroke, tabsH, dockH, gap, gridsH, pads, minBody) -> (boolean, number)
--                                                       how the panel's height is shared: the tab track (head `tabsH`
--                                                       with its padding), the dock (`dockH`: the controls, THROW,
--                                                       sliders and rule, `gap` under the tabs) and the list (its grids
--                                                       `gridsH` and `pads`). The dock stays in the head (true) while
--                                                       the list keeps at least `minBody` under it, else it scrolls at
--                                                       the list's end (false), the list getting all the room left
--                                                       under the tabs; and the list's height (bodyHeight's)
--   DanceHudLayout.panelRise(screenH, margin, panelH, rise) -> number
--                                                       the panel's rise off the screen's middle: the disc's, kept so
--                                                       the panel stays ScreenMargin inside the top and bottom
--   DanceHudLayout.panelInset(inset, size, gap, rail) -> number
--                                                       the panel's right edge from the GUI's right edge: past its
--                                                       disc (the disc's `inset` and `size`) and past the whole disc
--                                                       rail (`rail`, its width from the GUI's right edge) by `gap`
--   DanceHudLayout.panelScale(hud, floor) -> number     the panel's own UIScale on top of the HUD's `hud`: the factor
--                                                       that lays the panel out at max(floor, hud), so its text and
--                                                       targets never draw under their reference size
--   DanceHudLayout.valueAt(fraction, min, max, step?) -> number     a slider's value at a fraction, snapped to step
--                                                       within min..max (smooth with no step)
--   DanceHudLayout.fractionOf(value, min, max) -> number            a value's place along the rail
--   DanceHudLayout.ticks(min, max, step) -> { number }  the values from min to max in steps (max included)
--   DanceHudLayout.fractions(values, min, max) -> { number }        each value's place along the rail
--   DanceHudLayout.sameList(a, b) -> boolean            two lists of numbers equal entry by entry (nil as empty)
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudLayout. Mirror of studio/club/client/DanceHudLayout.luau in the
-- project folder.
local DanceHudLayout = {}

export type Point = { X: number, Y: number, Z: number }
export type ClubBox = { clubMin: Point, clubMax: Point, vestMin: Point, vestMax: Point }
-- a grid cell: its row and first column (from 1) and the columns it spans
export type Place = { row: number, col: number, span: number }

function DanceHudLayout.inBox(x: number, y: number, z: number, lo: Point, hi: Point): boolean
	return x >= lo.X and x <= hi.X and y >= lo.Y and y <= hi.Y and z >= lo.Z and z <= hi.Z
end

function DanceHudLayout.inClub(x: number, y: number, z: number, club: ClubBox): boolean
	return DanceHudLayout.inBox(x, y, z, club.clubMin, club.clubMax)
		and not DanceHudLayout.inBox(x, y, z, club.vestMin, club.vestMax)
end

-- a point as plain numbers (a Vector3's X, Y and Z)
function DanceHudLayout.point(x: number, y: number, z: number): Point
	return { X = x, Y = y, Z = z }
end

function DanceHudLayout.contentWidth(panelW: number, border: number, pad: number, gutter: number): number
	return panelW - 2 * border - 2 * pad - gutter
end

function DanceHudLayout.columnWidth(contentW: number, columns: number, gap: number): number
	return (contentW - gap * (columns - 1)) / columns
end

function DanceHudLayout.scrollBarInset(padRight: number, gap: number, bar: number): number
	return padRight - gap - bar
end

function DanceHudLayout.flow(spans: { boolean }, columns: number): ({ Place }, number)
	local places: { Place } = {}
	local singles = 0
	for i, span in spans do
		if not span then
			places[i] = { row = singles // columns + 1, col = singles % columns + 1, span = 1 }
			singles += 1
		end
	end
	local row = math.ceil(singles / columns) -- the last row the singles take
	for i, span in spans do
		if span then
			row += 1
			places[i] = { row = row, col = 1, span = columns }
		end
	end
	return places, row
end

function DanceHudLayout.cellBox(
	place: Place,
	colW: number,
	rowH: number,
	gap: number,
	border: number
): (number, number, number, number)
	local x = (place.col - 1) * (colW + gap)
	local y = (place.row - 1) * (rowH + gap)
	local w = place.span * colW + (place.span - 1) * gap
	return x + border, y + border, w - 2 * border, rowH - 2 * border
end

function DanceHudLayout.gridHeight(rows: number, rowH: number, gap: number): number
	return math.max(0, rows * (rowH + gap) - gap)
end

function DanceHudLayout.scale(viewH: number, referenceH: number, minScale: number, maxScale: number): number
	return math.clamp(viewH / referenceH, minScale, maxScale)
end

function DanceHudLayout.bodyHeight(
	screenH: number,
	margin: number,
	stroke: number,
	headH: number,
	contentH: number,
	panelPad: number
): number
	local room = screenH - 2 * (margin + stroke)
	return math.max(0, math.min(contentH + panelPad, room - headH))
end

function DanceHudLayout.fit(
	screenH: number,
	margin: number,
	stroke: number,
	tabsH: number,
	dockH: number,
	gap: number,
	gridsH: number,
	pads: number,
	minBody: number
): (boolean, number)
	local headH = tabsH + gap + dockH
	local room = screenH - 2 * (margin + stroke)
	if room - headH >= minBody then
		return true, DanceHudLayout.bodyHeight(screenH, margin, stroke, headH, gridsH, pads)
	end
	return false, DanceHudLayout.bodyHeight(screenH, margin, stroke, tabsH, dockH + gap + gridsH, pads)
end

function DanceHudLayout.panelRise(screenH: number, margin: number, panelH: number, rise: number): number
	local reach = math.max(0, screenH / 2 - margin - panelH / 2) -- how far the panel's centre may stand off the middle
	return math.clamp(rise, -reach, reach)
end

function DanceHudLayout.panelInset(inset: number, size: number, gap: number, rail: number): number
	return math.max(inset + size, rail) + gap
end

function DanceHudLayout.panelScale(hud: number, floor: number): number
	return math.max(floor, hud) / hud
end

function DanceHudLayout.valueAt(fraction: number, min: number, max: number, step: number?): number
	if step ~= nil then
		return math.clamp(math.round(fraction * (max - min) / step) * step + min, min, max)
	end
	return fraction * (max - min) + min
end

function DanceHudLayout.fractionOf(value: number, min: number, max: number): number
	return (value - min) / (max - min)
end

function DanceHudLayout.ticks(min: number, max: number, step: number): { number }
	local out = {}
	local count = math.round((max - min) / step) -- whole steps: float error never adds or drops the last
	for i = 0, count do
		table.insert(out, min + i * step)
	end
	return out
end

function DanceHudLayout.fractions(values: { number }, min: number, max: number): { number }
	local out = table.create(#values)
	for i, v in values do
		out[i] = DanceHudLayout.fractionOf(v, min, max)
	end
	return out
end

function DanceHudLayout.sameList(a: { number }?, b: { number }?): boolean
	local x: { number } = if a ~= nil then a else {}
	local y: { number } = if b ~= nil then b else {}
	if #x ~= #y then
		return false
	end
	for i, v in x do
		if v ~= y[i] then
			return false
		end
	end
	return true
end

return table.freeze(DanceHudLayout)
