--!strict
-- Finish courses in upper GUST metres, measured off the shell faces. A slope
-- is the change in U per metre of V at that end of a board, about mid-depth.
local Rooms = require("./ResidenceRooms")
local Shell = require("./ResidenceShellPlan")
local Layout = require("./ResidenceLayout")
local R = Rooms.byId
type Rect = Layout.Reserve
export type Piece = {
	u0: number,
	v0: number,
	u1: number,
	v1: number,
	left: number,
	right: number,
	alongV: boolean,
	stock: string,
}
type Field = { Piece }
export type Schedule = { [string]: Field }

local HALF = Rooms.wall / 2
local TOP = 0.006 -- veneer flush through each opening, beneath loose carpets
local JOINT = TOP -- the underlying oak shows as a fine recessed joint
local STOCK = table.freeze({
	Oak = "OakBoard",
	Walnut = "WalnutBoard",
	Parquet = "OakParquet",
	Border = "WalnutBorder",
	String = "BrassString",
	Tile = "Porcelain",
	Slate = "SlateBorder",
	Paver = "Paver",
	Wool = "Wool",
	Sill = "Threshold",
})
local STAVE = 0.3 -- nominal width including the parquet joint
local LENGTH = 4 -- stave lengths measured in stave widths
local BOARD = 0.38 -- broad sawn boards
local SPLICE = 8 -- stagger the end joints on longer runs
local MARGIN = Rooms.wall
local GLASS = Rooms.innerGlass

local function rect(u0: number, v0: number, u1: number, v1: number): Rect
	return { u0 = u0, v0 = v0, u1 = u1, v1 = v1 }
end

local function inside(r: Rect, d: number): Rect
	return rect(r.u0 + d, r.v0 + d, r.u1 - d, r.v1 - d)
end

local function put(out: Field, stock: string, r: Rect, alongV: boolean?, left: number?, right: number?)
	table.insert(out, {
		stock = stock,
		u0 = r.u0,
		v0 = r.v0,
		u1 = r.u1,
		v1 = r.v1,
		left = left or 0,
		right = right or 0,
		alongV = alongV == true,
	})
end

-- Head and foot own the corners. A separate inner line meets the same returns.
local function border(out: Field, outer: Rect, inner: Rect, stock: string)
	put(out, stock, rect(outer.u0, outer.v0, outer.u1, inner.v0))
	put(out, stock, rect(outer.u0, inner.v1, outer.u1, outer.v1))
	put(out, stock, rect(outer.u0, inner.v0, inner.u0, inner.v1), true)
	put(out, stock, rect(inner.u1, inner.v0, outer.u1, inner.v1), true)
end

-- Along successive diagonals (i - j) mod 2L, L cells belong to horizontal
-- staves followed by L to vertical ones. Each end butts a neighbour's side.
-- Start a course outside the margin so both cut ends reach the string.
local function weave(out: Field, field: Rect, stock: string, width: number)
	local u, v = field.u0, field.v0
	local cols, rows = math.round((field.u1 - u) / width), math.round((field.v1 - v) / width)
	local function hand(alongV: boolean, run: number, across: number, phase: number)
		local pitch = 2 * LENGTH
		for row = 0, across - 1 do
			for start = (row + phase) % pitch - pitch, run - 1, pitch do
				local stop = math.min(start + LENGTH, run)
				if stop > 0 then
					local a, b = math.max(start, 0) * width, stop * width
					local c, d = row * width, (row + 1) * width
					local cell = if alongV then rect(u + c, v + a, u + d, v + b) else rect(u + a, v + c, u + b, v + d)
					put(out, stock, inside(cell, JOINT / 2), alongV)
				end
			end
		end
	end
	hand(false, cols, rows, 0)
	hand(true, rows, cols, 1)
end

local function parquet(out: Field, r: Rect)
	local function count(span: number): number
		return math.floor((span - 2 * MARGIN) / STAVE)
	end
	local cols, rows = count(r.u1 - r.u0), count(r.v1 - r.v0)
	local u, v = (r.u0 + r.u1 - cols * STAVE) / 2, (r.v0 + r.v1 - rows * STAVE) / 2
	local field = rect(u, v, u + cols * STAVE, v + rows * STAVE)
	local edge = inside(field, -JOINT * 4)
	border(out, r, edge, STOCK.Border)
	border(out, edge, field, STOCK.String)
	weave(out, field, STOCK.Parquet, STAVE)
