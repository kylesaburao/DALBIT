--!strict
-- The laser aim windows' exact geometry (brief 51 items 69, 89, 93 and 94): the root finding and plan geometry
-- studio/club/tests/show/fixtures/laseraims.luau's derivation stands on. Not a suite: laseraims calls it, and
-- studio/club/tests/show/laser_aim_windows.luau runs it through laseraims.
--
-- Polynomials (Poly) hold the coefficient of t^k at k + 1; their real roots come by bisection between the roots of the
-- derivative, so none is sampled. Trigonometric polynomials (Trig) in c = cos(turn) and s = sin(turn) hold the
-- coefficient of c^a s^b under key a * DEG + b; their roots come from the polynomial in t = tan(turn / 2).
-- Ellipses are axis-aligned in plan (a circle is one with rx = ry), a point on one at parameter a being
-- (cx + rx cos a, cy + ry sin a), the parameter the venue shapes place a target by (LaserVenueShapes' face and rim).
--
-- API:
--   LaserAimGeom.DEG                                   the Trig key's base
--   LaserAimGeom.wrap(a) -> number                     an angle wrapped into (-pi, pi]
--   LaserAimGeom.realRoots(p) -> { number }            every real root of a Poly
--   LaserAimGeom.trigMul(p, q), trigAdd(p, q, k), trigDerivative(p) -> Trig
--   LaserAimGeom.trigRoots(p, n) -> { number }         the turns where a Trig of degree n or less is zero (the half
--                                                      turn, t infinite, is the caller's candidate)
--   LaserAimGeom.linearTurns(a, b, k, out)             adds the turns where a cos(turn) + b sin(turn) = k to out
--   LaserAimGeom.ellipseStationary(e, px, py) -> { number }   the parameters where the squared plan distance from
--                                                      (px, py) round the ellipse is stationary, and the four axis ends
--   LaserAimGeom.ellipseAt(e, a) -> (x, y)
--   LaserAimGeom.ellipseNear(e, px, py) -> number      the plan distance to the ellipse's nearest point
--   LaserAimGeom.ellipseFarAhead(e, px, py, fx, fy) -> number   the plan distance to the ellipse's farthest point not
--                                                      behind the line through (px, py) square to (fx, fy)
--   LaserAimGeom.arcNear(e, px, py, a0, half) -> number   the plan distance to the nearest point of the ellipse's arc
--                                                      of parameters a0 - half to a0 + half: an end, or a stationary
--                                                      point on it
--   LaserAimGeom.slopeMax(slope, lens, fx, fy) -> number   the highest elevation, degrees, from the lens to a point of a
--                                                      slope (below) not behind the line through the lens square to
--                                                      (fx, fy)
-- A Slope is a band about (cx, cy) from radius rIn to rOut whose height rises evenly from zIn to zOut across it. Over the
-- band in front of the lens the elevation's tangent is (height - lens) / run, and it has no stationary point inside:
-- turning about the centre at one radius only changes the run, and along the radial through the lens the tangent is
-- monotone (the height and the run both linear in the radius). So its maximum lies on the region's edge: on each of the
-- band's two circles at the point nearest or farthest from the lens, or where the facing line crosses it; or on the
-- facing line through the lens, where (a + k rho) / lambda is stationary (rho the radius at lambda along the line):
-- rho = -k (a0 + b lambda) / a, squared a quadratic in lambda (slopeMax's comments); or at the lens itself, inside the
-- band. Every candidate is measured, so the maximum is exact.
-- Pure: no Roblox API. Allocation: each call builds its lists.
local LaserAimGeom = {}

local TURN = 2 * math.pi
LaserAimGeom.DEG = 4
local DEG = LaserAimGeom.DEG
-- a coefficient this share of a polynomial's largest is rounding of a zero
local COEF_EPS = 1e-12
-- bisection steps: far past the 53 bits of a double, so the loop ends where the interval stops shrinking
local BISECT_STEPS = 400
-- studs: a point this far behind a facing line, or off a band's edge, is on it (float rounding)
local PLAN_EPS = 1e-6
-- radians: a parameter this far past an arc's end is on it (float rounding)
local ARC_EPS = 1e-9

export type Poly = { number }
export type Trig = { [number]: number }
export type Ellipse = { cx: number, cy: number, rx: number, ry: number }
export type Slope = { cx: number, cy: number, rIn: number, rOut: number, zIn: number, zOut: number }
type Point = { x: number, y: number, z: number }

function LaserAimGeom.wrap(a: number): number
	local w = a % TURN
	return if w > math.pi then w - TURN else w
end

local function polyMul(a: Poly, b: Poly): Poly
	local out: Poly = table.create(#a + #b - 1, 0)
	for i, x in a do
		for j, y in b do
			out[i + j - 1] += x * y
		end
	end
	return out
end

local function polyAdd(into: Poly, p: Poly, k: number)
	for i, x in p do
		into[i] = (into[i] or 0) + k * x
	end
end

local function polyEval(p: Poly, t: number): number
	local v = 0
	for i = #p, 1, -1 do
		v = v * t + p[i]
	end
	return v
end

-- p with its rounding-zero top coefficients dropped; {} for a zero polynomial
local function trim(p: Poly): Poly
	local top = 0
	for _, x in p do
		top = math.max(top, math.abs(x))
	end
	local n = #p
	while n > 0 and math.abs(p[n]) <= top * COEF_EPS do
		n -= 1
	end
	return table.move(p, 1, n, 1, {})
end

local function bisect(p: Poly, a: number, b: number): number
	local fa = polyEval(p, a)
	for _ = 1, BISECT_STEPS do
		local m = (a + b) / 2
		if m == a or m == b then
			break
		end
		local fm = polyEval(p, m)
		if fm == 0 then
			return m
		end
		if (fm > 0) == (fa > 0) then
			a, fa = m, fm
		else
			b = m
		end
	end
	return (a + b) / 2
end

-- every real root of p: between consecutive roots of its derivative p is monotone, so each sign change there holds one
-- root, found by bisection; the outer ends are Cauchy's bound on the roots
function LaserAimGeom.realRoots(p: Poly): { number }
	p = trim(p)
	local n = #p
	if n <= 1 then
		return {}
	end
	if n == 2 then
		return { -p[1] / p[2] }
	end
	local d: Poly = {}
	for i = 2, n do
		d[i - 1] = (i - 1) * p[i]
	end
	local bound = 1
	for i = 1, n - 1 do
		bound = math.max(bound, 1 + math.abs(p[i] / p[n]))
	end
	local points = { -bound }
	for _, r in LaserAimGeom.realRoots(d) do
		if r > -bound and r < bound then
			table.insert(points, r)
		end
	end
	table.insert(points, bound)
	table.sort(points)
	local out: { number } = {}
	for k = 1, #points - 1 do
		local a, b = points[k], points[k + 1]
		local fa, fb = polyEval(p, a), polyEval(p, b)
		if fa == 0 then
			table.insert(out, a)
		elseif fa * fb < 0 then
			table.insert(out, bisect(p, a, b))
		end
	end
	if polyEval(p, points[#points]) == 0 then
		table.insert(out, points[#points])
	end
	return out
end

function LaserAimGeom.trigMul(p: Trig, q: Trig): Trig
	local out: Trig = {}
	for kp, x in p do
		for kq, y in q do
			local k = kp + kq
			out[k] = (out[k] or 0) + x * y
		end
	end
	return out
end

function LaserAimGeom.trigAdd(p: Trig, q: Trig, k: number): Trig
	local out: Trig = table.clone(p)
	for key, y in q do
		out[key] = (out[key] or 0) + k * y
	end
	return out
end

function LaserAimGeom.trigDerivative(p: Trig): Trig
	-- d(c^a s^b) = -a c^(a-1) s^(b+1) + b c^(a+1) s^(b-1)
	local out: Trig = {}
	for key, x in p do
		local a, b = key // DEG, key % DEG
		if a > 0 then
			local k = (a - 1) * DEG + b + 1
			out[k] = (out[k] or 0) - a * x
		end
		if b > 0 then
			local k = (a + 1) * DEG + b - 1
			out[k] = (out[k] or 0) + b * x
		end
	end
	return out
end

local function power(p: Poly, n: number): Poly
	local out: Poly = { 1 }
	for _ = 1, n do
		out = polyMul(out, p)
	end
	return out
end

-- with t = tan(turn / 2), c = (1 - t^2) / (1 + t^2) and s = 2t / (1 + t^2), so (1 + t^2)^n p is a polynomial in t
function LaserAimGeom.trigRoots(p: Trig, n: number): { number }
	local q: Poly = {}
	for key, x in p do
		local a, b = key // DEG, key % DEG
		local term = polyMul(polyMul(power({ 1, 0, -1 }, a), power({ 0, 2 }, b)), power({ 1, 0, 1 }, n - a - b))
		polyAdd(q, term, x)
	end
	local out: { number } = {}
	for _, t in LaserAimGeom.realRoots(q) do
		table.insert(out, 2 * math.atan(t))
	end
	return out
end

function LaserAimGeom.linearTurns(a: number, b: number, k: number, out: { number })
	local r = math.sqrt(a * a + b * b)
	if r <= 0 or math.abs(k) > r then
		return
	end
	local phase, spread = math.atan2(b, a), math.acos(k / r)
	table.insert(out, phase + spread)
	table.insert(out, phase - spread)
end

function LaserAimGeom.ellipseStationary(e: Ellipse, px: number, py: number): { number }
	local ax, ay = e.cx - px, e.cy - py
	local dist: Trig = {
		[0] = ax * ax + ay * ay,
		[DEG] = 2 * ax * e.rx,
		[1] = 2 * ay * e.ry,
		[2 * DEG] = e.rx * e.rx,
		[2] = e.ry * e.ry,
	}
	local out = LaserAimGeom.trigRoots(LaserAimGeom.trigDerivative(dist), 2)
	for _, a in { 0, math.pi / 2, math.pi, -math.pi / 2 } do
		table.insert(out, a)
	end
	return out
end

function LaserAimGeom.ellipseAt(e: Ellipse, a: number): (number, number)
	return e.cx + e.rx * math.cos(a), e.cy + e.ry * math.sin(a)
end

local function planDistance(x: number, y: number, px: number, py: number): number
	return math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
end

function LaserAimGeom.ellipseNear(e: Ellipse, px: number, py: number): number
	local best = math.huge
	for _, a in LaserAimGeom.ellipseStationary(e, px, py) do
		local x, y = LaserAimGeom.ellipseAt(e, a)
		best = math.min(best, planDistance(x, y, px, py))
	end
	return best
end

-- a stationary point in front, or where the ellipse crosses the facing line
function LaserAimGeom.ellipseFarAhead(e: Ellipse, px: number, py: number, fx: number, fy: number): number
	local angles = LaserAimGeom.ellipseStationary(e, px, py)
	LaserAimGeom.linearTurns(e.rx * fx, e.ry * fy, -((e.cx - px) * fx + (e.cy - py) * fy), angles)
	local best = 0
	for _, a in angles do
		local x, y = LaserAimGeom.ellipseAt(e, a)
		if (x - px) * fx + (y - py) * fy >= -PLAN_EPS then
			best = math.max(best, planDistance(x, y, px, py))
		end
	end
	return best
end

function LaserAimGeom.arcNear(e: Ellipse, px: number, py: number, a0: number, half: number): number
	local angles = LaserAimGeom.ellipseStationary(e, px, py)
	table.insert(angles, a0 - half)
	table.insert(angles, a0 + half)
	local best = math.huge
	for _, a in angles do
		if math.abs(LaserAimGeom.wrap(a - a0)) <= half + ARC_EPS then
			local x, y = LaserAimGeom.ellipseAt(e, a)
			best = math.min(best, planDistance(x, y, px, py))
		end
	end
	return best
end

-- the slope's candidates on the facing line through the lens, one way along (vx, vy): with (ox, oy) the lens from the
-- centre, a0 = ox^2 + oy^2, b = (ox, oy) . v, the radius at lambda is rho = sqrt(a0 + 2 b lambda + lambda^2), and with
-- the slope's rise k and a = zIn - k rIn - lens, (a + k rho) / lambda is stationary where k lambda rho' = a + k rho, so
-- rho = -k (a0 + b lambda) / a; squared: (a^2 - k^2 b^2) lambda^2 + 2 b (a^2 - k^2 a0) lambda + a0 (a^2 - k^2 a0) = 0
local function lineCandidates(s: Slope, lens: Point, vx: number, vy: number, out: { { number } })
	local k = (s.zOut - s.zIn) / (s.rOut - s.rIn)
	local ox, oy = lens.x - s.cx, lens.y - s.cy
	local a0, b = ox * ox + oy * oy, ox * vx + oy * vy
	local a = s.zIn - k * s.rIn - lens.z
	local a2, k2 = a * a, k * k
	for _, lambda in LaserAimGeom.realRoots({ a0 * (a2 - k2 * a0), 2 * b * (a2 - k2 * a0), a2 - k2 * b * b }) do
		if lambda > 0 then
			table.insert(out, { lens.x + lambda * vx, lens.y + lambda * vy })
		end
	end
end

function LaserAimGeom.slopeMax(s: Slope, lens: Point, fx: number, fy: number): number
	local ox, oy = lens.x - s.cx, lens.y - s.cy
	local points: { { number } } = { { lens.x, lens.y } }
	-- each of the band's circles: its nearest and farthest points to the lens, and where the facing line crosses it
	for _, r in { s.rIn, s.rOut } do
		local angles = { math.atan2(oy, ox), math.atan2(oy, ox) + math.pi }
		LaserAimGeom.linearTurns(r * fx, r * fy, ox * fx + oy * fy, angles)
		for _, a in angles do
			table.insert(points, { s.cx + r * math.cos(a), s.cy + r * math.sin(a) })
		end
	end
	lineCandidates(s, lens, -fy, fx, points)
	lineCandidates(s, lens, fy, -fx, points)
	local best = -math.huge
	for _, q in points do
		local x, y = q[1], q[2]
		local r = planDistance(x, y, s.cx, s.cy)
		local ahead = (x - lens.x) * fx + (y - lens.y) * fy >= -PLAN_EPS
		if ahead and r >= s.rIn - PLAN_EPS and r <= s.rOut + PLAN_EPS then
			local z = s.zIn + (r - s.rIn) / (s.rOut - s.rIn) * (s.zOut - s.zIn)
			best = math.max(best, math.deg(math.atan2(z - lens.z, planDistance(x, y, lens.x, lens.y))))
		end
	end
	return best
end

return table.freeze(LaserAimGeom)
