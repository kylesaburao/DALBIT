--!strict
-- Offline tests for the sky mask's grid (brief 66 answer 21.5: the pure module studio/sky/client/SkyMaskGrid.luau).
-- Run from the repo root:
--     luau studio/sky/tests/skymaskgrid.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The grid and the
-- scene below are the tests' own, not WeatherConfig.Mask's, so the expectations don't move when the mask is tuned. The
-- grid has a negative, fractional origin, a cell that isn't 1 and more tiles along X than Z, and the scene has no
-- symmetry and features across tile borders, so a swapped axis, a truncation in place of floor or a transposed index
-- shows. Expected heights come from the scene's own definition (the top surface over each cell centre, brute force),
-- quantized by the contract's formula written here; the encoded strings are the format written out by hand. SkyMaskLive
-- is runtime glue and is checked in the place.
local SkyMaskGrid = require("../client/SkyMaskGrid")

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

local function raises(fn: () -> (), what: string)
	local ok = pcall(fn)
	if ok then
		error(what .. ": expected an error", 2)
	end
end

-- the tests' grid: 3 by 2 tiles of 4 by 4 cells, 3 studs each
local OX, OZ = -37.5, -20.25
local CELL, TILE, TILES_X, TILES_Z = 3, 4, 3, 2
local BASE, QUANTUM = -10, 0.25
local CELLS_X, CELLS_Z = TILE * TILES_X, TILE * TILES_Z

local H = SkyMaskGrid.header(OX, OZ, CELL, TILE, TILES_X, TILES_Z, BASE, QUANTUM, "scene")

-- the scene, in cells (gx0..gx1 and gz0..gz1 inclusive), each a flat slab's top in world studs. Heights off the
-- quantum grid on purpose, so quantizing up shows
type Slab = { gx0: number, gx1: number, gz0: number, gz1: number, top: number }
local GROUND: Slab = { gx0 = 0, gx1 = CELLS_X - 1, gz0 = 0, gz1 = CELLS_Z - 1, top = -4.1 }
local ROOF: Slab = { gx0 = 1, gx1 = 7, gz0 = 1, gz1 = 3, top = 7.3 } -- crosses the tile border at gx 3/4
local HOLE = { gx0 = 3, gx1 = 4, gz0 = 2, gz1 = 2 } -- a square hole in ROOF, across the same border
local OVERHANG: Slab = { gx0 = 6, gx1 = 9, gz0 = 3, gz1 = 5, top = 12.6 } -- over ROOF's edge and open ground
local LOWER: Slab = { gx0 = 1, gx1 = 2, gz0 = 1, gz1 = 2, top = 2 } -- a floor under ROOF, shaded by it
local GLASS: Slab = { gx0 = 9, gx1 = 10, gz0 = 0, gz1 = 1, top = 5.05 } -- a thin glass roof
local NO_HIT = { gx = 11, gz = 7 } -- nothing at all: open to the bottom

local function inCells(r: { gx0: number, gx1: number, gz0: number, gz1: number }, gx: number, gz: number): boolean
	return gx >= r.gx0 and gx <= r.gx1 and gz >= r.gz0 and gz <= r.gz1
end

-- the cell holding world (x, z), by the contract's floor
local function cellOf(x: number, z: number): (number, number)
	return math.floor((x - OX) / CELL), math.floor((z - OZ) / CELL)
end

-- the scene's top surface over cell (gx, gz), nil for no hit (the brute-force answer)
local function topOfCell(gx: number, gz: number): number?
	if gx == NO_HIT.gx and gz == NO_HIT.gz then
		return nil
	end
	local top: number? = nil
	for _, slab in { GROUND, LOWER, OVERHANG, GLASS, ROOF } do
		local isHole = slab == ROOF and inCells(HOLE, gx, gz)
		if inCells(slab, gx, gz) and not isHole and (top == nil or slab.top > top) then
			top = slab.top
		end
	end
	return top
end

-- the ray the constructor would cast: the scene's top at world (x, z)
local function scene(x: number, z: number): number?
	local gx, gz = cellOf(x, z)
	return topOfCell(gx, gz)
end

-- the contract's code and height for a surface at world y
local function codeFor(top: number?): number
	return if top == nil then 0 else math.ceil((top - BASE) / QUANTUM) + 1
end
local function quantized(top: number): number
	return BASE + (codeFor(top) - 1) * QUANTUM
end

local function centre(g: number, origin: number): number
	return origin + (g + 0.5) * CELL
end

local function buildAll(): { [number]: string }
	local tiles: { [number]: string } = {}
	for tz = 0, TILES_Z - 1 do
		for tx = 0, TILES_X - 1 do
			tiles[tz * TILES_X + tx + 1] = SkyMaskGrid.buildTile(H, tx, tz, scene)
		end
	end
	return tiles