end

local function tile(out: Field, r: Rect, stock: string, width: number, depth: number)
	local field = inside(r, MARGIN)
	border(out, r, field, STOCK.Slate)
	local w, d = field.u1 - field.u0, field.v1 - field.v0
	local cols, rows = math.ceil(w / width), math.ceil(d / depth)
	for j = 0, rows - 1 do
		for i = 0, cols - 1 do
			local cell = rect(
				field.u0 + i * w / cols,
				field.v0 + j * d / rows,
				field.u0 + (i + 1) * w / cols,
				field.v0 + (j + 1) * d / rows
			)
			put(out, stock, inside(cell, JOINT))
		end
	end
end

local function wet(out: Field, r: Rect)
	tile(out, r, STOCK.Tile, 1.8, 1.2)
end

local function paving(out: Field, r: Rect)
	tile(out, r, STOCK.Paver, 3.2, 2.4)
end

local function boards(out: Field, r: Rect, stock: string)
	local w, d = r.u1 - r.u0, r.v1 - r.v0
	local alongV = d > w
	local n = math.round(math.min(w, d) / BOARD)
	for i = 0, n - 1 do
		local cell = if alongV
			then rect(r.u0 + w * i / n, r.v0, r.u0 + w * (i + 1) / n, r.v1)
			else rect(r.u0, r.v0 + d * i / n, r.u1, r.v0 + d * (i + 1) / n)
		put(out, stock, inside(cell, JOINT / 2), alongV)
	end
end

-- Split courses at the two changes of slope. The outer cut bears on the
-- surveyed glass return and the inner cut on the diagonal entry screen.
local function corner(out: Field, room: Rooms.Room)
	local start, stop = R.P05.poly[1], R.P05.poly[2]
	local slope = (stop[1] - start[1]) / (stop[2] - start[2])
	local hand = if room == R.P05 then 1 else -1
	local east = GLASS[3][1] - Rooms.wall
	local north = GLASS[5][2] - Rooms.wall
	local diagonal = GLASS[4][1] + GLASS[4][2] - Rooms.wall * math.sqrt(2)
	local west = start[1] + HALF
	local entry = stop[1] + HALF * math.sqrt(1 + slope * slope)
	local levels = { stop[2] + HALF, stop[2] + (west - entry) / slope, diagonal - east, north }
	for k = 2, #levels do
		local lo, hi = levels[k - 1], levels[k]
		local n = math.round((hi - lo) / BOARD)
		for j = 0, n - 1 do
			local v = lo + (j + 0.5) * (hi - lo) / n
			local thickness = (hi - lo) / n - JOINT
			local a = math.max(west, entry + slope * (v - stop[2]))
			local b = math.min(east, diagonal - v)
			local y = hand * v
			local left = if a > west then hand * slope else 0
			local right = if b < east then -hand else 0
			-- Stagger end joints on the long courses.
			local function plank(u0: number, u1: number, l: number, h: number)
				put(out, STOCK.Oak, rect(u0, y - thickness / 2, u1, y + thickness / 2), false, l, h)
			end
			if b - a > SPLICE then
				local split = a + (b - a) * (2 + j % 3) / 6
				plank(a, split - JOINT / 2, left, 0)
				plank(split + JOINT / 2, b, 0, right)
			else
				plank(a, b, left, right)
			end
		end
	end
end

local function winter(out: Field)
	local r = R.Q04
	local turn = r.poly[4]
	local inner = turn[2] - HALF * (math.sqrt(2) - 1)
	boards(out, rect(r.u0 + HALF, r.v0 + HALF, r.u1 - HALF, inner), STOCK.Walnut)
	local stop = r.v1 - HALF
	local n = math.round((stop - inner) / BOARD)
	for i = 0, n - 1 do
		local v = inner + (i + 0.5) * (stop - inner) / n
		local half = ((stop - inner) / n - JOINT) / 2
		local a = r.u0 + HALF + v - inner
		put(out, STOCK.Walnut, rect(a, v - half, r.u1 - HALF, v + half), false, 1)
	end
end

