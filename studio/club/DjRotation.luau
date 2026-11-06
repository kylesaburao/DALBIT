--!strict
-- A venue's DJ counters, the "counter" rotation kind (brief 42 answer 39 item 8: the stadium's DJs): who stands at
-- which counter, where the headliner goes at each track change, and the way it walks there. Pure Luau, plain numbers,
-- strings and tables, so the runtime runs it on the server and the offline tests (studio/club/tests/djrotation.luau)
-- drive it. ECLIPSE's one-counter booth is the handover kind (B2B.luau), not this one. The kinds' names are Kit's
-- (Kit.ShowVenueRotation): the caller passes the counter kind's name, which an assignment carries as its kind.
--
-- A venue has N counters, listed IN ORDER ROUND THE RING (the venue data's Counters, Counters[i].Station): assign
-- spreads the DJs by list index, ringPath walks by angle, and the two agree only in ring order. Its cast is one
-- headliner and H hype DJs, cast index 1 the headliner and 2..H + 1 the hype DJs in the cast's order; castSize is the
-- DJs on stage, so a venue's H counts only those.
--   - assign: the hype DJs take fixed counters spread evenly round the ring (hype j of H on list index
--     floor((j - 1) * N / H) + 1); the headliner takes the free counter farthest round the ring from its nearest hype
--     DJ (the lowest index on a tie; index 1 with no hype DJs). That is the first track's assignment (track 1).
--   - next: at a track change the headliner moves to a free counter, never the one it held and never a hype DJ's;
--     the hype DJs never move. The pick among the free counters (in ring order) is keyed.unit({ seed, track }), the
--     track's index through keyed.fromInt, so it depends only on the venue's seed and the track sequence and never on
--     a global generator. keyed is studio/club/client/Show/KeyedRandom (passed in: it lives in ReplicatedStorage).
--   - at: assign then next for tracks 2..track, so a server that restarts mid-show finds the same counters for the
--     same track sequence.
--   - ringPath: the headliner's walk between two counters: its Stand, the lane (cfg.Lane studs out from the stands'
--     radius about the floor's centre: negative toward the centre, the side behind the stands, so the walk passes
--     clear of the hype DJs standing at theirs), round the lane the shorter way (counter-clockwise in plan when the
--     two are exactly opposite), points no more than cfg.Step studs apart along it, then the new Stand. The radius
--     and height go linearly from the one counter's to the other's.
-- Points are plan { x, y, z }: x and y horizontal, z the height (the venue data's Floor.Z); the runtime converts its
-- Vector3s. Kit owns cfg's numbers (the wiring reads them from there).
--
--   DjRotation.REASON                                      -- why a call fell back (below)
--   DjRotation.assign(stations, castSize, kind?) -> (Assignment?, reason?)  -- kind: the assignment's kind label
--   DjRotation.next(assignment, track, seed, keyed) -> (Assignment, Move?, reason?)
--   DjRotation.at(stations, castSize, track, seed, keyed, kind?) -> (Assignment?, Move?, reason?)
--   DjRotation.ringPath(counters, centre, from, to, cfg) -> ({ Point }?, reason?)
-- Fallbacks return a REASON and the runtime warns with it (this module never warns: it is pure):
--   TOO_FEW_COUNTERS: under two counters (a one-counter booth rotates by handover): assign returns nil;
--   DUPLICATE_STATION: two counters share a station name: assign returns nil;
--   EMPTY_CAST: no DJs: assign returns nil;
--   TOO_MANY_DJS: H + 1 > N: assign seats the headliner and the first N - 1 hype DJs, the rest have no counter
--     (seats[i] nil);
--   NO_FREE_COUNTER: no counter is free for the headliner (H + 1 >= N): next keeps it where it is, no Move;
--   UNKNOWN_STATION: ringPath's from or to is not a counter: no path;
--   BAD_PATH_CFG: cfg.Step is not positive, or the lane's radius is not positive: no path.
-- ModuleScript at ServerScriptService.DalbitClub.DjRotation. Mirror of studio/club/DjRotation.luau.
local DjRotation = {}

export type Point = { x: number, y: number, z: number }
-- a venue counter (the venue data's Counters entry; DjRotation reads its Station and Stand)
export type Counter = { Station: string, Stand: Point }
-- the walk's values, Kit's: the lane's offset from the stands' radius (negative toward the centre) and the longest
-- step between two of its points, in studs
export type PathCfg = { Lane: number, Step: number }
-- KeyedRandom's keyed choice (its unit and fromInt)
export type Keyed = { unit: (fields: { string }) -> number, fromInt: (n: number) -> string }
-- the counters (in ring order), the cast's size, and seats[i]: cast member i's station (1 the headliner; nil for a
-- DJ with no counter), for the track `track`; kind the label the caller gave assign (Kit.ShowVenueRotation.Counter)
export type Assignment = { kind: string?, stations: { string }, castSize: number, seats: { string }, track: number }
-- the headliner's move at a track change
export type Move = { from: string, to: string, track: number }

DjRotation.REASON = table.freeze({
	TOO_FEW_COUNTERS = "fewer than two counters (a one-counter booth rotates by handover)",
	DUPLICATE_STATION = "two counters share a station name",
	EMPTY_CAST = "no DJs in the cast",
	TOO_MANY_DJS = "more DJs than counters: the last hype DJs have no counter",
	NO_FREE_COUNTER = "no free counter for the headliner: it stays",
	UNKNOWN_STATION = "the path's station is not a counter",
	BAD_PATH_CFG = "the path's step or lane radius is not positive",
})

local HEADLINER = 1 -- seats[1]: the headliner
local MIN_COUNTERS = 2 -- the counter kind needs somewhere to move to
local FIRST_TRACK = 1 -- assign's assignment is the first track's
local TAU = 2 * math.pi

-- the ring distance between list indices a and b of n
local function ringDistance(a: number, b: number, n: number): number
	local d = math.abs(a - b) % n
	return math.min(d, n - d)
end

-- the free index farthest round the ring from its nearest taken one (the lowest on a tie; 1 when none is taken)
local function farthestFree(n: number, taken: { [number]: boolean }): number?
	local best, bestDistance = nil, -1
	for i = 1, n do
		if not taken[i] then
			local nearest = n
			for j in taken do
				nearest = math.min(nearest, ringDistance(i, j, n))
			end
			if nearest > bestDistance then
				best, bestDistance = i, nearest
			end
		end
	end
	return best
end

local function hasDuplicate(stations: { string }): boolean
	local seen: { [string]: boolean } = {}
	for _, s in stations do
		if seen[s] then
			return true
		end
		seen[s] = true
	end
	return false
end

function DjRotation.assign(stations: { string }, castSize: number, kind: string?): (Assignment?, string?)
	local n = #stations
	if n < MIN_COUNTERS then
		return nil, DjRotation.REASON.TOO_FEW_COUNTERS
	elseif hasDuplicate(stations) then
		return nil, DjRotation.REASON.DUPLICATE_STATION
	elseif castSize < 1 then
		return nil, DjRotation.REASON.EMPTY_CAST
	end
	local hype = math.min(castSize - 1, n - 1)
	local seats: { string } = {}
	local taken: { [number]: boolean } = {}
	for j = 1, hype do
		local index = math.floor((j - 1) * n / hype) + 1
		taken[index] = true
		seats[HEADLINER + j] = stations[index]
	end
	local headliner = farthestFree(n, taken)
	assert(headliner ~= nil, "DjRotation.assign: hype DJs take at most n - 1 counters")
	seats[HEADLINER] = stations[headliner]
	local a: Assignment = {
		kind = kind,
		stations = table.clone(stations),
		castSize = castSize,
		seats = seats,
		track = FIRST_TRACK,
	}
	return a, if castSize - 1 > hype then DjRotation.REASON.TOO_MANY_DJS else nil
end

-- the counters no DJ holds, in ring order
local function freeCounters(a: Assignment): { string }
	local held: { [string]: boolean } = {}
	for _, s in a.seats do
		held[s] = true
	end
	local out = {}
	for _, s in a.stations do
		if not held[s] then
			table.insert(out, s)
		end
	end
	return out
end

function DjRotation.next(a: Assignment, track: number, seed: string, keyed: Keyed): (Assignment, Move?, string?)
	local free = freeCounters(a)
	if #free == 0 then
		return a, nil, DjRotation.REASON.NO_FREE_COUNTER
	end
	local u = keyed.unit({ seed, keyed.fromInt(track) })
	local pick = free[math.clamp(math.floor(u * #free) + 1, 1, #free)]
	local seats = table.clone(a.seats)
	local from = seats[HEADLINER]
	seats[HEADLINER] = pick
	local after: Assignment = {
		kind = a.kind,
		stations = a.stations,
		castSize = a.castSize,
		seats = seats,
		track = track,
	}
	return after, { from = from, to = pick, track = track }, nil
end

function DjRotation.at(
	stations: { string },
	castSize: number,
	track: number,
	seed: string,
	keyed: Keyed,
	kind: string?
): (Assignment?, Move?, string?)
	local a, reason = DjRotation.assign(stations, castSize, kind)
	if a == nil then
		return nil, nil, reason
	end
	local move: Move? = nil
	for t = FIRST_TRACK + 1, track do
		a, move, reason = DjRotation.next(a, t, seed, keyed)
	end
	return a, move, reason
end

local function find(counters: { Counter }, station: string): Counter?
	for _, c in counters do
		if c.Station == station then
			return c
		end
	end
	return nil
end

-- the angle in (-pi, pi] equal to d round the circle
local function wrap(d: number): number
	d = d % TAU
	if d > math.pi then
		d -= TAU
	end
	return d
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
	local p, q = a.Stand, b.Stand
	if from == to then
		return { { x = p.x, y = p.y, z = p.z } }, nil
	end
	local r0 = math.sqrt((p.x - centre.x) ^ 2 + (p.y - centre.y) ^ 2) + cfg.Lane
	local r1 = math.sqrt((q.x - centre.x) ^ 2 + (q.y - centre.y) ^ 2) + cfg.Lane
	if cfg.Step <= 0 or r0 <= 0 or r1 <= 0 then
		return nil, DjRotation.REASON.BAD_PATH_CFG
	end
	local a0 = math.atan2(p.y - centre.y, p.x - centre.x)
	local turn = wrap(math.atan2(q.y - centre.y, q.x - centre.x) - a0)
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

return table.freeze(DjRotation)
