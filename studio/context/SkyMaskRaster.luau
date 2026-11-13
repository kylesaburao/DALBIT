--!strict
-- The sky mask's raster (brief 66 answer 21.24; docs/detail-notes/66/skymask-algorithm.md sections 1, 3 and 4), the
-- pure arithmetic of the top-down build: each blocking part's solid in closed form, painted tile by tile from the top
-- down into one height per cell, keeping the highest; the cells meshes and unions still need a ray for; the tile driver
-- that encodes either filler; the tiles a part reaches; and the per-part hashes the tile sums add up (SkyMaskDriver
-- keeps the sums and finds the dirty tiles). No Roblox API:
-- SkyMask (the Edit-time constructor) walks the Workspace, decides which parts block (the shared predicate: glass blocks,
-- an invisible part or a mover never reaches here), casts the rays and yields; it passes plain numbers in and takes
-- heights, codes and strings out. The offline test (studio/context/tests/skymaskraster.luau) checks it against an
-- independent oracle.
-- What the Roblox side passes:
--   grid, the SkyMaskGrid module from SkyMask's DalbitSky clone (this folder can't require it in the place): the
--   cell-centre rule (Centre), the height code (codeOf), the encoding (encodeCodes) and FNV-1a (hash), none copied here;
--   h, the build's SkyMaskGrid header;
--   per part, its Kind (from its class and Shape), CFrame:GetComponents()'s 12 numbers (the position, then the rotation
--   matrix by rows) and its Size's X, Y and Z.
-- Units: studs on the world's axes. Cells and tiles are SkyMaskGrid's (its header's "The data"): gx and gz a cell in the
-- grid, cx and cz a cell within its tile (0 to Tile - 1), tile (tx, tz) at index tz * TilesX + tx + 1. Every height is
-- sampled where the ray is cast, on the vertical line through the cell's centre (SkyMaskGrid's rule), and a centre on a
-- solid's edge is covered.
--   SkyMaskRaster.Kind                    -- a part's class: Block, Wedge, CornerWedge, Ball and Cylinder are painted;
--                                            Ray (a MeshPart, a UnionOperation or any other class) is only cast and hashed
--   SkyMaskRaster.Band                    -- studs in a height band of the top-down pass
--   SkyMaskRaster.Block                   -- cells along a side of a finality block (the last block of a tile Block does
--                                            not divide is smaller)
--   SkyMaskRaster.RayAbove                -- studs over a mesh box's top its cells' rays start
--   SkyMaskRaster.shape(kind, components, sx, sy, sz) -> Shape
--       one painted part, frozen: its kind, components and size, its world box (SkyMaskPlan.box) and what the painting
--       reads. Raises an error naming the module on Ray or an unknown kind, components that aren't 12 finite numbers or a
--       size that isn't finite and above 0. The solids, in the part's own frame with hx, hy, hz half its size:
--         Block: |x| <= hx, |y| <= hy, |z| <= hz;
--         Wedge: the block where y / hy <= z / hz, so high at the back (+Z) and low at the front (-Z, the LookVector),
--           as studio/gates/joints reads a WedgePart;
--         CornerWedge: the block where y / hy <= x / hx and y / hy <= -z / hz, its apex over the corner (hx, -hz);
--         Ball: radius min(sx, sy, sz) / 2 round the centre;
--         Cylinder: its axis the part's X, sx long, diameter min(sy, sz) (tools/rs/geom's Cylinder).
--       Taken as written here until spec section 9 test 6 (the Studio shape fixture) confirms each against rays: the
--       wedge's and cylinder's follow the repo's existing readers; the corner wedge's and the ball's have no reader yet
--   SkyMaskRaster.topAt(shape, x, z) -> number?
--       the world Y of the highest point of the solid on the vertical line through world (x, z), nil when the line
--       misses it; exact (closed form, edges inclusive)
--   SkyMaskRaster.new(grid, h) -> Raster
--       the raster of one build: the grid and header, and the tile buffers every tile reuses. Owned by its caller
--   SkyMaskRaster.cells(r, box) -> Range?
--       the grid cells whose centres lie in the box's X and Z span (a world box, SkyMaskPlan.Box), widened by SLACK and
--       clipped to the grid: x0..x1 for gx, z0..z1 for gz, inclusive. nil when none. Painting's footprint: painting
--       follows cell centres
--   SkyMaskRaster.tiles(r, box) -> Range?
--       the tiles holding any point of the box's X and Z span (SkyMaskGrid's floor rule, widened by SLACK), clipped to
--       the grid: x0..x1 for tx, z0..z1 for tz. nil when the box misses the grid. The one tile range: the sums, the
--       index and the glass read it. It holds every tile of cells(r, box), so a part's sums cover every tile it can
--       paint, and every face centre of a glass pane however thin, so a pane between two centres still has its tile
--   SkyMaskRaster.paintTile(r, tx, tz, shapes, step?, plane?) -> PaintStats
--       paints shapes (the tile's painted parts, any order; one that misses the tile is passed over) into r's heights,
--       keeping the highest: grouped by Band from the top of their world boxes, highest band first. After each band a
--       block's lowest height is final against every lower band, so a part whose box top is at or below the lowest
--       height of the blocks it overlaps is skipped, and the tile stops once its lowest height reaches the next band's
--       top. A part whose box top is below Base can't show and is skipped. step, when given, is called after every part
--       looked at in the bands (painted, skipped or missing the tile) and every SkyMaskPlan.Stride parts grouped into
--       bands (SkyMask's time slice): a dense tile the plane skips almost whole is still stepped. plane = false paints every part with no skip or stop (the tests' check
--       that the plane changes nothing); omitted, true. r's heights must hold this tile's (fillTile resets them)
--   SkyMaskRaster.heightAt(r, cx, cz) -> number?    the height painted so far at cell (cx, cz) of the tile, nil for none
--   SkyMaskRaster.raise(r, cx, cz, y)                raises cell (cx, cz) to y when y is higher (a ray's hit)
--   SkyMaskRaster.eachRayCell(r, tx, tz, boxes, fn, step?)
--       the cells meshes and unions still need: for every cell of the tile in cells() of one of boxes (the world boxes
--       of the tile's Ray parts) whose height so far is below the highest such box's top over it, calls
--       fn(cx, cz, x, z, fromY, toY): one ray per cell, straight down from fromY (that top plus RayAbove) to toY (the
--       height so far, or Base where none). The caller casts it against an Include list of those parts and raises the
--       cell to the hit. step, when given, is called after each box and after each row of the cells the boxes reach
--       (SkyMask's time slice): a box is at most a tile's cells, as a painted part is, and a row a tile's side, so no
--       stretch between two steps is longer than one painted part's
--   SkyMaskRaster.fillTile(r, tx, tz, fill) -> string
--       the tile driver: resets r's heights to none, calls fill(r, tx, tz) (either filler: the raster's paintTile with
--       its mesh rays, or rayFiller), turns each height into its code (grid.codeOf; a height below Base is no hit, as
--       the ray stops at Base) and returns grid.encodeCodes of them. Raises an error on a tile outside the grid, or
--       codeOf's on a height that is not finite or past the top code
--   SkyMaskRaster.rayFiller(heightAt) -> Filler
--       the plain filler: heightAt(x, z) at every cell centre (a ray's hit, nil for none), so fillTile with it gives
--       SkyMaskGrid.buildTile's string for every height at or above Base
--   SkyMaskRaster.partHash(r, kind, components, sx, sy, sz) -> number
--       a blocking part's 32-bit hash over the bits of what changes its shadow: its Kind and the 15 numbers, as f32
--       (Roblox stores CFrame and Size as f32, so nothing the place holds is lost), FNV-1a by grid.hash. Hash only the
--       parts that block: a flag that matters (Transparency, Anchored, CanQuery, a mover) turns a part blocking or not,
--       which adds or removes its hash. Raises an error on an unknown kind
-- The module holds no state; each Raster is its caller's.
-- Mirror of studio/context/SkyMaskRaster.luau in the project folder (ServerStorage.DalbitContext.SkyMaskRaster).
local SkyMaskPlan = require("./SkyMaskPlan")

local SkyMaskRaster = {}

export type Header = SkyMaskPlan.HeaderFields
export type Box = SkyMaskPlan.Box
export type Kind = number
-- the SkyMaskGrid functions the raster reads (SkyMask passes the module itself)
export type Grid = {
	Centre: number,
	codeOf: (h: Header, y: number?, x: number, z: number) -> number,
	encodeCodes: (h: Header, codes: buffer) -> string,
	hash: (b: buffer) -> number,
}
export type Shape = {
	kind: Kind,
	components: { number },
	sx: number,
	sy: number,
	sz: number,
	box: Box,
	band: number, -- floor(box.maxY / Band)
	planes: { number }, -- the convex kinds' faces, PLANE numbers each (planeOf); empty for Ball and Cylinder
	flat: number?, -- a Block with one local axis exactly vertical: its flat top's world Y
	radius: number, -- Ball and Cylinder; 0 otherwise
	half: number, -- Cylinder: half its length; 0 otherwise
}
export type Range = { x0: number, x1: number, z0: number, z1: number }
export type PaintStats = {
	painted: number, -- parts painted
	skipped: number, -- parts passed over by the block test or for a box top below Base
	stopped: boolean, -- the tile stopped with bands unread, every cell final
	covered: boolean, -- every cell has a height
}
export type Raster = {
	grid: Grid,
	header: Header,
	heights: buffer, -- f64 per cell at (cz * Tile + cx) * F64, NONE for no hit
	empty: buffer, -- heights all NONE, copied over heights for each tile
	codes: buffer, -- u16 per cell, the encoder's input
	rayTops: buffer, -- f64 per cell, eachRayCell's highest box top
	mins: buffer, -- f64 per block at (bz * blocks + bx) * F64: its lowest height after the last band
	touched: buffer, -- u8 per block: painted since the last band
	blocks: number, -- blocks along a tile's side
	scratch: buffer, -- partHash's bytes
}
export type Filler = (r: Raster, tx: number, tz: number) -> ()

local WHO = "SkyMaskRaster"

SkyMaskRaster.Kind = table.freeze({
	Block = 1,
	Wedge = 2,
	CornerWedge = 3,
	Ball = 4,
	Cylinder = 5,
	Ray = 6,
})
local K = SkyMaskRaster.Kind
-- studs in a height band: a block's side (Block cells of a 2-stud Cell), the spec's unit of the top-down pass, so a
-- band's parts are about as tall as a block is wide and few parts in a band paint over each other
SkyMaskRaster.Band = 16
-- cells along a block's side: 64 blocks a 64-cell tile, so the skip test reads a few values, not thousands of cells
SkyMaskRaster.Block = 8
-- studs over a mesh box's top a ray starts: a ray that starts on a surface can miss it
SkyMaskRaster.RayAbove = 1

local COMPONENTS = 12 -- CFrame:GetComponents' numbers
local F64 = 8 -- bytes in an f64
local F32 = 4 -- bytes in an f32
local U16 = 2 -- bytes in a u16
local NONE = -math.huge -- a height with no hit: below everything, so it never reads as final or wins a max
local PLANE = 4 -- numbers per face in Shape.planes: a, ex, ez, d (planeOf)
-- studs a footprint (cells) and a tile range (tiles) are widened by: far above a world box's rounding (about 1e-13 of
-- its size), far below a cell, so a solid never reaches a centre its footprint left out, nor a tile its range left out;
-- the shape's own test decides every cell inside
local SLACK = 1e-6
local HASH_NUMBERS = COMPONENTS + 3 -- the components and the size
local HASH_BYTES = 1 + HASH_NUMBERS * F32 -- the kind's byte, then the numbers

local function finite(v: number): boolean
	return v == v and v > -math.huge and v < math.huge
end

-- the faces n . p <= d of a convex kind in the part's frame, as { nx, ny, nz, d } each (the header's solids)
local function localFaces(kind: Kind, hx: number, hy: number, hz: number): { { number } }
	if kind == K.Block then
		return {
			{ 1, 0, 0, hx },
			{ -1, 0, 0, hx },
			{ 0, 1, 0, hy },
			{ 0, -1, 0, hy },
			{ 0, 0, 1, hz },
			{ 0, 0, -1, hz },
		}
	elseif kind == K.Wedge then
		-- y / hy <= z / hz bounds the top and the front
		return { { 1, 0, 0, hx }, { -1, 0, 0, hx }, { 0, -1, 0, hy }, { 0, 0, 1, hz }, { 0, hz, -hy, 0 } }
	end
	-- the corner wedge: y / hy <= x / hx and y / hy <= -z / hz bound the top, the left and the back
	return { { 1, 0, 0, hx }, { 0, 0, -1, hz }, { 0, -1, 0, hy }, { -hy, hx, 0, 0 }, { 0, hz, hy, 0 } }
end

-- the faces as world terms along a vertical line: for the line through the centre offset (dx, dz) at height cy + t,
-- face n . p <= d reads a * t <= d - dx * ex - dz * ez, where a is n along world up in the part's frame and ex, ez are n
-- along world X and Z (c holds the rotation by rows: world up is (c[7], c[8], c[9]) in the part's frame)
local function planeOf(c: { number }, faces: { { number } }): { number }
	local out: { number } = {}
	for _, f in faces do
		local nx, ny, nz = f[1], f[2], f[3]
		table.insert(out, nx * c[7] + ny * c[8] + nz * c[9])
		table.insert(out, nx * c[4] + ny * c[5] + nz * c[6])
		table.insert(out, nx * c[10] + ny * c[11] + nz * c[12])
		table.insert(out, f[4])
	end
	return out
end

-- a Block's flat top's world Y when one local axis is exactly vertical (that axis's row entry the only non-zero one in
-- world up's row, and its own column level), else nil
local function flatTop(c: { number }, halves: { number }): number?
	local axis: number? = nil
	for j = 0, 2 do
		if c[7 + j] ~= 0 then
			if axis ~= nil then
				return nil
			end
			axis = j
		end
	end
	if axis == nil or c[4 + axis] ~= 0 or c[10 + axis] ~= 0 then
		return nil
	end
	return c[2] + halves[axis + 1]
end

function SkyMaskRaster.shape(kind: Kind, components: { number }, sx: number, sy: number, sz: number): Shape
	if not (kind == K.Block or kind == K.Wedge or kind == K.CornerWedge or kind == K.Ball or kind == K.Cylinder) then
		error(`{WHO}: kind {kind} is not painted (Ray parts are cast)`, 2)
	elseif #components ~= COMPONENTS then
		error(`{WHO}: {#components} components, not a CFrame's {COMPONENTS}`, 2)
	end
	for _, v in components do
		if not finite(v) then
			error(`{WHO}: a component {v} is not finite`, 2)
		end
	end
	for _, v in { sx, sy, sz } do
		if not (finite(v) and v > 0) then
			error(`{WHO}: the size ({sx}, {sy}, {sz}) is not finite and above 0`, 2)
		end
	end
	local c = table.freeze(table.clone(components))
	local box = SkyMaskPlan.box(c, sx, sy, sz)
	local isConvex = kind == K.Block or kind == K.Wedge or kind == K.CornerWedge
	return table.freeze({
		kind = kind,
		components = c,
		sx = sx,
		sy = sy,
		sz = sz,
		box = box,
		band = math.floor(box.maxY / SkyMaskRaster.Band),
		planes = table.freeze(if isConvex then planeOf(c, localFaces(kind, sx / 2, sy / 2, sz / 2)) else {}),
		flat = if kind == K.Block then flatTop(c, { sx / 2, sy / 2, sz / 2 }) else nil,
		radius = if kind == K.Ball
			then math.min(sx, sy, sz) / 2
			elseif kind == K.Cylinder then math.min(sy, sz) / 2
			else 0,
		half = if kind == K.Cylinder then sx / 2 else 0,
	})
end

-- The tops, each as t, the height above the part's centre, on the vertical line through the centre offset (dx, dz);
-- nil when the line misses

-- a convex solid: the line against every face, the top the end of the interval they leave
local function convexTop(s: Shape, dx: number, dz: number): number?
	local planes = s.planes
	local lo, hi = -math.huge, math.huge
	for i = 1, #planes, PLANE do
		local a = planes[i]
		local b = planes[i + 3] - dx * planes[i + 1] - dz * planes[i + 2]
		if a > 0 then
			local t = b / a
			if t < hi then
				hi = t
			end
		elseif a < 0 then
			local t = b / a
			if t > lo then
				lo = t
			end
		elseif b < 0 then
			return nil -- the line runs along the face, outside it
		end
	end
	return if lo <= hi and hi < math.huge then hi else nil
end

local function ballTop(s: Shape, dx: number, dz: number): number?
	local q = s.radius * s.radius - dx * dx - dz * dz
	return if q >= 0 then math.sqrt(q) else nil
end

-- the cylinder: the line against its two caps (the axis's slab) and its round side (a quadratic in t)
local function cylinderTop(s: Shape, dx: number, dz: number): number?
	local c = s.components
	-- the line's point at t = 0 and its direction, in the part's frame
	local px, py, pz = c[4] * dx + c[10] * dz, c[5] * dx + c[11] * dz, c[6] * dx + c[12] * dz
	local ux, uy, uz = c[7], c[8], c[9]
	local lo, hi = -math.huge, math.huge
	if ux == 0 then
		if math.abs(px) > s.half then
			return nil
		end
	else
		local t1, t2 = (-s.half - px) / ux, (s.half - px) / ux
		lo, hi = math.min(t1, t2), math.max(t1, t2)
	end
	-- (py + t uy)^2 + (pz + t uz)^2 <= r^2, as a t^2 + 2 b t + q <= 0
	local a = uy * uy + uz * uz
	local b = py * uy + pz * uz
	local q = py * py + pz * pz - s.radius * s.radius
	if a == 0 then
		if q > 0 then
			return nil -- the line runs along the axis, outside the round side
		end
	else
		local disc = b * b - a * q
		if disc < 0 then
			return nil
		end
		-- the roots without cancellation: k / a and q / k, k = -(b + sign(b) sqrt(disc))
		local root = math.sqrt(disc)
		local k = if b >= 0 then -(b + root) else root - b
		local t1 = k / a
		local t2 = if k ~= 0 then q / k else t1
		lo, hi = math.max(lo, math.min(t1, t2)), math.min(hi, math.max(t1, t2))
	end
	return if lo <= hi then hi else nil
end

local function topFunction(kind: Kind): (Shape, number, number) -> number?
	if kind == K.Ball then
		return ballTop
	elseif kind == K.Cylinder then
		return cylinderTop
	end
	return convexTop
end

function SkyMaskRaster.topAt(shape: Shape, x: number, z: number): number?
	local c = shape.components
	local t = topFunction(shape.kind)(shape, x - c[1], z - c[3])
	return if t ~= nil then c[2] + t else nil
end

function SkyMaskRaster.new(grid: Grid, h: Header): Raster
	local t = h.Tile
	local blocks = math.ceil(t / SkyMaskRaster.Block)
	local empty = buffer.create(t * t * F64)
	for i = 0, t * t - 1 do
		buffer.writef64(empty, i * F64, NONE)
	end
	return table.freeze({
		grid = grid,
		header = h,
		heights = buffer.create(t * t * F64),
		empty = empty,
		codes = buffer.create(t * t * U16),
		rayTops = buffer.create(t * t * F64),
		mins = buffer.create(blocks * blocks * F64),
		touched = buffer.create(blocks * blocks),
		blocks = blocks,
		scratch = buffer.create(HASH_BYTES),
	})
end

function SkyMaskRaster.cells(r: Raster, box: Box): Range?
	local h, centre = r.header, r.grid.Centre
	local x0 = math.max(math.ceil((box.minX - SLACK - h.OriginX) / h.Cell - centre), 0)
	local x1 = math.min(math.floor((box.maxX + SLACK - h.OriginX) / h.Cell - centre), h.TilesX * h.Tile - 1)
	local z0 = math.max(math.ceil((box.minZ - SLACK - h.OriginZ) / h.Cell - centre), 0)
	local z1 = math.min(math.floor((box.maxZ + SLACK - h.OriginZ) / h.Cell - centre), h.TilesZ * h.Tile - 1)
	if x0 > x1 or z0 > z1 then
		return nil
	end
	return table.freeze({ x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
end

function SkyMaskRaster.tiles(r: Raster, box: Box): Range?
	local h = r.header
	local side = h.Cell * h.Tile
	local x0 = math.max(math.floor((box.minX - SLACK - h.OriginX) / side), 0)
	local x1 = math.min(math.floor((box.maxX + SLACK - h.OriginX) / side), h.TilesX - 1)
	local z0 = math.max(math.floor((box.minZ - SLACK - h.OriginZ) / side), 0)
	local z1 = math.min(math.floor((box.maxZ + SLACK - h.OriginZ) / side), h.TilesZ - 1)
	if x0 > x1 or z0 > z1 then
		return nil
	end
	return table.freeze({ x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
end

local function checkTile(r: Raster, tx: number, tz: number)
	local h = r.header
	if not (tx >= 0 and tx < h.TilesX and tz >= 0 and tz < h.TilesZ and tx == tx // 1 and tz == tz // 1) then
		error(`{WHO}: tile ({tx}, {tz}) is outside the {h.TilesX} by {h.TilesZ} grid`, 3)
	end
end

-- box's cells within tile (tx, tz), as cx and cz, or nil
local function tileCells(r: Raster, box: Box, tx: number, tz: number): Range?
	local cells = SkyMaskRaster.cells(r, box)
	if cells == nil then
		return nil
	end
	local t = r.header.Tile
	local x0, x1 = math.max(cells.x0 - tx * t, 0), math.min(cells.x1 - tx * t, t - 1)
	local z0, z1 = math.max(cells.z0 - tz * t, 0), math.min(cells.z1 - tz * t, t - 1)
	if x0 > x1 or z0 > z1 then
		return nil
	end
	return { x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
end

-- the world centre of the tile's column cx (or row cz): SkyMaskGrid's rule
local function centreX(r: Raster, tx: number, cx: number): number
	local h = r.header
	return h.OriginX + (tx * h.Tile + cx + r.grid.Centre) * h.Cell
end
local function centreZ(r: Raster, tz: number, cz: number): number
	local h = r.header
	return h.OriginZ + (tz * h.Tile + cz + r.grid.Centre) * h.Cell
end

-- the offsets dx from a flat Block's centre its row at offset dz covers (its side faces: those with a == 0)
local function rowSpan(planes: { number }, dz: number): (number, number)
	local lo, hi = -math.huge, math.huge
	for i = 1, #planes, PLANE do
		if planes[i] ~= 0 then
			continue -- the top or the bottom
		end
		local ex = planes[i + 1]
		local w = planes[i + 3] - dz * planes[i + 2]
		if ex > 0 then
			hi = math.min(hi, w / ex)
		elseif ex < 0 then
			lo = math.max(lo, w / ex)
		elseif w < 0 then
			return math.huge, -math.huge
		end
	end
	return lo, hi
end

-- a flat Block: per row, the covered run of cells in closed form, filled with its one height
local function paintFlat(r: Raster, s: Shape, range: Range, tx: number, tz: number)
	local h, heights, t = r.header, r.heights, r.header.Tile
	local top = s.flat :: number
	local cxw, czw = s.components[1], s.components[3]
	local base = tx * t + r.grid.Centre
	for cz = range.z0, range.z1 do
		local lo, hi = rowSpan(s.planes, centreZ(r, tz, cz) - czw)
		local x0 = math.max(range.x0, math.ceil((cxw + lo - h.OriginX) / h.Cell - base))
		local x1 = math.min(range.x1, math.floor((cxw + hi - h.OriginX) / h.Cell - base))
		for cx = x0, x1 do
			local at = (cz * t + cx) * F64
			if top > buffer.readf64(heights, at) then
				buffer.writef64(heights, at, top)
			end
		end
	end
end

-- any solid, one cell centre at a time; with the plane on, a cell already at or above the box's top is passed over
local function paintCells(r: Raster, s: Shape, range: Range, tx: number, tz: number, plane: boolean)
	local heights, t = r.heights, r.header.Tile
	local c = s.components
	local topOf = topFunction(s.kind)
	local boxTop = s.box.maxY
	for cz = range.z0, range.z1 do
		local dz = centreZ(r, tz, cz) - c[3]
		for cx = range.x0, range.x1 do
			local at = (cz * t + cx) * F64
			local current = buffer.readf64(heights, at)
			if plane and current >= boxTop then
				continue
			end
			local dt = topOf(s, centreX(r, tx, cx) - c[1], dz)
			if dt ~= nil and c[2] + dt > current then
				buffer.writef64(heights, at, c[2] + dt)
			end
		end
	end
end

-- the lowest height of block (bx, bz)'s cells
local function blockMin(r: Raster, bx: number, bz: number): number
	local t, b = r.header.Tile, SkyMaskRaster.Block
	local low = math.huge
	for cz = bz * b, math.min(bz * b + b, t) - 1 do
		for cx = bx * b, math.min(bx * b + b, t) - 1 do
			low = math.min(low, buffer.readf64(r.heights, (cz * t + cx) * F64))
		end
	end
	return low
end

-- each block's lowest height afresh (all blocks, or only those touched), clearing touched; the tile's lowest
local function refreshMins(r: Raster, all: boolean): number
	local low = math.huge
	for i = 0, r.blocks * r.blocks - 1 do
		if all or buffer.readu8(r.touched, i) ~= 0 then
			buffer.writef64(r.mins, i * F64, blockMin(r, i % r.blocks, i // r.blocks))
			buffer.writeu8(r.touched, i, 0)
		end
		low = math.min(low, buffer.readf64(r.mins, i * F64))
	end
	return low
end

-- the lowest final height over the blocks range overlaps (marking them touched when mark is set)
local function overBlocks(r: Raster, range: Range, mark: boolean): number
	local b = SkyMaskRaster.Block
	local low = math.huge
	for bz = range.z0 // b, range.z1 // b do
		for bx = range.x0 // b, range.x1 // b do
			local i = bz * r.blocks + bx
			low = math.min(low, buffer.readf64(r.mins, i * F64))
			if mark then
				buffer.writeu8(r.touched, i, 1)
			end
		end
	end
	return low
end

-- shapes grouped by band: the bands present, highest first, and each band's shapes. A shape whose box top is below
-- base can't show and is left out (counted in the second result)
local function byBand(shapes: { Shape }, base: number, step: (() -> ())?): ({ number }, { [number]: { Shape } }, number)
	local groups: { [number]: { Shape } } = {}
	local bands: { number } = {}
	local below = 0
	for i, s in shapes do
		-- a shape here is a table read and an insert, a cheap item
		if step ~= nil and i % SkyMaskPlan.Stride == 0 then
			step()
		end
		if s.box.maxY < base then
			below += 1
			continue
		end
		local group = groups[s.band]
		if group == nil then
			group = {}
			groups[s.band] = group
			table.insert(bands, s.band)
		end
		table.insert(group, s)
	end
	-- the distinct bands of one tile, a few hundred at most
	table.sort(bands, function(a: number, b: number): boolean
		return a > b
	end)
	return bands, groups, below
end

function SkyMaskRaster.paintTile(
	r: Raster,
	tx: number,
	tz: number,
	shapes: { Shape },
	step: (() -> ())?,
	plane: boolean?
): PaintStats
	checkTile(r, tx, tz)
	local usePlane = plane ~= false
	local bands, groups, skipped = byBand(shapes, r.header.Base, step)
	local low = refreshMins(r, true)
	local painted, stopped = 0, false
	for _, band in bands do
		if usePlane and low >= (band + 1) * SkyMaskRaster.Band then
			stopped = true
			break
		end
		local any = false
		for _, s in groups[band] do
			local range = tileCells(r, s.box, tx, tz)
			if range ~= nil and usePlane and s.box.maxY <= overBlocks(r, range, false) then
				skipped += 1
			elseif range ~= nil then
				-- one part clipped to the tile is at most Tile * Tile cells: the longest stretch between two steps
				if s.flat ~= nil then
					paintFlat(r, s, range, tx, tz)
				else
					paintCells(r, s, range, tx, tz, usePlane)
				end
				overBlocks(r, range, true)
				painted += 1
				any = true
			end
			if step ~= nil then
				step()
			end
		end
		if any then
			low = refreshMins(r, false)
		end
	end
	return table.freeze({ painted = painted, skipped = skipped, stopped = stopped, covered = low > NONE })
end

function SkyMaskRaster.heightAt(r: Raster, cx: number, cz: number): number?
	local y = buffer.readf64(r.heights, (cz * r.header.Tile + cx) * F64)
	return if y > NONE then y else nil
end

function SkyMaskRaster.raise(r: Raster, cx: number, cz: number, y: number)
	local at = (cz * r.header.Tile + cx) * F64
	if y > buffer.readf64(r.heights, at) then
		buffer.writef64(r.heights, at, y)
	end
end

function SkyMaskRaster.eachRayCell(
	r: Raster,
	tx: number,
	tz: number,
	boxes: { Box },
	fn: (cx: number, cz: number, x: number, z: number, fromY: number, toY: number) -> (),
	step: (() -> ())?
)
	checkTile(r, tx, tz)
	local h, t, tops = r.header, r.header.Tile, r.rayTops
	buffer.copy(tops, 0, r.empty)
	local area: Range? = nil -- the cells any box reaches, so the walk below reads only those
	for _, box in boxes do
		local range = tileCells(r, box, tx, tz)
		if range ~= nil then
			local boxTop = box.maxY
			for cz = range.z0, range.z1 do
				for cx = range.x0, range.x1 do
					local at = (cz * t + cx) * F64
					buffer.writef64(tops, at, math.max(buffer.readf64(tops, at), boxTop))
				end
			end
			area = if area == nil
				then range
				else {
					x0 = math.min(area.x0, range.x0),
					x1 = math.max(area.x1, range.x1),
					z0 = math.min(area.z0, range.z0),
					z1 = math.max(area.z1, range.z1),
				}
		end
		if step ~= nil then
			step()
		end
	end
	if area == nil then
		return
	end
	for cz = area.z0, area.z1 do
		for cx = area.x0, area.x1 do
			local at = (cz * t + cx) * F64
			local top, current = buffer.readf64(tops, at), buffer.readf64(r.heights, at)
			if top > current then
				fn(
					cx,
					cz,
					centreX(r, tx, cx),
					centreZ(r, tz, cz),
					top + SkyMaskRaster.RayAbove,
					math.max(current, h.Base)
				)
			end
		end
		if step ~= nil then
			step()
		end
	end
end

function SkyMaskRaster.fillTile(r: Raster, tx: number, tz: number, fill: Filler): string
	checkTile(r, tx, tz)
	local h, t, grid = r.header, r.header.Tile, r.grid
	buffer.copy(r.heights, 0, r.empty)
	fill(r, tx, tz)
	for cz = 0, t - 1 do
		local z = centreZ(r, tz, cz)
		for cx = 0, t - 1 do
			local y = buffer.readf64(r.heights, (cz * t + cx) * F64)
			-- below Base (none included) is no hit: the ray stops at Base
			local code = grid.codeOf(h, if y < h.Base then nil else y, centreX(r, tx, cx), z)
			buffer.writeu16(r.codes, (cz * t + cx) * U16, code)
		end
	end
	return grid.encodeCodes(h, r.codes)
end

function SkyMaskRaster.rayFiller(heightAt: (x: number, z: number) -> number?): Filler
	return function(r: Raster, tx: number, tz: number)
		local t = r.header.Tile
		for cz = 0, t - 1 do
			local z = centreZ(r, tz, cz)
			for cx = 0, t - 1 do
				local y = heightAt(centreX(r, tx, cx), z)
				if y ~= nil then
					buffer.writef64(r.heights, (cz * t + cx) * F64, y)
				end
			end
		end
	end
end

function SkyMaskRaster.partHash(
	r: Raster,
	kind: Kind,
	components: { number },
	sx: number,
	sy: number,
	sz: number
): number
	if not (kind >= K.Block and kind <= K.Ray and kind == kind // 1) then
		error(`{WHO}: kind {kind} is not a SkyMaskRaster.Kind`, 2)
	elseif #components ~= COMPONENTS then
		error(`{WHO}: {#components} components, not a CFrame's {COMPONENTS}`, 2)
	end
	local b = r.scratch
	buffer.writeu8(b, 0, kind)
	for i, v in components do
		buffer.writef32(b, 1 + (i - 1) * F32, v)
	end
	buffer.writef32(b, 1 + COMPONENTS * F32, sx)
	buffer.writef32(b, 1 + (COMPONENTS + 1) * F32, sy)
	buffer.writef32(b, 1 + (COMPONENTS + 2) * F32, sz)
	return r.grid.hash(b)
end

return table.freeze(SkyMaskRaster)
