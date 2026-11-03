--!strict
-- Seoul 2100's towers: the facade's pure derivation (brief 42, s4), for SeoulTowersFacade. No Roblox API; values passed in.
--   SeoulTowersFacade.facadeRows(facade) -> FacadeRows: the facade's parts as decoded records, in chunk models under
--     each tower's model (<key>_Shaft_<n>: glass, facet edges and slab edges; <key>_Detail_<n>: mullions, spandrels,
--     lit panels and people; at most detail.chunkCap parts each). A part whose geometry is degenerate is left out,
--     counted in `skipped` and warned once per tower.
--   SeoulTowersFacade.mix(seed, n, detail) -> number: the facade's integer hash (seoul_towers.py's mix).
--   SeoulTowersFacade.Geometry: triangle, member, angles, axes, ported from seoul_towers_rows.py (the same rows).
--   SeoulTowersFacade.Names: the chunk families (Shaft, Detail) and the parts' Meta components (Component).
-- THE FACADE follows seoul_towers.py's "THE FACADE RULE" (the contract; FacadeCount is its count), every value from
-- Facade.detail. Depths are insets from the loft's outline (positive inward), each line a mitred offset of the loft's
-- polygon at that z, so neighbouring facets meet at their corners. The glass line is glassIn inside the outline:
--   glass: per piece and facet two triangles, each two wedges (Geometry.triangle), their outer face on the glass line;
--   facet edges: a member per vertex, finD deep, its outer face set inside the outline, its depth along the corner's
--     bisector; mullions: fin2D deep, their inner face set into the glass, at the rule's fractions of each facet;
--   slab edges (2 edge tall) from set into the glass out to slabOut past the outline; spandrels (spandrel tall, their
--     top set into the slab edge) from set into the glass out spandrelOut;
--   lit panels and people stand on the glass's outer face, as the context's (Context.luau floorLine: the tower glass
--     is opaque): a panel litT out (set into the glass), its people in front of it out to personD (set into it). Both
--     are upright boxes in the facet's plane (local Y up the facet), so a part's bottom is Position.Y - Size.Y / 2 as
--     CityLights reads it, and a panel and its people share it.
-- Types: Facade, Detail, RawTower, FacadeTower, Ring, Band, Geo, PartRec, ModelRec, MetaRec, NameRec, FacadeRows.
-- Test: python3 studio/context/tests/seoul_towers_build.py (seoul_towers_build.luau).
-- ModuleScript at ServerStorage.DalbitContext.SeoulTowersFacade. Mirror of studio/context/SeoulTowersFacade.luau in the
-- project folder.
local SeoulNames = require("./SeoulNames")

local R = SeoulNames.Rows

local NAMES = table.freeze({
	-- the facade's chunk families under a tower's model: <key><ChunkSeparator><family><ChunkSeparator><n>
	Shaft = "Shaft",
	Detail = "Detail",
	-- the facade parts' Meta component types
	Component = table.freeze({
		Glass = "facade_glass",
		Edge = "facet_edge",
		Mullion = "mullion",
		SlabEdge = "slab_edge",
		Spandrel = "spandrel",
		Lit = "lit_panel",
		Person = "person",
	}),
})

-- seoul_towers_rows.py's limits (Python's, mirrored: Luau can't read them): a vector shorter than UNIT_EPS has no
-- direction; a wedge side under MIN_LEG is degenerate
local UNIT_EPS = 1e-9
local MIN_LEG = 1e-2

