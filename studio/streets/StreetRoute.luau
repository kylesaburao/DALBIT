-- The pedestrians' routes and their walk along them (phase 5o, the ground pedestrians). Pure Luau over DistrictPlan
-- (studio/context/district_plan.py, read as it is; nothing copied into Kit), so the offline tests drive it.
--
-- A route is DistrictPlan.WALK's closed loop of plan points { x, y, level }, walked from each point to the next and
-- from the last back to the first. A leg's ends are plan points { x, y, z } with z the level's height (LEVELS). A leg
-- is a crossing when both its ends are on the street level (cfg.CrossLevel) and its middle lies on a roadway (a STREETS
-- rect) inside a signalised node's crosswalk, the plan's own test (district_plan.py's pedestrian check); its length is
-- what the walker walks.
--
-- A walker is { route, leg, s }: its route's index, the leg it is on and the studs walked along it. Without a body it
-- moves by advance: at the start of a crossing it waits for the walk (StreetSignal.waitFor), otherwise it walks at
-- speed. With a body the runtime walks it leg by leg and sets leg and s as it goes, so either way it carries on from
-- where it is.
--
--   StreetRoute.build(plan, cfg)        -- { Route }: Route = { name, legs = { Leg }, length }; Leg = { a, b, len,
--                                       -- crossing }
--   StreetRoute.spread(route, n, index) -- n walkers on route index, evenly spaced along it
--   StreetRoute.advance(route, w, t, dt, signals, cfg, speed) -- w moved on dt seconds from time t
--   StreetRoute.at(route, w)            -- w's plan point { x, y, z }
--   StreetRoute.stops(leg, s, step)     -- the distances along leg past s to walk to in turn: every step studs, then
--                                       -- its end
--   StreetRoute.kept(pieces, w, k, find) -- find()'s value for piece k (stops from the leg's start) of w's route and
--                                       -- leg: found on the first call, kept after (nil included)
--   StreetRoute.forget(pieces, w, k)    -- drop that piece's kept value, so the next call finds it again
--   StreetRoute.world(plan, p)          -- a plan point's world x, y, z (world Y = GROUND_Z + z, Z = -y)
--   StreetRoute.exit(plan, cfg)         -- the way out of the street lift hall: door (the plan point { x, y, z } on the
--                                       -- hall's front between its doors, PLAZAS.lobby_hall and lobby_doors) and
--                                       -- route (the index of the route whose first point is nearest it)
--
-- cfg: CrossLevel (the level crossings are on), WalkPhase (the signal phase walkers cross in).
-- Mirror of studio/streets/StreetRoute.luau in the project folder.
local StreetSignal = require(if script then script.Parent.StreetSignal else "./StreetSignal")

local StreetRoute = {}

export type Leg = { a: { number }, b: { number }, len: number, crossing: boolean }
export type Route = { name: string, legs: { Leg }, length: number }
export type Walker = { route: number, leg: number, s: number }

local function inside(r: { number }, x: number, y: number): boolean
	-- the plan's own tolerance (district_plan.py's contains)
	local eps = 1e-6
	return r[1] - eps <= x and x <= r[3] + eps and r[2] - eps <= y and y <= r[4] + eps
end

local function isCrossing(plan, a, b, cfg): boolean
	if a[3] ~= cfg.CrossLevel or b[3] ~= cfg.CrossLevel then
		return false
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
		return false
	end
	for _, node in plan.NODES do
		if node.signal then
			for _, cw in node.crosswalks do
				if inside(cw.rect, mx, my) then
					return true
				end
			end
		end
	end
	return false
end

function StreetRoute.build(plan, cfg): { Route }
	local out = {}
	for _, r in plan.WALK.routes do
		local pts, legs, length = r.pts, {}, 0
		for i, a in pts do
			local b = pts[i % #pts + 1]
			local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
			if len > 0 then
				table.insert(legs, {
					a = { a[1], a[2], plan.LEVELS[a[3]] },
					b = { b[1], b[2], plan.LEVELS[b[3]] },
					len = len,
					crossing = isCrossing(plan, a, b, cfg),
				})
				length += len
			end
		end
		table.insert(out, { name = r.name, legs = legs, length = length })
	end
	return out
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
	local out = {}
	for k = 1, n do
		out[k] = located(route, index, (k - 1) / n * route.length)
	end
	return out
end

function StreetRoute.advance(route: Route, w: Walker, t: number, dt: number, signals, cfg, speed: number)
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
	return { leg.a[1] + (leg.b[1] - leg.a[1]) * f, leg.a[2] + (leg.b[2] - leg.a[2]) * f,
		leg.a[3] + (leg.b[3] - leg.a[3]) * f }
end

function StreetRoute.stops(leg: Leg, s: number, step: number): { number }
	local out = {}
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
local function pieceRow(pieces, w: Walker)
	local legs = pieces[w.route]
	if not legs then
		legs = {}
		pieces[w.route] = legs
	end
	local row = legs[w.leg]
	if not row then
		row = {}
		legs[w.leg] = row
	end
	return row
end

function StreetRoute.kept(pieces, w: Walker, k: number, find: () -> any): any
	local row = pieceRow(pieces, w)
	local v = row[k]
	if v == nil then
		v = find()
		row[k] = if v == nil then NONE else v
		return v
	end
	return if v == NONE then nil else v
end

function StreetRoute.forget(pieces, w: Walker, k: number)
	pieceRow(pieces, w)[k] = nil
end

function StreetRoute.exit(plan, cfg): ({ number }, number)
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

function StreetRoute.world(plan, p: { number }): (number, number, number)
	return p[1], plan.GROUND_Z + p[3], -p[2]
end

return StreetRoute
