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
--   SkyMaskPlan.pack(entries, cap, step?) -> { string }
--       ModuleScript sources, each `return { [index] = "string", ... }`, holding entries in index order and each at
--       most cap characters long; equal entries give equal sources. Raises on an entry that alone passes cap. step(),
--       when given, after each entry (one %q of an entry, a tile's string at most)
--   SkyMaskPlan.headerSource(fields, tileModules?) -> string
--       a ModuleScript source returning the header's fields (SkyMaskGrid.Header's, numbers written to round-trip)
--   SkyMaskPlan.rows(tiles, glass, faces, sum) -> string
--       the mask's snapshot rows, each ending in "\n", as the .sums rows end:
--         Glass count <faces> bytes <glass bytes> checksum <sum>
--         Tiles count <tiles> bytes <tile bytes> checksum <sum>
--       where faces is the glass faces' count (WetGlass.count over the glass strings), a bytes figure is the strings'
--       total length and each checksum is sum (Snapshot.sum) over the lines "<index> <string>\n" in index order
-- The glass rule (brief 66 answer 21.15), which parts the walk flags as glass (WetGlass then decides each face): a part
-- of Material Glass, or one whose Material, Color and Transparency equal a glazing finish's
-- (Kit.SeoulTowers.glazingFinishes). The materials and colours are the caller's values, compared by ==, and read
-- through functions it passes once, so this module calls no Roblox API:
--   SkyMaskPlan.glassMatch(glass, glazing, reads) -> GlassMatch
--       the match set, built once per walk: glass the Glass material, glazing the finishes ({ material, color,
--       transparency }), reads how a part and a colour are read (GlassReads). Each finish's colour is kept as 0 to 255
--       integers and its transparency rounded to float32, as a part stores its Transparency
--   SkyMaskPlan.isGlass(m, part) -> boolean
--       whether part is glass under m: its material is m's glass, or its material, its transparency (as read) and its
--       colour as 0 to 255 integers equal one finish's. It reads the colour only once the material and transparency
--       match, and allocates nothing
-- The stale check (spec section 5): the mask's Header stores a hash over the roots' swap stamps (SwapStamp), the
-- Building's frame and the grid's settings, so "is the mask current?" reads a few attributes and walks nothing:
--   SkyMaskPlan.Rule                      -- the mask's rule version (what blocks, how a cell is sampled, how a part is
--                                            hashed, which parts are glass, which glass faces are wet); a new one makes
--                                            every tile rebuild
--   SkyMaskPlan.Unstamped                 -- the Header's Fingerprint when a root present at build time had no stamp:
--                                            equal to no hash, so that mask always reads stale
--   SkyMaskPlan.Absent                    -- a root's stamp text when it is not in the Workspace
--   SkyMaskPlan.stampOf(stamp) -> string?  a Stamp's text: Absent for a root not in the Workspace, else its stamp
--                                          (nil for a present root with none)
--   SkyMaskPlan.settingsLine(settings) -> string
--       "grid <cell> <tile> <quantum> rule <Rule> encoding <encoding> glass <reach> <windX> <windZ> glazing <finish>,<finish>...\n" from Settings:
--       the grid's cell, tile and quantum (WeatherConfig.Mask), the tile encoder's version (SkyMaskGrid.Encoding, passed
--       in: this module can't require the sky modules in the place) and what the wet glass reads (Kit.Atmosphere.Rain
--       .Drop.reach and Kit.windToward's world X and Z, so the bearing and the frame it turns through) and the glazing's
--       finish names (Kit.SeoulTowers.Glazing, in its order, comma-joined). A stored mask
--       under any other value reads stale and builds whole, as one under another Cell does
--   SkyMaskPlan.gridLine(h) -> string
--       "origin <OriginX> <OriginZ> tiles <TilesX> <TilesZ> base <Base>\n": the Header's fields the walk decides
--       (settingsLine has the rest)
--   SkyMaskPlan.frameLine(frame) -> string     "frame <plateX> <plateY> <siteX> <siteY> <yaw> <y0>\n"
--   SkyMaskPlan.stampText(stamps, frame, settings) -> string?
--       the text the Fingerprint hashes: "<root> <stamp>\n" per stamp in the given order ("<root> <Absent>\n" for a root
--       not in the Workspace), then frameLine(frame) and settings; nil when a present root has no stamp (stale)
--   SkyMaskPlan.isStale(stored, current) -> boolean
--       whether a mask whose Header holds stored is out of date against current (stampText's hash now): true when
--       either is nil, stored is Unstamped or they differ
-- The tile sums (spec section 4), stored beside the tiles so a rebuild repaints only the tiles whose parts changed:
--   SkyMaskPlan.newPrint() -> Print       an empty accumulator, { count = 0, sum = 0 }, owned by its caller
--   SkyMaskPlan.addValue(p, v)            adds a part's hash (an integer from 0 to 2^32 - 1) to p: the sum mod 2^32
--                                         and the count, so the order parts are added in never matters
--   SkyMaskPlan.sumsEntries(settings, byRoot, marks?, step?) -> { [index] = string }
--       the entries pack writes as the Sums<n> modules: [0] = settings (settingsLine then gridLine: stored tiles are
--       reused only under equal settings), then per tile index a line "<root> <count> <sum>\n" for every root with a
--       print there, by root name; with marks, [-1] = a line per root of marks, by root name: "<root> <stamp> <extent>
--       <top>\n", each field "-" for none, the extent its six numbers. Raises on a root name or stamp holding whitespace.
--       step(), when given, after every Stride lines and every Stride entries joined
--   SkyMaskPlan.readSums(entries, step?) -> (string?, { [root] = { [index] = Print } }, { [root] = Mark })
--       sumsEntries read back; the marks empty when the entries hold none (sums written before marks existed), and a
--       mark line that doesn't parse left out (its root then reads as unmarked, so the next build walks every root).
--       step(), when given, after each entry (a tile's few lines)
--   Mark = { stamp, extent, top }: what a build recorded of one root, so the next build can leave it unwalked when its
--       stamp is unchanged: its stamp text (stampOf, nil for none), its extent (the box round its BaseParts outside its
--       skip list, the grid's share; nil for none) and top (its highest blocking part's box top, skip list included;
--       nil for none)
-- The time slices (spec section 6): one clock decides when the build yields, never a count of parts:
--   SkyMaskPlan.Budget                    -- seconds of work in a slice before it yields
--   SkyMaskPlan.BudgetMax                 -- the most a throttled Studio raises the budget to
--   SkyMaskPlan.SlowWait                  -- a yield longer than this reads as a throttled Studio
--   SkyMaskPlan.Cancelled                 -- the error a stopped slicer raises (level 0: the text alone)
--   SkyMaskPlan.Stride                    -- items of a cheap loop (a table read, a compare, a short line: about a µs
--                                            or less each) between two steps; a loop whose items cost more steps after
--                                            every item
--   SkyMaskPlan.Phase                     -- the build's phases, the label a slice ends under: Read (the live mask read
--                                            back), Walk, Fetch, Place (the tile sums), Dirty, Index, Paint, Rays,
--                                            Encode, Glass, Write and Deep (the deep check's comparison)
--   SkyMaskPlan.slicer(clock, wait, stopped, report?) -> Slicer
--       a slicer over the given clock (os.clock in the place) and yield (task.wait); stopped() says the job was
--       cancelled or superseded; report(), when given, runs before each yield (the progress line). It starts in Phase
--       Read (the build and the deep check both start by reading the live mask back). Owned by its caller
--   SkyMaskPlan.step(s)
--       called at every natural step of the work: once the slice has run Budget (or the raised budget), records the
--       slice's length and, when it is the longest yet, its phase, reports, yields, and raises Cancelled when stopped()
--       reads true after the yield. A yield longer than SlowWait doubles the budget up to BudgetMax; a short one puts
--       it back to Budget. So a slice runs at most its budget plus one step
--   SkyMaskPlan.enter(s, phase)
--       a step (so a stretch ends under the phase that ran it), then phase is the label of what runs next
--   SkyMaskPlan.finish(s) -> SliceStats
--       closes the last slice: { maxSlice, maxPhase, peakBudget, yields, waited } (seconds, the longest slice's phase,
--       seconds, count, seconds); a slice's bound is its budget plus one step, so maxSlice is read against peakBudget
-- Mirror of studio/context/SkyMaskPlan.luau in the project folder (ServerStorage.DalbitContext.SkyMaskPlan).
local SkyMaskPlan = {}

export type Box = { minX: number, minY: number, minZ: number, maxX: number, maxY: number, maxZ: number }
export type Grid = { originX: number, originZ: number, tilesX: number, tilesZ: number, base: number }
export type Print = { count: number, sum: number }
export type Sums = { [number]: Print }
export type Stamp = { root: string, present: boolean, stamp: string? }
export type Mark = { stamp: string?, extent: Box?, top: number? }
export type Phase = string
export type Slicer = {
	clock: () -> number,
	wait: () -> (),
	stopped: () -> boolean,
	report: (() -> ())?,
	budget: number, -- seconds this slice may run
	started: number, -- the clock at the slice's start
	phase: Phase, -- what is running now
	maxSlice: number,
	maxPhase: Phase, -- the phase the longest slice ended in
	peakBudget: number, -- the highest budget a slice ran under
	yields: number,
	waited: number, -- seconds spent in yields
}
export type SliceStats = { maxSlice: number, maxPhase: Phase, peakBudget: number, yields: number, waited: number }
export type Settings = {
	cell: number,
	tile: number,
	quantum: number,
	encoding: number,
	reach: number,
	windX: number,
	windZ: number,
	glazing: { string }, -- the finish names the glass rule matches, in the list's order
}
export type Frame = { plateX: number, plateY: number, siteX: number, siteY: number, yaw: number, y0: number }
-- a finish the glass rule matches, as glassMatch takes it: its material, colour and transparency
export type Glazing<M, C> = { material: M, color: C, transparency: number }
-- how the glass rule reads a part P and a colour C: material, transparency and color are the part's, channels a
-- colour's red, green and blue from 0 to 1
export type GlassReads<P, M, C> = {
	material: (P) -> M,
	transparency: (P) -> number,
	color: (P) -> C,
	channels: (C) -> (number, number, number),
}
-- a glazing finish as isGlass compares it: its colour's channels as 0 to 255 integers, its transparency as float32
type Glaze<M> = { material: M, r: number, g: number, b: number, transparency: number }
export type GlassMatch<P, M, C> = { glass: M, glazes: { Glaze<M> }, reads: GlassReads<P, M, C> }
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
local MOD32 = 2 ^ 32
local SETTINGS = 0 -- the sums entries' index holding the settings line (tile indices start at 1)
local MARKS = -1 -- the sums entries' index holding the roots' marks
local NONE = "-" -- a mark's field with no value
-- a colour channel's top as an integer: the 0 to 255 range Color3.fromRGB takes and a part stores, not a tunable
local CHANNEL_TOP = 255
local FLOAT32_BYTES = 4 -- a float32's size, the scratch buffer that rounds a number to one

SkyMaskPlan.Rule = 3
SkyMaskPlan.Unstamped = "unstamped"
SkyMaskPlan.Absent = "absent"
-- the slice budget: 50 ms of work before a slice yields (the user, brief 66 21.43)
SkyMaskPlan.Budget = 0.050
SkyMaskPlan.BudgetMax = 0.050
SkyMaskPlan.SlowWait = 0.050
SkyMaskPlan.Cancelled = "cancelled"
-- a cheap item is a µs or less in Studio (the walk's dearest is about 5 µs a part: 1.8 s over 374,100 parts), so 64 of
-- them are well under a 10th of Budget, and the step's clock read is a small share of their time
SkyMaskPlan.Stride = 64
SkyMaskPlan.Phase = table.freeze({
	Read = "read",
	Walk = "walk",
	Fetch = "fetch",
	Place = "place",
	Dirty = "dirty",
	Index = "index",
	Paint = "paint",
	Rays = "rays",
	Encode = "encode",
	Glass = "glass",
	Write = "write",
	Deep = "deep",
})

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

function SkyMaskPlan.pack(entries: { [number]: string }, cap: number, step: (() -> ())?): { string }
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
	-- the sort is over the entries' indices, one per tile at most (1,295 in the world): a fraction of a ms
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
		if step ~= nil then
			step()
		end
	end
	flush()
	return sources
end

function SkyMaskPlan.headerSource(f: HeaderFields, tileModules: number?): string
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
		.. (if tileModules ~= nil then number("TileModules", tileModules) else "")
		.. number("Base", f.Base)
		.. number("Quantum", f.Quantum)
		.. `\tFingerprint = {string.format("%q", f.Fingerprint)},\n`
		.. CLOSE
end

function SkyMaskPlan.newPrint(): Print
	return { count = 0, sum = 0 }
end

function SkyMaskPlan.addValue(p: Print, v: number)
	p.count += 1
	p.sum = (p.sum + v) % MOD32
end

function SkyMaskPlan.frameLine(f: Frame): string
	return `frame {f.plateX} {f.plateY} {f.siteX} {f.siteY} {f.yaw} {f.y0}\n`
end

function SkyMaskPlan.settingsLine(s: Settings): string
	return `grid {string.format(NUMBER, s.cell)} {s.tile} {string.format(NUMBER, s.quantum)} rule {SkyMaskPlan.Rule} `
		.. `encoding {s.encoding} glass {string.format(NUMBER, s.reach)} {string.format(NUMBER, s.windX)} `
		.. `{string.format(NUMBER, s.windZ)} glazing {table.concat(s.glazing, ",")}\n`
end

function SkyMaskPlan.gridLine(h: HeaderFields): string
	return `origin {string.format(NUMBER, h.OriginX)} {string.format(NUMBER, h.OriginZ)} tiles {h.TilesX} {h.TilesZ} `
		.. `base {string.format(NUMBER, h.Base)}\n`
end

function SkyMaskPlan.stampText(stamps: { Stamp }, frame: Frame, settings: string): string?
	local lines: { string } = {}
	for _, s in stamps do
		if not s.present then
			table.insert(lines, `{s.root} {SkyMaskPlan.Absent}\n`)
		elseif s.stamp == nil then
			return nil
		else
			table.insert(lines, `{s.root} {s.stamp}\n`)
		end
	end
	table.insert(lines, SkyMaskPlan.frameLine(frame))
	table.insert(lines, settings)
	return table.concat(lines)
end

function SkyMaskPlan.stampOf(s: Stamp): string?
	return if s.present then s.stamp else SkyMaskPlan.Absent
end

function SkyMaskPlan.isStale(stored: string?, current: string?): boolean
	return stored == nil or current == nil or stored == SkyMaskPlan.Unstamped or stored ~= current
end

-- the names of a table's keys, sorted (a few roots)
local function sortedNames(t: { [string]: any }): { string }
	local out: { string } = {}
	for name in t do
		table.insert(out, name)
	end
	table.sort(out)
	return out
end

local function hasSpace(text: string): boolean
	return string.find(text, "%s") ~= nil
end

local function number(v: number?): string
	return if v ~= nil then string.format(NUMBER, v) else NONE
end

-- one root's mark line
local function markLine(root: string, m: Mark): string
	if m.stamp ~= nil and hasSpace(m.stamp) then
		error(`{WHO}: the stamp "{m.stamp}" of {root} holds whitespace`, 3)
	end
	local e = m.extent
	local extent = if e ~= nil
		then table.concat(
			{ number(e.minX), number(e.minY), number(e.minZ), number(e.maxX), number(e.maxY), number(e.maxZ) },
			" "
		)
		else NONE
	return `{root} {m.stamp or NONE} {extent} {number(m.top)}\n`
end

-- a mark line read back, nil when it doesn't parse
local function readMark(line: string): (string?, Mark?)
	local words = string.split(line, " ")
	local extent: Box? = nil
	local top = words[4]
	if #words == 9 then
		local v: { number } = {}
		for i = 3, 8 do
			v[i - 2] = tonumber(words[i]) :: number
		end
		extent = table.freeze({ minX = v[1], minY = v[2], minZ = v[3], maxX = v[4], maxY = v[5], maxZ = v[6] })
		top = words[9]
	elseif #words ~= 4 or words[3] ~= NONE then
		return nil, nil
	end
	local stamp = if words[2] ~= NONE then words[2] else nil
	return words[1], table.freeze({ stamp = stamp, extent = extent, top = if top ~= NONE then tonumber(top) else nil })
end

function SkyMaskPlan.sumsEntries(
	settings: string,
	byRoot: { [string]: Sums },
	marks: { [string]: Mark }?,
	step: (() -> ())?
): { [number]: string }
	local lines: { [number]: { string } } = {}
	local made = 0
	local function tick()
		made += 1
		if step ~= nil and made % SkyMaskPlan.Stride == 0 then
			step()
		end
	end
	for _, root in sortedNames(byRoot) do
		if hasSpace(root) then
			error(`{WHO}: the root name "{root}" holds whitespace`, 2)
		end
		for index, p in byRoot[root] do
			local list = lines[index]
			if list == nil then
				list = {}
				lines[index] = list
			end
			table.insert(list, `{root} {p.count} {p.sum}\n`)
			tick()
		end
	end
	local out: { [number]: string } = { [SETTINGS] = settings }
	for index, list in lines do
		out[index] = table.concat(list)
		tick()
	end
	if marks ~= nil then
		local list: { string } = {}
		for _, root in sortedNames(marks) do
			if hasSpace(root) then
				error(`{WHO}: the root name "{root}" holds whitespace`, 2)
			end
			table.insert(list, markLine(root, marks[root]))
		end
		out[MARKS] = table.concat(list)
	end
	return out
end

function SkyMaskPlan.readSums(
	entries: { [number]: string },
	step: (() -> ())?
): (string?, { [string]: Sums }, { [string]: Mark })
	local byRoot: { [string]: Sums } = {}
	local marks: { [string]: Mark } = {}
	for index, text in entries do
		if step ~= nil then
			step()
		end
		if index == SETTINGS then
			continue
		elseif index == MARKS then
			for line in string.gmatch(text, "([^\n]+)\n") do
				local root, mark = readMark(line)
				if root ~= nil and mark ~= nil then
					marks[root] = mark
				end
			end
			continue
		end
		for root, count, sum in string.gmatch(text, "(%S+) (%d+) (%d+)\n") do
			local sums = byRoot[root]
			if sums == nil then
				sums = {}
				byRoot[root] = sums
			end
			sums[index] = { count = tonumber(count) :: number, sum = tonumber(sum) :: number }
		end
	end
	return entries[SETTINGS], byRoot, marks
end

function SkyMaskPlan.slicer(clock: () -> number, wait: () -> (), stopped: () -> boolean, report: (() -> ())?): Slicer
	return {
		clock = clock,
		wait = wait,
		stopped = stopped,
		report = report,
		budget = SkyMaskPlan.Budget,
		started = clock(),
		phase = SkyMaskPlan.Phase.Read,
		maxSlice = 0,
		maxPhase = SkyMaskPlan.Phase.Read,
		peakBudget = SkyMaskPlan.Budget,
		yields = 0,
		waited = 0,
	}
end

-- a slice of length closed: the longest yet keeps its phase
local function closed(s: Slicer, length: number)
	if length > s.maxSlice then
		s.maxSlice = length
		s.maxPhase = s.phase
	end
end

function SkyMaskPlan.step(s: Slicer)
	local now = s.clock()
	local length = now - s.started
	if length < s.budget then
		return
	end
	closed(s, length)
	if s.report ~= nil then
		s.report()
	end
	s.wait()
	local after = s.clock()
	local waited = after - now
	s.waited += waited
	s.yields += 1
	s.budget = if waited > SkyMaskPlan.SlowWait
		then math.min(s.budget * 2, SkyMaskPlan.BudgetMax)
		else SkyMaskPlan.Budget
	s.peakBudget = math.max(s.peakBudget, s.budget)
	if s.stopped() then
		error(SkyMaskPlan.Cancelled, 0)
	end
	s.started = after
end

function SkyMaskPlan.enter(s: Slicer, phase: Phase)
	SkyMaskPlan.step(s)
	s.phase = phase
end

function SkyMaskPlan.finish(s: Slicer): SliceStats
	closed(s, s.clock() - s.started)
	return table.freeze({
		maxSlice = s.maxSlice,
		maxPhase = s.maxPhase,
		peakBudget = s.peakBudget,
		yields = s.yields,
		waited = s.waited,
	})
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

-- a 0 to 1 colour channel as its 0 to 255 integer
local function channel(v: number): number
	return math.round(v * CHANNEL_TOP)
end

function SkyMaskPlan.glassMatch<P, M, C>(glass: M, glazing: { Glazing<M, C> }, reads: GlassReads<P, M, C>): GlassMatch<P, M, C>
	local scratch = buffer.create(FLOAT32_BYTES)
	local glazes: { Glaze<M> } = {}
	for _, f in glazing do
		local r, g, b = reads.channels(f.color)
		buffer.writef32(scratch, 0, f.transparency)
		table.insert(glazes, {
			material = f.material,
			r = channel(r),
			g = channel(g),
			b = channel(b),
			transparency = buffer.readf32(scratch, 0),
		})
	end
	return table.freeze({ glass = glass, glazes = table.freeze(glazes), reads = reads })
end

function SkyMaskPlan.isGlass<P, M, C>(m: GlassMatch<P, M, C>, part: P): boolean
	local reads = m.reads
	local material = reads.material(part)
	if material == m.glass then
		return true
	end
	for _, f in m.glazes do
		if f.material == material and reads.transparency(part) == f.transparency then
			local r, g, b = reads.channels(reads.color(part))
			if channel(r) == f.r and channel(g) == f.g and channel(b) == f.b then
				return true
			end
		end
	end
	return false
end

return table.freeze(SkyMaskPlan)