end

local TILES = buildAll()
test("publication requires every tile even with intact header and sums", function()
	local tiles = table.clone(TILES)
	eq(SkyMaskGrid.complete(H, tiles), true, "complete")
	tiles[1] = nil
	eq(SkyMaskGrid.complete(H, tiles), false, "missing first module")
	tiles[TILES_X * TILES_Z + 1] = TILES[1]
	eq(SkyMaskGrid.complete(H, tiles), false, "wrong index with matching count")
	eq(SkyMaskGrid.complete(H, buildAll()), true, "full rebuild")
end)

-- catches: the encoder and decoder disagreeing on a cell, on either kind, or the tile index transposed
test("every tile round-trips: each cell's code is the scene's, uniform and run-length", function()
	local kinds = SkyMaskGrid.stats(TILES)
	eq(kinds.tiles, TILES_X * TILES_Z, "tiles")
	eq(kinds.uniform >= 1 and kinds.uniform < kinds.tiles, true, "both kinds present")
	for tz = 0, TILES_Z - 1 do
		for tx = 0, TILES_X - 1 do
			local tile = SkyMaskGrid.decodeTile(H, TILES[tz * TILES_X + tx + 1])
			for cz = 0, TILE - 1 do
				for cx = 0, TILE - 1 do
					local gx, gz = tx * TILE + cx, tz * TILE + cz
					eq(SkyMaskGrid.codeAt(H, tile, cx, cz), codeFor(topOfCell(gx, gz)), `cell ({gx}, {gz})`)
				end
			end
		end
	end
end)