-- Guest wet room is the northeast cell bounded by the two internal returns.
local function guestBath(lines: Shell.Lines): (number, number)
	local r = R.Q01
	local u, v = r.u0, r.v0
	for x, line in lines.v do
		for _, span in line.spans do
			if x > u and x < r.u1 and span.lo <= r.v0 and span.hi >= r.v1 then
				u = x
			end
		end
	end
	for y, line in lines.h do
		for _, span in line.spans do
			if y > v and y < r.v1 and span.lo <= u and span.hi >= r.u1 then
				v = y
			end
		end
	end
	assert(u > r.u0 and v > r.v0, "ResidenceFloors: missing guest bathroom partitions")
	return u, v
end

local function guest(out: Field, r: Rect, lines: Shell.Lines)
	local u, v = guestBath(lines)
	boards(out, rect(r.u0, r.v0, u - HALF, r.v1), STOCK.Oak)
	boards(out, rect(u + HALF, r.v0, r.u1, v - HALF), STOCK.Walnut)
	wet(out, rect(u + HALF, v + HALF, r.u1, r.v1))
end

-- Leave the field clear at the water line, the diagonal return and the pier plinth.
-- The two long deck panels and the short end panels share their cut lines.
local function deck(out: Field, pool: Rect, piers: { Layout.Pier })
	local r = inside(R.W01, HALF)
	local rim = inside(pool, -MARGIN)
	paving(out, rect(r.u0, rim.v1, r.u1, r.v1))
	paving(out, rect(r.u0 + 2 * MARGIN, rim.v0, rim.u0, rim.v1))
	paving(out, rect(rim.u1, rim.v0, r.u1, rim.v1))
	local west = R.W01.poly[1][1] + MARGIN
	for _, p in piers do
		if p.u > west and p.u < r.u1 and p.v > r.v0 and p.v < rim.v0 then
			paving(out, rect(west, r.v0, p.u - p.r - MARGIN, rim.v0))
			west = p.u + p.r + MARGIN
		end
	end
	paving(out, rect(west, r.v0, r.u1, rim.v0))
end

-- H01 and the two escape rooms retain the base finish, including
-- the full width of their approaches through the outer galleries.
local function galleries(out: Field)
	local function band(r: Rect, alongV: boolean)
		local b = inside(r, Rooms.wall)
		local width = if alongV then b.u1 - b.u0 else b.v1 - b.v0
		local strip = width / 12
		local function trim(lo: number, hi: number, stock: string)
			local panel = if alongV then rect(lo, b.v0, hi, b.v1) else rect(b.u0, lo, b.u1, hi)
			put(out, stock, panel, alongV)
		end
		local a = if alongV then b.u0 else b.v0
		for _, x in { a, a + width - strip } do
			trim(x, x + strip, STOCK.Border)
			local centre = x + strip / 2
			local offset = if x == a then strip else -strip
			trim(centre + offset - 2 * JOINT, centre + offset + 2 * JOINT, STOCK.String)
		end
	end
	local north, south = GLASS[5][2] - Rooms.wall, GLASS[1][2] + Rooms.wall
	band(rect(R.H09.u1, R.Q02.v1, R.P13.u0, north), false)
	band(rect(R.P14.u1, R.P08.v1, R.P10.u1, north), false)
	band(rect(R.H07.u0, south, R.H10.u0, R.H07.v0), false)
	band(rect(R.H04.u0, south, R.H05.u1, R.H04.v0), false)
	band(rect(GLASS[7][1] + Rooms.wall, R.Q05.v0, R.Q05.u0, R.Q05.v1), true)
end

local function retained(room: Rooms.Room): boolean
	return room == R.H01 or room == R.H09 or room == R.H10
end

