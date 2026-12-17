--!strict
-- The sky mask's Edit-time build (brief 66 answers 21.5 and 21.24; docs/detail-notes/66/skymask-algorithm.md):
-- Build5o's kind `skymask`, which reads the live Workspace after every other swap of a turn and makes
-- ReplicatedStorage.DalbitSkyMask, the folder SkyMaskLive and the rain read: the top-surface height field
-- (SkyMaskGrid) and the wet glass (WetGlass). The Roblox side of the build: the mesh rays, the filler choice, the stale
-- checks and the modules. The walk, the roots, the movers, the blocking rule and the fetch are SkyMaskWalk's, the
-- arithmetic SkyMaskRaster's, the driver (records, sums, dirty tiles, which roots changed, the tile rebuild, the glass)
-- SkyMaskDriver's, the slices, stamps, marks and sums' text SkyMaskPlan's.
-- Run only from Build5o or a gate in Edit (execute_luau); nothing requires it at server start.
--   SkyMask.Name                           the folder's name (SkyNames.Inst.DalbitSkyMask)
--   SkyMask.Filler                         the fillers: Raster (the top-down raster with mesh rays) and Rays (one
--                                          ray per cell, the oracle). Build5o's skymask kind builds with Raster; a
--                                          benchmark runs Rays by task.spawn of SkyMask.build(folder, nil,
--                                          SkyMask.Filler.Rays) from a fresh tree, its stats line printed
--   SkyMask.Fetch                          SkyMaskWalk.Fetch: Box (the default, GetPartBoundsInBox per region tile) or
--                                          Walk (each touching root walked whole), so a test place can time both
--   SkyMask.build(folder, job?, filler?, fetch?) -> (Folder, Stats)
--       a new Folder named SkyMask.Name, built outside the DataModel and parented into folder (the caller's unparented
--       job folder) last, holding:
--         Header, a ModuleScript returning Header's fields, its Fingerprint SkyMask.fingerprint() at the start
--         (SkyMaskPlan.Unstamped when a root has no stamp, warned);
--         Tiles<n>, ModuleScripts returning { [index] = encoded tile }, every tile of the grid;
--         Glass<n>, ModuleScripts returning { [index] = encoded faces } (WetGlass.encode), the wet glass by tile;
--         Sums<n>, ModuleScripts returning the tile sums and each root's mark (SkyMaskPlan.sumsEntries), read back by
--         the next build.
--       Each module's Source stays under SOURCE_CAP. The steps (spec "Recommended pipeline"):
--         the live mask read back (its Header, tiles, glass, sums and marks), when it has any;
--         the walk (SkyMaskWalk.world): the roots whose swap stamp moved since the live mask (SkyMaskDriver.changed)
--         and the parts under no root, or every root when the live mask can't be trusted (none, no marks, a root
--         unstamped now or then) or the Rays filler runs; every root after all when the grid it gives differs from
--         the live one. The grid's extent is the union of the roots' extents (each walked root's, the others' stored
--         marks), snapped by SkyMaskPlan.grid to whole tiles of WeatherConfig.Mask's Cell and Tile. Blocking parts
--         outside the roots are painted, counted and warned (no stamp covers them), as are blocking parts outside the
--         Default collision group (rays skip them);
--         the sums (SkyMaskDriver.place over the walked parts, merge with the unwalked roots' stored sums); the dirty
--         tiles against the stored sums, every tile when there are none or the settings differ (SkyMaskPlan
--         settingsLine and gridLine); the unwalked roots' parts over the dirty tiles and their neighbours, fetched by
--         fetch (SkyMaskWalk.fetchBox or fetchRoots) and placed with no sums (SkyMaskDriver.reach); the index;
--         per dirty tile, the filler: Raster paints the tile top down and casts short Include-list rays over its
--         meshes' and unions' own footprints (SkyMaskDriver.rebuild with rayCaster); Rays casts every cell from over
--         the world's top down to Base past invisible and unanchored hits, as the oracle (caster);
--         the glass of the dirty tiles and their neighbours, from the new heights (SkyMaskDriver.glass, no walk);
--         the modules, written into the new Folder.
--       It runs in slices (SkyMaskPlan.slicer on os.clock and task.wait): every loop over parts, tiles, entries or
--       children calls the slicer's step (after each item, or every SkyMaskPlan.Stride cheap ones), so no stretch passes
--       its budget by more than one step, and Studio keeps drawing; the one-call steps left (a GetChildren, a query, a
--       module's Source or require, one tile's encode) are each a few ms at most, commented where they run. Each phase
--       is entered by SkyMaskPlan.enter, so a slice is labelled with the phase it ended in. job, when given, is the
--       Build5o Context: its stopped() ends the build at the next slice (SkyMaskPlan.Cancelled) with nothing
--       written into folder, and its progress(text) gets the phase, the work done of the total and the build's clock
--       at the last slice. Prints SkyMask.statsLine of the result (maxSliceMs and its phase, with the peak budget it ran
--       under: a Studio in the background raises it, SkyMaskPlan.step), and warns on what it counted
--   SkyMask.stamps() -> { SkyMaskPlan.Stamp }
--       each root of SkyMaskWalk.Roots, in order: its name (its path), whether it is in the Workspace and its swap
--       stamp (SwapStamp.read)
--   SkyMask.unstamped() -> { Instance }
--       the roots of SkyMaskWalk.Roots in the Workspace with no swap stamp (SwapStamp.read is nil), in order: what the
--       mask's first turn stamps with SwapStamp.write before its first build (docs/ops/build.md "Rebuild the sky mask
--       last")
--   SkyMask.fingerprint() -> string?
--       SkyMaskGrid.fingerprint of SkyMaskPlan.stampText(stamps(), Kit.Building, the settings line), nil when a
--       present root has no stamp. Five attribute reads: no walk, no yield
--   SkyMask.stale() -> (boolean, string)
--       the instant check: whether the live mask is out of date (SkyMaskPlan.isStale of the live Header's Fingerprint
--       against fingerprint()), and a line naming both and any root with no stamp. What it can't see: an edit that goes
--       through no swap, a swap that forgets its stamp, a union or mesh changed in place with the same frame and size
--       (the deep check reads frames, sizes, kinds and mesh assets, not a union's inner shape), and a section stamped
--       below its root (the Sky Garden under DalbitContext)
--   SkyMask.check(job?) -> (boolean, string)
--       the deep check: the walk again with no raster, its tile sums against the live mask's stored ones under the
--       live Header's grid. Passes when the live mask exists, the world's grid and settings equal the live ones and no
--       tile's sums differ; the text names the stale tiles (index and tile x, z), at most NAMED of them, and its
--       maxSliceMs with the phase it ended in (the comparison is Phase Deep). It yields, so it runs in a thread (a
--       Build5o job or a gate's task.spawn)
--   SkyMask.liveFingerprint() -> string?
--       the live ReplicatedStorage.DalbitSkyMask Header's Fingerprint, read from a clone of the module (require caches
--       a module per instance), or nil when the folder, header inventory or a tile module is missing
--   SkyMask.rows(mask) -> string
--       a mask folder's snapshot rows (SkyMaskPlan.rows over its Tiles<n> and Glass<n> modules, with Snapshot.sum)
--   SkyMask.statsLine(stats) -> string
--       the stats on one line, the longest slice as "maxSliceMs <ms> in <phase>" (the SkyMaskPlan.Phase it ended in)
-- The sky modules (SkyNames, SkyMaskGrid, WetGlass, WeatherConfig) are required from a clone of
-- ReplicatedStorage.DalbitSky made when this module loads, so a fresh Build5o tree reads the modules Rojo last synced
-- (require caches a module per instance for the Edit session); the clone is destroyed once they are loaded, or
-- failed. Kit, Snapshot and SwapStamp come from the DalbitBuild beside this DalbitContext.
-- Mirror of studio/context/SkyMask.luau in the project folder (ServerStorage.DalbitContext.SkyMask).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = script.Parent.Parent.DalbitBuild
local Kit = require(Build.Kit)
local Snapshot = require(Build.Snapshot)
local SwapStamp = require(Build.SwapStamp)
local SkyMaskDriver = require("./SkyMaskDriver")
local SkyMaskPlan = require("./SkyMaskPlan")
local SkyMaskRaster = require("./SkyMaskRaster")
local SkyMaskWalk = require("./SkyMaskWalk")

-- the sky modules' types, from their fixed places (types only, never run)
type SkyNamesApi = typeof(require(ReplicatedStorage.DalbitSky.SkyNames))
type SkyMaskGridApi = typeof(require(ReplicatedStorage.DalbitSky.SkyMaskGrid))
type WetGlassApi = typeof(require(ReplicatedStorage.DalbitSky.WetGlass))
type WeatherConfigApi = typeof(require(ReplicatedStorage.DalbitSky.WeatherConfig))
local Sky = ReplicatedStorage.DalbitSky:Clone()
local loaded, sky = pcall(function()
	return {
		names = require(Sky.SkyNames) :: SkyNamesApi,
		grid = require(Sky.SkyMaskGrid) :: SkyMaskGridApi,
		glass = require(Sky.WetGlass) :: WetGlassApi,
		config = require(Sky.WeatherConfig) :: WeatherConfigApi,
	}
end)
Sky:Destroy()
if not loaded then
	error(`SkyMask: the sky modules failed to load from a clone of ReplicatedStorage.DalbitSky: {sky}`)
end
local SkyNames = sky.names
local SkyMaskGrid = sky.grid
local WetGlass = sky.glass
local Mask = sky.config.Mask
type Header = SkyMaskRaster.Header

local SkyMask = {}

export type Stats = {
	filler: string,
	walkSeconds: number,
	paintSeconds: number,
	raySeconds: number,
	encodeSeconds: number,
	glassSeconds: number,
	writeSeconds: number,
	totalSeconds: number,
	maxSliceMs: number,
	maxSlicePhase: string, -- the SkyMaskPlan.Phase the longest slice ended in
	peakBudgetMs: number,
	yields: number,
	parts: number,
	blocking: number,
	meshes: number, -- blocking meshes, unions and other Ray classes
	rays: number, -- rays cast (the mesh rays, or every cell's for the Rays filler)
	outside: number, -- blocking parts outside the roots
	offGroup: number, -- blocking parts outside the Default collision group
	walked: number, -- roots walked (the changed ones, or every root)
	roots: number,
	fetch: string, -- SkyMaskWalk.Fetch: how the unwalked roots' parts over the dirty region were fetched
	fetched: number, -- parts fetched
	dirty: number,
	tiles: number,
	uniform: number,
	bytes: number,
	plainBytes: number, -- the rebuilt tiles' base64 length with the runs kind only (SkyMaskGrid.sizes' plain)
	deltaBytes: number, -- and with the delta kind allowed, what encodeCodes writes (sizes' delta)
	tileModules: number,
	faces: number,
	glassBytes: number,
	glassModules: number,
	dropped: number,
	capped: number,
}
-- the Build5o Context a job passes (Build5o.Context's shape)
export type Job = { stopped: () -> boolean, progress: (text: string) -> () }

local WHO = "SkyMask"
SkyMask.Name = SkyNames.Inst.DalbitSkyMask
SkyMask.Filler = table.freeze({ Raster = "raster", Rays = "rays" })
SkyMask.Fetch = SkyMaskWalk.Fetch
-- characters in one module's Source: setting Source fails past the limit docs/ops/build.md gives ("Loading scripts
-- into a place without Rojo"), so each module stays at half of it
local SOURCE_CAP = 100000
local ABOVE = 1 -- studs over the world's top the Rays filler's rays start
local RECAST = 0.01 -- studs below a skipped hit the Rays filler's next cast starts, past the skipped part's face
-- casts one cell's ray may take in the Rays filler past invisible and unanchored parts: far more than any stack of
-- zones, seats and triggers in one column; a cell past it reads blocked and is counted (Stats.capped)
local MAX_CASTS = 64
local NAMED = 20 -- stale tiles the deep check names
local IDLE: Job = table.freeze({
	stopped = function(): boolean
		return false
	end,
	progress = function(_text: string) end,
})

local function settingsLine(): string
	local wind: Vector3 = Kit.windToward()
	return SkyMaskPlan.settingsLine({
		cell = Mask.Cell,
		tile = Mask.Tile,
		quantum = Mask.Quantum,
		encoding = SkyMaskGrid.Encoding,
		reach = Kit.Atmosphere.Rain.Drop.reach,
		windX = wind.X,
		windZ = wind.Z,
		glazing = Kit.SeoulTowers.Glazing,
	})
end

function SkyMask.stamps(): { SkyMaskPlan.Stamp }
	local out: { SkyMaskPlan.Stamp } = {}
	for _, r in SkyMaskWalk.Roots do
		local root = SkyMaskWalk.resolve(r.path)
		table.insert(out, {
			root = SkyMaskWalk.pathText(r.path),
			present = root ~= nil,
			stamp = if root ~= nil then SwapStamp.read(root) else nil,
		})
	end
	return out
end

-- the present roots with no stamp, by name
local function missingStamps(stamps: { SkyMaskPlan.Stamp }): { string }
	local out: { string } = {}
	for _, s in stamps do
		if s.present and s.stamp == nil then
			table.insert(out, s.root)
		end
	end
	return out
end

function SkyMask.unstamped(): { Instance }
	local out: { Instance } = {}
	for _, r in SkyMaskWalk.Roots do
		local root = SkyMaskWalk.resolve(r.path)
		if root ~= nil and SwapStamp.read(root) == nil then
			table.insert(out, root)
		end
	end
	return out
end

function SkyMask.fingerprint(): string?
	local text = SkyMaskPlan.stampText(SkyMask.stamps(), Kit.Building, settingsLine())
	return if text ~= nil then SkyMaskGrid.fingerprint(text) else nil
end

-- A ModuleScript's table, from a clone (require caches a module per instance), or nil with why
local function load(module: Instance): (any, string?)
	if not module:IsA("ModuleScript") then
		return nil, `{module:GetFullName()} is not a ModuleScript`
	end
	local ok, t = pcall(require, module:Clone())
	if not ok or type(t) ~= "table" then
		return nil, `{module:GetFullName()} doesn't load as a table: {t}`
	end
	return t, nil
end

function SkyMask.liveFingerprint(): string?
	local live = ReplicatedStorage:FindFirstChild(SkyMask.Name)
	local header = if live ~= nil then live:FindFirstChild(SkyNames.Inst.Header) else nil
	if header == nil then
		return nil
	end
	local t = load(header)
	if t == nil or live == nil or type(t.Fingerprint) ~= "string" or type(t.TileModules) ~= "number" then
		return nil
	end
	local count = t.TileModules
	if count < 1 or count % 1 ~= 0 or count > #live:GetChildren() then
		return nil
	end
	for i = 1, count do
		local page = live:FindFirstChild(SkyNames.Inst.Tiles .. i)
		if page == nil or not page:IsA("ModuleScript") then
			return nil
		end
	end
	return t.Fingerprint
end

function SkyMask.stale(): (boolean, string)
	local stamps = SkyMask.stamps()
	local live = SkyMask.liveFingerprint()
	local now = SkyMask.fingerprint()
	local missing = missingStamps(stamps)
	local line = `live {if live ~= nil then live else "missing"} world {if now ~= nil then now else "unstamped"}`
	if #missing > 0 then
		line ..= `; no stamp on {table.concat(missing, ", ")}`
	end
	return SkyMaskPlan.isStale(live, now), line
end

-- the merged entries of every module of mask whose name is prefix then digits, stepping after each module
local function entries(mask: Instance, prefix: string, step: (() -> ())?): { [number]: string }
	local pattern = `^{prefix}%d+$`
	local out: { [number]: string } = {}
	for _, child in mask:GetChildren() do
		if string.match(child.Name, pattern) == nil then
			continue
		end
		local t, why = load(child)
		assert(t ~= nil, `{WHO}: {why}`)
		for index, s in t do
			assert(type(index) == "number" and type(s) == "string", `{WHO}: {child:GetFullName()} has a bad entry`)
			assert(out[index] == nil, "duplicate mask entry " .. index)
			out[index] = s
		end
		if step ~= nil then
			step()
		end
	end
	return out
end

-- The live mask, read back for a rebuild or the deep check
type Live = {
	header: Header,
	tiles: { [number]: string },
	glass: { [number]: string },
	settings: string?,
	sums: { [string]: SkyMaskPlan.Sums },
	marks: { [string]: SkyMaskPlan.Mark },
}

-- one engine call per module (stepped after each): a Clone and a require compiling a Source of up to SOURCE_CAP
-- characters, estimated at a few ms (Luau compiles tens of MB a second)
local function readLive(step: () -> (), stopped: () -> boolean): (Live?, string?)
	local live = ReplicatedStorage:FindFirstChild(SkyMask.Name)
	if live == nil then
		return nil, "no live mask"
	end
	local ok, res = pcall(function(): Live
		local headerModule = live:FindFirstChild(SkyNames.Inst.Header)
		assert(headerModule ~= nil, `{WHO}: the live mask has no {SkyNames.Inst.Header}`)
		local t, why = load(headerModule)
		assert(t ~= nil, `{WHO}: {why}`)
		local h = SkyMaskGrid.header(
			t.OriginX,
			t.OriginZ,
			t.Cell,
			t.Tile,
			t.TilesX,
			t.TilesZ,
			t.Base,
			t.Quantum,
			t.Fingerprint
		)
		local tiles = entries(live, SkyNames.Inst.Tiles, step)
		assert(SkyMaskGrid.complete(h, tiles), "SkyMask: incomplete live tile coverage")
		local settings, sums, marks = SkyMaskPlan.readSums(entries(live, SkyNames.Inst.Sums, step), step)
		return {
			header = h,
			tiles = tiles,
			glass = entries(live, SkyNames.Inst.Glass, step),
			settings = settings,
			sums = sums,
			marks = marks,
		}
	end)
	if not ok then
		if stopped() then
			error(SkyMaskPlan.Cancelled, 0) -- the cancel landed in a step inside the pcall
		end
		warn(`{WHO}: the live mask doesn't read back ({res}), so every tile builds`)
		return nil, tostring(res)
	end
	return res, nil
end

-- the Rays filler's heightAt: the highest blocking surface's Y over (x, z), counting capped cells in counter
local function caster(
	top: number,
	base: number,
	out: { Instance },
	counter: { capped: number, rays: number }
): (number, number) -> number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = out
	params.IgnoreWater = true
	return function(x: number, z: number): number?
		local y = top
		local last: number? = nil
		-- one cell's casts run between two steps: MAX_CASTS at most, each a short engine call (estimated tens of µs),
		-- so a ms or two in the worst column
		for _ = 1, MAX_CASTS do
			counter.rays += 1
			local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, base - y, 0), params)
			if hit == nil then
				return nil
			end
			local part = hit.Instance
			-- a hit at the ray's end can read a hair below Base in floating point
			local at = math.max(hit.Position.Y, base)
			if part.Transparency < 1 and part.Anchored then
				return at
			end
			last = at
			y = hit.Position.Y - RECAST
			if y <= base then
				return nil
			end
		end
		counter.capped += 1
		return last
	end
end

-- the wet glass's level ray (WetGlass.Exposure.clearTo): the distance along the level unit (nx, nz) from (x, y, z) to
-- the first part that blocks rain (the walk's rule: anchored, below Transparency 1; the engine passes CanQuery off),
-- recasting past the others and the movers excluded, as the Rays filler does; nil when none is within reach. A ray
-- past MAX_CASTS hits reads blocked at its last hit, counted in counter
local function levelRay(
	out: { Instance },
	counter: { capped: number }
): (x: number, y: number, z: number, nx: number, nz: number, reach: number) -> number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = out
	params.IgnoreWater = true
	return function(x: number, y: number, z: number, nx: number, nz: number, reach: number): number?
		local origin, along = Vector3.new(x, y, z), Vector3.new(nx, 0, nz)
		local gone = 0 -- studs along the ray where this cast starts
		for _ = 1, MAX_CASTS do
			local hit = workspace:Raycast(origin + along * gone, along * (reach - gone), params)
			if hit == nil then
				return nil
			end
			local at = gone + hit.Distance
			if hit.Instance.Transparency < 1 and hit.Instance.Anchored then
				return at
			end
			gone = at + RECAST
			if gone >= reach then
				return nil
			end
		end
		counter.capped += 1
		return gone - RECAST
	end
end

-- the Raster filler's mesh rays: per tile, an Include list of the tile's Ray parts, then one short ray per cell
local function rayCaster(): (handles: { Instance }) -> (number, number, number, number) -> number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.IgnoreWater = true
	return function(handles: { Instance })
		-- one engine call per tile copying the tile's Ray parts (a few hundred at most, estimated well under a ms)
		params.FilterDescendantsInstances = handles
		return function(x: number, z: number, fromY: number, toY: number): number?
			local hit = workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, toY - fromY, 0), params)
			return if hit ~= nil then hit.Position.Y else nil
		end
	end
end

local function module(name: string, source: string, parent: Instance)
	local m = Instance.new("ModuleScript")
	m.Name = name
	-- one engine call, atomic: a string of up to SOURCE_CAP characters copied into a script outside the DataModel,
	-- estimated well under a ms
	m.Source = source
	m.Parent = parent
end

-- packed modules prefix1, prefix2, ... into parent, stepping after each entry packed and each module; returns how many
local function modules(prefix: string, t: { [number]: string }, parent: Instance, step: () -> ()): number
	local sources = SkyMaskPlan.pack(t, SOURCE_CAP, step)
	for i, source in sources do
		module(prefix .. i, source, parent)
		step()
	end
	return #sources
end

-- the stats line's counts over the tiles and the glass
type Summary = { tiles: number, uniform: number, bytes: number, faces: number, glassBytes: number }

-- the rebuilt tiles' sizes (SkyMaskGrid.sizes: two encodes of the codes, under a ms), summed as each tile is encoded;
-- equal strings (the uniform tiles) are sized once
type Sizes = { plain: number, delta: number, byString: { [string]: { plain: number, delta: number } } }

local function addSizes(h: Header, into: Sizes, s: string, codes: buffer)
	local sizes = into.byString[s]
	if sizes == nil then
		sizes = SkyMaskGrid.sizes(h, codes)
		into.byString[s] = sizes
	end
	into.plain += sizes.plain
	into.delta += sizes.delta
end

-- a step after each tile and each glass bucket (SkyMaskGrid.stats reads a tile's first base64 group alone)
local function summary(tiles: { [number]: string }, glass: { [number]: string }, step: () -> ()): Summary
	local out: Summary = { tiles = 0, uniform = 0, bytes = 0, faces = 0, glassBytes = 0 }
	for index, s in tiles do
		local one = SkyMaskGrid.stats({ [index] = s })
		out.tiles += one.tiles
		out.uniform += one.uniform
		out.bytes += one.bytes
		step()
	end
	for _, bucket in glass do
		out.faces += WetGlass.count(bucket)
		out.glassBytes += #bucket
		step()
	end
	return out
end

function SkyMask.statsLine(s: Stats): string
	return string.format(
		"%s (%s): walk %.1f s (%d parts, %d blocking, %d meshes and unions, %d outside the roots, %d off the "
			.. "Default group; roots walked %d of %d, fetched %d (%s)), paint %.1f s, rays %.1f s (%d rays), encode %.1f s, glass %.1f s, write %.1f s, "
			.. "total %.1f s; maxSliceMs %.1f in %s (budget peak %.0f ms), yields %d; tiles %d dirty of %d (uniform %d) %d bytes in %d modules; "
			.. "rebuilt tiles plain %d delta %d; "
			.. "glass faces %d (%d outside the grid) %d bytes in %d modules; capped cells %d",
		WHO,
		s.filler,
		s.walkSeconds,
		s.parts,
		s.blocking,
		s.meshes,
		s.outside,
		s.offGroup,
		s.walked,
		s.roots,
		s.fetched,
		s.fetch,
		s.paintSeconds,
		s.raySeconds,
		s.rays,
		s.encodeSeconds,
		s.glassSeconds,
		s.writeSeconds,
		s.totalSeconds,
		s.maxSliceMs,
		s.maxSlicePhase,
		s.peakBudgetMs,
		s.yields,
		s.dirty,
		s.tiles,
		s.uniform,
		s.bytes,
		s.tileModules,
		s.plainBytes,
		s.deltaBytes,
		s.faces,
		s.dropped,
		s.glassBytes,
		s.glassModules,
		s.capped
	)
end

-- the progress line's counts; its phase is the slicer's
type Progress = { slicer: SkyMaskPlan.Slicer, done: number, total: number }

-- phase starts (SkyMaskPlan.enter: a step, then the slicer's label), with total items to do
local function enter(progress: Progress, phase: SkyMaskPlan.Phase, total: number?)
	SkyMaskPlan.enter(progress.slicer, phase)
	progress.done, progress.total = 0, total or 0
end
type Walk = SkyMaskWalk.Walk
type Mark = SkyMaskPlan.Mark

-- the world's Header over extent (the roots' extents' union), its Fingerprint fingerprint
local function headerOver(extent: SkyMaskPlan.Box?, fingerprint: string): Header
	assert(extent ~= nil, `{WHO}: none of the roots is in the Workspace`)
	local g = SkyMaskPlan.grid(extent, Mask.Cell, Mask.Tile, Mask.Quantum)
	return SkyMaskGrid.header(
		g.originX,
		g.originZ,
		Mask.Cell,
		Mask.Tile,
		g.tilesX,
		g.tilesZ,
		g.base,
		Mask.Quantum,
		fingerprint
	)
end

-- every root's mark by name: from the walk for the walked roots (all of them when nothing is stored), else stored
local function marksOf(
	w: Walk,
	stamps: { SkyMaskPlan.Stamp },
	walked: { [number]: boolean },
	stored: { [string]: Mark }?
): { [string]: Mark }
	local out: { [string]: Mark } = {}
	for i, s in stamps do
		out[s.root] = if walked[i] or stored == nil
			then SkyMaskWalk.mark(w, i, SkyMaskPlan.stampOf(s))
			else stored[s.root]
	end
	return out
end

local function seenInto(progress: Progress): (number) -> ()
	return function(seen: number)
		progress.done = seen
	end
end

-- The deep check's full walk: the world's header, and the sums over grid (the live one)
local function scan(
	step: () -> (),
	progress: Progress,
	grid: Header
): { walk: Walk, header: Header, sums: { [string]: SkyMaskPlan.Sums } }
	enter(progress, SkyMaskPlan.Phase.Walk)
	local w = SkyMaskWalk.new(SkyMaskGrid.hash)
	SkyMaskWalk.world(w, nil, step, seenInto(progress))
	local world = headerOver(SkyMaskDriver.extent(marksOf(w, SkyMask.stamps(), {}, nil)), grid.Fingerprint)
	enter(progress, SkyMaskPlan.Phase.Place, SkyMaskDriver.count(w.store))
	local sums = SkyMaskDriver.place(SkyMaskRaster.new(SkyMaskGrid, grid), w.store, SkyMaskWalk.names(), step)
	return { walk = w, header = world, sums = sums }
end

-- The build's walk (SkyMaskDriver's "changed-roots walk"): the roots whose stamp moved and the parts under no root, or
-- every root when live can't be trusted or the grid moved; the unwalked roots' parts over the dirty region are then
-- fetched (fetch, a SkyMaskWalk.Fetch)
type Scanned = {
	walk: Walk,
	header: Header,
	raster: SkyMaskRaster.Raster,
	sums: { [string]: SkyMaskPlan.Sums },
	marks: { [string]: Mark },
	settings: string,
	reuse: boolean,
	dirty: { number },
	region: { [number]: boolean },
	walked: number,
}

-- the unwalked roots' parts over region into w's store, placed with no sums (SkyMaskDriver.reach)
local function fetchInto(
	s: Scanned,
	stamps: { SkyMaskPlan.Stamp },
	walked: { [number]: boolean },
	stored: { [string]: SkyMaskPlan.Sums },
	byName: { [string]: boolean },
	fetch: string,
	step: () -> (),
	progress: Progress
)
	local w, names = s.walk, SkyMaskWalk.names()
	enter(progress, SkyMaskPlan.Phase.Fetch)
	local first = SkyMaskDriver.count(w.store) + 1
	if fetch == SkyMaskWalk.Fetch.Walk then
		local touching: { number } = {}
		for _, name in SkyMaskDriver.touching(stored, s.region, byName, step) do
			table.insert(touching, table.find(names, name) :: number)
		end
		SkyMaskWalk.fetchRoots(w, touching, step, seenInto(progress))
	else
		local top = -math.huge -- the highest unwalked part, the query boxes' top
		for i, st in stamps do
			if not walked[i] then
				top = math.max(top, s.marks[st.root].top or top)
			end
		end
		if top > -math.huge then
			SkyMaskWalk.fetchBox(w, s.header, s.region, walked, top, step)
		end
	end
	SkyMaskDriver.reach(s.raster, w.store, first, step)
end

local function walkChanged(
	live: Live?,
	walkAll: boolean,
	stamps: { SkyMaskPlan.Stamp },
	fingerprint: string,
	fetch: string,
	step: () -> (),
	progress: Progress
): Scanned
	local w = SkyMaskWalk.new(SkyMaskGrid.hash)
	local toWalk = SkyMaskDriver.changed(stamps, if live ~= nil and not walkAll then live.marks else nil)
	local walked: { [number]: boolean } = {}
	local rest: { number } = {}
	for i, s in stamps do
		walked[i] = toWalk == nil or toWalk[s.root] == true
		if not walked[i] then
			table.insert(rest, i)
		end
	end
	enter(progress, SkyMaskPlan.Phase.Walk)
	SkyMaskWalk.world(w, walked, step, seenInto(progress))
	local marks = marksOf(w, stamps, walked, if live ~= nil then live.marks else nil)
	local h = headerOver(SkyMaskDriver.extent(marks), fingerprint)
	local settings = settingsLine() .. SkyMaskPlan.gridLine(h)
	if #rest > 0 and (live == nil or live.settings ~= settings) then
		SkyMaskWalk.roots(w, rest, step, seenInto(progress)) -- the grid moved: every root, every tile
		for _, i in rest do
			walked[i] = true
		end
		rest = {}
		marks = marksOf(w, stamps, walked, nil)
		h = headerOver(SkyMaskDriver.extent(marks), fingerprint)
		settings = settingsLine() .. SkyMaskPlan.gridLine(h)
	end
	local reuse = live ~= nil and live.settings == settings
	local r = SkyMaskRaster.new(SkyMaskGrid, h)
	enter(progress, SkyMaskPlan.Phase.Place, SkyMaskDriver.count(w.store))
	local fresh = SkyMaskDriver.place(r, w.store, SkyMaskWalk.names(), step)
	local byName: { [string]: boolean } = { [SkyMaskWalk.Outside] = true }
	for i, s in stamps do
		byName[s.root] = walked[i]
	end
	local stored = if reuse and live ~= nil then live.sums else nil
	local sums = SkyMaskDriver.merge(fresh, stored or {}, byName)
	enter(progress, SkyMaskPlan.Phase.Dirty)
	local dirty = SkyMaskDriver.dirty(h, stored, sums, step)
	local out: Scanned = {
		walk = w,
		header = h,
		raster = r,
		sums = sums,
		marks = marks,
		settings = settings,
		reuse = reuse,
		dirty = dirty,
		region = SkyMaskDriver.region(h, dirty, step),
		walked = #stamps - #rest,
	}
	if #rest > 0 and stored ~= nil then
		fetchInto(out, stamps, walked, stored, byName, fetch, step, progress)
	end
	return out
end

-- a slicer over os.clock and task.wait for job, in a Progress whose line it reports before each yield
local function progressFor(job: Job, t0: number): Progress
	local progress: Progress
	progress = {
		slicer = SkyMaskPlan.slicer(os.clock, task.wait, job.stopped, function()
			local p = progress
			job.progress(string.format("%s %d of %d, at %.1f s", p.slicer.phase, p.done, p.total, os.clock() - t0))
		end),
		done = 0,
		total = 0,
	}
	return progress
end

local function warnCounts(w: Walk, stamps: { SkyMaskPlan.Stamp })
	local missing = missingStamps(stamps)
	if #missing > 0 then
		warn(`{WHO}: no swap stamp on {table.concat(missing, ", ")}, so the mask reads stale until they have one`)
	end
	if w.outside > 0 then
		warn(`{WHO}: {w.outside} blocking parts are outside the roots: painted, but no swap stamp covers them`)
	end
	if w.offGroup > 0 then
		warn(
			`{WHO}: {w.offGroup} blocking parts are outside the {SkyMaskWalk.DefaultGroup} collision group, which rays skip`
		)
	end
end

function SkyMask.build(folder: Instance, job: Job?, filler: string?, fetch: string?): (Folder, Stats)
	local context = job or IDLE
	local useRays = filler == SkyMask.Filler.Rays
	local fetchBy = fetch or SkyMaskWalk.Fetch.Box
	local t0 = os.clock()
	local progress = progressFor(context, t0)
	local slicer = progress.slicer
	local function step()
		SkyMaskPlan.step(slicer)
	end
	local function busy(): number
		return os.clock() - slicer.waited
	end
	local stamps = SkyMask.stamps()
	local fingerprint = SkyMask.fingerprint() or SkyMaskPlan.Unstamped
	local live, why = readLive(step, context.stopped)
	local b0 = busy()
	-- the Rays filler is the oracle: it walks every root
	local s = walkChanged(live, useRays, stamps, fingerprint, fetchBy, step, progress)
	local h, r, w, dirty, reuse = s.header, s.raster, s.walk, s.dirty, s.reuse
	local walkSeconds = busy() - b0
	warnCounts(w, stamps)
	if live ~= nil and not reuse then
		print(`{WHO}: the live mask's settings differ, so every tile rebuilds`)
	elseif live == nil then
		print(`{WHO}: {why}, so every tile builds`)
	end
	enter(progress, SkyMaskPlan.Phase.Index, SkyMaskDriver.count(w.store))
	local index = SkyMaskDriver.index(h, w.store, step)
	enter(progress, if useRays then SkyMaskPlan.Phase.Rays else SkyMaskPlan.Phase.Paint, #dirty)
	local counter = { capped = 0, rays = 0 }
	local sized: Sizes = { plain = 0, delta = 0, byString = {} }
	local cast = if useRays then caster(w.top + ABOVE, h.Base, SkyMaskWalk.movers(), counter) else nil
	local tiles, rebuilt =
		SkyMaskDriver.rebuild(r, w.store, index, dirty, if reuse and live ~= nil then live.tiles else {}, {
			step = step,
			clock = busy,
			rays = rayCaster(),
			fill = if cast ~= nil
				then SkyMaskRaster.rayFiller(function(x: number, z: number): number?
					local y = cast(x, z)
					step()
					return y
				end)
				else nil,
			tileDone = function(filled: number)
				progress.done = filled
			end,
			encoded = function(tile: string, codes: buffer)
				addSizes(h, sized, tile, codes)
			end,
			phase = function(phase: SkyMaskPlan.Phase)
				SkyMaskPlan.enter(slicer, phase)
			end,
		})
	if counter.capped > 0 then
		warn(`{WHO}: {counter.capped} cells passed {MAX_CASTS} casts and read blocked at their last hit`)
	end
	enter(progress, SkyMaskPlan.Phase.Glass)
	local g0 = busy()
	local m = SkyMaskGrid.new(h, tiles)
	-- the glass reads open sky up to reach out from each pane, inside one tile (Kit's reach notes it), so the glass
	-- region (the dirty tiles and their neighbours) holds every cell a pane in it reads
	local wind: Vector3 = Kit.windToward()
	local level = { capped = 0 }
	local exposure = {
		wind = { x = wind.X, z = wind.Z },
		reach = Kit.Atmosphere.Rain.Drop.reach,
		step = h.Cell,
		-- a few casts (MAX_CASTS at most, each well under a ms) at most once a face, inside the pane's step
		clearTo = levelRay(SkyMaskWalk.movers(), level),
	}
	local glass, glassStats =
		SkyMaskDriver.glass(h, w.store, s.region, if reuse and live ~= nil then live.glass else {}, {
			facesOf = function(
				components: { number },
				size: { x: number, y: number, z: number },
				heightAt: (number, number) -> number?
			)
				return WetGlass.facesOf(components, size, heightAt, exposure)
			end,
			encode = WetGlass.encode,
			heightAt = function(x: number, z: number): number?
				return SkyMaskGrid.height(m, x, z)
			end,
			centre = function(face): (number, number)
				return face.center.x, face.center.z
			end,
		}, step)
	if level.capped > 0 then
		warn(`{WHO}: {level.capped} wet glass level rays passed {MAX_CASTS} casts and read blocked at their last hit`)
	end
	local w0 = busy()
	enter(progress, SkyMaskPlan.Phase.Write)
	local mask = Instance.new("Folder")
	mask.Name = SkyMask.Name
	assert(SkyMaskGrid.complete(h, tiles), "SkyMask: incomplete rebuilt tile coverage")
	local tileModules = modules(SkyNames.Inst.Tiles, tiles, mask, step)
	module(SkyNames.Inst.Header, SkyMaskPlan.headerSource(h, tileModules), mask)
	local glassModules = modules(SkyNames.Inst.Glass, glass, mask, step)
	modules(SkyNames.Inst.Sums, SkyMaskPlan.sumsEntries(s.settings, s.sums, s.marks, step), mask, step)
	local counts = summary(tiles, glass, step)
	local sliced = SkyMaskPlan.finish(slicer)
	local stats: Stats = table.freeze({
		filler = if useRays then SkyMask.Filler.Rays else SkyMask.Filler.Raster,
		walkSeconds = walkSeconds,
		paintSeconds = rebuilt.paintSeconds,
		raySeconds = rebuilt.raySeconds,
		encodeSeconds = rebuilt.encodeSeconds,
		glassSeconds = w0 - g0,
		writeSeconds = busy() - w0,
		totalSeconds = os.clock() - t0,
		maxSliceMs = sliced.maxSlice * 1000,
		maxSlicePhase = sliced.maxPhase,
		peakBudgetMs = sliced.peakBudget * 1000,
		yields = sliced.yields,
		parts = w.parts,
		blocking = SkyMaskDriver.count(w.store),
		meshes = w.meshes,
		rays = if useRays then counter.rays else rebuilt.rays,
		outside = w.outside,
		offGroup = w.offGroup,
		walked = s.walked,
		roots = #stamps,
		fetch = fetchBy,
		fetched = w.fetched,
		dirty = #dirty,
		tiles = counts.tiles,
		uniform = counts.uniform,
		bytes = counts.bytes,
		plainBytes = sized.plain,
		deltaBytes = sized.delta,
		tileModules = tileModules,
		faces = counts.faces,
		glassBytes = counts.glassBytes,
		glassModules = glassModules,
		dropped = glassStats.dropped,
		capped = counter.capped,
	})
	mask.Parent = folder
	context.progress("done")
	print(SkyMask.statsLine(stats))
	return mask, stats
end

function SkyMask.check(job: Job?): (boolean, string)
	local context = job or IDLE
	local t0 = os.clock()
	local progress = progressFor(context, t0)
	local slicer = progress.slicer
	local function step()
		SkyMaskPlan.step(slicer)
	end
	local live, why = readLive(step, context.stopped)
	if live == nil then
		return false, `deep check: {why}`
	end
	local s = scan(step, progress, live.header)
	local settings = settingsLine() .. SkyMaskPlan.gridLine(s.header)
	if live.settings ~= settings then
		return false,
			`deep check: the world's grid and settings differ from the live mask's: world {settings}live {live.settings}`
	end
	enter(progress, SkyMaskPlan.Phase.Deep)
	local stale = SkyMaskDriver.dirty(live.header, live.sums, s.sums, step)
	local sliced = SkyMaskPlan.finish(slicer)
	local named: { string } = {}
	for i = 1, math.min(#stale, NAMED) do
		local index = stale[i]
		local tx, tz = (index - 1) % live.header.TilesX, (index - 1) // live.header.TilesX
		table.insert(named, `{index} ({tx}, {tz})`)
	end
	local line = string.format(
		"deep check: %d parts in %.1f s, maxSliceMs %.1f in %s (budget peak %.0f ms), yields %d; %d stale tiles%s%s",
		s.walk.parts,
		os.clock() - t0,
		sliced.maxSlice * 1000,
		sliced.maxPhase,
		sliced.peakBudget * 1000,
		sliced.yields,
		#stale,
		if #named > 0 then ": " else "",
		table.concat(named, ", ")
	)
	return #stale == 0, line
end

function SkyMask.rows(mask: Instance): string
	local glass = entries(mask, SkyNames.Inst.Glass)
	local faces = 0
	for _, s in glass do
		faces += WetGlass.count(s)
	end
	return SkyMaskPlan.rows(entries(mask, SkyNames.Inst.Tiles), glass, faces, Snapshot.sum)
end

return table.freeze(SkyMask)
