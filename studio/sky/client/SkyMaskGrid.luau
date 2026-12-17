--!strict
-- The sky mask's grid (brief 66 answer 21.5; docs/builders/sky-rain.md "The plan"): the top-surface height field the
-- rain and the haze read, its tiles, their encoding and the lookups. Pure Luau, no Roblox API (the `buffer` and
-- `bit32` libraries only): the Edit-time constructor passes a raycast as heightAt, SkyMaskLive passes the place's
-- strings, and the offline tests (studio/sky/tests/skymaskgrid.luau) pass a synthetic scene.
--   SkyMaskGrid.header(originX, originZ, cell, tile, tilesX, tilesZ, base, quantum, fingerprint) -> Header
--       a frozen Header after checking each argument (raises an error naming the module on a bad one): the origin and
--       Base finite, Cell and Quantum finite and above 0, Tile an integer from 1 to 65535 (a run's count is a u16),
--       TilesX and TilesZ integers of 1 or more, Fingerprint a string
--   SkyMaskGrid.complete(h, tiles) -> boolean   distinct in-range tile indices cover every cell of the grid
--   SkyMaskGrid.buildTile(h, tx, tz, heightAt) -> string
--       samples heightAt(x, z) at every cell centre of tile (tx, tz) and returns the encoded tile. heightAt gives the
--       world Y of the highest blocking surface there, or nil for no hit. Raises an error on a tile outside the grid,
--       or a height that is not finite, below Base or past the top code: the constructor reports it, nothing clamps
--   SkyMaskGrid.encodeCodes(h, codes) -> string
--       the encoded tile of a filled code buffer: codes holds Tile * Tile u16 codes, cell (cx, cz)'s at
--       (cz * Tile + cx) * 2 (Tile's layout below), and the result is the canonical string buildTile gives for the
--       same codes (buildTile is codeOf at every cell centre, then this): uniform when every cell shares a code, else
--       the delta kind when its string is shorter than the runs kind's, else the runs kind. Raises an error on a buffer
--       of another length
--   SkyMaskGrid.sizes(h, codes) -> Sizes
--       what a filled code buffer costs stored, without changing what encodeCodes writes: { plain, delta }, the base64
--       length with the runs kind only and with the delta kind allowed (encodeCodes' own, so delta <= plain). A uniform
--       tile is uniform in both. Raises encodeCodes' error on a buffer of another length
--   SkyMaskGrid.tileSizes(h, s) -> Sizes
--       sizes of an encoded tile's codes, whichever kind s is; raises decodeTile's errors
--   SkyMaskGrid.Encoding                  -- the encoding's version: it changes whenever encodeCodes may write another
--                                         -- string for the same codes, so a build keeping stored tiles can tell
--   SkyMaskGrid.codeOf(h, y, x, z) -> number
--       the height code of a surface at world height y (nil: no hit, code 0) over world (x, z), which only name the
--       place in an error: raises one on a height that is not finite, below Base or past the top code
--   SkyMaskGrid.Centre                    -- a cell's centre, in cells from its low edge (where every sample is taken)
--   SkyMaskGrid.decodeTile(h, s) -> Tile
--       an encoded tile of any kind, decoded; raises an error on bad base64, an unknown kind, a wrong length, a row
--       whose counts don't sum to Tile, a repeat marker or delta row on the first row, or a delta tile under a Tile past
--       DELTA_TILE_MAX. Tile is opaque: read it only through codeAt
--   SkyMaskGrid.codeAt(h, tile, cx, cz) -> number
--       the height code of cell (cx, cz) within the tile, each an integer from 0 to Tile - 1
--   SkyMaskGrid.new(h, tiles, block?) -> Mask
--       a mask over the encoded tiles, indexed tz * TilesX + tx + 1. Each tile is decoded on its first lookup and
--       kept in the Mask, so later lookups in it are O(1) and allocate nothing; a missing index reads as all code 0.
--       A malformed tile raises decodeTile's error from the lookup that first reaches it. block: cells along a side of
--       maxIn's blocks, a divisor of Tile (an error otherwise); omitted, SkyMaskGrid.Block when it divides Tile, else 1
--   SkyMaskGrid.height(m, x, z) -> number?
--       the world height the rain stops at in the cell holding world (x, z): nil for code 0 (nothing above) or a point
--       outside the grid
--   SkyMaskGrid.maxIn(m, x0, z0, x1, z1) -> number?
--       the highest height over every cell the world rect from (x0, z0) to (x1, z1) touches (by the cells' floor rule,
--       so a rect edge on a shared cell edge takes the cell above it), nil when none of them has a hit or the rect
--       misses the grid; raises an error when x0 > x1 or z0 > z1. A tile's highest code and each block's (block by
--       block cells) are found once, on the first maxIn that reaches the tile, and bound the search: a tile or block
--       no higher than the best so far is skipped, a block the rect covers whole reads as its maximum
--   SkyMaskGrid.Block                     -- cells along a side of maxIn's blocks by default
--   SkyMaskGrid.covered(m, x, y, z) -> boolean
--       whether something solid stands directly over world (x, y, z): height(x, z) exists and y < height
--   SkyMaskGrid.stats(tiles) -> Stats
--       the encoded tiles' summary for the build's report: { tiles, uniform, bytes }, the tiles present, how many of
--       them are uniform, and the bytes stored (the base64 strings' total length). It reads each kind from the string's
--       first base64 group alone
--   SkyMaskGrid.base64Encode(b) -> string
--       b's bytes as base64 (RFC 4648's standard alphabet, padded with "="), the tiles' encoding
--   SkyMaskGrid.base64Decode(s) -> buffer
--       base64 back to its bytes; raises an error on a length that is not a positive multiple of 4, a character
--       outside the alphabet or padding bits that are not zero
--   SkyMaskGrid.fingerprint(text) -> string
--       FNV-1a 32 over text's bytes, as 8 lower-case hex digits: the header's fingerprint of the Snapshot rows the
--       build read. Deterministic; not a security hash
--   SkyMaskGrid.hash(b) -> number
--       FNV-1a 32 over b's bytes, as a number from 0 to 2^32 - 1 (fingerprint's hash, for a caller's scratch buffer)
-- The data:
--   The grid is aligned to the world's X and Z. Cell (gx, gz), integers from 0, spans world X from
--   OriginX + gx * Cell to OriginX + (gx + 1) * Cell (Z alike, from OriginZ); a point on a shared edge belongs to the
--   cell above it (floor). Its centre, where every height is sampled, is OriginX + (gx + Centre) * Cell. Tile (tx, tz)
--   holds the cells gx = tx * Tile + cx and gz = tz * Tile + cz for cx and cz from 0 to Tile - 1; the grid is TilesX by
--   TilesZ tiles, and tile (tx, tz) is at index tz * TilesX + tx + 1. The build places the origin on a world multiple of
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
--     kind 2, delta (only while Tile is at most DELTA_TILE_MAX, 32767): kind 1's rows, except that a row (never row 0)
--       may be a delta row, marked by DELTA_FLAG (0x8000) added to its first count: its pairs are (count, delta), and
--       each cell's code is the code above it (row cz - 1) plus delta, modulo 65536.
--   buildTile's and encodeCodes' output is canonical, so equal data gives the same string (tiles are the build's diff
--   elements): a tile whose cells all share a code is uniform, a row equal to the row before is the repeat marker, and
--   runs are maximal (two adjacent runs never share a value). A delta tile's row is a delta row exactly when it takes
--   fewer pairs than its plain runs, and the tile is the delta kind exactly when its base64 is shorter than the runs
--   kind's; every other tile stays the runs kind, with the same string as before the delta kind existed.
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
-- a tile's highest code, and each block's highest code (u16 at (bz * (Tile / block) + bx) * 2; nil for a uniform tile)
export type Maxima = { top: number, blocks: buffer? }
export type Mask = {
	header: Header,
	tiles: { [number]: string },
	decoded: { [number]: Tile },
	cellsX: number,
	cellsZ: number,
	block: number,
	maxima: { [number]: Maxima },
}
export type Stats = { tiles: number, uniform: number, bytes: number }
-- a tile's stored length (base64 characters) as the runs kind (plain) and as encodeCodes writes it with the delta kind
-- allowed (delta)
export type Sizes = { plain: number, delta: number }

local WHO = N.Module.SkyMaskGrid
local KIND_UNIFORM = 0
local KIND_RUNS = 1
local KIND_DELTA = 2
local NO_HIT = 0 -- the code for nothing above
local REPEAT = 0 -- a row's first u16 when the row repeats the row before (a run's count is never 0)
local U16_MAX = 65535
local U16 = 2 -- bytes in a u16
local UNIFORM_BYTES = 1 + U16 -- the kind byte and the code
local PAIR = 2 * U16 -- bytes in a (count, code) pair
local CODES = U16_MAX + 1 -- a delta row's values wrap modulo the u16's range
-- set on a delta row's first count: counts stay below it while Tile is at most DELTA_TILE_MAX
local DELTA_FLAG = 0x8000
local DELTA_TILE_MAX = DELTA_FLAG - 1 -- the largest Tile the delta kind serves; a larger Tile is stored as runs
local B64_GROUP, B64_CHARS = 3, 4 -- base64 writes each 3 bytes (or fewer, padded) as 4 characters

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

-- cells along a side of maxIn's blocks by default: 8 studs at a 2-stud Cell, two of the rain's 4-stud near cells
SkyMaskGrid.Block = 4
-- a cell's centre, in cells from its low edge: every sampler (buildTile, the raster) reads the height there
SkyMaskGrid.Centre = 0.5
-- the encoding's version: it changes whenever encodeCodes may write a different string for the same codes, so a build
-- that keeps stored tiles can tell they were written by another encoder
SkyMaskGrid.Encoding = 2

local function finite(v: any): boolean
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

local function integer(v: any, low: number, high: number): boolean
	return finite(v) and v == math.floor(v) and v >= low and v <= high
end

-- the base64 length of n bytes
local function b64Length(n: number): number
	return math.ceil(n / B64_GROUP) * B64_CHARS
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

-- Sparse glass and partial grids used while painting do not require this publication check.
function SkyMaskGrid.complete(h: Header, tiles: { [number]: string }): boolean
	local count = 0
	local expected = h.TilesX * h.TilesZ
	for index, value in tiles do
		if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > expected or type(value) ~= "string" then
			return false
		end
		count += 1
	end
	return count == expected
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

-- the code for a surface at world height y over (x, z), or nil for no hit (SkyMaskGrid.codeOf)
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

SkyMaskGrid.codeOf = codeOf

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

-- the value a row stores for cell cx of row cz: its code, or for a delta row its code less the row before's, wrapped
-- to a u16
local function valueAt(codes: buffer, t: number, cz: number, cx: number, delta: boolean): number
	local code = buffer.readu16(codes, (cz * t + cx) * U16)
	if not delta then
		return code
	end
	return (code - buffer.readu16(codes, ((cz - 1) * t + cx) * U16)) % CODES
end

-- the (count, value) pairs row cz of codes takes, plain or as a delta row
local function pairsIn(codes: buffer, t: number, cz: number, delta: boolean): number
	local pairs = 1
	for cx = 1, t - 1 do
		if valueAt(codes, t, cz, cx, delta) ~= valueAt(codes, t, cz, cx - 1, delta) then
			pairs += 1
		end
	end
	return pairs
end

-- writes row cz's maximal runs at o, the first count flagged when delta; returns the offset past them
local function writeRow(out: buffer, o: number, codes: buffer, t: number, cz: number, delta: boolean): number
	local cx = 0
	local flag = if delta then DELTA_FLAG else 0
	while cx < t do
		local value = valueAt(codes, t, cz, cx, delta)
		local count = 1
		while cx + count < t and valueAt(codes, t, cz, cx + count, delta) == value do
			count += 1
		end
		buffer.writeu16(out, o, count + flag)
		buffer.writeu16(out, o + U16, value)
		flag = 0
		o += PAIR
		cx += count
	end
	return o
end

-- the bytes of a tile's codes as the runs kind, or with mixed as the delta kind: each row (after the first) that
-- repeats the row before is the marker, and with mixed a row whose delta runs are fewer than its plain runs is a delta
-- row
local function encodeRows(codes: buffer, t: number, mixed: boolean): buffer
	local out = buffer.create(1 + t * t * PAIR)
	buffer.writeu8(out, 0, if mixed then KIND_DELTA else KIND_RUNS)
	local o = 1
	for cz = 0, t - 1 do
		if cz > 0 and sameAsAbove(codes, t, cz) then
			buffer.writeu16(out, o, REPEAT)
			o += U16
			continue
		end
		local delta = mixed and cz > 0 and pairsIn(codes, t, cz, true) < pairsIn(codes, t, cz, false)
		o = writeRow(out, o, codes, t, cz, delta)
	end
	local exact = buffer.create(o)
	buffer.copy(exact, 0, out, 0, o)
	return exact
end

-- whether every cell of codes (Tile * Tile u16s) holds the same code as the first
local function isUniform(codes: buffer, t: number): boolean
	local first = buffer.readu16(codes, 0)
	for i = U16, (t * t - 1) * U16, U16 do
		if buffer.readu16(codes, i) ~= first then
			return false
		end
	end
	return true
end

function SkyMaskGrid.encodeCodes(h: Header, codes: buffer): string
	local t = h.Tile
	if buffer.len(codes) ~= t * t * U16 then
		error(`{WHO}: a code buffer of {buffer.len(codes)} bytes is not a tile's {t * t * U16}`, 2)
	end
	if isUniform(codes, t) then
		local out = buffer.create(UNIFORM_BYTES)
		buffer.writeu8(out, 0, KIND_UNIFORM)
		buffer.writeu16(out, 1, buffer.readu16(codes, 0))
		return encode64(out)
	end
	local plain = encodeRows(codes, t, false)
	if t > DELTA_TILE_MAX then
		return encode64(plain)
	end
	local delta = encodeRows(codes, t, true)
	return encode64(if b64Length(buffer.len(delta)) < b64Length(buffer.len(plain)) then delta else plain)
end

function SkyMaskGrid.sizes(h: Header, codes: buffer): Sizes
	local t = h.Tile
	if buffer.len(codes) ~= t * t * U16 then
		error(`{WHO}: a code buffer of {buffer.len(codes)} bytes is not a tile's {t * t * U16}`, 2)
	end
	if isUniform(codes, t) then
		return table.freeze({ plain = b64Length(UNIFORM_BYTES), delta = b64Length(UNIFORM_BYTES) })
	end
	local plain = b64Length(buffer.len(encodeRows(codes, t, false)))
	if t > DELTA_TILE_MAX then
		return table.freeze({ plain = plain, delta = plain })
	end
	return table.freeze({ plain = plain, delta = math.min(plain, b64Length(buffer.len(encodeRows(codes, t, true)))) })
end

function SkyMaskGrid.buildTile(h: Header, tx: number, tz: number, heightAt: (x: number, z: number) -> number?): string
	if not (integer(tx, 0, h.TilesX - 1) and integer(tz, 0, h.TilesZ - 1)) then
		error(`{WHO}: tile ({tx}, {tz}) is outside the {h.TilesX} by {h.TilesZ} grid`, 2)
	end
	local t = h.Tile
	local codes = buffer.create(t * t * U16)
	for cz = 0, t - 1 do
		local z = h.OriginZ + (tz * t + cz + SkyMaskGrid.Centre) * h.Cell
		for cx = 0, t - 1 do
			local x = h.OriginX + (tx * t + cx + SkyMaskGrid.Centre) * h.Cell
			buffer.writeu16(codes, (cz * t + cx) * U16, codeOf(h, heightAt(x, z), x, z))
		end
	end
	return SkyMaskGrid.encodeCodes(h, codes)
end

-- one delta or plain row's pairs from o, decoded into row cz of codes; returns the offset past them
local function decodeRow(bytes: buffer, o: number, codes: buffer, t: number, cz: number, delta: boolean): number
	local n = buffer.len(bytes)
	local row = cz * t * U16
	local cx = 0
	while cx < t do
		if o + PAIR > n then
			error(`{WHO}: a runs tile ends inside row {cz}`, 4)
		end
		local count, value = buffer.readu16(bytes, o), buffer.readu16(bytes, o + U16)
		if delta and cx == 0 then
			count -= DELTA_FLAG
		end
		if count <= 0 or cx + count > t then
			error(`{WHO}: row {cz}'s run of {count} at cell {cx} does not fit the tile's {t}`, 4)
		end
		for c = cx, cx + count - 1 do
			local code = if delta then (buffer.readu16(codes, row - t * U16 + c * U16) + value) % CODES else value
			buffer.writeu16(codes, row + c * U16, code)
		end
		cx += count
		o += PAIR
	end
	return o
end

-- the runs or delta kind's payload in bytes, decoded into a code per cell; mixed reads the delta kind, whose rows may
-- be delta rows
local function decodeRuns(bytes: buffer, t: number, mixed: boolean): buffer
	local n = buffer.len(bytes)
	local codes = buffer.create(t * t * U16)
	local o = 1
	for cz = 0, t - 1 do
		local row = cz * t * U16
		if o + U16 > n then
			error(`{WHO}: a runs tile ends before row {cz}`, 3)
		end
		local first = buffer.readu16(bytes, o)
		if first == REPEAT then
			if cz == 0 then
				error(`{WHO}: a runs tile repeats before its first row`, 3)
			end
			buffer.copy(codes, row, codes, row - t * U16, t * U16)
			o += U16
			continue
		end
		local delta = mixed and first >= DELTA_FLAG
		if delta and cz == 0 then
			error(`{WHO}: a delta tile's first row is a delta row`, 3)
		end
		o = decodeRow(bytes, o, codes, t, cz, delta)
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
		return table.freeze({ code = NO_HIT, codes = decodeRuns(bytes, h.Tile, false) })
	elseif kind == KIND_DELTA then
		if h.Tile > DELTA_TILE_MAX then
			error(`{WHO}: a delta tile with Tile {h.Tile}, past the kind's {DELTA_TILE_MAX}`, 2)
		end
		return table.freeze({ code = NO_HIT, codes = decodeRuns(bytes, h.Tile, true) })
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

function SkyMaskGrid.new(h: Header, tiles: { [number]: string }, block: number?): Mask
	local b: number = if h.Tile % SkyMaskGrid.Block == 0 then SkyMaskGrid.Block else 1
	if block ~= nil then
		if not (integer(block, 1, h.Tile) and h.Tile % block == 0) then
			error(`{WHO}: block {block} is not a divisor of Tile {h.Tile}`, 2)
		end
		b = block
	end
	return {
		header = h,
		tiles = tiles,
		decoded = {},
		cellsX = h.TilesX * h.Tile,
		cellsZ = h.TilesZ * h.Tile,
		block = b,
		maxima = {},
	}
end

-- tile `index`, decoded on its first lookup
local function tileAt(m: Mask, index: number): Tile
	local tile = m.decoded[index]
	if tile == nil then
		local s = m.tiles[index]
		tile = if s == nil then EMPTY else SkyMaskGrid.decodeTile(m.header, s)
		m.decoded[index] = tile
	end
	return tile
end

-- the height of code `code`, nil for no hit
local function heightOf(h: Header, code: number): number?
	if code == NO_HIT then
		return nil
	end
	return h.Base + (code - 1) * h.Quantum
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
	local tile = tileAt(m, tz * h.TilesX + tx + 1)
	return heightOf(h, SkyMaskGrid.codeAt(h, tile, gx - tx * t, gz - tz * t))
end

-- tile `index`'s maxima, found on the first maxIn that reaches it
local function maximaAt(m: Mask, index: number): Maxima
	local found = m.maxima[index]
	if found ~= nil then
		return found
	end
	local tile = tileAt(m, index)
	local codes = tile.codes
	local made: Maxima
	if codes == nil then
		made = table.freeze({ top = tile.code, blocks = nil })
	else
		local t, b = m.header.Tile, m.block
		local per = t // b
		local blocks = buffer.create(per * per * U16)
		local top = NO_HIT
		for cz = 0, t - 1 do
			for cx = 0, t - 1 do
				local code = buffer.readu16(codes, (cz * t + cx) * U16)
				local at = ((cz // b) * per + cx // b) * U16
				if code > buffer.readu16(blocks, at) then
					buffer.writeu16(blocks, at, code)
				end
				top = math.max(top, code)
			end
		end
		made = table.freeze({ top = top, blocks = blocks })
	end
	m.maxima[index] = made
	return made
end

-- the highest code above `best` over cells cx0..cx1, cz0..cz1 of a tile's codes, else best
local function cellsMax(
	codes: buffer,
	t: number,
	cx0: number,
	cx1: number,
	cz0: number,
	cz1: number,
	best: number
): number
	for cz = cz0, cz1 do
		local row = cz * t
		for cx = cx0, cx1 do
			local code = buffer.readu16(codes, (row + cx) * U16)
			if code > best then
				best = code
			end
		end
	end
	return best
end

-- the highest code above `best` over cells cx0..cx1, cz0..cz1 (inside the tile) of tile `index`, else best
local function tileMax(m: Mask, index: number, cx0: number, cx1: number, cz0: number, cz1: number, best: number): number
	local mx = maximaAt(m, index)
	local blocks, codes = mx.blocks, tileAt(m, index).codes
	if mx.top <= best then
		return best
	elseif blocks == nil or codes == nil then
		return mx.top
	end
	local t, b = m.header.Tile, m.block
	local per = t // b
	for bz = cz0 // b, cz1 // b do
		local z0, z1 = math.max(cz0, bz * b), math.min(cz1, bz * b + b - 1)
		for bx = cx0 // b, cx1 // b do
			local top = buffer.readu16(blocks, (bz * per + bx) * U16)
			if top > best then
				local x0, x1 = math.max(cx0, bx * b), math.min(cx1, bx * b + b - 1)
				local whole = x1 - x0 == b - 1 and z1 - z0 == b - 1
				best = if whole then top else cellsMax(codes, t, x0, x1, z0, z1, best)
			end
		end
	end
	return best
end

function SkyMaskGrid.maxIn(m: Mask, x0: number, z0: number, x1: number, z1: number): number?
	if not (x0 <= x1 and z0 <= z1) then
		error(`{WHO}: maxIn's rect ({x0}, {z0}) to ({x1}, {z1}) does not run from its low corner`, 2)
	end
	local h = m.header
	local gx0 = math.max(math.floor((x0 - h.OriginX) / h.Cell), 0)
	local gx1 = math.min(math.floor((x1 - h.OriginX) / h.Cell), m.cellsX - 1)
	local gz0 = math.max(math.floor((z0 - h.OriginZ) / h.Cell), 0)
	local gz1 = math.min(math.floor((z1 - h.OriginZ) / h.Cell), m.cellsZ - 1)
	if gx0 > gx1 or gz0 > gz1 then
		return nil
	end
	local t = h.Tile
	local best = NO_HIT
	for tz = gz0 // t, gz1 // t do
		local cz0, cz1 = math.max(gz0 - tz * t, 0), math.min(gz1 - tz * t, t - 1)
		for tx = gx0 // t, gx1 // t do
			local cx0, cx1 = math.max(gx0 - tx * t, 0), math.min(gx1 - tx * t, t - 1)
			best = tileMax(m, tz * h.TilesX + tx + 1, cx0, cx1, cz0, cz1, best)
		end
	end
	return heightOf(h, best)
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
		-- the kind byte, from the first base64 group alone
		if buffer.readu8(decode64(string.sub(s, 1, B64_CHARS)), 0) == KIND_UNIFORM then
			uniform += 1
		end
	end
	return table.freeze({ tiles = count, uniform = uniform, bytes = bytes })
end

function SkyMaskGrid.tileSizes(h: Header, s: string): Sizes
	local codes = SkyMaskGrid.decodeTile(h, s).codes
	if codes == nil then
		return table.freeze({ plain = #s, delta = #s })
	end
	return SkyMaskGrid.sizes(h, codes)
end

SkyMaskGrid.base64Encode = encode64
SkyMaskGrid.base64Decode = decode64

function SkyMaskGrid.hash(b: buffer): number
	local h = FNV_OFFSET
	for i = 0, buffer.len(b) - 1 do
		h = bit32.bxor(h, buffer.readu8(b, i))
		h = (bit32.lshift(h, FNV_SHIFT) + h * FNV_LOW) % MOD32
	end
	return h
end

function SkyMaskGrid.fingerprint(text: string): string
	return string.format("%08x", SkyMaskGrid.hash(buffer.fromstring(text)))
end

return table.freeze(SkyMaskGrid)
