--!strict
-- The ground district's shared pieces (District and its constructors DistrictDeck, DistrictPlaza, DistrictMarket and
-- DistrictFurniture): its finishes and part options, the plan's heights, the geometry helpers at street-relative
-- heights (GroundParts: every z is above the street), the lettering on its signs, where a plan point streams, and the
-- paving lines' layers.
--
-- Contract:
--   DistrictBase.Finish                         the district's finishes by name: palette entries, and two compositions
--                                               of a palette material with a palette colour (no new colour)
--   DistrictBase.LitColor                       a signal lens's lit colour per lamp colour (Context.Finish's signal
--                                               entries; CarMotion lights them)
--   DistrictBase.DECOR, UPRIGHT, SOLID          part options: out of reach (no collision, no shadow), an upright a
--                                               walker meets (collides, no shadow), and plain
--   DistrictBase.ROAD_Z, PLATE_T, DZ, GW        the road's height, a plate's thickness, the deck's walking height and a
--                                               guard's footprint (its runs share one centre line)
--   DistrictBase.SET, LAYER, TOP                the coplanar step, the paving lines' layers per family ({z0, z1} over a
--                                               floor) and the height over every paving line
--   DistrictBase.rect(m, name, r, z0, z1, finish, opts?) -> BasePart      a box on plan rect r
--   DistrictBase.plate(m, name, r, z, finish) -> BasePart                 a PLATE_T plate on r at z, decor
--   DistrictBase.prism(m, name, A, B, C, z0, z1, finish) -> WedgePart     a vertical prism on a plan right triangle
--   DistrictBase.triangle(m, name, a, b, c, z0, z1, finish)               a plan triangle as two prisms
--   DistrictBase.polygon(m, name, poly, z0, z1, finish)                   a convex plan polygon as a fan of triangles
--   DistrictBase.planRun(m, name, run, across, z0, z1, finish, ends?, opts?) -> { BasePart }  a plan run of members
--   DistrictBase.guard(m, run, z)                                         a guard's shoe, glass and rail on run at z
--   DistrictBase.slope(m, name, a, b, wide, thick, finish, opts?) -> Part an inclined member from a to b
--   DistrictBase.lettering(part, face, lines, pps, share) -> SurfaceGui   brass lines on a part's face
--   DistrictBase.faceOf(v) -> Enum.NormalId                               an unturned part's face toward v
--   DistrictBase.regionAt(x, y) -> string     the model holding a plan point: its block, else the nearest edge side
--   DistrictBase.spanAt(x, y) -> string       the deck span model holding a plan point
--   DistrictBase.midpoint(pts) -> (x, y)      the middle of a run's first two points
--   DistrictBase.dusk(part)                   lights a part with the street lamps (Kit.dayNight)
--   DistrictBase.pavingLine(m, q, z) -> BasePart  a paving joint or band {x0, y0, x1, y1, axis, kind} on a floor at z
-- ModuleScript at ServerStorage.DalbitContext.DistrictBase. Mirror of studio/context/DistrictBase.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Context = require("./Context")
local DP = require("./DistrictPlan")
local GroundParts = require("./GroundParts")

export type Finish = GroundParts.Finish
export type Opts = GroundParts.Opts
export type Point = { number }
export type Rect = { any }
-- a plan run: its points, closed or not, and its ends' kinds or Kit.Joint end specs
export type Run = { pts: { Point }, closed: boolean?, start: any, finish: any }

local G = DP.GROUND
local D = G.D
local P = Kit.Palette
local KD = Kit.Detail
local PL = DP.PLACES
local PD = PL.D
local M = Enum.Material
local W = GroundParts

local DistrictBase = {}

