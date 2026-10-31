-- The lift HUD's arithmetic and the 3D displays' arrow (LiftClient; docs/detail-notes/5o/lifts.md): pure Luau, plain
-- numbers, so LiftClient draws from it and the offline test (studio/lifts/tests/hud.luau) measures it. Three parts:
--   the layout  the HUD's panel in the small or the desktop form, from Kit.Lifts.Hud's values (`p`, by those names) and
--               Kit.Display's spacing system (`d`, by its names), in GUI units: px at ReferenceHeight, which the
--               HUD's UIScale (scale()) turns into screen px;
--   the glyphs  the HUD's arrow and door symbols as round-ended bars (each a centre, a length and a rotation), drawn
--               GlyphWeight thick: no dots on screen;
--   the motion  the HUD arrow's glide, and the 3D displays' dot-drawn arrow's march (Kit.Display's Arrow, its place
--               in its box at a time).
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftGui. Mirror of studio/lifts/client/LiftGui.luau in the project folder.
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
	arrow: number, -- the title arrow's size (square), its glide inside the title row's height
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

-- The arrow, `size` square (round caps inside it), pointing `way`: a chevron across the top half and a stem from its
-- tip to the bottom.
function LiftGui.arrow(size: number, weight: number, way: string): { Bar }
	local g = size - weight -- the caps' centres span this, so the caps stay inside `size`
	local bars = chevron(g, weight, 0, -g / 4)
	table.insert(bars, { x = 0, y = 0, length = g + weight, rotation = 90 })
	return turn(bars, WAY[way])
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

-- ---------------------------------------------------------------- the motion
-- The HUD arrow's glide at server time t: its offset from its resting place, a share of its own height (positive
-- down), and how lit it is (1 full, 0 gone). dir is the car's direction (1 up, -1 down); moving, each `period` (the
-- cycle on the clock t, so every arrow glides together) it slides `glide` of its height in its direction, centred on
-- its rest, lit by a sine: from nothing at the start, full at the middle, to nothing at the end. Still, it rests in
-- place, full.
function LiftGui.glide(t: number, dir: number, moving: boolean, period: number, glide: number): (number, number)
	if not moving or dir == 0 then
		return 0, 1
	end
	local f = (t % period) / period
	return -math.sign(dir) * glide * (f - 0.5), math.sin(math.pi * f)
end

-- The 3D displays' arrow box: its height in dot rows (the arrow's rows and its travel), and the travel's dot rows
function LiftGui.box(rows: number, travel: number): (number, number)
	local steps = math.round(travel * rows)
	return rows + steps, steps
end

-- Where the 3D displays' arrow stands in its box at server time t: its top's dot row down from the box's top (0 at
-- the top). dir is the car's direction (1 up, -1 down); moving, it steps one row a time from the box's bottom to its
-- top going up (top to bottom going down), each place held an equal share of `period`, the cycle on the clock t;
-- still, it stands at the middle.
function LiftGui.arrowAt(t: number, dir: number, moving: boolean, rows: number, travel: number, period: number): number
	local _, steps = LiftGui.box(rows, travel)
	if not moving or dir == 0 then
		return steps / 2
	end
	local step = math.min(steps, math.floor((t % period) / period * (steps + 1)))
	return if dir > 0 then steps - step else step
end

return LiftGui
