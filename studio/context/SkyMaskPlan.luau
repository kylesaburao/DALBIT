--!strict
-- The sky mask build's arithmetic and text (brief 66 answer 21.5; docs/builders/sky-rain.md "The plan"), the pure half
-- of SkyMask: world boxes, the grid's extent snapped to whole tiles, the ModuleScript sources the build writes and the
-- rows the snapshot records. No Roblox API: SkyMask passes plain numbers and strings, and the offline test
-- (studio/context/tests/skymaskplan.luau) drives it.
--   SkyMaskPlan.box(components, sx, sy, sz) -> Box
--       the world axis-aligned box round an oriented box: components its CFrame's 12 (CFrame:GetComponents' order),
--       sx, sy and sz its size
--   SkyMaskPlan.union(a, b) -> Box        the box round both; a may be nil
--   SkyMaskPlan.grid(box, cell, tile, quantum) -> Grid
--       the grid over box: the origin floored and the far edges ceiled to world multiples of cell * tile, so every
--       tile lands on the same world lattice whatever the box (tiles stay comparable between builds), at least one
--       tile each way; Base, the box's lowest Y floored to a multiple of quantum. Raises on a box that isn't finite
--   SkyMaskPlan.pack(entries, cap) -> { string }
--       ModuleScript sources, each `return { [index] = "string", ... }`, holding entries in index order and each at
--       most cap characters long; equal entries give equal sources. Raises on an entry that alone passes cap
--   SkyMaskPlan.headerSource(fields) -> string
--       a ModuleScript source returning the header's fields (SkyMaskGrid.Header's, numbers written to round-trip)
--   SkyMaskPlan.rows(tiles, glass, faces, sum) -> string
--       the mask's snapshot rows, each ending in "\n", as the .sums rows end:
--         Glass count <faces> bytes <glass bytes> checksum <sum>
--         Tiles count <tiles> bytes <tile bytes> checksum <sum>
--       where faces is the glass faces' count (WetGlass.count over the glass strings), a bytes figure is the strings'
--       total length and each checksum is sum (Snapshot.sum) over the lines "<index> <string>\n" in index order
-- The fingerprint's parts (SkyMask.fingerprint walks the parts and hashes each line with SkyMaskGrid.fingerprint):
--   SkyMaskPlan.partLine(components, sx, sy, sz, transparency, anchored, canQuery, excluded) -> string
--       one part's line over what changes the rays: its CFrame's 12 components (position and orientation), its size
--       and Transparency, each to PLACES decimals (-0 written as 0), then Anchored, CanQuery and whether the rays exclude
--       it (under a mover), each 1 or 0
--   SkyMaskPlan.newPrint() -> Print       an empty accumulator, { count = 0, sum = 0 }, owned by its caller
--   SkyMaskPlan.add(p, hash)              adds one part's hash (8 hex digits, SkyMaskGrid.fingerprint's) to p: the sum
--                                         mod 2^32 and the count, so the order parts are added in never matters
--   SkyMaskPlan.addValue(p, v)            add's combine for a hash already a number (an integer from 0 to 2^32 - 1;
--                                         SkyMaskRaster's tile sums)
--   SkyMaskPlan.printLine(name, p) -> string   "<name> count <n> sum <s>\n"
--   SkyMaskPlan.frameLine(frame) -> string     "frame <plateX> <plateY> <siteX> <siteY> <yaw> <y0>\n"
-- Mirror of studio/context/SkyMaskPlan.luau in the project folder (ServerStorage.DalbitContext.SkyMaskPlan).
local SkyMaskPlan = {}

