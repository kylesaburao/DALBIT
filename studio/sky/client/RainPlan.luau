--!strict
-- The rain's emitter plan (brief 66 answer 21.5; docs/builders/sky-rain.md "The plan", items 3 and 6): where the
-- client's rain puts its particle carriers (RainParts) round the camera, from the sky mask's heights alone, with no
-- raycasts. Pure Luau, no Roblox API: vectors are plain { X, Y, Z } tables and the mask is a function, so the offline
-- test (studio/sky/tests/rainplan.luau) drives it.
--   RainPlan.Kind                                  -- the boxes' kinds: Streak (rain falling) and Splash (drops off
--                                                  -- the surface it lands on)
--   RainPlan.plan(camera, heightMax, fall, cfg, cache?)    -- the boxes for a camera at `camera`, a { Box }, and how many
--                                                  -- the cfg.maxBoxes cap dropped (the client warns when above 0)
--   An optional caller-owned Cache keeps the uncapped geometry for a single wind cell.
--   Replace immutable cfg or heightMax on weather or mask generation changes. Boxes are read-only.
--   RainPlan.moved(lastCamera, camera, cfg)        -- true when there is no plan yet (lastCamera nil) or the camera
--                                                  -- has moved cfg.replan studs or more in any axis since it
-- The inputs:
--   heightMax(x0, z0, x1, z1)  -- the highest blocking surface over every mask cell touching the world rect from
--                              -- (x0, z0) to (x1, z1), nil when none (SkyMaskLive's live.maxIn); rain may exist only
--                              -- above it. Every rect the planner asks about holds all the ground it needs, so the
--                              -- answers are conservative whatever the mask's cell
--   fall                       -- the direction the particles fly, down and leaning with the wind: fall.Y below 0
--   cfg                        -- a Config (WeatherConfig.Street holds the client's)
-- The wind frame: the level axes downwind (fall's level part) and crosswind, the world's X and Z when fall is
-- vertical, with lean the fall's angle from the vertical. The plan's cells are squares on multiples of their side
-- along those axes. The rings round the camera's far cell (the cfg.far.cell square holding the camera): the near ring
-- is the far cells within ceil(near.radius / far.cell) of it, each cut into near.cell squares, with streaks and
-- splashes; the far ring is the far cells within ceil(far.radius / far.cell) of it outside the near ring, with streaks
-- only. far.cell is a whole multiple of near.cell (an error otherwise), so the rings tile with no gap or overlap.
-- Per cell (a particle landing on it from h studs above it was h * tan(lean) studs upwind):
--   landing L  -- heightMax over the cell and the ground its paths cross in their last cfg.step studs of drift, so a
--                 low step just upwind ends the cell's rain at the step's height
--   floor F    -- max(L, camera.Y - cfg.below); the cell lands on a surface when L is at or above that cutoff
--   top T      -- camera.Y + cfg.above, lowered until, for every height band its paths cross, heightMax over the
--                 ground the cell's paths cross in that band is no higher than the band's bottom. The band is the
--                 whole drop first and is halved only where a surface stands above it, down to cfg.step of drift.
--                 Then rounded down to a world multiple of cfg.topBand, so cells whose tops differ a little merge
-- A cell whose particles would fall no more than cfg.minDrop gets no box. Cells next to each other along the crosswind
-- axis with the same T, F and landing merge into one streak run, so a run's long side is level; near cells with a
-- streak that land on a surface merge into splash runs on their landing height alone, whatever their T. Past
-- cfg.maxBoxes boxes (streaks and splashes together), the far ring's streaks go first, then the splashes, then the near
-- ring's streaks, each farthest from the camera (to the box's centre) first, a tie dropping the later box in plan
-- order; the rest keep their order.
-- A Box, per run. Its carrier is CFrame.fromMatrix(center, right, up) with Size (size.X, size.Y, size.Z): size.X along
-- `right`, size.Y along `up` and size.Z, 0, along its look vector, which is right x up negated:
--   Streak  -- a carrier square to the fall (its look vector `fall`): `right` the crosswind axis, `up` the axis square
--           -- to it and the fall, rising downwind. Particles spawn over the rectangle, its high (downwind) edge at T,
--           -- and fly along `fall` at cfg.speed for `lifetime`; the rectangle is cell * cos(lean) wide along `up`, so
--           -- its paths cross F exactly over the run. No particle ends below F: the low edge's end at F, the high
--           -- edge's cell * sin(lean) * cos(lean) above it (under cell * tan(lean): 0.7 studs at a 4-stud cell and a
--           -- 10 degree lean). `rate` is the run's area times the ring's rate, before the level, storm and settings
--           -- factors the client applies
--   Splash  -- per splash run: a level carrier facing up (`right` downwind, `up` crosswind) over the run's footprint
--           -- at L + cfg.splashLift, rate its area times cfg.splashRate, lifetime
--           -- the longest splash's (cfg.splashLife.max)
-- ModuleScript at ReplicatedStorage.DalbitSky.RainPlan. Mirror of studio/sky/client/RainPlan.luau in the project
-- folder.
local RainPlan = {}

local MODULE = "RainPlan"

export type Vec3 = { X: number, Y: number, Z: number }
export type Range = { min: number, max: number }
export type Ring = { cell: number, radius: number, rate: number }
export type Config = {
	near: Ring,
	far: Ring,
	above: number,
	below: number,
	minDrop: number,
	step: number,
	topBand: number,
	maxBoxes: number,
	replan: number,
	speed: number,
	splashRate: number,
	splashLift: number,
	splashLife: Range,
}
export type HeightMax = (x0: number, z0: number, x1: number, z1: number) -> number?
export type Kind = "Streak" | "Splash"
export type Box = { kind: Kind, center: Vec3, right: Vec3, up: Vec3, size: Vec3, rate: number, lifetime: number }

RainPlan.Kind = table.freeze({
	Streak = "Streak" :: Kind,
	Splash = "Splash" :: Kind,
})
local KIND = RainPlan.Kind

-- the order the cap drops boxes in, first to last
local DROP = table.freeze({ Far = 1, Splash = 2, Near = 3 })

-- what every cell of one plan shares: the wind frame (dx, dz the downwind unit; crosswind is (-dz, dx)), the lean's
-- sine, cosine and tangent, and the boxes made so far
type Ctx = {
	camera: Vec3,
	heightMax: HeightMax,
	cfg: Config,
	dx: number,
	dz: number,
	sin: number,
	cos: number,
	tan: number,
	out: { Box },
	drop: { number }, -- per box in out, its place in the cap's order (DROP)
}

-- heightMax over the world bounding rect of the wind-frame rect u0..u1 downwind, v0..v1 crosswind, nil as -infinity
local function highest(ctx: Ctx, u0: number, u1: number, v0: number, v1: number): number
	local uc, vc, hu, hv = (u0 + u1) / 2, (v0 + v1) / 2, (u1 - u0) / 2, (v1 - v0) / 2
	local dx, dz = ctx.dx, ctx.dz
	local x, z = uc * dx - vc * dz, uc * dz + vc * dx
	local ex, ez = hu * math.abs(dx) + hv * math.abs(dz), hu * math.abs(dz) + hv * math.abs(dx)
	local h = ctx.heightMax(x - ex, z - ez, x + ex, z + ez)
	return if h ~= nil then h else -math.huge
end

-- a plan cell: its low corner (u0, v0) in the wind frame, its side and its floor
type Cell = { u0: number, v0: number, c: number, floor: number }

-- the highest surface under the cell's paths while they are from `lo` to `hi` studs above F
local function under(ctx: Ctx, cell: Cell, lo: number, hi: number): number
	return highest(ctx, cell.u0 - hi * ctx.tan, cell.u0 + cell.c - lo * ctx.tan, cell.v0, cell.v0 + cell.c)
end

-- the highest top in ya..yb (studs above F) with every band below it clear, given that everything under ya is
local function clearTo(ctx: Ctx, cell: Cell, ya: number, yb: number): number
	if under(ctx, cell, ya, yb) <= cell.floor + ya then
		return yb
	elseif (yb - ya) * ctx.tan <= ctx.cfg.step then
		return ya
	end
	local mid = (ya + yb) / 2
	local low = clearTo(ctx, cell, ya, mid)
	if low < mid then
		return low
	end
	return clearTo(ctx, cell, mid, yb)
end

-- the cell at (u0, v0), c square: its top T and floor F, and whether it lands on a surface, or nil with no box
local function cellAt(ctx: Ctx, u0: number, v0: number, c: number): (number?, number, boolean)
	local cfg, cam = ctx.cfg, ctx.camera
	local reach = if ctx.tan > 0 then cfg.step else 0 -- the last path step's drift
	local l = highest(ctx, u0 - reach, u0 + c, v0, v0 + c)
	local cut = cam.Y - cfg.below
	local cell: Cell = { u0 = u0, v0 = v0, c = c, floor = math.max(l, cut) }
	local rise = c * ctx.cos * ctx.sin -- the spawn rectangle's rise from its low edge to its high one
	local most = cam.Y + cfg.above - cell.floor
	if most - rise <= cfg.minDrop then
		return nil, cell.floor, false
	end
	local band = cfg.topBand
	local top = math.floor((cell.floor + clearTo(ctx, cell, 0, most)) / band) * band
	if top - rise - cell.floor <= cfg.minDrop then
		return nil, cell.floor, false
	end
	return top, cell.floor, l >= cut
end

-- the world point at u downwind, v crosswind and height y
local function world(ctx: Ctx, u: number, v: number, y: number): Vec3
	return { X = u * ctx.dx - v * ctx.dz, Y = y, Z = u * ctx.dz + v * ctx.dx }
end

-- a run of cells along the crosswind axis in one downwind row, from cell index `from` to `to`
type Run = { from: number, to: number, top: number, floor: number, landed: boolean }
-- a run of landed cells along the crosswind axis with one landing height
type SplashRun = { from: number, to: number, floor: number }

-- the crosswind unit, (-dz, dx)
local function crosswind(ctx: Ctx): Vec3
	return { X = -ctx.dz, Y = 0, Z = ctx.dx }
end

local function emitStreak(ctx: Ctx, ring: Ring, run: Run, iu: number)
	local cfg, c = ctx.cfg, ring.cell
	local v0, v1 = run.from * c, (run.to + 1) * c
	local len, uc, vc = v1 - v0, (iu + 0.5) * c, (v0 + v1) / 2
	local w = c * ctx.cos
	local y = run.top - w / 2 * ctx.sin -- the spawn rectangle's centre height
	table.insert(ctx.out, {
		kind = KIND.Streak,
		center = world(ctx, uc - (y - run.floor) * ctx.tan, vc, y),
		right = crosswind(ctx),
		up = { X = ctx.dx * ctx.cos, Y = ctx.sin, Z = ctx.dz * ctx.cos },
		size = { X = len, Y = w, Z = 0 },
		rate = len * c * ring.rate,
		lifetime = (run.top - w * ctx.sin - run.floor) / ctx.cos / cfg.speed,
	})
	table.insert(ctx.drop, if ring == cfg.far then DROP.Far else DROP.Near)
end

local function emitSplash(ctx: Ctx, ring: Ring, run: SplashRun, iu: number)
	local cfg, c = ctx.cfg, ring.cell
	local v0, v1 = run.from * c, (run.to + 1) * c
	table.insert(ctx.out, {
		kind = KIND.Splash,
		center = world(ctx, (iu + 0.5) * c, (v0 + v1) / 2, run.floor + cfg.splashLift),
		right = { X = ctx.dx, Y = 0, Z = ctx.dz },
		up = crosswind(ctx),
		size = { X = c, Y = v1 - v0, Z = 0 },
		rate = (v1 - v0) * c * cfg.splashRate,
		lifetime = cfg.splashLife.max,
	})
	table.insert(ctx.drop, DROP.Splash)
end

-- a square of cell indices, inclusive, in cells of one ring's size: u downwind, v crosswind
type Span = { u0: number, u1: number, v0: number, v1: number }

local function inSpan(s: Span, iu: number, iv: number): boolean
	return iu >= s.u0 and iu <= s.u1 and iv >= s.v0 and iv <= s.v1
end

-- the far cells within k of far cell (fu, fv), in cells `per` to a far cell
local function spanOf(fu: number, fv: number, k: number, per: number): Span
	return { u0 = (fu - k) * per, u1 = (fu + k + 1) * per - 1, v0 = (fv - k) * per, v1 = (fv + k + 1) * per - 1 }
end

-- the streak run `run` carried on by cell iv (top nil: no box), emitting the run it ends
local function nextRun(
	ctx: Ctx,
	ring: Ring,
	iu: number,
	run: Run?,
	iv: number,
	top: number?,
	floor: number,
	landed: boolean
): Run?
	if run ~= nil and (top ~= run.top or floor ~= run.floor or landed ~= run.landed) then
		emitStreak(ctx, ring, run, iu)
		run = nil
	end
	if run ~= nil then
		run.to = iv
	elseif top ~= nil then
		run = { from = iv, to = iv, top = top, floor = floor, landed = landed }
	end
	return run
end

-- the splash run `wet` carried on by cell iv (floor nil: no splash there), emitting the run it ends
local function nextSplash(ctx: Ctx, ring: Ring, iu: number, wet: SplashRun?, iv: number, floor: number?): SplashRun?
	if wet ~= nil and floor ~= wet.floor then
		emitSplash(ctx, ring, wet, iu)
		wet = nil
	end
	if wet ~= nil then
		wet.to = iv
	elseif floor ~= nil then
		wet = { from = iv, to = iv, floor = floor }
	end
	return wet
end

-- a ring's cells (of ring.cell) over `area`, skipping those in `hole`, row by downwind row, runs along the crosswind
local function ringBoxes(ctx: Ctx, ring: Ring, splashes: boolean, area: Span, hole: Span?)
	local c = ring.cell
	for iu = area.u0, area.u1 do
		local run: Run? = nil
		local wet: SplashRun? = nil
		for iv = area.v0, area.v1 do
			local top: number?, floor, landed = nil, 0, false
			if hole == nil or not inSpan(hole, iu, iv) then
				top, floor, landed = cellAt(ctx, iu * c, iv * c, c)
			end
			run = nextRun(ctx, ring, iu, run, iv, top, floor, landed)
			if splashes then
				wet = nextSplash(ctx, ring, iu, wet, iv, if top ~= nil and landed then floor else nil)
			end
		end
		if run ~= nil then
			emitStreak(ctx, ring, run, iu)
		end
		if wet ~= nil then
			emitSplash(ctx, ring, wet, iu)
		end
	end
end

local function check(fall: Vec3, cfg: Config)
	if not (fall.Y < 0) then
		error(MODULE .. ": fall must point down (fall.Y below 0)", 3)
	end
	local per = cfg.far.cell / cfg.near.cell
	if not (per >= 1 and per == math.round(per)) then
		error(MODULE .. ": far.cell must be a whole multiple of near.cell", 3)
	elseif not (cfg.step > 0 and cfg.topBand > 0) then
		error(MODULE .. ": step and topBand must be above 0", 3)
	elseif not (cfg.maxBoxes >= 0) then
		error(MODULE .. ": maxBoxes must be 0 or more", 3)
	end
end

-- the boxes past cfg.maxBoxes dropped (by DROP, then farthest from the camera, then later in plan order), and how many
local function capped(ctx: Ctx): ({ Box }, number)
	local out, cap = ctx.out, ctx.cfg.maxBoxes
	local extra = #out - cap
	if extra <= 0 then
		return out, 0
	end
	local cam = ctx.camera
	local away: { number } = {}
	local order: { number } = {}
	for i, b in out do
		local c = b.center
		away[i] = (c.X - cam.X) ^ 2 + (c.Y - cam.Y) ^ 2 + (c.Z - cam.Z) ^ 2
		order[i] = i
	end
	table.sort(order, function(a: number, b: number): boolean
		if ctx.drop[a] ~= ctx.drop[b] then
			return ctx.drop[a] < ctx.drop[b]
		elseif away[a] ~= away[b] then
			return away[a] > away[b]
		end
		return a > b
	end)
	local dropped: { [number]: boolean } = {}
	for k = 1, extra do
		dropped[order[k]] = true
	end
	local kept: { Box } = {}
	for i, b in out do
		if dropped[i] == nil then
			table.insert(kept, b)
		end
	end
	return kept, extra
end

export type Cache = {
	last: {
		u: number,
		v: number,
		y: number,
		dx: number,
		dz: number,
		lean: number,
		read: HeightMax,
		cfg: Config,
		out: { Box },
		drop: { number },
	}?,
}
function RainPlan.plan(camera: Vec3, heightMax: HeightMax, fall: Vec3, cfg: Config, cache: Cache?): ({ Box }, number)
	check(fall, cfg)
	local n = math.sqrt(fall.X * fall.X + fall.Y * fall.Y + fall.Z * fall.Z)
	local level = math.sqrt(fall.X * fall.X + fall.Z * fall.Z) / n -- the lean's sine
	local down = -fall.Y / n -- its cosine
	local ctx: Ctx = {
		camera = camera,
		heightMax = heightMax,
		cfg = cfg,
		dx = if level > 0 then fall.X / n / level else 1,
		dz = if level > 0 then fall.Z / n / level else 0,
		sin = level,
		cos = down,
		tan = level / down,
		out = {},
		drop = {},
	}
	local fc = cfg.far.cell
	local cu, cv = camera.X * ctx.dx + camera.Z * ctx.dz, -camera.X * ctx.dz + camera.Z * ctx.dx
	local fu, fv = math.floor(cu / fc), math.floor(cv / fc)
	local last = if cache ~= nil then cache.last else nil
	if
		last ~= nil
		and last.read == heightMax
		and last.cfg == cfg
		and last.u == fu
		and last.v == fv
		and last.y == camera.Y
		and last.dx == ctx.dx
		and last.dz == ctx.dz
		and last.lean == ctx.tan
	then
		ctx.out, ctx.drop = last.out, last.drop
		return capped(ctx)
	end
	local kn, kf = math.ceil(cfg.near.radius / fc), math.ceil(cfg.far.radius / fc)
	ringBoxes(ctx, cfg.near, true, spanOf(fu, fv, kn, math.round(fc / cfg.near.cell)))
	ringBoxes(ctx, cfg.far, false, spanOf(fu, fv, kf, 1), spanOf(fu, fv, kn, 1))
	if cache ~= nil then
		cache.last = {
			u = fu,
			v = fv,
			y = camera.Y,
			dx = ctx.dx,
			dz = ctx.dz,
			lean = ctx.tan,
			read = heightMax,
			cfg = cfg,
			out = ctx.out,
			drop = ctx.drop,
		}
	end
	return capped(ctx)
end

function RainPlan.moved(lastCamera: Vec3?, camera: Vec3, cfg: Config): boolean
	if lastCamera == nil then
		return true
	end
	local r = cfg.replan
	return math.abs(camera.X - lastCamera.X) >= r
		or math.abs(camera.Y - lastCamera.Y) >= r
		or math.abs(camera.Z - lastCamera.Z) >= r
end

return table.freeze(RainPlan)
