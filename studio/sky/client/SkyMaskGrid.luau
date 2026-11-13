--!strict
-- The sky mask's grid (brief 66 answer 21.5; docs/builders/sky-rain.md "The plan"): the top-surface height field the
-- rain and the haze read, its tiles, their encoding and the lookups. Pure Luau, no Roblox API (the `buffer` and
-- `bit32` libraries only): the Edit-time constructor passes a raycast as heightAt, SkyMaskLive passes the place's
-- strings, and the offline tests (studio/sky/tests/skymaskgrid.luau) pass a synthetic scene.
--   SkyMaskGrid.header(originX, originZ, cell, tile, tilesX, tilesZ, base, quantum, fingerprint) -> Header
--       a frozen Header after checking each argument (raises an error naming the module on a bad one): the origin and
--       Base finite, Cell and Quantum finite and above 0, Tile an integer from 1 to 65535 (a run's count is a u16),
--       TilesX and TilesZ integers of 1 or more, Fingerprint a string
--   SkyMaskGrid.buildTile(h, tx, tz, heightAt) -> string
--       samples heightAt(x, z) at every cell centre of tile (tx, tz) and returns the encoded tile. heightAt gives the
--       world Y of the highest blocking surface there, or nil for no hit. Raises an error on a tile outside the grid,
--       or a height that is not finite, below Base or past the top code: the constructor reports it, nothing clamps
--   SkyMaskGrid.decodeTile(h, s) -> Tile
--       an encoded tile, decoded; raises an error on bad base64, an unknown kind, a wrong length, a row whose counts
--       don't sum to Tile or a repeat marker on the first row. Tile is opaque: read it only through codeAt
--   SkyMaskGrid.codeAt(h, tile, cx, cz) -> number
--       the height code of cell (cx, cz) within the tile, each an integer from 0 to Tile - 1
--   SkyMaskGrid.new(h, tiles) -> Mask
--       a mask over the encoded tiles, indexed tz * TilesX + tx + 1. Each tile is decoded on its first lookup and
--       kept in the Mask, so later lookups in it are O(1) and allocate nothing; a missing index reads as all code 0.
--       A malformed tile raises decodeTile's error from the lookup that first reaches it
--   SkyMaskGrid.height(m, x, z) -> number?
--       the world height the rain stops at in the cell holding world (x, z): nil for code 0 (nothing above) or a point
--       outside the grid
--   SkyMaskGrid.covered(m, x, y, z) -> boolean
--       whether something solid stands directly over world (x, y, z): height(x, z) exists and y < height
--   SkyMaskGrid.stats(tiles) -> Stats
--       the encoded tiles' summary for the build's report: { tiles, uniform, bytes }, the tiles present, how many of
--       them are uniform, and the bytes stored (the base64 strings' total length)
--   SkyMaskGrid.fingerprint(text) -> string
--       FNV-1a 32 over text's bytes, as 8 lower-case hex digits: the header's fingerprint of the Snapshot rows the
--       build read. Deterministic; not a security hash
-- The data:
--   The grid is aligned to the world's X and Z. Cell (gx, gz), integers from 0, spans world X from
--   OriginX + gx * Cell to OriginX + (gx + 1) * Cell (Z alike, from OriginZ); a point on a shared edge belongs to the
--   cell above it (floor). Its centre, where buildTile samples, is OriginX + (gx + 0.5) * Cell. Tile (tx, tz) holds the
--   cells gx = tx * Tile + cx and gz = tz * Tile + cz for cx and cz from 0 to Tile - 1; the grid is TilesX by TilesZ
--   tiles, and tile (tx, tz) is at index tz * TilesX + tx + 1. The build places the origin on a world multiple of
--   Cell * Tile; the grid itself accepts any origin.
--   A cell's height code is a u16. Code 0: no hit, nothing above down to the bottom. Code k >= 1: the height
--   Base + (k - 1) * Quantum, where k = ceil((Y - Base) / Quantum) + 1 for the surface's world Y. The height is
--   quantized up, so it is at or above the real surface and less than Quantum above it: a point up to Quantum above a
--   roof can read covered, never a point below one read open.
--   An encoded tile is base64 (RFC 4648's standard alphabet, padded with "=") of these bytes, each u16 little-endian:
--     kind 0, uniform: the kind byte, then one u16 code for every cell (3 bytes);
--     kind 1, runs: the kind byte, then Tile rows, cz = 0 first. A row is either the repeat marker, a single u16 0,
--       meaning the same codes as the row before (never on row 0), or (count u16 >= 1, code u16) pairs running along
--       cx from 0, their counts summing to Tile.
--   buildTile's output is canonical, so equal data gives the same string (tiles are the build's diff elements): a tile
--   whose cells all share a code is uniform, a row equal to the row before is the repeat marker, and runs are maximal
--   (two adjacent runs never share a code).
-- Each Mask owns its decoded tiles; the module holds no state. ModuleScript at ReplicatedStorage.DalbitSky.SkyMaskGrid.
-- Mirror of studio/sky/client/SkyMaskGrid.luau in the project folder.
local N = require("./SkyNames")

local SkyMaskGrid = {}

export type Header = {
	OriginX: number,
	OriginZ: number,
	Cell: number,
	Tile: number,
	TilesX: number,
	TilesZ: number,
	Base: number,
	Quantum: number,
	Fingerprint: string,
}
-- a decoded tile: one code for every cell (codes nil), or a code per cell in codes, u16 at (cz * Tile + cx) * 2
export type Tile = { code: number, codes: buffer? }
export type Mask = {
	header: Header,
	tiles: { [number]: string },
	decoded: { [number]: Tile },
	cellsX: number,
	cellsZ: number,
}
export type Stats = { tiles: number, uniform: number, bytes: number }

local WHO = N.Module.SkyMaskGrid
local KIND_UNIFORM = 0
local KIND_RUNS = 1
local NO_HIT = 0 -- the code for nothing above
local REPEAT = 0 -- a row's first u16 when the row repeats the row before (a run's count is never 0)
local U16_MAX = 65535
local U16 = 2 -- bytes in a u16
local UNIFORM_BYTES = 1 + U16 -- the kind byte and the code
local PAIR = 2 * U16 -- bytes in a (count, code) pair
local CENTRE = 0.5 -- a cell's centre, in cells from its low edge

local FNV_OFFSET = 2166136261 -- FNV-1a 32's offset basis
-- FNV-1a 32's prime 16777619 is 2^24 + 403: the multiply is a 24-bit shift plus a small product, each exact in a double
local FNV_SHIFT = 24
local FNV_LOW = 403
local MOD32 = 2 ^ 32

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local PAD = string.byte("=")
local SEXTET = 64 -- base64's digit values
local ALPHABET_BYTE: { number } = {} -- a digit's value + 1 to its character's byte
local DIGIT: { [number]: number } = {} -- a character's byte to its digit's value
for i = 1, SEXTET do
	local byte = string.byte(ALPHABET, i)
	ALPHABET_BYTE[i] = byte
	DIGIT[byte] = i - 1
end
table.freeze(ALPHABET_BYTE)
table.freeze(DIGIT)

local EMPTY: Tile = table.freeze({ code = NO_HIT, codes = nil })

local function finite(v: any): boolean
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

local function integer(v: any, low: number, high: number): boolean
	return finite(v) and v == math.floor(v) and v >= low and v <= high
end

local function encode64(b: buffer): string
	local n = buffer.len(b)
	local out = buffer.create(math.ceil(n / 3) * 4)
	local o = 0
	for i = 0, n - 1, 3 do
		local left = n - i
		local b1 = if left > 1 then buffer.readu8(b, i + 1) else 0
		local b2 = if left > 2 then buffer.readu8(b, i + 2) else 0
		local v = buffer.readu8(b, i) * 65536 + b1 * 256 + b2
		buffer.writeu8(out, o, ALPHABET_BYTE[bit32.extract(v, 18, 6) + 1])
		buffer.writeu8(out, o + 1, ALPHABET_BYTE[bit32.extract(v, 12, 6) + 1])
		buffer.writeu8(out, o + 2, if left > 1 then ALPHABET_BYTE[bit32.extract(v, 6, 6) + 1] else PAD)
		buffer.writeu8(out, o + 3, if left > 2 then ALPHABET_BYTE[bit32.extract(v, 0, 6) + 1] else PAD)
		o += 4
	end
	return buffer.tostring(out)
end

-- the digit at s[i], raising an error on a character outside the alphabet
local function digitAt(s: string, i: number): number
	local d = DIGIT[string.byte(s, i)]
	if d == nil then
		error(`{WHO}: bad base64 character at {i}`, 3)
	end
	return d
end

local function decode64(s: string): buffer
	local n = #s
	if n == 0 or n % 4 ~= 0 then
		error(`{WHO}: base64 length {n} is not a positive multiple of 4`, 2)
	end
	local pads = if string.byte(s, n) == PAD then (if string.byte(s, n - 1) == PAD then 2 else 1) else 0
	local out = buffer.create(n // 4 * 3 - pads)
	local o = 0
	for i = 1, n, 4 do
		local last = i + 3 == n
		local d2 = if last and pads == 2 then 0 else digitAt(s, i + 2)
		local d3 = if last and pads >= 1 then 0 else digitAt(s, i + 3)
		local v = digitAt(s, i) * 262144 + digitAt(s, i + 1) * 4096 + d2 * 64 + d3
		buffer.writeu8(out, o, bit32.extract(v, 16, 8))
		if last and pads == 2 then
			if bit32.extract(v, 0, 16) ~= 0 then
				error(`{WHO}: base64 padding bits are not zero`, 2)
			end
		elseif last and pads == 1 then
			buffer.writeu8(out, o + 1, bit32.extract(v, 8, 8))
			if bit32.extract(v, 0, 8) ~= 0 then
				error(`{WHO}: base64 padding bits are not zero`, 2)
			end
		else
			buffer.writeu8(out, o + 1, bit32.extract(v, 8, 8))
			buffer.writeu8(out, o + 2, bit32.extract(v, 0, 8))
		end
		o += 3
	end
	return out
end

function SkyMaskGrid.header(
	originX: number,
	originZ: number,
	cell: number,
	tile: number,
	tilesX: number,
	tilesZ: number,
	base: number,
	quantum: number,
	fingerprint: string
): Header
	if not (finite(originX) and finite(originZ)) then
		error(`{WHO}: the origin ({originX}, {originZ}) is not finite`, 2)
	elseif not (finite(cell) and cell > 0) then
		error(`{WHO}: Cell {cell} is not a finite number above 0`, 2)
	elseif not integer(tile, 1, U16_MAX) then
		error(`{WHO}: Tile {tile} is not an integer from 1 to {U16_MAX}`, 2)
	elseif not (integer(tilesX, 1, math.huge) and integer(tilesZ, 1, math.huge)) then
		error(`{WHO}: TilesX {tilesX} and TilesZ {tilesZ} are not both integers of 1 or more`, 2)
	elseif not finite(base) then
		error(`{WHO}: Base {base} is not finite`, 2)
	elseif not (finite(quantum) and quantum > 0) then
		error(`{WHO}: Quantum {quantum} is not a finite number above 0`, 2)
	elseif type(fingerprint) ~= "string" then
		error(`{WHO}: Fingerprint is not a string`, 2)
	end
	return table.freeze({
		OriginX = originX,
		OriginZ = originZ,
		Cell = cell,
		Tile = tile,
		TilesX = tilesX,
		TilesZ = tilesZ,
		Base = base,
		Quantum = quantum,
		Fingerprint = fingerprint,
	})
end

-- the code for a surface at world height y over (x, z), or nil for no hit
local function codeOf(h: Header, y: number?, x: number, z: number): number
	if y == nil then
		return NO_HIT
	elseif not finite(y) then
		error(`{WHO}: the height {y} at ({x}, {z}) is not finite`, 3)
	elseif y < h.Base then
		error(`{WHO}: the height {y} at ({x}, {z}) is below Base {h.Base}`, 3)
	end
	local k = math.ceil((y - h.Base) / h.Quantum) + 1
	if k > U16_MAX then
		error(`{WHO}: the height {y} at ({x}, {z}) is past the top code {U16_MAX} (Base {h.Base})`, 3)
	end
	return k
end

-- whether row cz of codes equals row cz - 1
local function sameAsAbove(codes: buffer, t: number, cz: number): boolean
	local row, above = cz * t * U16, (cz - 1) * t * U16
	for i = 0, (t - 1) * U16, U16 do
		if buffer.readu16(codes, row + i) ~= buffer.readu16(codes, above + i) then
			return false
		end
	end
	return true
end

-- the runs kind's bytes for a tile's codes
local function encodeRuns(codes: buffer, t: number): buffer
	local out = buffer.create(1 + t * t * PAIR)
	buffer.writeu8(out, 0, KIND_RUNS)
	local o = 1
	for cz = 0, t - 1 do
		if cz > 0 and sameAsAbove(codes, t, cz) then
			buffer.writeu16(out, o, REPEAT)
			o += U16
			continue
		end
		local row = cz * t * U16
		local cx = 0
		while cx < t do
			local code = buffer.readu16(codes, row + cx * U16)
			local count = 1
			while cx + count < t and buffer.readu16(codes, row + (cx + count) * U16) == code do
				count += 1
			end
			buffer.writeu16(out, o, count)
			buffer.writeu16(out, o + U16, code)
			o += PAIR
			cx += count
		end
	end
	local exact = buffer.create(o)
	buffer.copy(exact, 0, out, 0, o)
	return exact
end

function SkyMaskGrid.buildTile(h: Header, tx: number, tz: number, heightAt: (x: number, z: number) -> number?): string
	if not (integer(tx, 0, h.TilesX - 1) and integer(tz, 0, h.TilesZ - 1)) then
		error(`{WHO}: tile ({tx}, {tz}) is outside the {h.TilesX} by {h.TilesZ} grid`, 2)
	end
	local t = h.Tile
	local codes = buffer.create(t * t * U16)
	local first: number? = nil
	local uniform = true
	for cz = 0, t - 1 do
		local z = h.OriginZ + (tz * t + cz + CENTRE) * h.Cell
		for cx = 0, t - 1 do
			local x = h.OriginX + (tx * t + cx + CENTRE) * h.Cell
			local code = codeOf(h, heightAt(x, z), x, z)
			buffer.writeu16(codes, (cz * t + cx) * U16, code)
			if first == nil then
				first = code
			elseif code ~= first then
				uniform = false
			end
		end
	end
	if uniform then
		local out = buffer.create(UNIFORM_BYTES)
		buffer.writeu8(out, 0, KIND_UNIFORM)
		buffer.writeu16(out, 1, first :: number)
		return encode64(out)
	end
	return encode64(encodeRuns(codes, t))
end

-- the runs kind's payload in bytes, decoded into a code per cell
local function decodeRuns(bytes: buffer, t: number): buffer
	local n = buffer.len(bytes)
	local codes = buffer.create(t * t * U16)
	local o = 1
	for cz = 0, t - 1 do
		local row = cz * t * U16
		if o + U16 > n then
			error(`{WHO}: a runs tile ends before row {cz}`, 3)
		end
		if buffer.readu16(bytes, o) == REPEAT then
			if cz == 0 then
				error(`{WHO}: a runs tile repeats before its first row`, 3)
			end
			buffer.copy(codes, row, codes, row - t * U16, t * U16)
			o += U16
			continue
		end
		local cx = 0
		while cx < t do
			if o + PAIR > n then
				error(`{WHO}: a runs tile ends inside row {cz}`, 3)
			end
			local count, code = buffer.readu16(bytes, o), buffer.readu16(bytes, o + U16)
			if count == 0 or cx + count > t then
				error(`{WHO}: row {cz}'s run of {count} at cell {cx} does not fit the tile's {t}`, 3)
			end
			for c = cx, cx + count - 1 do
				buffer.writeu16(codes, row + c * U16, code)
			end
			cx += count
			o += PAIR
		end
	end
	if o ~= n then
		error(`{WHO}: a runs tile has {n - o} bytes past its last row`, 3)
	end
	return codes
end

function SkyMaskGrid.decodeTile(h: Header, s: string): Tile
	local bytes = decode64(s)
	local kind = buffer.readu8(bytes, 0)
	if kind == KIND_UNIFORM then
		if buffer.len(bytes) ~= UNIFORM_BYTES then
			error(`{WHO}: a uniform tile is {buffer.len(bytes)} bytes, not {UNIFORM_BYTES}`, 2)
		end
		return table.freeze({ code = buffer.readu16(bytes, 1), codes = nil })
	elseif kind == KIND_RUNS then
		return table.freeze({ code = NO_HIT, codes = decodeRuns(bytes, h.Tile) })
	end
	error(`{WHO}: unknown tile kind {kind}`, 2)
end

function SkyMaskGrid.codeAt(h: Header, tile: Tile, cx: number, cz: number): number
	local t = h.Tile
	if not (cx >= 0 and cx < t and cz >= 0 and cz < t) then
		error(`{WHO}: cell ({cx}, {cz}) is outside a tile of {t}`, 2)
	end
	local codes = tile.codes
	if codes == nil then
		return tile.code
	end
	return buffer.readu16(codes, (cz * t + cx) * U16)
end

function SkyMaskGrid.new(h: Header, tiles: { [number]: string }): Mask
	return {
		header = h,
		tiles = tiles,
		decoded = {},
		cellsX = h.TilesX * h.Tile,
		cellsZ = h.TilesZ * h.Tile,
	}
end

function SkyMaskGrid.height(m: Mask, x: number, z: number): number?
	local h = m.header
	local gx = math.floor((x - h.OriginX) / h.Cell)
	local gz = math.floor((z - h.OriginZ) / h.Cell)
	if not (gx >= 0 and gx < m.cellsX and gz >= 0 and gz < m.cellsZ) then
		return nil
	end
	local t = h.Tile
	local tx, tz = gx // t, gz // t
	local index = tz * h.TilesX + tx + 1
	local tile = m.decoded[index]
	if tile == nil then
		local s = m.tiles[index]
		tile = if s == nil then EMPTY else SkyMaskGrid.decodeTile(h, s)
		m.decoded[index] = tile
	end
	local code = SkyMaskGrid.codeAt(h, tile, gx - tx * t, gz - tz * t)
	if code == NO_HIT then
		return nil
	end
	return h.Base + (code - 1) * h.Quantum
end

function SkyMaskGrid.covered(m: Mask, x: number, y: number, z: number): boolean
	local top = SkyMaskGrid.height(m, x, z)
	return top ~= nil and y < top
end

function SkyMaskGrid.stats(tiles: { [number]: string }): Stats
	local count, uniform, bytes = 0, 0, 0
	for _, s in tiles do
		count += 1
		bytes += #s
		if buffer.readu8(decode64(s), 0) == KIND_UNIFORM then
			uniform += 1
		end
	end
	return table.freeze({ tiles = count, uniform = uniform, bytes = bytes })
end

function SkyMaskGrid.fingerprint(text: string): string
	local h = FNV_OFFSET
	for i = 1, #text do
		h = bit32.bxor(h, string.byte(text, i))
		h = (bit32.lshift(h, FNV_SHIFT) + h * FNV_LOW) % MOD32
	end
	return string.format("%08x", h)
end

return table.freeze(SkyMaskGrid)
