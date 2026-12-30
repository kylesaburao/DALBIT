--!strict
-- A02 and A03 in upper GUST metres. The arrival slab stops at the four
-- outer core faces. The west balcony guards return onto the domestic lift
-- jambs, leaving a clear threshold. Build before the Building move.
local N = require("./ResidenceNative")
local Kit, P, L = N.Kit, N.P, N.Plan
local S, R, C, A = L.Stair, L.Ring, L.Core, L.Arrival
local M, D = N.MetresPerStud, Kit.Detail
local SHOE = D.SHOE_D * M
local RAIL_V = S.clearHalfV + SHOE / 2
local LINE = D.BRASS_LINE_D * M
local STONE = D.FINISH_T * M
local GUARD = R.guardTop - A
local GLASS_TOP = GUARD - D.CAP_RAIL_H * M - LINE
local PLUMB = table.freeze({ abut = 0, across = Kit.Joint.UP })
local ENDS = table.freeze({ start = PLUMB, finish = PLUMB })
-- A domestic half-riser gives a close rhythm on the short ceremonial flights.
local RISE = Kit.Plan.STAIR_RISER * M / 2
local Steps = {}

type Band = { name: string, lo: number, hi: number, width: number, finish: N.Finish }
type Point = { number }

local GLASS: Band =
	table.freeze({ name = "Smoke", lo = D.SHOE_H * M, hi = GLASS_TOP, width = D.GLASS_T * M, finish = P.SmokedBronze })
local BANDS: { Band } = table.freeze({
	{ name = "Channel", lo = 0, hi = D.SHOE_H * M, width = SHOE, finish = P.Fin },
	GLASS,
	{ name = "Diffuser", lo = GLASS_TOP, hi = GLASS_TOP + LINE, width = D.GLASS_T * M, finish = P.Glow },
	{ name = "CapRail", lo = GLASS_TOP + LINE, hi = GUARD, width = D.CAP_RAIL_W * M, finish = P.Brass },
})

-- Carry each course round the same corners. The stair newels and the
-- domestic pocket are reserved before placing the balcony guards.
local function edge(m: Model, side: number)
	local x, y = R.halfU - SHOE / 2, R.halfV - SHOE / 2
	local stop = side * S.halfV
	local points: { Point } = {}
	local function turn(u: number, v: number)
		local a, b = N.xyz(u, v, A)
		table.insert(points, { a, b })
	end
	local function course(name: string, lo: number, hi: number, width: number, finish: N.Finish)
		local _, _, z0 = N.xyz(0, 0, lo)
		local _, _, z1 = N.xyz(0, 0, hi)
		Kit.run(m, name, points, { across = width / M, z0 = z0, z1 = z1 }, finish)
	end
	local function guard()
		for _, b in BANDS do
			course(b.name, A + b.lo, A + b.hi, b.width, b.finish)
		end
		course("SoffitWash", R.bottom - LINE, R.bottom, LINE, P.Glow)
	end
	turn(-x, stop)
	if side < 0 then
		local r = L.Domestic
		local near, far = r.v1 - SHOE / 2, r.v0 + SHOE / 2
		turn(-x, near)
		turn(r.u1, near)
		guard()
		points = {}
		turn(r.u1, far)
		turn(-x, far)
	end
	turn(-x, side * y)
	turn(x, side * y)
	turn(x, stop)
	guard()
end

local function balcony(parent: Instance)
	local m, flush = Kit.chunk("Balcony")
	-- Stone wears over a bronze reveal and a deep graphite edge.
	local function plate(u: number, v: number, u1: number, v1: number)
		N.box(m, "Edge", u, v, R.bottom, u1, v1, A - STONE - LINE, P.BlackStone)
		N.box(m, "Reveal", u, v, A - STONE - LINE, u1, v1, A - STONE, P.Fin)
		N.box(m, "Walk", u, v, A - STONE, u1, v1, A, P.Stone)
	end
	local r = L.Domestic
	plate(r.u1, r.v0, -R.halfU, r.v1)
	for _, s in { -1, 1 } do
		plate(-R.halfU, s * C.halfV, R.halfU, s * R.halfV)
		plate(s * C.halfU, -C.halfV, s * R.halfU, C.halfV)
		-- The full-depth string seats against a return back to the core.
		N.box(m, "Haunch", s * C.halfU, -S.halfV, A - S.stringDepth, s * R.halfU, S.halfV, R.bottom, P.Paving)
		for _, hand in { -1, 1 } do
			N.box(
				m,
				"Newel",
				s * (R.halfU - SHOE),
				hand * S.clearHalfV,
				A,
				s * R.halfU,
				hand * S.halfV,
				R.guardTop,
				P.Fin
			)
		end
		edge(m, s)
	end
	Kit.structural(m)
	flush(parent)
