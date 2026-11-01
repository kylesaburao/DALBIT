--!strict
-- A walk that gave up (NpcWalk.walkTo's Stuck or NoPath) as one log line for the Play run: pure rules over plain plan
-- points (near, line, limiter), so the offline tests drive them, and report, the runtime glue NpcWalk.walkTo calls,
-- which takes the walker's points into plan, counts the bodies round it and warns the line. Nothing runs at load, so
-- the module loads offline; report alone uses the Roblox API, and only when called.
--
--   WalkFail.Formation           -- how the walker walked: Alone, Leader (leading its party's formation) or Released
--                                -- (a party member walking its own path after leaving the formation)
--   WalkFail.near(points, at, reach) -> number -- how many of points stand within reach of at (flat plan points)
--   WalkFail.line(r) -> string   -- the line for a failure record r (WalkFail.Record)
--   WalkFail.limiter() -> Limiter -- limiter.allow(key, now, gap): true at most once per gap seconds per key (keys
--                                -- held weakly: a walker's model)
--   WalkFail.report(npc, goal, why, fail, bodies, limit) -- warn the line for npc's walk to goal that gave up why (fail:
--                                -- WalkFail.Fail, walk's record of it), at most once a cfg.WalkFail.Gap per walker
--                                -- (limit, the caller's Limiter); bodies(npc) gives where every other body stands. A
--                                -- cfg without WalkFail (a script that does not set it) logs nothing
--
-- The line names the walker and why, its plan point and the goal's, the waypoint it was heading for (its index of the
-- path's count and its plan point; none for a walk that found no path, whose bodies are counted round the goal), how
-- many bodies (tagged NPCs, walkers and players, the walker itself left out) stood within reach of that point, and how
-- it walked (Formation). report takes points into plan through cfg.WalkFail.World (Kit.world) and counts the bodies
-- on the level (within AgentHeight) of the waypoint the walker headed for (of the goal when it found no path), within
-- cfg.WalkFail.Near of it.
-- Mirror of studio/npc/WalkFail.luau in the project folder.
local NpcBody = require("./NpcBody")

local WalkFail = {}

export type Point = { number }

export type Record = {
	name: string,
	why: string,
	at: Point,
	goal: Point,
	index: number?,
	count: number?,
	waypoint: Point?,
	bodies: number,
	reach: number,
	formation: string,
}

export type Limiter = { allow: (key: any, now: number, gap: number) -> boolean }

-- walk's record of a walk that gave up: the waypoint it headed for (index of count, and its point; none with no path)
-- and how it walked (Formation)
export type Fail = { index: number?, count: number?, waypoint: Vector3?, formation: string }

WalkFail.Formation = table.freeze({ Alone = "Alone", Leader = "Leader", Released = "Released" })

function WalkFail.near(points: { Point }, at: Point, reach: number): number
	local n = 0
	for _, p in points do
		local dx, dy = p[1] - at[1], p[2] - at[2]
		if dx * dx + dy * dy <= reach * reach then
			n += 1
		end
	end
	return n
end

local function plan(p: Point): string
	return string.format("%.1f,%.1f", p[1], p[2])
end

function WalkFail.line(r: Record): string
	local head = string.format("NpcWalk: %s %s at plan %s to %s", r.name, r.why, plan(r.at), plan(r.goal))
	local where = if r.waypoint ~= nil
		then string.format(
			"waypoint %d of %d at plan %s",
			if r.index ~= nil then r.index else 0,
			if r.count ~= nil then r.count else 0,
			plan(r.waypoint)
		)
		else "no waypoint (no path)"
	local round = if r.waypoint ~= nil then "it" else "the goal"
	return string.format(
		"%s: %s, %d bodies within %.1f of %s, formation %s",
		head,
		where,
		r.bodies,
		r.reach,
		round,
		r.formation
	)
end

function WalkFail.limiter(): Limiter
	-- weak keys: a walker's model gone, its entry goes with it
	local nextAt: { [any]: number } = {}
	setmetatable(nextAt, { __mode = "k" })
	return {
		allow = function(key: any, now: number, gap: number): boolean
			local at = nextAt[key]
			if at ~= nil and now < at then
				return false
			end
			nextAt[key] = now + gap
			return true
		end,
	}
end

function WalkFail.report(
	npc: NpcBody.Npc,
	goal: Vector3,
	why: string,
	fail: Fail,
	bodies: (NpcBody.Npc) -> { Vector3 },
	limit: Limiter
)
	local cfg = npc.cfg
	local wf = cfg.WalkFail
	if wf == nil or not limit.allow(npc.model, os.clock(), wf.Gap) then
		return
	end
	local origin: Vector3 = wf.World(0, 0, 0)
	local east: Vector3 = wf.World(1, 0, 0) - origin
	local north: Vector3 = wf.World(0, 1, 0) - origin
	local function toPlan(v: Vector3): Point
		local d = v - origin
		return { d:Dot(east), d:Dot(north) }
	end
	local around: Vector3 = if fail.waypoint ~= nil then fail.waypoint else goal
	local level = {}
	for _, p in bodies(npc) do
		if math.abs(p.Y - around.Y) < cfg.AgentHeight then
			table.insert(level, toPlan(p))
		end
	end
	warn(WalkFail.line({
		name = npc.model.Name,
		why = why,
		at = toPlan(npc.root.Position),
		goal = toPlan(goal),
		index = fail.index,
		count = fail.count,
		waypoint = if fail.waypoint ~= nil then toPlan(fail.waypoint) else nil,
		bodies = WalkFail.near(level, toPlan(around), wf.Near),
		reach = wf.Near,
		formation = fail.formation,
	}))
end

return table.freeze(WalkFail)
