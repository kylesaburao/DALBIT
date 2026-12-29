--!strict
-- Suspended circulation and floors only. Rooms owns enclosures and cradle
-- rods, Frame the roof pickups. Native locates every member in upper GUST.
local N = require("./DataCentreNative")
local D = require("./DataCentreKitDecks")
local Layout = require("./DataCentreDeckLayout")
local Frame = require("./DataCentreKitFrame")
local A, P, K = N.Plan, N.P, N.Kit
local L = A.walkwayLevels
local TOP, BASE = L.top, L.lowest
local APRON, SHAFT = K.DataCentre.LocalApron, K.DataCentre.LocalShaft
local METRE = N.MetresPerStud
local WIDTH = A.landing[3] - A.landing[1]
local EDGE = (WIDTH - L.net) / 2
local DECOR = table.freeze({ decor = true })
local Decks = {}
type Rect = Layout.Rect
type Edge = Layout.Edge

-- Local s follows the long edge, t crosses the deck. The catch plate
-- supplies continuous collision without giving individual bars a hitbox.
local function promenade(parent: Instance, r: Rect)
	local alongU = r[3] - r[1] >= r[4] - r[2]
	local length, width = r[3] - r[1], r[4] - r[2]
	if not alongU then
		length, width = width, length
	end
	local inset = D.Grating
	local function strip(
		name: string,
		s: number,
		t: number,
		z: number,
		ds: number,
		dt: number,
		h: number,
		finish: typeof(P.Grate),
		decor: boolean
	)
		local u, v = if alongU then s else t, if alongU then t else s
		N.boxAt(
			parent,
			name,
			r[1] + u + (if alongU then inset else 0),
			r[2] + v + (if alongU then 0 else inset),
			z,
			ds,
			dt,
			h,
			if alongU then 0 else 90,
			finish,
			if decor then DECOR else nil
		)
	end
	if width <= D.Grating * 2 or length <= WIDTH then
		N.box(parent, "Threshold", r[1], r[2], BASE, r[3], r[4], TOP, P.Stainless)
		return
	end
	-- Solid bearing plates close each grate at a transverse walk or a turn.
	for _, start in { 0, length - inset } do
		strip("Bearing", start - inset / 2, width / 2, (TOP + BASE) / 2, inset, width, TOP - BASE, P.Stainless, false)
	end
	length -= 2 * inset
	strip("Spine", length / 2, width / 2, TOP - D.Plate / 2, length, width - 2 * D.Grating, D.Plate, P.Stainless, false)
	local count = math.ceil(length / D.Pitch)
	for _, offset in { 0, width - D.Grating } do
		local t = offset + D.Grating / 2
		strip("Catch", length / 2, t, TOP - D.Bar / 2, length, D.Grating, D.Bar, P.Invisible, false)
		for i = 1, count do
			strip("Grate", (i - 0.5) * length / count, t, TOP - D.Bar / 2, D.Bar, D.Grating, D.Bar, P.Grate, true)
		end
		for _, frac in { 1 / 3, 2 / 3 } do
			strip(
				"Tie",
				length / 2,
				offset + D.Grating * frac,
				TOP - D.Bar - D.Tie / 2,
				length,
				D.Tie,
				D.Tie,
				P.Stainless,
				true
			)
		end
		for _, dt in { EDGE / 2, D.Grating - EDGE / 2 } do
			strip(
				"Stringer",
				length / 2,
				offset + dt,
				(BASE + TOP - D.Bar) / 2,
				length,
				EDGE,
				TOP - D.Bar - BASE,
				P.Grate,
				true
			)
		end
	end
end

local function guard(parent: Instance, e: Edge)
	local center = (e.lo + e.hi) / 2
	local line = e.line + e.inward * EDGE / 2
	local u, v = if e.alongU then center else line, if e.alongU then line else center
	local yaw = if e.alongU then 0 else 90
	local length = e.hi - e.lo
	local low, high = TOP + D.Ferrule, L.handrail - D.Cap
	N.boxAt(parent, "Shoe", u, v, (TOP + low) / 2, length, EDGE, low - TOP, yaw, P.Grate)
	N.boxAt(parent, "Guard", u, v, (low + high) / 2, length, D.Glass, high - low, yaw, P.Glass)
	N.boxAt(parent, "Rail", u, v, (high + L.handrail) / 2, length, D.Cap, D.Cap, yaw, K.Finish.CapRail)
