--!strict
-- The pedestrians' routes and their walk along them (phase 5o, the ground pedestrians). Pure Luau over DistrictPlan
-- (studio/context/district_plan.py, read as it is; nothing copied into Kit), so the offline tests drive it.
--
-- A route is DistrictPlan.WALK's closed loop of plan points { x, y, level }, walked from each point to the next and
-- from the last back to the first. A leg's ends are plan points { x, y, z } with z the level's height (LEVELS). A leg
-- is a crossing when both its ends are on the street level (cfg.CrossLevel) and its middle lies on a roadway (a STREETS
-- rect) inside a signalised node's crosswalk, the plan's own test (district_plan.py's pedestrian check); its length is
-- what the walker walks; the crosswalk's rect is kept on the leg. A leg's free width is the plan's (WALK.routes[].free,
-- district_plan.py's walk_free: the least room across the leg, square to it, between its solids or its floor's edges;
-- 0 between levels).
--
-- A leg is direct when its free width holds the path agent and a body's room on each side of it (2 x (AgentRadius +
-- StandRoom), Kit.Npc's): a body on it can walk a piece straight (NpcWalk.walkTo's direct) when the navmesh gives no
-- path, with room to pass a body standing beside its way, since a straight walk does not path round one.
--
-- At a crossing each body waiting or crossing holds a lane of its own: an offset across the crossing (to the right of
-- its way across), step apart and centred on its crosswalk, from the rightmost in, so bodies at one curb stand side by
-- side rather than on one point, and walkers crossing from the two curbs keep to their own right-hand halves. Every
-- lane keeps margin inside the crosswalk's two edges: the plan stands a bollard on each edge at both curbs, so the
-- margin is the path agent's radius plus a bollard's (Streets: Kit.Npc.AgentRadius + GROUND.D.bollard.r), and a lane's
-- curb spot is a point a path can reach. A body that gives up on a piece in a lane is set onto the piece's end on the
-- leg's centre line and walks the rest of that crossing there (giveUp: lane index CENTRE, offset 0), so one bad spot
-- costs one reset, not one per piece.
--
-- A walker is { route, leg, s }: its route's index, the leg it is on and the studs walked along it. Without a body it
-- moves by advance: at the start of a crossing it waits for the walk (StreetSignal.waitFor), otherwise it walks at
-- speed. With a body the runtime walks it leg by leg and sets leg and s as it goes, so either way it carries on from
-- where it is.
--
--   StreetRoute.build(plan, cfg)        -- { Route }: Route = { name, legs = { Leg }, length }; Leg = { a, b, len,
--                                       -- crossing, crosswalk (its rect { x0, y0, x1, y1 }, a crossing's only), free }
--   StreetRoute.direct(leg, cfg)        -- whether leg is direct (above; cfg: AgentRadius, StandRoom)
--   StreetRoute.lanes(leg, step, margin) -- a crossing's lane offsets (studs to the right of a to b), rightmost first,
--                                       -- step apart, centred on the crosswalk, each at least margin inside both its
--                                       -- edges; { 0 } when none fits
--   StreetRoute.giveUp(route, w, d, key) -- a body that gave up on the piece of w's leg ending d along it: the plan
--                                       -- point it is set onto (that end on the leg's centre line) and, when the
--                                       -- piece was in a lane of the crossing keyed key, the lane it takes instead:
--                                       -- { key, i = CENTRE, off = 0 } (nil without key: its lane is unchanged)
--   StreetRoute.shift(leg, p, off)      -- plan point p moved off studs to the right of leg's way (a to b)
--   StreetRoute.lane(free, n)           -- the first of n lanes free(i) says is free, else 1 (the rightmost, shared
--                                       -- when every lane is held)
--   StreetRoute.spread(route, n, index) -- n walkers on route index, evenly spaced along it
--   StreetRoute.advance(route, w, t, dt, signals, cfg, speed) -- w moved on dt seconds from time t
--   StreetRoute.at(route, w)            -- w's plan point { x, y, z }
--   StreetRoute.stops(leg, s, step)     -- the distances along leg past s to walk to in turn: every step studs, then
--                                       -- its end
--   StreetRoute.kept(pieces, w, k, find) -- find()'s value for piece key k (a piece's place in the leg's stops, or that
--                                       -- with its lane) of w's route and leg: found on the first call, kept after
--                                       -- (nil included)
--   StreetRoute.forget(pieces, w, k)    -- drop that piece's kept value, so the next call finds it again
--   StreetRoute.world(plan, p)          -- a plan point's world x, y, z (world Y = GROUND_Z + z, Z = -y)
--   StreetRoute.exit(plan, cfg)         -- the way out of the street lift hall: door (the plan point { x, y, z } on the
--                                       -- hall's front between its doors, PLAZAS.lobby_hall and lobby_doors) and
--                                       -- route (the index of the route whose first point is nearest it)
--   StreetRoute.hallRelease(street, siteFrame, frames, at) -- where the house's leaving guests are released instead,
--                                       -- when the street floor's lift hall stands off the site: street, the street
--                                       -- floor's landing data (Kit.Lifts.Floors' frame, a frames name, and level; nil
--                                       -- where Kit has no street floor), siteFrame the site's frame name (Kit.FRAME.Site)
--                                       -- and at the plate point (Kit.Streets.HallRelease): { frame, x, y, z } on the
--                                       -- hall's frame at its finished floor's level; nil on the site (StreetRoute.exit)
--
-- cfg: CrossLevel (the level crossings are on), WalkPhase (the signal phase walkers cross in).
-- Mirror of studio/streets/StreetRoute.luau in the project folder.
local StreetSignal = require("./StreetSignal")

local StreetRoute = {}

-- a plan rect { x0, y0, x1, y1 }
export type Rect = { number }
-- a route's plan point as DistrictPlan.WALK writes it: { x, y, level } (level a LEVELS key)
export type PlanPoint = { any }
-- the slice of DistrictPlan these functions read (studio/context/district_plan.py writes the whole)
export type Plan = {
	GROUND_Z: number,
	LEVELS: { [string]: number },
	STREETS: { { rect: Rect } },
	NODES: { { signal: boolean?, crosswalks: { { rect: Rect } }? } },
	PLAZAS: { [string]: { number } },
	WALK: { routes: { { name: string, pts: { PlanPoint }, free: { number } } } },
}
-- the street's values these functions read (Kit.Streets' CrossLevel and WalkPhase, Kit.Npc's AgentRadius and
-- StandRoom; each function names the ones it reads)
export type Cfg = { CrossLevel: string, WalkPhase: string, [string]: any }
export type DirectCfg = { AgentRadius: number, StandRoom: number, [string]: any }
-- the signal schedule advance passes to StreetSignal.waitFor
type Signals = StreetSignal.Signals
-- a body's lane at a crossing: the crossing's key, the lane's index and its offset (studs to the right)
export type Lane = { key: string, i: number, off: number }

export type Leg = {
	a: { number },
	b: { number },
	len: number,
	crossing: boolean,
	crosswalk: { number }?,
	free: number,
}
export type Route = { name: string, legs: { Leg }, length: number }
export type Walker = { route: number, leg: number, s: number }
-- a frame a lift floor stands on (BuildingFrame.Frame's record, studio/build/BuildingFrame.luau), a floor's landing data
-- (Kit.Lifts.Floors' frame name and level) and the release point on it (hallRelease)
export type Frame = { plateX: number, plateY: number, siteX: number, siteY: number, yaw: number, y0: number }
export type FloorData = { frame: string, level: number }
export type Release = { frame: Frame, x: number, y: number, z: number }

local function inside(r: { number }, x: number, y: number): boolean
	-- the plan's own tolerance (district_plan.py's contains)
	local eps = 1e-6
	return r[1] - eps <= x and x <= r[3] + eps and r[2] - eps <= y and y <= r[4] + eps
end

-- the crosswalk rect a leg crosses on, or nil when it is no crossing
local function crosswalkOf(plan: Plan, a: PlanPoint, b: PlanPoint, cfg: Cfg): Rect?
	if a[3] ~= cfg.CrossLevel or b[3] ~= cfg.CrossLevel then
		return nil
	end
	local mx, my = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
	local onRoad = false
	for _, st in plan.STREETS do
		if inside(st.rect, mx, my) then
			onRoad = true
			break
		end
	end
	if not onRoad then
		return nil
	end
	for _, node in plan.NODES do
		if node.signal == true and node.crosswalks ~= nil then
			for _, cw in node.crosswalks do
				if inside(cw.rect, mx, my) then
					return cw.rect
				end
			end
		end
	end
	return nil
end

function StreetRoute.build(plan: Plan, cfg: Cfg): { Route }
	local out: { Route } = {}
	for _, r in plan.WALK.routes do
		local pts, legs, length = r.pts, {} :: { Leg }, 0
		for i, a in pts do
			local b = pts[i % #pts + 1]
			local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
			if len > 0 then
				local crosswalk = crosswalkOf(plan, a, b, cfg)
				table.insert(legs, {
					a = { a[1], a[2], plan.LEVELS[a[3]] },
					b = { b[1], b[2], plan.LEVELS[b[3]] },
					len = len,
					crossing = crosswalk ~= nil,
					crosswalk = crosswalk,
					free = r.free[i],
				})
				length += len
			end
		end
		table.insert(out, { name = r.name, legs = legs, length = length })
	end
	return out
end

function StreetRoute.direct(leg: Leg, cfg: DirectCfg): boolean
	return leg.free >= 2 * (cfg.AgentRadius + cfg.StandRoom)
end

-- the walker d studs along route from its start
local function located(route: Route, index: number, d: number): Walker
	d %= route.length
	for k, leg in route.legs do
		if d < leg.len then
			return { route = index, leg = k, s = d }
		end
		d -= leg.len
	end
	return { route = index, leg = 1, s = 0 }
end

function StreetRoute.spread(route: Route, n: number, index: number): { Walker }
	local out: { Walker } = {}
	for k = 1, n do
		out[k] = located(route, index, (k - 1) / n * route.length)
	end
	return out
end

function StreetRoute.advance(route: Route, w: Walker, t: number, dt: number, signals: Signals, cfg: Cfg, speed: number)
	while dt > 0 do
		local leg = route.legs[w.leg]
		if w.s <= 0 and leg.crossing then
			local wait = StreetSignal.waitFor(signals, cfg.WalkPhase, t, leg.len, speed)
			if wait > 0 then
				local d = math.min(wait, dt)
				t += d
				dt -= d
				if dt <= 0 then
					return
				end
				continue
			end
		end
		local step = math.min(leg.len - w.s, dt * speed)
		w.s += step
		t += step / speed
		dt -= step / speed
		if w.s >= leg.len then
			w.leg = w.leg % #route.legs + 1
			w.s = 0
		end
	end
end

function StreetRoute.at(route: Route, w: Walker): { number }
	local leg = route.legs[w.leg]
	local f = w.s / leg.len
	return {
		leg.a[1] + (leg.b[1] - leg.a[1]) * f,
		leg.a[2] + (leg.b[2] - leg.a[2]) * f,
		leg.a[3] + (leg.b[3] - leg.a[3]) * f,
	}
end

-- the unit vector to the right of leg's way, in plan x and y
local function rightOf(leg: Leg): (number, number)
	local dx, dy = (leg.b[1] - leg.a[1]) / leg.len, (leg.b[2] - leg.a[2]) / leg.len
	return dy, -dx
end

function StreetRoute.lanes(leg: Leg, step: number, margin: number): { number }
	local r = leg.crosswalk
	if r == nil then
		return { 0 }
	end
	local rx, ry = rightOf(leg)
	local lo, hi = math.huge, -math.huge
	for _, c in { { r[1], r[2] }, { r[1], r[4] }, { r[3], r[2] }, { r[3], r[4] } } do
		local v = (c[1] - leg.a[1]) * rx + (c[2] - leg.a[2]) * ry
		lo, hi = math.min(lo, v), math.max(hi, v)
	end
	local room = hi - lo - 2 * margin
	if room < 0 then
		return { 0 }
	end
	local n = math.floor(room / step + 1e-9) + 1
	local first = (lo + hi) / 2 + (n - 1) * step / 2
	local out: { number } = {}
	for k = 1, n do
		out[k] = first - (k - 1) * step
	end
	return out
end

function StreetRoute.shift(leg: Leg, p: { number }, off: number): { number }
	local rx, ry = rightOf(leg)
	return { p[1] + rx * off, p[2] + ry * off, p[3] }
end

function StreetRoute.lane(free: (number) -> boolean, n: number): number
	for i = 1, n do
		if free(i) then
			return i
		end
	end
	return 1
end

-- the lane index of a body set back on a crossing's centre line (giveUp): held by no other body, offset 0
StreetRoute.CENTRE = 0

function StreetRoute.giveUp(route: Route, w: Walker, d: number, key: string?): ({ number }, Lane?)
	local at = StreetRoute.at(route, { route = w.route, leg = w.leg, s = d })
	return at, if key ~= nil then { key = key, i = StreetRoute.CENTRE, off = 0 } else nil
end

function StreetRoute.stops(leg: Leg, s: number, step: number): { number }
	local out: { number } = {}
	local d = s + step
	while d < leg.len do
		table.insert(out, d)
		d += step
	end
	table.insert(out, leg.len)
	return out
end

-- the stand-in for a kept nil
local NONE = false

-- pieces: route -> leg -> piece -> value (NONE for nil)
export type Pieces = { [number]: { [number]: { [any]: any } } }

local function pieceRow(pieces: Pieces, w: Walker): { [any]: any }
	local legs = pieces[w.route]
	if legs == nil then
		legs = {}
		pieces[w.route] = legs
	end
	local row = legs[w.leg]
	if row == nil then
		row = {}
		legs[w.leg] = row
	end
	return row
end

function StreetRoute.kept(pieces: Pieces, w: Walker, k: any, find: () -> any): any
	local row = pieceRow(pieces, w)
	local v = row[k]
	if v == nil then
		v = find()
		row[k] = if v == nil then NONE else v
		return v
	end
	return if v == NONE then nil else v
end

function StreetRoute.forget(pieces: Pieces, w: Walker, k: any)
	pieceRow(pieces, w)[k] = nil
end

function StreetRoute.exit(plan: Plan, cfg: Cfg): ({ number }, number)
	local hall, doors = plan.PLAZAS.lobby_hall, plan.PLAZAS.lobby_doors
	-- the hall's front is its south side (its lowest y), facing the stone plaza
	local door = { (doors[1] + doors[2]) / 2, hall[2], plan.LEVELS[cfg.CrossLevel] }
	local best, bestD = 1, math.huge
	for i, r in plan.WALK.routes do
		local p = r.pts[1]
		local d = math.sqrt((p[1] - door[1]) ^ 2 + (p[2] - door[2]) ^ 2)
		if d < bestD then
			best, bestD = i, d
		end
	end
	return door, best
end

function StreetRoute.hallRelease(
	street: FloorData?,
	siteFrame: string,
	frames: { [string]: Frame },
	at: { x: number, y: number }
): Release?
	if street == nil or street.frame == siteFrame then
		return nil
	end
	local frame = frames[street.frame]
	assert(frame ~= nil, "StreetRoute: the street floor names no frame: " .. tostring(street.frame))
	return { frame = frame, x = at.x, y = at.y, z = street.level }
end

function StreetRoute.world(plan: Plan, p: { number }): (number, number, number)
	return p[1], plan.GROUND_Z + p[3], -p[2]
end

return StreetRoute
