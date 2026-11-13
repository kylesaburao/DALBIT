--!strict
-- The sky mask's Edit-time build (brief 66 answers 21.5 and 21.24; docs/detail-notes/66/skymask-algorithm.md):
-- Build5o's kind `skymask`, which reads the live Workspace after every other swap of a turn and makes
-- ReplicatedStorage.DalbitSkyMask, the folder SkyMaskLive and the rain read: the top-surface height field
-- (SkyMaskGrid) and the wet glass (WetGlass). The Roblox side of the build: the walk, the blocking rule, the mesh rays,
-- the filler choice, the stale checks and the modules. The arithmetic is SkyMaskRaster's, the driver (records, sums,
-- dirty tiles, the tile rebuild, the glass) SkyMaskDriver's, the slices, stamps and sums' text SkyMaskPlan's.
-- Run only from Build5o or a gate in Edit (execute_luau); nothing requires it at server start.
--   SkyMask.Name                           the folder's name (SkyNames.Inst.DalbitSkyMask)
--   SkyMask.Filler                         the fillers: Raster (the top-down raster with mesh rays) and Rays (one
--                                          ray per cell, the oracle). Build5o's skymask kind builds with Raster; a
--                                          benchmark runs Rays by task.spawn of SkyMask.build(folder, nil,
--                                          SkyMask.Filler.Rays) from a fresh tree, its stats line printed
--   SkyMask.build(folder, job?, filler?) -> (Folder, Stats)
--       a new Folder named SkyMask.Name, built outside the DataModel and parented into folder (the caller's unparented
--       job folder) last, holding:
--         Header, a ModuleScript returning Header's fields, its Fingerprint SkyMask.fingerprint() at the start
--         (SkyMaskPlan.Unstamped when a root has no stamp, warned);
--         Tiles<n>, ModuleScripts returning { [index] = encoded tile }, every tile of the grid;
--         Glass<n>, ModuleScripts returning { [index] = encoded faces } (WetGlass.encode), the wet glass by tile;
--         Sums<n>, ModuleScripts returning the tile sums (SkyMaskPlan.sumsEntries), read back by the next build.
--       Each module's Source stays under SOURCE_CAP. The steps (spec "Recommended pipeline"):
--         the live mask read back (its Header, tiles, glass and sums), when it has any;
--         the walk: every child of the Workspace by a GetChildren stack (never GetDescendants), less Terrain, the
--         movers (MOVERS: the air taxis, the district's traffic, the lift cars, every NPC body folder) and the
--         players' characters, which are pruned whole. A BasePart blocks rain when it is Anchored, CanQuery and below
--         Transparency 1 (today's ray rule); each blocking part is recorded (SkyMaskDriver.add) with its kind (its
--         class and Shape), its root (one of ROOTS, or Outside), its glass flag (Material Glass, under a root and not
--         in its skip list) and, for a mesh, union or other Ray class, a salt over its class, MeshId and
--         CollisionFidelity, so its tiles' sums change with its asset. The grid's extent is the union of every
--         BasePart's box under ROOTS (their skip lists and the movers left out), snapped by SkyMaskPlan.grid to whole
--         tiles of WeatherConfig.Mask's Cell and Tile. Blocking parts outside the roots are painted, counted and
--         warned (no stamp covers them), as are blocking parts outside the Default collision group (rays skip them);
--         the sums and the index (SkyMaskDriver.place, index); the dirty tiles against the stored sums, every tile
--         when there are none or the settings differ (SkyMaskPlan.settingsLine and gridLine);
--         per dirty tile, the filler: Raster paints the tile top down and casts short Include-list rays over its
--         meshes' and unions' own footprints (SkyMaskDriver.rebuild with rayCaster); Rays casts every cell from over
--         the world's top down to Base past invisible and unanchored hits, as the oracle (caster);
--         the glass of the dirty tiles and their neighbours, from the new heights (SkyMaskDriver.glass, no walk);
--         the modules, written into the new Folder.
--       It runs in slices (SkyMaskPlan.slicer on os.clock and task.wait): every step of every loop calls the slicer's
--       step, so no stretch passes its budget by more than one step, and Studio keeps drawing. job, when given, is the
--       Build5o Context: its stopped() ends the build at the next slice (SkyMaskPlan.Cancelled) with nothing
--       written into folder, and its progress(text) gets the phase, the work done of the total and the build's clock
--       at the last slice. Prints SkyMask.statsLine of the result (maxSliceMs with the peak budget it ran under: a
--       Studio in the background raises it, SkyMaskPlan.step), and warns on what it counted
--   SkyMask.stamps() -> { SkyMaskPlan.Stamp }
--       each root of ROOTS, in order: its name (its path), whether it is in the Workspace and its swap stamp
--       (SwapStamp.read)
--   SkyMask.unstamped() -> { Instance }
--       the roots of ROOTS in the Workspace with no swap stamp (SwapStamp.read is nil), in order: what the mask's first
--       turn stamps with SwapStamp.write before its first build (docs/ops/build.md "Rebuild the sky mask last")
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
--       tile's sums differ; the text names the stale tiles (index and tile x, z), at most NAMED of them. It yields, so
--       it runs in a thread (a Build5o job or a gate's task.spawn)
--   SkyMask.liveFingerprint() -> string?
--       the live ReplicatedStorage.DalbitSkyMask Header's Fingerprint, read from a clone of the module (require caches
--       a module per instance), or nil when the folder or a readable Header is missing
--   SkyMask.rows(mask) -> string
--       a mask folder's snapshot rows (SkyMaskPlan.rows over its Tiles<n> and Glass<n> modules, with Snapshot.sum)
--   SkyMask.statsLine(stats) -> string     the stats on one line
-- The sky modules (SkyNames, SkyMaskGrid, WetGlass, WeatherConfig) are required from a clone of
-- ReplicatedStorage.DalbitSky made when this module loads, so a fresh Build5o tree reads the modules Rojo last synced
-- (require caches a module per instance for the Edit session); the clone is destroyed once they are loaded, or
-- failed. Kit, PlaceNames, Snapshot and SwapStamp come from the DalbitBuild beside this DalbitContext.
-- Mirror of studio/context/SkyMask.luau in the project folder (ServerStorage.DalbitContext.SkyMask).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = script.Parent.Parent.DalbitBuild
local Kit = require(Build.Kit)
local PlaceNames = require(Build.PlaceNames)
local Snapshot = require(Build.Snapshot)
local SwapStamp = require(Build.SwapStamp)
local SeoulNames = require("./SeoulNames")
local SkyMaskDriver = require("./SkyMaskDriver")
local SkyMaskPlan = require("./SkyMaskPlan")
local SkyMaskRaster = require("./SkyMaskRaster")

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
	peakBudgetMs: number,
	yields: number,
	parts: number,
	blocking: number,
	meshes: number, -- blocking meshes, unions and other Ray classes
	rays: number, -- rays cast (the mesh rays, or every cell's for the Rays filler)
	outside: number, -- blocking parts outside the roots
	offGroup: number, -- blocking parts outside the Default collision group
	dirty: number,
	tiles: number,
	uniform: number,
	bytes: number,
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
-- characters in one module's Source: setting Source fails past the limit docs/ops/build.md gives ("Loading scripts
-- into a place without Rojo"), so each module stays at half of it
local SOURCE_CAP = 100000
local ABOVE = 1 -- studs over the world's top the Rays filler's rays start
local RECAST = 0.01 -- studs below a skipped hit the Rays filler's next cast starts, past the skipped part's face
-- casts one cell's ray may take in the Rays filler past invisible and unanchored parts: far more than any stack of
-- zones, seats and triggers in one column; a cell past it reads blocked and is counted (Stats.capped)
local MAX_CASTS = 64
-- instances the walk reads between two looks at the clock: only spaces the clock reads, the clock decides (spec 6)
local WALK_CLOCK = 64
local NAMED = 20 -- stale tiles the deep check names
local DEFAULT_GROUP = "Default" -- the engine's collision group, the one a RaycastParams collides with by default
local OUTSIDE = "Outside" -- the sums' name for blocking parts under no root
local IDLE: Job = table.freeze({
	stopped = function(): boolean
		return false
	end,
	progress = function(_text: string) end,
})

-- Names with no owner constant: other systems' files write them once as literals and export no name for them
-- (Context.build's Skyline and Taxis, Traffic.build's Traffic), so they are named here until their owners export them
local OTHER = table.freeze({
	Skyline = "Skyline",
	Taxis = "Taxis",
	Traffic = "Traffic",
})

-- The roots, in the stamps' order: each a path under Workspace; skip, children left out of the grid's extent and the
-- glass (still painted and summed). Each swap into the Workspace stamps one of them (SwapStamp).
type Root = { path: { string }, skip: { string } }
local ROOTS: { Root } = table.freeze({
	table.freeze({ path = { PlaceNames.Root, PlaceNames.Building }, skip = {} }),
	table.freeze({ path = { PlaceNames.Root, Kit.GroundHallNames.Root }, skip = {} }),
	table.freeze({ path = { Kit.WorldRoots.District }, skip = {} }),
	table.freeze({ path = { PlaceNames.Context }, skip = { OTHER.Skyline, OTHER.Taxis } }),
	table.freeze({ path = { SeoulNames.Root }, skip = {} }),
})

-- a part's kind by its Part.Shape
local SHAPES: { [Enum.PartType]: SkyMaskRaster.Kind } = {
	[Enum.PartType.Block] = SkyMaskRaster.Kind.Block,
	[Enum.PartType.Wedge] = SkyMaskRaster.Kind.Wedge,
	[Enum.PartType.CornerWedge] = SkyMaskRaster.Kind.CornerWedge,
	[Enum.PartType.Ball] = SkyMaskRaster.Kind.Ball,
	[Enum.PartType.Cylinder] = SkyMaskRaster.Kind.Cylinder,
}

-- What moves, as paths under Workspace: the walk prunes it, the rays pass through it
local function moverPaths(): { { string } }
	local paths = {
		{ PlaceNames.Context, OTHER.Taxis },
		{ Kit.WorldRoots.District, OTHER.Traffic },
		{ Kit.Lifts.Folder },
	}
	for _, name in Kit.Npc.BodyFolders do
		table.insert(paths, { name })
	end
	return paths
end

local function resolve(path: { string }): Instance?
	local at: Instance? = workspace
	for _, name in path do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end

local function pathText(path: { string }): string
	return table.concat(path, ".")
end

-- the sums' root names: ROOTS' paths, then OUTSIDE
local function rootNames(): { string }
	local names: { string } = {}
	for _, r in ROOTS do
		table.insert(names, pathText(r.path))
	end
	table.insert(names, OUTSIDE)
	return names
end

-- the movers present now and the players' characters
local function movers(): { Instance }
	local out: { Instance } = {}
	for _, path in moverPaths() do
		local m = resolve(path)
		if m ~= nil then
			table.insert(out, m)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character ~= nil then
			table.insert(out, player.Character)
		end
	end
	return out
end

local function settingsLine(): string
	return SkyMaskPlan.settingsLine(Mask.Cell, Mask.Tile, Mask.Quantum)
end

function SkyMask.stamps(): { SkyMaskPlan.Stamp }
	local out: { SkyMaskPlan.Stamp } = {}
	for _, r in ROOTS do
		local root = resolve(r.path)
		table.insert(out, {
			root = pathText(r.path),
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
	for _, r in ROOTS do
		local root = resolve(r.path)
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
	return if t ~= nil and type(t.Fingerprint) == "string" then t.Fingerprint else nil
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
}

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
		local settings, sums = SkyMaskPlan.readSums(entries(live, SkyNames.Inst.Sums, step))
		return {
			header = h,
			tiles = entries(live, SkyNames.Inst.Tiles, step),
			glass = entries(live, SkyNames.Inst.Glass, step),
			settings = settings,
			sums = sums,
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

-- The walk
type Walk = {
	store: SkyMaskDriver.Store<Instance>,
	-- the roots' extent, kept as numbers (no box table per part); minX above maxX while no part is in it
	minX: number,
	minY: number,
	minZ: number,
	maxX: number,
	maxY: number,
	maxZ: number,
	top: number, -- the highest blocking part's box top, anywhere
	parts: number,
	meshes: number,
	outside: number,
	offGroup: number,
}

local function kindOf(part: BasePart): SkyMaskRaster.Kind
	if part:IsA("Part") then
		return SHAPES[part.Shape] or SkyMaskRaster.Kind.Ray
	elseif part:IsA("WedgePart") then
		return SkyMaskRaster.Kind.Wedge
	elseif part:IsA("CornerWedgePart") then
		return SkyMaskRaster.Kind.CornerWedge
	end
	return SkyMaskRaster.Kind.Ray
end

-- a Ray part's salt: what changes its shadow besides its frame and size (its class, mesh and collision geometry)
local function meshSalt(part: BasePart): number
	local mesh = if part:IsA("MeshPart") then part.MeshId else ""
	local fidelity = if part:IsA("TriangleMeshPart") then part.CollisionFidelity.Name else ""
	return SkyMaskGrid.hash(buffer.fromstring(`{part.ClassName} {mesh} {fidelity}`))
end

-- one BasePart met by the walk: into the extent when under a root and not skipped, into the store when it blocks
local function record(w: Walk, part: BasePart, root: number, skipped: boolean)
	w.parts += 1
	local size = part.Size
	local components = { part.CFrame:GetComponents() }
	local box = SkyMaskPlan.box(components, size.X, size.Y, size.Z)
	local inRoot = root <= #ROOTS
	if inRoot and not skipped then
		w.minX, w.minY, w.minZ = math.min(w.minX, box.minX), math.min(w.minY, box.minY), math.min(w.minZ, box.minZ)
		w.maxX, w.maxY, w.maxZ = math.max(w.maxX, box.maxX), math.max(w.maxY, box.maxY), math.max(w.maxZ, box.maxZ)
	end
	if not (part.Anchored and part.CanQuery and part.Transparency < 1) then
		return
	end
	local kind = kindOf(part)
	local isRay = kind == SkyMaskRaster.Kind.Ray
	local glass = inRoot and not skipped and part.Material == Enum.Material.Glass
	local salt = if isRay then meshSalt(part) else 0
	SkyMaskDriver.add(w.store, kind, root, glass, salt, components, size.X, size.Y, size.Z, if isRay then part else nil)
	w.top = math.max(w.top, box.maxY)
	if isRay then
		w.meshes += 1
	end
	if not inRoot then
		w.outside += 1
	end
	if part.CollisionGroup ~= DEFAULT_GROUP then
		w.offGroup += 1
	end
end

-- Every child of the Workspace by a GetChildren stack, less Terrain and the movers (pruned whole). Each item carries
-- its root's number (#ROOTS + 1 under none) and whether it sits in a root's skip list.
local function walk(step: () -> (), progress: (number) -> ()): Walk
	local rootOf: { [Instance]: number } = {}
	local skipOf: { [number]: { [string]: boolean } } = {}
	for i, r in ROOTS do
		local inst = resolve(r.path)
		if inst ~= nil then
			rootOf[inst] = i
		end
		local names: { [string]: boolean } = {}
		for _, name in r.skip do
			names[name] = true
		end
		skipOf[i] = names
	end
	local pruned: { [Instance]: boolean } = { [workspace.Terrain] = true }
	for _, m in movers() do
		pruned[m] = true
	end
	local w: Walk = {
		store = SkyMaskDriver.newStore(),
		minX = math.huge,
		minY = math.huge,
		minZ = math.huge,
		maxX = -math.huge,
		maxY = -math.huge,
		maxZ = -math.huge,
		top = -math.huge,
		parts = 0,
		meshes = 0,
		outside = 0,
		offGroup = 0,
	}
	local insts: { Instance } = { workspace }
	local roots: { number } = { #ROOTS + 1 }
	local skips: { boolean } = { false }
	local n, seen = 1, 0
	while n > 0 do
		-- the stack's slots above n keep stale entries until overwritten; they are only read below n
		local inst, root, skipped = insts[n], roots[n], skips[n]
		n -= 1
		if inst:IsA("BasePart") then
			record(w, inst, root, skipped)
		end
		local isRoot = rootOf[inst] ~= nil
		for _, child in inst:GetChildren() do
			if pruned[child] then
				continue
			end
			n += 1
			insts[n] = child
			roots[n] = rootOf[child] or root
			skips[n] = skipped or (isRoot and skipOf[root][child.Name] == true)
		end
		seen += 1
		if seen % WALK_CLOCK == 0 then
			progress(seen)
			step()
		end
	end
	return w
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

-- the Raster filler's mesh rays: per tile, an Include list of the tile's Ray parts, then one short ray per cell
local function rayCaster(): (handles: { Instance }) -> (number, number, number, number) -> number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.IgnoreWater = true
	return function(handles: { Instance })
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
	m.Source = source
	m.Parent = parent
end

-- packed modules prefix1, prefix2, ... into parent, stepping after each; returns how many
local function modules(prefix: string, t: { [number]: string }, parent: Instance, step: () -> ()): number
	local sources = SkyMaskPlan.pack(t, SOURCE_CAP)
	for i, source in sources do
		module(prefix .. i, source, parent)
		step()
	end
	return #sources
end

local function bytesOf(t: { [number]: string }): number
	local n = 0
	for _, s in t do
		n += #s
	end
	return n
end

function SkyMask.statsLine(s: Stats): string
	return string.format(
		"%s (%s): walk %.1f s (%d parts, %d blocking, %d meshes and unions, %d outside the roots, %d off the "
			.. "Default group), paint %.1f s, rays %.1f s (%d rays), encode %.1f s, glass %.1f s, write %.1f s, "
			.. "total %.1f s; maxSliceMs %.1f (budget peak %.0f ms), yields %d; tiles %d dirty of %d (uniform %d) %d bytes in %d modules; "
			.. "glass faces %d (%d outside the grid) %d bytes in %d modules; capped cells %d",
		WHO,
		s.filler,
		s.walkSeconds,
		s.parts,
		s.blocking,
		s.meshes,
		s.outside,
		s.offGroup,
		s.paintSeconds,
		s.raySeconds,
		s.rays,
		s.encodeSeconds,
		s.glassSeconds,
		s.writeSeconds,
		s.totalSeconds,
		s.maxSliceMs,
		s.peakBudgetMs,
		s.yields,
		s.dirty,
		s.tiles,
		s.uniform,
		s.bytes,
		s.tileModules,
		s.faces,
		s.dropped,
		s.glassBytes,
		s.glassModules,
		s.capped
	)
end

-- the walk and the grid over it, shared by the build and the deep check: header, the world's grid; raster and sums
-- over grid when given (the deep check's live one), else over header
type Scan = { walk: Walk, header: Header, raster: SkyMaskRaster.Raster, sums: { [string]: SkyMaskPlan.Sums } }

local function scan(
	slicer: SkyMaskPlan.Slicer,
	progress: { phase: string, done: number, total: number },
	fingerprint: string,
	grid: Header?
): Scan
	local function step()
		SkyMaskPlan.step(slicer)
	end
	progress.phase = "walk"
	local w = walk(step, function(seen: number)
		progress.done = seen
	end)
	assert(w.minX <= w.maxX, `{WHO}: none of the roots is in the Workspace`)
	local extent = { minX = w.minX, minY = w.minY, minZ = w.minZ, maxX = w.maxX, maxY = w.maxY, maxZ = w.maxZ }
	local g = SkyMaskPlan.grid(extent, Mask.Cell, Mask.Tile, Mask.Quantum)
	local world = SkyMaskGrid.header(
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
	local r = SkyMaskRaster.new(SkyMaskGrid, grid or world)
	progress.phase, progress.done, progress.total = "sums", 0, SkyMaskDriver.count(w.store)
	local sums = SkyMaskDriver.place(r, w.store, rootNames(), step)
	return { walk = w, header = world, raster = r, sums = sums }
end

-- a slicer over os.clock and task.wait for job, reporting the progress line
local function slicerFor(job: Job, t0: number, progress: { phase: string, done: number, total: number })
	return SkyMaskPlan.slicer(os.clock, task.wait, job.stopped, function()
		job.progress(
			string.format("%s %d of %d, at %.1f s", progress.phase, progress.done, progress.total, os.clock() - t0)
		)
	end)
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
		warn(`{WHO}: {w.offGroup} blocking parts are outside the {DEFAULT_GROUP} collision group, which rays skip`)
	end
end

function SkyMask.build(folder: Instance, job: Job?, filler: string?): (Folder, Stats)
	local context = job or IDLE
	local useRays = filler == SkyMask.Filler.Rays
	local t0 = os.clock()
	local progress = { phase = "live mask", done = 0, total = 0 }
	local slicer = slicerFor(context, t0, progress)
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
	local s = scan(slicer, progress, fingerprint, nil)
	local h, r, w = s.header, s.raster, s.walk
	local walkSeconds = busy() - b0
	warnCounts(w, stamps)
	local settings = settingsLine() .. SkyMaskPlan.gridLine(h)
	local reuse = live ~= nil and live.settings == settings
	if live ~= nil and not reuse then
		print(`{WHO}: the live mask's settings differ, so every tile rebuilds`)
	elseif live == nil then
		print(`{WHO}: {why}, so every tile builds`)
	end
	progress.phase, progress.done, progress.total = "index", 0, SkyMaskDriver.count(w.store)
	local index = SkyMaskDriver.index(h, w.store, step)
	local dirty = SkyMaskDriver.dirty(h, if reuse and live ~= nil then live.sums else nil, s.sums)
	progress.phase, progress.done, progress.total = "tiles", 0, #dirty
	local counter = { capped = 0, rays = 0 }
	local cast = if useRays then caster(w.top + ABOVE, h.Base, movers(), counter) else nil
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
		})
	if counter.capped > 0 then
		warn(`{WHO}: {counter.capped} cells passed {MAX_CASTS} casts and read blocked at their last hit`)
	end
	progress.phase, progress.done, progress.total = "glass", 0, 0
	local g0 = busy()
	local m = SkyMaskGrid.new(h, tiles)
	local glass, glassStats = SkyMaskDriver.glass(
		h,
		w.store,
		SkyMaskDriver.region(h, dirty),
		if reuse and live ~= nil then live.glass else {},
		{
			facesOf = WetGlass.facesOf,
			encode = WetGlass.encode,
			heightAt = function(x: number, z: number): number?
				return SkyMaskGrid.height(m, x, z)
			end,
			centre = function(face): (number, number)
				return face.center.x, face.center.z
			end,
		},
		step
	)
	local w0 = busy()
	progress.phase = "write"
	local mask = Instance.new("Folder")
	mask.Name = SkyMask.Name
	module(SkyNames.Inst.Header, SkyMaskPlan.headerSource(h), mask)
	local tileModules = modules(SkyNames.Inst.Tiles, tiles, mask, step)
	local glassModules = modules(SkyNames.Inst.Glass, glass, mask, step)
	modules(SkyNames.Inst.Sums, SkyMaskPlan.sumsEntries(settings, s.sums), mask, step)
	local faces = 0
	for _, bucket in glass do
		faces += WetGlass.count(bucket)
	end
	local gridStats = SkyMaskGrid.stats(tiles)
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
		peakBudgetMs = sliced.peakBudget * 1000,
		yields = sliced.yields,
		parts = w.parts,
		blocking = SkyMaskDriver.count(w.store),
		meshes = w.meshes,
		rays = if useRays then counter.rays else rebuilt.rays,
		outside = w.outside,
		offGroup = w.offGroup,
		dirty = #dirty,
		tiles = gridStats.tiles,
		uniform = gridStats.uniform,
		bytes = gridStats.bytes,
		tileModules = tileModules,
		faces = faces,
		glassBytes = bytesOf(glass),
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
	local progress = { phase = "live mask", done = 0, total = 0 }
	local slicer = slicerFor(context, t0, progress)
	local live, why = readLive(function()
		SkyMaskPlan.step(slicer)
	end, context.stopped)
	if live == nil then
		return false, `deep check: {why}`
	end
	local s = scan(slicer, progress, live.header.Fingerprint, live.header)
	local settings = settingsLine() .. SkyMaskPlan.gridLine(s.header)
	if live.settings ~= settings then
		return false,
			`deep check: the world's grid and settings differ from the live mask's: world {settings}live {live.settings}`
	end
	local stale = SkyMaskDriver.dirty(live.header, live.sums, s.sums)
	local sliced = SkyMaskPlan.finish(slicer)
	local named: { string } = {}
	for i = 1, math.min(#stale, NAMED) do
		local index = stale[i]
		local tx, tz = (index - 1) % live.header.TilesX, (index - 1) // live.header.TilesX
		table.insert(named, `{index} ({tx}, {tz})`)
	end
	local line = string.format(
		"deep check: %d parts in %.1f s, maxSliceMs %.1f (budget peak %.0f ms), yields %d; %d stale tiles%s%s",
		s.walk.parts,
		os.clock() - t0,
		sliced.maxSlice * 1000,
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