end

-- Butt both guard runs against a common post at each turn. For an
-- inside corner the post occupies the return beyond the two edge ends.
local function perimeter(parent: Instance, edges: { Edge })
	for _, e in edges do
		local run = table.clone(e)
		for _, other in edges do
			if e.alongU == other.alongU then
				continue
			end
			if e.line ~= other.lo and e.line ~= other.hi then
				continue
			end
			if other.line ~= e.lo and other.line ~= e.hi then
				continue
			end
			if e.alongU then
				N.boxAt(
					parent,
					"Corner",
					other.line + other.inward * EDGE / 2,
					e.line + e.inward * EDGE / 2,
					(TOP + L.handrail) / 2,
					EDGE,
					EDGE,
					L.handrail - TOP,
					0,
					P.Grate
				)
			end
			if other.line == e.lo and other.inward == 1 then
				run.lo += EDGE
			end
			if other.line == e.hi and other.inward == -1 then
				run.hi -= EDGE
			end
		end
		if run.hi > run.lo then
			guard(parent, run)
		end
	end
end

local function pin(parent: Instance, u: number, v: number)
	N.cylinder(parent, "Suspension", u, v, BASE, A.heights.trusses[1] + Frame.PinSeat, D.PinRadius, P.Stainless, DECOR)
	for _, z in { BASE, L.handrail } do
		N.cylinder(parent, "Socket", u, v, z, z + D.Ferrule, EDGE / 2, P.Brass, DECOR)
	end
end

-- Set the rod inside its edge. Cafe corner pins are projected to the
-- nearest corner of the actual pan, including on the rotated cafe plans.
local function suspension(parent: Instance, edges: { Edge }, cafes: { Rect })
	for _, point in A.walkwayPins do
		local u, v = point[1], point[2]
		if v == SHAFT[2] and u >= SHAFT[1] and u <= SHAFT[3] then
			continue
		end
		for _, r in cafes do
			for _, x in { r[1], r[3] } do
				for _, y in { r[2], r[4] } do
					if math.abs(u - x) < EDGE and math.abs(v - y) < EDGE then
						u = x + (if x == r[1] then EDGE else -EDGE) / 2
						v = y + (if y == r[2] then EDGE else -EDGE) / 2
					end
				end
			end
		end
		for _, e in edges do
			local s, t = if e.alongU then u else v, if e.alongU then v else u
			if s >= e.lo and s <= e.hi and t == e.line then
				if e.alongU then
					v += EDGE / 2 * e.inward
				else
					u += EDGE / 2 * e.inward
				end
			end
		end
		pin(parent, u, v)
	end
	for _, u in { APRON[1] + EDGE / 2, APRON[3] - EDGE / 2 } do
		pin(parent, u, APRON[4] - EDGE / 2)
	end
end

local function cradle(parent: Instance)
	local r = A.room
	local bottom, upper = A.heights.room[1], TOP - D.Plate
	N.box(parent, "Operations", r[1], r[2], upper, r[3], r[4], TOP, P.Stone)
	local ends: { number } = {}
	for _, pair in { 1, 3 } do
		local hanger = A.hangers[pair]
		local v = (hanger[2] + hanger[4]) / 2
		local inner = v + (if pair == 1 then 1 else -1) * D.Bearing / 2
		table.insert(ends, inner)
		N.box(
			parent,
			"CrossHead",
			r[1],
			v - D.Bearing / 2,
			bottom,
			r[3],
			v + D.Bearing / 2,
			A.heights.bridges[1],
			P.Grate,
			DECOR
		)
	end
	for _, u in { r[1] + D.Bearing / 2, r[3] - D.Bearing / 2 } do
		for _, h in { bottom + D.Bearing / 2, upper - D.Bearing / 2 } do
			N.segment(parent, "Chord", u, ends[1], h, u, ends[2], h, D.Bearing, P.Grate, DECOR)
		end
		local bay = (ends[2] - ends[1]) / D.WebBays
		local path = {}
		for i = 0, D.WebBays do
			local h = if i % 2 == 0 then bottom + D.Bearing else upper - D.Bearing
			table.insert(path, { N.xyz(u, ends[1] + bay * i, h) })
		end
		K.run(parent, "Web", path, { across = D.Ferrule / METRE, depth = D.Ferrule / METRE }, P.Stainless, DECOR)
	end
