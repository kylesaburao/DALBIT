--!strict
-- The arrival balcony in upper GUST metres. Each guard runs between
-- the two stair newels. Build before placing the residence on its frame.
-- prepare(root, frame, backup) surveys an installed bridge and returns
-- the operation to replace its returns with the continuous west guard.
-- handrail builds a decorative band above the guard in construction
-- coordinates. Its two heights are plumb distances above the cap in metres.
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
-- A half-riser gives a close rhythm on the short ceremonial flights.
local RISE = Kit.Plan.STAIR_RISER * M / 2
local Steps = {}

export type Band = { name: string, lo: number, hi: number, width: number, finish: N.Finish }
type Point = { number }

local GLASS: Band =
	table.freeze({ name = "Smoke", lo = D.SHOE_H * M, hi = GLASS_TOP, width = D.GLASS_T * M, finish = P.SmokedBronze })
local BANDS: { Band } = table.freeze({
	{ name = "Channel", lo = 0, hi = D.SHOE_H * M, width = SHOE, finish = P.Fin },
	GLASS,
	{ name = "Diffuser", lo = GLASS_TOP, hi = GLASS_TOP + LINE, width = D.GLASS_T * M, finish = P.Glow },
	{ name = "CapRail", lo = GLASS_TOP + LINE, hi = GUARD, width = D.CAP_RAIL_W * M, finish = P.Brass },
})

local BALCONY, STEPS = "Balcony", "Steps"
local WEST, EAST = "WestStair", "EastStair"
local X, Y = R.halfU - SHOE / 2, R.halfV - SHOE / 2
local WASH: Band = table.freeze({
	name = "SoffitWash",
	lo = R.bottom - LINE - A,
	hi = R.bottom - A,
	width = LINE,
	finish = P.Glow,
})
local COURSES = table.clone(BANDS)
table.insert(COURSES, WASH)
table.freeze(COURSES)
local PLATE = table.freeze({
	{ name = "Edge", lo = R.bottom, hi = A - STONE - LINE, finish = P.BlackStone },
	{ name = "Reveal", lo = A - STONE - LINE, hi = A - STONE, finish = P.Fin },
	{ name = "Walk", lo = A - STONE, hi = A, finish = P.Stone },
})

local function turn(u: number, v: number): Point
	local a, b = N.xyz(u, v, A)
	return { a, b }
end

local function path(side: number, endAt: number?): { Point }
	local stop = side * (endAt or S.halfV)
	return { turn(-X, stop), turn(-X, side * Y), turn(X, side * Y), turn(X, stop) }
end

local function section(b: Band)
	local _, _, z0 = N.xyz(0, 0, A + b.lo)
	local _, _, z1 = N.xyz(0, 0, A + b.hi)
	return { across = b.width / M, z0 = z0, z1 = z1 }
end

local function balcony(parent: Instance)
	local m, flush = Kit.chunk(BALCONY)
	local function plate(u: number, v: number, u1: number, v1: number)
		for _, layer in PLATE do
			N.box(m, layer.name, u, v, layer.lo, u1, v1, layer.hi, layer.finish)
		end
	end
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
		local points = path(s)
		for _, b in COURSES do
			Kit.run(m, b.name, points, section(b), b.finish)
		end
	end
	Kit.structural(m)
	flush(parent)
end

local function axis(v: Point): Vector3
	return Vector3.new(v[1], v[3], -v[2])
end

