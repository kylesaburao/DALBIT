--!strict
-- R031 working plate, structural grid and three-storey hall. Build into the
-- residence's Frame folder in construction space. The core owns its roof plug.
-- build93 uses the bathing court openings. floor replaces just the horizontal
-- assembly, including the west bearing and its oak cover, under an existing grid.
local N = require("./ResidenceNative")
local Surfaces = require("./Surfaces")

local Kit, P, L = N.Kit, N.P, N.Plan
local SCALE = N.MetresPerStud
local FINISH = Kit.Detail.FINISH_T * SCALE
local BRONZE = Kit.Detail.BRASS_LINE * SCALE
local REVEAL = Kit.Detail.BRASS_LINE_D * SCALE
local BED = L.Arrival - L.Ring.bottom -- match the structural depth of the arrival deck
local BEARING = L.SlabBottom + BED
local FLOOR, BASE = "Floor", "PitBed"
local DECKHEAD = (Kit.DataCentre.MachineY - L.GroundY) * SCALE + L.DeckheadOffset
local Frame = {}

type Rect = Surfaces.Rect
type Point = { number }
type Finish = N.Finish

-- The wider edge lies at +V for the south haunch and -V for the north.
-- Local wedge X is vertical, -Y faces the centre and +Z the wider edge.
local function haunch(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	side: number,
	lo: number,
	hi: number,
	finish: Finish
)
	local corner = Instance.new("WedgePart")
	local turn = math.sign(v)
	corner.Name = name
	corner.Size = Vector3.new(hi - lo, side, side) / SCALE
	corner.CFrame = N.cf(u, v, (lo + hi) / 2)
		* CFrame.Angles(0, if turn < 0 then math.pi else 0, -math.sign(u) * turn * math.pi / 2)
	Kit.finish(corner, finish)
	corner.Parent = parent
end

-- Split the chamfers at any opening edge in their slope (the basin starts
-- south of the west straight). No cut then needs to trim a triangle.
local function slab(
	parent: Instance,
	name: string,
	outline: { Point },
	holes: { Rect },
	lo: number,
	hi: number,
	finish: Finish
)
	local u, v, knee = outline[3][1], outline[5][2], outline[4][2]
	local levels = { -v, -knee, knee, v }
	for _, hole in holes do
		for _, edge in { hole[2], hole[4] } do
			if math.abs(edge) > knee and math.abs(edge) < v then
				table.insert(levels, edge)
			end
		end
	end
	table.sort(levels)
	for i = 2, #levels do
		local a, b = levels[i - 1], levels[i]
		local half = u - math.max(0, math.abs(a) - knee, math.abs(b) - knee)
		for _, rect in Surfaces.minus({ -half, a, half, b }, holes) do
			N.box(parent, name, rect[1], rect[2], lo, rect[3], rect[4], hi, finish)
		end
		if half < u then
			for _, sign in { -1, 1 } do
				haunch(parent, name, sign * (half + (b - a) / 2), (a + b) / 2, b - a, lo, hi, finish)
			end
		end
	end
end

-- Continue both courses over the west bearing, keeping the surrounding
-- slab joints and the same finished level across all four edges.
local function cover(parent: Instance, frame: CFrame?)
	local r = L.WestInfill
	local function layer(name: string, lo: number, hi: number, finish: Finish)
		local part = N.box(parent, name, r.u0, r.v0, lo, r.u1, r.v1, hi, finish)
		if frame then
			part.CFrame = frame * part.CFrame
			Kit.structural(part)
		end
	end
	layer("FloorSlab", BEARING, -FINISH, P.Concrete)
	layer("StoneField", -FINISH, 0, P.Oak)
end

