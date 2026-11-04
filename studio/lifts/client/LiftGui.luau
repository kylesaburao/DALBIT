--!strict
-- Every lift arrow and the 3D displays' arithmetic (LiftClient, LiftBuild; docs/detail-notes/5o/lifts.md): pure Luau,
-- plain numbers (but draw, which makes the arrow's frames), so LiftClient and LiftBuild draw from it and the offline test
-- (studio/lifts/tests/hud.luau) measures it. The HUD's own layout is LiftHudLayout's. Three parts:
--   the arrow   the one lift arrow (brief 26 item 6): a solid triangle with softly rounded corners (Kit.Display's
--               ArrowAspect and ArrowRound) as full-round pills and rows (triangle), drawn as GUI frames (draw) on the
--               HUD, the landing and car displays, the call LEDs and the call buttons;
--   the motion  every arrow's glide and fade while its car rides (glide), the car number's pulse (pulse), and the 3D
--               displays' floor readout (floor);
--   the rows    the 3D displays' and the call LEDs' one-row layouts (displayRow, ledRows) from measured text widths.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftGui (ServerScriptService.DalbitLifts.LiftBuild requires it too).
-- Its own names: LiftGui.Align (a Piece's align: an Enum.TextXAlignment's
-- name) and LiftGui.Frame (the arrow's frames' names, draw's); ledAt's attribute prefixes.
-- Mirror of studio/lifts/client/LiftGui.luau in the project folder.
local LiftGui = {}

LiftGui.Align = table.freeze({ Left = "Left", Right = "Right" })
LiftGui.Frame = table.freeze({ Row = "Row", Pill = "Pill" })
local LED_AT = table.freeze({ Arrow = "ArrowAt_", Number = "NumberAt_" })

-- Kit.Display's values LiftGui reads (the house spacing system, the arrow, the glide and the pulse), by those names
export type Look = {
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	Unit: number,
	ChipPaddingX: number,
	ChipHeight: number,
	RowGap: number,
	PanelPadding: number,
	SectionGap: number,
	ScreenMargin: number,
	ArrowGlide: number,
	ArrowAspect: number,
	ArrowRound: number,
	CarPulse: number,
	CarPulseDim: number,
}
-- Kit.Lifts.Display's values the rows read: the spacing (px of the displays' SurfaceGui), the type's shares, the face's
-- cap height and descent (shares of TextSize), the largest TextSize, the units
export type DisplaySpec = {
	margin: number,
	pad: number,
	ruleGap: number,
	unitGap: number,
	space: number,
	type: { car: number, figure: number, unit: number, names: number },
	cap: number,
	descent: number,
	textMax: number,
	CarUnit: string,
	FloorUnit: string,
}
-- Kit.Lifts.CallPanel.led's spacing (the displays' px)
export type LedSpec = { margin: number, rowGap: number, space: number }
-- Kit.Lifts.Display.estimate: each character class's em share
export type WidthModel = {
	hangul: number,
	space: number,
	digit: number,
	wide: number,
	wideLetters: string,
	cap: number,
	other: number,
}
-- the widest texts' widths per px of TextSize (rowWidths', displayRow's w)
export type Widths = { car: number, carUnit: number, figure: number, floorUnit: number, names: number }
-- a floor's record in Kit.Lifts.Floors (or a tower bank's), as the rows read it: label is the figure its displays
-- show, the key where it has none
export type FloorNames = { n: number, ko: string, en: string, label: string? }

