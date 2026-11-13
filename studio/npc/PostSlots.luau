--!strict
-- Where a post's stand goes along its side (LifePlaces.place), as a pure rule over plan points, so the offline tests
-- drive it. No Roblox API: the room check is passed in. A side is the segment from a to b (the stands' line, gap out
-- from a counter's face); a place on it is t, 0 at a and 1 at b.
--
--   PostSlots.pick(a, b, base, apart, step, given, isClear) -- the t of the nearest free place to base: at least
--                         -- apart from every plan point in given, and isClear(p) true there; nil when none is
--   PostSlots.candidates(a, b, base, apart, step, given) -- the places pick tries, nearest base first (below)
--   PostSlots.pointAt(a, b, t)  -- the plan point at t along the side
--   PostSlots.out(at, toward, d) -- the plan point d further out from a stand at at, which faces toward (its counter's
--                         -- face) across the side: where a walker leaving a row of stands steps first, clear of its
--                         -- neighbours on the row; nil when at is on toward
--   PostSlots.sharesLine(a, b, others, near) -- whether another side in others (each { a, b }) lies on the line of the
--                         -- side from a to b with its span within near of this side's: one row of stands, so a stand
--                         -- on either has neighbours to step out from (LifePlaces.place's out); a side alone on its
--                         -- line holds no row
--
-- The places tried: base and the steps (step, in t) either side of it along the side; the middle of every gap between
-- the given points that lie along the side (and between the side's ends and the nearest of them); and each point
-- apart either side of a given one. The gaps' middles and the apart points find the room left between stands given
-- out before, which a grid anchored on base alone steps over once the side fills (the kitchen pass's north side: six
-- servers' stations and the pickup beside a dining booth).
-- Mirror of studio/npc/PostSlots.luau in the project folder.
local PostSlots = {}

export type Point = { number }

-- a hair of floating-point slack: a place exactly apart from a given one counts as free (pick), and a side's end that
-- far off another's line still lies on it (sharesLine)
local SLACK = 1e-6

local function dist(p: Point, q: Point): number
	return math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2)
end

local function pointAt(a: Point, b: Point, t: number): Point
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t }
end

-- the t of p's foot on the side's line (unclamped)
local function alongOf(a: Point, b: Point, p: Point): number
	local dx, dy = b[1] - a[1], b[2] - a[2]
	local len2 = dx * dx + dy * dy
	if len2 <= 0 then
		return 0
	end
	return ((p[1] - a[1]) * dx + (p[2] - a[2]) * dy) / len2
end

function PostSlots.candidates(
	a: Point,
	b: Point,
	base: number,
	apart: number,
	step: number,
	given: { Point }
): { number }
	local length = dist(a, b)
	local out: { number } = {}
	local function add(t: number)
		if t >= 0 and t <= 1 then
			table.insert(out, t)
		end
	end
	add(base)
	if step > 0 then
		for i = 1, math.floor(1 / step) + 1 do
			add(base + i * step)
			add(base - i * step)
		end
	end
	-- the given points along the side (their feet within it), sorted, with the side's ends
	local feet: { number } = { 0, 1 }
	local shift = if length > 0 then apart / length else 0
	for _, q in given do
		local t = alongOf(a, b, q)
		if t >= 0 and t <= 1 then
			table.insert(feet, t)
		end
		add(t - shift)
		add(t + shift)
	end
	table.sort(feet)
	for i = 1, #feet - 1 do
		add((feet[i] + feet[i + 1]) / 2)
	end
	-- nearest base first; equal distances keep the lower t first, so the order never depends on insertion
	table.sort(out, function(x: number, y: number): boolean
		local dx, dy = math.abs(x - base), math.abs(y - base)
		if dx ~= dy then
			return dx < dy
		end
		return x < y
	end)
	return out
end

function PostSlots.pick(
	a: Point,
	b: Point,
	base: number,
	apart: number,
	step: number,
	given: { Point },
	isClear: (Point) -> boolean
): number?
	for _, t in PostSlots.candidates(a, b, base, apart, step, given) do
		local p = pointAt(a, b, t)
		local free = true
		for _, q in given do
			if dist(p, q) < apart - SLACK then
				free = false
				break
			end
		end
		if free and isClear(p) then
			return t
		end
	end
	return nil
end

function PostSlots.out(at: Point, toward: Point, d: number): Point?
	local dx, dy = at[1] - toward[1], at[2] - toward[2]
	local len = math.sqrt(dx * dx + dy * dy)
	if len <= 0 then
		return nil
	end
	return { at[1] + dx / len * d, at[2] + dy / len * d }
end

function PostSlots.sharesLine(a: Point, b: Point, others: { { Point } }, near: number): boolean
	local length = dist(a, b)
	if length <= 0 then
		return false
	end
	for _, side in others do
		local p, q = side[1], side[2]
		-- both ends on the line (no further off it than SLACK), so the two sides are one line
		local tp, tq = alongOf(a, b, p), alongOf(a, b, q)
		local onLine = dist(p, pointAt(a, b, tp)) <= SLACK and dist(q, pointAt(a, b, tq)) <= SLACK
		-- the other's span along the line, in studs from a, against this side's 0 to length, widened by near
		local lo, hi = math.min(tp, tq) * length, math.max(tp, tq) * length
		if onLine and lo <= length + near and hi >= -near then
			return true
		end
	end
	return false
end

PostSlots.pointAt = pointAt

return table.freeze(PostSlots)