export type Box = { minX: number, minY: number, minZ: number, maxX: number, maxY: number, maxZ: number }
export type Grid = { originX: number, originZ: number, tilesX: number, tilesZ: number, base: number }
export type Print = { count: number, sum: number }
export type Frame = { plateX: number, plateY: number, siteX: number, siteY: number, yaw: number, y0: number }
export type HeaderFields = {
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

local WHO = "SkyMaskPlan"
local OPEN = "return {\n"
local CLOSE = "}\n"
local NUMBER = "%.17g" -- enough digits that a double reads back exactly
local PLACES = "%.3f" -- a fingerprinted number's decimals: Snapshot's rounding, finer than any build moves a part
local NEGATIVE_ZERO = string.format(PLACES, -0.0001)
local ZERO = string.format(PLACES, 0)
local HEX = 16
local MOD32 = 2 ^ 32

local function finite(v: number): boolean
	return v == v and v > -math.huge and v < math.huge
end

function SkyMaskPlan.box(components: { number }, sx: number, sy: number, sz: number): Box
	local c = components
	-- each world axis's half extent: the half sizes along the part's axes, projected (the rotation matrix's rows)
	local hx = (math.abs(c[4]) * sx + math.abs(c[5]) * sy + math.abs(c[6]) * sz) / 2
	local hy = (math.abs(c[7]) * sx + math.abs(c[8]) * sy + math.abs(c[9]) * sz) / 2
	local hz = (math.abs(c[10]) * sx + math.abs(c[11]) * sy + math.abs(c[12]) * sz) / 2
	return table.freeze({
		minX = c[1] - hx,
		minY = c[2] - hy,
		minZ = c[3] - hz,
		maxX = c[1] + hx,
		maxY = c[2] + hy,
		maxZ = c[3] + hz,
	})
end

function SkyMaskPlan.union(a: Box?, b: Box): Box
	if a == nil then
		return b
	end
	return table.freeze({
		minX = math.min(a.minX, b.minX),
		minY = math.min(a.minY, b.minY),
		minZ = math.min(a.minZ, b.minZ),
		maxX = math.max(a.maxX, b.maxX),
		maxY = math.max(a.maxY, b.maxY),
		maxZ = math.max(a.maxZ, b.maxZ),
	})
end

function SkyMaskPlan.grid(box: Box, cell: number, tile: number, quantum: number): Grid
	for _, v in { box.minX, box.minY, box.minZ, box.maxX, box.maxY, box.maxZ } do
		if not finite(v) then
			error(`{WHO}: the box has a value {v} that isn't finite`, 2)
		end
	end
	local side = cell * tile
	local originX = math.floor(box.minX / side) * side
	local originZ = math.floor(box.minZ / side) * side
	return table.freeze({
		originX = originX,
		originZ = originZ,
		tilesX = math.max(1, math.ceil((box.maxX - originX) / side)),
		tilesZ = math.max(1, math.ceil((box.maxZ - originZ) / side)),
		base = math.floor(box.minY / quantum) * quantum,
	})
end

-- the indices of t in ascending order
local function sortedIndices(t: { [number]: string }): { number }
	local out: { number } = {}
	for index in t do
		table.insert(out, index)
	end
	table.sort(out)
	return out
end

function SkyMaskPlan.pack(entries: { [number]: string }, cap: number): { string }
	local sources: { string } = {}
	local parts: { string } = {}
	local length = 0
	local function flush()
		if #parts > 0 then
			table.insert(sources, OPEN .. table.concat(parts) .. CLOSE)
			parts = {}
			length = 0
		end
	end
	for _, index in sortedIndices(entries) do
		local line = string.format("[%d] = %q,\n", index, entries[index])
		if #OPEN + #line + #CLOSE > cap then
			error(`{WHO}: entry {index} is {#line} characters, past the cap of {cap} with its module's frame`, 2)
		end
		if #OPEN + length + #line + #CLOSE > cap then
			flush()
		end
		table.insert(parts, line)
		length += #line
	end
	flush()
	return sources
end

function SkyMaskPlan.headerSource(f: HeaderFields): string
	local function number(key: string, v: number): string
		return `\t{key} = {string.format(NUMBER, v)},\n`
	end
	return OPEN
		.. number("OriginX", f.OriginX)
		.. number("OriginZ", f.OriginZ)
		.. number("Cell", f.Cell)
		.. number("Tile", f.Tile)
		.. number("TilesX", f.TilesX)
		.. number("TilesZ", f.TilesZ)
		.. number("Base", f.Base)
		.. number("Quantum", f.Quantum)
		.. `\tFingerprint = {string.format("%q", f.Fingerprint)},\n`
		.. CLOSE
end

local function places(v: number): string
	local text = string.format(PLACES, v)
	return if text == NEGATIVE_ZERO then ZERO else text
end

local function flag(b: boolean): string
	return if b then "1" else "0"
end

function SkyMaskPlan.partLine(
	components: { number },
	sx: number,
	sy: number,
	sz: number,
	transparency: number,
	anchored: boolean,
	canQuery: boolean,
	excluded: boolean
): string
	local out: { string } = {}
	for _, v in components do
		table.insert(out, places(v))
	end
	table.insert(out, places(sx))
	table.insert(out, places(sy))
	table.insert(out, places(sz))
	table.insert(out, places(transparency))
	table.insert(out, flag(anchored))
	table.insert(out, flag(canQuery))
	table.insert(out, flag(excluded))
	return table.concat(out, " ")
end

function SkyMaskPlan.newPrint(): Print
	return { count = 0, sum = 0 }
end

function SkyMaskPlan.addValue(p: Print, v: number)
	p.count += 1
	p.sum = (p.sum + v) % MOD32
end

function SkyMaskPlan.add(p: Print, hash: string)
	local v = tonumber(hash, HEX)
	if v == nil then
		error(`{WHO}: the hash {hash} is not hex`, 2)
	end
	SkyMaskPlan.addValue(p, v)
end

function SkyMaskPlan.printLine(name: string, p: Print): string
	return `{name} count {p.count} sum {p.sum}\n`
end

function SkyMaskPlan.frameLine(f: Frame): string
	return `frame {f.plateX} {f.plateY} {f.siteX} {f.siteY} {f.yaw} {f.y0}\n`
end

-- one row over the strings of t: "<key> count <n> bytes <b> checksum <s>\n"
local function row(key: string, t: { [number]: string }, count: number, sum: (string) -> number): string
	local lines: { string } = {}
	local bytes = 0
	for _, index in sortedIndices(t) do
		local s = t[index]
		bytes += #s
		table.insert(lines, `{index} {s}\n`)
	end
	return `{key} count {count} bytes {bytes} checksum {sum(table.concat(lines))}\n`
end

function SkyMaskPlan.rows(
	tiles: { [number]: string },
	glass: { [number]: string },
	faces: number,
	sum: (string) -> number
): string
	local count = 0
	for _ in tiles do
		count += 1
	end
	return row("Glass", glass, faces, sum) .. row("Tiles", tiles, count, sum)
end

return table.freeze(SkyMaskPlan)
