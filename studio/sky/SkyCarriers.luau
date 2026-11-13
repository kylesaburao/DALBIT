--!strict
-- The weather's carriers (phase 5d; docs/detail-notes/5d/time-of-day.md sections 5 and 6), for
-- ServerScriptService.DalbitSky.Sky to publish on SkySync's Clouds and Rain: each carrier's world CFrame (its look
-- vector the way its particles fly, so a Front emitter's particles fly that way), Size and Rate, which
-- ReplicatedStorage.DalbitSky.Weather turns into invisible emitter parts on each client. Works on Kit, Plan and
-- ContextPlan as passed in; Roblox datatypes only (CFrame, Vector3, Random), no instances.
--   SkyCarriers.clouds(Kit, Plan, CP) -> { Carrier }
--     the cloud deck's banks: a CP.CLOUDS.grid square of cells round the plate's centre, each a box from the deck's
--     base to its top (half the largest puff inside both), its look vector along Kit.Atmosphere.Wind (the puffs'
--     drift), its Rate jittered by CP.CLOUDS.rate_jitter with a Random seeded by CP.CLOUDS.seed.
--   SkyCarriers.rain(Kit, Plan) -> { Carrier }
--     the rain's carriers, each with its kind (SkyNames.Kind) and Rate at full rain; a Portal carrier also its Speed
--     and Lifetime. Every rain carrier stands on the Building: its plan points and plan axes go to the world through
--     the building frame (Kit.Building), while the wind and the fall stay the site's (Kit.world's: the wind is a
--     compass bearing). Drop: runs of Rain.Drop.run outside the main floor's glass (the plate's edge Plan.GLASS_IN in,
--     less the portal's span) and the lower floor's tinted runs (Plan.TINTED_GLASS). Streak: strips round the plate's
--     edge on Plan.Z_DECK_TOP, from Rain.Streak.out outside it in to an inset on the sides the wind blows toward the
--     plate, leaning Rain.Streak.lean toward the wind, so no streak falls over the plate above Plan.Z_DECK_BOT
--     (asserted in the plate's terms). Portal: a strip outside each open end of the portal under the soffit, slanting
--     in so it lands Rain.Portal.reach in, its life the fall from Plan.Z_SOFFIT to Plan.Z_MAIN, so each ends on the
--     floor or within the main slab (asserted).
-- ModuleScript at ServerScriptService.DalbitSky.SkyCarriers. Mirror of studio/sky/SkyCarriers.luau in the project
-- folder. Tested offline (rain at a turned, raised frame) by studio/sky/tests/carriers.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitSky.SkyNames)
local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame)

-- the modules passed in, typed from their fixed places (types only; Sky requires them)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type Streak = typeof(require(ServerStorage.DalbitBuild.Kit).Atmosphere.Rain.Streak)
type PlanApi = typeof(require(ServerStorage.DalbitBuild.Plan))
type ContextPlanApi = typeof(require(ServerStorage.DalbitContext.ContextPlan))

local SkyCarriers = {}

export type Carrier = {
	kind: string?,
	CFrame: CFrame,
	Size: Vector3,
	Rate: number,
	Speed: number?,
	Lifetime: number?,
}

-- the world frame helpers: on the Building (the building frame, Kit.Building) a plate point's world point, a plate
-- direction's world unit vector and a plate height's world height; on the site (Kit.world) the wind and the fall
type Frames = {
	at: (x: number, y: number, z: number) -> Vector3,
	worldDir: (x: number, y: number, z: number) -> Vector3,
	height: (z: number) -> number,
	wind: Vector3,
	down: Vector3,
}

local function frames(Kit: KitApi): Frames
	local building = Kit.Building
	local origin: Vector3 = Kit.world(0, 0, 0)
	local function siteDir(x: number, y: number, z: number): Vector3
		return (Kit.world(x, y, z) - origin).Unit
	end
	local toward = math.rad(Kit.Atmosphere.Wind.toward)
	return {
		at = function(x: number, y: number, z: number): Vector3
			return BuildingFrame.toWorld(building, x, y, z)
		end,
		worldDir = function(x: number, y: number, z: number): Vector3
			return BuildingFrame.toWorldVector(building, x, y, z).Unit
		end,
		height = function(z: number): number
			local _, y = BuildingFrame.plateToWorld(building, 0, 0, z)
			return y
		end,
		wind = siteDir(math.sin(toward), math.cos(toward), 0), -- the way the wind blows, level
		down = siteDir(0, 0, -1),
	}
end

