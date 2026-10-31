-- The lift HUD's arithmetic and every lift arrow (LiftClient, LiftBuild; docs/detail-notes/5o/lifts.md): pure Luau,
-- plain numbers (but draw, which makes the arrow's frames), so LiftClient and LiftBuild draw from it and the offline test
-- (studio/lifts/tests/hud.luau) measures it. Four parts:
--   the layout  the HUD's panel in the small or the desktop form, from Kit.Lifts.Hud's values (`p`, by those names) and
--               Kit.Display's spacing system (`d`, by its names), in GUI units: px at ReferenceHeight, which the
--               HUD's UIScale (scale()) turns into screen px;
--   the glyphs  the HUD's door symbols as round-ended bars (each a centre, a length and a rotation), drawn GlyphWeight
--               thick: no dots on screen;
--   the arrow   the one lift arrow (brief 26 item 6): a solid triangle with softly rounded corners (Kit.Display's
--               ArrowAspect and ArrowRound) as full-round pills and rows (triangle), drawn as GUI frames (draw) on the
--               HUD, the landing and car displays, the call LEDs and the call buttons;
--   the motion  every arrow's glide and fade while its car rides (glide), the car number's pulse (pulse), and the 3D
--               displays' floor readout (floor).
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftGui (ServerScriptService.DalbitLifts.LiftBuild requires it too).
-- Mirror of studio/lifts/client/LiftGui.luau in the project folder.
local LiftGui = {}

-- ---------------------------------------------------------------- the layout
export type Layout = {
	columns: number, -- the floor buttons' columns
	rows: number, -- their rows
	cellW: number, -- a floor button's width (every floor button's); its height is ChipHeight
	gridW: number, -- the floors' grid: columns of buttons RowGap apart, and the title's and the door row's width
	floorsH: number, -- the grid's height: its rows RowGap apart
	doorW: number, -- a door button's width: half the grid's less half a RowGap
	panelW: number, -- the panel, PanelPadding round the grid
	panelH: number, -- PanelPadding, the title, SectionGap, the grid, SectionGap, the door row, PanelPadding
	arrow: number, -- the title arrow's height, its glide inside the title row's height
	arrowW: number, -- its width (LiftGui.width)
	door: number, -- a door symbol's height: a RowGap clear of its button's top and bottom
}

-- whether a usable height (px, under the topbar's inset) takes the small layout: under SmallBelow (an unmeasured 0
-- counts as not small)
function LiftGui.isSmall(usable: number, p): boolean
	return usable > 0 and usable < p.SmallBelow
end

-- the HUD's scale for a viewport `viewH` px tall: its share of ReferenceHeight, within MinScale..MaxScale (the house
-- HUDs' one scale)
function LiftGui.scale(viewH: number, d): number
	return math.clamp(viewH / d.ReferenceHeight, d.MinScale, d.MaxScale)
end

-- `w` rounded up to the spacing system's Unit
local function onGrid(w: number, d): number
	return math.ceil(w / d.Unit - 1e-9) * d.Unit
end

-- The panel's layout for `floors` floors in the small or the desktop form, with numberW and nameW the widest floor
-- number and English name at ChipTextSize (GUI units, measured by the client).
function LiftGui.layout(small: boolean, floors: number, numberW: number, nameW: number, p, d): Layout
	local columns = if small then p.SmallColumns else p.FloorColumns
	local rows = math.ceil(floors / columns)
	local cellW = onGrid(d.ChipPaddingX + numberW + d.RowGap + nameW + d.ChipPaddingX, d)
	local gridW = columns * cellW + (columns - 1) * d.RowGap
	local floorsH = rows * d.ChipHeight + (rows - 1) * d.RowGap
	return {
		columns = columns,
		rows = rows,
		cellW = cellW,
		gridW = gridW,
		floorsH = floorsH,
		doorW = (gridW - d.RowGap) / 2,
		panelW = gridW + 2 * d.PanelPadding,
		panelH = 2 * d.PanelPadding + d.ChipHeight + d.SectionGap + floorsH + d.SectionGap + d.ChipHeight,
		arrow = d.ChipHeight / (1 + d.ArrowGlide),
		arrowW = LiftGui.width(d.ChipHeight / (1 + d.ArrowGlide), d),
		door = d.ChipHeight - 2 * d.RowGap,
	}
end