-- Finishes: palette entries, and two compositions of a palette material with a palette colour (no new
-- colour): the road is asphalt in the Charcoal walls' colour, the centre line the tableware's paint in
-- brass's colour. The signal lenses' lit colours are Context.Finish's signal entries (CarMotion lights them).
local F = {
	Road = { M.Asphalt, P.Charcoal[2] },
	Paving = P.Paving,
	Stone = P.Stone,
	Lawn = P.Lawn,
	Curb = P.Concrete,
	Setts = P.BlackStone,
	Apron = P.Paving,
	White = P.Ceramic,
	Yellow = { P.Ceramic[1], P.Brass[2] },
	Grate = P.Grate,
	Deck = P.Paving,
	Structure = P.Concrete,
	Glass = P.Glass,
	Shoe = P.Stainless,
	Rail = P.Brass,
	Nosing = P.BlackStone,
	Pole = P.Fin,
	Housing = P.Hood,
	Lens = P.Water,
	Blade = P.BlackStone,
	Lettering = P.Brass,
	Seat = P.Oak,
	Metal = P.Fin,
	Steel = P.Stainless,
	Handrail = P.Hood,
	Foliage = P.Foliage,
	Water = P.Water,
	Fabric = P.Fabric,
	LampLens = P.Glow,
}
DistrictBase.Finish = F
local CF = Context.Finish
DistrictBase.LitColor = {
	red = CF.SignalRed[2],
	amber = CF.SignalAmber[2],
	green = CF.SignalGreen[2],
	arrow = CF.SignalGreen[2],
	walk = CF.SignalGreen[2],
	dont = CF.SignalRed[2],
}

-- Out of reach (heads, arms, canopies, lenses, markings): no collision. Uprights a walker meets at street level
-- (poles, trunks, cabinets) collide like the bollards and benches, without shadows.
local DECOR: Opts = { decor = true, CastShadow = false }
local UPRIGHT: Opts = { CastShadow = false }
local SOLID: Opts = {}
DistrictBase.DECOR, DistrictBase.UPRIGHT, DistrictBase.SOLID = DECOR, UPRIGHT, SOLID
local PLATE_T: number = G.plate_t
DistrictBase.ROAD_Z = G.road_z
DistrictBase.PLATE_T = PLATE_T
DistrictBase.DZ = DP.DECK.z
local GW: number = math.max(D.shoe.w, D.rail.w, D.glass_t) -- a guard's footprint: its runs share one centre line
DistrictBase.GW = GW

-- ----------------------------------------------------------------------------------------- geometry
local function rect(m: Instance, name: string, r: Rect, z0: number, z1: number, finish: Finish, opts: Opts?): BasePart
	return W.box(m, name, r[1], r[2], z0, r[3], r[4], z1, finish, opts or SOLID)
end
DistrictBase.rect = rect

local function plate(m: Instance, name: string, r: Rect, z: number, finish: Finish): BasePart
	return rect(m, name, r, z, z + PLATE_T, finish, DECOR)
end
DistrictBase.plate = plate

-- A vertical prism on the plan right triangle {A, B, C} (right angle at A) from z0 to z1, as a WedgePart
-- (Context's prism: the wedge's right-angle edge is its back-bottom one; local X vertical, +Y from A
-- toward C, -Z from A toward B).
local function prism(
	m: Instance,
	name: string,
	A: Point,
	B: Point,
	C: Point,
	z0: number,
	z1: number,
	finish: Finish
): WedgePart
	local ly = Vector3.new(C[1] - A[1], 0, A[2] - C[2])
	local lz = Vector3.new(A[1] - B[1], 0, B[2] - A[2])
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = Vector3.new(z1 - z0, ly.Magnitude, lz.Magnitude)
	p.CFrame = CFrame.fromMatrix(
		W.world((B[1] + C[1]) / 2, (B[2] + C[2]) / 2, (z0 + z1) / 2),
		ly.Unit:Cross(lz.Unit),
		ly.Unit,
		lz.Unit
	)
	Kit.finish(p, finish)
	p.Parent = m
	return p
end
DistrictBase.prism = prism