-- a carrier's frame at world `pos`: its look vector along `dir` (so a Front emitter's particles fly that way), its
-- right vector along `along` made square to it; a carrier's Size is (along, square to both, along dir)
local function frame(pos: Vector3, dir: Vector3, along: Vector3): CFrame
	local right = (along - dir * along:Dot(dir)).Unit
	return CFrame.fromMatrix(pos, right, (-dir):Cross(right), -dir)
end

-- `n` equal pieces of a..b, none longer than `run`: calls piece(centre, length) for each
local function pieces(a: number, b: number, run: number, piece: (number, number) -> ())
	local n = math.ceil((b - a) / run)
	local len = (b - a) / n
	for k = 1, n do
		piece(a + (k - 0.5) * len, len)
	end
end

-- half the world height a box of `size` spans at rotation `cf` (world up is +Y, Kit.world)
local function rise(cf: CFrame, size: Vector3): number
	return (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z)
		/ 2
end

-- a box's eight corners in world space
local function corners(cf: CFrame, size: Vector3): { Vector3 }
	local out = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(out, cf:PointToWorldSpace(size * Vector3.new(sx, sy, sz) / 2))
			end
		end
	end
	return out
end

-- studs the asserts allow for rounding: the insets and the portal's life are solved so their worst corners end
-- exactly on the line, and Vector3 and CFrame hold float32 (about 3e-5 at the plate's coordinates)
local EPS = 1e-3

function SkyCarriers.clouds(Kit: KitApi, Plan: PlanApi, CP: ContextPlanApi): { Carrier }
	local f = frames(Kit)
	local C = CP.CLOUDS
	local out: { Carrier } = {}
	-- the puffs' centres stay half the largest puff inside the deck as seen
	local zTop, zBase = C.top - C.size.max / 2, C.base + C.size.max / 2
	local rng = Random.new(C.seed)
	local half = Plan.PLATE / 2
	for i = 1, C.grid do
		for j = 1, C.grid do
			local x = half + (i - (C.grid + 1) / 2) * C.cell
			local y = half + (j - (C.grid + 1) / 2) * C.cell
			table.insert(out, {
				CFrame = frame(Kit.world(x, y, (zTop + zBase) / 2), f.wind, f.down:Cross(f.wind)),
				Size = Vector3.new(C.cell, zTop - zBase, C.cell),
				Rate = C.rate * (1 + C.rate_jitter * (2 * rng:NextNumber() - 1)),
			})
		end
	end
	return out
end

-- Drop carriers outside the main floor's glass and the lower floor's tinted runs
local function drops(Kit: KitApi, Plan: PlanApi, f: Frames, out: { Carrier })
	local Dr = Kit.Atmosphere.Rain.Drop
	local PLATE, G = Plan.PLATE, Plan.GLASS_IN
	local w = PLATE - G
	local alongX, alongY = f.worldDir(1, 0, 0), f.worldDir(0, 1, 0)
	-- drop carriers outside a glass line: along plan x (alongPlanX true) or y at plan coordinate c, facing `outward`
	-- (+1 or -1 on the other axis), from a0 to a1, z0 to z1
	local function glass(
		alongPlanX: boolean,
		c: number,
		outward: number,
		a0: number,
		a1: number,
		z0: number,
		z1: number
	)
		local off = c + outward * (Kit.Detail.GLASS_T / 2 + Dr.off + Dr.depth / 2)
		local outDir = if alongPlanX then f.worldDir(0, outward, 0) else f.worldDir(outward, 0, 0)
		local along = if alongPlanX then alongX else alongY
		pieces(a0, a1, Dr.run, function(a: number, len: number)
			local pos = if alongPlanX then f.at(a, off, (z0 + z1) / 2) else f.at(off, a, (z0 + z1) / 2)
			table.insert(out, {
				kind = N.Kind.Drop,
				CFrame = frame(pos, outDir, along),
				Size = Vector3.new(len, z1 - z0, Dr.depth),
				Rate = Dr.rate * len * (z1 - z0),
			})
		end)
	end
	-- the main floor's glass on all four sides, less the open portal's span on the south and north
	for _, side in { { G, -1 }, { w, 1 } } do
		glass(true, side[1], side[2], G, Plan.INT_X, Plan.Z_MAIN, Plan.Z_SOFFIT)
		glass(true, side[1], side[2], Plan.PORTAL_X1, w, Plan.Z_MAIN, Plan.Z_SOFFIT)
	end
	glass(false, G, -1, G, w, Plan.Z_MAIN, Plan.Z_SOFFIT)
	glass(false, w, 1, G, w, Plan.Z_MAIN, Plan.Z_SOFFIT)
	-- the lower floor's tinted runs, UMBRA's and ECLIPSE's ({x0, y0, x1, y1}, along x or along y), facing away from
	-- the plate's centre
	for _, t in Plan.TINTED_GLASS do
		if t[2] == t[4] then
			local a0, a1 = math.min(t[1], t[3]), math.max(t[1], t[3])
			glass(true, t[2], math.sign(t[2] - PLATE / 2), a0, a1, Plan.Z_LOWER, Plan.Z_LOWER_CEIL)
		else
			local a0, a1 = math.min(t[2], t[4]), math.max(t[2], t[4])
			glass(false, t[1], math.sign(t[1] - PLATE / 2), a0, a1, Plan.Z_LOWER, Plan.Z_LOWER_CEIL)
		end
	end
end

-- a plate edge's streak strip: its outward plan normal, the axis its pieces run along, and (solved) the height its
-- tilt lifts it by and how far outside the edge it stops
type Edge = { n: { number }, along: Vector3, rise: number, inset: number }

-- Each edge's rise and inset. A streak strip is a box square to the fall, lifted to sit on the deck top (the tilt
-- lifts its far corners: `rise`, for the largest piece), and runs from St.out outside its edge in to `inset` outside
-- it. A streak drifts tan(lean) studs along the wind per stud of fall, so across an edge it moves `slope` studs toward
-- the plate per stud (the wind's share across the edge toward the plate, 0 where it blows away): `inset` is the least
-- for which the box's worst corner, at its start and where it reaches Plan.Z_DECK_BOT, stays on or outside the plate's
-- edge (asserted after). Below the deck bottom the own tower's curtain wall (Context.ownTower, opaque) hides any that
-- drift on into it.
local function solveEdge(name: string, e: Edge, St: Streak, Plan: PlanApi, f: Frames, fall: Vector3, lean: number)
	local o = St.out
	local largest = Vector3.new(St.run, o, St.depth)
	local rot = frame(Vector3.zero, fall, e.along)
	local m = f.worldDir(-e.n[1], -e.n[2], 0) -- across the edge toward the plate
	local slope = math.tan(lean) * math.max(0, f.wind:Dot(m))
	e.rise = rise(rot, largest)
	-- how far in a box axis reaches toward the plate per stud of half size, at its start or at the deck bottom
	local function k(axis: Vector3): number
		return math.max(math.abs(axis:Dot(m)), math.abs(axis:Dot(m) + slope * axis.Y))
	end
	local kR, kU, kB = k(rot.RightVector), k(rot.UpVector), k(rot.LookVector)
	-- the middle sits (inset + o) / 2 out; the worst corner (piece St.run, width o - inset) reaches in by
	-- (St.run * kR + (o - inset) * kU + St.depth * kB) / 2, and the fall from the middle to the deck bottom by
	-- slope * (its height above it): solved for inset
	local fallZ = Plan.Z_DECK_TOP + e.rise - Plan.Z_DECK_BOT
	e.inset = math.max(0, (St.run * kR + St.depth * kB + 2 * slope * fallZ - o * (1 - kU)) / (1 + kU))
	assert(e.inset < o, "Kit.Atmosphere.Rain.Streak.out: no " .. name .. " strip left past the upwind inset")
end

-- no streak's start, nor where it reaches the deck bottom, is over the plate: on one side of it, both are outside
local function assertStreaksClear(Kit: KitApi, Plan: PlanApi, f: Frames, out: { Carrier }, fall: Vector3)
	local PLATE = Plan.PLATE
	local bottomY = f.height(Plan.Z_DECK_BOT)
	local function outside(p: Vector3): { number }
		local x, y = BuildingFrame.toPlate(Kit.Building, p) -- plan x, y (the building frame)
		return { -x, x - PLATE, -y, y - PLATE }
	end
	for _, c in out do
		if c.kind == N.Kind.Streak then
			for _, p in corners(c.CFrame, c.Size) do
				local q = p + fall * ((p.Y - bottomY) / -fall.Y)
				local op, oq, clear = outside(p), outside(q), -math.huge
				for i = 1, 4 do
					clear = math.max(clear, math.min(op[i], oq[i]))
				end
				assert(clear >= -EPS, "DalbitSky: a rain streak falls over the plate above the deck bottom")
			end
		end
	end
end

-- Streak strips round the plate's edge, cut along the edge into pieces of at most St.run
local function streaks(Kit: KitApi, Plan: PlanApi, f: Frames, out: { Carrier })
	local St = Kit.Atmosphere.Rain.Streak
	local PLATE = Plan.PLATE
	local alongX, alongY = f.worldDir(1, 0, 0), f.worldDir(0, 1, 0)
	local lean = math.rad(St.lean)
	local fall = (f.down * math.cos(lean) + f.wind * math.sin(lean)).Unit
	local o = St.out
	local S: Edge = { n = { 0, -1 }, along = alongX, rise = 0, inset = 0 }
	local Nn: Edge = { n = { 0, 1 }, along = alongX, rise = 0, inset = 0 }
	local W: Edge = { n = { -1, 0 }, along = alongY, rise = 0, inset = 0 }
	local E: Edge = { n = { 1, 0 }, along = alongY, rise = 0, inset = 0 }
	local edges: { [string]: Edge } = { S = S, N = Nn, W = W, E = E }
	for name, e in edges do
		solveEdge(name, e, St, Plan, f, fall, lean)
	end
	-- plan rects {x0, y0, x1, y1}: the south and north strips take the corners; the west and east run between them
	type Strip = { e: Edge, x0: number, y0: number, x1: number, y1: number }
	local strips: { Strip } = {
		{ e = S, x0 = -o, y0 = -o, x1 = PLATE + o, y1 = -S.inset },
		{ e = Nn, x0 = -o, y0 = PLATE + Nn.inset, x1 = PLATE + o, y1 = PLATE + o },
		{ e = W, x0 = -o, y0 = -S.inset, x1 = -W.inset, y1 = PLATE + Nn.inset },
		{ e = E, x0 = PLATE + E.inset, y0 = -S.inset, x1 = PLATE + o, y1 = PLATE + Nn.inset },
	}
	for _, s in strips do
		local e = s.e
		local alongLong = e.along == alongX
		local a0, a1 = if alongLong then s.x0 else s.y0, if alongLong then s.x1 else s.y1
		local mid = if alongLong then (s.y0 + s.y1) / 2 else (s.x0 + s.x1) / 2
		local width = if alongLong then s.y1 - s.y0 else s.x1 - s.x0
		pieces(a0, a1, St.run, function(a: number, len: number)
			local z = Plan.Z_DECK_TOP + e.rise
			local pos = if alongLong then f.at(a, mid, z) else f.at(mid, a, z)
			table.insert(out, {
				kind = N.Kind.Streak,
				CFrame = frame(pos, fall, e.along),
				Size = Vector3.new(len, width, St.depth),
				Rate = St.rate * len * width,
			})
		end)
	end
	assertStreaksClear(Kit, Plan, f, out, fall)
end

-- A strip outside each open end of the portal, its box's top at the soffit, slanting in: a streak falling the
-- floor-to-soffit `height` travels Po.reach in, and lives that fall, so each ends on the floor or within the main
-- slab below it (asserted).
local function portals(Kit: KitApi, Plan: PlanApi, f: Frames, out: { Carrier })
	local Po, St = Kit.Atmosphere.Rain.Portal, Kit.Atmosphere.Rain.Streak
	local PLATE = Plan.PLATE
	local alongX = f.worldDir(1, 0, 0)
	local height = Plan.Z_SOFFIT - Plan.Z_MAIN
	local across = Po.speed * Po.reach / height -- studs/s in, so a streak falling `height` travels `reach` in
	local spanX = Plan.PORTAL_X1 - Plan.INT_X
	for _, e in { { 0, 1 }, { PLATE, -1 } } do
		local edge, inward = e[1], e[2]
		local dir = (f.down * Po.speed + f.worldDir(0, inward, 0) * across)
		local size = Vector3.new(spanX, Po.depth, St.depth)
		local up = rise(frame(Vector3.zero, dir.Unit, alongX), size)
		local pos = f.at((Plan.INT_X + Plan.PORTAL_X1) / 2, edge - inward * Po.depth / 2, Plan.Z_SOFFIT - up)
		local c: Carrier = {
			kind = N.Kind.Portal,
			CFrame = frame(pos, dir.Unit, alongX),
			Size = size,
			Rate = Po.rate * spanX * Po.depth,
			Speed = dir.Magnitude,
			Lifetime = height / Po.speed,
		}
		for _, p in corners(c.CFrame, c.Size) do
			local z = p.Y - f.height(0) - height -- plan z at the end of its life
			assert(
				z <= Plan.Z_MAIN + EPS and z >= Plan.Z_LOWER_CEIL,
				"DalbitSky: a portal streak ends above the floor or below the main slab"
			)
		end
		table.insert(out, c)
	end
end

function SkyCarriers.rain(Kit: KitApi, Plan: PlanApi): { Carrier }
	local f = frames(Kit)
	local out: { Carrier } = {}
	drops(Kit, Plan, f, out)
	streaks(Kit, Plan, f, out)
	portals(Kit, Plan, f, out)
	return out
end

return table.freeze(SkyCarriers)