-- Slot s's (1 is the highest floor) place in the floors' grid, filled row by row: its left and top (GUI units from
-- the grid's top left), and its size.
function LiftGui.slot(l: Layout, s: number, d): (number, number, number, number)
	local row, col = (s - 1) // l.columns, (s - 1) % l.columns
	return col * (l.cellW + d.RowGap), row * (d.ChipHeight + d.RowGap), l.cellW, d.ChipHeight
end

-- The panel on a screen: viewH the viewport's height (px; the scale), usable and width the ScreenGui's size under the
-- topbar's inset (px). Returns the scale, the layout and the panel's left and top in GUI units from the usable
-- screen's top left (the screen is usable / scale units tall): ScreenMargin in from its Side; centred in the height,
-- or in the small layout its bottom SmallBottom of the height up; never nearer the top or the bottom than
-- ScreenMargin.
function LiftGui.place(viewH: number, usable: number, width: number, floors: number, numberW: number, nameW: number,
	p, d)
	local s = LiftGui.scale(viewH, d)
	local small = LiftGui.isSmall(usable, p)
	local l = LiftGui.layout(small, floors, numberW, nameW, p, d)
	local screenW, screenH = width / s, usable / s
	local left = if p.Side == "Right" then screenW - d.ScreenMargin - l.panelW else d.ScreenMargin
	local top = if small then screenH * (1 - p.SmallBottom) - l.panelH else (screenH - l.panelH) / 2
	top = math.max(d.ScreenMargin, math.min(top, screenH - d.ScreenMargin - l.panelH))
	return { scale = s, small = small, layout = l, left = left, top = top, screenW = screenW, screenH = screenH }
end

-- ---------------------------------------------------------------- the glyphs
-- A bar: its centre (x, y) from the glyph's centre, its length (round ends included) and its rotation (degrees,
-- clockwise from horizontal); GlyphWeight thick, fully round (a Frame with a UICorner of half its height).
export type Bar = { x: number, y: number, length: number, rotation: number }

-- bars turned `angle` degrees clockwise about the glyph's centre
local function turn(bars: { Bar }, angle: number): { Bar }
	local r = math.rad(angle)
	local c, s = math.cos(r), math.sin(r)
	local out = {}
	for _, b in bars do
		table.insert(out, { x = b.x * c - b.y * s, y = b.x * s + b.y * c, length = b.length, rotation = b.rotation + angle })
	end
	return out
end

-- the clockwise turn from pointing up to pointing `way` ("Up", "Right", "Down" or "Left")
local WAY = { Up = 0, Right = 90, Down = 180, Left = 270 }

-- A chevron `span` across, pointing `way`, its arms at 45 degrees (so span / 2 deep), centred on (cx, cy) once
-- pointing up: each arm from the tip to an end, its round caps centred on both, `weight` thick.
local function chevron(span: number, weight: number, cx: number, cy: number): { Bar }
	local depth = span / 2
	local arm = math.sqrt(2) * depth + weight
	return {
		{ x = cx - span / 4, y = cy, length = arm, rotation = -45 },
		{ x = cx + span / 4, y = cy, length = arm, rotation = 45 },
	}
end

-- A door symbol `size` tall: a centre bar with a chevron each side, `weight` clear of it, pointing out from it (open)
-- or in to it (close). Returns the bars and the symbol's width.
function LiftGui.door(size: number, weight: number, open: boolean): ({ Bar }, number)
	local g = size - weight
	local depth = g / 2
	local bars = { { x = 0, y = 0, length = g + weight, rotation = 90 } }
	-- each chevron's middle, from the bar: past the bar's half weight, a weight's gap, and the chevron's cap, half its
	-- depth on
	local cx = weight / 2 + weight + weight / 2 + depth / 2
	for _, side in { -1, 1 } do
		local way = if (side > 0) == open then "Right" else "Left"
		for _, b in turn(chevron(g, weight, 0, 0), WAY[way]) do
			table.insert(bars, { x = b.x + side * cx, y = b.y, length = b.length, rotation = b.rotation })
		end
	end
	return bars, 2 * (cx + depth / 2 + weight / 2)
end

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
function LiftGui.width(h: number, d): number
	local r = d.ArrowRound * h
	return d.ArrowAspect * (h - 2 * r) + 2 * r
end

-- The arrow h tall pointing dir (1 up, -1 down), from Kit.Display's ArrowAspect and ArrowRound (`d`, by those names):
-- its box exactly (width(h) by h, its centre the origin), its pills and its rows.
function LiftGui.triangle(h: number, dir: number, d): Triangle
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
		frame("Row", row.x, row.y, row.w, row.h, 0)
	end
	for _, pill in tri.pills do
		local f = frame("Pill", pill.x, pill.y, pill.length, pill.thickness, 0.5)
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
function LiftGui.pulse(t: number, calm: boolean, d): number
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

return LiftGui