-- The terminal corner of the second run stays in place. Include its
-- through course in the survey path so the planner cuts the return
-- exactly as it meets that corner, but select only the first two members.
local function bridge(frame: CFrame, expect: (string, CFrame, Vector3) -> ())
	local r = L.WestInfill
	for _, layer in PLATE do
		local centre = N.cf((r.u1 - R.halfU) / 2, (r.v0 + r.v1) / 2, (layer.lo + layer.hi) / 2)
		local size = Vector3.new(-R.halfU - r.u1, layer.hi - layer.lo, r.v1 - r.v0) / M
		expect(layer.name, frame * centre, size)
	end
	local near, far = r.v1 - SHOE / 2, r.v0 + SHOE / 2
	local south = path(-1)
	local runs = {
		{ south[1], turn(-X, near), turn(r.u1, near) },
		{ turn(r.u1, far), turn(-X, far), south[2], south[3], south[4] },
	}
	for _, points in runs do
		for _, b in COURSES do
			local specs = Kit.Joint.plan(points, section(b))
			for i = 1, 2 do
				local spec = specs[i]
				local p, d = spec.centre, spec.size
				local cf = CFrame.fromMatrix(Kit.world(p[1], p[2], p[3]), axis(spec.x), axis(spec.y))
				expect(b.name, frame * cf, Vector3.new(d[1], d[2], d[3]))
			end
		end
	end
end

function Steps.prepare(root: Instance, frame: CFrame, backup: Instance): () -> ()
	assert(
		root.Name == Kit.Residence.Root and #backup:GetChildren() == 0,
		"ResidenceSteps: expected residence and empty backup"
	)
	local steps = assert(root:FindFirstChild(STEPS), "ResidenceSteps: missing stairs")
	local parent = assert(steps:FindFirstChild(BALCONY), "ResidenceSteps: missing ring")
	local removed: { [BasePart]: boolean } = {}
	local Shell = require("./ResidenceShell")
	bridge(frame, Shell.survey(parent, true, removed))
	return function()
		assert(#backup:GetChildren() == 0, "ResidenceSteps: occupied archive")
		for part in removed do
			part.Parent = backup
		end
		-- The west course owns the corner in the joint planner's butt join.
		-- Stop at the outer edge of the retained south member for each width.
		local south = path(-1)
		for _, b in COURSES do
			local s = section(b)
			local opts = { finish = { extend = s.across / 2 } }
			local parts = Kit.run(parent, b.name, { south[1], south[2] }, s, b.finish, opts)
			for _, part in parts do
				part.CFrame = frame * part.CFrame
				Kit.structural(part)
			end
		end
	end
end

-- A section through a flight. Cut every layer on the same two vertical
-- planes, so the glass, grips and string courses also fit a level landing.
local function span(m: Model, u: number, high: number, u1: number, low: number, v: number, b: Band)
	local delta = (b.hi + b.lo) / 2
	local p = { N.xyz(u, v, high + delta) }
	local q = { N.xyz(u1, v, low + delta) }
	local slope = (high - low) / (u1 - u)
	local across = (b.hi - b.lo) / math.sqrt(1 + slope * slope)
	return Kit.run(m, b.name, { p, q }, {
		across = across / M,
		depth = b.width / M,
		normal = { q[2] - p[2], p[1] - q[1], 0 },
	}, b.finish, ENDS)
end

-- Carry each layer through both rake changes on the cap's plumb cuts.
-- At the newel, the level run turns over the centre of the post and
-- meets the top flight on its outer face.
function Steps.handrail(parent: Model, stairName: string, band: Band)
	local b = table.clone(band)
	b.lo += GUARD
	b.hi += GUARD
	local function trim(parts: { BasePart })
		for _, part in parts do
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = false
		end
	end
	for _, side in { -1, 1 } do
		if stairName == BALCONY then
			local points = path(side, RAIL_V)
			table.insert(points, 1, turn(-R.halfU, side * RAIL_V))
			table.insert(points, turn(R.halfU, side * RAIL_V))
			trim(Kit.run(parent, b.name, points, section(b), b.finish, { through = { [#points - 1] = "out" } }))
		else
			assert(stairName == WEST or stairName == EAST, "ResidenceSteps: unknown stair")
			local s = if stairName == WEST then -1 else 1
			local a, z, v = s * S.landingStartU, s * S.landingEndU, side * RAIL_V
			trim(span(parent, s * R.halfU, A, a, S.landingH, v, b))
			trim(span(parent, a, S.landingH, z, S.landingH, v, b))
			trim(span(parent, z, S.landingH, s * S.footU, 0, v, b))
		end
	end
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
	local m, flush = Kit.chunk(if s < 0 then WEST else EAST)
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