-- ---------------------------------------------------------------------------------------------------- types
export type Ring = { z: number, v: { number } }
export type Band = { z0: number, z1: number }
export type Detail = {
	glassFinish: string,
	clearFinish: string,
	edgeFinish: string,
	slabFinish: string,
	spandrelFinish: string,
	litFinish: string,
	personFinish: string,
	glassT: number,
	glassIn: number,
	finW: number,
	finD: number,
	fin2W: number,
	fin2D: number,
	mullionPitch: number,
	slabOut: number,
	spandrel: number,
	edge: number,
	spandrelOut: number,
	litT: number,
	personW: { number },
	personH: { number },
	personD: number,
	people: number,
	lit: number,
	set: number,
	hashMod: number,
	hashMul: number,
	hashStride: number,
	panelName: string,
	personName: string,
	keyStep: number,
	reservedNames: { string },
	chunkCap: number,
}
-- a tower as the Facade table holds it, and with its Meta group
export type RawTower = {
	key: string,
	sourceId: string,
	sides: number,
	rings: { Ring },
	floorStep: number,
	lobbyTop: number,
	top: number,
	seed: number,
	model: number,
	clearBands: { Band },
}
export type FacadeTower = RawTower & { group: string }
export type Facade = { detail: Detail, towers: { FacadeTower } }
-- a part's centre (plan studs, z above the street), size in its own axes and angles (rows.md's transform)
export type Geo = {
	cx: number,
	cy: number,
	cz: number,
	sx: number,
	sy: number,
	sz: number,
	yaw: number,
	pitch: number,
	roll: number,
}
-- a facade part: meta and model index FacadeRows' own lists
export type PartRec = { shape: string, geo: Geo, finish: string, meta: number, flags: string, model: number }
-- a chunk model: parent a Models index of the section's own rows (the tower's model)
export type ModelRec = { name: string, parent: number }
export type MetaRec = { sourceId: string, group: string, component: string, placement: string }
export type NameRec = { part: number, name: string }
export type FacadeRows = {
	models: { ModelRec },
	parts: { PartRec },
	metas: { MetaRec },
	names: { NameRec },
	skipped: number,
}
local SeoulTowersFacade = {}

-- ---------------------------------------------------------------------------------------------------- vectors
type P3 = { x: number, y: number, z: number }
type Poly = { P3 }
type Angles = { yaw: number, pitch: number, roll: number }

local function p3(x: number, y: number, z: number): P3
	return { x = x, y = y, z = z }
end

local function sub(a: P3, b: P3): P3
	return p3(a.x - b.x, a.y - b.y, a.z - b.z)
end

local function add(a: P3, b: P3): P3
	return p3(a.x + b.x, a.y + b.y, a.z + b.z)
end

local function scale(a: P3, k: number): P3
	return p3(a.x * k, a.y * k, a.z * k)
end

local function dot(a: P3, b: P3): number
	return a.x * b.x + a.y * b.y + a.z * b.z
end

local function cross(a: P3, b: P3): P3
	return p3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end

local function len(a: P3): number
	return math.sqrt(dot(a, a))
end

local function unit(a: P3): P3?
	local n = len(a)
	if n < UNIT_EPS then
		return nil
	end
	return scale(a, 1 / n)
end

local function lerp(a: P3, b: P3, t: number): P3
	return p3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
end

-- ---------------------------------------------------------------------------------------------------- the transform
-- A local offset (X along sx, Y along sz, Z along sy) turned as the builder's CFrame turns it, as a plan offset: roll
-- about local X, then pitch about Z, then yaw about Y, world (x, y, z) read back as plan (x, -z, y) (Kit.world).
local function turn(l: P3, yaw: number, pitch: number, roll: number): P3
	local x, y, z = l.x, l.y, l.z
	local c, s = math.cos(math.rad(roll)), math.sin(math.rad(roll))
	y, z = y * c - z * s, y * s + z * c
	c, s = math.cos(math.rad(pitch)), math.sin(math.rad(pitch))
	x, y = x * c - y * s, x * s + y * c
	c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	x, z = x * c + z * s, -x * s + z * c
	return p3(x, -z, y)
end

local E1, E2, E3 = p3(1, 0, 0), p3(0, 1, 0), p3(0, 0, 1)

-- a part's local axes as plan unit vectors
local function axes(yaw: number, pitch: number, roll: number): (P3, P3, P3)
	return turn(E1, yaw, pitch, roll), turn(E2, yaw, pitch, roll), turn(E3, yaw, pitch, roll)