-- ---------------------------------------------------------------- the arrow
-- The arrow is the Minkowski sum of a sharp triangle and a disc of radius r (ArrowRound of its height): every point
-- within r of the sharp triangle. So it is drawn as three full-round pills, each 2r thick along one of the sharp
-- triangle's edges with its round ends' centres on the edge's corners (their ends are the shape's corner arcs, their
-- outer sides its flat sides), and rows filling the sharp triangle. Each row runs from its top down to the base, as wide
-- as the triangle at its top, so it stands inside the triangle; the rows' tops are at most r apart, so the slivers
-- between a row and the sloping edges lie within r of an edge, under a pill. Every frame is opaque and one colour, so
-- the overlaps never show: a fade is a change of colour (toward the field), never of transparency. The pills are rotated
-- frames with UICorners; the rows' edges all lie inside the shape.
export type Pill = { x: number, y: number, length: number, thickness: number, rotation: number } -- its centre (from
-- the shape's centre, y down), its length (round ends included) and thickness, its rotation (degrees clockwise)
export type Row = { x: number, y: number, w: number, h: number } -- its top left from the shape's centre (y down)
export type Triangle = {
	w: number, -- the shape's box: the arrow's width ...
	h: number, -- ... and height
	r: number, -- the corners' radius
	corners: { { number } }, -- the sharp triangle's corners { x, y } from the centre: the tip, then the base's ends
	pills: { Pill },
	rows: { Row },
}

-- the arrow's width at height h: the sharp triangle's (ArrowAspect of its height, which is h less the corners' 2r) and
-- the corners' 2r
function LiftGui.width(h: number, d: Look): number
	local r = d.ArrowRound * h
	return d.ArrowAspect * (h - 2 * r) + 2 * r
end

-- The arrow h tall pointing dir (1 up, -1 down), from Kit.Display's ArrowAspect and ArrowRound (`d`, by those names):
-- its box exactly (width(h) by h, its centre the origin), its pills and its rows.
function LiftGui.triangle(h: number, dir: number, d: Look): Triangle
	local r = d.ArrowRound * h
	local hi = h - 2 * r -- the sharp triangle's height
	assert(hi > 0, "LiftGui.triangle: ArrowRound leaves no triangle")
	local wi = d.ArrowAspect * hi
	local s = if dir < 0 then -1 else 1 -- the tip's side: up (y negative) for 1
	local tip, a, b = { 0, -s * hi / 2 }, { -wi / 2, s * hi / 2 }, { wi / 2, s * hi / 2 }
	local pills = {}
	for _, edge in { { tip, a }, { tip, b }, { a, b } } do
		local p, q = edge[1], edge[2]
		local dx, dy = q[1] - p[1], q[2] - p[2]
		table.insert(pills, {
			x = (p[1] + q[1]) / 2,
			y = (p[2] + q[2]) / 2,
			length = math.sqrt(dx * dx + dy * dy) + 2 * r,
			thickness = 2 * r,
			rotation = math.deg(math.atan2(dy, dx)),
		})
	end
	-- the rows' tops: n bands of the sharp triangle's height, none over r (less a rounding hair, so a height an exact
	-- multiple of r takes no extra band); the first band's top is the tip (no width)
	local n = math.ceil(hi / r - 1e-9)
	local rows = {}
	for k = 1, n - 1 do
		local depth = k * hi / n -- from the tip
		local w = wi * depth / hi
		local y = if s > 0 then -hi / 2 + depth else -hi / 2 -- down: from the base (now the top) to the row's depth
		table.insert(rows, { x = -w / 2, y = y, w = w, h = hi - depth })
	end
	return { w = 2 * r + wi, h = h, r = r, corners = { tip, a, b }, pills = pills, rows = rows }
end

-- Draws triangle tri into parent (a frame tri.w by tri.h, or of that aspect: every frame is sized as shares of it, so
-- it scales with the parent) in color: a frame per pill (rotated, a full-round UICorner) and per row, opaque, no border.
-- Returns the frames, for paint.
function LiftGui.draw(parent: GuiObject, tri: Triangle, color: Color3): { Frame }
	local frames = {}
	local function frame(name: string, x: number, y: number, w: number, h: number, anchor: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(anchor, anchor)
		f.Position = UDim2.fromScale(0.5 + x / tri.w, 0.5 + y / tri.h)
		f.Size = UDim2.fromScale(w / tri.w, h / tri.h)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 0
		f.BorderSizePixel = 0
		f.Parent = parent
		table.insert(frames, f)
		return f
	end
	for _, row in tri.rows do
		frame(LiftGui.Frame.Row, row.x, row.y, row.w, row.h, 0)
	end
	for _, pill in tri.pills do
		local f = frame(LiftGui.Frame.Pill, pill.x, pill.y, pill.length, pill.thickness, 0.5)
		f.Rotation = pill.rotation
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0) -- full round: the ends' radius is half the thickness, r
		c.Parent = f
	end
	return frames
end

-- the arrow's frames (draw's) in color, each set only when it changes
function LiftGui.paint(frames: { Frame }, color: Color3)
	for _, f in frames do
		if f.BackgroundColor3 ~= color then
			f.BackgroundColor3 = color
		end
	end
end

-- ---------------------------------------------------------------- the motion
-- An arrow's glide at server time t: its offset from its resting place, a share of its height (positive down), and how
-- lit it is (1 full, 0 gone: a share of the way from its field's colour to its ink). dir is the car's direction (1 up,
-- -1 down); moving (the car rides, and the player has not asked for reduce motion), each `period` (the cycle on the
-- clock t, so every arrow glides together) it slides `glide` of its height in its direction, centred on its rest, lit
-- by a sine: from nothing at the start, full at the middle, to nothing at the end. Still, it rests in place, full.
function LiftGui.glide(t: number, dir: number, moving: boolean, period: number, glide: number): (number, number)
	if not moving or dir == 0 then
		return 0, 1
	end
	local f = (t % period) / period
	return -math.sign(dir) * glide * (f - 0.5), math.sin(math.pi * f)
end

-- The car number's pulse at server time t while its car comes to a hall call (Kit.Display's CarPulse and CarPulseDim,
-- `d` by those names): its ink's share (1 full, 1 - CarPulseDim at the dim end), a cosine from full each CarPulse on
-- the clock; steady at full when calm (reduce motion).
function LiftGui.pulse(t: number, calm: boolean, d: Look): number
	if calm then
		return 1
	end
	return 1 - d.CarPulseDim * (1 - math.cos(2 * math.pi * t / d.CarPulse)) / 2
end

-- The 3D displays' floor readout for counter label (a floor key, or a number the ride's counter passes): the figure,
-- and unit (Kit.Lifts.Display.FloorUnit) after a numeral, none after a letter (G).
function LiftGui.floor(label: string, unit: string): (string, string)
	if string.match(label, "^%d+$") then
		return label, unit
	end
	return label, ""
