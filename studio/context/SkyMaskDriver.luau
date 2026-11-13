--!strict
-- The sky mask build's driver (brief 66 answer 21.24; docs/detail-notes/66/skymask-algorithm.md sections 4, 6 and 8 and
-- "Recommended pipeline"), the pure middle between SkyMask's walk and SkyMaskRaster: the blocking parts' records in
-- one buffer, each part's tiles and the per-root tile sums, the parts grouped by tile with a counting sort, the dirty
-- tiles, the tile rebuild through either filler, and the wet glass of the tiles round the dirty ones. No Roblox API:
-- SkyMask adds the parts the walk finds and passes the yield (a slicer's step), the mesh rays and the glass rule in;
-- the offline test (studio/context/tests/skymaskdriver.luau) drives it with fakes.
--   SkyMaskDriver.newStore() -> Store<H>
--       an empty store of blocking parts, owned by its caller, in pages of fixed size, so it grows a page at a time and
--       never copies what it holds. H is the caller's handle for a Ray part (the Instance)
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
--       each part's tiles (SkyMaskRaster.tiles of its world box), stored with it, and every root's tile sums: the part's hash
--       (SkyMaskRaster.partHash, xor its salt, xor GLASS_SALT for a glass pane) added to every tile it reaches
--       (SkyMaskPlan.addValue). step() after each part
--   SkyMaskDriver.reach(r, store, from, step)
--       records from to count's tiles, stored as place stores them, with no sums: the parts fetched over the dirty
--       region from roots left unwalked, whose sums stay their stored ones. step() after each part
--   SkyMaskDriver.index(h, store, step) -> Index
--       the record numbers of each tile's parts, a counting sort over the places stored by place (no table.sort).
--       step() after each part, in each of its two passes, and every SkyMaskPlan.Stride tiles of the running ends
--   SkyMaskDriver.dirty(h, old, new, step?) -> { number }
--       the tile indices, ascending, where any root's sums differ between old and new ({ [name] = Sums } each); every
--       tile when old is nil (a first build, or settings that differ). step(), when given, every SkyMaskPlan.Stride
--       tiles of each pass (one per root compared, then the collection)
-- The changed-roots walk (spec section 4, "Walking only what changed"): a rebuild walks only the roots whose swap stamp
-- moved since the stored mask, the parts under no root every time; every other root keeps its stored sums and mark
-- (SkyMaskPlan.Mark), and its parts over the dirty tiles and their neighbours are fetched (reach) for the repaint and
-- the glass. What it can't see is the stale check's (SkyMask.stale): an edit that goes through no swap.
--   SkyMaskDriver.changed(stamps, marks?) -> { [root] = true }?
--       the roots to walk: those of stamps (SkyMaskPlan.Stamp, every root's now) whose stamp text (SkyMaskPlan.stampOf)
--       differs from its mark's. nil, every root, when marks is nil (no stored mask, or its settings differ) or any
--       root is present with no stamp now, has no mark or was marked with none
--   SkyMaskDriver.merge(fresh, stored, walked) -> { [root] = Sums }
--       the world's sums: each walked root's fresh ones (none for a walked root with no parts), and the stored ones of
--       each root walked marks false (left unwalked); a stored root walked doesn't name (one no longer a root) is
--       dropped. Raises on fresh sums for a root not walked
--   SkyMaskDriver.extent(marks) -> SkyMaskPlan.Box?   the box round every mark's extent (the grid's), nil for none
--   SkyMaskDriver.touching(sums, region, walked, step?) -> { root }
--       the roots walked marks false (left unwalked) whose sums hold a print in a tile of region (those with parts
--       there), by name: the ones the fallback walks whole. step(), when given, every SkyMaskPlan.Stride tiles read
--   SkyMaskDriver.rebuild(r, store, index, dirty, old, options) -> ({ [index] = string }, RebuildStats)
--       the tiles: each dirty tile filled again (SkyMaskRaster.fillTile), every other one old's. The raster filler
--       builds each of the tile's painted parts' shapes, paints them (SkyMaskRaster.paintTile, step() after each part),
--       then, when the tile holds Ray parts and options.rays is given, casts its ray cells (SkyMaskRaster.eachRayCell,
--       its step the build's) through options.rays(the tile's Ray handles), raising each cell to the hit (step() after
--       each ray). With options.fill, every dirty tile is filled by it instead (SkyMaskRaster.rayFiller: the ray
--       oracle), its time counted as ray time. A tile no part reaches is the empty tile's string, encoded once.
--       step() after each dirty tile too. options.clock times the phases: a clock that stops while the build yields.
--       options.tileDone(filled), when given, runs after each dirty tile (the progress line). options.phase(phase),
--       when given, is told each phase as it starts (SkyMaskPlan.Phase Paint, Rays, then Encode per tile; Rays, then
--       Encode with options.fill), the slicer's label. options.encoded(s, codes), when given, runs for each dirty tile
--       with its string and its codes (a u16 buffer as SkyMaskGrid.encodeCodes reads, valid only during the call): the
--       rebuilt tiles' stored sizes
--   SkyMaskDriver.region(h, dirty, step?) -> { [index] = true }
--       the dirty tiles and their 8 neighbours, inside the grid; step(), when given, every SkyMaskPlan.Stride dirty tiles
--   SkyMaskDriver.glass(h, store, region, old, rule, step) -> ({ [index] = string }, GlassStats)
--       the wet glass: the faces (rule.facesOf with rule.heightAt, the new mask's) of every glass part whose tiles
--       reach region, grouped by the tile holding each face's centre (rule.centre; SkyMaskGrid's floor rule, the
--       one encode buckets by) and encoded one region tile at a time (rule.encode), so no single encode runs long;
--       each region tile takes its new bucket (none when it has no faces), every other tile keeps old's. Raises when
--       encode puts a face in a bucket other than its group's (an assertion: the two rules agree). step() after each
--       part looked at, each face grouped and each region tile
-- The module holds no state; each Store and Index is its caller's.
-- Mirror of studio/context/SkyMaskDriver.luau in the project folder (ServerStorage.DalbitContext.SkyMaskDriver).
local SkyMaskPlan = require("./SkyMaskPlan")
local SkyMaskRaster = require("./SkyMaskRaster")

local SkyMaskDriver = {}

type Header = SkyMaskRaster.Header
type Range = SkyMaskRaster.Range
type Sums = SkyMaskPlan.Sums
type Mark = SkyMaskPlan.Mark
export type Store<H> = {
	pages: { buffer }, -- PAGE records each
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
	encoded: ((s: string, codes: buffer) -> ())?,
	phase: ((phase: SkyMaskPlan.Phase) -> ())?,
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
-- records in a page: the store grows a page (311 KB, zeroed in well under a ms) at a time, never by copying what it
-- holds (a doubling buffer near the world's 364,000 parts makes 40 MB and copies 20 MB in one engine call)
local PAGE = 4096

function SkyMaskDriver.newStore<H>(): Store<H>
	return { pages = {}, count = 0, handles = {} }
end

-- record i's page and its offset there
local function recordAt<H>(store: Store<H>, i: number): (buffer, number)
	local k = i - 1
	return store.pages[k // PAGE + 1], (k % PAGE) * RECORD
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
	if (n - 1) % PAGE == 0 then
		table.insert(store.pages, buffer.create(PAGE * RECORD))
	end
	local b, at = recordAt(store, n)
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
	local b, at = recordAt(store, i)
	for k = 1, COMPONENTS do
		out[k] = buffer.readf32(b, at + NUMBERS + (k - 1) * F32)
	end
	return buffer.readu8(b, at + KIND),
		buffer.readf32(b, at + NUMBERS + COMPONENTS * F32),
		buffer.readf32(b, at + NUMBERS + (COMPONENTS + 1) * F32),
		buffer.readf32(b, at + NUMBERS + (COMPONENTS + 2) * F32)
end

local function isGlass<H>(store: Store<H>, i: number): boolean
	local b, at = recordAt(store, i)
	return bit32.band(buffer.readu8(b, at + FLAGS), GLASS) ~= 0
end

-- record i's stored tile range (x0, x1, z0, z1), x0 NO_RANGE for none; no table, as every pass reads it per part
local function rangeOf<H>(store: Store<H>, i: number): (number, number, number, number)
	local b, record = recordAt(store, i)
	local at = record + RANGE
	return buffer.readu16(b, at),
		buffer.readu16(b, at + U16),
		buffer.readu16(b, at + 2 * U16),
		buffer.readu16(b, at + 3 * U16)
end

-- record i's tiles (SkyMaskRaster.tiles of its world box, components and size read into scratch), stored in its record
local function storeRange<H>(
	r: SkyMaskRaster.Raster,
	store: Store<H>,
	i: number,
	components: { number },
	sx: number,
	sy: number,
	sz: number
): Range?
	local range = SkyMaskRaster.tiles(r, SkyMaskPlan.box(components, sx, sy, sz))
	local b, record = recordAt(store, i)
	local at = record + RANGE
	if range == nil then
		buffer.writeu16(b, at, NO_RANGE)
		return nil
	end
	buffer.writeu16(b, at, range.x0)
	buffer.writeu16(b, at + U16, range.x1)
	buffer.writeu16(b, at + 2 * U16, range.z0)
	buffer.writeu16(b, at + 3 * U16, range.z1)
	return range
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
	for i = 1, store.count do
		local kind, sx, sy, sz = SkyMaskDriver.read(store, i, scratch)
		local range = storeRange(r, store, i, scratch, sx, sy, sz)
		local b, at = recordAt(store, i)
		if range ~= nil then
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
			-- one part is one step: a ground plate across the whole grid is 1,295 adds, a fraction of a ms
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
		end
		step()
	end
	return byRoot
end

function SkyMaskDriver.reach<H>(r: SkyMaskRaster.Raster, store: Store<H>, from: number, step: () -> ())
	local scratch: { number } = table.create(COMPONENTS, 0)
	for i = from, store.count do
		local _, sx, sy, sz = SkyMaskDriver.read(store, i, scratch)
		storeRange(r, store, i, scratch, sx, sy, sz)
		step()
	end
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
		if index % SkyMaskPlan.Stride == 0 then
			step()
		end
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

function SkyMaskDriver.dirty(
	h: Header,
	old: { [string]: Sums }?,
	new: { [string]: Sums },
	step: (() -> ())?
): { number }
	local tiles = h.TilesX * h.TilesZ
	local out: { number } = {}
	-- a tile here is a read or a compare, a cheap item: a step every Stride of them
	local function tick(index: number)
		if step ~= nil and index % SkyMaskPlan.Stride == 0 then
			step()
		end
	end
	if old == nil then
		for index = 1, tiles do
			table.insert(out, index)
			tick(index)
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
			tick(index)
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
		tick(index)
	end
	return out
end

function SkyMaskDriver.changed(stamps: { SkyMaskPlan.Stamp }, marks: { [string]: Mark }?): { [string]: boolean }?
	if marks == nil then
		return nil
	end
	local out: { [string]: boolean } = {}
	for _, s in stamps do
		local now, mark = SkyMaskPlan.stampOf(s), marks[s.root]
		if now == nil or mark == nil or mark.stamp == nil then
			return nil
		elseif now ~= mark.stamp then
			out[s.root] = true
		end
	end
	return out
end

function SkyMaskDriver.merge(
	fresh: { [string]: Sums },
	stored: { [string]: Sums },
	walked: { [string]: boolean }
): { [string]: Sums }
	local out: { [string]: Sums } = {}
	for name, sums in stored do
		if walked[name] == false then
			out[name] = sums
		end
	end
	for name, sums in fresh do
		if not walked[name] then
			error(`{WHO}: fresh sums for {name}, a root not walked`, 2)
		end
		out[name] = sums
	end
	return out
end

function SkyMaskDriver.extent(marks: { [string]: Mark }): SkyMaskPlan.Box?
	local out: SkyMaskPlan.Box? = nil
	for _, m in marks do
		if m.extent ~= nil then
			out = SkyMaskPlan.union(out, m.extent)
		end
	end
	return out
end

function SkyMaskDriver.touching(
	sums: { [string]: Sums },
	region: { [number]: boolean },
	walked: { [string]: boolean },
	step: (() -> ())?
): { string }
	local out: { string } = {}
	local read = 0 -- tiles read, each a cheap item
	for name, byTile in sums do
		if walked[name] ~= false then
			continue
		end
		for tile in region do
			if byTile[tile] ~= nil then
				table.insert(out, name)
				break
			end
			read += 1
			if step ~= nil and read % SkyMaskPlan.Stride == 0 then
				step()
			end
		end
	end
	table.sort(out)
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
	local function enter(phase: SkyMaskPlan.Phase)
		if options.phase ~= nil then
			options.phase(phase)
		end
	end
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
	local emptyCodes: buffer? = nil -- the empty tile's codes, for options.encoded
	for _, tile in dirty do
		local tx, tz = (tile - 1) % h.TilesX, (tile - 1) // h.TilesX
		local t0 = clock()
		local hasParts = buffer.readu32(index.starts, tile * U32) > buffer.readu32(index.starts, (tile - 1) * U32)
		if options.fill == nil and not hasParts and emptyTile ~= nil then
			tiles[tile] = emptyTile
			if options.encoded ~= nil and emptyCodes ~= nil then
				options.encoded(emptyTile, emptyCodes)
			end
			stats.tiles += 1
			if options.tileDone ~= nil then
				options.tileDone(stats.tiles)
			end
			step()
			continue
		end
		local paint, rays = 0, 0
		local oracle = options.fill
		local fill: SkyMaskRaster.Filler = if oracle ~= nil
			then function(rr: SkyMaskRaster.Raster, x: number, z: number)
				enter(SkyMaskPlan.Phase.Rays)
				local p0 = clock()
				oracle(rr, x, z)
				rays += clock() - p0
				enter(SkyMaskPlan.Phase.Encode)
			end
			else function(rr: SkyMaskRaster.Raster, x: number, z: number)
				enter(SkyMaskPlan.Phase.Paint)
				local p0 = clock()
				local shapes, boxes, handles = tileParts(store, index, tile, step)
				local painted = SkyMaskRaster.paintTile(rr, x, z, shapes, step)
				stats.painted += painted.painted
				stats.skipped += painted.skipped
				stats.stopped += if painted.stopped then 1 else 0
				stats.meshes += #boxes
				local p1 = clock()
				paint += p1 - p0
				enter(SkyMaskPlan.Phase.Rays)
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
					end, step)
				end
				rays += clock() - p1
				enter(SkyMaskPlan.Phase.Encode)
			end
		-- the encode after fill is one atomic stretch per tile: 0.39 ms on average in Studio (0.5 s over 1,295 tiles,
		-- measured with the runs encoder; the delta kind's rows add a little, unmeasured)
		local s = SkyMaskRaster.fillTile(r, tx, tz, fill)
		tiles[tile] = s
		if options.fill == nil and not hasParts then
			emptyTile = s
			local copy = buffer.create(buffer.len(r.codes))
			buffer.copy(copy, 0, r.codes)
			emptyCodes = copy
		end
		if options.encoded ~= nil then
			options.encoded(s, r.codes)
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

function SkyMaskDriver.region(h: Header, dirty: { number }, step: (() -> ())?): { [number]: boolean }
	local out: { [number]: boolean } = {}
	for i, tile in dirty do
		-- a dirty tile is 9 table writes, a cheap item
		if step ~= nil and i % SkyMaskPlan.Stride == 0 then
			step()
		end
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
			step()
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
			step()
			continue
		end
		-- one tile's encode is atomic: its faces sorted and packed (the glass phase is 0.1 s in all in Studio)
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
