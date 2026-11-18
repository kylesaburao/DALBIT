--!strict
-- The context kit's plan-frame helpers (Context's constructors and recipes build with them): the part options and
-- the floor grid every tower shares, a box from plan extents, a plan point turned by a yaw, an outline's faces and a
-- box on one, fin positions along a face, a Persistent model, a lerp and a part at a world CFrame. Pure geometry
-- over Kit and Plan; no finishes of its own (a caller passes the finish).
--
-- Contract:
--   ContextGeom.OPT                part options: out of reach and decorative (no collision, no touch, no shadow)
--   ContextGeom.FLOOR              the junction's floor-to-floor, used by every tower
--   ContextGeom.MAX_PART           Roblox's largest part dimension
--   ContextGeom.SET                the coplanar step: a member standing proud of, or stopping short of, another's
--                                  face by this much never z-fights with it
--   ContextGeom.DT                 ContextPlan.DETAIL: detailing of the shared constructors
--   ContextGeom.reach(model, top)  the parts of model whose lowest point lies below plan height top collide
--   ContextGeom.tall(m, name, x0, y0, z0, x1, y1, z1, finish)   a box from plan extents, no part taller than MAX_PART
--   ContextGeom.turn(x, y, yaw) -> (x, y)   a plan vector turned by a plan yaw in degrees, counter-clockwise
--   ContextGeom.slab(m, name, c, hx, hy, z0, z1, finish, yaw?) -> BasePart   a square-cornered ring slab
--   ContextGeom.faces(c, hx, hy, yaw?) -> { Face }                          an outline's four faces
--   ContextGeom.onFace(m, name, f, a0, a1, d0, d1, z0, z1, finish) -> BasePart   a box on a face
--   ContextGeom.finPositions(h, step, skip?) -> { number }   fin positions along a face of half length h
--   ContextGeom.persistent(name) -> Model     a Model streamed to every client whatever its distance
--   ContextGeom.lerp(a, b, t) -> number
--   ContextGeom.partAt(m, name, cf, size, finish, class?) -> BasePart   a part at a world CFrame and size
--   ContextGeom.sideColumns(c, hx, hy, n, inset, r) -> { Pt }   junction columns along each side, corners included
-- ModuleScript at ServerStorage.DalbitContext.ContextGeom. Mirror of studio/context/ContextGeom.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local CP = require("./ContextPlan")
local Types = require("./ContextTypes")

type Finish = Types.Finish
type Opts = Types.Opts
type Pt = Types.Pt
type Face = Types.Face

local Plan = Kit.Plan
local KD = Kit.Detail

local ContextGeom = {}

-- Every context piece is out of reach and decorative: no collision, no touch, no shadow, except where the ground
-- district brings players to it (ContextGeom.reach).
local OPT: Opts = { decor = true, CastShadow = false }
local MAX_PART = 2048
ContextGeom.OPT = OPT
ContextGeom.FLOOR = Plan.Z_MAIN - Plan.Z_LOWER
ContextGeom.MAX_PART = MAX_PART
ContextGeom.DT = CP.DETAIL
-- The coplanar step: a member that would share a face with another (in one plane, overlapping) stands this far
-- proud of it or stops this far short of it, so the two never z-fight. Twice the joints tolerance, past the joints
-- gate's coplanar check with room to spare and flush to the eye.
ContextGeom.SET = KD.COPLANAR_SET

-- The parts of model within the players' reach collide: every part whose lowest point lies below plan height top
-- (its vertical extent from its CFrame and Size, so turned and tilted parts count right). Only CanCollide changes;
-- CanTouch and CastShadow stay as built. A part that spans top (the lowest piece of a tower's glass mass, up to
-- MAX_PART tall) collides over its whole height: it is the facade's face, so nothing reachable changes above.
function ContextGeom.reach(model: Instance, top: number)
	local limit = Kit.world(0, 0, top).Y
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local cf, s = p.CFrame, p.Size
			local half = (math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z)
				/ 2
			if cf.Position.Y - half < limit then
				p.CanCollide = true
			end
		end
	end
end

-- Box from plan extents, split vertically into parts no taller than MAX_PART.
function ContextGeom.tall(
	m: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	finish: Finish
)
	local n = math.ceil((z1 - z0) / MAX_PART)
	local h = (z1 - z0) / n
	for i = 0, n - 1 do
		Kit.box(m, name, x0, y0, z0 + i * h, x1, y1, z0 + (i + 1) * h, finish, OPT)
	end
end

-- Plan vector (x, y) turned by a plan yaw in degrees (counter-clockwise).
function ContextGeom.turn(x: number, y: number, yaw: number): (number, number)
	local r = math.rad(yaw)
	local cs, sn = math.cos(r), math.sin(r)
	return x * cs - y * sn, x * sn + y * cs
end

