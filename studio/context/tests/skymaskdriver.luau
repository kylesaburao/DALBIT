--!strict
-- Offline tests for the sky mask build's driver (brief 66 answer 21.24: the pure module
-- studio/context/SkyMaskDriver.luau; docs/detail-notes/66/skymask-algorithm.md section 9 item 4, incremental equals
-- full, through the driver SkyMask runs). Run from the repo root:
--     luau studio/context/tests/skymaskdriver.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The grid is the
-- tests' own, not WeatherConfig.Mask's. A part's numbers are rounded to f32 when the scene is made, as the place holds
-- them, so the store and the references read the same numbers. The mesh rays are a fake: a disc under each Ray part's
-- box, cast as SkyMask casts (from fromY down to toY). The glass rule is the real WetGlass.
local SkyMaskDriver = require("../SkyMaskDriver")
local SkyMaskRaster = require("../SkyMaskRaster")
local SkyMaskPlan = require("../SkyMaskPlan")
local SkyMaskGrid = require("../../sky/client/SkyMaskGrid")
local WetGlass = require("../../sky/client/WetGlass")

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function check(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local K = SkyMaskRaster.Kind
-- the tests' grid: 3 by 2 tiles of 16 cells, 2 studs each (tiles 32 studs a side); cell centres on even X and Z
local BASE, QUANTUM = -20, 0.25
local H = SkyMaskGrid.header(-41, -23, 2, 16, 3, 2, BASE, QUANTUM, "driver")
local NAMES = { "Building", "District" } -- the roots, by number
local IDENTITY = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }

local function f32(v: number): number
	local b = buffer.create(4)
	buffer.writef32(b, 0, v)
	return buffer.readf32(b, 0)
end

-- a part as the walk records it: kind, root, glass, salt, 12 components, size, and a handle for a Ray part
type Part = {
	kind: number,
	root: number,
	glass: boolean,
	salt: number,
	c: { number },
	s: { number },
	handle: string?,
}

local function part(
	kind: number,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	rot: { number }?
): Part
	local c = { x, y, z, table.unpack(rot or IDENTITY) }
	for i, v in c do
		c[i] = f32(v)
	end
	return { kind = kind, root = 1, glass = false, salt = 0, c = c, s = { f32(sx), f32(sy), f32(sz) }, handle = nil }
end

local function with(p: Part, change: { [string]: any }): Part
	local out = table.clone(p)
	for k, v in change do
		(out :: any)[k] = v
	end
	return out
end

local function yaw(a: number): { number }
	local c, s = math.cos(a), math.sin(a)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end

-- the scene: edges kept off the cell centres, so no cell sits on an edge
local ROOF = part(K.Block, -25, 10, -7, 9, 1, 9) -- tile 1 (tx 0, tz 0)
local WEDGE = part(K.Wedge, 39, 14, -10, 6, 3, 8, yaw(0.4)) -- tile 3
local BALL = with(part(K.Ball, 0, 6, 15, 4, 4, 4), { root = 2 }) -- tile 5, the district's
local SPAN = part(K.Block, -9, 4, 9, 7, 1, 7) -- across tiles 1, 2, 4 and 5
-- a glass pane in tile 2 by its +X edge (x 23): its +X face's sky is read 1 stud out, in tile 3
local PANE = with(part(K.Block, 22.4, 3, -5, 0.4, 6, 8), { glass = true })
-- a mesh in tile 5, partly under a slab
local MESH = with(part(K.Ray, 0.5, 10, 19.5, 6, 4, 6), { handle = "mesh" })
local SLAB = part(K.Block, 3.5, 15, 19.5, 3, 1, 9)
local BASE_SCENE = { ROOF, WEDGE, BALL, SPAN, PANE, MESH, SLAB }

-- the fake mesh: a disc of radius 3 round its box's centre, its surface 1 stud under the box's top
local function meshTop(p: Part, x: number, z: number): number?
	local dx, dz = x - p.c[1], z - p.c[3]
	if dx * dx + dz * dz > 9 then
		return nil
	end
	return p.c[2] + p.s[2] / 2 - 1
end

type Casts = { calls: number, handles: { string } }

