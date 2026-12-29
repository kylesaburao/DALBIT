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

-- Open steel lattice in tower axes. Every bay, including the triangular
-- lobby return, carries flat bearing bars over stainless cross ties. The only
-- continuous surface is the invisible footing, independent of the metalwork.
local function grate(root: Instance, r: Rect, top: number, diagonal: boolean)
	local parent = N.model(root, "Grating")
	local u0, v0, u1, v1 = r[1], r[2], r[3], r[4]
	local du, dv = u1 - u0, v1 - v0
	local first = math.ceil((v0 + D.Bar / 2) / D.Pitch - 0.5)
	local last = math.floor((v1 - D.Bar / 2) / D.Pitch - 0.5)
	local firstU = math.ceil((u0 + D.Bar / 2) / D.Pitch - 0.5)
	local lastU = math.floor((u1 - D.Bar / 2) / D.Pitch - 0.5)
	local h = top - D.BarDepth
	for i = first, last do
		local v = (i + 0.5) * D.Pitch
		local start = if diagonal then u0 + du * (v + D.Bar / 2 - v0) / dv else u0
		N.box(parent, "Grate", start, v - D.Bar / 2, h, u1, v + D.Bar / 2, top, P.Grate, DECOR)
	end
	local foot = h - D.TieDepth
	for i = firstU, lastU do
		local u = (i + 0.5) * D.Pitch
		local stop = if diagonal then v0 + dv * (u - D.Bar / 2 - u0) / du else v1
		N.box(parent, "Tie", u - D.Bar / 2, v0, foot, u + D.Bar / 2, stop, h, P.Stainless, DECOR)
	end
	local radius = EDGE / 2
	local z = foot - radius
	-- Side channels take the ends of the bearing bars back to the rods.
	local base = top - (TOP - BASE)
	for _, x in { u0, u1 - EDGE } do
		local endV = if diagonal then v0 + dv * (x - u0) / du else v1
		if endV > v0 then
			N.box(parent, "Channel", x, v0, base, x + EDGE, endV, foot - EDGE, P.Grate, DECOR)
		end
	end
	if dv > 2 * EDGE then
		N.tube(parent, "Stringer", u0, v0 + radius, z, u1, v0 + radius, z, radius, P.Grate, DECOR)
	else
		N.tube(parent, "Stringer", u0, (v0 + v1) / 2, z, u1, (v0 + v1) / 2, z, radius, P.Grate, DECOR)
	end
	if diagonal then
		N.tube(parent, "Sill", u0, v0, z, u1, v1, z, radius, P.Grate, DECOR)
		local corner = Instance.new("WedgePart")
		corner.Name = "SillFooting"
		corner.Size = Vector3.new(D.Bar, dv, du) / METRE
		-- Wedge back (+Z) at +U, raised toward +V from the straight joint.
		corner.CFrame = N.cf((u0 + u1) / 2, (v0 + v1) / 2, top - D.Bar / 2, 90) * CFrame.Angles(0, 0, -math.pi / 2)
		K.finish(corner, P.Invisible)
		corner.Parent = parent
	else
		if dv > 2 * EDGE then
			N.tube(parent, "Stringer", u0, v1 - radius, z, u1, v1 - radius, z, radius, P.Grate, DECOR)
		end
		N.box(parent, "Footing", u0, v0, top - D.Bar, u1, v1, top, P.Invisible)
	end
end

-- One profile across flat and sloping runs. Each bend lands on a post.
-- Only the invisible backing and shoe carry collision.
local RAIL_HEIGHT = L.handrail - TOP
local function rails(parent: Instance, u: number, v: number, z: number, x: number, y: number, h: number)
	local length = math.sqrt((x - u) ^ 2 + (y - v) ^ 2 + (h - z) ^ 2)
	local bays = math.ceil(length / D.PostPitch)
	for i = 1, bays do
		local t = (i - 0.5) / bays
		local floor = z + t * (h - z)
		N.cylinder(
			parent,
			"Stanchion",
			u + t * (x - u),
			v + t * (y - v),
			floor,
			floor + RAIL_HEIGHT,
			D.LowRail / 2,
			P.Grate,
			DECOR
		)
	end
	for i, level in D.RailLevels do
		local radius = (if i == 1 then D.LowRail else D.Infill) / 2
		N.tube(parent, "Infill", u, v, z + level, x, y, h + level, radius, P.Stainless, DECOR)
	end
	N.tube(parent, "Handrail", u, v, z + RAIL_HEIGHT, x, y, h + RAIL_HEIGHT, EDGE / 2, P.Stainless, DECOR)
