-- The tray server's way to the Sky Garden's jeongja (phase 6b2, decision 27; brief 23 item 4): from the service lift's
-- 181 door to the tea table, as SkyGardenPlan.JEONGJA_ROUTE gives it (skygarden_plan.py's check 6 keeps it sound).
-- Pure Luau: no Roblox services; the runtime maps plan points to the world (Kit.world, the plan z SkyGardenPlan.Z plus
-- a point's level) and walks or glides each leg.
--   JeongjaRoute.route(plan)                 -- the points { name, x, y, level, walk, face } of plan.JEONGJA_ROUTE, in
--                                            -- order from the service door: walk is how the leg TO the point goes, true
--                                            -- on the navmesh (NpcWalk: the pad, the deck, the garden walk, the pool
--                                            -- landing), false scripted point to point (each stepping stone's centre,
--                                            -- the plinth, the maru's entry, sidestepping, and the stand at the tea
--                                            -- table's north-west corner, clear of the cushions); face is the plan
--                                            -- direction the body faces on that leg (nil: the way it goes)
--   JeongjaRoute.leg(route, pos, inward)     -- the next leg from route[pos]: the index it goes to (pos + 1 in, toward
--                                            -- the table; pos - 1 out), whether it walks and its face; nil at the end
--                                            -- it heads for. The legs back are the legs in, each walked and faced as it
--                                            -- was walked in (as B2B.leg)
--   JeongjaRoute.legs(route)                 -- every leg in, in order: { from, to, walk, face }
--   JeongjaRoute.firstScripted(route)        -- the index of the first scripted point (the first stepping stone)
--   JeongjaRoute.planZ(plan, point)          -- the point's plan z: the garden's floor plus its level
--   JeongjaRoute.path(route, plan, from, to) -- a walk's whole way as plan points { x, y, z }, or nil: from a point
--                                            -- off the pavilion's plinth (plan.PAVILION.plinth) to one on it, from
--                                            -- (x, y, z) itself, then the route from its navmesh point nearest from
--                                            -- to the stand, then to; from the plinth to off it, the reverse (the
--                                            -- stand back to the navmesh point nearest to), ending at to. nil when
--                                            -- both or neither are on the plinth (no water to cross), so pathfinding
--                                            -- takes the walk. The runtime gives it as FoodBus's route on the
--                                            -- garden's floor (ServerScriptService.DalbitBars.Bars)
-- ModuleScript at ServerStorage.DalbitContext.JeongjaRoute. Mirror of studio/context/JeongjaRoute.luau in the project
-- folder.
local JeongjaRoute = {}

export type Point = { name: string, x: number, y: number, level: number, walk: boolean, face: { number }? }
export type Leg = { from: number, to: number, walk: boolean, face: { number }? }

function JeongjaRoute.route(plan): { Point }
	local src = plan.JEONGJA_ROUTE
	assert(src and #src >= 2, "JeongjaRoute.route: the plan has no JEONGJA_ROUTE")
	local out = {}
	for i, p in src do
		out[i] = table.freeze({
			name = p.name,
			x = p.x,
			y = p.y,
			level = p.level,
			walk = p.walk,
			face = p.face and table.freeze(table.clone(p.face)),
		})
	end
	return table.freeze(out)
end

function JeongjaRoute.leg(route: { Point }, pos: number, inward: boolean): (number?, boolean?, { number }?)
	pos = math.clamp(pos, 1, #route)
	if inward then
		if pos >= #route then
			return nil, nil, nil
		end
		return pos + 1, route[pos + 1].walk, route[pos + 1].face
	end
	if pos <= 1 then
		return nil, nil, nil
	end
	return pos - 1, route[pos].walk, route[pos].face
end

function JeongjaRoute.legs(route: { Point }): { Leg }
	local out = {}
	for i = 1, #route - 1 do
		local to, walk, face = JeongjaRoute.leg(route, i, true)
		table.insert(out, { from = i, to = to :: number, walk = walk :: boolean, face = face })
	end
	return out
end

function JeongjaRoute.firstScripted(route: { Point }): number?
	for i, p in route do
		if not p.walk then
			return i
		end
	end
	return nil
end

function JeongjaRoute.planZ(plan, point: Point): number
	return plan.Z + point.level
end

export type At = { x: number, y: number, z: number }

local function onPlinth(plan, p: At): boolean
	local r = plan.PAVILION.plinth
	return p.x >= r[1] and p.x <= r[3] and p.y >= r[2] and p.y <= r[4]
end

-- the navmesh point (before the first scripted one) nearest p in plan
local function nearestWalk(route: { Point }, p: At): number
	local best, bestD = 1, math.huge
	for i = 1, (JeongjaRoute.firstScripted(route) or #route + 1) - 1 do
		local d = (route[i].x - p.x) ^ 2 + (route[i].y - p.y) ^ 2
		if d < bestD then
			best, bestD = i, d
		end
	end
	return best
end

function JeongjaRoute.path(route: { Point }, plan, from: At, to: At): { At }?
	local inward = onPlinth(plan, to)
	if inward == onPlinth(plan, from) then
		return nil
	end
	local out = { { x = from.x, y = from.y, z = from.z } }
	local a, b, step = nearestWalk(route, from), #route, 1
	if not inward then
		a, b, step = #route, nearestWalk(route, to), -1
	end
	for i = a, b, step do
		local p = route[i]
		table.insert(out, { x = p.x, y = p.y, z = JeongjaRoute.planZ(plan, p) })
	end
	table.insert(out, { x = to.x, y = to.y, z = to.z })
	return out
end

return table.freeze(JeongjaRoute)