-- catches: a tile of one code stored as runs, so equal data gives different strings or the size balloons
test("a tile of one code is the uniform kind, 3 bytes", function()
	local s = SkyMaskGrid.buildTile(H, 0, 1, scene) -- gx 0..3, gz 4..7: ground only
	eq(s, TILES[1 * TILES_X + 0 + 1], "the built tile")
	eq(SkyMaskGrid.stats({ s }).uniform, 1, "uniform")
	eq(#s, 4, "3 bytes as base64")
	eq(SkyMaskGrid.stats({ s }).bytes, 4, "stats counts the stored base64 bytes")
end)

-- catches: a row equal to the row before written as runs, and the repeat marker misread on decode
test("rows that repeat are stored as the repeat marker and round-trip", function()
	local stripe = { 3, 9, 9, 3 } -- the codes along cx, the same on every row: three runs, then three repeats
	local function striped(x: number, _z: number): number?
		local gx = cellOf(x, 0)
		return BASE + (stripe[gx % TILE + 1] - 1) * QUANTUM
	end
	local s = SkyMaskGrid.buildTile(H, 1, 0, striped)
	-- the kind byte, row 0's three (count, code) pairs, then TILE - 1 two-byte markers; as base64
	local bytes = 1 + 3 * 4 + (TILE - 1) * 2
	eq(#s, math.ceil(bytes / 3) * 4, "encoded length")
	eq(SkyMaskGrid.stats({ s }).bytes, math.ceil(bytes / 3) * 4, "stats counts the stored base64 bytes")
	local tile = SkyMaskGrid.decodeTile(H, s)
	for cz = 0, TILE - 1 do
		for cx = 0, TILE - 1 do
			eq(SkyMaskGrid.codeAt(H, tile, cx, cz), stripe[cx + 1], `cell ({cx}, {cz})`)
		end
	end
end)

-- catches: the decoder reading a layout other than the header's written format (byte order, row order, the marker)
test("hand-encoded tiles in the written format decode", function()
	local uniform = SkyMaskGrid.decodeTile(H, "AAUA") -- kind 0, code 5
	eq(SkyMaskGrid.codeAt(H, uniform, 3, 2), 5, "uniform")
	-- kind 1: row 0 (4, 7); row 1 repeat; row 2 (1, 1) (3, 2); row 3 repeat
	local runs = SkyMaskGrid.decodeTile(H, "AQQABwAAAAEAAQADAAIAAAA=")
	local want = { { 7, 7, 7, 7 }, { 7, 7, 7, 7 }, { 1, 2, 2, 2 }, { 1, 2, 2, 2 } }
	for cz = 0, TILE - 1 do
		for cx = 0, TILE - 1 do
			eq(SkyMaskGrid.codeAt(H, runs, cx, cz), want[cz + 1][cx + 1], `runs ({cx}, {cz})`)
		end
	end
end)

-- catches: malformed data read as something, so a broken mask passes silently
test("malformed tiles raise errors", function()
	raises(function()
		SkyMaskGrid.decodeTile(H, "AwUA")
	end, "unknown kind")
	raises(function()
		SkyMaskGrid.decodeTile(H, "AQAABAAHAAQABwAEAAcA")
	end, "a repeat on row 0")
	raises(function()
		SkyMaskGrid.decodeTile(H, "AQMABwACAAgABAAHAAQABwAEAAcA")
	end, "a row's counts past the tile")
	raises(function()
		SkyMaskGrid.decodeTile(H, "AQQABwAAAAEAAQADAAIAAAAA")
	end, "bytes past the last row")
	raises(function()
		SkyMaskGrid.decodeTile(H, "AAUAAA==")
	end, "a uniform tile too long")
	raises(function()
		SkyMaskGrid.decodeTile(H, "AA*A")
	end, "a character outside base64")
	raises(function()
		SkyMaskGrid.decodeTile(H, "AAU")
	end, "base64 length not a multiple of 4")
end)

-- catches: quantizing down (rain stopping inside a roof), an axis swap, a floor/truncation mix-up, and the shaded
-- lower floor showing through
test("height is the scene's top surface quantized up, at every cell centre", function()
	local mask = SkyMaskGrid.new(H, TILES)
	for gz = 0, CELLS_Z - 1 do
		for gx = 0, CELLS_X - 1 do
			local x, z = centre(gx, OX), centre(gz, OZ)
			local top = topOfCell(gx, gz)
			local got = SkyMaskGrid.height(mask, x, z)
			if top == nil then
				eq(got, nil, `no hit at ({gx}, {gz})`)
			else
				eq(got, quantized(top), `height at ({gx}, {gz})`)
				local g = got :: number
				eq(g >= top and g - top < QUANTUM, true, `within a step above the surface at ({gx}, {gz})`)
			end
		end
	end
	eq(SkyMaskGrid.height(mask, centre(1, OX), centre(1, OZ)), quantized(ROOF.top), "the roof over the lower floor")
end)

-- catches: covered answering open under a roof, or covered over the roof, in the hole or on open ground
test("covered: just below a roof yes, just above it no, the hole and open ground no", function()
	local mask = SkyMaskGrid.new(H, TILES)
	local roofTop = quantized(ROOF.top)
	local x, z = centre(5, OX), centre(1, OZ) -- under ROOF, clear of the overhang and the hole
	eq(SkyMaskGrid.covered(mask, x, roofTop - 0.01, z), true, "just below the roof")
	eq(SkyMaskGrid.covered(mask, x, roofTop + 0.01, z), false, "just above the roof")
	eq(SkyMaskGrid.covered(mask, x, ROOF.top - 1, z), true, "a stud under the roof's real surface")
	local hx, hz = centre(HOLE.gx0, OX), centre(HOLE.gz0, OZ)
	eq(SkyMaskGrid.covered(mask, hx, ROOF.top - 1, hz), false, "in the hole")
	eq(SkyMaskGrid.covered(mask, centre(0, OX), GROUND.top + 1, centre(6, OZ)), false, "on open ground")
	local ox, oz = centre(8, OX), centre(5, OZ) -- the overhang over open ground
	eq(SkyMaskGrid.covered(mask, ox, GROUND.top + 1, oz), true, "under the overhang")
	local gx, gz = centre(10, OX), centre(0, OZ)
	eq(SkyMaskGrid.covered(mask, gx, GLASS.top - 0.5, gz), true, "under the thin glass")
	eq(SkyMaskGrid.covered(mask, centre(NO_HIT.gx, OX), BASE - 100, centre(NO_HIT.gz, OZ)), false, "no hit")
end)

-- catches: a point past the grid's edge wrapping into a tile, and the low edge read as inside by truncation
test("outside the grid: nil and false", function()
	local mask = SkyMaskGrid.new(H, TILES)
	local inX, inZ = centre(0, OX), centre(0, OZ)
	local points = {
		{ OX - 0.01, inZ },
		{ OX + CELLS_X * CELL, inZ },
		{ inX, OZ - 0.01 },
		{ inX, OZ + CELLS_Z * CELL },
		{ 0 / 0, inZ },
		{ inX, math.huge },
	}
	for i, p in points do
		eq(SkyMaskGrid.height(mask, p[1], p[2]), nil, `height {i}`)
		eq(SkyMaskGrid.covered(mask, p[1], BASE - 100, p[2]), false, `covered {i}`)
	end
	eq(SkyMaskGrid.height(mask, OX, OZ) ~= nil, true, "the low corner is inside")
end)

-- catches: a missing tile raising an error or reading as something other than open
test("a missing tile index reads as code 0", function()
	local tiles = table.clone(TILES)
	tiles[0 * TILES_X + 1 + 1] = nil -- tile (1, 0): the roof's hole and the overhang
	local mask = SkyMaskGrid.new(H, tiles)
	for cz = 0, TILE - 1 do
		for cx = 0, TILE - 1 do
			local x, z = centre(TILE + cx, OX), centre(cz, OZ)
			eq(SkyMaskGrid.height(mask, x, z), nil, `missing ({cx}, {cz})`)
			eq(SkyMaskGrid.covered(mask, x, BASE - 100, z), false, `missing covered ({cx}, {cz})`)
		end
	end
	eq(SkyMaskGrid.height(mask, centre(1, OX), centre(1, OZ)), quantized(ROOF.top), "a neighbouring tile still reads")
end)

-- catches: a height the u16 codes can't hold clamped silently, and bad headers accepted
test("out-of-range heights and bad headers raise errors", function()
	raises(function()
		SkyMaskGrid.buildTile(H, 0, 0, function()
			return BASE - 0.01
		end)
	end, "below Base")
	raises(function()
		SkyMaskGrid.buildTile(H, 0, 0, function()
			return BASE + 65535 * QUANTUM
		end)
	end, "past the top code")
	raises(function()
		SkyMaskGrid.buildTile(H, 0, 0, function()
			return 0 / 0
		end)
	end, "not finite")
	raises(function()
		SkyMaskGrid.buildTile(H, TILES_X, 0, scene)
	end, "a tile outside the grid")
	eq(
		SkyMaskGrid.decodeTile(
			H,
			SkyMaskGrid.buildTile(H, 0, 0, function()
				return BASE + 65534 * QUANTUM
			end)
		).code,
		65535,
		"the top code itself"
	)
	raises(function()
		SkyMaskGrid.header(OX, OZ, 0, TILE, TILES_X, TILES_Z, BASE, QUANTUM, "")
	end, "Cell 0")
	raises(function()
		SkyMaskGrid.header(OX, OZ, CELL, 65536, TILES_X, TILES_Z, BASE, QUANTUM, "")
	end, "Tile past a u16 count")
	raises(function()
		SkyMaskGrid.header(OX, OZ, CELL, TILE, 1.5, TILES_Z, BASE, QUANTUM, "")
	end, "TilesX not an integer")
	raises(function()
		SkyMaskGrid.header(OX, OZ, CELL, TILE, TILES_X, TILES_Z, BASE, 0, "")
	end, "Quantum 0")
end)

-- the brute-force maxIn: every cell the rect touches by the contract's floor rule, inside the grid, quantized
local function bruteMax(x0: number, z0: number, x1: number, z1: number, missing: number?): number?
	local gx0, gz0 = cellOf(x0, z0)
	local gx1, gz1 = cellOf(x1, z1)
	local best: number? = nil
	for gz = math.max(gz0, 0), math.min(gz1, CELLS_Z - 1) do
		for gx = math.max(gx0, 0), math.min(gx1, CELLS_X - 1) do
			local inMissing = missing ~= nil and (gz // TILE) * TILES_X + gx // TILE + 1 == missing
			local top = if inMissing then nil else topOfCell(gx, gz)
			if top ~= nil and (best == nil or quantized(top) > best) then
				best = quantized(top)
			end
		end
	end
	return best
end

-- rect edges: outside each side, on cell and tile edges, inside cells, across the whole grid
local function edges(origin: number, cells: number): { number }
	local out = { origin - 5, origin - CELL, origin }
	for _, g in { 0.4, 1, 2.6, TILE - 0.5, TILE, TILE + 1.3, 2 * TILE - 1, 2 * TILE, cells - 1.5, cells } do
		table.insert(out, origin + g * CELL)
	end
	table.insert(out, origin + cells * CELL + 4)
	return out
end

-- catches: a block maximum read for a block the rect only partly covers, a tile skipped wrongly, a rect edge on a
-- cell edge taking the wrong cell, or a rect past the grid wrapping
test("maxIn equals the brute force over every rect, at every block size, with a missing tile", function()
	local xs, zs = edges(OX, CELLS_X), edges(OZ, CELLS_Z)
	local missing = 0 * TILES_X + 1 + 1 -- tile (1, 0)
	local without = table.clone(TILES)
	without[missing] = nil
	for _, block in { 1, 2, TILE } do
		for _, case in { { tiles = TILES, missing = nil :: number? }, { tiles = without, missing = missing } } do
			local mask = SkyMaskGrid.new(H, case.tiles, block)
			for _, x0 in xs do
				for _, x1 in xs do
					for _, z0 in zs do
						for _, z1 in zs do
							if x0 <= x1 and z0 <= z1 then
								local want = bruteMax(x0, z0, x1, z1, case.missing)
								local got = SkyMaskGrid.maxIn(mask, x0, z0, x1, z1)
								eq(got, want, `block {block}, rect ({x0}, {z0}) to ({x1}, {z1})`)
							end
						end
					end
				end
			end
		end
	end
end)

-- catches: a point rect disagreeing with height, a reversed rect taken silently, or a block that doesn't divide Tile
test("maxIn of a point is height; a reversed rect and a bad block raise errors", function()
	local mask = SkyMaskGrid.new(H, TILES)
	for gz = 0, CELLS_Z - 1 do
		for gx = 0, CELLS_X - 1 do
			local x, z = centre(gx, OX), centre(gz, OZ)
			eq(SkyMaskGrid.maxIn(mask, x, z, x, z), SkyMaskGrid.height(mask, x, z), `cell ({gx}, {gz})`)
		end
	end
	raises(function()
		SkyMaskGrid.maxIn(mask, OX + CELL, OZ, OX, OZ)
	end, "x0 > x1")
	raises(function()
		SkyMaskGrid.new(H, TILES, TILE - 1)
	end, "a block that doesn't divide Tile")
end)

-- catches: the exported base64 helpers disagreeing with each other or with RFC 4648's published vectors
test("base64Encode and base64Decode round-trip and match RFC 4648", function()
	local vectors: { [string]: string } =
		{ [""] = "", f = "Zg==", fo = "Zm8=", foo = "Zm9v", foob = "Zm9vYg==", fooba = "Zm9vYmE=" }
	for text, want in vectors do
		eq(SkyMaskGrid.base64Encode(buffer.fromstring(text)), want, `encode "{text}"`)
		if text ~= "" then
			eq(buffer.tostring(SkyMaskGrid.base64Decode(want)), text, `decode "{want}"`)
		end
	end
	local bytes = buffer.create(256)
	for i = 0, 255 do
		buffer.writeu8(bytes, i, 255 - i)
	end
	eq(buffer.tostring(SkyMaskGrid.base64Decode(SkyMaskGrid.base64Encode(bytes))), buffer.tostring(bytes), "every byte")
	raises(function()
		SkyMaskGrid.base64Decode("Zm9")
	end, "a length not a multiple of 4")
	raises(function()
		SkyMaskGrid.base64Decode("Zm9!")
	end, "a character outside the alphabet")
end)

-- catches: a hash that differs between runs or ignores its text, checked against FNV-1a 32's published values
test("fingerprint is FNV-1a 32, stable, and differs for different text", function()
	eq(SkyMaskGrid.fingerprint(""), "811c9dc5", "empty")
	eq(SkyMaskGrid.fingerprint("a"), "e40c292c", "a")
	eq(SkyMaskGrid.fingerprint("foobar"), "bf9cf968", "foobar")
	eq(SkyMaskGrid.fingerprint("Header,Building,123"), "af0007b8", "a long text (Python's exact integers)")
	eq(SkyMaskGrid.fingerprint("Header,Building,123"), SkyMaskGrid.fingerprint("Header,Building,123"), "stable")
	eq(
		SkyMaskGrid.fingerprint("Header,Building,124") ~= SkyMaskGrid.fingerprint("Header,Building,123"),
		true,
		"differs"
	)
end)

-- a seeded generator of integers, the tests' own (xorshift32), so a failure repeats
local function seeded(seed: number): (number, number) -> number
	local state = seed
	return function(low: number, high: number): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return low + state % (high - low + 1)
	end
end

-- the heightAt that gives back codes (a filled buffer of TILE * TILE codes for tile (tx, tz)) by the contract's formula
local function heightsOf(codes: buffer, tx: number, tz: number): (number, number) -> number?
	return function(x: number, z: number): number?
		local gx, gz = cellOf(x, z)
		local code = buffer.readu16(codes, ((gz - tz * TILE) * TILE + gx - tx * TILE) * 2)
		return if code == 0 then nil else BASE + (code - 1) * QUANTUM
	end
end

-- catches: encodeCodes drifting from buildTile (a second encoder, a missed uniform or repeat case, a transposed
-- layout), or its output not decoding to the buffer it was given
test("encodeCodes equals buildTile over random and structured buffers, and decodes back", function()
	local roll = seeded(7)
	local cases: { buffer } = {}
	for case = 1, 200 do
		local codes = buffer.create(TILE * TILE * 2)
		-- few distinct codes in some cases, so runs, repeats and uniform tiles all appear; the top code in others
		local high = if case % 3 == 0 then 1 elseif case % 3 == 1 then 3 else 65535
		for i = 0, TILE * TILE - 1 do
			buffer.writeu16(codes, i * 2, roll(0, high))
		end
		table.insert(cases, codes)
	end
	local stripes = buffer.create(TILE * TILE * 2) -- every row alike: a first row of runs, then repeat markers
	local uniform = buffer.create(TILE * TILE * 2) -- every cell code 0: the uniform kind
	for i = 0, TILE * TILE - 1 do
		buffer.writeu16(stripes, i * 2, (i % TILE) // 2 + 1)
	end
	table.insert(cases, stripes)
	table.insert(cases, uniform)
	for n, codes in cases do
		local tx, tz = n % TILES_X, n % TILES_Z
		local s = SkyMaskGrid.encodeCodes(H, codes)
		eq(s, SkyMaskGrid.buildTile(H, tx, tz, heightsOf(codes, tx, tz)), `case {n}: buildTile`)
		local tile = SkyMaskGrid.decodeTile(H, s)
		for cz = 0, TILE - 1 do
			for cx = 0, TILE - 1 do
				eq(SkyMaskGrid.codeAt(H, tile, cx, cz), buffer.readu16(codes, (cz * TILE + cx) * 2), `case {n} cell`)
			end
		end
	end
	eq(SkyMaskGrid.stats({ SkyMaskGrid.encodeCodes(H, uniform) }).uniform, 1, "a uniform buffer is the uniform kind")
	raises(function()
		SkyMaskGrid.encodeCodes(H, buffer.create(TILE * TILE * 2 - 2))
	end, "a buffer shorter than a tile")
end)

-- catches: codeOf differing from the contract's formula, or accepting a height the format can't hold
test("codeOf is the contract's code, nil is code 0, and bad heights raise errors", function()
	for _, top in { BASE, BASE + 0.01, -4.1, 7.3, 12.6, 5.05, BASE + QUANTUM } do
		eq(SkyMaskGrid.codeOf(H, top, 0, 0), codeFor(top), `the code of {top}`)
	end
	eq(SkyMaskGrid.codeOf(H, nil, 0, 0), 0, "no hit")
	raises(function()
		SkyMaskGrid.codeOf(H, BASE - 0.01, 0, 0)
	end, "below Base")
	raises(function()
		SkyMaskGrid.codeOf(H, BASE + 65535 * QUANTUM, 0, 0)
	end, "past the top code")
	raises(function()
		SkyMaskGrid.codeOf(H, 0 / 0, 0, 0)
	end, "not finite")
end)

-- catches: hash differing from fingerprint's FNV-1a 32 over the same bytes
test("hash is fingerprint's FNV-1a 32 as a number", function()
	eq(SkyMaskGrid.hash(buffer.fromstring("")), 0x811c9dc5, "empty")
	eq(SkyMaskGrid.hash(buffer.fromstring("foobar")), 0xbf9cf968, "foobar")
	local b = buffer.create(5)
	buffer.writeu8(b, 0, 255)
	buffer.writef32(b, 1, -1.5)
	eq(string.format("%08x", SkyMaskGrid.hash(b)), SkyMaskGrid.fingerprint(buffer.tostring(b)), "binary bytes")
end)

-- the delta kind's tests: a wider tile than H's, so rows hold real structure
local WIDE = 16
local HW = SkyMaskGrid.header(OX, OZ, CELL, WIDE, 1, 1, BASE, QUANTUM, "delta")
local DELTA_FLAG = 0x8000 -- the header's flag on a delta row's first count
local KIND_RUNS, KIND_DELTA = 1, 2

local function filled(t: number, codeAt: (cx: number, cz: number) -> number): buffer
	local codes = buffer.create(t * t * 2)
	for cz = 0, t - 1 do
		for cx = 0, t - 1 do
			buffer.writeu16(codes, (cz * t + cx) * 2, codeAt(cx, cz) % 65536)
		end
	end
	return codes
end

local function kindOf(s: string): number
	return buffer.readu8(SkyMaskGrid.base64Decode(s), 0)
end

-- the decoded tile's codes, cell by cell, against codes
local function sameCodes(h: SkyMaskGrid.Header, s: string, codes: buffer, what: string)
	local t = h.Tile
	local tile = SkyMaskGrid.decodeTile(h, s)
	for cz = 0, t - 1 do
		for cx = 0, t - 1 do
			eq(SkyMaskGrid.codeAt(h, tile, cx, cz), buffer.readu16(codes, (cz * t + cx) * 2), `{what} ({cx}, {cz})`)
		end
	end
end

-- the format written out independently of the encoder: row 0 as plain runs, every later row as a delta row
-- (delta true) or as plain runs (delta false), with no repeat markers and no choice
local function written(t: number, codes: buffer, delta: boolean): string
	local parts: { string } = { string.char(if delta then KIND_DELTA else KIND_RUNS) }
	local pair = buffer.create(4)
	for cz = 0, t - 1 do
		local isDelta = delta and cz > 0
		local values: { number } = {}
		for cx = 0, t - 1 do
			local code = buffer.readu16(codes, (cz * t + cx) * 2)
			values[cx + 1] = if isDelta then (code - buffer.readu16(codes, ((cz - 1) * t + cx) * 2)) % 65536 else code
		end
		local cx = 1
		while cx <= t do
			local run = 1
			while cx + run <= t and values[cx + run] == values[cx] do
				run += 1
			end
			buffer.writeu16(pair, 0, run + (if isDelta and cx == 1 then DELTA_FLAG else 0))
			buffer.writeu16(pair, 2, values[cx])
			table.insert(parts, buffer.tostring(pair))
			cx += run
		end
	end
	return SkyMaskGrid.base64Encode(buffer.fromstring(table.concat(parts)))
end

-- the cases: random codes, diagonal stripes, a roof that slopes along Z over structure along X, and a roof whose
-- slope runs diagonally (rising along both axes), each on the wide tile
local function deltaCases(): { [string]: buffer }
	local roll = seeded(11)
	local cases: { [string]: buffer } = {}
	for n = 1, 20 do
		local high = if n % 2 == 0 then 3 else 65535
		cases[`random {n}`] = filled(WIDE, function()
			return roll(0, high)
		end)
	end
	cases.striped = filled(WIDE, function(cx: number, cz: number): number
		return (cx + cz) // 3 % 2 + 1
	end)
	local steps = { 40, 40, 44, 52, 52, 52, 61, 61, 70, 70, 70, 70, 75, 81, 81, 90 } -- a roofline along X
	cases.roof = filled(WIDE, function(cx: number, cz: number): number
		return steps[cx + 1] + 5 * cz
	end)
	cases.diagonal = filled(WIDE, function(cx: number, cz: number): number
		return 100 + 7 * cx + 9 * cz
	end)
	cases.wrap = filled(WIDE, function(cx: number, cz: number): number
		return 65500 + steps[cx + 1] + 5 * cz -- the roof near the top code: codes that wrap past the u16
	end)
	return cases
end
local DELTA_CASES = deltaCases()

-- catches: the delta rows decoded against the wrong row, a lost wrap, or the flag left on the count
test("the delta kind round-trips on random, striped and roof-like tiles, and the written format decodes", function()
	for name, codes in DELTA_CASES do
		sameCodes(HW, SkyMaskGrid.encodeCodes(HW, codes), codes, `{name} encoded`)
		sameCodes(HW, written(WIDE, codes, true), codes, `{name} as delta rows`)
	end
	eq(kindOf(SkyMaskGrid.encodeCodes(HW, DELTA_CASES.roof)), KIND_DELTA, "the roof is the delta kind")
	eq(kindOf(SkyMaskGrid.encodeCodes(HW, DELTA_CASES.diagonal)), KIND_DELTA, "the diagonal roof is the delta kind")
	eq(kindOf(SkyMaskGrid.encodeCodes(HW, DELTA_CASES.wrap)), KIND_DELTA, "the wrapping tile is the delta kind")
end)

-- catches: the delta kind written when it isn't shorter, or sizes disagreeing with what encodeCodes writes
test("encode picks the shorter kind, and sizes and tileSizes say what each costs", function()
	for name, codes in DELTA_CASES do
		local s = SkyMaskGrid.encodeCodes(HW, codes)
		local sizes = SkyMaskGrid.sizes(HW, codes)
		eq(sizes.delta <= sizes.plain, true, `{name}: delta never longer`)
		eq(#s, sizes.delta, `{name}: encodeCodes writes the delta size`)
		eq(kindOf(s) == KIND_DELTA, sizes.delta < sizes.plain, `{name}: the delta kind exactly when shorter`)
		local tile = SkyMaskGrid.tileSizes(HW, s)
		eq(tile.plain, sizes.plain, `{name}: tileSizes plain`)
		eq(tile.delta, sizes.delta, `{name}: tileSizes delta`)
	end
	-- the roof: 16 rows of 8 plain pairs (its roofline's runs) against row 0's 8 pairs and 15 one-pair delta rows,
	-- as base64
	local roof = SkyMaskGrid.sizes(HW, DELTA_CASES.roof)
	eq(roof.plain, math.ceil((1 + WIDE * 8 * 4) / 3) * 4, "the roof's plain size")
	eq(roof.delta, math.ceil((1 + 8 * 4 + (WIDE - 1) * 4) / 3) * 4, "the roof's delta size")
	local uniform = SkyMaskGrid.sizes(HW, buffer.create(WIDE * WIDE * 2))
	eq(uniform.plain, 4, "a uniform tile, plain")
	eq(uniform.delta, 4, "a uniform tile, delta")
	eq(SkyMaskGrid.tileSizes(HW, SkyMaskGrid.encodeCodes(HW, buffer.create(WIDE * WIDE * 2))).delta, 4, "tileSizes")
	raises(function()
		SkyMaskGrid.sizes(HW, buffer.create(2))
	end, "sizes of a buffer shorter than a tile")
end)

-- catches: equal codes giving different strings (a tile's diff), or a tile with no delta gain changing its string
test("the encoding is canonical, and a tile with no delta gain keeps its runs string", function()
	for name, codes in DELTA_CASES do
		local s = SkyMaskGrid.encodeCodes(HW, codes)
		eq(
			SkyMaskGrid.encodeCodes(
				HW,
				filled(WIDE, function(cx: number, cz: number): number
					return SkyMaskGrid.codeAt(HW, SkyMaskGrid.decodeTile(HW, s), cx, cz)
				end)
			),
			s,
			`{name}: re-encoding the decoded tile`
		)
	end
	-- the hand-encoded runs tile of the format test, encoded from its codes: the same runs string
	local want = { { 7, 7, 7, 7 }, { 7, 7, 7, 7 }, { 1, 2, 2, 2 }, { 1, 2, 2, 2 } }
	local codes = filled(TILE, function(cx: number, cz: number): number
		return want[cz + 1][cx + 1]
	end)
	eq(SkyMaskGrid.encodeCodes(H, codes), "AQQABwAAAAEAAQADAAIAAAA=", "the runs string")
end)

-- catches: the reader dropping the runs kind, so a stored mask from before the delta kind stops decoding
test("old runs strings of delta-suited tiles still decode", function()
	for _, name in { "roof", "diagonal", "wrap" } do
		local codes = DELTA_CASES[name]
		local old = written(WIDE, codes, false)
		eq(kindOf(old), KIND_RUNS, `{name}: written as runs`)
		sameCodes(HW, old, codes, `{name} as runs`)
		eq(SkyMaskGrid.tileSizes(HW, old).delta, #SkyMaskGrid.encodeCodes(HW, codes), `{name}: tileSizes of the old`)
	end
end)

-- catches: malformed delta data read as something
test("malformed delta tiles raise errors", function()
	local codes = DELTA_CASES.roof
	local good = SkyMaskGrid.base64Decode(written(WIDE, codes, true))
	local function broken(edit: (b: buffer) -> ()): string
		local b = buffer.create(buffer.len(good))
		buffer.copy(b, 0, good)
		edit(b)
		return SkyMaskGrid.base64Encode(b)
	end
	SkyMaskGrid.decodeTile(HW, broken(function() end)) -- the unbroken copy decodes
	raises(function()
		SkyMaskGrid.decodeTile(
			HW,
			broken(function(b: buffer)
				buffer.writeu16(b, 1, buffer.readu16(b, 1) + DELTA_FLAG)
			end)
		)
	end, "a delta row on row 0")
	raises(function()
		SkyMaskGrid.decodeTile(
			HW,
			broken(function(b: buffer)
				buffer.writeu16(b, 1 + 4, buffer.readu16(b, 1 + 4) + DELTA_FLAG)
			end)
		)
	end, "the flag past a row's first pair")
	raises(function()
		SkyMaskGrid.decodeTile(
			HW,
			broken(function(b: buffer)
				buffer.writeu8(b, 0, KIND_RUNS)
			end)
		)
	end, "a delta row's flag in a runs tile")
	local huge = SkyMaskGrid.header(OX, OZ, CELL, DELTA_FLAG, 1, 1, BASE, QUANTUM, "huge")
	raises(function()
		SkyMaskGrid.decodeTile(huge, written(WIDE, codes, true))
	end, "a delta tile past the kind's Tile")
end)

-- catches: stats reading the kind from anything but the first byte, so its counts change with the shortcut
test("stats counts uniform tiles from the kind byte alone, the same as a whole decode", function()
	local tiles: { [number]: string } = {}
	for name, codes in DELTA_CASES do
		table.insert(tiles, SkyMaskGrid.encodeCodes(HW, codes))
		table.insert(tiles, written(WIDE, codes, false))
		if name == "striped" then
			table.insert(tiles, SkyMaskGrid.encodeCodes(HW, buffer.create(WIDE * WIDE * 2)))
		end
	end
	local uniform, bytes = 0, 0
	for _, s in tiles do
		uniform += if SkyMaskGrid.decodeTile(HW, s).codes == nil then 1 else 0
		bytes += #s
	end
	local stats = SkyMaskGrid.stats(tiles)
	eq(stats.tiles, #tiles, "tiles")
	eq(stats.uniform, uniform, "uniform")
	eq(stats.bytes, bytes, "bytes")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