-- the rays SkyMask casts: down from fromY to toY against the tile's Ray parts only (an Include list of handles)
local function rays(parts: { Part }, casts: Casts): (handles: { string }) -> (number, number, number, number) -> number?
	local byHandle: { [string]: Part } = {}
	for _, p in parts do
		if p.handle ~= nil then
			byHandle[p.handle] = p
		end
	end
	return function(handles: { string })
		table.move(handles, 1, #handles, #casts.handles + 1, casts.handles)
		return function(x: number, z: number, fromY: number, toY: number): number?
			casts.calls += 1
			local best: number? = nil
			for _, handle in handles do
				local y = meshTop(byHandle[handle], x, z)
				if y ~= nil and y <= fromY and y > toY and (best == nil or y > best) then
					best = y
				end
			end
			return best
		end
	end
end

type Build = {
	store: SkyMaskDriver.Store<string>,
	sums: { [string]: SkyMaskPlan.Sums },
	marks: { [string]: SkyMaskPlan.Mark },
	extent: SkyMaskPlan.Box?,
	tiles: { [number]: string },
	glass: { [number]: string },
	dirty: { number },
	stats: SkyMaskDriver.RebuildStats,
	steps: number,
	casts: Casts,
}

-- the wind blows toward -X, so the pane's +X face is windward and its -X face lee; the reach (within the glass region's
-- bound, a tile's side less the read's 1 stud out) ends under the roof by the pane, which spans 13 studs out from the
-- face, so that roof shades every read; the reads a Cell apart, as SkyMask passes them; no solid on the pane's level
-- (the level ray's fake: nothing within reach)
local EXPOSURE: WetGlass.Exposure = {
	wind = { x = -1, z = 0 },
	reach = 12,
	step = H.Cell,
	clearTo = function(): number?
		return nil
	end,
}

local function glassRule(tiles: { [number]: string }): SkyMaskDriver.GlassRule<WetGlass.Face>
	local m = SkyMaskGrid.new(H, tiles)
	return {
		facesOf = function(
			components: { number },
			size: { x: number, y: number, z: number },
			heightAt: (number, number) -> number?
		): { WetGlass.Face }
			return WetGlass.facesOf(components, size, heightAt, EXPOSURE)
		end,
		encode = WetGlass.encode,
		heightAt = function(x: number, z: number): number?
			return SkyMaskGrid.height(m, x, z)
		end,
		centre = function(face: WetGlass.Face): (number, number)
			return face.center.x, face.center.z
		end,
	}
end

-- The changed-roots walk as SkyMask runs it: the roots' stamps now (by name), how the parts of a root left unwalked are
-- fetched over the dirty region (Box: the parts whose box reaches a region tile, as GetPartBoundsInBox gives them;
-- Walk: every part of each root touching the region), and what happened: the walks per root and the parts fetched
local FETCH = table.freeze({ Box = "box", Walk = "walk" })
type Run = { stamps: { [string]: string }, fetch: string, walks: { [string]: number }, fetched: number }

local function runOf(building: string, district: string, fetch: string): Run
	return { stamps = { [NAMES[1]] = building, [NAMES[2]] = district }, fetch = fetch, walks = {}, fetched = 0 }
end

local function boxOf(p: Part): SkyMaskPlan.Box
	return SkyMaskPlan.box(p.c, p.s[1], p.s[2], p.s[3])
end

-- each root's mark from its parts: its stamp, the box round its parts and the highest top
local function markOf(parts: { Part }, root: number, stamp: string?): SkyMaskPlan.Mark
	local extent: SkyMaskPlan.Box? = nil
	local top: number? = nil
	for _, p in parts do
		if p.root == root then
			local box = boxOf(p)
			extent = SkyMaskPlan.union(extent, box)
			top = math.max(top or box.maxY, box.maxY)
		end
	end
	return { stamp = stamp, extent = extent, top = top }
end

-- the parts of the roots not walked that the run's fetch gives over region
local function fetched(
	r: SkyMaskRaster.Raster,
	parts: { Part },
	region: { [number]: boolean },
	walked: { [string]: boolean },
	run: Run,
	from: Build
): { Part }
	local touching: { [string]: boolean } = {}
	for _, name in SkyMaskDriver.touching(from.sums, region, walked) do
		touching[name] = true
	end
	local out: { Part } = {}
	for _, p in parts do
		local name = NAMES[p.root]
		if walked[name] then
			continue
		elseif run.fetch == FETCH.Walk then
			if touching[name] then
				table.insert(out, p)
			end
			continue
		end
		local range = SkyMaskRaster.tiles(r, boxOf(p))
		local reaches = false
		if range ~= nil then
			for tz = range.z0, range.z1 do
				for tx = range.x0, range.x1 do
					reaches = reaches or region[tz * H.TilesX + tx + 1] == true
				end
			end
		end
		if reaches then
			table.insert(out, p)
		end
	end
	return out
end

local function addAll(store: SkyMaskDriver.Store<string>, parts: { Part })
	for _, p in parts do
		SkyMaskDriver.add(store, p.kind, p.root, p.glass, p.salt, p.c, p.s[1], p.s[2], p.s[3], p.handle)
	end
end

-- the driver as SkyMask runs it: from an earlier build when given (its tiles, glass, sums and marks), else a first
-- build. With a run, only the roots whose stamp changed are walked (SkyMaskDriver.changed) and the others' parts over
-- the dirty region are fetched; without one, every root is walked and marked with no stamp
local function build(parts: { Part }, from: Build?, fill: SkyMaskRaster.Filler?, run: Run?): Build
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	local store = SkyMaskDriver.newStore()
	local stamps: { SkyMaskPlan.Stamp } = {}
	for _, name in NAMES do
		table.insert(stamps, { root = name, present = true, stamp = if run ~= nil then run.stamps[name] else nil })
	end
	local toWalk = SkyMaskDriver.changed(stamps, if from ~= nil and run ~= nil then from.marks else nil)
	local walked: { [string]: boolean } = {}
	local marks: { [string]: SkyMaskPlan.Mark } = {}
	for root, name in NAMES do
		walked[name] = toWalk == nil or toWalk[name] == true
		if walked[name] then
			marks[name] = markOf(parts, root, if run ~= nil then run.stamps[name] else nil)
			if run ~= nil then
				run.walks[name] = (run.walks[name] or 0) + 1
			end
		else
			marks[name] = (from :: Build).marks[name]
		end
	end
	local walkedParts: { Part } = {} -- in the scene's order, so a full build's record numbers are the scene's
	for _, p in parts do
		if walked[NAMES[p.root]] then
			table.insert(walkedParts, p)
		end
	end
	addAll(store, walkedParts)
	local steps = 0
	local function step()
		steps += 1
	end
	local fresh = SkyMaskDriver.place(r, store, NAMES, step)
	local sums = SkyMaskDriver.merge(fresh, if from ~= nil then from.sums else {}, walked)
	local dirty = SkyMaskDriver.dirty(H, if from ~= nil then from.sums else nil, sums)
	local region = SkyMaskDriver.region(H, dirty)
	if toWalk ~= nil and run ~= nil and from ~= nil then
		local first = SkyMaskDriver.count(store) + 1
		local more = fetched(r, parts, region, walked, run, from)
		addAll(store, more)
		run.fetched += #more
		SkyMaskDriver.reach(r, store, first, step)
	end
	local index = SkyMaskDriver.index(H, store, step)
	local casts: Casts = { calls = 0, handles = {} }
	local tiles, stats = SkyMaskDriver.rebuild(r, store, index, dirty, if from ~= nil then from.tiles else {}, {
		step = step,
		clock = os.clock,
		rays = rays(parts, casts),
		fill = fill,
	})
	local glass = SkyMaskDriver.glass(H, store, region, if from ~= nil then from.glass else {}, glassRule(tiles), step)
	return {
		store = store,
		sums = sums,
		marks = marks,
		extent = SkyMaskDriver.extent(marks),
		tiles = tiles,
		glass = glass,
		dirty = dirty,
		stats = stats,
		steps = steps,
		casts = casts,
	}
end

local function sameMaps(a: { [number]: string }, b: { [number]: string }, what: string)
	for index, s in a do
		eq(b[index], s, `{what}: index {index}`)
	end
	for index, s in b do
		eq(a[index], s, `{what}: index {index}`)
	end
end

-- the ray oracle: every cell's height, the highest of the painted solids (SkyMaskRaster.topAt) and the meshes
local function oracle(parts: { Part }): SkyMaskRaster.Filler
	return SkyMaskRaster.rayFiller(function(x: number, z: number): number?
		local best: number? = nil
		for _, p in parts do
			local y = if p.kind == K.Ray
				then meshTop(p, x, z)
				else SkyMaskRaster.topAt(SkyMaskRaster.shape(p.kind, p.c, p.s[1], p.s[2], p.s[3]), x, z)
			if y ~= nil and y >= BASE and (best == nil or y > best) then
				best = y
			end
		end
		return best
	end)
end

-- catches: the driver losing a part from a tile (a wrong count, prefix or slot in the counting sort, a part across
-- tiles listed in one only), painting with the wrong filler or casting rays outside the mesh tiles
test("a first build equals the ray oracle tile for tile, rays cast only in the mesh's tile", function()
	local full = build(BASE_SCENE)
	local rayed = build(BASE_SCENE, nil, oracle(BASE_SCENE))
	eq(#full.dirty, H.TilesX * H.TilesZ, "a first build fills every tile")
	sameMaps(full.tiles, rayed.tiles, "raster against the oracle")
	check(full.casts.calls > 0, "the mesh's cells were cast")
	eq(table.concat(full.casts.handles, " "), "mesh", "one Include list, the mesh's tile's")
	eq(full.stats.meshes, 1, "one mesh met")
	eq(full.stats.rays, full.casts.calls, "the rays counted")
	check(full.steps >= 3 * #BASE_SCENE, "step after each part in place and both index passes")
	local tile = SkyMaskGrid.decodeTile(H, full.tiles[5])
	-- cell (4, 5) of tile 5: centre (0, 20), under the mesh and not the slab, raised to the mesh's surface
	eq(SkyMaskGrid.codeAt(H, tile, 4, 5), SkyMaskGrid.codeOf(H, meshTop(MESH, 0, 20), 0, 20), "the mesh's cell")
end)

-- catches: the index listing a part in a tile its box doesn't reach or missing one it does
test("index: each tile lists exactly the parts whose tiles reach it", function()
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	local b = build(BASE_SCENE)
	local index = SkyMaskDriver.index(H, b.store, function() end)
	for tile = 1, H.TilesX * H.TilesZ do
		local tx, tz = (tile - 1) % H.TilesX, (tile - 1) // H.TilesX
		local want: { string } = {}
		for i, p in BASE_SCENE do
			local range = SkyMaskRaster.tiles(r, SkyMaskPlan.box(p.c, p.s[1], p.s[2], p.s[3]))
			if range ~= nil and tx >= range.x0 and tx <= range.x1 and tz >= range.z0 and tz <= range.z1 then
				table.insert(want, tostring(i))
			end
		end
		local got: { number } = {}
		local first = buffer.readu32(index.starts, (tile - 1) * 4)
		local last = buffer.readu32(index.starts, tile * 4) - 1
		for slot = first, last do
			table.insert(got, buffer.readu32(index.items, slot * 4))
		end
		table.sort(got)
		eq(table.concat(got, " "), table.concat(want, " "), `tile {tile}`)
	end
end)

-- catches: a thin pane between two cell centres given no tile (so its changes and its glass are lost)
test("tiles: a pane thinner than a cell, between centres, still has its tile", function()
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	local between = SkyMaskPlan.box({ 1, 3, -5, table.unpack(IDENTITY) }, 0.2, 6, 8) -- centres are even: x 1 is between
	eq(SkyMaskRaster.cells(r, between), nil, "the raster's footprint holds no centre")
	local t = SkyMaskRaster.tiles(r, between) :: SkyMaskRaster.Range
	eq(`{t.x0} {t.x1} {t.z0} {t.z1}`, "1 1 0 0", "tiles still gives its tile")
	local outside = SkyMaskPlan.box({ 500, 0, 0, table.unpack(IDENTITY) }, 2, 2, 2)
	eq(SkyMaskRaster.tiles(r, outside), nil, "a part outside the grid has none")
end)

-- catches: an incremental rebuild that differs from a full one (a stale tile kept, a dirty tile missed, glass not
-- redone round a changed tile, an old glass bucket kept where the faces went), one that repaints more than it must, a
-- change that leaves its tiles' sums equal (re-kind or lift: a field missing from the hash, the kind left out), or a
-- sum that depends on the order parts arrive in
test(
	"incremental equals full: move, add, remove, re-kind, lift, a mesh's asset, a glass flag, a roof by the pane",
	function()
		local first = build(BASE_SCENE)
		local moved = with(ROOF, { c = { f32(7), ROOF.c[2], ROOF.c[3], table.unpack(IDENTITY) } }) -- tile 1 to tile 2
		local roofByPane = part(K.Block, 30, 20, -5, 13, 1, 10) -- tile 3 only: shades the pane's +X face from there
		local cases: { { name: string, parts: { Part }, want: string } } = {
			{ name = "move", parts = { moved, WEDGE, BALL, SPAN, PANE, MESH, SLAB }, want = "1 2" },
			{ name = "add", parts = { ROOF, WEDGE, BALL, SPAN, PANE, MESH, SLAB, moved }, want = "2" },
			{ name = "remove", parts = { ROOF, BALL, SPAN, PANE, MESH, SLAB }, want = "3" },
			{
				name = "re-kind",
				parts = { ROOF, WEDGE, with(BALL, { kind = K.Block }), SPAN, PANE, MESH, SLAB },
				want = "5",
			},
			{
				name = "lift",
				parts = {
					ROOF,
					WEDGE,
					with(BALL, { c = { BALL.c[1], f32(6.001), BALL.c[3], table.unpack(IDENTITY) } }),
					SPAN,
					PANE,
					MESH,
					SLAB,
				},
				want = "5",
			},
			{ name = "the order parts arrive in", parts = { SLAB, MESH, PANE, SPAN, BALL, WEDGE, ROOF }, want = "" },
			{
				name = "a mesh's asset (its salt)",
				parts = { ROOF, WEDGE, BALL, SPAN, PANE, with(MESH, { salt = 77 }), SLAB },
				want = "5",
			},
			{
				name = "the pane no longer glass",
				parts = { ROOF, WEDGE, BALL, SPAN, with(PANE, { glass = false }), MESH, SLAB },
				want = "2",
			},
			{
				name = "a roof by the pane",
				parts = { ROOF, WEDGE, BALL, SPAN, PANE, MESH, SLAB, roofByPane },
				want = "3",
			},
			{
				name = "a part moved to the other root",
				parts = { ROOF, WEDGE, with(BALL, { root = 1 }), SPAN, PANE, MESH, SLAB },
				want = "5",
			},
		}
		for _, case in cases do
			local full = build(case.parts)
			local incremental = build(case.parts, first)
			eq(table.concat(incremental.dirty, " "), case.want, `{case.name}: the dirty tiles`)
			eq(incremental.stats.tiles, #incremental.dirty, `{case.name}: only the dirty tiles filled`)
			sameMaps(incremental.tiles, full.tiles, `{case.name}: tiles`)
			sameMaps(incremental.glass, full.glass, `{case.name}: glass`)
		end
		-- the roof by the pane dries the pane's +X face (its windward one, the -X face lee), a bucket of tile 2 that the
		-- roof's tile 3 doesn't hold
		local shaded = build({ ROOF, WEDGE, BALL, SPAN, PANE, MESH, SLAB, roofByPane }, first)
		check(first.glass[2] ~= nil and WetGlass.count(first.glass[2]) == 1, "the windward face wet before")
		eq(shaded.glass[2], nil, "no face wet after")
		-- with no glass left in tile 2, its bucket goes
		local dry = build({ ROOF, WEDGE, BALL, SPAN, with(PANE, { glass = false }), MESH, SLAB }, first)
		eq(dry.glass[2], nil, "no bucket where the faces went")
	end
)

-- catches: a dirty test that misses a root present on one side only, or reads unchanged sums as dirty
test("dirty: none for the same scene, every tile from nothing, a root gone dirties its tiles", function()
	local first = build(BASE_SCENE)
	local again = build(BASE_SCENE, first)
	eq(#again.dirty, 0, "the same scene")
	eq(again.stats.tiles, 0, "nothing filled")
	sameMaps(again.tiles, first.tiles, "tiles kept")
	sameMaps(again.glass, first.glass, "glass kept")
	local noDistrict = build({ ROOF, WEDGE, SPAN, PANE, MESH, SLAB }, first)
	eq(table.concat(noDistrict.dirty, " "), "5", "the district's root gone")
end)

-- the scene with the pane under the district, so a building change by it needs a part of the unwalked root
local DISTRICT_PANE = with(PANE, { root = 2 })
local ROOTED = { ROOF, WEDGE, BALL, SPAN, DISTRICT_PANE, MESH, SLAB }

-- catches: a changed-roots rebuild that differs from a full one (an unwalked root's part over a dirty tile not
-- fetched, so the repaint loses it, or its pane by a dirty tile not fetched, so the glass loses it; its sums dropped or
-- taken fresh), that walks a root whose stamp didn't move, or whose grid extent differs from the full walk's
test(
	"changed roots: the building changed and the district not, the district unwalked and the tiles a full rebuild's",
	function()
		local first = build(ROOTED, nil, nil, runOf("A1", "B1", FETCH.Box))
		local lifted = with(SLAB, { c = { SLAB.c[1], f32(16), SLAB.c[3], table.unpack(IDENTITY) } }) -- tile 5, by the ball
		local roofByPane = part(K.Block, 30, 20, -5, 13, 1, 10) -- tile 3: the district's pane in tile 2 is in the region
		local cases: { { name: string, parts: { Part }, want: string } } = {
			{ name = "the slab lifted", parts = { ROOF, WEDGE, BALL, SPAN, DISTRICT_PANE, MESH, lifted }, want = "5" },
			{
				name = "a roof by the pane",
				parts = { ROOF, WEDGE, BALL, SPAN, DISTRICT_PANE, MESH, SLAB, roofByPane },
				want = "3",
			},
		}
		for _, case in cases do
			local full = build(case.parts)
			for _, fetch in { FETCH.Box, FETCH.Walk } do
				local run = runOf("A2", "B1", fetch)
				local b = build(case.parts, first, nil, run)
				local what = `{case.name}, {fetch}`
				eq(run.walks[NAMES[1]], 1, `{what}: the building walked`)
				eq(run.walks[NAMES[2]], nil, `{what}: the district not walked`)
				check(run.fetched > 0, `{what}: the district's parts by the dirty tiles fetched`)
				eq(table.concat(b.dirty, " "), case.want, `{what}: the dirty tiles`)
				sameMaps(b.tiles, full.tiles, `{what}: tiles`)
				sameMaps(b.glass, full.glass, `{what}: glass`)
				local e, fe = b.extent :: SkyMaskPlan.Box, full.extent :: SkyMaskPlan.Box
				check(
					e.minX == fe.minX
						and e.minZ == fe.minZ
						and e.maxX == fe.maxX
						and e.maxZ == fe.maxZ
						and e.minY == fe.minY,
					`{what}: the merged extent is the full walk's`
				)
				local still = runOf("A2", "B1", fetch)
				local again = build(case.parts, b, nil, still)
				eq(#again.dirty, 0, `{what}: the stored sums and marks carry on`)
				eq(next(still.walks), nil, `{what}: nothing walked when no stamp moved`)
			end
		end
		-- the pane's windward face reads the roof's shade: the fetched pane really was in the glass pass (a pane left out
		-- would keep its stored wet face)
		local shaded = build(cases[2].parts, first, nil, runOf("A2", "B1", FETCH.Box))
		check(first.glass[2] ~= nil and WetGlass.count(first.glass[2]) == 1, "the windward face wet before")
		eq(shaded.glass[2], nil, "no face wet after the roof by the pane")
	end
)

-- catches: a stamp moved with no geometry change that dirties tiles or walks the wrong root, or a build that trusts
-- marks it can't (a root unstamped now or when stored, a mark missing) instead of walking everything
test(
	"changed roots: the district's stamp alone walks the district and dirties nothing; no trust, every root",
	function()
		local first = build(ROOTED, nil, nil, runOf("A1", "B1", FETCH.Box))
		local run = runOf("A1", "B2", FETCH.Box)
		local b = build(ROOTED, first, nil, run)
		eq(run.walks[NAMES[2]], 1, "the district walked")
		eq(run.walks[NAMES[1]], nil, "the building not walked")
		eq(#b.dirty, 0, "no dirty tiles")
		eq(b.stats.tiles, 0, "nothing filled")
		local stamps: { SkyMaskPlan.Stamp } =
			{ { root = NAMES[1], present = true, stamp = "A1" }, { root = NAMES[2], present = true, stamp = "B2" } }
		eq(SkyMaskDriver.changed(stamps, nil), nil, "no stored marks: every root")
		eq(
			SkyMaskDriver.changed(stamps, { [NAMES[1]] = first.marks[NAMES[1]] }),
			nil,
			"a root with no mark: every root"
		)
		local unstampedNow: { SkyMaskPlan.Stamp } = { stamps[1], { root = NAMES[2], present = true, stamp = nil } }
		eq(SkyMaskDriver.changed(unstampedNow, first.marks), nil, "a root unstamped now: every root")
		local unstampedThen = build(ROOTED) -- marked with no stamps
		eq(SkyMaskDriver.changed(stamps, unstampedThen.marks), nil, "a root unstamped when stored: every root")
		local merged = SkyMaskDriver.merge(
			{},
			{ kept = first.sums[NAMES[1]], old = first.sums[NAMES[1]] },
			{ kept = false }
		)
		check(
			merged.kept ~= nil and merged.old == nil,
			"merge keeps an unwalked root's sums and drops a root it doesn't name"
		)
		local gone: { SkyMaskPlan.Stamp } = { stamps[1], { root = NAMES[2], present = false, stamp = nil } }
		local walk = SkyMaskDriver.changed(gone, first.marks) :: { [string]: boolean }
		eq(walk[NAMES[2]], true, "a root gone from the Workspace walks (its sums go)")
		eq(walk[NAMES[1]], nil, "and only it")
	end
)

-- catches: bad records accepted (a root out of range, a short CFrame)
test("add refuses a root out of range and a short CFrame", function()
	local store = SkyMaskDriver.newStore()
	check(not pcall(SkyMaskDriver.add, store, K.Block, 0, false, 0, ROOF.c, 1, 1, 1, nil), "root 0")
	check(not pcall(SkyMaskDriver.add, store, K.Block, 256, false, 0, ROOF.c, 1, 1, 1, nil), "root 256")
	check(not pcall(SkyMaskDriver.add, store, K.Block, 1, false, 0, { 0, 0, 0 }, 1, 1, 1, nil), "3 components")
	eq(SkyMaskDriver.count(store), 0, "nothing recorded")
	for _ = 1, 3000 do -- past the first capacity, so the buffer grows
		SkyMaskDriver.add(store, K.Block, 1, false, 0, ROOF.c, 1, 2, 3, nil)
	end
	local out: { number } = {}
	local kind, sx, sy, sz = SkyMaskDriver.read(store, 3000, out)
	eq(`{kind} {sx} {sy} {sz} {out[1]}`, `{K.Block} 1 2 3 {ROOF.c[1]}`, "the last record reads back")
end)

-- catches: the rebuilt tiles' sizes read from the wrong codes (a stale buffer, the empty tile's shortcut skipped or
-- given another tile's codes), so the stats line's plain and delta totals misreport the encoder
test("rebuild tells each dirty tile's string and codes, the empty tile's shortcut included", function()
	local r = SkyMaskRaster.new(SkyMaskGrid, H)
	local store = SkyMaskDriver.newStore()
	addAll(store, { ROOF }) -- tile 1 only: tiles 2 to 6 are empty, all but the first by the shortcut
	SkyMaskDriver.place(r, store, NAMES, function() end)
	local index = SkyMaskDriver.index(H, store, function() end)
	local dirty = SkyMaskDriver.dirty(H, nil, {})
	local told: { string } = {}
	local tiles = SkyMaskDriver.rebuild(r, store, index, dirty, {}, {
		step = function() end,
		clock = os.clock,
		encoded = function(tile: string, codes: buffer)
			eq(SkyMaskGrid.encodeCodes(H, codes), tile, "the codes are the tile's")
			table.insert(told, tile)
		end,
	})
	eq(#told, #dirty, "one call per dirty tile")
	for i, tile in dirty do
		eq(told[i], tiles[tile], `tile {tile}'s string`)
	end
end)

-- A sample of the world's counts (docs/detail-notes/66/skymask-algorithm.md sections 6 and 9 item 9): blocking parts over
-- 1,295 tiles (37 by 35, kept 8 cells a side so the offline run stays short: a tile's encode is charged its Studio
-- time, not run at its Studio size). Each item's cost, from the Studio build's stats: a part 5 µs (the walk's 1.8 s over
-- 374,100 parts, the dearest per-part cost measured), a tile's encode 0.39 ms (0.5 s over 1,295 tiles), a cheap item
-- (a read, a compare, a short line) 1 µs, an entry packed or read back 50 µs (one %q of a tile's string, or a few lines
-- parsed, at C speed)
local WORLD_PARTS = 20000
local WH = SkyMaskGrid.header(0, 0, 2, 8, 37, 35, 0, QUANTUM, "world")
local WORLD_TILES = WH.TilesX * WH.TilesZ
local PART = 5e-6
local ENCODE = 0.5 / 1295
local CHEAP = 1e-6
local ENTRY = 50e-6

-- a fake clock that charges per item: work(step, charge) runs the phase; each step charges per (the items one step
-- closes) up to total (every item's cost), charge(c) charges a callback's item as it runs, and whatever was not charged
-- ends the last slice, so a loop that steps too rarely, or never, runs its items' time in one slice. Returns the
-- slicer's stats and the steps taken
type Charge = (seconds: number) -> ()
local function metered(
	total: number,
	per: number,
	work: (step: () -> (), charge: Charge) -> ()
): (SkyMaskPlan.SliceStats, number)
	local t, charged, steps = 0, 0, 0
	local s = SkyMaskPlan.slicer(function(): number
		return t
	end, function()
		t += 1 / 60
	end, function(): boolean
		return false
	end)
	work(function()
		steps += 1
		local c = math.min(per, math.max(total - charged, 0))
		t += c
		charged += c
		SkyMaskPlan.step(s)
	end, function(c: number)
		t += c
		charged += c
	end)
	t += math.max(total - charged, 0)
	return SkyMaskPlan.finish(s), steps
end

-- total seconds of work stayed within the budget plus one step (per), and yielded when it had to (spec 9 item 9: and
-- within twice the budget)
local function within(stats: SkyMaskPlan.SliceStats, total: number, per: number, what: string)
	check(stats.yields > 0 or total < SkyMaskPlan.Budget, `{what}: it yields`)
	check(stats.maxSlice <= SkyMaskPlan.Budget + per, `{what}: the longest slice {stats.maxSlice * 1000} ms`)
	check(stats.maxSlice <= 2 * SkyMaskPlan.Budget, `{what}: within twice the budget`)
end

-- the world's grid functions, with a hash that costs nothing offline (the place charges its time) and an encode that
-- charges a tile's Studio time
local function worldGrid(charge: Charge?): SkyMaskRaster.Grid
	return {
		Centre = SkyMaskGrid.Centre,
		codeOf = SkyMaskGrid.codeOf,
		encodeCodes = function(h: SkyMaskRaster.Header, codes: buffer): string
			if charge ~= nil then
				charge(ENCODE)
			end
			return SkyMaskGrid.encodeCodes(h, codes)
		end,
		hash = function(_b: buffer): number
			return 0
		end,
	}
end

-- WORLD_PARTS small blocks seeded over the grid and up to 600 studs, in two roots, every GLASS_EVERY-th glass
local GLASS_EVERY = 300
local worldStore: SkyMaskDriver.Store<string> = SkyMaskDriver.newStore()
do
	local seed = 4242
	local function random(): number
		seed = (seed * 1103515245 + 12345) % 2 ^ 31
		return seed / 2 ^ 31
	end
	local c = { 0, 0, 0, table.unpack(IDENTITY) }
	local spanX, spanZ = WH.TilesX * WH.Tile * WH.Cell, WH.TilesZ * WH.Tile * WH.Cell
	for i = 1, WORLD_PARTS do
		c[1], c[2], c[3] = f32(random() * spanX), f32(random() * 600), f32(random() * spanZ)
		SkyMaskDriver.add(worldStore, K.Block, 1 + i % 2, i % GLASS_EVERY == 0, 0, c, 1, 1, 1)
	end
end
local worldRaster = SkyMaskRaster.new(worldGrid(), WH)

-- catches: a loop over the world's parts or tiles with no step in it (the sums, the counting sort's passes, the
-- dirty tiles, the region), so its whole time runs in one slice
test("slices at the world's counts: place, index, dirty and region stay within the budget plus one step", function()
	local sums: { [string]: SkyMaskPlan.Sums } = {}
	local stats = metered(WORLD_PARTS * PART, PART, function(step)
		sums = SkyMaskDriver.place(worldRaster, worldStore, NAMES, step)
	end)
	within(stats, WORLD_PARTS * PART, PART, "place")
	local index: SkyMaskDriver.Index? = nil
	within((metered(2 * WORLD_PARTS * PART, PART, function(step)
		index = SkyMaskDriver.index(WH, worldStore, step)
	end)), 2 * WORLD_PARTS * PART, PART, "index")
	check(index ~= nil, "indexed")
	-- old: the same sums with one root's prints moved, so every tile compares and many differ
	local old: { [string]: SkyMaskPlan.Sums } = { [NAMES[1]] = sums[NAMES[1]], [NAMES[2]] = {} }
	for tile, p in sums[NAMES[2]] do
		old[NAMES[2]][tile] = { count = p.count, sum = (p.sum + tile % 2) % 2 ^ 32 }
	end
	-- each pass reads every tile: one per root compared, then the collection; the world's is a few ms in all, so
	-- its stride is checked by the steps it takes
	local passes = #NAMES + 1
	local cheap = SkyMaskPlan.Stride * CHEAP
	local dirty: { number } = {}
	local dirtyStats, dirtySteps = metered(passes * WORLD_TILES * CHEAP, cheap, function(step)
		dirty = SkyMaskDriver.dirty(WH, old, sums, step)
	end)
	within(dirtyStats, passes * WORLD_TILES * CHEAP, cheap, "dirty")
	eq(dirtySteps, passes * (WORLD_TILES // SkyMaskPlan.Stride), "dirty: a step every Stride tiles of each pass")
	check(#dirty > 0, "tiles differ")
	local _, regionSteps = metered(WORLD_TILES * CHEAP, cheap, function(step)
		SkyMaskDriver.region(WH, SkyMaskDriver.dirty(WH, nil, sums, step), step)
	end)
	eq(regionSteps, 2 * (WORLD_TILES // SkyMaskPlan.Stride), "dirty from nothing and region: a step every Stride tiles")
end)

-- catches: a tile rebuilt or a glass pass run with no step between its parts, a dense tile the plane skips almost whole
-- read in one stretch, or a tile's phases not told (the slicer's label)
test("slices at the world's counts: rebuild and glass stay within the budget plus one step, phases told", function()
	local index = SkyMaskDriver.index(WH, worldStore, function() end)
	local placed = buffer.readu32(index.starts, WORLD_TILES * 4) -- the parts' places over every tile
	local every = SkyMaskDriver.dirty(WH, nil, {})
	local phases: { string } = {}
	local tiles: { [number]: string } = {}
	-- each place is two steps of a part's work (its shape made, then painted or skipped); each tile one encode
	local total = 2 * placed * PART + WORLD_TILES * ENCODE
	local per = math.max(PART, ENCODE)
	within((metered(total, PART, function(step, charge)
		local r = SkyMaskRaster.new(worldGrid(charge), WH)
		tiles = SkyMaskDriver.rebuild(r, worldStore, index, every, {}, {
			step = step,
			clock = function(): number
				return 0
			end,
			phase = function(phase: string)
				if phases[#phases] ~= phase then
					table.insert(phases, phase)
				end
			end,
		})
	end)), total, per, "rebuild")
	local P = SkyMaskPlan.Phase
	eq(table.concat(phases, " ", 1, 4), `{P.Paint} {P.Rays} {P.Encode} {P.Paint}`, "each tile's phases told in order")
	-- the glass: every part looked at (a flag read, cheap), each pane's faces made and each region tile encoded at a
	-- part's cost, through a fake rule of one face at the pane's centre
	local panes = WORLD_PARTS // GLASS_EVERY
	local side = WH.Cell * WH.Tile
	local rule: SkyMaskDriver.GlassRule<{ x: number, z: number }> = {
		facesOf = function(c: { number }): { { x: number, z: number } }
			return { { x = c[1], z = c[3] } }
		end,
		encode = function(h: SkyMaskRaster.Header, faces: { { x: number, z: number } }): ({ [number]: string }, number)
			local f = faces[1]
			local tile = math.floor((f.z - h.OriginZ) / side) * h.TilesX + math.floor((f.x - h.OriginX) / side) + 1
			return { [tile] = "g" }, 0
		end,
		heightAt = function(): number?
			return nil
		end,
		centre = function(face: { x: number, z: number }): (number, number)
			return face.x, face.z
		end,
	}
	local glassTotal = WORLD_PARTS * CHEAP + (2 * panes + WORLD_TILES) * PART
	within((metered(glassTotal, PART, function(step)
		SkyMaskDriver.glass(WH, worldStore, SkyMaskDriver.region(WH, every), {}, rule, step)
	end)), glassTotal, PART, "glass")
	check(next(tiles) ~= nil, "tiles built")
end)

-- catches: the sums written, packed or read back in one stretch (the world's sums text is about 100 KB, its tiles' 1 MB)
test("slices: sumsEntries, pack and readSums at the world's counts stay within the budget plus one step", function()
	local byRoot: { [string]: SkyMaskPlan.Sums } = { a = {}, b = {} }
	local prints = 0
	for index = 1, WORLD_TILES do
		local p = SkyMaskPlan.newPrint()
		SkyMaskPlan.addValue(p, index)
		byRoot.a[index] = p
		prints += 1
		if index % 2 == 0 then
			byRoot.b[index] = p
			prints += 1
		end
	end
	local entries: { [number]: string } = {}
	-- the world's sums text is a few ms in all, under one budget: its stride is checked by the steps it takes
	local cheap = SkyMaskPlan.Stride * CHEAP
	local lines = (prints + WORLD_TILES) * CHEAP
	local sumsStats, steps = metered(lines, cheap, function(step)
		entries = SkyMaskPlan.sumsEntries(
			SkyMaskPlan.settingsLine({
				cell = WH.Cell,
				tile = WH.Tile,
				quantum = QUANTUM,
				encoding = SkyMaskGrid.Encoding,
				reach = EXPOSURE.reach,
				windX = EXPOSURE.wind.x,
				windZ = EXPOSURE.wind.z,
				glazing = { "GlassA" },
			}),
			byRoot,
			nil,
			step
		)
	end)
	within(sumsStats, lines, cheap, "sumsEntries")
	eq(steps, (prints + WORLD_TILES) // SkyMaskPlan.Stride, "a step every Stride lines and entries joined")
	local tiles: { [number]: string } = {}
	for index = 1, WORLD_TILES do
		tiles[index] = string.rep("A", 800) -- the world's 1 MB of tiles, about 800 characters each
	end
	within((metered(WORLD_TILES * ENTRY, ENTRY, function(step)
		SkyMaskPlan.pack(tiles, 100000, step)
	end)), WORLD_TILES * ENTRY, ENTRY, "pack")
	local count = 0
	for _ in entries do
		count += 1
	end
	local _, back = nil, nil :: { [string]: SkyMaskPlan.Sums }?
	within((metered(count * ENTRY, ENTRY, function(step)
		_, back = SkyMaskPlan.readSums(entries, step)
	end)), count * ENTRY, ENTRY, "readSums")
	eq((back :: { [string]: SkyMaskPlan.Sums }).b[2].sum, 2, "read back")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skymaskdriver: " .. table.concat(failed, ", "))
end
