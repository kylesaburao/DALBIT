--!strict
-- Offline tests for the sky mask's raster (brief 66 answer 21.24: the pure module studio/context/SkyMaskRaster.luau,
-- docs/detail-notes/66/skymask-algorithm.md section 9 items 1 to 3; item 4, incremental equals full, is
-- tests/skymaskdriver.luau's). Run from the repo root:
--     luau studio/context/tests/skymaskraster.luau
-- It prints one line per test, then the offline timings (printed, never asserted), and ends with the totals; it exits
-- with an error when a test fails. Item 5 (slices, cancel, generations) is SkyMask's, not the raster's.
-- The oracle is written here from each solid's definition, by a different route from the raster's: a polytope is the
-- convex hull of its corners placed in the world, its faces found from those corners, and a ball or cylinder is its
-- implicit equation in world terms, each solved for the vertical line through one cell centre at a time, with no
-- row stepping, no fast path and no early stop. It never calls topAt. The solids' conventions (which corner a wedge
-- lacks, the corner wedge's apex, a cylinder's axis) are SkyMaskRaster's header's, written out again as corners.
-- A cell within EDGE studs of a solid's edge (or a height within QUANTUM_SLACK of a code step) may take any code the
-- oracle gives within that distance; such cells are counted. The grids are the tests' own, not WeatherConfig.Mask's,
-- except the timings, which use the real Cell and Tile.
local SkyMaskRaster = require("../SkyMaskRaster")
local SkyMaskPlan = require("../SkyMaskPlan")
local SkyMaskGrid = require("../../sky/client/SkyMaskGrid")
local WeatherConfig = require("../../sky/client/WeatherConfig")

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function check(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local K = SkyMaskRaster.Kind
local EDGE = 0.001 -- the spec's edge allowance, studs
local QUANTUM_SLACK = 1e-9 -- studs: a height this close to a code step may round either way between two routes

-- the tests' grid: 3 by 2 tiles of 16 cells, 2 studs each, its origin off the world lattice
local BASE, QUANTUM = -20, 0.25
local H = SkyMaskGrid.header(-41, -23, 2, 16, 3, 2, BASE, QUANTUM, "raster")
-- a grid whose Tile the block size does not divide (the last block of each side is smaller)
local H_ODD = SkyMaskGrid.header(-41, -23, 2, 12, 4, 2, BASE, QUANTUM, "odd")

local function codeFor(top: number?): number
	return if top == nil or top < BASE then 0 else math.ceil((top - BASE) / QUANTUM) + 1
end

-- a seeded uniform generator in [0, 1) (xorshift32), so a failure repeats
local function seeded(seed: number): () -> number
	local state = seed
	return function(): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state / 2 ^ 32
	end
end

-- Parts, as the walk would pass them: a kind, the 12 components and a size
type Part = { kind: number, c: { number }, s: { number } }

local IDENTITY = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function part(
	kind: number,
	x: number,
	y: number,
	z: number,
	rot: { number }?,
	sx: number,
	sy: number,
	sz: number
): Part
	local r = rot or IDENTITY
	return { kind = kind, c = { x, y, z, table.unpack(r) }, s = { sx, sy, sz } }
end

-- a yaw about world Y (a wall or slab turned on plan): exact zeros, so the raster's flat path takes it
local function yaw(a: number): { number }
	local c, s = math.cos(a), math.sin(a)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end

-- a rotation from a unit quaternion
local function quat(w: number, x: number, y: number, z: number): { number }
	local n = math.sqrt(w * w + x * x + y * y + z * z)
	w, x, y, z = w / n, x / n, y / n, z / n
	return {
		1 - 2 * (y * y + z * z),
		2 * (x * y - w * z),
		2 * (x * z + w * y),
		2 * (x * y + w * z),
		1 - 2 * (x * x + z * z),
		2 * (y * z - w * x),
		2 * (x * z - w * y),
		2 * (y * z + w * x),
		1 - 2 * (x * x + y * y),
	}
end

-- the signed axis permutations with determinant 1 (a part rolled by quarter turns), exact
local QUARTERS = {
	{ 1, 0, 0, 0, 1, 0, 0, 0, 1 },
	{ 0, -1, 0, 1, 0, 0, 0, 0, 1 }, -- local X up
	{ 1, 0, 0, 0, 0, -1, 0, 1, 0 }, -- local Z up
	{ 0, 0, 1, 0, 1, 0, -1, 0, 0 },
	{ 0, 1, 0, 0, 0, 1, 1, 0, 0 },
	{ -1, 0, 0, 0, -1, 0, 0, 0, 1 }, -- upside down
}

local function shapeOf(p: Part): SkyMaskRaster.Shape
	return SkyMaskRaster.shape(p.kind, p.c, p.s[1], p.s[2], p.s[3])
end

-- The oracle

type Solid = {
	faces: { { number } }?, -- unit nx, ny, nz, d: inside where n . p <= d
	ball: { number }?, -- cx, cy, cz, r
	cyl: { number }?, -- cx, cy, cz, ax, ay, az (the axis, world), half length, r
	lo: { number }, -- the world box round the solid, from its own definition
	hi: { number },
}

-- a polytope's corners in the part's frame, in half sizes: which of the box's corners each kind keeps
local function corners(kind: number): { { number } }
	local out: { { number } } = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local keep = kind == K.Block
					or (kind == K.Wedge and not (sy > 0 and sz < 0)) -- no corner at the top front
					or (kind == K.CornerWedge and sy < 0) -- the bottom four, and the apex below
				if keep then
					table.insert(out, { sx, sy, sz })
				end
			end
		end
	end
	if kind == K.CornerWedge then
		table.insert(out, { 1, 1, -1 })
	end
	return out
end

local function worldOf(c: { number }, l: { number }): { number }
	return {
		c[1] + c[4] * l[1] + c[5] * l[2] + c[6] * l[3],
		c[2] + c[7] * l[1] + c[8] * l[2] + c[9] * l[3],
		c[3] + c[10] * l[1] + c[11] * l[2] + c[12] * l[3],
	}
end

-- the hull's faces: every plane through three corners with all corners on one side
local function hullFaces(v: { { number } }): { { number } }
	local faces: { { number } } = {}
	for i = 1, #v do
		for j = i + 1, #v do
			for k = j + 1, #v do
				local a, b, c = v[i], v[j], v[k]
				local u = { b[1] - a[1], b[2] - a[2], b[3] - a[3] }
				local w = { c[1] - a[1], c[2] - a[2], c[3] - a[3] }
				local n = { u[2] * w[3] - u[3] * w[2], u[3] * w[1] - u[1] * w[3], u[1] * w[2] - u[2] * w[1] }
				local len = math.sqrt(n[1] ^ 2 + n[2] ^ 2 + n[3] ^ 2)
				if len < 1e-9 then
					continue
				end
				n = { n[1] / len, n[2] / len, n[3] / len }
				local d = n[1] * a[1] + n[2] * a[2] + n[3] * a[3]
				local above, below = false, false
				for _, p in v do
					local s = n[1] * p[1] + n[2] * p[2] + n[3] * p[3] - d
					above = above or s > 1e-9
					below = below or s < -1e-9
				end
				if not above then
					table.insert(faces, { n[1], n[2], n[3], d })
				elseif not below then
					table.insert(faces, { -n[1], -n[2], -n[3], -d })
				end
			end
		end
	end
	return faces
end

local function solidOf(p: Part): Solid
	local c, s = p.c, p.s
	if p.kind == K.Ball then
		local r = math.min(s[1], s[2], s[3]) / 2
		return {
			ball = { c[1], c[2], c[3], r },
			lo = { c[1] - r, c[2] - r, c[3] - r },
			hi = { c[1] + r, c[2] + r, c[3] + r },
		}
	elseif p.kind == K.Cylinder then
		local axis = { c[4], c[7], c[10] } -- the part's X in the world: the rotation's first column
		local half, r = s[1] / 2, math.min(s[2], s[3]) / 2
		local lo, hi = {}, {}
		for i = 1, 3 do
			local reach = math.abs(axis[i]) * half + r
			lo[i], hi[i] = c[i] - reach, c[i] + reach
		end
		return { cyl = { c[1], c[2], c[3], axis[1], axis[2], axis[3], half, r }, lo = lo, hi = hi }
	end
	local v: { { number } } = {}
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, k in corners(p.kind) do
		local w = worldOf(c, { k[1] * s[1] / 2, k[2] * s[2] / 2, k[3] * s[3] / 2 })
		table.insert(v, w)
		for i = 1, 3 do
			lo[i], hi[i] = math.min(lo[i], w[i]), math.max(hi[i], w[i])
		end
	end
	return { faces = hullFaces(v), lo = lo, hi = hi }
end

-- the smaller and larger roots of A v^2 + B v + C = 0, or nil (the schoolbook formula)
local function roots(A: number, B: number, C: number): (number?, number?)
	local disc = B * B - 4 * A * C
	if disc < 0 then
		return nil, nil
	end
	local r = math.sqrt(disc)
	local a, b = (-B - r) / (2 * A), (-B + r) / (2 * A)
	return math.min(a, b), math.max(a, b)
end

local function oracleCylinder(k: { number }, x: number, z: number): number?
	local dx, dz = x - k[1], z - k[3]
	local ax, ay, az, half, r = k[4], k[5], k[6], k[7], k[8]
	-- the point (x, cy + v, z): along the axis s = q + v ay; off it, |w|^2 - s^2 <= r^2
	local q = dx * ax + dz * az
	local lo, hi = -math.huge, math.huge
	if math.abs(ay) < 1e-12 then
		if math.abs(q) > half then
			return nil
		end
	else
		local a, b = (-half - q) / ay, (half - q) / ay
		lo, hi = math.min(a, b), math.max(a, b)
	end
	local A, B, C = 1 - ay * ay, -2 * q * ay, dx * dx + dz * dz - q * q - r * r
	if A < 1e-12 then
		if C > 0 then
			return nil
		end
	else
		local v0, v1 = roots(A, B, C)
		if v0 == nil or v1 == nil then
			return nil
		end
		lo, hi = math.max(lo, v0), math.min(hi, v1)
	end
	return if lo <= hi then k[2] + hi else nil
end

-- the solid's top on the vertical line through world (x, z), nil for a miss
local function oracleTop(o: Solid, x: number, z: number): number?
	if x < o.lo[1] - EDGE or x > o.hi[1] + EDGE or z < o.lo[3] - EDGE or z > o.hi[3] + EDGE then
		return nil
	end
	local ball, cyl, faces = o.ball, o.cyl, o.faces
	if ball ~= nil then
		local _, v1 = roots(1, -2 * ball[2], ball[2] ^ 2 + (x - ball[1]) ^ 2 + (z - ball[3]) ^ 2 - ball[4] ^ 2)
		return v1
	elseif cyl ~= nil then
		return oracleCylinder(cyl, x, z)
	end
	local lo, hi = -math.huge, math.huge
	for _, f in faces :: { { number } } do
		local b = f[4] - f[1] * x - f[3] * z
		if f[2] > 1e-12 then
			hi = math.min(hi, b / f[2])
		elseif f[2] < -1e-12 then
			lo = math.max(lo, b / f[2])
		elseif b < 0 then
			return nil
		end
	end
	return if lo <= hi then hi else nil
end

local function oracleAt(solids: { Solid }, x: number, z: number): number?
	local top: number? = nil
	for _, o in solids do
		local y = oracleTop(o, x, z)
		if y ~= nil and (top == nil or y > top) then
			top = y
		end
	end
	return top
end

-- the codes the oracle allows at a centre: its own, and those within EDGE of it across or QUANTUM_SLACK up and down
local NUDGES = { { 0, 0 }, { EDGE, 0 }, { -EDGE, 0 }, { 0, EDGE }, { 0, -EDGE } }
local function allowed(solids: { Solid }, x: number, z: number): ({ [number]: boolean }, number, number?)
	local set: { [number]: boolean } = {}
	local n = 0
	local function add(code: number)
		if not set[code] then
			set[code] = true
			n += 1
		end
	end
	local centre = oracleAt(solids, x, z)
	for _, d in NUDGES do
		add(codeFor(oracleAt(solids, x + d[1], z + d[2])))
	end
	if centre ~= nil then
		add(codeFor(centre - QUANTUM_SLACK))
		add(codeFor(centre + QUANTUM_SLACK))
	end
	return set, n, centre
end

-- The raster, as the walk and the driver would run it

type Built = { tiles: { [number]: string }, painted: number, skipped: number, stopped: number }

-- every tile of h filled by paintTile over the parts that reach it
local function rasterize(h: SkyMaskGrid.Header, parts: { Part }, plane: boolean?): Built
	local r = SkyMaskRaster.new(SkyMaskGrid, h)
	local byTile: { [number]: { SkyMaskRaster.Shape } } = {}
	for _, p in parts do
		local s = shapeOf(p)
		local range = SkyMaskRaster.tiles(r, s.box)
		if range == nil then
			continue
		end
		for tz = range.z0, range.z1 do
			for tx = range.x0, range.x1 do
				local index = tz * h.TilesX + tx + 1
				byTile[index] = byTile[index] or {}
				table.insert(byTile[index], s)
			end
		end
	end
	local out: Built = { tiles = {}, painted = 0, skipped = 0, stopped = 0 }
	for tz = 0, h.TilesZ - 1 do
		for tx = 0, h.TilesX - 1 do
			local index = tz * h.TilesX + tx + 1
			out.tiles[index] = SkyMaskRaster.fillTile(r, tx, tz, function(rr, x, z)
				local stats = SkyMaskRaster.paintTile(rr, x, z, byTile[index] or {}, nil, plane)
				out.painted += stats.painted
				out.skipped += stats.skipped
				out.stopped += if stats.stopped then 1 else 0
			end)
		end
	end
	return out
end

-- the raster's code at grid cell (gx, gz)
local function codeIn(h: SkyMaskGrid.Header, tiles: { [number]: string }, gx: number, gz: number): number
	local t = h.Tile
	local tile = SkyMaskGrid.decodeTile(h, tiles[(gz // t) * h.TilesX + gx // t + 1])
	return SkyMaskGrid.codeAt(h, tile, gx % t, gz % t)
end

type Compare = { cells: number, edges: number, worst: string? }

-- every cell of the raster's tiles against the oracle: equal, or (near an edge) one of the codes allowed there
local function compare(h: SkyMaskGrid.Header, parts: { Part }, tiles: { [number]: string }): Compare
	local solids: { Solid } = {}
	for _, p in parts do
		table.insert(solids, solidOf(p))
	end
	local out: Compare = { cells = 0, edges = 0, worst = nil }
	for gz = 0, h.TilesZ * h.Tile - 1 do
		local tileRow: { [number]: SkyMaskGrid.Tile } = {}
		for gx = 0, h.TilesX * h.Tile - 1 do
			local x = h.OriginX + (gx + 0.5) * h.Cell
			local z = h.OriginZ + (gz + 0.5) * h.Cell
			local tx = gx // h.Tile
			tileRow[tx] = tileRow[tx] or SkyMaskGrid.decodeTile(h, tiles[(gz // h.Tile) * h.TilesX + tx + 1])
			local got = SkyMaskGrid.codeAt(h, tileRow[tx], gx % h.Tile, gz % h.Tile)
			local set, n, centre = allowed(solids, x, z)
			out.cells += 1
			if n > 1 then
				out.edges += 1
			end
			if not set[got] and out.worst == nil then
				out.worst =
					`cell ({gx}, {gz}) at ({x}, {z}): raster code {got}, oracle top {centre} code {codeFor(centre)}`
			end
		end
	end
	return out
end

-- a random part over the grid: any kind, a size from 1 to 20 studs a side, and a turn of one of four sorts
local function randomPart(roll: () -> number, h: SkyMaskGrid.Header): Part
	local kinds = { K.Block, K.Block, K.Wedge, K.CornerWedge, K.Ball, K.Cylinder }
	local kind = kinds[1 + math.floor(roll() * #kinds)]
	local w, d = h.TilesX * h.Tile * h.Cell, h.TilesZ * h.Tile * h.Cell
	local x, z = h.OriginX + roll() * w, h.OriginZ + roll() * d
	local y = BASE + 2 + roll() * 60
	local sort = roll()
	local rot = if sort < 0.4
		then quat(roll() - 0.5, roll() - 0.5, roll() - 0.5, roll() - 0.5)
		elseif sort < 0.7 then yaw(roll() * 2 * math.pi)
		elseif sort < 0.85 then QUARTERS[1 + math.floor(roll() * #QUARTERS)]
		else quat(1, (roll() - 0.5) * 0.4, 0, 0) -- a gentle tilt: box tops above true tops
	return part(kind, x, y, z, rot, 1 + roll() * 19, 1 + roll() * 19, 1 + roll() * 19)
end

-- a random scene: some parts, and in half of them a wide tilted cover over the whole grid with parts below it
local function randomScene(roll: () -> number, h: SkyMaskGrid.Header): { Part }
	local parts: { Part } = {}
	for _ = 1, 1 + math.floor(roll() * 5) do
		table.insert(parts, randomPart(roll, h))
	end
	if roll() < 0.5 then
		local w, d = h.TilesX * h.Tile * h.Cell, h.TilesZ * h.Tile * h.Cell
		local cx, cz = h.OriginX + w / 2, h.OriginZ + d / 2
		-- gentle or steep: a steep cover's low side sits under parts of lower bands, which the block test must paint
		local lean = if roll() < 0.5 then 0.02 else 0.3
		local tilt = quat(1, (roll() - 0.5) * lean, 0, (roll() - 0.5) * lean)
		table.insert(parts, part(K.Block, cx, BASE + 40 + roll() * 30, cz, tilt, w + 8, 1, d + 8))
	end
	return parts
end

-- Tests

-- the samples: random parts for topAt, seeded scenes for the painting, and scenes for the Quantum ceil
local RANDOM_PARTS, SCENES, CEIL_SCENES, FILL_SCENES = 200, 60, 8, 3

-- catches: topAt's closed forms wrong for a kind or a turn (a face sign, a wrong axis, a missing cap, the wrong root)
test("topAt equals the oracle at random points, every kind, random turns", function()
	local roll = seeded(11)
	local checked, edges = 0, 0
	for _ = 1, RANDOM_PARTS do
		local p = randomPart(roll, H)
		local s, o = shapeOf(p), solidOf(p)
		for _ = 1, 20 do
			local x, z = p.c[1] + (roll() - 0.5) * 30, p.c[3] + (roll() - 0.5) * 30
			local got, want = SkyMaskRaster.topAt(s, x, z), oracleTop(o, x, z)
			local near = false
			for _, d in NUDGES do
				near = near or (oracleTop(o, x + d[1], z + d[2]) == nil) ~= (want == nil)
			end
			if near then
				edges += 1
			elseif want == nil or got == nil then
				check(want == got, `{p.kind} at ({x}, {z}): topAt {got}, oracle {want}`)
			else
				check(math.abs(got - want) < 1e-6, `{p.kind} at ({x}, {z}): topAt {got}, oracle {want}`)
			end
			checked += 1
		end
	end
	check(edges < checked / 50, `{edges} of {checked} points near an edge`)
end)

-- catches: the painting differing from the solids at any cell (the flat path's runs, row offsets, clipping to the
-- tile, a part across tiles, the keep-highest) over SCENES seeded scenes
local sceneStats = { painted = 0, skipped = 0, stopped = 0, edges = 0, cells = 0 }
test(`{SCENES} seeded scenes: every cell's code equals the oracle's, outside the edge allowance`, function()
	local roll = seeded(2024)
	for n = 1, SCENES do
		local h = if n % 4 == 0 then H_ODD else H
		local parts = randomScene(roll, h)
		local built = rasterize(h, parts)
		local result = compare(h, parts, built.tiles)
		check(result.worst == nil, `scene {n}: {result.worst}`)
		sceneStats.painted += built.painted
		sceneStats.skipped += built.skipped
		sceneStats.stopped += built.stopped
		sceneStats.edges += result.edges
		sceneStats.cells += result.cells
	end
	check(sceneStats.edges < sceneStats.cells / 50, `{sceneStats.edges} of {sceneStats.cells} cells near an edge`)
	print(`      {sceneStats.cells} cells, {sceneStats.edges} near an edge`)
end)

-- catches: a wrong finality test or skip (a part skipped or a tile stopped while it could still raise a cell),
-- including under tilted covers whose box tops stand above their true tops
test("the plane changes nothing: the seeded scenes with the early stop on and off give identical tiles", function()
	local roll = seeded(2024)
	for n = 1, SCENES do
		local h = if n % 4 == 0 then H_ODD else H
		local parts = randomScene(roll, h)
		local on, off = rasterize(h, parts), rasterize(h, parts, false)
		for index, s in off.tiles do
			eq(on.tiles[index], s, `scene {n} tile {index}`)
		end
		eq(off.skipped + off.stopped, 0, "with the plane off nothing is skipped or stopped")
	end
	check(sceneStats.skipped > 0, "the block test skipped parts")
	check(sceneStats.stopped > 0, "tiles stopped early")
end)

-- catches: a stored height below the real surface (rounding down, an f32 work buffer) or a whole Quantum above it
test("codes respect the Quantum ceil: at or above the surface, less than one Quantum above", function()
	local roll = seeded(99)
	for n = 1, CEIL_SCENES do
		local parts = randomScene(roll, H)
		local solids: { Solid } = {}
		for _, p in parts do
			table.insert(solids, solidOf(p))
		end
		local tiles = rasterize(H, parts).tiles
		for gz = 0, H.TilesZ * H.Tile - 1 do
			for gx = 0, H.TilesX * H.Tile - 1 do
				local x, z = H.OriginX + (gx + 0.5) * H.Cell, H.OriginZ + (gz + 0.5) * H.Cell
				local _, count, top = allowed(solids, x, z)
				local code = codeIn(H, tiles, gx, gz)
				if count == 1 and code > 0 and top ~= nil then
					local stored = BASE + (code - 1) * QUANTUM
					check(stored >= top and stored < top + QUANTUM, `scene {n} ({gx}, {gz}): {stored} for {top}`)
				end
			end
		end
	end
	-- a roof a hair above a code step, high up: an f32 there (a step of about 6e-5 studs) would round it onto the step
	local roof = BASE + 2480 * QUANTUM + 1e-6
	local tiles = rasterize(H, { part(K.Block, 0, roof - 0.5, 0, nil, 10, 1, 10) }).tiles
	local gx, gz = math.floor((0 - H.OriginX) / H.Cell), math.floor((0 - H.OriginZ) / H.Cell)
	local stored = BASE + (codeIn(H, tiles, gx, gz) - 1) * QUANTUM
	check(stored >= roof and stored < roof + QUANTUM, `the high roof at {roof} stored at {stored}`)
end)

-- catches: a centre on an edge read open (the rule is covered), or a cell past the edge read covered, on the flat
-- path, the per-cell path and a quarter-turned part
test("a centre exactly on a part's edge is covered; the next centre out is not", function()
	-- origin 0, Cell 2: centres on odd studs, and parts ending on them
	local h = SkyMaskGrid.header(0, 0, 2, 16, 1, 1, BASE, QUANTUM, "edges")
	local cases = {
		part(K.Block, 3, 5, 5, nil, 4, 2, 4), -- x 1..5, z 3..7: the flat path
		part(K.Wedge, 3, 5, 5, nil, 4, 2, 4), -- the same footprint by faces
		part(K.Block, 3, 5, 5, QUARTERS[2], 2, 4, 4), -- local X up: x 1..5 from Size.Y, z 3..7
	}
	for n, p in cases do
		local tiles = rasterize(h, { p }).tiles
		for gz = 0, 5 do
			for gx = 0, 4 do
				local inside = gx >= 0 and gx <= 2 and gz >= 1 and gz <= 3
				eq(codeIn(h, tiles, gx, gz) > 0, inside, `case {n} cell ({gx}, {gz})`)
			end
		end
	end
end)

-- The plan's scenes, over H: each against the oracle, and the same with the plane off
local SLAB = 1 -- studs: a floor's thickness
local PLAN_SCENES: { [string]: { Part } } = {
	-- a roof with a square hole across the border of tiles 0 and 1 (gx 15/16 is world x -9)
	roofWithHole = {
		part(K.Block, -25, 30, -7, nil, 24, SLAB, 32), -- the roof west of the hole
		part(K.Block, 7, 30, -7, nil, 24, SLAB, 32), -- east of it
		part(K.Block, -9, 30, -17, nil, 8, SLAB, 12), -- south of it
		part(K.Block, -9, 30, 3, nil, 8, SLAB, 12), -- north of it
		part(K.Block, -9, 2, -7, nil, 40, SLAB, 40), -- the floor below, seen through the hole
	},
	overhang = {
		part(K.Block, 10, 20, 0, nil, 30, SLAB, 20), -- a roof
		part(K.Block, 30, 26.4, 0, nil, 14, SLAB, 10), -- a canopy over its edge and the open ground past it
	},
	balcony = {
		part(K.Block, 0, 40, 0, yaw(math.rad(-30.928)), 30, SLAB, 30), -- the tower's floor, turned as the Building is
		part(K.Block, 18, 34, 6, yaw(math.rad(-30.928)), 8, SLAB, 6), -- a balcony below it, sticking out
		part(K.Wedge, 18, 35.5, 6, yaw(math.rad(-30.928)), 8, 2, 1), -- its sloped rail
	},
	glassRoof = { -- the walk passes glass as blocking; the raster treats it as any part
		part(K.Block, -20, 12.05, 10, nil, 10, 0.2, 10),
		part(K.Block, -20, 6, 10, nil, 12, SLAB, 12),
	},
	-- an invisible volume above a roof: the walk leaves it out, so only the roof is passed
	invisibleVolume = { part(K.Block, 20, 18, 5, nil, 20, SLAB, 20) },
	-- a part across four tiles (the corner of tiles 0, 1, 3 and 4 is world (-9, 9))
	acrossFour = { part(K.CornerWedge, -9, 10, 9, quat(1, 0.1, 0.3, 0.05), 14, 6, 12) },
	-- a pitched roof (a wedge, its box top in band 2) over every cell of the block from world (-9, -23) to (7, -7),
	-- and a dormer in band 1 poking through its low side: the dormer's box top is above the block's lowest roof
	-- height but less than a band above it, so a skip one band too eager loses it
	pitchedRoof = {
		part(K.Wedge, 7, 30, -7, nil, 40, 30, 40),
		part(K.Block, -2, 24, -12, nil, 6, 12, 6),
	},
	-- a part wholly outside the grid: it paints nothing and reaches no tile
	outside = { part(K.Block, 500, 10, 500, nil, 10, 1, 10), part(K.Ball, -9, 4, 9, nil, 6, 6, 6) },
}
-- stacked floors: a tower of 40 floors over two tiles, with fittings on each, all under its roof
PLAN_SCENES.stackedFloors = {}
for level = 0, 39 do
	local y = level * 4
	table.insert(PLAN_SCENES.stackedFloors, part(K.Block, -9, y, -7, nil, 70, SLAB, 40)) -- tiles 1 and 2 whole
	table.insert(PLAN_SCENES.stackedFloors, part(K.Cylinder, -9 + level % 7, y + 1.5, -7, QUARTERS[2], 2, 1, 1))
	table.insert(PLAN_SCENES.stackedFloors, part(K.Ball, -20, y + 1, 0, nil, 1.5, 1.5, 1.5))
end

-- catches: a plan scene's shadow wrong (the hole filled or the floor below lost, the overhang clipped at a tile
-- border, the balcony under the turned floor, the glass roof missed, a dormer lost under a pitched roof, a part across
-- tiles clipped) or the plane changing it
test("the plan's scenes equal the oracle, with the plane on and off", function()
	for name, parts in PLAN_SCENES do
		local on, off = rasterize(H, parts), rasterize(H, parts, false)
		local result = compare(H, parts, on.tiles)
		check(result.worst == nil, `{name}: {result.worst}`)
		for index, s in off.tiles do
			eq(on.tiles[index], s, `{name} tile {index}, plane on and off`)
		end
	end
	-- the hole shows the floor below: world (-9, -7) is the hole's middle, inside gx 15..16, gz 7..8
	local tiles = rasterize(H, PLAN_SCENES.roofWithHole).tiles
	eq(codeIn(H, tiles, 16, 8), codeFor(2 + SLAB / 2), "the hole reads the floor below")
	eq(codeIn(H, tiles, 4, 8), codeFor(30 + SLAB / 2), "the roof reads its top")
	-- the dormer shows through the roof: world (-2, -12), gx 19, gz 5
	eq(codeIn(H, rasterize(H, PLAN_SCENES.pitchedRoof).tiles, 19, 5), codeFor(30), "the dormer over the roof")
	-- the floors stop the tower's tiles early, and the part outside the grid reaches no tile
	check(rasterize(H, PLAN_SCENES.stackedFloors).stopped > 0, "the stacked floors stop early")
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	local outside = shapeOf(PLAN_SCENES.outside[1])
	eq(SkyMaskRaster.tiles(r, outside.box), nil, "outside: no tile")
	local across = SkyMaskRaster.tiles(r, shapeOf(PLAN_SCENES.acrossFour[1]).box) :: SkyMaskRaster.Range
	eq(`{across.x0} {across.x1} {across.z0} {across.z1}`, "0 1 0 1", "the corner wedge reaches four tiles")
end)

-- The driver and the ray cells

-- catches: the driver and buildTile sampling different centres or coding heights differently, so the ray filler in
-- the new driver would not reproduce the existing mask
test("fillTile with rayFiller gives buildTile's string", function()
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	local roll = seeded(5)
	for _ = 1, FILL_SCENES do
		local solids: { Solid } = {}
		for _, p in randomScene(roll, H) do
			table.insert(solids, solidOf(p))
		end
		local function heightAt(x: number, z: number): number?
			local top = oracleAt(solids, x, z)
			return if top ~= nil and top >= BASE then top else nil
		end
		for tz = 0, H.TilesZ - 1 do
			for tx = 0, H.TilesX - 1 do
				local want = SkyMaskGrid.buildTile(H, tx, tz, heightAt)
				eq(SkyMaskRaster.fillTile(r, tx, tz, SkyMaskRaster.rayFiller(heightAt)), want, `tile ({tx}, {tz})`)
			end
		end
	end
end)

-- catches: a ray cast where the raster already covers the cell, a cell under a mesh box missed, the ray starting at
-- the wrong height or running past the height so far, or a hit not raising the cell
test("eachRayCell: one ray per open or lower cell under the highest mesh box, from RayAbove over it", function()
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	local roof = shapeOf(part(K.Block, -33, 20, -15, nil, 16, SLAB, 16)) -- cells 0..7 of tile 0 both ways, top 20.5
	local low = SkyMaskPlan.box({ -29, 5, -15, table.unpack(IDENTITY) }, 8, 4, 4) -- under the roof: no rays there
	local high = SkyMaskPlan.box({ -25, 30, -11, table.unpack(IDENTITY) }, 8, 6, 8) -- over the roof's corner and past it
	local tall = SkyMaskPlan.box({ -23, 33, -11, table.unpack(IDENTITY) }, 4, 4, 4) -- inside high's span, higher
	local calls: { [number]: { number } } = {}
	local s = SkyMaskRaster.fillTile(r, 0, 0, function(rr, tx, tz)
		SkyMaskRaster.paintTile(rr, tx, tz, { roof })
		SkyMaskRaster.eachRayCell(rr, tx, tz, { low, high, tall }, function(cx, cz, x, z, fromY, toY)
			calls[cz * H.Tile + cx] = { x, z, fromY, toY }
			SkyMaskRaster.raise(rr, cx, cz, 25) -- the mesh's surface
		end)
	end)
	local tile = SkyMaskGrid.decodeTile(H, s)
	for cz = 0, H.Tile - 1 do
		for cx = 0, H.Tile - 1 do
			local inHigh = cx >= 6 and cx <= 9 and cz >= 4 and cz <= 7
			local inTall = cx >= 8 and cx <= 9 and cz >= 5 and cz <= 6
			local underRoof = cx <= 7 and cz <= 7
			local call = calls[cz * H.Tile + cx]
			eq(call ~= nil, inHigh, `a ray at ({cx}, {cz})`)
			if call ~= nil then
				eq(call[3], (if inTall then 35 else 33) + SkyMaskRaster.RayAbove, `({cx}, {cz}) starts`)
				eq(call[4], if underRoof then 20 + SLAB / 2 else BASE, `({cx}, {cz}) ends`)
				eq(SkyMaskGrid.codeAt(H, tile, cx, cz), codeFor(25), `({cx}, {cz}) raised`)
			end
		end
	end
end)

-- catches: an unsliced stretch in the ray cells (many wide mesh boxes read with no step between them, or a covered
-- area walked with none), which would stall Studio past the slicer's budget. The work is charged to a fake clock as
-- the header's steps close it: each box's cells in the tile, then each row of the boxes' area, at PER_CELL a cell;
-- whatever no step closed lands in the last slice
test("eachRayCell: many wide mesh boxes never pass the budget plus one step", function()
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	local cellsInTile = H.Tile * H.Tile
	local perCell = SkyMaskPlan.Budget / (4 * cellsInTile) -- one box over the whole tile is a quarter of a budget
	local wide = SkyMaskPlan.box({ -25, 10, -7, table.unpack(IDENTITY) }, 40, 4, 40) -- past tile 0 on every side
	local boxes: { SkyMaskRaster.Box } = table.create(200, wide) -- 50 budgets of work in pass 1 alone
	local roof = shapeOf(part(K.Block, -25, 30, -7, nil, 40, SLAB, 40)) -- over the boxes: no ray is cast
	local units: { number } = table.create(#boxes, cellsInTile * perCell)
	for _ = 1, H.Tile do
		table.insert(units, H.Tile * perCell) -- the rows of the area
	end
	local total = 0
	for _, u in units do
		total += u
	end
	local t, sliceStart, charged, steps, rays = 0, 0, 0, 0, 0
	local slices: { number } = {}
	local slicer = SkyMaskPlan.slicer(function(): number
		return t
	end, function()
		table.insert(slices, t - sliceStart)
		t += 1 / 60
		sliceStart = t
	end, function(): boolean
		return false
	end)
	SkyMaskRaster.fillTile(r, 0, 0, function(rr, tx, tz)
		SkyMaskRaster.paintTile(rr, tx, tz, { roof })
		SkyMaskRaster.eachRayCell(rr, tx, tz, boxes, function()
			rays += 1
		end, function()
			steps += 1
			local cost = units[steps] or 0
			t += cost
			charged += cost
			SkyMaskPlan.step(slicer)
		end)
	end)
	t += total - charged -- the work no step closed
	table.insert(slices, t - sliceStart)
	SkyMaskPlan.finish(slicer)
	eq(rays, 0, "the roof covers every cell")
	local longest = 0
	for _, s in slices do
		longest = math.max(longest, s)
	end
	check(longest <= SkyMaskPlan.Budget + cellsInTile * perCell, `the longest slice {longest} s`)
	eq(steps, #units, "a step after each box and each row")
end)

-- catches: a dense tile the plane skips almost whole, or parts that miss the tile, read with no step between them (the
-- skip and the miss paths stepping nowhere), so a tile of thousands of parts runs in one slice
test("paintTile steps after every part, painted, skipped or missing the tile", function()
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	-- over the west half of tile 0 (x -41 to -25) in the top band; the east half stays open, so the plane never stops
	local roof = shapeOf(part(K.Block, -33, 40, -7, nil, 16, SLAB, 40))
	local shapes: { SkyMaskRaster.Shape } = { roof }
	for i = 1, 300 do
		-- under the roof a band lower (skipped: its blocks are final) or past the grid (missing the tile)
		local x = if i % 2 == 0 then -33 else 200
		table.insert(shapes, shapeOf(part(K.Block, x, 40 - SkyMaskRaster.Band - 2, -7, nil, 2, 1, 2)))
	end
	local steps = 0
	SkyMaskRaster.fillTile(r, 0, 0, function(rr, tx, tz)
		local stats = SkyMaskRaster.paintTile(rr, tx, tz, shapes, function()
			steps += 1
		end)
		eq(stats.painted, 1, "only the roof painted")
		eq(stats.stopped, false, "the plane never stops the tile")
		eq(stats.skipped, 150, "the parts under the roof skipped")
	end)
	eq(steps, #shapes + #shapes // SkyMaskPlan.Stride, "a step per part read and every Stride grouped")
end)

-- catches: bad parts read as something (a ray part painted, a wrong component count, a zero size)
test("bad shapes and kinds raise errors", function()
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	for _, bad in
		{
			function()
				SkyMaskRaster.shape(K.Ray, { 0, 0, 0, table.unpack(IDENTITY) }, 1, 1, 1)
			end,
			function()
				SkyMaskRaster.shape(K.Block, { 0, 0, 0 }, 1, 1, 1)
			end,
			function()
				SkyMaskRaster.shape(K.Block, { 0, 0, 0, table.unpack(IDENTITY) }, 0, 1, 1)
			end,
			function()
				SkyMaskRaster.partHash(r, 99, { 0, 0, 0, table.unpack(IDENTITY) }, 1, 1, 1)
			end,
			function()
				SkyMaskRaster.fillTile(
					r,
					H.TilesX,
					0,
					SkyMaskRaster.rayFiller(function()
						return nil
					end)
				)
			end,
		}
	do
		check(not pcall(bad), "expected an error")
	end
end)

-- Offline timings: printed, never asserted. The real grid's Cell and Tile (WeatherConfig.Mask)

local function timeTile(name: string, parts: { Part }, plane: boolean?)
	local mask = WeatherConfig.Mask
	local side = mask.Cell * mask.Tile
	local h = SkyMaskGrid.header(0, 0, mask.Cell, mask.Tile, 1, 1, BASE, mask.Quantum, "timing")
	local r = SkyMaskRaster.new(SkyMaskGrid, h)
	local shapes: { SkyMaskRaster.Shape } = {}
	for _, p in parts do
		local c = table.clone(p.c)
		c[1], c[3] = c[1] * side, c[3] * side -- the parts' places are given in tiles
		table.insert(shapes, SkyMaskRaster.shape(p.kind, c, p.s[1], p.s[2], p.s[3]))
	end
	local runs, stats = 1, nil
	local t0 = os.clock()
	for _ = 1, runs do
		SkyMaskRaster.fillTile(r, 0, 0, function(rr, tx, tz)
			stats = SkyMaskRaster.paintTile(rr, tx, tz, shapes, nil, plane)
		end)
	end
	local seconds = (os.clock() - t0) / runs
	local s = stats :: SkyMaskRaster.PaintStats
	print(
		string.format(
			"TIME  %s: %d parts, %.0f us a tile, %.3f us a cell (painted %d, skipped %d, stopped %s)",
			name,
			#parts,
			seconds * 1e6,
			seconds * 1e6 / (mask.Tile * mask.Tile),
			s.painted,
			s.skipped,
			tostring(s.stopped)
		)
	)
end

local function timings()
	local roll = seeded(77)
	local busy: { Part } = {}
	for _ = 1, 400 do -- walls, slabs and props turned on plan, and some turned freely, over 40 floors
		local turn = if roll() < 0.8 then yaw(roll() * math.pi) else quat(roll(), roll(), roll(), roll())
		local level = math.floor(roll() * 40) * 4
		table.insert(busy, part(K.Block, roll(), level + roll() * 3, roll(), turn, 1 + roll() * 30, 1, 1 + roll() * 30))
	end
	local sparse: { Part } = {}
	for _ = 1, 20 do
		table.insert(sparse, part(K.Block, roll(), roll() * 10, roll(), yaw(roll()), 2 + roll() * 6, 3, 2 + roll() * 6))
	end
	local covered = table.clone(busy)
	table.insert(covered, part(K.Block, 0.5, 170, 0.5, nil, 140, SLAB, 140)) -- a roof over the whole tile
	timeTile("busy tile", busy)
	timeTile("busy tile, plane off", busy, false)
	timeTile("sparse tile", sparse)
	timeTile("covered tile", covered)
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	local t0 = os.clock()
	for _, p in busy do
		for _ = 1, 100 do
			SkyMaskRaster.partHash(r, p.kind, p.c, p.s[1], p.s[2], p.s[3])
		end
	end
	print(string.format("TIME  partHash: %.2f us a part", (os.clock() - t0) * 1e6 / (#busy * 100)))
end
timings()

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
