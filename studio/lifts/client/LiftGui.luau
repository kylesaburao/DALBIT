-- The lift HUD's arithmetic (LiftClient's HUD; docs/detail-notes/5o/lifts.md): pure Luau, plain numbers, so LiftClient draws
-- from it and the offline test (studio/lifts/tests/hud.luau) measures it. Two parts:
--   the layout  the panel's rows and columns in the small or the desktop form, from Kit.Lifts.Hud's values (by those
--               names): every size a share, as LiftClient's fit sets them; pixels() turns them into px for a usable
--               screen height, as Roblox lays them out;
--   the arrow   Kit.Display's dot-drawn Arrow (its dots) and where it stands in its box at a time (its march).
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftGui. Mirror of studio/lifts/client/LiftGui.luau in the project folder.
local LiftGui = {}

export type Layout = {
	columns: number, -- the floor buttons' columns
	floorRows: number, -- their rows
	unit: number, -- a row's share of the panel's inside height (a floor or door row; the title is TitleRows of them)
	height: number, -- the panel's height, a share of the usable height
	aspect: number, -- its width over its height
	floorsHeight: number, -- the floor rows with the gaps between them, a share of the panel's inside height
	columnWidth: number, -- a floor button's share of the panel's inside width
}

-- whether a usable height (px, under the topbar's inset) takes the small layout: under SmallBelow (an unmeasured 0
-- counts as not small)
function LiftGui.isSmall(usable: number, p): boolean
	return usable > 0 and usable < p.SmallBelow
end

-- The panel's layout for `floors` floors in the small or the desktop form. A row's height, a share of the panel's
-- inside height: the title TitleRows units, each floor row and the door row one, the gaps between the rows taken out
-- first. The panel has the title, floorRows floor rows and the door row.
function LiftGui.layout(small: boolean, floors: number, p): Layout
	local columns = if small then p.SmallColumns else p.FloorColumns
	local floorRows = math.ceil(floors / columns)
	local unit = (1 - (floorRows + 1) * p.Gap) / (p.TitleRows + floorRows + 1)
	return {
		columns = columns,
		floorRows = floorRows,
		unit = unit,
		height = if small then p.SmallHeight else p.Height,
		aspect = if small then p.SmallAspect else p.Aspect,
		floorsHeight = floorRows * unit + (floorRows - 1) * p.Gap,
		columnWidth = (1 - (columns - 1) * p.ColumnGap) / columns,
	}
end

-- Slot s's (1 is the highest floor) place in the floors' frame: its column and row filled row by row, as shares of the
-- frame (x, y) and its size (w, h).
function LiftGui.slot(l: Layout, s: number, p): (number, number, number, number)
	local row, col = (s - 1) // l.columns, (s - 1) % l.columns
	return col * (l.columnWidth + p.ColumnGap), row * (l.unit + p.Gap) / l.floorsHeight, l.columnWidth,
		l.unit / l.floorsHeight
end

-- The layout in px on a usable screen `usable` px tall and `width` px wide: the panel's width and height (the largest
-- box of its aspect inside its height share of the usable height and the width less the margins, as its
-- UIAspectRatioConstraint fits it), and a floor button's width and height (shares of the panel's inside, Pad in from
-- every side).
function LiftGui.pixels(usable: number, width: number, floors: number, p)
	local l = LiftGui.layout(LiftGui.isSmall(usable, p), floors, p)
	local h = l.height * usable
	local w = math.min(l.aspect * h, (1 - 2 * p.Margin) * width)
	h = w / l.aspect
	local inside = 1 - 2 * p.Pad
	return {
		layout = l,
		panelW = w,
		panelH = h,
		buttonW = l.columnWidth * inside * w,
		buttonH = l.unit * inside * h,
	}
end

-- The arrow's dots, pointing up: its rows and columns, and each lit dot's row and column (1-based, from the top left)
function LiftGui.dots(arrow: string): (number, number, { { number } })
	local rows = string.split(arrow, ",")
	local lit = {}
	local columns = 0
	for r, line in rows do
		columns = math.max(columns, #line)
		for c = 1, #line do
			if string.sub(line, c, c) == "#" then
				table.insert(lit, { r, c })
			end
		end
	end
	return #rows, columns, lit
end

-- The arrow's box: its height in dot rows (the arrow's rows and its travel), and the travel's dot rows
function LiftGui.box(rows: number, travel: number): (number, number)
	local steps = math.round(travel * rows)
	return rows + steps, steps
end

-- Where the arrow stands in its box at server time t: its top's dot row down from the box's top (0 at the top). dir
-- is the car's direction (1 up, -1 down); moving, it steps one row a time from the box's bottom to its top going up
-- (top to bottom going down), each place held an equal share of `period`, the cycle on the clock t; still, it stands
-- at the middle.
function LiftGui.arrowAt(t: number, dir: number, moving: boolean, rows: number, travel: number, period: number): number
	local _, steps = LiftGui.box(rows, travel)
	if not moving or dir == 0 then
		return steps / 2
	end
	local step = math.min(steps, math.floor((t % period) / period * (steps + 1)))
	return if dir > 0 then steps - step else step
end

return LiftGui