-- Survey the installed bearing in world space before releasing the two
-- new members. All rectangular floor courses share the same grid axes.
function Frame.infill(parent: Instance, frame: CFrame): () -> ()
	local r = L.WestInfill
	local centre = frame * N.cf((r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2, (L.SlabBottom + BEARING) / 2)
	local size = Vector3.new(r.u1 - r.u0, BED, r.v1 - r.v0) / SCALE
	local tol = Kit.Detail.JOINT_TOL
	local base = parent:FindFirstChild(BASE)
	assert(parent.Name == FLOOR and base and base:IsA("Part"), "ResidenceFrame: missing west bearing")
	assert(
		base.Locked
			and base.Anchored
			and base.CanCollide
			and base:GetAttribute(Kit.STRUCTURAL)
			and base.Material == P.Concrete[1]
			and (base.Size - size).Magnitude <= tol
			and (base.Position - centre.Position).Magnitude <= tol
			and (base.CFrame.RightVector - centre.RightVector).Magnitude * size.X <= tol
			and (base.CFrame.UpVector - centre.UpVector).Magnitude * size.Y <= tol,
		"ResidenceFrame: altered west bearing"
	)
	for _, part in parent:GetChildren() do
		if part ~= base and part:IsA("Part") then
			local p = centre:PointToObjectSpace(part.Position)
			local extent = (size + part.Size) / 2
			assert(
				math.abs(p.X) >= extent.X - tol or math.abs(p.Z) >= extent.Z - tol,
				"ResidenceFrame: west bay occupied"
			)
		end
	end
	return function()
		cover(parent, frame)
	end
end

local function plate(chunk: Instance, voids: { Rect }, finishes: { Rect })
	local r = L.WestInfill
	local infill = { r.u0, r.v0, r.u1, r.v1 }
	table.insert(voids, infill)
	table.insert(finishes, infill)
	slab(chunk, "FloorSlab", L.Plate, voids, L.SlabBottom, -FINISH, P.Concrete)
	slab(chunk, "StoneField", L.Plate, finishes, -FINISH, 0, P.Oak)
	N.box(chunk, BASE, r.u0, r.v0, L.SlabBottom, r.u1, r.v1, BEARING, P.Concrete)
	cover(chunk)
end

function Frame.floor(parent: Instance): Model
	local Plan = require("./Residence93StructurePlan")
	local chunk, flush = Kit.chunk(FLOOR)
	local voids, finishes = {}, {}
	for _, b in Plan.basins do
		table.insert(voids, Plan.bounds(b, FINISH))
		table.insert(finishes, Plan.rim(b))
	end
	plate(chunk, voids, finishes)
	return Kit.structural(flush(parent))
end

local function floor(parent: Instance)
	local pool = L.Pool
	local basin = { pool.u0, pool.v0, pool.u1, pool.v1 }
	local chunk, flush = Kit.chunk(FLOOR)
	plate(chunk, { basin }, { basin })

	-- The floor edge carries the basin sides down to the soffit. Continue
	-- them below it to a bearing bed outside the full water envelope.
	local shell = { pool.u0 - BED, pool.v0 - BED, pool.u1 + BED, pool.v1 + BED }
	local bottom = -L.PoolDepth
	for _, edge in Surfaces.minus(shell, { basin }) do
		N.box(chunk, "BasinReturn", edge[1], edge[2], bottom, edge[3], edge[4], L.SlabBottom, P.Concrete)
	end
	N.box(chunk, "BasinBed", shell[1], shell[2], bottom - BED, shell[3], shell[4], bottom, P.Concrete)
	Kit.structural(flush(parent))
end

local function columns(parent: Instance)
	local chunk, flush = Kit.chunk("Columns")
	local base, shoulder = L.Core.baseTop, L.Core.stripTop
	for _, pier in L.Piers do
		local m = N.model(chunk, pier.name)
		local u, v, r = pier.u, pier.v, pier.r
		N.cylinder(m, "TransferPier", u, v, DECKHEAD, L.SlabBottom, r, P.Concrete)
		N.cylinder(m, "Plinth", u, v, 0, base, r, P.BlackStone)
		N.cylinder(m, "FootRing", u, v, base, base + BRONZE, r, P.Fin)
		N.cylinder(m, "Pier", u, v, base + BRONZE, shoulder, r - REVEAL, P.Concrete)
		N.cylinder(m, "HeadRing", u, v, shoulder, shoulder + BRONZE, r, P.Fin)
		N.cylinder(m, "Capital", u, v, shoulder + BRONZE, L.Ceiling, r, P.Charcoal)
	end
	Kit.structural(flush(parent))
end

local function course(
	parent: Instance,
	name: string,
	path: { Point },
	lo: number,
	hi: number,
	finish: Finish,
	closed: boolean
)
	local points = {}
	for _, point in path do
		local x, y = N.xyz(point[1], point[2], 0)
		table.insert(points, { x, y })
	end
	local _, _, z0 = N.xyz(0, 0, lo)
	local _, _, z1 = N.xyz(0, 0, hi)
	Kit.run(parent, name, points, { across = L.HallWall / SCALE, z0 = z0, z1 = z1 }, finish, { closed = closed })
end

local function hall(parent: Instance)
	local chunk, flush = Kit.chunk("GrandHall")
	local h, inset = L.Hall, L.HallWall / 2
	-- Inside offset of the 45-degree turns, preserving HALL as the outer line.
	local along = inset * (math.sqrt(2) - 1)
	local u, v = h[3][1] - inset, h[5][2] - inset
	local a, b = h[2][1] - along, h[4][2] - along
	local opening, base = L.AxisWidth / 2, L.Core.baseTop
	local jamb = opening + BRONZE
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			local run = { { su * jamb, sv * v }, { su * a, sv * v }, { su * u, sv * b }, { su * u, sv * jamb } }
			course(chunk, "Dado", run, 0, base, P.BlackStone, false)
			course(chunk, "DadoCap", run, base, base + BRONZE, P.Fin, false)
			course(chunk, "HallWall", run, base + BRONZE, L.AxisHead, P.Paving, false)
			course(chunk, "PortalReturn", { { su * opening, sv * v }, run[1] }, 0, L.AxisHead, P.Fin, false)
			course(chunk, "PortalReturn", { { su * u, sv * opening }, run[#run] }, 0, L.AxisHead, P.Fin, false)
		end
	end
	local ring = { { -a, -v }, { a, -v }, { u, -b }, { u, b }, { a, v }, { -a, v }, { -u, b }, { -u, -b } }
	course(chunk, "Architrave", ring, L.AxisHead, L.AxisHead + BRONZE, P.Fin, true)
	course(chunk, "Clerestory", ring, L.AxisHead + BRONZE, L.ArtTop, P.Paving, true)
	course(chunk, "UpperWall", ring, L.ArtTop, L.Ceiling, P.Charcoal, true)
	local x, y = L.Core.halfU, L.Core.halfV
	slab(chunk, "HallRoof", h, { { -x, -y, x, y } }, L.Ceiling, L.RoofTop, P.Charcoal)
	Kit.structural(flush(parent))
end

function Frame.build(parent: Instance)
	floor(parent)
	columns(parent)
	hall(parent)
end

function Frame.build93(parent: Instance)
	Frame.floor(parent)
	columns(parent)
	hall(parent)
end

return table.freeze(Frame)