end

local function guard(parent: Instance, e: Edge)
	local center = (e.lo + e.hi) / 2
	local line = e.line + e.inward * EDGE / 2
	local u, v = if e.alongU then center else line, if e.alongU then line else center
	local yaw = if e.alongU then 0 else 90
	local length = e.hi - e.lo
	local low, high = TOP + D.Ferrule, L.handrail + EDGE / 2
	N.boxAt(parent, "Shoe", u, v, (TOP + low) / 2, length, EDGE, low - TOP, yaw, P.Grate)
	N.boxAt(parent, "Guard", u, v, (low + high) / 2, length, D.Infill, high - low, yaw, P.Invisible)
	local du, dv = if e.alongU then length / 2 else 0, if e.alongU then 0 else length / 2
	rails(parent, u - du, v - dv, TOP, u + du, v + dv, TOP)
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

-- I-section floor joists seat against the inside faces of the side trusses.
local function joists(parent: Instance, r: Rect, upper: number)
	local center = (r[2] + r[4]) / 2
	local bays = math.floor((r[4] - r[2] - D.JoistFlange) / (2 * D.JoistPitch))
	local left, right = r[1] + D.Bearing, r[3] - D.Bearing
	for i = -bays, bays do
		local v = center + i * D.JoistPitch
		local lower = upper - D.Bearing
		N.box(
			parent,
			"JoistWeb",
			left,
			v - D.JoistWeb / 2,
			lower + D.FlangeDepth,
			right,
			v + D.JoistWeb / 2,
			upper - D.FlangeDepth,
			P.Grate,
			DECOR
		)
		for _, h in { lower, upper - D.FlangeDepth } do
			N.box(
				parent,
				"Flange",
				left,
				v - D.JoistFlange / 2,
				h,
				right,
				v + D.JoistFlange / 2,
				h + D.FlangeDepth,
				P.Stainless,
				DECOR
			)
		end
	end
end

local function cradle(parent: Instance)
	local r = A.room
	local bottom, upper = A.heights.room[1], TOP - D.Plate
	N.box(parent, "Operations", r[1], r[2], upper, r[3], r[4], TOP, P.Stone)
	joists(parent, r, upper)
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
	-- The crossheads sit on wider shoes. Butt the outside of the oak rim
	-- to each pair's inner face, leaving the steel seats exposed below.
	local south = math.max(A.hangers[1][4], A.hangers[2][4]) + EDGE / 2
	local north = math.min(A.hangers[3][2], A.hangers[4][2]) - EDGE / 2
	local west, east = r[1] + EDGE / 2, r[3] - EDGE / 2
	local rim = {}
	for _, p in { { west, south }, { east, south }, { east, north }, { west, north } } do
		local x, y = N.xyz(p[1], p[2], bottom)
		table.insert(rim, { x, y })
	end
	local _, _, low = N.xyz(0, 0, A.heights.hangers[1])
	local _, _, high = N.xyz(0, 0, bottom)
	K.run(parent, "OakLip", rim, { across = EDGE / METRE, z0 = low, z1 = high }, P.Oak, { closed = true, decor = true })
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