-- A plan triangle as two right-triangle prisms, split at the foot of the altitude onto its longest side.
local function triangle(m: Instance, name: string, a: Point, b: Point, c: Point, z0: number, z1: number, finish: Finish)
	local pts = { a, b, c }
	local function d2(p: Point, q: Point): number
		return (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2
	end
	local best, k = -1, 1
	for i = 1, #pts do
		local l = d2(pts[i], pts[i % #pts + 1])
		if l > best then
			best, k = l, i
		end
	end
	local p, q, r = pts[k], pts[k % #pts + 1], pts[(k + 1) % #pts + 1]
	local t = ((r[1] - p[1]) * (q[1] - p[1]) + (r[2] - p[2]) * (q[2] - p[2])) / best
	local f = { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t }
	prism(m, name, f, p, r, z0, z1, finish)
	prism(m, name, f, q, r, z0, z1, finish)
end
DistrictBase.triangle = triangle

-- A convex plan polygon as a fan of triangles from its first point.
function DistrictBase.polygon(m: Instance, name: string, poly: { Point }, z0: number, z1: number, finish: Finish)
	for i = 2, #poly - 1 do
		triangle(m, name, poly[1], poly[i], poly[i + 1], z0, z1, finish)
	end
end

-- A plan run of members across wide from z0 to z1 through pts (Kit.run: flush corners). ends maps a
-- run's start / finish kind to a Kit.Joint end spec.
local function planRun(
	m: Instance,
	name: string,
	run: Run,
	across: number,
	z0: number,
	z1: number,
	finish: Finish,
	ends: { [string]: any }?,
	opts: Opts?
): { BasePart }
	local o = table.clone(opts or SOLID)
	o.closed = run.closed
	local function e(spec: any): any
		if type(spec) == "table" then
			return spec
		end
		return spec and ends and ends[spec] or nil
	end
	o.start, o.finish = e(run.start), e(run.finish)
	return W.run(m, name, run.pts, { across = across, z0 = z0, z1 = z1 }, finish, o)
end
DistrictBase.planRun = planRun

-- A guard's three layers from z to z + h (h tall): the stainless shoe, the glass and the brass top rail, each its
-- name, width, band and finish.
export type Layer = { name: string, w: number, z0: number, z1: number, finish: Finish }
local function guardLayers(z: number, h: number): { Layer }
	return {
		{ name = "GuardShoe", w = D.shoe.w, z0 = z, z1 = z + D.shoe.h, finish = F.Shoe },
		{ name = "GuardGlass", w = D.glass_t, z0 = z + D.shoe.h, z1 = z + h - D.rail.h, finish = F.Glass },
		{ name = "GuardRail", w = D.rail.w, z0 = z + h - D.rail.h, z1 = z + h, finish = F.Rail },
	}
end
DistrictBase.guardLayers = guardLayers

-- A guard's three runs (stainless shoe, glass, brass top rail) on one centre line at floor z. Its free
-- ends: "tower" runs on to the tower's face, "arrival" stops on the near face of the stair's side guard
-- that runs across it, "inline" meets a stair's side guard running on along its line.
function DistrictBase.guard(m: Instance, run: Run, z: number)
	for _, l in guardLayers(z, D.guard_h) do
		planRun(
			m,
			l.name,
			run,
			l.w,
			l.z0,
			l.z1,
			l.finish,
			{ tower = { extend = GW / 2 }, arrival = { extend = -l.w / 2 } }
		)
	end
end

-- A box from plan point a to b ({x, y, z}), wide across (horizontal) and thick normal to it, its ends
-- square to it: an inclined member (an escalator's truss, glass, handrail).
function DistrictBase.slope(
	m: Instance,
	name: string,
	a: Point,
	b: Point,
	wide: number,
	thick: number,
	finish: Finish,
	opts: Opts?
): Part
	local pa, pb = W.world(a[1], a[2], a[3]), W.world(b[1], b[2], b[3])
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(wide, thick, (pb - pa).Magnitude)
	p.CFrame = CFrame.lookAt((pa + pb) / 2, pb, Vector3.yAxis)
	Kit.finish(p, finish, opts)
	p.Parent = m
	return p
end

-- A SurfaceGui of lines {text, ...} on a part's face, brass on the part's dark finish, one line each.
function DistrictBase.lettering(
	part: BasePart,
	face: Enum.NormalId,
	lines: { string },
	pps: number,
	share: number
): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = KD.WORDMARK_LIGHT
	for i, text in lines do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = P.Invisible.Transparency
		label.Text = text
		label.Font = KD.SIGN_FONT
		Kit.fitLine(label, share * part.Size.Y * pps, part.Size.Y * pps / #lines, i, #lines)
		label.TextColor3 = F.Lettering[2]
		label.Parent = gui
	end
	gui.Parent = part
	return gui
end

-- The NormalId of an unturned part's face toward plan direction v (axis-aligned).
function DistrictBase.faceOf(v: Point): Enum.NormalId
	if math.abs(v[1]) > math.abs(v[2]) then
		return v[1] > 0 and Enum.NormalId.Right or Enum.NormalId.Left
	end
	return v[2] > 0 and Enum.NormalId.Front or Enum.NormalId.Back
end

local function inRect(r: Rect, x: number, y: number): boolean
	return x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4]
end

-- ------------------------------------------------------------------------------ where things stream
-- The model holding plan point (x, y): its block, else the nearest edge side.
local EDGES: { [string]: { Rect } } = G.edges
function DistrictBase.regionAt(x: number, y: number): string
	for _, b in DP.BLOCKS do
		if inRect(b.rect, x, y) then
			return "Block_" .. b.id
		end
	end
	local best, name: string? = math.huge, nil
	for side, rs in EDGES do
		for _, r in rs do
			local dx = math.max(r[1] - x, 0, x - r[3])
			local dy = math.max(r[2] - y, 0, y - r[4])
			local d = math.sqrt(dx * dx + dy * dy)
			if d < best then
				best, name = d, "Edge_" .. side
			end
		end
	end
	return name :: string
end

function DistrictBase.spanAt(x: number, y: number): string
	for _, s in DP.DECK.spans do
		if inRect(s.rect, x, y) then
			return "Deck_" .. s.id
		end
	end
	return "Deck_" .. DP.DECK.spans[1].id
end

function DistrictBase.midpoint(pts: { Point }): (number, number)
	local a, b = pts[1], pts[2]
	return (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
end

-- ----------------------------------------------------------------------------- 5g places: shared
-- The places (5g): DistrictPlan.PLACES (district_plan.py's "5g places" block) holds their layout and values; the
-- house's constructors (Build's Fitout, Furniture, Props, Hall) build the benches, stools, tables, props and lanterns
-- at world heights (GZ + z). Fixed pieces (paving lines, inlays, benches, the totem, the pool's basin, ring and
-- stones, the market's coping line) are structural; tents, tables, stools, props, lanterns, every lit glow and the
-- ring's mirror image are not.
local SET: number = KD.COPLANAR_SET
DistrictBase.SET = SET
local DN = Kit.Atmosphere.DayNight
local DUSK = DN.kinds[DN.street] -- the places' glow and bulbs light with the street lamps
function DistrictBase.dusk(part: BasePart)
	return Kit.dayNight(part, DUSK)
end

-- Paving lines: each family in its own layer of COPLANAR_SET steps, from one step over the floor (so no line's
-- underside lies in the plane of a foot, a kick or a step standing on the floor), the lines along y twice as thick as
-- those along x, so no two lines share a face where they cross and the two axes are never one joint family.
local LAYER: { [string]: { number } } = {}
local TOP = SET -- then over every paving line: the brass axis line, the inlay, the mats
for _, k in { "xjoint", "yjoint", "xband", "yband" } do
	local t = (string.sub(k, 1, 1) == "y" and 2 or 1) * SET
	LAYER[k] = { TOP, TOP + t }
	TOP += t
end
DistrictBase.LAYER = LAYER
DistrictBase.TOP = TOP

-- A paving line {x0, y0, x1, y1, axis, kind} (a centre segment) on a floor at z: a joint in the house's grout
-- (Concrete) joint_w wide, a band of the darker paving band_w wide.
function DistrictBase.pavingLine(m: Instance, q: Rect, z: number): BasePart
	local band = q[6] == "band"
	local h = (band and PD.band_w or PD.joint_w) / 2
	local L = LAYER[q[5] .. q[6]]
	local f = band and P.Paving or P.Concrete
	local name = band and "PavingBand" or "PavingJoint"
	if q[5] == "x" then
		return W.box(m, name, q[1], q[2] - h, z + L[1], q[3], q[2] + h, z + L[2], f, DECOR)
	end
	return W.box(m, name, q[1] - h, q[2], z + L[1], q[1] + h, q[4], z + L[2], f, DECOR)
end

return table.freeze(DistrictBase)
