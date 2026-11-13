--!strict
-- The sky mask's Edit-time build (brief 66 answer 21.5; docs/builders/sky-rain.md "The plan"): Build5o's kind
-- `skymask`, which reads the live Workspace after every other swap of a turn and makes ReplicatedStorage.DalbitSkyMask,
-- the folder SkyMaskLive and the rain read: the top-surface height field (SkyMaskGrid) and the wet glass (WetGlass).
-- Run only from Build5o in Edit (execute_luau); nothing requires it at server start.
--   SkyMask.Name                           the folder's name (SkyNames.Inst.DalbitSkyMask)
--   SkyMask.build(folder) -> (Folder, Stats)
--       a new Folder named SkyMask.Name, built outside the DataModel and parented into folder (the caller's unparented
--       job folder) last, holding:
--         Header, a ModuleScript returning Header's fields;
--         Tiles<n>, ModuleScripts returning { [index] = encoded tile } (SkyMaskGrid.buildTile), every tile of the grid;
--         Glass<n>, ModuleScripts returning { [index] = encoded faces } (WetGlass.encode), the wet glass by tile.
--       Each module's Source stays under SOURCE_CAP. The steps:
--         the grid: the union of the world boxes of ROOTS (Skyline and the movers left out), snapped by
--         SkyMaskPlan.grid to whole tiles of WeatherConfig.Mask's Cell and Tile, Base its lowest Y floored to Quantum;
--         the fingerprint (SkyMask.fingerprint), stored in the Header;
--         the rays: one straight down per cell centre, from ABOVE studs over the whole Workspace's top (the skyline
--         included) down to Base, so a skyline tower over a cell blocks it. The RaycastParams exclude the movers
--         (MOVERS: the air taxis, the district's traffic, the lift cars, every NPC body folder) and the players'
--         characters. A hit on a part with Transparency 1 or more, or an unanchored one, is cast again from RECAST
--         studs below the hit, at most MAX_CASTS casts a cell; past that the cell reads blocked at its last hit and the
--         build warns with the count. A surface below Base is not playable, so the ray stops there (no hit);
--         the wet glass: every Glass part under ROOTS (not the skyline, not a mover), anchored and below Transparency
--         1, through WetGlass.facesOf against the just-built mask (no extra rays); a face centred outside the grid is
--         dropped and counted.
--       It yields (task.wait) after every tile and every WALK_CHUNK instances, so no Studio call blocks, and
--       writes its progress on folder for Build5o.status (SkyMask.progress). Prints SkyMask.statsLine of the result
--   SkyMask.fingerprint() -> string
--       SkyMaskGrid.fingerprint over, for each of ROOTS in order (the context whole, its skyline and air taxis
--       included), SkyMaskPlan.printLine of its BaseParts ("<path> missing\n" for an absent root), then
--       SkyMaskPlan.frameLine(Kit.Building). A root's print adds, for every BasePart under it, SkyMaskGrid.fingerprint
--       of SkyMaskPlan.partLine (world position and orientation, size, Transparency, Anchored, CanQuery and whether a
--       mover holds it): only what changes the rays, and order-independent. It walks every root's parts with a
--       task.wait() after each WALK_CHUNK of them, so it must run in a thread that may yield (the build's
--       job, or the stale gate's own task.spawn)
--   SkyMask.liveFingerprint() -> string?
--       the live ReplicatedStorage.DalbitSkyMask Header's Fingerprint, read from a clone of the module (require caches
--       a module per instance), or nil when the folder or a readable Header is missing
--   SkyMask.rows(mask) -> string
--       a mask folder's snapshot rows (SkyMaskPlan.rows over its Tiles<n> and Glass<n> modules, with Snapshot.sum)
--   SkyMask.progress(folder) -> string     the build's progress written on folder ("no progress" before the first)
--   SkyMask.statsLine(stats) -> string     the stats on one line
-- The sky modules (SkyNames, SkyMaskGrid, WetGlass, WeatherConfig) are required from a clone of
-- ReplicatedStorage.DalbitSky made when this module loads, so a fresh Build5o tree reads the modules Rojo last synced
-- (require caches a module per instance for the Edit session); the clone is destroyed once they are loaded, or failed. Kit, PlaceNames and Snapshot come from the DalbitBuild
-- beside this DalbitContext (the fresh tree's clone).
-- Mirror of studio/context/SkyMask.luau in the project folder (ServerStorage.DalbitContext.SkyMask).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = script.Parent.Parent.DalbitBuild
local Kit = require(Build.Kit)
local PlaceNames = require(Build.PlaceNames)
local Snapshot = require(Build.Snapshot)
local SeoulNames = require("./SeoulNames")
local SkyMaskPlan = require("./SkyMaskPlan")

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
-- their records' types, read off their functions' results (types only, never run)
type Header = typeof(SkyMaskGrid.header(0, 0, 0, 0, 0, 0, 0, 0, ""))
type GridMask = typeof(SkyMaskGrid.new(SkyMaskGrid.header(0, 0, 0, 0, 0, 0, 0, 0, ""), {}))
type Face = typeof(WetGlass.facesOf({}, { x = 0, y = 0, z = 0 }, function(_x: number, _z: number): number?
	return nil
end)[1])

local SkyMask = {}

export type Stats = {
	fingerprintSeconds: number,
	raySeconds: number,
	totalSeconds: number,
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

local WHO = "SkyMask"
SkyMask.Name = SkyNames.Inst.DalbitSkyMask
-- characters in one module's Source: setting Source fails past the limit docs/ops/build.md gives ("Loading scripts
-- into a place without Rojo"), so each module stays at half of it
local SOURCE_CAP = 100000
local ABOVE = 1 -- studs over the Workspace's top a ray starts
local RECAST = 0.01 -- studs below a skipped hit the next cast starts, past the skipped part's face
-- casts one cell's ray may take past invisible and unanchored parts: far more than any stack of zones, seats and
-- triggers in one column; a cell past it reads blocked and is counted (Stats.capped)
local MAX_CASTS = 64
-- instances the fingerprint and the glass walks read between yields: a part's line and hash (about 16 formatted
-- numbers and an FNV pass over some 120 bytes) costs tens of microseconds in Luau, so a stretch stays near a few tens
-- of milliseconds and Studio keeps drawing (an estimate until the test place times it; the build's stats give the
-- totals)
local WALK_CHUNK = 1000
-- the attribute on the job folder carrying the build's progress
local PROGRESS = "SkyMaskProgress"

-- Names with no owner constant: other systems' files write them once as literals and export no name for them
-- (Context.build's Skyline and Taxis, Traffic.build's Traffic, and the district's root, Workspace.DalbitDistrict, a
-- path in Kit.Seats.Roots), so they are named here until their owners export them
local OTHER = table.freeze({
	District = "DalbitDistrict",
	Skyline = "Skyline",
	Taxis = "Taxis",
	Traffic = "Traffic",
})

-- The roots the mask reads, in the fingerprint's order: each a path under Workspace; skip, children left out of the
-- grid's extent and the glass (still hit by the rays and in the fingerprint). The grid covers all of them; the skyline
-- only blocks rays.
type Root = { path: { string }, skip: { string } }
local ROOTS: { Root } = table.freeze({
	table.freeze({ path = { PlaceNames.Root, PlaceNames.Building }, skip = {} }),
	table.freeze({ path = { PlaceNames.Root, Kit.GroundHallNames.Root }, skip = {} }),
	table.freeze({ path = { OTHER.District }, skip = {} }),
	table.freeze({ path = { PlaceNames.Context }, skip = { OTHER.Skyline, OTHER.Taxis } }),
	table.freeze({ path = { SeoulNames.Root }, skip = {} }),
})

-- What moves, as paths under Workspace: the rays pass through it and the grid and the glass leave it out
local function moverPaths(): { { string } }
	local paths = {
		{ PlaceNames.Context, OTHER.Taxis },
		{ OTHER.District, OTHER.Traffic },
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

local function partBox(p: BasePart): SkyMaskPlan.Box
	return SkyMaskPlan.box({ p.CFrame:GetComponents() }, p.Size.X, p.Size.Y, p.Size.Z)
end

-- the world box round inst's parts, leaving out what skip names; nil when it holds no part
local function boxOf(inst: Instance, skip: (Instance) -> boolean): SkyMaskPlan.Box?
	if skip(inst) then
		return nil
	elseif inst:IsA("BasePart") then
		return partBox(inst)
	elseif inst:IsA("Model") then
		if inst:FindFirstChildWhichIsA("BasePart", true) == nil then
			return nil
		end
		local cf, size = inst:GetBoundingBox()
		return SkyMaskPlan.box({ cf:GetComponents() }, size.X, size.Y, size.Z)
	end
	local box: SkyMaskPlan.Box? = nil
	for _, child in inst:GetChildren() do
		local b = boxOf(child, skip)
		if b ~= nil then
			box = SkyMaskPlan.union(box, b)
		end
	end
	return box
end

-- a skip test: the instances in `out`, and a root's skipped children
local function skipper(out: { Instance }, root: Instance?, names: { string }): (Instance) -> boolean
	local set: { [Instance]: boolean } = {}
	for _, m in out do
		set[m] = true
	end
	local named: { [string]: boolean } = {}
	for _, name in names do
		named[name] = true
	end
	return function(inst: Instance): boolean
		return set[inst] == true or (root ~= nil and inst.Parent == root and named[inst.Name] == true)
	end
end

-- the grid's box (the roots') and the whole Workspace's top
local function extent(out: { Instance }): (SkyMaskPlan.Box, number)
	local box: SkyMaskPlan.Box? = nil
	for _, r in ROOTS do
		local root = resolve(r.path)
		if root == nil then
			warn(`{WHO}: no Workspace.{pathText(r.path)}, so the grid leaves it out`)
			continue
		end
		local b = boxOf(root, skipper(out, root, r.skip))
		if b ~= nil then
			box = SkyMaskPlan.union(box, b)
		end
	end
	assert(box ~= nil, `{WHO}: none of the roots is in the Workspace`)
	-- the Workspace's children one by one (the Workspace is itself a Model, whose box would take in everything)
	local terrain: Instance = workspace.Terrain
	local skip = skipper(table.move(out, 1, #out, 2, { terrain }), nil, {})
	local top = box.maxY
	for _, child in workspace:GetChildren() do
		local b = boxOf(child, skip)
		if b ~= nil then
			top = math.max(top, b.maxY)
		end
	end
	return box, top
end

-- every part under the movers present now, which the rays pass through
local function excludedParts(): { [Instance]: boolean }
	local set: { [Instance]: boolean } = {}
	for _, m in movers() do
		for _, d in m:GetDescendants() do
			set[d] = true
		end
	end
	return set
end

-- one root's print over its BaseParts, yielding after every WALK_CHUNK parts (counted across roots in walked)
local function rootPrint(root: Instance, excluded: { [Instance]: boolean }, walked: { n: number }): SkyMaskPlan.Print
	local p = SkyMaskPlan.newPrint()
	for _, d in root:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local size = d.Size
		local line = SkyMaskPlan.partLine(
			{ d.CFrame:GetComponents() },
			size.X,
			size.Y,
			size.Z,
			d.Transparency,
			d.Anchored,
			d.CanQuery,
			excluded[d] == true
		)
		SkyMaskPlan.add(p, SkyMaskGrid.fingerprint(line))
		walked.n += 1
		if walked.n % WALK_CHUNK == 0 then
			task.wait()
		end
	end
	return p
end

function SkyMask.fingerprint(): string
	local excluded = excludedParts()
	local walked = { n = 0 }
	local lines: { string } = {}
	for _, r in ROOTS do
		local root = resolve(r.path)
		local name = pathText(r.path)
		if root == nil then
			table.insert(lines, `{name} missing\n`)
		else
			table.insert(lines, SkyMaskPlan.printLine(name, rootPrint(root, excluded, walked)))
		end
	end
	table.insert(lines, SkyMaskPlan.frameLine(Kit.Building))
	return SkyMaskGrid.fingerprint(table.concat(lines))
end

-- the heightAt the tiles sample: the highest blocking surface's Y over (x, z), counting capped cells in counter
local function caster(
	top: number,
	base: number,
	out: { Instance },
	counter: { capped: number }
): (number, number) -> number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = out
	params.IgnoreWater = true
	return function(x: number, z: number): number?
		local y = top
		local last: number? = nil
		for _ = 1, MAX_CASTS do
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

local function setProgress(folder: Instance, text: string)
	folder:SetAttribute(PROGRESS, text)
end

function SkyMask.progress(folder: Instance): string
	local text = folder:GetAttribute(PROGRESS)
	return if type(text) == "string" then text else "no progress"
end

-- every tile of h, yielding after each
local function rayTiles(h: Header, heightAt: (number, number) -> number?, folder: Instance): { [number]: string }
	local tiles: { [number]: string } = {}
	local total = h.TilesX * h.TilesZ
	for tz = 0, h.TilesZ - 1 do
		for tx = 0, h.TilesX - 1 do
			local index = tz * h.TilesX + tx + 1
			tiles[index] = SkyMaskGrid.buildTile(h, tx, tz, heightAt)
			setProgress(folder, `rays: {index} of {total} tiles`)
			task.wait()
		end
	end
	return tiles
end

-- the wet faces of every glass part under the roots, against the mask
local function wetFaces(m: GridMask, out: { Instance }, folder: Instance): { Face }
	local heightAt = function(x: number, z: number): number?
		return SkyMaskGrid.height(m, x, z)
	end
	local faces: { Face } = {}
	local seen = 0
	for _, r in ROOTS do
		local root = resolve(r.path)
		if root == nil then
			continue
		end
		local skip = skipper(out, root, r.skip)
		local stack: { Instance } = { root }
		while #stack > 0 do
			local inst = table.remove(stack) :: Instance
			if skip(inst) then
				continue
			end
			if
				inst:IsA("BasePart")
				and inst.Material == Enum.Material.Glass
				and inst.Anchored
				and inst.Transparency < 1
			then
				local size = inst.Size
				local list = WetGlass.facesOf(
					{ inst.CFrame:GetComponents() },
					{ x = size.X, y = size.Y, z = size.Z },
					heightAt
				)
				table.move(list, 1, #list, #faces + 1, faces)
			end
			local children = inst:GetChildren()
			table.move(children, 1, #children, #stack + 1, stack)
			seen += 1
			if seen % WALK_CHUNK == 0 then
				setProgress(folder, `glass: {seen} instances read`)
				task.wait()
			end
		end
	end
	return faces
end

local function module(name: string, source: string, parent: Instance)
	local m = Instance.new("ModuleScript")
	m.Name = name
	m.Source = source
	m.Parent = parent
end

-- packed modules prefix1, prefix2, ... into parent; returns how many
local function modules(prefix: string, entries: { [number]: string }, parent: Instance): number
	local sources = SkyMaskPlan.pack(entries, SOURCE_CAP)
	for i, source in sources do
		module(prefix .. i, source, parent)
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
		"%s: fingerprint %.1f s, rays %.1f s, total %.1f s; tiles %d (uniform %d) %d bytes in %d modules; "
			.. "glass faces %d (%d outside the grid) %d bytes in %d modules; capped cells %d",
		WHO,
		s.fingerprintSeconds,
		s.raySeconds,
		s.totalSeconds,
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

function SkyMask.build(folder: Instance): (Folder, Stats)
	local t0 = os.clock()
	local out = movers()
	setProgress(folder, "extent")
	local box, top = extent(out)
	local g = SkyMaskPlan.grid(box, Mask.Cell, Mask.Tile, Mask.Quantum)
	setProgress(folder, "fingerprint")
	local fingerprint = SkyMask.fingerprint()
	local t1 = os.clock()
	local h = SkyMaskGrid.header(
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
	local counter = { capped = 0 }
	local tiles = rayTiles(h, caster(top + ABOVE, h.Base, out, counter), folder)
	local t2 = os.clock()
	if counter.capped > 0 then
		warn(`{WHO}: {counter.capped} cells passed {MAX_CASTS} casts and read blocked at their last hit`)
	end
	local faces = wetFaces(SkyMaskGrid.new(h, tiles), out, folder)
	local glass, dropped = WetGlass.encode(h, faces)
	local mask = Instance.new("Folder")
	mask.Name = SkyMask.Name
	module(SkyNames.Inst.Header, SkyMaskPlan.headerSource(h), mask)
	local tileModules = modules(SkyNames.Inst.Tiles, tiles, mask)
	local glassModules = modules(SkyNames.Inst.Glass, glass, mask)
	local grid = SkyMaskGrid.stats(tiles)
	local stats: Stats = table.freeze({
		fingerprintSeconds = t1 - t0,
		raySeconds = t2 - t1,
		totalSeconds = os.clock() - t0,
		tiles = grid.tiles,
		uniform = grid.uniform,
		bytes = grid.bytes,
		tileModules = tileModules,
		faces = #faces - dropped,
		glassBytes = bytesOf(glass),
		glassModules = glassModules,
		dropped = dropped,
		capped = counter.capped,
	})
	mask.Parent = folder
	setProgress(folder, "done")
	print(SkyMask.statsLine(stats))
	return mask, stats
end

function SkyMask.liveFingerprint(): string?
	local live = ReplicatedStorage:FindFirstChild(SkyMask.Name)
	local header = if live ~= nil then live:FindFirstChild(SkyNames.Inst.Header) else nil
	if header == nil or not header:IsA("ModuleScript") then
		return nil
	end
	local ok, t = pcall(require, header:Clone())
	if not ok or type(t) ~= "table" or type(t.Fingerprint) ~= "string" then
		return nil
	end
	return t.Fingerprint
end

-- the merged entries of every module of mask whose name is prefix then digits
local function entries(mask: Instance, prefix: string): { [number]: string }
	local pattern = `^{prefix}%d+$`
	local out: { [number]: string } = {}
	for _, child in mask:GetChildren() do
		if string.match(child.Name, pattern) == nil or not child:IsA("ModuleScript") then
			continue
		end
		local ok, t = pcall(require, child:Clone())
		assert(ok and type(t) == "table", `{WHO}: {child:GetFullName()} doesn't load as a table: {t}`)
		for index, s in t do
			assert(type(index) == "number" and type(s) == "string", `{WHO}: {child:GetFullName()} has a bad entry`)
			out[index] = s
		end
	end
	return out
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