-- The core face is the hypotenuse. The hanger slot stays open.
local function bridge(parent: Instance)
	local points = A.northLanding
	local left, right = points[#points], points[#points - 1]
	local base = A.heights.bridges[1]
	grate(parent, { points[1][1], points[1][2], points[2][1], points[3][2] }, TOP, false)
	grate(parent, { points[5][1], points[5][2], points[6][1], points[4][2] }, TOP, false)
	grate(parent, { left[1], points[3][2], right[1], left[2] }, TOP, false)
	grate(parent, { left[1], left[2], right[1], right[2] }, TOP, true)
	for _, p in { left, right } do
		local inward = if p == left then 1 else -1
		guard(parent, { alongU = false, line = p[1], lo = points[1][2], hi = p[2], inward = inward })
		local x = p[1] + inward * D.Bearing / 2
		N.boxAt(
			parent,
			"BridgeSeat",
			x,
			points[1][2] + D.Bearing / 2,
			(base + BASE) / 2,
			D.Bearing,
			D.Bearing,
			BASE - base,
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
	local height = (f.top + f.bottom - D.Nosing) / 2
	local ramp = N.boxAt(parent, "Slope", center, v, height, length, width, D.Nosing, 0, P.Invisible)
	ramp.CFrame = N.cf(center, v, height) * slope
	for i = 1, f.steps do
		local h = f.top - (i - 0.5) * step
		local x = f.start + (i - 0.5) * going
		local depth = math.min(step, h)
		N.boxAt(parent, "Tread", x, v, h - depth / 2, math.abs(going), width - 2 * EDGE, depth, 0, P.Grate, DECOR)
		N.boxAt(
			parent,
			"Nosing",
			x + going / 2 - math.sign(going) * D.Nosing / 2,
			v,
			h + D.Tie / 2,
			D.Nosing,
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

-- The newel closes the return at the promenade. Stop the backing on a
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
	for _, joint in path do
		N.cylinder(parent, "BendPost", joint[1], v, joint[2], joint[2] + RAIL_HEIGHT, EDGE / 2, P.Grate, DECOR)
	end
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

	local plumb = { abut = 0, across = K.Joint.UP }
	local ends = { start = plumb, finish = plumb }
	for i, p in path do
		if i == 1 then
			continue
		end
		local prev = path[i - 1]
		local slope = (p[2] - prev[2]) / (p[1] - prev[1])
		local cosine = 1 / math.sqrt(1 + slope * slope)
		local x, y = N.xyz(p[1], v, 0)
		local x1, y1 = N.xyz(prev[1], v, 0)
		rails(parent, prev[1], v, prev[2], p[1], v, p[2])
		local high = RAIL_HEIGHT + EDGE / 2
		local backing = { { N.xyz(prev[1], v, prev[2] + high / 2) }, { N.xyz(p[1], v, p[2] + high / 2) } }
		K.run(
			parent,
			"StairGuard",
			backing,
			{ across = high * cosine / METRE, depth = D.Infill / METRE, normal = { y1 - y, x - x1, 0 } },
			P.Invisible,
			ends
		)
	end
end

local function stairs(parent: Instance)
	local s = A.stairs
	local flights = Layout.flights(A.landing, s, TOP, K.Plan.STAIR_RISER * METRE, K.Plan.CLEAR_AISLE * METRE)
	for i, f in flights do
		flight(parent, f)
		if i % 2 == 0 then
			local x0, x1 = flights[i - 1].finish, f.start
			local lo, hi = math.min(x0, x1), math.max(x0, x1)
			grate(parent, { lo, s[2], hi, s[4] }, f.top, false)
			for _, v in { s[2] + D.Bearing / 2, s[4] - D.Bearing / 2 } do
				N.boxAt(
					parent,
					"Newel",
					(lo + hi) / 2,
					v,
					(f.top - D.BarDepth - D.TieDepth - EDGE) / 2,
					D.Bearing,
					D.Bearing,
					f.top - D.BarDepth - D.TieDepth - EDGE,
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
		grate(N.model(parent, "Walk" .. i), r, TOP, false)
	end
	for i, cafe in A.cafes do
		local r = Layout.bounds(cafe.footprint)
		table.insert(cafes, r)
		table.insert(decks, r)
		N.box(N.model(parent, "Pan" .. i), "Floor", r[1], r[2], BASE, r[3], r[4], TOP, P.Oak)
	end
	for _, r in { APRON, A.bridges[2] } do
		table.insert(decks, r)
		grate(parent, r, TOP, false)
	end
	-- Frame owns the glazed window guard. Subtract its actual opening
	-- from the steel perimeter, including the offset west outlook.
	local reserved: { Rect } = { A.landing, A.room, SHAFT }
	for i, w in A.windows do
		local span = Layout.bounds(w.opening)
		local anchor = A.cafes[i].anchor
		local axis = if span[3] - span[1] > span[4] - span[2] then 2 else 1
		span[axis], span[axis + 2] = anchor[axis], anchor[axis]
		table.insert(reserved, span)
	end
	local edges = Layout.edges(decks, reserved)
	local edgeModel = N.model(parent, "Perimeter")
	perimeter(edgeModel, edges)
	suspension(N.model(parent, "Hangers"), edges, cafes)
	grate(parent, A.landing, TOP, false)
	stairs(N.model(parent, "Stairs"))
	bridge(N.model(parent, "LobbyBridge"))
	cradle(N.model(parent, "Cradle"))
	K.structural(parent)
end

return table.freeze(Decks)
