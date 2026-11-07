--!strict
-- A venue's DJ sets, the "set" rotation kind (brief 53: the stadium's two CDJ sets): which set the group plays at for a
-- track, which of its stands plays, and the walks between stands. Pure Luau, plain numbers, strings and tables, so the
-- runtime runs it on the server and the offline tests (studio/club/tests/djrotation.luau) drive it. ECLIPSE's
-- one-counter booth is the handover kind (B2B.luau), not this one. The kinds' names are Kit's (Kit.ShowVenueRotation).
--
-- The group plays a run of tracks at one set, then walks to the next set in the venue data's order (the main set first,
-- round to the first again after the last). Runs start at track 1 at set 1; a run starting at track s lasts
-- run[1] + floor(u * (run[2] - run[1] + 1)) tracks, u = keyed.unit({ seed, keyed.fromInt(s) }): it depends only on the
-- venue's seed and the track sequence, never on a global generator, so a server that restarts mid-show finds the same
-- set for the same track. keyed is studio/club/client/Show/KeyedRandom (passed in: it lives in ReplicatedStorage).
-- Within a run no one walks: the stand that plays passes back to back, stand 1, 2 .. onStage and round, one a track.
--
--   DjRotation.REASON                                           -- why a call gave nothing (below)
--   DjRotation.runAt(track, sets, seed, keyed, run) -> (Run?, reason?)
--       -- the run track falls in: its set (1..sets), its first track and its length
--   DjRotation.playing(track, onStage) -> number                -- the stand that plays track (1..onStage)
--   DjRotation.ringPath(counters, centre, from, to, cfg) -> ({ Point }?, reason?)
--       -- the walk between two stations' Stands: bandPath between their Stands, the shorter way
--   DjRotation.bandPath(p, q, centre, cfg, via?) -> ({ Point }?, reason?)
--       -- the walk from p to q: p, the lane (cfg.Lane studs out from each end's radius about the floor's centre:
--       -- negative toward the centre), round the lane the shorter way, or the way that passes the bearing via (radians
--       -- from plan +x) when given (counter-clockwise in plan when the two are exactly opposite and via is nil), points
--       -- no more than cfg.Step studs apart along it, then q. The radius and height go linearly from p's to q's.
-- Fallbacks return a REASON and the runtime warns with it (this module never warns: it is pure):
--   NO_SETS: runAt with no set;
--   BAD_RUN: runAt's run is not least then most, both whole and least at least 1;
--   UNKNOWN_STATION: ringPath's from or to is not a counter: no path;
--   BAD_PATH_CFG: cfg.Step is not positive, or the lane's radius is not positive: no path.
-- Points are plan { x, y, z }: x and y horizontal, z the height (the venue data's Floor.Z); the runtime converts its
-- Vector3s. Kit owns cfg's numbers and the run's (the wiring reads them from there).
-- ModuleScript at ServerScriptService.DalbitClub.DjRotation. Mirror of studio/club/DjRotation.luau.
local DjRotation = {}

export type Point = { x: number, y: number, z: number }
-- a station a walk can start or end at (DjSwapRoute's ring: one set's stands)
export type Counter = { Station: string, Stand: Point }
-- the walk's values, Kit's: the lane's offset from the stands' radius (negative toward the centre) and the longest
-- step between two of its points, in studs
export type PathCfg = { Lane: number, Step: number }
-- KeyedRandom's keyed choice (its unit and fromInt)
export type Keyed = { unit: (fields: { string }) -> number, fromInt: (n: number) -> string }
-- a run of tracks at one set: the set, its first track and the tracks it lasts
export type Run = { set: number, start: number, length: number }

DjRotation.REASON = table.freeze({
	NO_SETS = "the venue has no DJ set",
	BAD_RUN = "the run's tracks are not a whole least then most, least at least 1",
	UNKNOWN_STATION = "the path's station is not a counter",
	BAD_PATH_CFG = "the path's step or lane radius is not positive",
})

local FIRST_TRACK = 1 -- runs start here, at the first set
local LEAST, MOST = 1, 2 -- a run's bounds in its pair
local TAU = 2 * math.pi

local function isWhole(n: number?): boolean
	return n ~= nil and n == math.floor(n)
end

function DjRotation.runAt(track: number, sets: number, seed: string, keyed: Keyed, run: { number }): (Run?, string?)
	if sets < 1 then
		return nil, DjRotation.REASON.NO_SETS
	end
	local least, most = run[LEAST], run[MOST]
	if not isWhole(least) or not isWhole(most) or least < 1 or most < least then
		return nil, DjRotation.REASON.BAD_RUN
	end
	local set, start = 1, FIRST_TRACK
	while true do
		local u = keyed.unit({ seed, keyed.fromInt(start) })
		local length = least + math.clamp(math.floor(u * (most - least + 1)), 0, most - least)
		if track < start + length then
			return { set = set, start = start, length = length }, nil
		end
		start += length
		set = set % sets + 1
	end
end

function DjRotation.playing(track: number, onStage: number): number
	return (track - FIRST_TRACK) % math.max(onStage, 1) + 1
end

-- the angle in (-pi, pi] equal to d round the circle
local function wrap(d: number): number
	d = d % TAU
	if d > math.pi then
		d -= TAU
	end
	return d
end

-- the turn from a0 to a1 the shorter way, or the way through via
local function turnOf(a0: number, a1: number, via: number?): number
	local turn = wrap(a1 - a0)
	if via == nil or turn == 0 then
		return turn
	end
	local along = if turn > 0 then (via - a0) % TAU else (a0 - via) % TAU
	if along <= math.abs(turn) then
		return turn
	end
	return if turn > 0 then turn - TAU else turn + TAU
end

function DjRotation.bandPath(p: Point, q: Point, centre: Point, cfg: PathCfg, via: number?): ({ Point }?, string?)
	if p.x == q.x and p.y == q.y and p.z == q.z then
		return { { x = p.x, y = p.y, z = p.z } }, nil
	end
	local r0 = math.sqrt((p.x - centre.x) ^ 2 + (p.y - centre.y) ^ 2) + cfg.Lane
	local r1 = math.sqrt((q.x - centre.x) ^ 2 + (q.y - centre.y) ^ 2) + cfg.Lane
	if cfg.Step <= 0 or r0 <= 0 or r1 <= 0 then
		return nil, DjRotation.REASON.BAD_PATH_CFG
	end
	local a0 = math.atan2(p.y - centre.y, p.x - centre.x)
	local turn = turnOf(a0, math.atan2(q.y - centre.y, q.x - centre.x), via)
	local steps = math.max(1, math.ceil(math.abs(turn) * math.max(r0, r1) / cfg.Step))
	local path: { Point } = { { x = p.x, y = p.y, z = p.z } }
	for i = 0, steps do
		local f = i / steps
		local angle, r = a0 + turn * f, r0 + (r1 - r0) * f
		table.insert(path, {
			x = centre.x + r * math.cos(angle),
			y = centre.y + r * math.sin(angle),
			z = p.z + (q.z - p.z) * f,
		})
	end
	table.insert(path, { x = q.x, y = q.y, z = q.z })
	return path, nil
end

local function find(counters: { Counter }, station: string): Counter?
	for _, c in counters do
		if c.Station == station then
			return c
		end
	end
	return nil
end

function DjRotation.ringPath(
	counters: { Counter },
	centre: Point,
	from: string,
	to: string,
	cfg: PathCfg
): ({ Point }?, string?)
	local a, b = find(counters, from), find(counters, to)
	if a == nil or b == nil then
		return nil, DjRotation.REASON.UNKNOWN_STATION
	end
	if from == to then
		local p = a.Stand
		return { { x = p.x, y = p.y, z = p.z } }, nil
	end
	return DjRotation.bandPath(a.Stand, b.Stand, centre, cfg, nil)
end

return table.freeze(DjRotation)
