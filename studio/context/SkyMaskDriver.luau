--!strict
-- The sky mask build's driver (brief 66 answer 21.24; docs/detail-notes/66/skymask-algorithm.md sections 4, 6 and 8 and
-- "Recommended pipeline"), the pure middle between SkyMask's walk and SkyMaskRaster: the blocking parts' records in
-- one buffer, each part's tiles and the per-root tile sums, the parts grouped by tile with a counting sort, the dirty
-- tiles, the tile rebuild through either filler, and the wet glass of the tiles round the dirty ones. No Roblox API:
-- SkyMask adds the parts the walk finds and passes the yield (a slicer's step), the mesh rays and the glass rule in;
-- the offline test (studio/context/tests/skymaskdriver.luau) drives it with fakes.
--   SkyMaskDriver.newStore() -> Store<H>
--       an empty store of blocking parts, owned by its caller. H is the caller's handle for a Ray part (the Instance)
--   SkyMaskDriver.add(store, kind, root, glass, salt, components, sx, sy, sz, handle?) -> number
--       records one blocking part and returns its record number (from 1): its SkyMaskRaster.Kind, the number of the
--       root it is under (an index into the names place takes), whether it is glass (its faces are wet glass), salt (a
--       32-bit value the part's hash is mixed with: what else changes its shadow, such as a mesh's asset) and its
--       CFrame's 12 components and size, stored as f32 (Roblox holds them as f32, so nothing is lost). handle is kept
--       for Ray parts only (the rays' Include list)
--   SkyMaskDriver.count(store) -> number   the parts recorded
--   SkyMaskDriver.read(store, i, out) -> (kind, sx, sy, sz)
--       record i's kind and size, its 12 components written into out (a caller's scratch table)
--   SkyMaskDriver.place(r, store, names, step) -> { [name] = Sums }
--       each part's tiles (tilesOf of its world box), stored with it, and every root's tile sums: the part's hash
--       (SkyMaskRaster.partHash, xor its salt, xor GLASS_SALT for a glass pane) added to every tile it reaches
--       (SkyMaskPlan.addValue). step() after each part
--   SkyMaskDriver.tilesOf(h, box) -> SkyMaskRaster.Range?
--       the tiles holding any point of the box's X and Z span (by SkyMaskGrid's floor rule, widened by SLACK), clipped
--       to the grid; nil when it misses. A superset of the tiles the box can paint (SkyMaskRaster.tiles), and it holds
--       every face centre of a glass pane, however thin
--   SkyMaskDriver.index(h, store, step) -> Index
--       the record numbers of each tile's parts, a counting sort over the places stored by place (no table.sort).
--       step() after each part, in each of its two passes
--   SkyMaskDriver.dirty(h, old, new) -> { number }
--       the tile indices, ascending, where any root's sums differ between old and new ({ [name] = Sums } each); every
--       tile when old is nil (a first build, or settings that differ)
--   SkyMaskDriver.rebuild(r, store, index, dirty, old, options) -> ({ [index] = string }, RebuildStats)
--       the tiles: each dirty tile filled again (SkyMaskRaster.fillTile), every other one old's. The raster filler
--       builds each of the tile's painted parts' shapes, paints them (SkyMaskRaster.paintTile, step() after each part),
--       then, when the tile holds Ray parts and options.rays is given, casts its ray cells (SkyMaskRaster.eachRayCell)
--       through options.rays(the tile's Ray handles), raising each cell to the hit (step() after each ray). With
--       options.fill, every dirty tile is filled by it instead (SkyMaskRaster.rayFiller: the ray oracle), its time
--       counted as ray time. A tile no
--       part reaches is the empty tile's string, encoded once. options.clock times the phases: a clock that stops
--       while the build yields. options.tileDone(filled), when given, runs after each dirty tile (the progress line)
--   SkyMaskDriver.region(h, dirty) -> { [index] = true }   the dirty tiles and their 8 neighbours, inside the grid
--   SkyMaskDriver.glass(h, store, region, old, rule, step) -> ({ [index] = string }, GlassStats)
--       the wet glass: the faces (rule.facesOf with rule.heightAt, the new mask's) of every glass part whose tilesOf
--       reaches region, grouped by the tile holding each face's centre (rule.centre; SkyMaskGrid's floor rule, the
--       one encode buckets by) and encoded one region tile at a time (rule.encode), so no single encode runs long;
--       each region tile takes its new bucket (none when it has no faces), every other tile keeps old's. Raises when
--       encode puts a face in a bucket other than its group's (an assertion: the two rules agree). step() after each
--       pane and each tile's encode
-- The module holds no state; each Store and Index is its caller's.
-- Mirror of studio/context/SkyMaskDriver.luau in the project folder (ServerStorage.DalbitContext.SkyMaskDriver).
local SkyMaskPlan = require("./SkyMaskPlan")
local SkyMaskRaster = require("./SkyMaskRaster")

local SkyMaskDriver = {}

type Header = SkyMaskRaster.Header
type Range = SkyMaskRaster.Range
type Sums = SkyMaskPlan.Sums
export type Store<H> = {
	data: buffer,
	count: number,
	handles: { [number]: H }, -- the Ray parts' handles, by record number
}
export type Index = {
	starts: buffer, -- u32 per tile, then one more: tile i's records are items[starts[i - 1] .. starts[i] - 1]
	items: buffer, -- u32 record numbers
}
export type Options<H> = {
	step: () -> (),
	clock: () -> number,
	rays: ((handles: { H }) -> (x: number, z: number, fromY: number, toY: number) -> number?)?,
	fill: SkyMaskRaster.Filler?,
	tileDone: ((filled: number) -> ())?,
}
export type RebuildStats = {
	tiles: number, -- tiles filled
	painted: number, -- parts painted, summed over tiles
	skipped: number, -- parts the plane passed over
	stopped: number, -- tiles the plane stopped early
	meshes: number, -- Ray parts met, summed over tiles
	rays: number, -- rays cast
	paintSeconds: number,
	raySeconds: number,
	encodeSeconds: number,
}
export type GlassRule<F> = {
	facesOf: (
		components: { number },
		size: { x: number, y: number, z: number },
		heightAt: (number, number) -> number?
	) -> { F },
	encode: (h: Header, faces: { F }) -> ({ [number]: string }, number),
	heightAt: (x: number, z: number) -> number?,
	centre: (face: F) -> (number, number), -- a face's world X and Z (what encode buckets it by)
}
export type GlassStats = { panes: number, dropped: number }

local WHO = "SkyMaskDriver"
-- a record's bytes: the kind, the flags, the root, a spare byte, the salt, the 15 numbers as f32, the tile range
local KIND = 0 -- u8
local FLAGS = 1 -- u8
local ROOT = 2 -- u8
local SALT = 4 -- u32
local NUMBERS = 8 -- f32 each: the 12 components, then sx, sy, sz
local COMPONENTS = 12
local SIZES = 3
local F32 = 4
local RANGE = NUMBERS + (COMPONENTS + SIZES) * F32 -- u16 each: x0, x1, z0, z1
local U16 = 2
local U32 = 4
local RECORD = RANGE + 4 * U16
local GLASS = 1 -- FLAGS' bit for a glass pane
-- mixed into a glass pane's hash, so a part turning glass or not dirties its tiles (its faces come or go): any 32-bit
-- value with bits spread through it (2^32 over the golden ratio)
local GLASS_SALT = 0x9E3779B9
local NO_RANGE = 0xFFFF -- x0 for a part that reaches no tile
local MAX_ROOT = 255 -- ROOT is a u8
local FIRST_CAPACITY = 1024 -- records the store holds before it first grows (it doubles)
-- studs a box is widened by on each side when finding its tiles: SkyMaskRaster's footprint slack, so tilesOf holds
-- every tile the raster's footprint reaches
local SLACK = 1e-6

function SkyMaskDriver.newStore<H>(): Store<H>
	return { data = buffer.create(FIRST_CAPACITY * RECORD), count = 0, handles = {} }
end

function SkyMaskDriver.count<H>(store: Store<H>): number
	return store.count
end

function SkyMaskDriver.add<H>(
	store: Store<H>,
	kind: SkyMaskRaster.Kind,
	root: number,
	glass: boolean,
	salt: number,
	components: { number },
	sx: number,
	sy: number,
	sz: number,
	handle: H?
): number
	if #components ~= COMPONENTS then
		error(`{WHO}: {#components} components, not a CFrame's {COMPONENTS}`, 2)
	elseif not (root >= 1 and root <= MAX_ROOT and root == root // 1) then
		error(`{WHO}: root {root} is not from 1 to {MAX_ROOT}`, 2)
	end
	local n = store.count + 1
	if n * RECORD > buffer.len(store.data) then
		local grown = buffer.create(buffer.len(store.data) * 2)
		buffer.copy(grown, 0, store.data)
		store.data = grown
	end
	local b, at = store.data, (n - 1) * RECORD
	buffer.writeu8(b, at + KIND, kind)
	buffer.writeu8(b, at + FLAGS, if glass then GLASS else 0)
	buffer.writeu8(b, at + ROOT, root)
	buffer.writeu32(b, at + SALT, salt)
	for i, v in components do
		buffer.writef32(b, at + NUMBERS + (i - 1) * F32, v)
	end
	buffer.writef32(b, at + NUMBERS + COMPONENTS * F32, sx)
	buffer.writef32(b, at + NUMBERS + (COMPONENTS + 1) * F32, sy)
	buffer.writef32(b, at + NUMBERS + (COMPONENTS + 2) * F32, sz)
	buffer.writeu16(b, at + RANGE, NO_RANGE)
	store.count = n
	if kind == SkyMaskRaster.Kind.Ray and handle ~= nil then
		store.handles[n] = handle
	end
	return n
end

function SkyMaskDriver.read<H>(store: Store<H>, i: number, out: { number }): (SkyMaskRaster.Kind, number, number, number)
	local b, at = store.data, (i - 1) * RECORD
	for k = 1, COMPONENTS do
		out[k] = buffer.readf32(b, at + NUMBERS + (k - 1) * F32)
	end
	return buffer.readu8(b, at + KIND),
		buffer.readf32(b, at + NUMBERS + COMPONENTS * F32),
		buffer.readf32(b, at + NUMBERS + (COMPONENTS + 1) * F32),
		buffer.readf32(b, at + NUMBERS + (COMPONENTS + 2) * F32)
end

local function isGlass<H>(store: Store<H>, i: number): boolean
	return bit32.band(buffer.readu8(store.data, (i - 1) * RECORD + FLAGS), GLASS) ~= 0
end

-- record i's stored tile range (x0, x1, z0, z1), x0 NO_RANGE for none; no table, as every pass reads it per part
local function rangeOf<H>(store: Store<H>, i: number): (number, number, number, number)
	local b, at = store.data, (i - 1) * RECORD + RANGE
	return buffer.readu16(b, at),
		buffer.readu16(b, at + U16),
		buffer.readu16(b, at + 2 * U16),
		buffer.readu16(b, at + 3 * U16)
end

function SkyMaskDriver.tilesOf(h: Header, box: SkyMaskPlan.Box): Range?
	local side = h.Cell * h.Tile
	local x0 = math.max(math.floor((box.minX - SLACK - h.OriginX) / side), 0)
	local x1 = math.min(math.floor((box.maxX + SLACK - h.OriginX) / side), h.TilesX - 1)
	local z0 = math.max(math.floor((box.minZ - SLACK - h.OriginZ) / side), 0)
	local z1 = math.min(math.floor((box.maxZ + SLACK - h.OriginZ) / side), h.TilesZ - 1)
	if x0 > x1 or z0 > z1 then
		return nil
	end
	return { x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
end

function SkyMaskDriver.place<H>(
	r: SkyMaskRaster.Raster,
	store: Store<H>,
	names: { string },
	step: () -> ()
): { [string]: Sums }
	local h = r.header
	local byRoot: { [string]: Sums } = {}
	local scratch: { number } = table.create(COMPONENTS, 0)
	local b = store.data
	for i = 1, store.count do
		local kind, sx, sy, sz = SkyMaskDriver.read(store, i, scratch)
		local range = SkyMaskDriver.tilesOf(h, SkyMaskPlan.box(scratch, sx, sy, sz))
		local at = (i - 1) * RECORD
		if range ~= nil then
			buffer.writeu16(b, at + RANGE, range.x0)
			buffer.writeu16(b, at + RANGE + U16, range.x1)
			buffer.writeu16(b, at + RANGE + 2 * U16, range.z0)
			buffer.writeu16(b, at + RANGE + 3 * U16, range.z1)
			local name = names[buffer.readu8(b, at + ROOT)]
			if name == nil then
				error(`{WHO}: record {i}'s root has no name`, 2)
			end
			local sums = byRoot[name]
			if sums == nil then
				sums = {}
				byRoot[name] = sums
			end
			local hash = bit32.bxor(SkyMaskRaster.partHash(r, kind, scratch, sx, sy, sz), buffer.readu32(b, at + SALT))
			if bit32.band(buffer.readu8(b, at + FLAGS), GLASS) ~= 0 then
				hash = bit32.bxor(hash, GLASS_SALT)
			end
			for tz = range.z0, range.z1 do
				for tx = range.x0, range.x1 do
					local index = tz * h.TilesX + tx + 1
					local p = sums[index]
					if p == nil then
						p = SkyMaskPlan.newPrint()
						sums[index] = p
					end
					SkyMaskPlan.addValue(p, hash)
				end
			end
		else
			buffer.writeu16(b, at + RANGE, NO_RANGE)
		end
		step()
	end
	return byRoot
end

function SkyMaskDriver.index<H>(h: Header, store: Store<H>, step: () -> ()): Index
	local tiles = h.TilesX * h.TilesZ
	local starts = buffer.create((tiles + 1) * U32)
	-- pass 1: each tile's count, kept in starts[index] (u32 at index * U32, so starts[0] stays 0)
	local total = 0
	for i = 1, store.count do
		local x0, x1, z0, z1 = rangeOf(store, i)
		if x0 ~= NO_RANGE then
			for tz = z0, z1 do
				for tx = x0, x1 do
					local at = (tz * h.TilesX + tx + 1) * U32
					buffer.writeu32(starts, at, buffer.readu32(starts, at) + 1)
					total += 1
				end
			end
		end
		step()
	end
	-- the counts to running ends, then pass 2 fills each tile from its end down
	for index = 1, tiles do
		local at = index * U32
		buffer.writeu32(starts, at, buffer.readu32(starts, at) + buffer.readu32(starts, at - U32))
	end
	local items = buffer.create(math.max(total, 1) * U32)
	local fill = buffer.create((tiles + 1) * U32)
	buffer.copy(fill, 0, starts)
	for i = 1, store.count do
		local x0, x1, z0, z1 = rangeOf(store, i)
		if x0 ~= NO_RANGE then
			for tz = z0, z1 do
				for tx = x0, x1 do
					local at = (tz * h.TilesX + tx + 1) * U32
					local slot = buffer.readu32(fill, at) - 1
					buffer.writeu32(fill, at, slot)
					buffer.writeu32(items, slot * U32, i)
				end
			end
		end
		step()
	end
	return { starts = starts, items = items }
end

function SkyMaskDriver.dirty(h: Header, old: { [string]: Sums }?, new: { [string]: Sums }): { number }
	local tiles = h.TilesX * h.TilesZ
	local out: { number } = {}
	if old == nil then
		for index = 1, tiles do
			table.insert(out, index)
		end
		return out
	end
	local changed: { boolean } = table.create(tiles, false)
	local function compare(a: Sums?, b: Sums?)
		for index = 1, tiles do
			local pa = if a ~= nil then a[index] else nil
			local pb = if b ~= nil then b[index] else nil
			local same = if pa == nil or pb == nil then pa == pb else pa.count == pb.count and pa.sum == pb.sum
			if not same then
				changed[index] = true
			end
		end
	end
	for name, sums in new do
		compare(old[name], sums)
	end
	for name, sums in old do
		if new[name] == nil then
			compare(sums, nil)
		end
	end
	for index = 1, tiles do
		if changed[index] then
			table.insert(out, index)
		end
	end
	return out
end

-- the tile's painted parts' shapes and its Ray parts' boxes and handles
local function tileParts<H>(
	store: Store<H>,
	index: Index,
	tile: number,
	step: () -> ()
): ({ SkyMaskRaster.Shape }, { SkyMaskPlan.Box }, { H })
	local shapes: { SkyMaskRaster.Shape } = {}
	local boxes: { SkyMaskPlan.Box } = {}
	local handles: { H } = {}
	local scratch: { number } = table.create(COMPONENTS, 0)
	local first = buffer.readu32(index.starts, (tile - 1) * U32)
	local last = buffer.readu32(index.starts, tile * U32) - 1
	for slot = first, last do
		local i = buffer.readu32(index.items, slot * U32)
		local kind, sx, sy, sz = SkyMaskDriver.read(store, i, scratch)
		if kind == SkyMaskRaster.Kind.Ray then
			local handle = store.handles[i]
			if handle ~= nil then
				table.insert(boxes, SkyMaskPlan.box(scratch, sx, sy, sz))
				table.insert(handles, handle)
			end
		else
			table.insert(shapes, SkyMaskRaster.shape(kind, scratch, sx, sy, sz))
		end
		step()
	end
	return shapes, boxes, handles
end

function SkyMaskDriver.rebuild<H>(
	r: SkyMaskRaster.Raster,
	store: Store<H>,
	index: Index,
	dirty: { number },
	old: { [number]: string },
	options: Options<H>
): ({ [number]: string }, RebuildStats)
	local h, step, clock = r.header, options.step, options.clock
	local tiles = table.clone(old)
	local stats = {
		tiles = 0,
		painted = 0,
		skipped = 0,
		stopped = 0,
		meshes = 0,
		rays = 0,
		paintSeconds = 0,
		raySeconds = 0,
		encodeSeconds = 0,
	}
	local emptyTile: string? = nil
	for _, tile in dirty do
		local tx, tz = (tile - 1) % h.TilesX, (tile - 1) // h.TilesX
		local t0 = clock()
		local hasParts = buffer.readu32(index.starts, tile * U32) > buffer.readu32(index.starts, (tile - 1) * U32)
		if options.fill == nil and not hasParts and emptyTile ~= nil then
			tiles[tile] = emptyTile
			stats.tiles += 1
			if options.tileDone ~= nil then
				options.tileDone(stats.tiles)
			end
			continue
		end
		local paint, rays = 0, 0
		local oracle = options.fill
		local fill: SkyMaskRaster.Filler = if oracle ~= nil
			then function(rr: SkyMaskRaster.Raster, x: number, z: number)
				local p0 = clock()
				oracle(rr, x, z)
				rays += clock() - p0
			end
			else function(rr: SkyMaskRaster.Raster, x: number, z: number)
				local p0 = clock()
				local shapes, boxes, handles = tileParts(store, index, tile, step)
				local painted = SkyMaskRaster.paintTile(rr, x, z, shapes, step)
				stats.painted += painted.painted
				stats.skipped += painted.skipped
				stats.stopped += if painted.stopped then 1 else 0
				stats.meshes += #boxes
				local p1 = clock()
				paint += p1 - p0
				local factory = options.rays
				if #boxes > 0 and factory ~= nil then
					local cast = factory(handles)
					SkyMaskRaster.eachRayCell(rr, x, z, boxes, function(cx, cz, wx, wz, fromY, toY)
						local hit = cast(wx, wz, fromY, toY)
						if hit ~= nil then
							SkyMaskRaster.raise(rr, cx, cz, hit)
						end
						stats.rays += 1
						step()
					end)
				end
				rays += clock() - p1
			end
		local s = SkyMaskRaster.fillTile(r, tx, tz, fill)
		tiles[tile] = s
		if options.fill == nil and not hasParts then
			emptyTile = s
		end
		stats.tiles += 1
		stats.paintSeconds += paint
		stats.raySeconds += rays
		stats.encodeSeconds += clock() - t0 - paint - rays
		if options.tileDone ~= nil then
			options.tileDone(stats.tiles)
		end
		step()
	end
	return tiles, table.freeze(stats)
end

function SkyMaskDriver.region(h: Header, dirty: { number }): { [number]: boolean }
	local out: { [number]: boolean } = {}
	for _, tile in dirty do
		local tx, tz = (tile - 1) % h.TilesX, (tile - 1) // h.TilesX
		for z = math.max(tz - 1, 0), math.min(tz + 1, h.TilesZ - 1) do
			for x = math.max(tx - 1, 0), math.min(tx + 1, h.TilesX - 1) do
				out[z * h.TilesX + x + 1] = true
			end
		end
	end
	return out
end

-- whether any tile of record i's range is in region
local function reaches<H>(h: Header, store: Store<H>, i: number, region: { [number]: boolean }): boolean
	local x0, x1, z0, z1 = rangeOf(store, i)
	if x0 == NO_RANGE then
		return false
	end
	for tz = z0, z1 do
		for tx = x0, x1 do
			if region[tz * h.TilesX + tx + 1] then
				return true
			end
		end
	end
	return false
end

function SkyMaskDriver.glass<H, F>(
	h: Header,
	store: Store<H>,
	region: { [number]: boolean },
	old: { [number]: string },
	rule: GlassRule<F>,
	step: () -> ()
): ({ [number]: string }, GlassStats)
	local faces: { F } = {}
	local panes = 0
	local scratch: { number } = table.create(COMPONENTS, 0)
	for i = 1, store.count do
		if isGlass(store, i) and reaches(h, store, i, region) then
			local _, sx, sy, sz = SkyMaskDriver.read(store, i, scratch)
			local list = rule.facesOf(scratch, { x = sx, y = sy, z = sz }, rule.heightAt)
			table.move(list, 1, #list, #faces + 1, faces)
			panes += 1
		end
		step()
	end
	-- the faces by the tile holding their centre; one outside the grid is dropped, as encode drops it
	local side = h.Cell * h.Tile
	local groups: { [number]: { F } } = {}
	local dropped = 0
	for _, face in faces do
		local x, z = rule.centre(face)
		local tx, tz = math.floor((x - h.OriginX) / side), math.floor((z - h.OriginZ) / side)
		if tx < 0 or tx >= h.TilesX or tz < 0 or tz >= h.TilesZ then
			dropped += 1
			continue
		end
		local tile = tz * h.TilesX + tx + 1
		local list = groups[tile]
		if list == nil then
			list = {}
			groups[tile] = list
		end
		table.insert(list, face)
		step()
	end
	local out = table.clone(old)
	for tile in region do
		local list = groups[tile]
		if list == nil then
			out[tile] = nil
			continue
		end
		local encoded = rule.encode(h, list)
		for index in encoded do
			if index ~= tile then
				error(`{WHO}: encode put a face of tile {tile} in bucket {index}`, 2)
			end
		end
		out[tile] = encoded[tile]
		step()
	end
	return out, table.freeze({ panes = panes, dropped = dropped })
end

return table.freeze(SkyMaskDriver)
