--!strict
-- A venue's dancing spots on a ring floor (brief 42 answer 39 item 8): the stadium's form, an annulus round its stage
-- platform with compound boxes cut out. ECLIPSE keeps its oval pit spots through ClubSpots. Pure: no Roblox API, no
-- Kit, no state; points are plan points { x, y, z } (z the height), and the caller passes the floor (the venue plan's
-- Floor), the spacing and the inset (Kit.ClubLife.SpotSpacing and Kit.ClubLife.SpotInset), so the offline tests
-- (studio/club/tests/crowdflow.luau) drive it. FloorSpots.spread is the stadium's own rule (brief 59 item 1), with its
-- own test (studio/club/tests/floorspots.luau).
--
--   FloorSpots.ring(floor, spacing, inset) -> { Point }
--       -- the spots on a spacing grid from floor.Centre (plan x and y), at floor.Z: every spot at least InnerR + inset
--       -- and at most OuterR - inset from the centre, and outside every exclusion box grown by inset on each side
--       -- (boxes test plan x and y only); in a fixed order, nearest the centre first, then by angle anticlockwise
--       -- from plan +x; empty when spacing is not positive or the inset leaves no ring (the caller warns)
--   FloorSpots.spread(floor, o) -> { Point }
--       -- a crowd on the floor from the stage out, o: SpreadOpts below, the same for the same key. The first o.count spots
--       -- are the dancers', nearest the stage first (brief 59 item 1, the user: "Fill from the stage out"), so the
--       -- arrivals, which take the list's first free spot, pack round the stage and a full crowd reaches Outer. The
--       -- single dancers are drawn first, each the best of Candidates draws for its distance to those before it over the
--       -- local spacing (Near at inner, the floor's InnerR + inset, to Far at Outer: packed at the stage, looser further
--       -- out), then ordered by their distance from the floor's centre (ties by draw). Every PairEvery-th place of that
--       -- order stands PairGap from the one before, clear of every other spot, when it has the room (else the next
--       -- single), so a Jumpstyle pair can form at every level; the order holds to within PairGap. Then, dancer by
--       -- dancer in that order, up to Pod spots from PodR[1] to PodR[2] of each dancer's own, at least Reach[1] from every
--       -- other spot, so a dancer has spots to drift to within Reach (a drift's DriftReach) and stays where it arrived.
--       -- Every spot lies within the floor's InnerR + inset..the lesser of Outer and OuterR - inset, outside every
--       -- exclusion box grown by inset. Fewer spots when the floor has no room for them; empty when it has none (the
--       -- caller warns)
-- Mirror of studio/club/FloorSpots.luau in the project folder.

local FloorSpots = {}

export type Point = { x: number, y: number, z: number }
export type Box = { min: Point, max: Point }
export type Floor = {
	Centre: Point,
	InnerR: number,
	OuterR: number,
	Z: number,
	Exclusions: { Box },
}

-- a stadium crowd's values (Kit.ShowVenues[id].Crowd.Spread)
export type Spread = {
	Outer: number,
	Near: number,
	Far: number,
	Candidates: number,
	Pod: number,
	PodR: { number },
	PodTries: number,
	Reach: { number },
	PairEvery: number,
	PairGap: number,
}
-- values; count: the dancers at most; inset: as ring's; key: the venue's id; unit: KeyedRandom.unit
export type SpreadOpts = {
	values: Spread,
	count: number,
	inset: number,
	key: string,
	unit: (fields: { string }) -> number,
}

type Cell = { i: number, j: number, r2: number, angle: number }

local TURN = 2 * math.pi

local function excluded(x: number, y: number, boxes: { Box }, inset: number): boolean
	for _, box in boxes do
		local x0, x1 = math.min(box.min.x, box.max.x) - inset, math.max(box.min.x, box.max.x) + inset
		local y0, y1 = math.min(box.min.y, box.max.y) - inset, math.max(box.min.y, box.max.y) + inset
		if x >= x0 and x <= x1 and y >= y0 and y <= y1 then
			return true
		end
	end
	return false
end

local function before(a: Cell, b: Cell): boolean
	if a.r2 ~= b.r2 then
		return a.r2 < b.r2
	end
	return a.angle < b.angle
end

function FloorSpots.ring(floor: Floor, spacing: number, inset: number): { Point }
	local inner, outer = floor.InnerR + inset, floor.OuterR - inset
	if spacing <= 0 or outer < inner then
		return {}
	end
	local cx, cy = floor.Centre.x, floor.Centre.y
	local reach = math.floor(outer / spacing)
	local cells: { Cell } = {}
	for i = -reach, reach do
		for j = -reach, reach do
			local dx, dy = i * spacing, j * spacing
			local r2 = dx * dx + dy * dy
			if
				r2 >= inner * inner
				and r2 <= outer * outer
				and not excluded(cx + dx, cy + dy, floor.Exclusions, inset)
			then
				table.insert(cells, { i = i, j = j, r2 = i * i + j * j, angle = math.atan2(j, i) % TURN })
			end
		end
	end
	table.sort(cells, before)
	local out: { Point } = table.create(#cells)
	for _, c in cells do
		table.insert(out, { x = cx + c.i * spacing, y = cy + c.j * spacing, z = floor.Z })
	end
	return out
end

-- the keys' kinds of a spread's draws
local DRAW = table.freeze({
	Radius = "radius",
	Angle = "angle",
	PartnerAngle = "partner",
	PodRadius = "podRadius",
	PodAngle = "podAngle",
})

-- a spread's run: its values, the bounds it keeps to and the spots placed so far
type Run = {
	o: SpreadOpts,
	floor: Floor,
	inner: number,
	outer: number,
	spots: { Point },
}

local function gap(a: Point, x: number, y: number): number
	local dx, dy = a.x - x, a.y - y
	return math.sqrt(dx * dx + dy * dy)
end

-- a keyed draw: the key's text last, as a hash of the fields mixes a field only through the bytes after it
local function draw(run: Run, kind: string, owner: number, try: number): number
	return run.o.unit({ kind, tostring(owner), tostring(try), run.o.key })
end

-- whether a spot may stand at (x, y)
local function placeable(run: Run, x: number, y: number): boolean
	local r = gap(run.floor.Centre, x, y)
	return r >= run.inner and r <= run.outer and not excluded(x, y, run.floor.Exclusions, run.o.inset)
end

-- the local spacing at radius r: Near at the spots' inner edge, Far at Outer
local function localSpacing(run: Run, r: number): number
	local v = run.o.values
	return v.Near + (v.Far - v.Near) * (r - run.inner) / (v.Outer - run.inner)
end

-- how far (x, y) stands from the spots placed, each over the local spacing
local function score(run: Run, x: number, y: number): number
	local here = localSpacing(run, gap(run.floor.Centre, x, y))
	local best = math.huge
	for _, p in run.spots do
		best = math.min(best, gap(p, x, y) / here)
	end
	return best
end

-- the best of the Candidates draws for dancer i, nil when none may stand
local function bestCandidate(run: Run, i: number): Point?
	local v, centre = run.o.values, run.floor.Centre
	local r0, r1 = run.inner * run.inner, v.Outer * v.Outer
	local chosen: Point? = nil
	local top = -math.huge
	for try = 1, v.Candidates do
		local r = math.sqrt(r0 + (r1 - r0) * draw(run, DRAW.Radius, i, try))
		local a = TURN * draw(run, DRAW.Angle, i, try)
		local x, y = centre.x + r * math.cos(a), centre.y + r * math.sin(a)
		if placeable(run, x, y) then
			local s = score(run, x, y)
			if s > top then
				top = s
				chosen = { x = x, y = y, z = run.floor.Z }
			end
		end
	end
	return chosen
end

-- (x, y) stands at least Reach[1] from every spot placed but beside
local function isClear(run: Run, x: number, y: number, beside: Point?): boolean
	local least = run.o.values.Reach[1]
	for _, p in run.spots do
		if p ~= beside and gap(p, x, y) < least then
			return false
		end
	end
	return true
end

-- a spot PairGap from prior (the dancer before place i), clear of every other spot placed, nil when it has no room
local function partner(run: Run, i: number, prior: Point): Point?
	local v = run.o.values
	for try = 1, v.PodTries do
		local a = TURN * draw(run, DRAW.PartnerAngle, i, try)
		local x, y = prior.x + v.PairGap * math.cos(a), prior.y + v.PairGap * math.sin(a)
		if placeable(run, x, y) and isClear(run, x, y, prior) then
			return { x = x, y = y, z = run.floor.Z }
		end
	end
	return nil
end

-- the single dancers' spots placed so far, nearest the floor's centre first, ties in draw order
local function nearestFirst(run: Run): { Point }
	local centre = run.floor.Centre
	local order: { number } = table.create(#run.spots)
	local r: { number } = table.create(#run.spots)
	for i, p in run.spots do
		order[i] = i
		r[i] = gap(centre, p.x, p.y)
	end
	table.sort(order, function(a: number, b: number): boolean
		if r[a] ~= r[b] then
			return r[a] < r[b]
		end
		return a < b
	end)
	local out: { Point } = table.create(#order)
	for i, k in order do
		out[i] = run.spots[k]
	end
	return out
end

-- the dancers' own spots in order: the singles drawn, then ordered from the stage out, with every PairEvery-th place a
-- partner of the one before (the next single when the partner has no room); fewer when the singles run out
local function dancers(run: Run): { Point }
	local v, count = run.o.values, run.o.count
	for i = 1, count - math.floor(count / v.PairEvery) do
		local spot = bestCandidate(run, i)
		if spot == nil then
			break
		end
		table.insert(run.spots, spot)
	end
	local singles = nearestFirst(run)
	local list: { Point } = table.create(count)
	local nextSingle = 1
	for i = 1, count do
		local spot = if i % v.PairEvery == 0 and i > 1 then partner(run, i, list[i - 1]) else nil
		if spot ~= nil then
			-- placed among the singles, so later partners and the pods keep clear of it
			table.insert(run.spots, spot)
		else
			spot = singles[nextSingle]
			nextSingle += 1
		end
		if spot == nil then
			break
		end
		table.insert(list, spot)
	end
	return list
end

-- up to Pod spots round dancer i's
local function pod(run: Run, i: number)
	local v, home = run.o.values, run.spots[i]
	local placed = 0
	for try = 1, v.PodTries do
		if placed >= v.Pod then
			return
		end
		local r = v.PodR[1] + (v.PodR[2] - v.PodR[1]) * draw(run, DRAW.PodRadius, i, try)
		local a = TURN * draw(run, DRAW.PodAngle, i, try)
		local x, y = home.x + r * math.cos(a), home.y + r * math.sin(a)
		if placeable(run, x, y) and isClear(run, x, y, nil) then
			table.insert(run.spots, { x = x, y = y, z = run.floor.Z })
			placed += 1
		end
	end
end

function FloorSpots.spread(floor: Floor, o: SpreadOpts): { Point }
	local v = o.values
	local run: Run = {
		o = o,
		floor = floor,
		inner = floor.InnerR + o.inset,
		outer = math.min(v.Outer, floor.OuterR - o.inset),
		spots = {},
	}
	if run.outer < run.inner then
		return {}
	end
	run.spots = dancers(run)
	for i = 1, #run.spots do
		pod(run, i)
	end
	return run.spots
end

return table.freeze(FloorSpots)
