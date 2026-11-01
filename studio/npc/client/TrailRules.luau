--!strict
-- The booking trail's rules (brief 38; the user's answers 1-3): brass chevrons on the floor from a booking party
-- member's feet to their booked room, redrawn as they walk or stray, ending when they sit in the room. Pure Luau: no
-- Roblox API, every value passed in (Kit.Party.Trail's, as cfg), so the server (HostTrail), the client (TrailClient)
-- and the offline tests (studio/npc/tests/trail.luau) run it alike. Points are plain { x, y, z } records in studs.
--   TrailRules.chevrons(points, cfg) -> ({ Chevron }, boolean)   the chevrons along the polyline points (a path's
--       waypoints, feet first): the first cfg.First along it, then one every cfg.Spacing to its end, each facing the
--       flat way the path runs there (toward the room) and carrying its distance along; at most cfg.MaxChevrons, the
--       boolean true when the path was longer and the rest were left off
--   TrailRules.offTrail(points, p) -> number   the flat distance from p to the polyline (math.huge with no points)
--   TrailRules.redraw(trail, feet, now, cfg) -> boolean   whether to compute the trail again from feet: never within
--       cfg.RedrawInterval of the last attempt (trail.at); else with no trail drawn, the feet more than
--       cfg.RedrawDistance from where it started, or more than cfg.StrayDistance off it
--   TrailRules.endReason(facts) -> Reason?   why a member's trail ends, or nil: Leave (left the server), Release (the
--       room is no longer booked: RELEASE, or the booker left), Party (no longer in the booking party), Seated (sat at a
--       seat of the booked room), Check (their meal's check); first that holds, in that order
--   TrailRules.onFloors(y, low, high, slack) -> boolean   whether feet at height y stand on the floors the trail runs
--       over (low to high, the room's floor to the desk's, slack either side): off them the trail hides, and comes back
--   TrailRules.transparency(along, t, cfg, still) -> number   a chevron's transparency at time t: a slow wave from the
--       feet toward the room (cfg.Wavelength long, moving cfg.FlowSpeed studs a second) between cfg.RestTransparency
--       and cfg.PeakTransparency; cfg.StillTransparency, steady, when still (the viewer's REDUCE MOTION)
-- Types: Point, Chevron, Trail, Facts, Reason, Cfg.
-- ModuleScript at ReplicatedStorage.DalbitNpcs.TrailRules. Mirror of studio/npc/client/TrailRules.luau in the project
-- folder.

export type Point = { x: number, y: number, z: number }
export type Chevron = { x: number, y: number, z: number, dx: number, dz: number, along: number }
-- a member's trail: where it was computed from (nil while none is drawn), its points, the last attempt's time
export type Trail = { start: Point?, points: { Point }, at: number }
export type Facts = { present: boolean, booked: boolean, member: boolean, seated: boolean, checked: boolean }
export type Reason = "Leave" | "Release" | "Party" | "Seated" | "Check"
export type Cfg = {
	Spacing: number,
	First: number,
	MaxChevrons: number,
	RedrawDistance: number,
	RedrawInterval: number,
	StrayDistance: number,
	Wavelength: number,
	FlowSpeed: number,
	RestTransparency: number,
	PeakTransparency: number,
	StillTransparency: number,
}

local TrailRules = {}

TrailRules.Reason = table.freeze({
	Leave = "Leave" :: Reason,
	Release = "Release" :: Reason,
	Party = "Party" :: Reason,
	Seated = "Seated" :: Reason,
	Check = "Check" :: Reason,
})

local TAU = 2 * math.pi
local FLAT_MIN = 1e-6 -- a segment flatter than this has no way across the floor (a straight drop or climb)

local function dist(a: Point, b: Point): number
	return math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2 + (b.z - a.z) ^ 2)
end

local function flatDist(a: Point, b: Point): number
	return math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
end

-- each segment's flat way, a segment with none taking the last way that had one (the next one's at the start)
local function ways(points: { Point }): { { number } }
	local out: { { number } } = {}
	local last: { number }? = nil
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local len = flatDist(a, b)
		if len > FLAT_MIN then
			last = { (b.x - a.x) / len, (b.z - a.z) / len }
		end
		out[i] = if last ~= nil then last else { 0, 0 }
	end
	-- the leading segments with no way take the first that has one
	local first: { number }? = nil
	for i = #out, 1, -1 do
		if out[i][1] ~= 0 or out[i][2] ~= 0 then
			first = out[i]
		elseif first ~= nil then
			out[i] = first
		end
	end
	return out
end

function TrailRules.chevrons(points: { Point }, cfg: Cfg): ({ Chevron }, boolean)
	local out: { Chevron } = {}
	if #points < 2 or cfg.Spacing <= 0 then
		return out, false
	end
	local dirs = ways(points)
	local nextAt = cfg.First
	local walked = 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local len = dist(a, b)
		while len > 0 and nextAt <= walked + len do
			if #out >= cfg.MaxChevrons then
				return out, true
			end
			local f = (nextAt - walked) / len
			local d = dirs[i]
			table.insert(out, {
				x = a.x + (b.x - a.x) * f,
				y = a.y + (b.y - a.y) * f,
				z = a.z + (b.z - a.z) * f,
				dx = d[1],
				dz = d[2],
				along = nextAt,
			})
			nextAt += cfg.Spacing
		end
		walked += len
	end
	return out, false
end

-- the flat distance from p to the segment a-b
local function toSegment(p: Point, a: Point, b: Point): number
	local ex, ez = b.x - a.x, b.z - a.z
	local len2 = ex * ex + ez * ez
	local f = if len2 > 0 then math.clamp(((p.x - a.x) * ex + (p.z - a.z) * ez) / len2, 0, 1) else 0
	local cx, cz = a.x + ex * f, a.z + ez * f
	return math.sqrt((p.x - cx) ^ 2 + (p.z - cz) ^ 2)
end

function TrailRules.offTrail(points: { Point }, p: Point): number
	if #points == 0 then
		return math.huge
	end
	if #points == 1 then
		return flatDist(points[1], p)
	end
	local best = math.huge
	for i = 1, #points - 1 do
		best = math.min(best, toSegment(p, points[i], points[i + 1]))
	end
	return best
end

function TrailRules.redraw(trail: Trail, feet: Point, now: number, cfg: Cfg): boolean
	if now - trail.at < cfg.RedrawInterval then
		return false
	end
	local start = trail.start
	if start == nil then
		return true
	end
	return dist(start, feet) > cfg.RedrawDistance or TrailRules.offTrail(trail.points, feet) > cfg.StrayDistance
end

function TrailRules.endReason(facts: Facts): Reason?
	local R = TrailRules.Reason
	if not facts.present then
		return R.Leave
	elseif not facts.booked then
		return R.Release
	elseif not facts.member then
		return R.Party
	elseif facts.seated then
		return R.Seated
	elseif facts.checked then
		return R.Check
	end
	return nil
end

function TrailRules.onFloors(y: number, low: number, high: number, slack: number): boolean
	return y >= low - slack and y <= high + slack
end

function TrailRules.transparency(along: number, t: number, cfg: Cfg, still: boolean): number
	if still or cfg.Wavelength <= 0 then
		return cfg.StillTransparency
	end
	local w = 0.5 + 0.5 * math.cos(TAU * (along - cfg.FlowSpeed * t) / cfg.Wavelength)
	return cfg.RestTransparency + (cfg.PeakTransparency - cfg.RestTransparency) * w
end

return table.freeze(TrailRules)