end

-- The core face is the hypotenuse. A horizontal wedge fills exactly
-- between the last rectangular strip and the turned lobby sill.
local function bridge(parent: Instance)
	local points = A.northLanding
	local left, right = points[#points], points[#points - 1]
	local base = A.heights.bridges[1]
	local function slab(u: number, v: number, x: number, y: number)
		N.box(parent, "Apron", u, v, base, x, y, TOP, P.Stainless)
	end
	slab(points[1][1], points[1][2], points[2][1], points[3][2])
	slab(points[5][1], points[5][2], points[6][1], points[4][2])
	slab(left[1], points[3][2], right[1], left[2])
	local u, v = (left[1] + right[1]) / 2, (left[2] + right[2]) / 2
	local corner = Instance.new("WedgePart")
	corner.Name = "Sill"
	corner.Size = Vector3.new(TOP - base, right[2] - left[2], right[1] - left[1]) / METRE
	-- Wedge back (+Z) at +U, raised toward +V from the straight joint.
	corner.CFrame = N.cf(u, v, (base + TOP) / 2, 90) * CFrame.Angles(0, 0, -math.pi / 2)
	K.finish(corner, P.Stainless)
	corner.Parent = parent
	for _, p in { left, right } do
		local inward = if p == left then 1 else -1
		guard(parent, { alongU = false, line = p[1], lo = points[1][2], hi = p[2], inward = inward })
		local x = p[1] + inward * D.Bearing / 2
		N.boxAt(
			parent,
			"BridgeSeat",
			x,
			points[1][2] + D.Bearing / 2,
			base - D.Bearing / 2,
			D.Bearing,
			D.Bearing,
			D.Bearing,
			0,
			P.Grate,
			DECOR
		)
	end
	guard(parent, { alongU = true, line = points[3][2], lo = points[3][1], hi = points[4][1], inward = 1 })
end

local function flight(parent: Instance, f: Layout.Flight)
	local run, rise = f.finish - f.start, f.top - f.bottom
	local length = math.sqrt(run * run + rise * rise)
	local width = A.stairs[4] - A.stairs[2]
	local v = (A.stairs[2] + A.stairs[4]) / 2
	local slope = CFrame.Angles(0, 0, -math.atan(rise / run))
	-- One ramp per flight through the nosings. Feet never hit a riser lip.
	local step = rise / f.steps
	local going = run / f.steps
	local center = (f.start + f.finish) / 2
	local height = (f.top + f.bottom - D.Bar) / 2
	local ramp = N.boxAt(parent, "Slope", center, v, height, length, width, D.Bar, 0, P.Invisible)
	ramp.CFrame = N.cf(center, v, height) * slope
	for i = 1, f.steps do
		local h = f.top - (i - 0.5) * step
		local x = f.start + (i - 0.5) * going
		local depth = math.min(step, h)
		N.boxAt(parent, "Tread", x, v, h - depth / 2, math.abs(going), width - 2 * EDGE, depth, 0, P.Grate, DECOR)
		N.boxAt(
			parent,
			"Nosing",
			x + going / 2 - math.sign(going) * D.Bar / 2,
			v,
			h + D.Tie / 2,
			D.Bar,
			width - 2 * EDGE,
			D.Tie,
			0,
			P.Stainless,
			DECOR
		)
	end
	for _, y in { A.stairs[2] + EDGE / 2, A.stairs[4] - EDGE / 2 } do
		N.tube(parent, "Waist", f.start, y, f.top - step, f.finish, y, f.bottom - step, EDGE / 2, P.Grate, DECOR)
	end
end

-- The newel closes the return at the promenade. Stop the glass on a
-- vertical face at both ends so that the rest meets the two slopes flush.
local function stairGuard(parent: Instance, upper: Layout.Flight, lower: Layout.Flight, v: number)
	local dir = math.sign(upper.finish - upper.start)
	local s = A.stairs
	local edge = if v < s[2] + EDGE then s[2] else s[4]
	local outer = edge
	for _, r in A.walkwayDecks do
		if r[4] == edge and r[3] == A.landing[3] then
			outer = r[2]
		end
	end
	local path = Layout.guardPath(upper, lower, D.Newel)
	N.box(
		parent,
		"LandingPost",
		upper.start,
		outer,
		path[1][2] - D.Plate,
		upper.start + dir * D.Newel,
		v + math.sign(v - edge) * EDGE / 2,
		L.handrail,
		P.Stainless
	)
	local rail = L.handrail - TOP
	local points = {}
	local plumb = { abut = 0, across = K.Joint.UP }
	local ends = { start = plumb, finish = plumb }
	for i, p in path do
		table.insert(points, { N.xyz(p[1], v, p[2] + rail) })
		if i == 1 then
			continue
		end
		local prev = path[i - 1]
		local slope = (p[2] - prev[2]) / (p[1] - prev[1])
		local cosine = 1 / math.sqrt(1 + slope * slope)
		local x, y = N.xyz(p[1], v, 0)
		local x1, y1 = N.xyz(prev[1], v, 0)
		local high = rail - D.Cap / 2
		local glass = { { N.xyz(prev[1], v, prev[2] + high / 2) }, { N.xyz(p[1], v, p[2] + high / 2) } }
		K.run(
			parent,
			"StairGlass",
			glass,
			{ across = high * cosine / METRE, depth = D.Glass / METRE, normal = { y1 - y, x - x1, 0 } },
			P.Glass,
			ends
		)
	end
	K.run(parent, "Handrail", points, { across = D.Cap / METRE, depth = D.Cap / METRE }, K.Finish.CapRail, ends)
end

local function stairs(parent: Instance)
	local s = A.stairs
	local flights = Layout.flights(A.landing, s, TOP, K.Plan.STAIR_RISER * METRE, K.Plan.CLEAR_AISLE * METRE)
	for i, f in flights do
		flight(parent, f)
		if i % 2 == 0 then
			local x0, x1 = flights[i - 1].finish, f.start
			local lo, hi = math.min(x0, x1), math.max(x0, x1)
			N.box(parent, "Rest", lo, s[2], f.top - D.Plate, hi, s[4], f.top, P.Stainless)
			for _, v in { s[2] + D.Bearing / 2, s[4] - D.Bearing / 2 } do
				N.boxAt(
					parent,
					"Newel",
					(lo + hi) / 2,
					v,
					(f.top - D.Plate) / 2,
					D.Bearing,
					D.Bearing,
					f.top - D.Plate,
					0,
					P.Grate
				)
			end
			for _, v in { s[2] + EDGE / 2, s[4] - EDGE / 2 } do
				stairGuard(parent, flights[i - 1], f, v)
			end
		end
	end
end

function Decks.build(parent: Instance)
	local decks: { Rect } = table.clone(A.walkwayDecks)
	local cafes: { Rect } = {}
	for i, r in decks do
		promenade(N.model(parent, "Walk" .. i), r)
	end
	for i, cafe in A.cafes do
		local r = Layout.bounds(cafe.footprint)
		table.insert(cafes, r)
		table.insert(decks, r)
		N.box(N.model(parent, "Pan" .. i), "Floor", r[1], r[2], BASE, r[3], r[4], TOP, P.Oak)
	end
	for _, r in { APRON, A.bridges[2] } do
		table.insert(decks, r)
		N.box(parent, "Link", r[1], r[2], BASE, r[3], r[4], TOP, P.Stainless)
	end
	local edges = Layout.edges(decks, { A.landing, A.room, SHAFT })
	local edgeModel = N.model(parent, "Perimeter")
	perimeter(edgeModel, edges)
	suspension(N.model(parent, "Hangers"), edges, cafes)
	local r = A.landing
	N.box(parent, "Landing", r[1], r[2], BASE, r[3], r[4], TOP, P.Stainless)
	stairs(N.model(parent, "Stairs"))
	bridge(N.model(parent, "LobbyBridge"))
	cradle(N.model(parent, "Cradle"))
	K.structural(parent)
end

return table.freeze(Decks)
