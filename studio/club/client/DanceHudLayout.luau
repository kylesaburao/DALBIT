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
--   DanceHudLayout.tabWidth(trackW, border, pad, tabs, gap) -> number
--                                                       one of `tabs` equal tabs inside a tab track trackW wide: its ring
--                                                       and its padding each side, gap between tabs
--   DanceHudLayout.trackHeight(tabH, border, pad) -> number   a one-row tab track: a tab, its padding and its ring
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
--   DanceHudLayout.panelRise(screenH, margin, panelH, rise) -> number
--                                                       the panel's rise off the screen's middle: the disc's, kept so
--                                                       the panel stays ScreenMargin inside the top and bottom
--   DanceHudLayout.fraction(x, left, width) -> number   where x falls along a rail, 0..1
--   DanceHudLayout.valueAt(fraction, min, max, step?) -> number     a slider's value at a fraction, snapped to step
--                                                       within min..max (smooth with no step)
--   DanceHudLayout.fractionOf(value, min, max) -> number            a value's place along the rail
--   DanceHudLayout.along(fraction, knob) -> (number, number)       a rail's knob centre (and its fill's end) at a
--                                                       fraction, as a UDim's scale and offset: the knob stays whole
--                                                       inside the rail, its centre knob / 2 in from each end
--   DanceHudLayout.railFraction(x, left, width, knob) -> number     where x falls between the knob's two end centres
--   DanceHudLayout.ticks(min, max, step) -> { number }  the values from min to max in steps (max included)
--   DanceHudLayout.tickPlace(i, n, fraction, knob) -> Tick          a rail label's place: the first pinned to the
--                                                       rail's left, the last to its right, the rest centred on their
--                                                       value's knob centre
--   DanceHudLayout.thumbX(on, innerW, innerH, thumb) -> number      a switch thumb's left inside its ring: as far in
--                                                       from the left (off) or the right (on) as from the top
--   DanceHudLayout.LOCK, DanceHudLayout.ICON_GRID       the spec's lock glyph on its grid square
--   DanceHudLayout.lockParts(size) -> LockParts         its body and shackle boxes (the lines' centres) at `size` px
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudLayout. Mirror of studio/club/client/DanceHudLayout.luau in the
-- project folder.
local DanceHudLayout = {}

export type Point = { X: number, Y: number, Z: number }
export type ClubBox = { clubMin: Point, clubMax: Point, vestMin: Point, vestMax: Point }
-- a grid cell: its row and first column (from 1) and the columns it spans
export type Place = { row: number, col: number, span: number }
-- a rail label's place: its UDim's scale and offset along the rail and its AnchorPoint's X
export type Tick = { scale: number, offset: number, anchor: number }
-- a box on the lock glyph's grid, and a corner radius
export type Box = { x: number, y: number, w: number, h: number, r: number }
export type LockParts = { body: Box, shackle: Box }

-- The spec's lock glyph (docs/ui-spec/moonlight-hud panels' lock: source/generator/kit.py ICONS.lock) on its
-- ICON_GRID square: a rounded body and, over it, a shackle arc whose legs meet the body's top. The shackle is drawn as
-- a box rounded to its half width, its lower half hidden behind the body. Replace with b3's shared HudIcons lock when
-- it lands.
DanceHudLayout.ICON_GRID = 24
DanceHudLayout.LOCK = table.freeze({
	body = table.freeze({ x = 5.5, y = 10.5, w = 13, h = 9.5, r = 2 }),
	shackle = table.freeze({ x = 8.5, y = 4.5, w = 7, h = 9.5, r = 3.5 }),
})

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

function DanceHudLayout.tabWidth(trackW: number, border: number, pad: number, tabs: number, gap: number): number
	return (trackW - 2 * (border + pad) - gap * (tabs - 1)) / tabs
end

function DanceHudLayout.trackHeight(tabH: number, border: number, pad: number): number
	return tabH + 2 * (border + pad)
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

function DanceHudLayout.panelRise(screenH: number, margin: number, panelH: number, rise: number): number
	local reach = math.max(0, screenH / 2 - margin - panelH / 2) -- how far the panel's centre may stand off the middle
	return math.clamp(rise, -reach, reach)
end

function DanceHudLayout.fraction(x: number, left: number, width: number): number
	return math.clamp((x - left) / math.max(width, 1), 0, 1)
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

function DanceHudLayout.along(fraction: number, knob: number): (number, number)
	return fraction, knob / 2 - knob * fraction
end

function DanceHudLayout.railFraction(x: number, left: number, width: number, knob: number): number
	return DanceHudLayout.fraction(x, left + knob / 2, width - knob)
end

function DanceHudLayout.ticks(min: number, max: number, step: number): { number }
	local out = {}
	local count = math.round((max - min) / step) -- whole steps: float error never adds or drops the last
	for i = 0, count do
		table.insert(out, min + i * step)
	end
	return out
end

function DanceHudLayout.tickPlace(i: number, n: number, fraction: number, knob: number): Tick
	if i == 1 then
		return { scale = 0, offset = 0, anchor = 0 }
	elseif i == n then
		return { scale = 1, offset = 0, anchor = 1 }
	end
	local scale, offset = DanceHudLayout.along(fraction, knob)
	return { scale = scale, offset = offset, anchor = 0.5 }
end

function DanceHudLayout.thumbX(on: boolean, innerW: number, innerH: number, thumb: number): number
	local inset = (innerH - thumb) / 2
	return if on then innerW - inset - thumb else inset
end

-- a glyph box scaled from the grid by k
local function scaled(b: Box, k: number): Box
	return { x = b.x * k, y = b.y * k, w = b.w * k, h = b.h * k, r = b.r * k }
end

function DanceHudLayout.lockParts(size: number): LockParts
	local k = size / DanceHudLayout.ICON_GRID
	return { body = scaled(DanceHudLayout.LOCK.body, k), shackle = scaled(DanceHudLayout.LOCK.shackle, k) }
end

return table.freeze(DanceHudLayout)