end

-- the angles putting local X along xAxis and local Y along yAxis (made square to xAxis first); nil when degenerate
local function angles(xAxis: P3, yAxis: P3): Angles?
	local x = unit(xAxis)
	if x == nil then
		return nil
	end
	local y = unit(sub(yAxis, scale(x, dot(yAxis, x))))
	if y == nil then
		return nil
	end
	local yaw = math.deg(math.atan2(x.y, x.x))
	local pitch = math.deg(math.asin(math.clamp(x.z, -1, 1)))
	local _, y0, z0 = axes(yaw, pitch, 0)
	return { yaw = yaw, pitch = pitch, roll = math.deg(math.atan2(dot(y, z0), dot(y, y0))) }
end

local function geo(c: P3, sx: number, sy: number, sz: number, a: Angles): Geo
	return { cx = c.x, cy = c.y, cz = c.z, sx = sx, sy = sy, sz = sz, yaw = a.yaw, pitch = a.pitch, roll = a.roll }
end

-- A box on the line p0-p1 (centred on it): sx its length, sy = w across, sz = d deep, its depth axis (local Y) along
-- hint taken square to the line; nil when the line or the hint is degenerate.
local function member(p0: P3, p1: P3, w: number, d: number, hint: P3): Geo?
	local along = sub(p1, p0)
	local x = unit(along)
	if x == nil or len(sub(hint, scale(x, dot(hint, x)))) < UNIT_EPS then
		return nil
	end
	local a = angles(x, hint)
	if a == nil then
		return nil
	end
	return geo(scale(add(p0, p1), 0.5), len(along), w, d, a)
end

-- The triangle abc as two wedges, split at the foot of the altitude onto its longest side (seoul_towers_rows
-- .triangle). With inside, the slab lies on that side of the triangle's plane with its other face on the plane, else
-- centred on it. nil when a half would have a side under MIN_LEG.
local function triangle(a: P3, b: P3, c: P3, thickness: number, inside: P3?): { Geo }?
	local pts = { a, b, c }
	local best, longest = 1, -1
	for i = 1, 3 do
		local side = len(sub(pts[(i + 1) % 3 + 1], pts[i % 3 + 1]))
		if side > longest then
			best, longest = i, side
		end
	end
	local apex, p, q = pts[best], pts[best % 3 + 1], pts[(best + 1) % 3 + 1]
	local base = unit(sub(q, p))
	if base == nil then
		return nil
	end
	local foot = add(p, scale(base, dot(sub(apex, p), base)))
	local up = sub(apex, foot)
	local h = len(up)
	if h < MIN_LEG then
		return nil
	end
	up = scale(up, 1 / h)
	local normal = unit(cross(base, up))
	if normal == nil then
		return nil
	end
	local shift = p3(0, 0, 0)
	if inside ~= nil then
		local side = if dot(sub(inside, foot), normal) > 0 then 1 else -1
		shift = scale(normal, side * thickness / 2)
	end
	local out = {}
	for _, finish in { p, q } do
		local toFoot = sub(foot, finish)
		local dz = len(toFoot)
		if dz < MIN_LEG then
			return nil
		end
		local z = scale(toFoot, 1 / dz)
		-- the right angle at the foot: local Y up the altitude, local Z from the base's end to the foot, X = Y x Z
		local centre = add(add(add(foot, scale(up, h / 2)), scale(z, -dz / 2)), shift)
		local ang = angles(cross(up, z), up)
		if ang == nil then
			return nil
		end
		table.insert(out, geo(centre, thickness, dz, h, ang))
	end
	return out
end

