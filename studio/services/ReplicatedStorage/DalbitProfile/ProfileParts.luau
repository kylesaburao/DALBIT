-- The wearables' and the table flair's parts (phase 6c1; 6c-design decision 25, 6a-14: part-built and welded on, the
-- flair at the owner's seat): turns an item's spec (Catalogue.Parts, the slot's defaults in Catalogue.PartSlots) into
-- Parts from built-in materials. The profile server wears and shows items with it; the server's and every client's
-- TableDetail build the table flair with it (`flairs`, registered by ProfileFlair). It loads anywhere (no Roblox API at
-- load) and is passed Kit and the catalogue, so the offline tests (tests/parts.luau) build every spec on stand-ins.
--
--   ProfileParts.spec(Catalogue, id)            -- the item's spec merged over its slot's defaults, or nil
--   ProfileParts.pieces(spec, unit)             -- the spec's pieces in the item's frame, in studs: a list of
--                                               -- { name, class, shape, size, cf, finish, liquid }
--   ProfileParts.finish(Kit, name)              -- Kit.Profile.Finish's entry resolved: { material, colour,
--                                               -- Transparency, Reflectance }
--   ProfileParts.wear(character, id, Kit, Catalogue, meshes?)  -- a wearable's Model (not parented), its parts welded to the
--                                               -- character's rig part, and the highest point over that part's centre
--                                               -- in its frame (studs); nil when the item has no wearable spec or the
--                                               -- character lacks the part
--   ProfileParts.flair(id, Kit, Catalogue, meshes?)      -- a flair item's Model (not parented), anchored, its WorldPivot the
--                                               -- house piece's pivot (Kit.Profile.FlairBase): the foot at the origin,
--                                               -- X along the piece, Y up; nil when the item has no flair spec
--   ProfileParts.display(id, Kit, Catalogue, meshes?)    -- the item on show (Kit.Profile.Display): a Model (not parented),
--                                               -- anchored, no collision, query or touch, its WorldPivot its base;
--                                               -- flair as `flair` builds it, a wearable unattached at the stand-in
--                                               -- rig's sizes (Kit.Profile.Display.Rig) on its slot's stand when it
--                                               -- has one (Catalogue.PartSlots' `stand`), its pivot under the middle
--                                               -- of its box, the wearer's front (-Z) the pivot's front; nil when
--                                               -- the item has no parts
--   ProfileParts.flairSet(Kit, equipped)        -- the set Setting.equip takes from a view's equipped ({ [Catalogue
--                                               -- slot] = id }): { [Kit.Profile.Flair value] = id }, a slot with
--                                               -- nothing equipped absent
--   ProfileParts.flairs(Kit, Catalogue, meshes?)         -- the table flair's builders by TableDetail slot (Kit.Profile.Flair's
--                                               -- values): { [slot] = fn(id, attrs) -> Model? }, each `flair` for an
--                                               -- item of its own Catalogue slot and nil for any other id (the house
--                                               -- piece stays)
--
-- Meshes: `meshes` is ProfileMeshes.session() (nil: parts only). When its template for the item is ready (the item's
-- CatalogueMeshes entry complete and built), wear, flair and display build the item from clones of its MeshParts, each
-- at its mesh's centre and size times the item's unit in the item's frame (ProfileMeshRules.place), a glow mesh dressed
-- in its finish and carrying the fx of the parts piece with that finish, a liquid mesh taking the Liquid piece's size
-- and cframe; each mesh part carries the import turn in its own frame (the placement's `turn`: CFrame.new(centre) *
-- turn, a liquid the Liquid piece's cframe * turn), so it shows as exported; a flair Liquid's RelCF is its pose without
-- the turn (the Liquid piece's), the frame setFill steps the level in, and setFill keeps the part's turn; every
-- transform above (the rig weld, the flair's lean, the display's bounds, `still`) applies as to parts. Otherwise, and
-- when placing fails, the parts version is built. A template is built asynchronously (ProfileMeshCache), so an item
-- built before it is ready stays parts; later ones use the meshes. A display's stand is always parts.
--
-- A piece with fx (a Catalogue.Fx name) carries it as the attribute Kit.Profile.Effects.Attr (and fxTo as ToAttr), and
-- a worn one the tag Kit.Profile.Effects.Tag, so ProfileFxClient finds and animates it on every client.
--
-- The item's frame: a wearable's origin is its slot's anchor on the rig part (fractions of the part's size from its
-- centre; the rig faces -Z, its right is +X); a flair piece's is the house piece's foot. Every length in a spec is in
-- the item's unit: a wearable's, its rig part's size along an axis (or another rig part's, so it scales with the body);
-- a flair piece's, its house piece's size (Kit.Profile.FlairBase). Angles are degrees.
--
-- A spec's pieces (Catalogue's header lists their fields): box, wedge, cyl, ball, rod, bar, ring, lathe, tri, arc,
-- spokes, beads, links and liquid. A piece with mirror = true is built again mirrored across the frame's X = 0.
--
-- Wearable parts take Garments' welded-piece properties (studio/npc/Garments.luau, the NPCs' part garments): massless,
-- no collision, query or touch, a Weld from the rig part with C0 the piece's place in its frame, so the piece follows
-- the rig's pose. Flair parts are anchored decor (no collision or touch); a cup's Liquid carries FoodModels' fill
-- attributes (FullH, RelCF to the Model's pivot) so the house's setFill drives it, and starts empty, as the place's
-- glass is laid.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileParts. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau in the project folder.
local ProfileMeshRules = require("./ProfileMeshRules")

local ProfileParts = {}

-- ---------------------------------------------------------------- specs

function ProfileParts.spec(Catalogue, id: string)
	local own = Catalogue.Parts[id]
	local item = Catalogue.Items[id]
	if not own or not item then
		return nil
	end
	local spec = table.clone(Catalogue.PartSlots[item.slot] or {})
	for k, v in own do
		spec[k] = v
	end
	spec.slot = item.slot
	return spec
end

-- ---------------------------------------------------------------- finishes

local resolved = {}
function ProfileParts.finish(Kit, name: string)
	local f = resolved[name]
	if f and f.from == Kit then
		return f
	end
	local e = Kit.Profile.Finish[name]
	assert(e, "ProfileParts: no finish " .. tostring(name))
	if e.Base then
		local base = e.Base
		f = {
			e.Material or base[1],
			if e.Toward then base[2]:Lerp(e.Toward[2], e.Mix) else base[2],
			Transparency = e.Transparency or base.Transparency or 0,
			Reflectance = e.Reflectance or base.Reflectance or 0,
		}
	else
		f = { e[1], e[2], Transparency = e.Transparency or 0, Reflectance = e.Reflectance or 0 }
	end
	f.from = Kit
	resolved[name] = f
	return f
end

-- ---------------------------------------------------------------- geometry

local function v3(t, u: number): Vector3
	return Vector3.new(t[1] * u, t[2] * u, t[3] * u)
end

local function angles(r): CFrame
	if not r then
		return CFrame.identity
	end
	return CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
end

-- the turn that carries a Cylinder's own axis (X) onto the named axis
local CYL = {
	X = function()
		return CFrame.identity
	end,
	Y = function()
		return CFrame.Angles(0, 0, math.pi / 2)
	end,
	Z = function()
		return CFrame.Angles(0, math.pi / 2, 0)
	end,
}

-- the turn that carries Y (a ring's, a lathe's, an arc's normal is Z) onto the named axis
local UP = {
	Y = function()
		return CFrame.identity
	end,
	Z = function()
		return CFrame.Angles(math.pi / 2, 0, 0)
	end,
	X = function()
		return CFrame.Angles(0, 0, -math.pi / 2)
	end,
}

-- a spec piece's fields mirrored across X = 0: points' x negated, turns about Y and Z reversed, a normal's x negated
local POINTS = { "p", "a", "b", "c", "n" }
local function mirrored(op)
	local m = table.clone(op)
	for _, k in POINTS do
		if op[k] then
			m[k] = { -op[k][1], op[k][2], op[k][3] }
		end
	end
	if op.r then
		m.r = { op.r[1], -op.r[2], -op.r[3] }
	end
	if op.path then
		m.path = {}
		for i, q in op.path do
			m.path[i] = { -q[1], q[2], q[3] }
		end
	end
	-- an arc's or spokes' angles run in the plane normal to its axis: mirrored when that plane holds X
	if op.from and op.axis ~= "X" then
		m.from, m.to = 180 - op.to, 180 - op.from
	end
	return m
end

type Rec = {
	name: string,
	class: string,
	shape: string,
	size: Vector3,
	cf: CFrame,
	finish: string?,
	template: BasePart?,
	liquid: boolean?,
	fx: string?,
	fxTo: string?,
	pose: CFrame?, -- a meshed liquid's pose in the item's frame: cf without the mesh's import turn (nil: cf is it)
}

local function rec(out: { Rec }, op, size: Vector3, cf: CFrame, shape: string?, class: string?)
	table.insert(out, {
		name = op[2],
		class = class or "Part",
		shape = shape or "Block",
		size = size,
		cf = cf,
		finish = op.f,
		fx = op.fx,
		fxTo = op.fxTo,
	})
end

-- a box of size (along, t, w) from a to b (studs), t along the normal n
local function barBetween(out, op, a: Vector3, b: Vector3, w: number, t: number, n: Vector3)
	local run = b - a
	local along = run.Unit
	local up = (n - along * n:Dot(along)).Unit
	rec(out, op, Vector3.new(run.Magnitude, t, w), CFrame.fromMatrix((a + b) / 2, along, up))
end

-- a Cylinder from a to b (studs), d across
local function rodBetween(out, op, a: Vector3, b: Vector3, d: number)
	local run = b - a
	local up = if math.abs(run.Unit.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
	-- lookAt turns -Z to b; a quarter turn about Y brings the Cylinder's axis (X) onto it
	rec(
		out,
		op,
		Vector3.new(run.Magnitude, d, d),
		CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.pi / 2, 0),
		"Cylinder"
	)
end

-- the points of a polyline at n even spacings along it, ends included
local function along(path: { Vector3 }, n: number): { Vector3 }
	local lengths, total = {}, 0
	for i = 2, #path do
		lengths[i] = (path[i] - path[i - 1]).Magnitude
		total += lengths[i]
	end
	local out = {}
	for k = 0, n - 1 do
		local want = if n == 1 then total / 2 else total * k / (n - 1)
		local i = 2
		while i < #path and want > lengths[i] do
			want -= lengths[i]
			i += 1
		end
		local s = if lengths[i] > 0 then math.min(want / lengths[i], 1) else 0
		table.insert(out, path[i - 1] + (path[i] - path[i - 1]) * s)
	end
	return out
end

local OPS = {}

-- { "box", name, s = size, p = centre, r = turn, f }
function OPS.box(out, op, u)
	rec(out, op, v3(op.s, u), CFrame.new(v3(op.p, u)) * angles(op.r))
end

-- { "wedge", name, s, p, r, f }: a WedgePart, its slope from the top back edge down to the bottom front (-Z) edge
function OPS.wedge(out, op, u)
	rec(out, op, v3(op.s, u), CFrame.new(v3(op.p, u)) * angles(op.r), "Block", "WedgePart")
end

-- { "cyl", name, d = across, h = length, p = centre, axis = "X"|"Y"|"Z" (default Y), r, f }
function OPS.cyl(out, op, u)
	rec(
		out,
		op,
		Vector3.new(op.h * u, op.d * u, op.d * u),
		CFrame.new(v3(op.p, u)) * angles(op.r) * CYL[op.axis or "Y"](),
		"Cylinder"
	)
end

-- { "ball", name, d, p, f }: a sphere (Roblox keeps a Ball part round)
function OPS.ball(out, op, u)
	rec(out, op, Vector3.new(op.d * u, op.d * u, op.d * u), CFrame.new(v3(op.p, u)), "Ball")
end

-- { "rod", name, a, b, d, f }: a round rod between two points
function OPS.rod(out, op, u)
	rodBetween(out, op, v3(op.a, u), v3(op.b, u), op.d * u)
end

-- { "bar", name, a, b, w, t, n = normal, f }: a flat bar between two points, t thick along n, w wide across
function OPS.bar(out, op, u)
	barBetween(out, op, v3(op.a, u), v3(op.b, u), op.w * u, op.t * u, Vector3.new(op.n[1], op.n[2], op.n[3]))
end

-- { "ring", name, p, d = outer diameter, h = height along the axis, t = wall, k = blocks, axis (default Y), r, f }:
-- k chord blocks round the axis, each overlapping its neighbour by half the wall so the corners close
function OPS.ring(out, op, u)
	local frame = CFrame.new(v3(op.p, u)) * angles(op.r) * UP[op.axis or "Y"]()
	local t = op.t * u
	local rc = op.d * u / 2 - t / 2
	local len = 2 * rc * math.tan(math.pi / op.k) + t / 2
	for i = 0, op.k - 1 do
		local a = 2 * math.pi * i / op.k
		rec(
			out,
			op,
			Vector3.new(t, op.h * u, len),
			frame * CFrame.new(rc * math.cos(a), 0, -rc * math.sin(a)) * CFrame.Angles(0, a, 0)
		)
	end
end

-- { "lathe", name, p = base centre, steps = { { y, d }, ... } (heights from the base, rising), wall = t (hollow: rings
-- of k blocks; solid discs without it), k, axis (default Y), r, f }: each step from the last height (0 first) to its y,
-- its diameter d
function OPS.lathe(out, op, u)
	local frame = CFrame.new(v3(op.p, u)) * angles(op.r) * UP[op.axis or "Y"]()
	local y0 = 0
	for _, st in op.steps do
		local h = (st[1] - y0) * u
		local mid = (st[1] + y0) / 2 * u
		if op.wall then
			local t = op.wall * u
			local rc = st[2] * u / 2 - t / 2
			local len = 2 * rc * math.tan(math.pi / op.k) + t / 2
			for i = 0, op.k - 1 do
				local a = 2 * math.pi * i / op.k
				rec(
					out,
					op,
					Vector3.new(t, h, len),
					frame * CFrame.new(rc * math.cos(a), mid, -rc * math.sin(a)) * CFrame.Angles(0, a, 0)
				)
			end
		else
			rec(out, op, Vector3.new(h, st[2] * u, st[2] * u), frame * CFrame.new(0, mid, 0) * CYL.Y(), "Cylinder")
		end
		y0 = st[1]
	end
end

-- { "tri", name, a, b, c, t, f }: a triangle t thick from two WedgeParts split at the foot of its longest side under
-- the opposite corner (Garments' triangle: each wedge a right triangle, its tall back edge at the foot)
function OPS.tri(out, op, u)
	local a, b, c = v3(op.a, u), v3(op.b, u), v3(op.c, u)
	local ab, bc, ca = (b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude
	if bc >= ab and bc >= ca then
		a, b, c = b, c, a
	elseif ca >= ab and ca >= bc then
		a, b, c = c, a, b
	end
	local dir = (b - a).Unit
	local foot = a + dir * (c - a):Dot(dir)
	local height = (c - foot).Magnitude
	local up = (c - foot).Unit
	for _, finish in { a, b } do
		local run = (finish - foot).Magnitude
		if run > 1e-6 then
			local back = (foot - finish).Unit
			rec(
				out,
				op,
				Vector3.new(op.t * u, height, run),
				CFrame.fromMatrix((foot + finish) / 2 + up * height / 2, up:Cross(back), up),
				"Block",
				"WedgePart"
			)
		end
	end
end

-- { "arc", name, p = centre, d = outer diameter, from, to (degrees from +X toward +Y), k = segments, w = radial width,
-- t = thickness along the normal, lune = true (the width swells from nothing at the ends to w at the middle: a
-- crescent), axis = the normal (default Z), r, f }: segments along an arc, their outer edges on the circle
function OPS.arc(out, op, u)
	local frame = CFrame.new(v3(op.p, u)) * angles(op.r) * UP[op.axis or "Z"]() * CFrame.Angles(-math.pi / 2, 0, 0)
	local R = op.d * u / 2
	local step = math.rad(op.to - op.from) / op.k
	for i = 1, op.k do
		local a = math.rad(op.from) + step * (i - 0.5)
		local w = op.w * u * (if op.lune then math.sin(math.pi * (i - 0.5) / op.k) else 1)
		local rc = R - w / 2
		local len = 2 * R * math.tan(math.abs(step) / 2)
		rec(
			out,
			op,
			Vector3.new(len, w, op.t * u),
			frame * CFrame.new(rc * math.cos(a), rc * math.sin(a), 0) * CFrame.Angles(0, 0, a + math.pi / 2)
		)
	end
end

-- { "spokes", name, p = hub, from, to (degrees from +X toward +Y), k = count, r0, r1 (from the hub), w = width,
-- t = thickness, pleat = degrees (alternate spokes turned this way and back about their length), axis (the normal,
-- default Z), r, f }: blades radiating from the hub
function OPS.spokes(out, op, u)
	local frame = CFrame.new(v3(op.p, u)) * angles(op.r) * UP[op.axis or "Z"]() * CFrame.Angles(-math.pi / 2, 0, 0)
	local len = (op.r1 - op.r0) * u
	local rc = (op.r0 + op.r1) / 2 * u
	for i = 1, op.k do
		local a = math.rad(op.from + (op.to - op.from) * (if op.k == 1 then 0.5 else (i - 1) / (op.k - 1)))
		local pleat = math.rad(op.pleat or 0) * (if i % 2 == 0 then 1 else -1)
		rec(
			out,
			op,
			Vector3.new(len, op.w * u, op.t * u),
			frame
				* CFrame.new(rc * math.cos(a), rc * math.sin(a), 0)
				* CFrame.Angles(0, 0, a)
				* CFrame.Angles(pleat, 0, 0)
		)
	end
end

-- { "beads", name, path = { points }, d, k = count, f }: k balls evenly along the path, its ends included
function OPS.beads(out, op, u)
	local path = {}
	for i, q in op.path do
		path[i] = v3(q, u)
	end
	for _, at in along(path, op.k) do
		rec(out, op, Vector3.new(op.d * u, op.d * u, op.d * u), CFrame.new(at), "Ball")
	end
end

-- { "links", name, path, k = links, w = a link's width, t = its thickness, n = the flat links' normal, f }: a chain of
-- k links along the path, alternately flat (facing n) and on edge
function OPS.links(out, op, u)
	local path = {}
	for i, q in op.path do
		path[i] = v3(q, u)
	end
	local pts = along(path, op.k + 1)
	local n = Vector3.new(op.n[1], op.n[2], op.n[3])
	for i = 1, op.k do
		local a, b = pts[i], pts[i + 1]
		local run = (b - a).Unit
		local side = run:Cross(n)
		local normal = if i % 2 == 1 or side.Magnitude < 1e-6 then n else side.Unit
		barBetween(out, op, a, b, op.w * u, op.t * u, normal)
	end
end

-- { "liquid", name ("Liquid"), p = its bottom's centre, d, h = full height, f }: an upright Cylinder (as Kit.cylinder
-- makes one, its X up) that FoodModels.setFill raises and lowers
function OPS.liquid(out, op, u)
	local h = op.h * u
	rec(
		out,
		op,
		Vector3.new(h, op.d * u, op.d * u),
		CFrame.new(v3(op.p, u) + Vector3.new(0, h / 2, 0)) * CYL.Y(),
		"Cylinder"
	)
	out[#out].liquid = true
end

function ProfileParts.pieces(spec, unit: number): { Rec }
	local out = {}
	for _, op in spec.pieces do
		local make = OPS[op[1]]
		assert(make, "ProfileParts: no piece kind " .. tostring(op[1]))
		make(out, op, unit)
		if op.mirror then
			make(out, mirrored(op), unit)
		end
	end
	return out
end

-- the highest point of a piece over its frame's origin
local function topOf(cf: CFrame, size: Vector3): number
	local top = -math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				top = math.max(top, (cf * Vector3.new(sx * size.X / 2, sy * size.Y / 2, sz * size.Z / 2)).Y)
			end
		end
	end
	return top
end

-- ---------------------------------------------------------------- building

local function dress(p: BasePart, f)
	p.Material = f[1]
	p.Color = f[2]
	p.Transparency = f.Transparency
	p.Reflectance = f.Reflectance
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

local function newPart(r: Rec, Kit): BasePart
	local p: BasePart
	if r.template ~= nil then
		p = r.template:Clone()
	else
		p = Instance.new(r.class) :: BasePart
		if r.class == "Part" then
			(p :: Part).Shape = Enum.PartType[r.shape]
		end
	end
	p.Name = r.name
	p.Size = r.size
	if r.finish ~= nil then
		dress(p, ProfileParts.finish(Kit, r.finish))
	end
	if r.fx ~= nil then
		local E = Kit.Profile.Effects
		p:SetAttribute(E.Attr, r.fx)
		if r.fxTo ~= nil then
			p:SetAttribute(E.ToAttr, r.fxTo)
		end
	end
	return p
end

local function vec(v: ProfileMeshRules.Vec): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

-- a rotation of 9 numbers by row as a CFrame (its columns are the x, y and z axes)
local function rotation(r: { number }): CFrame
	return CFrame.fromMatrix(
		Vector3.zero,
		Vector3.new(r[1], r[4], r[7]),
		Vector3.new(r[2], r[5], r[8]),
		Vector3.new(r[3], r[6], r[9])
	)
end

-- the item's recs: its meshes' when its template is ready and they place (each as a Rec with a `template` to clone, in
-- the item's frame and unit as the parts version's), else the parts version's `ProfileParts.pieces`. `meshes` is
-- ProfileMeshes.session() (nil: always parts).
local function itemRecs(spec, unit: number, id: string, meshes): { Rec }
	local recs = ProfileParts.pieces(spec, unit)
	local made = if meshes ~= nil then meshes.get(id) else nil
	if made == nil then
		return recs
	end
	local placed, reason = ProfileMeshRules.place(made.meshes, recs, unit)
	if placed == nil then
		meshes.fault(id, reason)
		return recs
	end
	local out: { Rec } = {}
	for i, at in placed do
		local m = made.meshes[i]
		local r: Rec = {
			name = m.name,
			class = "MeshPart",
			shape = "Block",
			size = vec(at.size),
			cf = CFrame.identity,
			finish = at.finish,
			template = made.parts[i],
			fx = at.fx,
			fxTo = at.fxTo,
		}
		local turn = rotation(at.turn)
		if at.liquidAt ~= nil then
			local lq = recs[at.liquidAt]
			r.size, r.cf, r.pose, r.liquid, r.name = lq.size, lq.cf * turn, lq.cf, true, lq.name
		else
			r.cf = CFrame.new(vec(at.centre :: ProfileMeshRules.Vec)) * turn
		end
		table.insert(out, r)
	end
	return out
end

-- the item's unit: unit is an axis of its rig part, or { part, axis } (another rig part's)
local function rigUnit(character: Instance, spec): number?
	local name, axis = spec.on, spec.unit
	if type(spec.unit) == "table" then
		name, axis = spec.unit[1], spec.unit[2]
	end
	local p = character:FindFirstChild(name)
	return if p and p:IsA("BasePart") then (p.Size :: any)[axis] else nil
end

function ProfileParts.wear(character: Instance, id: string, Kit, Catalogue, meshes): (Model?, number?)
	local spec = ProfileParts.spec(Catalogue, id)
	if not spec or not spec.on then
		return nil, nil
	end
	local part = character:FindFirstChild(spec.on)
	local u = rigUnit(character, spec)
	if not (part and part:IsA("BasePart")) or not u then
		return nil, nil
	end
	local s = part.Size
	local origin = CFrame.new(spec.anchor[1] * s.X, spec.anchor[2] * s.Y, spec.anchor[3] * s.Z)
	local model = Instance.new("Model")
	model.Name = string.format(Kit.Profile.Parts.Model, spec.slot)
	local top = -math.huge
	for _, r in itemRecs(spec, u, id, meshes) do
		local at = origin * r.cf
		local p = newPart(r, Kit)
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = true
		p.CFrame = part.CFrame * at
		local weld = Instance.new("Weld")
		weld.Part0 = part
		weld.Part1 = p
		weld.C0 = at
		weld.C1 = CFrame.identity
		weld.Parent = p
		if r.fx ~= nil then
			p:AddTag(Kit.Profile.Effects.Tag)
		end
		p.Parent = model
		top = math.max(top, topOf(at, r.size))
	end
	return model, top
end

function ProfileParts.flair(id: string, Kit, Catalogue, meshes): Model?
	local spec = ProfileParts.spec(Catalogue, id)
	local base = spec and spec.house and Kit.Profile.FlairBase[spec.house]
	if not base then
		return nil
	end
	local u = (base.size :: any)[spec.unit]
	-- the house piece's lean: turned about the Z axis through its -X end on the table (the chopsticks up over their rest)
	local half = base.size.X / 2
	local lean = if base.lean
		then CFrame.new(-half, 0, 0) * CFrame.Angles(0, 0, base.lean) * CFrame.new(half, 0, 0)
		else CFrame.identity
	local model = Instance.new("Model")
	model.Name = string.format(Kit.Profile.Parts.Model, spec.slot)
	for _, r in itemRecs(spec, u, id, meshes) do
		local cf = lean * r.cf
		local p = newPart(r, Kit)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = cf
		if r.liquid then
			p.Name = Kit.Profile.Parts.Liquid
			p:SetAttribute("FullH", r.size.X)
			p:SetAttribute("RelCF", lean * (if r.pose ~= nil then r.pose else r.cf))
			p.Transparency = 1
		end
		p.Parent = model
	end
	model.WorldPivot = CFrame.identity
	return model
end

function ProfileParts.flairSet(Kit, equipped: { [string]: string }): { [string]: string }
	local set = {}
	for slot, name in Kit.Profile.Flair do
		set[name] = equipped[slot]
	end
	return set
end

function ProfileParts.flairs(Kit, Catalogue, meshes): { [string]: (id: any, attrs: any?) -> Model? }
	local out = {}
	for slot, name in Kit.Profile.Flair do
		out[name] = function(id)
			local item = Catalogue.Items[id]
			return if item and item.slot == slot then ProfileParts.flair(id, Kit, Catalogue, meshes) else nil
		end
	end
	return out
end

-- the lowest and highest points of a piece in its frame, each axis
local function boundsOf(cf: CFrame, size: Vector3, lo: Vector3, hi: Vector3): (Vector3, Vector3)
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = cf * Vector3.new(sx * size.X / 2, sy * size.Y / 2, sz * size.Z / 2)
				lo = Vector3.new(math.min(lo.X, p.X), math.min(lo.Y, p.Y), math.min(lo.Z, p.Z))
				hi = Vector3.new(math.max(hi.X, p.X), math.max(hi.Y, p.Y), math.max(hi.Z, p.Z))
			end
		end
	end
	return lo, hi
end

-- on show, every part is still decor: no collision, and no query, so a case's items never stand between a player and
-- its prompt
local function still(model: Model)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
		end
	end
end

function ProfileParts.display(id: string, Kit, Catalogue, meshes): Model?
	local spec = ProfileParts.spec(Catalogue, id)
	if not spec then
		return nil
	end
	if spec.house then
		local model = ProfileParts.flair(id, Kit, Catalogue, meshes)
		if model then
			still(model)
		end
		return model
	end
	if not spec.on then
		return nil
	end
	local rig = Kit.Profile.Display.Rig
	local name, axis = spec.on, spec.unit
	if type(spec.unit) == "table" then
		name, axis = spec.unit[1], spec.unit[2]
	end
	local size = rig[name]
	if not size then
		return nil
	end
	local u = (size :: any)[axis]
	local model = Instance.new("Model")
	model.Name = string.format(Kit.Profile.Parts.Model, spec.slot)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = Vector3.new(-math.huge, -math.huge, -math.huge)
	local recs = itemRecs(spec, u, id, meshes)
	if spec.stand then
		for _, r in ProfileParts.pieces({ pieces = spec.stand }, u) do
			table.insert(recs, r)
		end
	end
	for _, r in recs do
		local p = newPart(r, Kit)
		p.CFrame = r.cf
		p.Parent = model
		lo, hi = boundsOf(r.cf, r.size, lo, hi)
	end
	still(model)
	model.WorldPivot = CFrame.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	return model
end

return ProfileParts
