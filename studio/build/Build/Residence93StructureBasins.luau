--!strict
-- Permanent wet works in upper GUST metres. The well faces set the water
-- dimensions. Bearing, membrane and tile all sit outside those faces.
-- The wellness fittings start on the finished tank and plant riser.
local N = require("./ResidenceNative")
local Plan = require("./Residence93StructurePlan")
local Surfaces = require("./Surfaces")
local Floors = require("./ResidenceFloorsPlan")

type Rect = Plan.Rect
type Basin = Plan.Basin
type Outlet = { u: number, v: number, bottom: number }
local Kit, L, P = N.Kit, N.Plan, N.P
local B = Plan.basins
local BEARING = L.Arrival - L.Ring.bottom
local FINISH = Kit.Detail.FINISH_T * N.MetresPerStud
local FACE = FINISH / 2
local INLAY = FACE / 2
local TILE = BEARING -- repeat the structural pitch along the waterline
local TRAP = BEARING / 2
local MAIN = Plan.riser
local PIPE = MAIN.radius
local SOCKET = PIPE + FACE
local GRATE = "Grate"
local BRANCH = "WasteBranch"
local WATERLINE = "Waterline"

local function course(m: Instance, name: string, r: Rect, cuts: { Rect }, lo: number, hi: number, material: N.Finish)
	for _, p in Surfaces.minus(r, cuts) do
		N.box(m, name, p[1], p[2], lo, p[3], p[4], hi, material)
	end
end

local function tank(m: Instance, b: Basin)
	local wall, bed = Plan.bounds(b, FINISH), Plan.bounds(b, BEARING)
	local tile, clear = Plan.bounds(b, FACE), Plan.bounds(b, 0)
	local bottom = -b.depth
	course(m, "BasinBed", bed, {}, bottom - BEARING, bottom - FINISH, P.Concrete)
	course(m, "BasinReturn", bed, { wall }, bottom - FINISH, L.SlabBottom, P.Concrete)
	course(m, "TankMembrane", wall, {}, bottom - FINISH, bottom - FACE, P.Hood)
	course(m, "SealedUpstand", wall, { tile }, bottom - FACE, -FINISH, P.Hood)
	course(m, "BasinTile", tile, { clear }, bottom, b.water - FINISH * 2, P.Paving)
	course(m, "ShadowBand", tile, { clear }, b.water - FINISH * 2, b.water - FINISH, P.BlackStone)

	local rim = Plan.rim(b)
	course(m, "Coping", rim, { clear }, -FINISH, Floors.top - INLAY, P.Stone)
	local edge = Plan.bounds(b, INLAY)
	course(m, "CopingEdge", edge, { clear }, Floors.top - INLAY, Floors.top, P.Fin)
	course(m, "HonedStone", rim, { edge }, Floors.top - INLAY, Floors.top, P.Paving)
end

-- The long sides own all four corners. Size the rectangular tesserae to
-- close the course at both ends without a short sliver against a return.
local function mosaic(m: Instance, b: Basin)
	local lo, hi = b.water - FINISH, -FINISH
	local function band(a: number, z: number, fixed: number, outside: number, alongU: boolean)
		local count = math.ceil((z - a) / TILE)
		local pitch = (z - a) / count
		for i = 1, count do
			local first, last = a + (i - 1) * pitch, a + i * pitch
			local finish = if i % 2 == 0 then P.Stone else P.Ceramic
			if alongU then
				N.box(m, WATERLINE, first, fixed, lo, last, outside, hi, finish)
			else
				N.box(m, WATERLINE, fixed, first, lo, outside, last, hi, finish)
			end
		end
	end
	band(b.u0 - FACE, b.u1 + FACE, b.v0 - FACE, b.v0, true)
	band(b.u0 - FACE, b.u1 + FACE, b.v1, b.v1 + FACE, true)
	band(b.v0, b.v1, b.u0 - FACE, b.u0, false)
	band(b.v0, b.v1, b.u1, b.u1 + FACE, false)
end

local function drain(m: Instance, d: Outlet): Rect
	local u, v, h = d.u, d.v, d.bottom
	local r = { u - TRAP, v - TRAP, u + TRAP, v + TRAP }
	N.box(m, "Trap", r[1], r[2], h - FACE, r[3], r[4], h - INLAY, P.Grate)
	for i = 0, math.round(2 * TRAP / FINISH) - 1 do
		local x = r[1] + i * FINISH
		N.box(m, GRATE, x, r[2], h - INLAY, x + FACE, r[4], h, P.Stainless)
	end
	return r
end

local function well(parent: Instance, name: string, b: Basin, outlets: { Outlet })
	local m, flush = Kit.chunk(name)
	tank(m, b)
	mosaic(m, b)
	local cuts: { Rect } = {}
	for _, d in outlets do
		table.insert(cuts, drain(m, d))
	end
	course(m, "BasinFloor", Plan.bounds(b, FACE), cuts, -b.depth - FACE, -b.depth, P.Stone)
	Kit.structural(flush(parent))
end

-- A pumped return below the deepest bed. The header occupies the strip
-- between lap and plunge. Neither branch from the south crosses A1.
local function manifold(parent: Instance, drains: { Outlet })
	local m, flush = Kit.chunk("BathingCourtReturn")
	local h = -B.lap.depth - BEARING - SOCKET * 2
	local line = (B.lap.v0 + B.plunge.v1) / 2
	local function joint(u: number, v: number)
		N.boxAt(m, "Coupling", u, v, h, SOCKET * 2, SOCKET * 2, SOCKET * 2, 0, P.Fin)
	end
	local function vertical(u: number, v: number, top: number)
		N.cylinder(m, "Sleeve", u, v, h + SOCKET, top, PIPE, P.Stainless)
		joint(u, v)
	end
	vertical(MAIN.u, MAIN.v, MAIN.top)
	N.tube(m, "ReturnMain", MAIN.u, MAIN.v - SOCKET, h, MAIN.u, line + SOCKET, h, PIPE, P.Stainless)
	joint(MAIN.u, line)
	local last = MAIN.u
	for _, d in drains do
		local hand = math.sign(d.v - line)
		vertical(d.u, d.v, d.bottom - FACE)
		N.tube(m, BRANCH, d.u, d.v - hand * SOCKET, h, d.u, line + hand * SOCKET, h, PIPE, P.Stainless)
		joint(d.u, line)
		N.tube(m, "WasteHeader", last + SOCKET, line, h, d.u - SOCKET, line, h, PIPE, P.Stainless)
		last = d.u
	end
	Kit.structural(flush(parent))
end

local function outlet(b: Basin, x: number, y: number): Outlet
	return { u = b.u0 + x * (b.u1 - b.u0), v = b.v0 + y * (b.v1 - b.v0), bottom = -b.depth }
end

local function build(parent: Instance)
	-- Keep the two lap grates north of the lane. Hot-bank drains land
	-- between the seats, and the plunge drains east of the entry treads.
	local west, east = outlet(B.lap, 0.25, 0.8), outlet(B.lap, 0.75, 0.8)
	local hot, cold = outlet(B.hot, 0.5, 0.25), outlet(B.plunge, 0.75, 0.5)
	well(parent, "LapBasin", B.lap, { west, east })
	well(parent, "JetBasin", B.hot, { hot })
	well(parent, "ColdBasin", B.plunge, { cold })
	manifold(parent, { west, east, hot, cold })
end

return table.freeze({ build = build })
