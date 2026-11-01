--!strict
-- A walk that gave up (NpcWalk.walkTo's Stuck or NoPath) as one log line for the Play run, as pure rules over plain
-- plan points, so the offline tests drive them. No Roblox API: NpcWalk gathers the points and the clock and warns the
-- line.
--
--   WalkFail.Formation           -- how the walker walked: Alone, Leader (leading its party's formation) or Released
--                                -- (a party member walking its own path after leaving the formation)
--   WalkFail.near(points, at, reach) -> number -- how many of points stand within reach of at (flat plan points)
--   WalkFail.line(r) -> string   -- the line for a failure record r (WalkFail.Record)
--   WalkFail.limiter() -> Limiter -- limiter.allow(key, now, gap): true at most once per gap seconds per key (keys
--                                -- held weakly: a walker's model)
--
-- The line names the walker and why, its plan point and the goal's, the waypoint it was heading for (its index of the
-- path's count and its plan point; none for a walk that found no path, whose bodies are counted round the goal), how
-- many bodies (tagged NPCs, walkers and players, the walker itself left out) stood within reach of that point, and how
-- it walked (Formation).
-- Mirror of studio/npc/WalkFail.luau in the project folder.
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

return table.freeze(WalkFail)