-- Square-cornered ring slab: the full rectangle of half sizes hx, hy round (cx, cy), turned by
-- a plan yaw (degrees) when one is given.
function ContextGeom.slab(
	m: Instance,
	name: string,
	c: Pt,
	hx: number,
	hy: number,
	z0: number,
	z1: number,
	finish: Finish,
	yaw: number?
): BasePart
	if yaw ~= nil then
		return Kit.boxAt(m, name, c[1], c[2], (z0 + z1) / 2, 2 * hx, 2 * hy, z1 - z0, yaw, finish, OPT)
	end
	return Kit.box(m, name, c[1] - hx, c[2] - hy, z0, c[1] + hx, c[2] + hy, z1, finish, OPT)
end

-- One face of a tower: a frame (origin o, along unit u, outward unit n) and its half length;
-- with a plan yaw the frames turn with it (ux: the face runs along the outline's own x).
function ContextGeom.faces(c: Pt, hx: number, hy: number, yaw: number?): { Face }
	local out: { Face } = {
		{ o = { 0, hy }, u = { 1, 0 }, n = { 0, 1 }, h = hx, ux = true },
		{ o = { 0, -hy }, u = { -1, 0 }, n = { 0, -1 }, h = hx, ux = true },
		{ o = { hx, 0 }, u = { 0, -1 }, n = { 1, 0 }, h = hy, ux = false },
		{ o = { -hx, 0 }, u = { 0, 1 }, n = { -1, 0 }, h = hy, ux = false },
	}
	for _, f in out do
		if yaw ~= nil then
			f.o = { ContextGeom.turn(f.o[1], f.o[2], yaw) }
			f.u = { ContextGeom.turn(f.u[1], f.u[2], yaw) }
			f.n = { ContextGeom.turn(f.n[1], f.n[2], yaw) }
			f.yaw = yaw
		end
		f.o = { c[1] + f.o[1], c[2] + f.o[2] }
	end
	return out
end

-- A box on a face: a along the face (from the face centre), d0..d1 outward from the face plane.
function ContextGeom.onFace(
	m: Instance,
	name: string,
	f: Face,
	a0: number,
	a1: number,
	d0: number,
	d1: number,
	z0: number,
	z1: number,
	finish: Finish
): BasePart
	local yaw = f.yaw
	if yaw ~= nil then
		local a, d = (a0 + a1) / 2, (d0 + d1) / 2
		local along, out = math.abs(a1 - a0), math.abs(d1 - d0)
		return Kit.boxAt(
			m,
			name,
			f.o[1] + f.u[1] * a + f.n[1] * d,
			f.o[2] + f.u[2] * a + f.n[2] * d,
			(z0 + z1) / 2,
			f.ux and along or out,
			f.ux and out or along,
			z1 - z0,
			yaw,
			finish,
			OPT
		)
	end
	local xa = f.o[1] + f.u[1] * a0 + f.n[1] * d0
	local ya = f.o[2] + f.u[2] * a0 + f.n[2] * d0
	local xb = f.o[1] + f.u[1] * a1 + f.n[1] * d1
	local yb = f.o[2] + f.u[2] * a1 + f.n[2] * d1
	return Kit.box(m, name, math.min(xa, xb), math.min(ya, yb), z0, math.max(xa, xb), math.max(ya, yb), z1, finish, OPT)
end

-- Fin positions along a face of half length h, every `step`, corners excluded. `skip` is another
-- fin family's step on the same face: the positions then split each of its bays evenly and leave
-- out its own positions, so no member sits inside one of its fins.
function ContextGeom.finPositions(h: number, step: number, skip: number?): { number }
	local out = {}
	local n = math.floor(2 * h / step + 0.5)
	local per = 1
	if skip ~= nil then
		local bays = math.max(1, math.floor(2 * h / skip + 0.5))
		per = math.max(1, math.floor(n / bays + 0.5))
		n = bays * per
	end
	local s = 2 * h / n
	for i = 1, n - 1 do
		if skip == nil or i % per ~= 0 then
			table.insert(out, -h + i * s)
		end
	end
	return out
end

-- Persistent model: streamed to every client whatever its distance (StreamingEnabled is on).
function ContextGeom.persistent(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	return m
end

function ContextGeom.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- A part of class `class` (default Part) at a world CFrame with a world size.
function ContextGeom.partAt(
	m: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	finish: Finish,
	class: string?
): BasePart
	local p = Instance.new(class or "Part") :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	Kit.finish(p, finish, OPT)
	p.Parent = m
	return p
end

-- Junction columns along each side, corners included: `n` per side, `inset` in from the deck edge.
function ContextGeom.sideColumns(c: Pt, hx: number, hy: number, n: number, inset: number, r: number): { Pt }
	local out, seen = {}, {}
	for _, f in ContextGeom.faces(c, hx - inset, hy - inset) do
		for k = 0, n - 1 do
			local a = -f.h + k * 2 * f.h / (n - 1)
			local x = f.o[1] + f.u[1] * a
			local y = f.o[2] + f.u[2] * a
			local key = string.format("%.2f,%.2f", x, y)
			if not seen[key] then
				seen[key] = true
				table.insert(out, { x, y, r })
			end
		end
	end
	return out
end

return ContextGeom