end

-- A section through a flight. Cut every layer on the same two vertical
-- planes, so the glass, grips and string courses also fit a level landing.
local function span(m: Model, u: number, high: number, u1: number, low: number, v: number, b: Band)
	local delta = (b.hi + b.lo) / 2
	local p = { N.xyz(u, v, high + delta) }
	local q = { N.xyz(u1, v, low + delta) }
	local slope = (high - low) / (u1 - u)
	local across = (b.hi - b.lo) / math.sqrt(1 + slope * slope)
	Kit.run(m, b.name, { p, q }, {
		across = across / M,
		depth = b.width / M,
		normal = { q[2] - p[2], p[1] - q[1], 0 },
	}, b.finish, ENDS)
end

-- Clip the waist at finished G. A triangular stone foot takes the last
-- section of the rake from full depth to the floor without burying a slab.
local function waist(m: Model, u: number, high: number, u1: number, low: number)
	local depth = S.stringDepth
	if low == 0 then
		local foot = u1
		u1 = foot + (u - foot) * depth / high
		low = depth
		local middle = (foot + u1) / 2
		N.boxAt(
			m,
			"Foot",
			middle,
			0,
			depth / 2,
			S.halfV * 2,
			math.abs(foot - u1),
			depth,
			-math.sign(foot) * 90,
			P.Paving,
			{ className = "WedgePart" }
		)
	end
	span(m, u, high, u1, low, 0, { name = "String", lo = -depth, hi = 0, width = S.halfV * 2, finish = P.Paving })
end

local function flight(m: Model, u: number, high: number, u1: number, low: number)
	waist(m, u, high, u1, low)
	local n = math.ceil((high - low) / RISE)
	local lip = math.sign(u1 - u) * LINE
	local start, h = u, high
	for i = 1, n do
		local front = u + (u1 - u) * i / n
		local below = high + (low - high) * i / n
		local v = S.clearHalfV
		N.box(m, "Tread", start, -v, below, front - lip, v, h, P.Stone)
		N.box(m, "Riser", front - lip, -v, below, front, v, h - LINE, P.Fin)
		N.box(m, "Nosing", front - lip, -v, h - LINE, front, v, h, P.Brass)
		start, h = front, below
	end
end

local function landing(m: Model, a: number, b: number, s: number)
	local v, h = S.clearHalfV, S.landingH
	local foot, endFoot = s * S.pierStartU, s * S.pierEndU
	local plinth = D.SHOE_H * M
	N.box(m, "Plinth", foot, -v, 0, endFoot, v, plinth, P.BlackStone)
	N.box(m, "Pier", foot, -v, plinth, endFoot, v, S.pierTop - STONE, P.Paving)
	N.box(m, "Bearing", foot, -v, S.pierTop - STONE, endFoot, v, S.pierTop, P.Fin)
	N.box(m, "LandingSlab", a, -v, S.pierTop, b, v, h - STONE, P.Paving)
	N.box(m, "Rest", a, -v, h - STONE, b, v, h, P.Stone)
	for _, hand in { -1, 1 } do
		N.box(m, "Cheek", a, hand * v, h - S.stringDepth, b, hand * S.halfV, h, P.Paving)
	end
end

local function stair(parent: Instance, s: number)
	local m, flush = Kit.chunk(if s < 0 then "WestStair" else "EastStair")
	local head, foot = s * R.halfU, s * S.footU
	local a, b, h = s * S.landingStartU, s * S.landingEndU, S.landingH
	flight(m, head, A, a, h)
	landing(m, a, b, s)
	flight(m, b, h, foot, 0)
	for _, v in { -RAIL_V, RAIL_V } do
		for _, band in BANDS do
			-- Return the bronze newel down the first pair of treads. The
			-- sloping glass terminates in its own plane on that solid end.
			if band == GLASS then
				local portion = 2 / math.ceil((A - h) / RISE)
				local endU, endH = head + (a - head) * portion, A + (h - A) * portion
				span(
					m,
					head,
					A,
					endU,
					endH,
					v,
					{ name = "Return", lo = band.lo, hi = band.hi, width = SHOE, finish = P.Fin }
				)
				span(m, endU, endH, a, h, v, band)
			else
				span(m, head, A, a, h, v, band)
			end
			span(m, a, h, b, h, v, band)
			span(m, b, h, foot, 0, v, band)
		end
	end
	Kit.structural(m)
	flush(parent)
end

function Steps.build(parent: Instance)
	balcony(parent)
	stair(parent, -1)
	stair(parent, 1)
end

return table.freeze(Steps)
