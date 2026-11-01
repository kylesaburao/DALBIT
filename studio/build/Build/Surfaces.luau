--!strict
-- Surface constructors: tiled floor fields (stone, paving) and the portal lawn.
-- Plan rects are {x0, y0, x1, y1}. Every chunk is structure, locked (Kit.structural).
-- Mirror of studio/build/Build/Surfaces.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Surfaces = {}

-- A plan rect {x0, y0, x1, y1}.
export type Rect = { number }
-- A palette entry {material, color, Transparency?, Reflectance?} (Kit.Palette).
export type Finish = { [number]: Enum.Material | Color3, Transparency: number?, Reflectance: number? }
-- The sides of a lawn where the build stops ("S", "N", "W", "E" set to true).
export type Cut = { S: boolean?, N: boolean?, W: boolean?, E: boolean? }

-- rect minus hole as up to four rects: the full-width strips south and north of the
-- hole, then the pieces west and east of it within the hole's y range.
local function minus(r: Rect, hole: Rect): { Rect }
	local hx0, hy0 = math.max(r[1], hole[1]), math.max(r[2], hole[2])
	local hx1, hy1 = math.min(r[3], hole[3]), math.min(r[4], hole[4])
	if hx0 >= hx1 or hy0 >= hy1 then
		return { r }
	end
	local out: { Rect } = {}
	local function add(x0: number, y0: number, x1: number, y1: number)
		if x1 > x0 and y1 > y0 then
			table.insert(out, { x0, y0, x1, y1 })
		end
	end
	add(r[1], r[2], r[3], hy0)
	add(r[1], hy1, r[3], r[4])
	add(r[1], hy0, hx0, hy1)
	add(hx1, hy0, r[3], hy1)
	return out
end

-- Tiles on a square grid (`grid`, default the PAVING grid) covering rect, FINISH_T thick with
-- its top at zTop. Each grid
-- cell draws one tone in -TILE_TONE..TILE_TONE from Random.new(seed), in `order`
-- ("rows": y outer; "columns": x outer), including cells the holes cover entirely; a
-- cell's pieces (the cell clipped to rect, minus the holes) share its tone. Each piece
-- is JOINT smaller than its span. named: name pieces Tile_<x0>_<y0>, else "Tile".
function Surfaces.tileField(
	folder: Instance,
	name: string,
	rect: Rect,
	zTop: number,
	finish: Finish,
	seed: number,
	order: string,
	holes: { Rect },
	named: boolean?,
	gridSize: number?
)
	local m, flush = Kit.chunk(name)
	local grid: number = if gridSize ~= nil then gridSize else Plan.PAVING
	local rng = Random.new(seed)
	local function cell(i: number, j: number)
		local tone = rng:NextInteger(-D.TILE_TONE, D.TILE_TONE)
		local c = {
			math.max(rect[1], i * grid),
			math.max(rect[2], j * grid),
			math.min(rect[3], (i + 1) * grid),
			math.min(rect[4], (j + 1) * grid),
		}
		local pieces = { c }
		for _, hole in holes do
			local rest = {}
			for _, p in pieces do
				for _, q in minus(p, hole) do
					table.insert(rest, q)
				end
			end
			pieces = rest
		end
		for _, p in pieces do
			local tile = if named then "Tile_" .. p[1] .. "_" .. p[2] else "Tile"
			Kit.boxAt(
				m,
				tile,
				(p[1] + p[3]) / 2,
				(p[2] + p[4]) / 2,
				zTop - D.FINISH_T / 2,
				p[3] - p[1] - D.JOINT,
				p[4] - p[2] - D.JOINT,
				D.FINISH_T,
				0,
				finish,
				{ color = Kit.tone(finish[2], tone) }
			)
		end
	end
	local i0, i1 = math.floor(rect[1] / grid), math.ceil(rect[3] / grid) - 1
	local j0, j1 = math.floor(rect[2] / grid), math.ceil(rect[4] / grid) - 1
	if order == "rows" then
		for j = j0, j1 do
			for i = i0, i1 do
				cell(i, j)
			end
		end
	else
		for i = i0, i1 do
			for j = j0, j1 do
				cell(i, j)
			end
		end
	end
	return Kit.structural(flush(folder))
end

-- Lawn on rect, from the slab zSlab up to zTop, with a stone kerb on every side not in
-- `cut` (a set of "S", "N", "W", "E": sides where the build stops).
function Surfaces.lawn(folder: Instance, name: string, rect: Rect, zSlab: number, zTop: number, cut: Cut)
	local m, flush = Kit.chunk(name)
	local k = D.KERB
	local x0, y0, x1, y1 = rect[1], rect[2], rect[3], rect[4]
	local ix0 = if cut.W then x0 else x0 + k
	local ix1 = if cut.E then x1 else x1 - k
	local iy0 = if cut.S then y0 else y0 + k
	local iy1 = if cut.N then y1 else y1 - k
	if not cut.S then
		Kit.box(m, "KerbS", ix0, y0, zSlab, ix1, iy0, zTop, P.Stone)
	end
	if not cut.N then
		Kit.box(m, "KerbN", ix0, iy1, zSlab, ix1, y1, zTop, P.Stone)
	end
	if not cut.W then
		Kit.box(m, "KerbW", x0, y0, zSlab, ix0, y1, zTop, P.Stone)
	end
	if not cut.E then
		Kit.box(m, "KerbE", ix1, y0, zSlab, x1, y1, zTop, P.Stone)
	end
	Kit.box(m, "Turf", ix0, iy0, zSlab, ix1, iy1, zTop, P.Lawn)
	return Kit.structural(flush(folder))
end

-- Boards `width` wide running north-south over rect, FINISH_T thick with their top at
-- zTop, from rect's west edge; the last board takes what is left. Each is JOINT narrower
-- than its pitch.
function Surfaces.boards(folder: Instance, name: string, rect: Rect, zTop: number, finish: Finish, width: number)
	local m, flush = Kit.chunk(name)
	local x = rect[1]
	while x < rect[3] do
		local x1 = math.min(x + width, rect[3])
		Kit.box(m, "Board", x, rect[2], zTop - D.FINISH_T, x1 - D.JOINT, rect[4], zTop, finish)
		x = x1
	end
	return Kit.structural(flush(folder))
end

-- One finish surface FINISH_T thick with its top at zTop over each rect in rects.
function Surfaces.sheet(folder: Instance, name: string, rects: { Rect }, zTop: number, finish: Finish)
	local m, flush = Kit.chunk(name)
	for _, r in rects do
		Kit.box(m, "Sheet", r[1], r[2], zTop - D.FINISH_T, r[3], r[4], zTop, finish)
	end
	return Kit.structural(flush(folder))
end

-- rect minus each hole, as non-overlapping rects (exported for build code).
function Surfaces.minus(rect: Rect, holes: { Rect }): { Rect }
	local pieces = { rect }
	for _, hole in holes do
		local rest = {}
		for _, p in pieces do
			for _, q in minus(p, hole) do
				table.insert(rest, q)
			end
		end
		pieces = rest
	end
	return pieces
end

return Surfaces