-- ---------------------------------------------------------------------------------------------------- the loft
-- The loft's polygon at z (the rule's envelope: a + (b - a) * t between the rings round z), its points at height z;
-- z outside the loft takes the nearest ring's outline.
local function envelope(f: RawTower, z: number): Poly
	local rings = f.rings
	local zc = math.clamp(z, rings[1].z, rings[#rings].z)
	for i = 1, #rings - 1 do
		local a, b = rings[i], rings[i + 1]
		if a.z <= zc and zc <= b.z then
			local t = (zc - a.z) / (b.z - a.z)
			local out = table.create(f.sides)
			for k = 1, f.sides do
				local ax, ay = a.v[2 * k - 1], a.v[2 * k]
				out[k] = p3(ax + (b.v[2 * k - 1] - ax) * t, ay + (b.v[2 * k] - ay) * t, z)
			end
			return out
		end
	end
	error(`SeoulTowersFacade: {f.key}'s rings don't rise through z {z}`)
end

-- each facet's outward unit normal in plan (facet k runs from vertex k to k + 1)
local function normals(poly: Poly): { P3 }
	local n = #poly
	local area = 0
	for k = 1, n do
		local a, b = poly[k], poly[k % n + 1]
		area += a.x * b.y - b.x * a.y
	end
	local sgn = if area >= 0 then 1 else -1
	local out = table.create(n)
	for k = 1, n do
		local a, b = poly[k], poly[k % n + 1]
		local dx, dy = b.x - a.x, b.y - a.y
		local l = math.sqrt(dx * dx + dy * dy)
		out[k] = p3(sgn * dy / l, -sgn * dx / l, 0)
	end
	return out
end

-- the polygon offset d inward (negative: outward), each vertex mitred between its two facets' normals
local function inset(poly: Poly, d: number, ns: { P3 }): Poly
	local n = #poly
	local out = table.create(n)
	for k = 1, n do
		local before, after = ns[(k - 2) % n + 1], ns[k]
		local m = scale(add(before, after), 1 / (1 + dot(before, after)))
		out[k] = p3(poly[k].x - m.x * d, poly[k].y - m.y * d, poly[k].z)
	end
	return out
end

-- the line d inside the loft's outline at z
local function line(f: RawTower, z: number, d: number): Poly
	local poly = envelope(f, z)
	return inset(poly, d, normals(poly))
end

local function chord(poly: Poly, k: number): number
	return len(sub(poly[k % #poly + 1], poly[k]))
end

local function centroid(poly: Poly): P3
	local s = p3(0, 0, 0)
	for _, p in poly do
		s = add(s, p)
	end
	return scale(s, 1 / #poly)
end

-- An upright box in facet k's plane between two lines of the same inset: its bottom centre at fraction frac of the
-- facet on lo (at zb), local X along the facet, local Y up the facet towards hi, sz reaching height zEnd, sx = width,
-- sy = depth (local Z, the facet's normal). nil when degenerate.
local function facetBox(lo: Poly, hi: Poly, k: number, frac: number, zEnd: number, width: number, depth: number): Geo?
	local k1 = k % #lo + 1
	local b, t = lerp(lo[k], lo[k1], frac), lerp(hi[k], hi[k1], frac)
	local a = angles(sub(lo[k1], lo[k]), sub(t, b))
	if a == nil then
		return nil
	end
	local _, yAxis = axes(a.yaw, a.pitch, a.roll)
	local h = (zEnd - b.z) / yAxis.z
	return geo(add(b, scale(yAxis, h / 2)), width, depth, h, a)
end

-- ---------------------------------------------------------------------------------------------------- the rule
function SeoulTowersFacade.mix(seed: number, n: number, d: Detail): number
	-- integers below 2^53 throughout (seed + n * stride, x * mul with x < mod), so float % is exact
	local x = (seed + n * d.hashStride) % d.hashMod
	x = (x * d.hashMul) % d.hashMod
	return (x * d.hashMul) % d.hashMod
end

local function inBand(z: number, bands: { Band }): boolean
	for _, b in bands do
		if b.z0 < z and z < b.z1 then
			return true
		end
	end
	return false
end

local function touchesBand(z0: number, z1: number, bands: { Band }): boolean
	for _, b in bands do
		if z0 < b.z1 and z1 > b.z0 then
			return true
		end
	end
	return false
end

-- whether a glass piece from za to zb lies in a clear band (pieces are cut at every band edge)
local function clearPiece(za: number, zb: number, bands: { Band }): boolean
	for _, b in bands do
		if b.z0 <= za and zb <= b.z1 then
			return true
		end
	end
	return false
end

-- the facade's sections: {z0, zHi} per pair of rings rising past lobbyTop
local function sections(f: RawTower): { { number } }
	local out = {}
	for i = 1, #f.rings - 1 do
		local zHi = f.rings[i + 1].z
		if zHi > f.lobbyTop then
			table.insert(out, { math.max(f.rings[i].z, f.lobbyTop), zHi })
		end
	end
	return out
end

-- the section's cut levels: z0, every band edge strictly between, zHi
local function cutLevels(z0: number, zHi: number, bands: { Band }): { number }
	local edges: { number } = {}
	for _, b in bands do
		for _, e in { b.z0, b.z1 } do
			if z0 < e and e < zHi and table.find(edges, e) == nil then
				table.insert(edges, e)
			end
		end
	end
	table.sort(edges)
	table.insert(edges, 1, z0)
	table.insert(edges, zHi)
	return edges
end

local function floorLines(f: RawTower): { number }
	local out = {}
	local j, z = 0, f.lobbyTop
	while z < f.top do
		table.insert(out, z)
		j += 1
		z = f.lobbyTop + j * f.floorStep
	end
	return out
end

local function isLit(f: RawTower, d: Detail, j: number, z: number): boolean
	return SeoulTowersFacade.mix(f.seed, j, d) < d.lit * d.hashMod
		and z + f.floorStep < f.top
		and not touchesBand(z, z + f.floorStep, f.clearBands)
end

-- ---------------------------------------------------------------------------------------------------- the rows
type Kind = { family: string, component: string, shape: string, flags: string }
local KIND = table.freeze({
	Glass = {
		family = NAMES.Shaft,
		component = NAMES.Component.Glass,
		shape = R.Shape.Wedge,
		flags = R.Flag.Structural,
	},
	Edge = { family = NAMES.Shaft, component = NAMES.Component.Edge, shape = R.Shape.Box, flags = R.Flag.Structural },
	SlabEdge = {
		family = NAMES.Shaft,
		component = NAMES.Component.SlabEdge,
		shape = R.Shape.Box,
		flags = R.Flag.Structural,
	},
	Mullion = {
		family = NAMES.Detail,
		component = NAMES.Component.Mullion,
		shape = R.Shape.Box,
		flags = R.Flag.Structural,
	},
	Spandrel = {
		family = NAMES.Detail,
		component = NAMES.Component.Spandrel,
		shape = R.Shape.Box,
		flags = R.Flag.Structural,
	},
	Lit = {
		family = NAMES.Detail,
		component = NAMES.Component.Lit,
		shape = R.Shape.Box,
		flags = R.Flag.Decor .. R.Flag.NoShadow,
	},
	Person = {
		family = NAMES.Detail,
		component = NAMES.Component.Person,
		shape = R.Shape.Box,
		flags = R.Flag.Decor .. R.Flag.NoShadow,
	},
})

type Chunk = { model: number, count: number, n: number }
type Ctx = {
	f: FacadeTower,
	d: Detail,
	out: FacadeRows,
	metas: { [string]: number },
	chunks: { [string]: Chunk },
	skipped: number,
}

-- the open chunk of a family with room for one more part, a new chunk model when it is full
local function chunkFor(ctx: Ctx, family: string): number
	local open = ctx.chunks[family]
	if open ~= nil and open.count < ctx.d.chunkCap then
		open.count += 1
		return open.model
	end
	local n = if open ~= nil then open.n + 1 else 1
	local name = table.concat({ ctx.f.key, family, tostring(n) }, SeoulNames.ChunkSeparator)
	table.insert(ctx.out.models, { name = name, parent = ctx.f.model })
	ctx.chunks[family] = { model = #ctx.out.models, count = 1, n = n }
	return #ctx.out.models
end

local function metaFor(ctx: Ctx, component: string): number
	local m = ctx.metas[component]
	if m ~= nil then
		return m
	end
	local f = ctx.f
	table.insert(ctx.out.metas, { sourceId = f.sourceId, group = f.group, component = component, placement = f.key })
	ctx.metas[component] = #ctx.out.metas
	return #ctx.out.metas
end

-- one part of a kind, or none (counted in skipped) when its geometry is degenerate; returns its index or 0
local function put(ctx: Ctx, kind: Kind, g: Geo?, finish: string): number
	if g == nil then
		ctx.skipped += 1
		return 0
	end
	local parts = ctx.out.parts
	table.insert(parts, {
		shape = kind.shape,
		geo = g,
		finish = finish,
		meta = metaFor(ctx, kind.component),
		flags = kind.flags,
		model = chunkFor(ctx, kind.family),
	})
	return #parts
end

local function putNamed(ctx: Ctx, kind: Kind, g: Geo?, finish: string, name: string)
	local i = put(ctx, kind, g, finish)
	if i ~= 0 then
		table.insert(ctx.out.names, { part = i, name = name })
	end
end

local function glassTriangle(ctx: Ctx, a: P3, b: P3, c: P3, inside: P3, finish: string)
	local halves = triangle(a, b, c, ctx.d.glassT, inside)
	if halves == nil then
		ctx.skipped += 2
		return
	end
	for _, g in halves do
		put(ctx, KIND.Glass, g, finish)
	end
end

-- the glass of a section, piece by piece between its cut levels
local function addGlass(ctx: Ctx, z0: number, zHi: number)
	local f, d = ctx.f, ctx.d
	local zs = cutLevels(z0, zHi, f.clearBands)
	for s = 1, #zs - 1 do
		local lo, hi = line(f, zs[s], d.glassIn), line(f, zs[s + 1], d.glassIn)
		local finish = if clearPiece(zs[s], zs[s + 1], f.clearBands) then d.clearFinish else d.glassFinish
		local inside = centroid(lo)
		for k = 1, f.sides do
			local k1 = k % f.sides + 1
			glassTriangle(ctx, lo[k], lo[k1], hi[k1], inside, finish)
			glassTriangle(ctx, lo[k], hi[k1], hi[k], inside, finish)
		end
	end
end

-- a section's facet edges (one per vertex) and mullions (the rule's count per facet)
local function addMembers(ctx: Ctx, z0: number, zHi: number)
	local f, d = ctx.f, ctx.d
	local loRaw, hiRaw = envelope(f, z0), envelope(f, zHi)
	local loNs, hiNs = normals(loRaw), normals(hiRaw)
	local edgeIn = d.set + d.finD / 2
	local lo, hi = inset(loRaw, edgeIn, loNs), inset(hiRaw, edgeIn, hiNs)
	for k = 1, f.sides do
		put(ctx, KIND.Edge, member(lo[k], hi[k], d.finW, d.finD, sub(loRaw[k], lo[k])), d.edgeFinish)
	end
	local mullionIn = d.glassIn + d.set - d.fin2D / 2
	local mlo, mhi = inset(loRaw, mullionIn, loNs), inset(hiRaw, mullionIn, hiNs)
	for k = 1, f.sides do
		local k1 = k % f.sides + 1
		local dx, dy = loRaw[k1].x - loRaw[k].x, loRaw[k1].y - loRaw[k].y
		local w = math.sqrt(dx * dx + dy * dy)
		local m = math.max(0, math.floor(w / d.mullionPitch + 0.5) - 1)
		for q = 1, m do
			local t = q / (m + 1)
			local g = member(lerp(mlo[k], mlo[k1], t), lerp(mhi[k], mhi[k1], t), d.fin2W, d.fin2D, loNs[k])
			put(ctx, KIND.Mullion, g, d.edgeFinish)
		end
	end
end

-- a floor line's slab edges and (outside the clear bands) spandrels
local function addFloorEdges(ctx: Ctx, z: number)
	local f, d = ctx.f, ctx.d
	local slabIn = (d.glassIn + d.set - d.slabOut) / 2
	local slabDepth = d.glassIn + d.set + d.slabOut
	local lo, hi = line(f, z - d.edge, slabIn), line(f, z + d.edge, slabIn)
	local outer = line(f, z, -d.slabOut)
	for k = 1, f.sides do
		put(ctx, KIND.SlabEdge, facetBox(lo, hi, k, 0.5, z + d.edge, chord(outer, k), slabDepth), d.slabFinish)
	end
	if inBand(z, f.clearBands) then
		return
	end
	local zb, zt = z - d.edge - d.spandrel + d.set, z - d.edge + d.set
	local spandrelIn = d.glassIn + (d.set - d.spandrelOut) / 2
	local slo, shi = line(f, zb, spandrelIn), line(f, zt, spandrelIn)
	local face = line(f, z, d.glassIn - d.spandrelOut)
	for k = 1, f.sides do
		local g = facetBox(slo, shi, k, 0.5, zt, chord(face, k), d.set + d.spandrelOut)
		put(ctx, KIND.Spandrel, g, d.spandrelFinish)
	end
end

-- a lit floor's panel and people per facet (floor j at z)
local function addLit(ctx: Ctx, j: number, z: number)
	local f, d = ctx.f, ctx.d
	local zb, zt = z + d.edge, z + f.floorStep - d.edge - d.spandrel
	local panelIn = d.glassIn + (d.set - d.litT) / 2
	local lo, hi = line(f, zb, panelIn), line(f, zt, panelIn)
	local personIn = d.glassIn + (d.set - d.litT - d.personD) / 2
	local plo, phi = line(f, zb, personIn), line(f, zt, personIn)
	local personDepth = d.personD - d.litT + d.set
	local w0, w1, h0, h1 = d.personW[1], d.personW[2], d.personH[1], d.personH[2]
	for k = 1, f.sides do
		local width = chord(lo, k) - 2 * (d.finW / 2 + d.set)
		putNamed(ctx, KIND.Lit, facetBox(lo, hi, k, 0.5, zt, width, d.set + d.litT), d.litFinish, d.panelName)
		for p = 1, d.people do
			local n = 2 * ((j * f.sides + (k - 1)) * d.people + (p - 1))
			local w = w0 + (w1 - w0) * SeoulTowersFacade.mix(f.seed, n, d) / d.hashMod
			local h = h0 + (h1 - h0) * SeoulTowersFacade.mix(f.seed, n + 1, d) / d.hashMod
			local g = facetBox(plo, phi, k, p / (d.people + 1), zb + h, w, personDepth)
			putNamed(ctx, KIND.Person, g, d.personFinish, d.personName)
		end
	end
end

local function towerRows(out: FacadeRows, f: FacadeTower, d: Detail)
	local ctx: Ctx = { f = f, d = d, out = out, metas = {}, chunks = {}, skipped = 0 }
	for _, s in sections(f) do
		addGlass(ctx, s[1], s[2])
		addMembers(ctx, s[1], s[2])
	end
	for i, z in floorLines(f) do
		addFloorEdges(ctx, z)
		if isLit(f, d, i - 1, z) then
			addLit(ctx, i - 1, z)
		end
	end
	if ctx.skipped > 0 then
		warn(`SeoulTowersFacade: {ctx.skipped} of {f.key}'s facade parts are degenerate and left out`)
	end
	out.skipped += ctx.skipped
end

function SeoulTowersFacade.facadeRows(facade: Facade): FacadeRows
	local out: FacadeRows = { models = {}, parts = {}, metas = {}, names = {}, skipped = 0 }
	for _, f in facade.towers do
		towerRows(out, f, facade.detail)
	end
	return out
end

SeoulTowersFacade.Names = NAMES
SeoulTowersFacade.Geometry = table.freeze({ triangle = triangle, member = member, angles = angles, axes = axes })

return table.freeze(SeoulTowersFacade)
