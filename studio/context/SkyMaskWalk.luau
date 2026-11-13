--!strict
-- The sky mask build's walk (brief 66 answer 21.24; docs/detail-notes/66/skymask-algorithm.md sections 1, 4 and 6):
-- the Roblox side that finds the blocking parts and records them into a SkyMaskDriver store for SkyMask. It owns the
-- roots, the movers, the blocking rule and the fetch of an unwalked root's parts over the dirty tiles. Every loop calls
-- the caller's step (the slicer's), so nothing here runs long between two.
--   SkyMaskWalk.Roots                      the roots, in the stamps' order: each { path, skip }, path its names under
--                                          Workspace, skip the children left out of the grid's extent and the glass
--                                          (still painted and summed). Each swap into the Workspace stamps one of them
--   SkyMaskWalk.Outside                    the sums' name for blocking parts under no root
--   SkyMaskWalk.Fetch                      how a rebuild gets the parts of a root it leaves unwalked over the dirty
--                                          tiles and their neighbours: Box (fetchBox, the spec's route) or Walk (that
--                                          root walked whole when its stored sums reach them, fetchRoots: the fallback)
--   SkyMaskWalk.DefaultGroup               the collision group rays and spatial queries collide with
--   SkyMaskWalk.resolve(path) -> Instance?  the instance at path under Workspace
--   SkyMaskWalk.pathText(path) -> string   a root's name: its path joined by "."
--   SkyMaskWalk.names() -> { string }      the sums' root names by root number: Roots' names, then Outside
--   SkyMaskWalk.movers() -> { Instance }
--       what moves, pruned by the walk and passed through by the rays and the fetch: the air taxis, the district's
--       traffic, the lift cars, every NPC body folder present, and the players' characters
--   SkyMaskWalk.new(hash) -> Walk
--       an empty walk owned by its caller: its store (SkyMaskDriver.Store of the Ray parts' Instances), each root's
--       extent and top, the glass rule's match set (SkyMaskPlan.glassMatch over Kit.SeoulTowers.glazingFinishes, built
--       once here) and the counts. hash is SkyMaskGrid.hash (a mesh's salt)
--   SkyMaskWalk.world(w, only?, step, progress)
--       every child of the Workspace by a GetChildren stack (never GetDescendants), less Terrain and the movers, pruned
--       whole; with only ({ [root number] = true }), the roots outside it are pruned too (the parts under no root are
--       always walked). step() every SkyMaskPlan.Stride instances read or children pushed, so a folder with tens of
--       thousands of children is stepped through; its one GetChildren call is atomic. A BasePart blocks rain when it is Anchored, CanQuery and below Transparency 1 (today's ray rule);
--       each blocking part is recorded (SkyMaskDriver.add) with its kind (its class and Shape), its root number, its
--       glass flag (SkyMaskPlan.isGlass: Material Glass or a glazing finish's Material, Color and Transparency; under a
--       root and outside its skip list) and, for a mesh, union or other Ray class, a salt over its class, MeshId and
--       CollisionFidelity, so its tiles' sums change with its asset. Every BasePart
--       under a root and outside its skip list grows that root's extent; every blocking part its root's top.
--       progress(seen) gets the instances read so far
--   SkyMaskWalk.roots(w, numbers, step, progress)   as world, from the given roots' instances alone
--   SkyMaskWalk.mark(w, i, stamp) -> SkyMaskPlan.Mark   root i's mark from the walk: stamp, its extent and its top
--   SkyMaskWalk.fetchBox(w, h, region, walked, top, step) -> number
--       the Box fetch: for each tile of region, workspace:GetPartBoundsInBox over the tile widened by one Cell, from
--       h.Base up to top, the movers excluded, in FETCH_SPLIT by FETCH_SPLIT boxes; each blocking part found under a root not in walked
--       ({ [root number] = true }) is recorded once, as world records it but with no extent or top (its root keeps its
--       stored mark). Returns the parts recorded. step() after each part found and each query; each query is one
--       engine call, unmeasured in Edit and estimated at a few ms for the densest box (a broadphase query and an array of
--       a few thousand parts). A part outside the Default collision group is not found, as a ray
--       passes it (world counts and warns those)
--   SkyMaskWalk.fetchRoots(w, numbers, step, progress) -> number
--       the Walk fetch: the given roots walked whole, recorded with no extent or top; returns the parts recorded
-- Walk's counts: parts (BaseParts walked, not fetched), meshes (blocking Ray parts), outside (blocking parts under no root),
-- offGroup (blocking parts outside DefaultGroup), fetched (parts the fetches recorded), top (the highest blocking box
-- top walked, anywhere).
-- Run only inside SkyMask's build or deep check, in Edit.
-- Mirror of studio/context/SkyMaskWalk.luau in the project folder (ServerStorage.DalbitContext.SkyMaskWalk).
local Players = game:GetService("Players")

local Build = script.Parent.Parent.DalbitBuild
local Kit = require(Build.Kit)
local PlaceNames = require(Build.PlaceNames)
local SeoulNames = require("./SeoulNames")
local SkyMaskDriver = require("./SkyMaskDriver")
local SkyMaskPlan = require("./SkyMaskPlan")
local SkyMaskRaster = require("./SkyMaskRaster")

local SkyMaskWalk = {}

export type Root = { path: { string }, skip: { string } }
export type Walk = {
	store: SkyMaskDriver.Store<Instance>,
	hash: (b: buffer) -> number,
	glass: SkyMaskPlan.GlassMatch<BasePart, Enum.Material, Color3>, -- the glass rule's match set
	rootOf: { [Instance]: number }, -- the roots present, to their numbers
	skipOf: { [number]: { [string]: boolean } },
	extents: { [number]: { number } }, -- per root: minX, minY, minZ, maxX, maxY, maxZ (min above max while empty)
	tops: { [number]: number }, -- per root number, Outside's included
	pruned: { [Instance]: boolean },
	top: number,
	parts: number,
	meshes: number,
	outside: number,
	offGroup: number,
	fetched: number,
}

-- each tile's Box fetch query is split into FETCH_SPLIT by FETCH_SPLIT boxes, so one engine call returns about a
-- quarter of a dense tile's parts (a tile under the Building is estimated, not measured, at tens of thousands; the 4
-- queries' total time against one is unmeasured); a part across a seam is found
-- in each box it reaches and recorded once
local FETCH_SPLIT = 2

-- Names with no owner constant: other systems' files write them once as literals and export no name for them
-- (Context.build's Skyline and Taxis, Traffic.build's Traffic), so they are named here until their owners export them
local OTHER = table.freeze({
	Skyline = "Skyline",
	Taxis = "Taxis",
	Traffic = "Traffic",
})

SkyMaskWalk.Roots = table.freeze({
	table.freeze({ path = { PlaceNames.Root, PlaceNames.Building }, skip = {} }),
	table.freeze({ path = { PlaceNames.Root, Kit.GroundHallNames.Root }, skip = {} }),
	table.freeze({ path = { Kit.WorldRoots.District }, skip = {} }),
	table.freeze({ path = { PlaceNames.Context }, skip = { OTHER.Skyline, OTHER.Taxis } }),
	table.freeze({ path = { SeoulNames.Root }, skip = {} }),
}) :: { Root }
SkyMaskWalk.Outside = "Outside"
SkyMaskWalk.Fetch = table.freeze({ Box = "box", Walk = "walk" })
SkyMaskWalk.DefaultGroup = "Default"
local ROOTS = SkyMaskWalk.Roots
local OUTSIDE_ROOT = #ROOTS + 1 -- the root number of the parts under no root

-- a part's kind by its Part.Shape
local SHAPES: { [Enum.PartType]: SkyMaskRaster.Kind } = {
	[Enum.PartType.Block] = SkyMaskRaster.Kind.Block,
	[Enum.PartType.Wedge] = SkyMaskRaster.Kind.Wedge,
	[Enum.PartType.CornerWedge] = SkyMaskRaster.Kind.CornerWedge,
	[Enum.PartType.Ball] = SkyMaskRaster.Kind.Ball,
	[Enum.PartType.Cylinder] = SkyMaskRaster.Kind.Cylinder,
}

-- how the glass rule reads a part and a colour (SkyMaskPlan.GlassReads)
local GLASS_READS: SkyMaskPlan.GlassReads<BasePart, Enum.Material, Color3> = table.freeze({
	material = function(part: BasePart): Enum.Material
		return part.Material
	end,
	transparency = function(part: BasePart): number
		return part.Transparency
	end,
	color = function(part: BasePart): Color3
		return part.Color
	end,
	channels = function(c: Color3): (number, number, number)
		return c.R, c.G, c.B
	end,
})

function SkyMaskWalk.resolve(path: { string }): Instance?
	local at: Instance? = workspace
	for _, name in path do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end

function SkyMaskWalk.pathText(path: { string }): string
	return table.concat(path, ".")
end

function SkyMaskWalk.names(): { string }
	local names: { string } = {}
	for _, r in ROOTS do
		table.insert(names, SkyMaskWalk.pathText(r.path))
	end
	table.insert(names, SkyMaskWalk.Outside)
	return names
end

function SkyMaskWalk.movers(): { Instance }
	local paths = {
		{ PlaceNames.Context, OTHER.Taxis },
		{ Kit.WorldRoots.District, OTHER.Traffic },
		{ Kit.Lifts.Folder },
	}
	for _, name in Kit.Npc.BodyFolders do
		table.insert(paths, { name })
	end
	local out: { Instance } = {}
	for _, path in paths do
		local m = SkyMaskWalk.resolve(path)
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

function SkyMaskWalk.new(hash: (b: buffer) -> number): Walk
	local w: Walk = {
		store = SkyMaskDriver.newStore(),
		hash = hash,
		glass = SkyMaskPlan.glassMatch(Enum.Material.Glass, Kit.SeoulTowers.glazingFinishes(), GLASS_READS),
		rootOf = {},
		skipOf = {},
		extents = {},
		tops = {},
		pruned = { [workspace.Terrain] = true },
		top = -math.huge,
		parts = 0,
		meshes = 0,
		outside = 0,
		offGroup = 0,
		fetched = 0,
	}
	for i, r in ROOTS do
		local inst = SkyMaskWalk.resolve(r.path)
		if inst ~= nil then
			w.rootOf[inst] = i
		end
		local names: { [string]: boolean } = {}
		for _, name in r.skip do
			names[name] = true
		end
		w.skipOf[i] = names
		w.extents[i] = { math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge }
	end
	for _, m in SkyMaskWalk.movers() do
		w.pruned[m] = true
	end
	return w
end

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
local function meshSalt(w: Walk, part: BasePart): number
	local mesh = if part:IsA("MeshPart") then part.MeshId else ""
	local fidelity = if part:IsA("TriangleMeshPart") then part.CollisionFidelity.Name else ""
	return w.hash(buffer.fromstring(`{part.ClassName} {mesh} {fidelity}`))
end

-- one BasePart: into its root's extent and top when grow is set (a walk, not a fetch), into the store when it blocks
local function record(w: Walk, part: BasePart, root: number, skipped: boolean, grow: boolean)
	local size = part.Size
	local components = { part.CFrame:GetComponents() }
	local box = SkyMaskPlan.box(components, size.X, size.Y, size.Z)
	local inRoot = root < OUTSIDE_ROOT
	if grow and inRoot and not skipped then
		local e = w.extents[root]
		e[1], e[2], e[3] = math.min(e[1], box.minX), math.min(e[2], box.minY), math.min(e[3], box.minZ)
		e[4], e[5], e[6] = math.max(e[4], box.maxX), math.max(e[5], box.maxY), math.max(e[6], box.maxZ)
	end
	if not (part.Anchored and part.CanQuery and part.Transparency < 1) then
		return
	end
	local kind = kindOf(part)
	local isRay = kind == SkyMaskRaster.Kind.Ray
	local glass = inRoot and not skipped and SkyMaskPlan.isGlass(w.glass, part)
	local salt = if isRay then meshSalt(w, part) else 0
	SkyMaskDriver.add(w.store, kind, root, glass, salt, components, size.X, size.Y, size.Z, if isRay then part else nil)
	if grow then
		w.top = math.max(w.top, box.maxY)
		w.tops[root] = math.max(w.tops[root] or box.maxY, box.maxY)
	else
		w.fetched += 1
	end
	if isRay then
		w.meshes += 1
	end
	if not inRoot then
		w.outside += 1
	end
	if part.CollisionGroup ~= SkyMaskWalk.DefaultGroup then
		w.offGroup += 1
	end
end

-- the GetChildren stack from starts (each an instance and its root number), less the pruned and skip roots
local function walkFrom(
	w: Walk,
	starts: { { inst: Instance, root: number } },
	skip: { [Instance]: boolean },
	grow: boolean,
	step: () -> (),
	progress: (number) -> ()
)
	local insts: { Instance } = {}
	local roots: { number } = {}
	local skips: { boolean } = {}
	for i, s in starts do
		insts[i], roots[i], skips[i] = s.inst, s.root, false
	end
	local n, seen, work = #starts, 0, 0
	-- an instance read or a child pushed is one item: at most about 5 µs (1.8 s over 374,100 parts in Studio)
	local function tick()
		work += 1
		if work % SkyMaskPlan.Stride == 0 then
			progress(seen)
			step()
		end
	end
	while n > 0 do
		-- the stack's slots above n keep stale entries until overwritten; they are only read below n
		local inst, root, skipped = insts[n], roots[n], skips[n]
		n -= 1
		if inst:IsA("BasePart") then
			w.parts += if grow then 1 else 0
			record(w, inst, root, skipped, grow)
		end
		local isRoot = w.rootOf[inst] ~= nil
		-- one engine call, atomic: the widest folder's tens of thousands of children are estimated at a few ms (about
		-- 0.1 µs a child); the pushes after it are stepped
		for _, child in inst:GetChildren() do
			if not (w.pruned[child] or skip[child]) then
				n += 1
				insts[n] = child
				roots[n] = w.rootOf[child] or root
				skips[n] = skipped or (isRoot and w.skipOf[root][child.Name] == true)
			end
			tick()
		end
		seen += 1
		tick()
	end
end

function SkyMaskWalk.world(w: Walk, only: { [number]: boolean }?, step: () -> (), progress: (number) -> ())
	local skip: { [Instance]: boolean } = {}
	if only ~= nil then
		for inst, i in w.rootOf do
			skip[inst] = not only[i]
		end
	end
	walkFrom(w, { { inst = workspace, root = OUTSIDE_ROOT } }, skip, true, step, progress)
end

-- the given roots' instances, as walk starts
local function startsOf(w: Walk, numbers: { number }): { { inst: Instance, root: number } }
	local out: { { inst: Instance, root: number } } = {}
	for inst, i in w.rootOf do
		if table.find(numbers, i) ~= nil then
			table.insert(out, { inst = inst, root = i })
		end
	end
	return out
end

function SkyMaskWalk.roots(w: Walk, numbers: { number }, step: () -> (), progress: (number) -> ())
	walkFrom(w, startsOf(w, numbers), {}, true, step, progress)
end

function SkyMaskWalk.fetchRoots(w: Walk, numbers: { number }, step: () -> (), progress: (number) -> ()): number
	local before = w.fetched
	walkFrom(w, startsOf(w, numbers), {}, false, step, progress)
	return w.fetched - before
end

function SkyMaskWalk.mark(w: Walk, i: number, stamp: string?): SkyMaskPlan.Mark
	local e = w.extents[i]
	local extent = if e ~= nil and e[1] <= e[4]
		then table.freeze({ minX = e[1], minY = e[2], minZ = e[3], maxX = e[4], maxY = e[5], maxZ = e[6] })
		else nil
	return table.freeze({ stamp = stamp, extent = extent, top = w.tops[i] })
end

-- part's root number and whether it sits in that root's skip list, by its ancestors; Outside's number for none
local function locate(w: Walk, part: Instance): (number, boolean)
	local child: Instance = part
	local at = part.Parent
	while at ~= nil and at ~= workspace do
		local i = w.rootOf[at]
		if i ~= nil then
			return i, w.skipOf[i][child.Name] == true
		end
		child = at
		at = at.Parent
	end
	return OUTSIDE_ROOT, false
end

function SkyMaskWalk.fetchBox(
	w: Walk,
	h: SkyMaskPlan.HeaderFields,
	region: { [number]: boolean },
	walked: { [number]: boolean },
	top: number,
	step: () -> ()
): number
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = SkyMaskWalk.movers()
	local side = h.Cell * h.Tile
	local piece = (side + 2 * h.Cell) / FETCH_SPLIT -- a query box's side: the widened tile split
	local size = Vector3.new(piece, math.max(top - h.Base, h.Cell), piece)
	local seen: { [BasePart]: boolean } = {}
	local before = w.fetched
	-- one query box: each part found the first time is recorded when its root was left unwalked
	local function query(x: number, z: number)
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(x, h.Base + size.Y / 2, z), size, params) do
			if not seen[part] then
				seen[part] = true
				local root, skipped = locate(w, part)
				if root < OUTSIDE_ROOT and not walked[root] then
					record(w, part, root, skipped, false)
				end
			end
			step()
		end
		step()
	end
	for tile in region do
		local tx, tz = (tile - 1) % h.TilesX, (tile - 1) // h.TilesX
		local x0, z0 = h.OriginX + tx * side - h.Cell, h.OriginZ + tz * side - h.Cell -- the widened tile's low corner
		for qz = 0, FETCH_SPLIT - 1 do
			for qx = 0, FETCH_SPLIT - 1 do
				query(x0 + (qx + 0.5) * piece, z0 + (qz + 0.5) * piece)
			end
		end
	end
	return w.fetched - before
end

return table.freeze(SkyMaskWalk)