end

-- ---------------------------------------------------------------- the rows
-- Every lift display is one row (brief 26 item 9; the world-display rule in docs/ops/rules.md), laid out here from the
-- texts' widths, each a width per px of TextSize (LiftBuild.measure: TextService's, or estimate's model where it cannot
-- measure), in the SurfaceGui's px. A text label stands bottom-aligned in a box its TextSize tall, so its baseline is
-- the face's descent of its size over the box's foot: boxes placed so, every text of a row shares one baseline. A
-- text's ink: a figure (digits and capitals: a floor's figure, a car's number) stands on the baseline up to the face's
-- cap height; any other text (the units, the names) takes its whole line, descent included. A text's box is its width
-- rounded up to a whole px (textBox), as the engine's TextBounds is, so the drawn text never outgrows it.

-- a text's box width, px: its width (per px of TextSize) at size, rounded up to a whole px as TextBounds rounds it
function LiftGui.textBox(width: number, size: number): number
	return math.ceil(width * size - 1e-9)
end

-- the floor's names on a display: Korean then English, one text
function LiftGui.names(ko: string, en: string): string
	return ko .. " " .. en
end

-- whether text is a figure (digits and capitals only), whose ink stands on the baseline
function LiftGui.isFigure(text: string): boolean
	return string.match(text, "^[%d%u]+$") ~= nil
end