-- Use actual polygon edges. The bounding box of the project room would
-- incorrectly claim the doorway of the adjacent north escape reserve.
local function boundary(at: number, h: boolean, door: Shell.Span): boolean
	local along, across = if h then 1 else 2, if h then 2 else 1
	for _, room in Rooms.list do
		if room.subspace or retained(room) or room == R.H08 then
			continue
		end
		local a = room.poly[#room.poly]
		for _, b in room.poly do
			if
				a[across] == at
				and b[across] == at
				and math.min(a[along], b[along]) <= door.lo
				and math.max(a[along], b[along]) >= door.hi
			then
				return true
			end
			a = b
		end
	end
	return false
end

-- Only changes of finish need a strip. Internal openings over a continuous
-- field already have a level crossing.
local function thresholds(out: Field, lines: Shell.Lines)
	local u, v = guestBath(lines)
	for _, group in { lines.h, lines.v } do
		for _, line in group do
			local h = line.axis == "h"
			for _, door in line.doors do
				local at = line.at
				local guestReturn = if h
					then at == v and door.lo >= u and door.hi <= R.Q01.u1
					else at == u and door.lo >= R.Q01.v0 and door.hi <= R.Q01.v1
				if guestReturn or boundary(at, h, door) then
					local sill = if h
						then rect(door.lo, at - HALF, door.hi, at + HALF)
						else rect(at - HALF, door.lo, at + HALF, door.hi)
					put(out, STOCK.Sill, sill, not h)
				end
			end
		end
	end
end

local function oak(out: Field, r: Rect)
	boards(out, r, STOCK.Oak)
end

local function walnut(out: Field, r: Rect)
	boards(out, r, STOCK.Walnut)
end

local function wool(out: Field, r: Rect)
	local inner = inside(r, MARGIN)
	border(out, r, inner, STOCK.Border)
	put(out, STOCK.Wool, inner)
end

local FIELDS: { [string]: (Field, Rect) -> () } = table.freeze({
	A06 = oak,
	A07 = wet,
	A07B = walnut,
	P01 = oak,
	P02 = parquet,
	P03 = oak,
	P04 = wet,
	P08 = oak,
	P09 = oak,
	P10 = wet,
	P11 = walnut,
	P12 = paving,
	P13 = oak,
	P14 = wool,
	P15 = wet,
	Q03 = walnut,
	Q05 = paving,
	S01 = parquet,
	S03 = walnut,
	S04 = wool,
	S05 = wet,
	S06 = wet,
	S07 = paving,
	H02 = wet,
	H03 = paving,
	H04 = paving,
	H05 = paving,
	H06 = paving,
	H06B = paving,
	H08 = paving,
	W02 = oak,
	W06 = oak,
})

local function floor(out: Field, room: Rooms.Room, lines: Shell.Lines, pool: Rect, piers: { Layout.Pier })
	local r = inside(room, HALF)
	local envelope = Shell.envelope(room)
	if #envelope == 4 then
		r = inside(rect(envelope[1][1], envelope[1][2], envelope[3][1], envelope[3][2]), HALF)
	end
	if room == R.P05 or room == R.S02 then
		corner(out, room)
	elseif room == R.Q01 then
		guest(out, r, lines)
	elseif room == R.Q04 then
		winter(out)
	elseif room == R.Q02 then
		oak(out, rect(r.u0, r.v0, R.H09.u1 + HALF, R.H09.v0 - HALF))
		oak(out, rect(R.H09.u1 + HALF, r.v0, r.u1, r.v1))
	elseif room == R.W01 then
		deck(out, pool, piers)
	elseif room == R.W03 then
		wet(out, rect(r.u0, r.v0, R.W01.u1 - HALF, R.W04.v0))
		wet(out, rect(r.u0, R.W04.v0, r.u1, r.v1))
	elseif room == R.H07 then
		paving(out, rect(r.u0, r.v0, R.W01.u1 + HALF, R.W01.v0 - HALF))
		paving(out, rect(R.W01.u1 + HALF, r.v0, r.u1, r.v1))
	else
		FIELDS[room.id](out, r)
	end
end

local function make(pool: Rect, piers: { Layout.Pier }): Schedule
	local lines = Shell.make()
	local schedule: Schedule = { Galleries = {}, Thresholds = {} }
	for _, room in Rooms.list do
		if not room.subspace and not retained(room) then
			local field: Field = {}
			floor(field, room, lines, pool, piers)
			schedule[room.id] = field
		end
	end
	galleries(schedule.Galleries)
	thresholds(schedule.Thresholds, lines)
	return schedule
end

-- The court and both galleries use oak on the same module as the
-- adjacent paving. Keep the dark borders and the installed piece names.
local function finishStock(room: string, stock: string): string
	if stock == STOCK.Paver and (room == R.H08.id or room == R.P12.id or room == R.Q05.id) then
		return STOCK.Oak
	end
	return stock
end

return table.freeze({
	finishStock = finishStock,
	make = make,
	guestBath = guestBath,
	stock = STOCK,
	top = TOP,
	stave = STAVE,
	length = LENGTH,
	joint = JOINT,
	rect = rect,
	inside = inside,
	weave = weave,
	border = border,
	board = BOARD,
	splice = SPLICE,
})