-- the Unicode block of the Hangul syllables (the standard's fixed range, not a choice)
local HANGUL_FIRST, HANGUL_LAST = 0xAC00, 0xD7A3

-- text's width per px of TextSize in the width model m (Kit.Lifts.Display.estimate): each character its class's em
-- share
function LiftGui.estimate(text: string, m: WidthModel): number
	local w = 0
	for _, code in utf8.codes(text) do
		local c = utf8.char(code)
		if code >= HANGUL_FIRST and code <= HANGUL_LAST then
			w += m.hangul
		elseif c == " " then
			w += m.space
		elseif string.match(c, "^%d$") then
			w += m.digit
		elseif string.find(m.wideLetters, c, 1, true) then
			w += m.wide
		elseif string.match(c, "^%u$") then
			w += m.cap
		else
			w += m.other
		end
	end
	return w
end

-- the figure a floor shows: its label, or its key where it has none (Moonlight's floors show their keys)
function LiftGui.figureOf(key: string, label: string?): string
	return if label ~= nil then label else key
end

-- Every figure a display may show over floors keys (numberOf: a key's counter number; figureOf: a key's figure, the
-- key itself when nil): each counter number from the lowest's to the highest's as a ride passes it, a live floor's
-- figure for its own number (LiftClient's readout)
function LiftGui.figures(keys: { string }, numberOf: (string) -> number, figureOf: ((string) -> string)?): { string }
	local lo, hi, key = math.huge, -math.huge, {}
	for _, k in keys do
		local n = numberOf(k)
		lo, hi, key[n] = math.min(lo, n), math.max(hi, n), if figureOf ~= nil then figureOf(k) else k
	end
	local out = {}
	for n = lo, hi do
		table.insert(out, key[n] or tostring(n))
	end
	return out
end

-- a figure's width per px of TextSize (widthOf: a text's): a numeral its digits' (each measured alone: the face's lining
-- figures, unkerned), so every number a ride passes is sized from ten measures; any other its own
function LiftGui.figureWidth(text: string, widthOf: (string) -> number): number
	if not string.match(text, "^%d+$") then
		return widthOf(text)
	end
	local w = 0
	for c in string.gmatch(text, "%d") do
		w += widthOf(c)
	end
	return w
end

-- The texts' widths a display's row is laid out from (displayRow's w), per px of TextSize (widthOf: a text's, in the
-- label face), over keys (a bank's live floor keys) of floors (Kit.Lifts.Floors, or a tower bank's: each key's ko,
-- en, counter number n and figure label):
-- the widest car number of numbers (Kit.Lifts.Numbers: every car's), units' CarUnit (Kit.Lifts.Display), the widest
-- figure a ride passes (figures), units' FloorUnit and the widest names
function LiftGui.rowWidths(
	keys: { string },
	floors: { [string]: FloorNames },
	numbers: { [string]: string },
	units: DisplaySpec,
	widthOf: (string) -> number
): Widths
	local car, figure, names = 0, 0, 0
	for _, number in numbers do
		car = math.max(car, widthOf(number))
	end
	for _, text in
		LiftGui.figures(keys, function(key)
			return floors[key].n
		end, function(key)
			return LiftGui.figureOf(key, floors[key].label)
		end)
	do
		figure = math.max(figure, LiftGui.figureWidth(text, widthOf))
	end
	for _, key in keys do
		names = math.max(names, widthOf(LiftGui.names(floors[key].ko, floors[key].en)))
	end
	return {
		car = car,
		carUnit = widthOf(units.CarUnit),
		figure = figure,
		floorUnit = widthOf(units.FloorUnit),
		names = names,
	}
end

export type Box = { x: number, y: number, w: number, h: number } -- px from the screen's (or the line's) top left
-- a text's label: its box, its TextSize and its TextXAlignment's name
export type Piece = { x: number, y: number, w: number, h: number, size: number, align: string }
export type DisplayRow = {
	car: Piece, -- the car's number, right in its column (the widest number's)
	carUnit: Piece, -- CarUnit, after it
	rule: Box,
	arrowBox: Box, -- the arrow's box: its column, (1 + ArrowGlide) of the arrow's height, centred on the figures' middle
	arrow: number, -- the arrow's height: its figures' (cap of the figure's size)
	number: Piece, -- the floor's figure, right in its column (the widest figure's)
	unit: Piece, -- FloorUnit, after it
	name: Piece, -- the names, left in their column (the widest names')
	baseline: number, -- the one baseline, px from the top
	sizes: { car: number, figure: number, unit: number, names: number }, -- the TextSizes, whole px
	left: number, -- the row's ends: the car's section's outer edge ...
	right: number, -- ... and the floor's
}

-- A lift display's row on a screen W by H px (the SurfaceGui's), the rule `rule` px wide, from the widest texts' widths
-- per px of TextSize (w: car, carUnit, figure, floorUnit, names), Kit.Display (`d`: the arrow) and Kit.Lifts.Display
-- (`s`: the spacing, type, cap, descent, textMax). Left to right: margin; the car's section (pad, the car's number,
-- unitGap, CarUnit, pad); ruleGap, the rule, ruleGap; the floor's section (pad, the arrow's column, space, the figure,
-- unitGap, FloorUnit, space, the names, pad); margin. The type is one scale k, each size its share (s.type) of k in
-- whole px: k as large as lets the row fit the width, its ink (the arrow's glide included) the height inside margin
-- and pad, and the largest size textMax, less a px for each text's box (textBox rounds each up by under one). The row
-- starts margin from the screen's left, so the car's side and the floor's are as far from the rule whatever the
-- screen's spare width, which falls after the names (inside the right margin); its ink is centred down the screen; the
-- rule runs the sections' height, margin from the top and the foot.
function LiftGui.displayRow(w: Widths, W: number, H: number, rule: number, d: Look, s: DisplaySpec): DisplayRow
	local t, cap, descent = s.type, s.cap, s.descent
	-- the ink over and under the baseline at sizes car, figure and small (the units' and the names')
	local function ink(car: number, figure: number, small: number): (number, number)
		local a = cap * figure -- the arrow's height; its box's centre a / 2 over the baseline
		local half = a * (1 + d.ArrowGlide) / 2
		return math.max(cap * car, cap * figure, (1 - descent) * small, a / 2 + half),
			math.max(descent * small, half - a / 2)
	end
	local texts = 5 -- the row's text boxes (car, CarUnit, figure, FloorUnit, names), each up to a px over its width
	local fixed = 2 * s.margin + 4 * s.pad + 2 * s.ruleGap + rule + 2 * s.unitGap + 2 * s.space + texts
	local perK = w.car * t.car
		+ w.carUnit * t.unit
		+ LiftGui.width(cap * t.figure, d)
		+ w.figure * t.figure
		+ w.floorUnit * t.unit
		+ w.names * t.names
	local over, under = ink(t.car, t.figure, math.max(t.unit, t.names))
	local k = math.min(
		(W - fixed) / perK,
		(H - 2 * (s.margin + s.pad)) / (over + under),
		s.textMax / math.max(t.car, t.figure, t.unit, t.names)
	)
	local sizes = {
		car = math.floor(t.car * k),
		figure = math.floor(t.figure * k),
		unit = math.floor(t.unit * k),
		names = math.floor(t.names * k),
	}
	assert(math.min(sizes.car, sizes.figure, sizes.unit, sizes.names) > 0, "LiftGui.displayRow: no room for the row")
	local a = cap * sizes.figure
	local aw = LiftGui.width(a, d)
	local box = LiftGui.textBox
	local cw, cuw = box(w.car, sizes.car), box(w.carUnit, sizes.unit)
	local fw, fuw, nw = box(w.figure, sizes.figure), box(w.floorUnit, sizes.unit), box(w.names, sizes.names)
	over, under = ink(sizes.car, sizes.figure, math.max(sizes.unit, sizes.names))
	local baseline = (H - (over + under)) / 2 + over
	local function text(x: number, width: number, size: number, align: string): Piece
		return { x = x, y = baseline + descent * size - size, w = width, h = size, size = size, align = align }
	end
	local left = s.margin
	local x = left + s.pad
	local car = text(x, cw, sizes.car, LiftGui.Align.Right)
	x += cw + s.unitGap
	local carUnit = text(x, cuw, sizes.unit, LiftGui.Align.Left)
	x += cuw + s.pad + s.ruleGap
	local ruleBox = { x = x, y = s.margin, w = rule, h = H - 2 * s.margin }
	x += rule + s.ruleGap + s.pad
	local tall = a * (1 + d.ArrowGlide)
	local arrowBox = { x = x, y = baseline - a / 2 - tall / 2, w = aw, h = tall }
	x += aw + s.space
	local number = text(x, fw, sizes.figure, LiftGui.Align.Right)
	x += fw + s.unitGap
	local unit = text(x, fuw, sizes.unit, LiftGui.Align.Left)
	x += fuw + s.space
	local name = text(x, nw, sizes.names, LiftGui.Align.Left)
	x += nw + s.pad
	return {
		car = car,
		carUnit = carUnit,
		rule = ruleBox,
		arrowBox = arrowBox,
		arrow = a,
		number = number,
		unit = unit,
		name = name,
		baseline = baseline,
		sizes = sizes,
		left = left,
		right = x,
	}
end

export type LedRows = {
	size: number, -- the numbers' TextSize, whole px
	rowH: number, -- a line's height: the digits' ink (cap of size), the arrow's height
	gap: number, -- between the two lines
	arrow: Box, -- the arrow's box in its line
	number: Piece, -- the number's label in its line, its column the widest number's box, its baseline the line's foot
	space: number, -- between the arrow and the number
}

-- A call LED window's lines on a screen W by H px (the SurfaceGui's), room for slots lines (Kit.Lifts.Ways' count), from
-- the widest car number's width per px of TextSize (numberW, in the LED's face); px is the SurfaceGui's px per the
-- displays' (its pps over Kit.Lifts.Display.pps: led's spacing is in the displays' px, one length in studs), with
-- Kit.Display (`d`), led (Kit.Lifts.CallPanel.led: margin, rowGap, space) and Kit.Lifts.Display (`s`: cap, descent,
-- textMax). Each line: the arrow, as tall as the digits, space, the number. The digits as large as lets slots lines
-- fit the height inside margin with rowGap between, and a line the width inside margin (less a px: the number's box
-- rounds up by under one); each line's content centred across by ledLine for the number it shows.
function LiftGui.ledRows(
	numberW: number,
	W: number,
	H: number,
	slots: number,
	px: number,
	d: Look,
	led: LedSpec,
	s: DisplaySpec
): LedRows
	local margin, gap, space = led.margin * px, led.rowGap * px, led.space * px
	local cap = s.cap
	local size = math.floor(
		math.min(
			(H - 2 * margin - (slots - 1) * gap) / slots / cap,
			(W - 2 * margin - space - 1) / (LiftGui.width(cap, d) + numberW),
			s.textMax
		)
	) -- 1: the px textBox may add
	assert(size > 0, "LiftGui.ledRows: no room for a line")
	local a = cap * size
	local aw = LiftGui.width(a, d)
	local nw = LiftGui.textBox(numberW, size)
	local x = (W - (aw + space + nw)) / 2
	return {
		size = size,
		rowH = a,
		gap = gap,
		arrow = { x = x, y = 0, w = aw, h = a },
		number = {
			x = x + aw + space,
			y = a + s.descent * size - size,
			w = nw,
			h = size,
			size = size,
			align = LiftGui.Align.Left,
		},
		space = space,
	}
end

-- A line's content centred across an LED window W px wide for the number it shows, numberW its width per px of
-- TextSize (0 for none: the arrow alone, while the call waits for a car): the arrow's left and the number's, px
function LiftGui.ledLine(l: LedRows, numberW: number, W: number): (number, number)
	local nw = LiftGui.textBox(numberW, l.size)
	local content = l.arrow.w + (if nw > 0 then l.space + nw else 0)
	local x = (W - content) / 2
	return x, x + l.arrow.w + l.space
end

-- The attributes of an LED line (LiftBuild writes them on the line's frame, LiftClient reads them as it shows a number):
-- the arrow's and the number's places (Vector2 shares of the line, ledLine's) for text, a car's number or "" (none)
function LiftGui.ledAt(text: string): (string, string)
	return LED_AT.Arrow .. text, LED_AT.Number .. text
end

-- line k's top (1 the highest) of n lines shown in an LED window H px tall: the lines centred down it
function LiftGui.ledTop(l: LedRows, k: number, n: number, H: number): number
	return (H - (n * l.rowH + (n - 1) * l.gap)) / 2 + (k - 1) * (l.rowH + l.gap)
end

return LiftGui
