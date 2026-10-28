-- Furniture constructors: chair, stool, grill table (with a hood hanging from the raft or a
-- terrace vent on posts) and its geometry, and cabana.
-- Mirror of studio/build/Build/Furniture.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Furniture = {}

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Chair centred on plan (cx, cy), facing plan yaw `yaw` (0 faces north), standing on
-- zFloor: seat (a Seat) with its top at zSeat, back up to zBackTop, base under the seat; all in
-- `finish` (default Oak).
function Furniture.chair(parent, name, cx, cy, yaw, zFloor, zSeat, zBackTop, finish)
	finish = finish or P.Oak
	local m = model(parent, name)
	local fx, fy = -math.sin(math.rad(yaw)), math.cos(math.rad(yaw))
	local depth, w = Plan.CHAIR_DEPTH, Plan.CHAIR_W
	local seatD = depth - D.BACK_T
	local baseD = seatD - D.BASE_INSET
	local zSeatLow = zSeat - D.SEAT_T
	-- offsets along the facing direction from the chair centre
	local seatAt = (depth - seatD) / 2
	local backAt = -(depth - D.BACK_T) / 2
	local baseAt = -depth / 2 + D.BACK_T + baseD / 2
	Kit.boxAt(m, "Seat", cx + fx * seatAt, cy + fy * seatAt, zSeat - D.SEAT_T / 2, w, seatD, D.SEAT_T, yaw, finish,
		{ className = "Seat" })
	Kit.boxAt(m, "Back", cx + fx * backAt, cy + fy * backAt, (zFloor + zBackTop) / 2, w, D.BACK_T, zBackTop - zFloor,
		yaw, finish)
	Kit.boxAt(m, "Base", cx + fx * baseAt, cy + fy * baseAt, (zFloor + zSeatLow) / 2, w - 2 * D.BASE_INSET, baseD,
		zSeatLow - zFloor, yaw, finish)
	return m
end

-- Stool centred on plan (cx, cy), facing plan yaw `yaw`, standing on zFloor: a square Seat
-- 2 x STOOL_HALF, SEAT_T thick, its top at zSeat, in finishes.seat. Under it, kind "post" (bar
-- height): a STOOL_POST-square post on a STOOL_BASE-square base plate STOOL_BASE_T thick, both in
-- finishes.post; kind "block" (low): a block set back BASE_INSET under the seat, in finishes.seat.
function Furniture.stool(parent, name, cx, cy, yaw, zFloor, zSeat, kind, finishes)
	local m = model(parent, name)
	local h = Plan.STOOL_HALF
	local zUnder = zSeat - D.SEAT_T
	Kit.boxAt(m, "Seat", cx, cy, zSeat - D.SEAT_T / 2, 2 * h, 2 * h, D.SEAT_T, yaw, finishes.seat, { className = "Seat" })
	if kind == "post" then
		local b, p = D.STOOL_BASE / 2, D.STOOL_POST / 2
		local zBase = zFloor + D.STOOL_BASE_T
		Kit.box(m, "Base", cx - b, cy - b, zFloor, cx + b, cy + b, zBase, finishes.post)
		Kit.box(m, "Post", cx - p, cy - p, zBase, cx + p, cy + p, zUnder, finishes.post)
	else
		local b = h - D.BASE_INSET
		Kit.box(m, "Base", cx - b, cy - b, zFloor, cx + b, cy + b, zUnder, finishes.seat)
	end
	return m
end

-- Hood over (cx, cy) on a floor at zFloor, hanging by a rod from zRaft; its light
-- (HoodLight) only when `lights`.
local function hood(parent, cx, cy, r, zFloor, zRaft, lights)
	local m = model(parent, "HoodAssembly")
	local z0, z1 = zFloor + Plan.HOOD_Z[1], zFloor + Plan.HOOD_Z[2]
	local o, rIn = D.CSG_OVERRUN, r - D.HOOD_WALL
	local zCavity = z0 + D.HOOD_CAVITY
	local body = Kit.subtract(m, "Hood",
		Kit.cylinder(nil, "Hood", cx, cy, z0 + Plan.HOOD_RING_T, z1, r, P.Hood),
		{ Kit.cylinder(nil, "Cut", cx, cy, z0 - o, zCavity, rIn, P.Hood) }, P.Hood)
	if lights then
		-- the cylinder's axis is its local X; its Left face looks down
		local l = Kit.light(body, "SpotLight", {
			Face = Enum.NormalId.Left, Angle = D.HOOD_LIGHT_ANGLE, Range = D.HOOD_LIGHT_RANGE,
			Brightness = D.HOOD_LIGHT_BRIGHTNESS,
		})
		l.Name = "HoodLight"
	end
	Kit.subtract(m, "HoodRing",
		Kit.cylinder(nil, "HoodRing", cx, cy, z0, z0 + Plan.HOOD_RING_T, r + D.RECESS, P.Brass),
		{ Kit.cylinder(nil, "Cut", cx, cy, z0 - o, z0 + Plan.HOOD_RING_T + o, rIn, P.Brass) }, P.Brass, { decor = true })
	Kit.cylinder(m, "GlowDiffuser", cx, cy, zCavity - D.DIFFUSER_T, zCavity, rIn, P.Glow, { decor = true, CastShadow = false })
	local h = D.ROD / 2
	Kit.box(m, "Rod", cx - h, cy - h, z1, cx + h, cy + h, zRaft, P.Hood, { decor = true })
	m.PrimaryPart = body
	return m
end

-- Terrace vent along the long axis of the table with geometry g (Furniture.tableGeometry) on
-- two posts standing on its top.
local function vent(parent, g, zFloor, ends)
	local m = model(parent, "VentAssembly")
	local cx, cy, ux, uy = g.cx, g.cy, g.along[1], g.along[2]
	local ventLen, zTop, size = g.ventLen, g.zTop, g.size
	local zv = zFloor + Plan.VENT_Z
	local sx, sy = size(ventLen, Plan.VENT_W)
	m.PrimaryPart = Kit.boxAt(m, "Vent", cx, cy, (zv + D.VENT_BRASS + zv + Plan.VENT_T) / 2, sx, sy, Plan.VENT_T - D.VENT_BRASS, 0, P.Hood)
	sx, sy = size(ventLen - 2 * D.RECESS, Plan.VENT_W - 2 * D.RECESS)
	Kit.boxAt(m, "VentBrass", cx, cy, zv + D.VENT_BRASS / 2, sx, sy, D.VENT_BRASS, 0, P.Brass, { decor = true })
	local at = g.postAt
	for i, s in { -1, 1 } do
		Kit.boxAt(m, "Post_" .. ends[i], cx + ux * s * at, cy + uy * s * at, (zTop + zv) / 2, Plan.VENT_W, Plan.VENT_W,
			zv - zTop, 0, P.Hood)
	end
	return m
end

-- Geometry of a grill table centred on plan (cx, cy) on a floor at zFloor, with opts.rot and
-- opts.seats as Furniture.grillTable takes them; shared by grillTable and the table settings
-- (Build.Props):
--   cx, cy               the table's centre
--   per, length, depth   places per long side; the top's length and depth
--   hoodR, grillR, rIn   hood radius; grill hole (the rim's outer edge) and the rim's inner radius
--   along, size          unit {ux, uy} of the long axis; size(a, b) maps (along, across) sizes to
--                        (plan x, plan y)
--   zU, zTop             the top's underside and its top surface
--   ventLen, postAt      terrace vent length; its posts' offset from the centre along the axis
--   places               per long side s (1: +y, +x when rot; 2: the other) and place i from the
--                        low end of the axis: {side = s, sign = +1 / -1 across, label, a (offset
--                        along the axis), x, y (the chair's centre), yaw (its facing)}
function Furniture.tableGeometry(cx, cy, zFloor, opts)
	local per = (opts.seats or 6) // 2
	local hoodR = per == 3 and Plan.HOOD_R or Plan.HOOD_R_SMALL
	local g = {
		cx = cx,
		cy = cy,
		per = per,
		length = Plan.SEAT_PITCH * per,
		depth = per == 3 and Plan.TABLE_DEPTH or Plan.TABLE_DEPTH_SMALL,
		hoodR = hoodR,
		grillR = hoodR * Plan.GRILL_R,
		along = opts.rot and { 0, 1 } or { 1, 0 },
		zU = zFloor + Plan.TABLE_TOP_Z,
		places = {},
	}
	g.rIn = g.grillR - D.RIM_T
	g.zTop = g.zU + Plan.TABLE_TOP_T
	g.ventLen = g.length - 2 * Plan.VENT_INSET
	g.postAt = g.ventLen / 2 - Plan.VENT_INSET
	local ux, uy = g.along[1], g.along[2]
	function g.size(a, b)
		return ux ~= 0 and a or b, ux ~= 0 and b or a
	end
	local names = opts.rot and { "E", "W" } or { "N", "S" }
	local reach = g.depth / 2 + Plan.CHAIR_GAP + Plan.CHAIR_DEPTH / 2
	for s, sign in { 1, -1 } do
		-- across = +y (or +x when rot) for sign 1; the chair faces back across
		local yaw = opts.rot and (sign > 0 and 90 or -90) or (sign > 0 and 180 or 0)
		for i = 0, per - 1 do
			local a = (i - (per - 1) / 2) * Plan.SEAT_PITCH
			table.insert(g.places, {
				side = s, sign = sign, label = names[s] .. (i + 1), a = a,
				x = cx + ux * a + uy * sign * reach, y = cy + uy * a + ux * sign * reach, yaw = yaw,
			})
		end
	end
	return g
end

-- Grill table centred on plan (cx, cy) on a floor at zFloor (geometry from
-- Furniture.tableGeometry). opts:
--   rot           long axis north-south (default east-west)
--   seats         6 (12 x 6 top, HOOD_R) or 4 (8 x 5 top, HOOD_R_SMALL); default 6
--   sides         {high, low}: what seats the +y (+x when rot) and -y (-x) long sides: true for
--                 chairs, false for none, or a function(model, label, x, y, yaw) called for each
--                 place in place of a chair (label e.g. "N1", (x, y) the chair's centre, yaw its
--                 facing), to seat it with something the caller builds into the table's model
--   cover         "hood" (hangs from zRaft) or "vent"
--   zRaft         hood rod top
--   seatResponse  add the seating-response script (Build.SeatResponse)
--   lights        build the hood and ember lights (default true); every part is built either way
--   chairFinish   the chairs' finish (default Oak)
function Furniture.grillTable(folder, name, cx, cy, zFloor, opts)
	local m, flush = Kit.chunk(name)
	local g = Furniture.tableGeometry(cx, cy, zFloor, opts)
	local length, depth, grillR, rIn, size = g.length, g.depth, g.grillR, g.rIn, g.size
	local ux, uy = g.along[1], g.along[2]
	local zU, zTop = g.zU, g.zTop
	local o = D.CSG_OVERRUN
	local lights = opts.lights ~= false
	-- top with the grill hole, pedestal, rim, pan, embers, grate
	local sx, sy = size(length, depth)
	m.PrimaryPart = Kit.subtract(m, "Top",
		Kit.boxAt(nil, "Top", cx, cy, (zU + zTop) / 2, sx, sy, Plan.TABLE_TOP_T, 0, P.BlackStone),
		{ Kit.cylinder(nil, "Cut", cx, cy, zU - o, zTop + o, grillR, P.BlackStone) }, P.BlackStone)
	sx, sy = size(Plan.PEDESTAL_W, D.PEDESTAL_D)
	Kit.boxAt(m, "Pedestal", cx, cy, (zFloor + zU) / 2, sx, sy, zU - zFloor, 0, P.BlackStone)
	Kit.subtract(m, "GrillRim",
		Kit.cylinder(nil, "GrillRim", cx, cy, zU, zTop, grillR, Kit.Finish.GrillRim),
		{ Kit.cylinder(nil, "Cut", cx, cy, zU - o, zTop + o, rIn, Kit.Finish.GrillRim) }, Kit.Finish.GrillRim,
		{ decor = true })
	local emberTop = zTop - D.EMBER_PIT
	local emberBot = emberTop - D.EMBER_T
	Kit.cylinder(m, "GrillPan", cx, cy, emberBot - D.PAN_T, emberBot, rIn, P.Grate, { decor = true })
	local ember = Kit.cylinder(m, "Ember", cx, cy, emberBot, emberTop, rIn, P.Ember, { decor = true, CastShadow = false })
	if lights then
		local el = Kit.light(ember, "PointLight", {
			Color = Kit.LightColorEmber, Brightness = D.EMBER_BRIGHTNESS, Range = D.EMBER_RANGE, Shadows = false,
		})
		el.Name = "EmberLight"
	end
	local bar = D.GRATE_BAR
	local k = math.floor((rIn - bar / 2) / D.GRATE_PITCH)
	for i = -k, k do
		local d = i * D.GRATE_PITCH
		local len = 2 * math.sqrt(rIn ^ 2 - (math.abs(d) + bar / 2) ^ 2)
		sx, sy = size(len, bar)
		Kit.boxAt(m, "GrateBar", cx + uy * d, cy + ux * d, zTop - D.GRATE_DROP - bar / 2, sx, sy, bar, 0, P.Grate,
			{ decor = true })
	end
	-- chairs (or the caller's seats) at the places along both long sides
	local sides = opts.sides or { true, true }
	for _, p in g.places do
		local seat = sides[p.side]
		if type(seat) == "function" then
			seat(m, p.label, p.x, p.y, p.yaw)
		elseif seat then
			Furniture.chair(m, "Chair_" .. p.label, p.x, p.y, p.yaw, zFloor, zFloor + Plan.SEAT_Z, zTop, opts.chairFinish)
		end
	end
	if opts.cover == "hood" then
		hood(m, cx, cy, g.hoodR, zFloor, opts.zRaft, lights)
	else
		vent(m, g, zFloor, opts.rot and { "S", "N" } or { "W", "E" })
	end
	if opts.seatResponse then
		local s = script.Parent.SeatResponse:Clone()
		s.Enabled = true
		s.Parent = m
	end
	return flush(folder)
end

-- Cabana: CABANA square centred on plan (cx, cy), posts from the slab zSlab up to an
-- oak band whose top is CABANA above the floor zFloor, a fabric canopy under the band,
-- and pleated drapes on the sides listed in `drapes` ("W", "E") from DRAPE_HEM above
-- the ground zGround up to the canopy.
function Furniture.cabana(folder, name, cx, cy, zSlab, zFloor, zGround, drapes)
	local m, flush = Kit.chunk(name)
	local half, post = Plan.CABANA / 2, D.POST
	local x0, y0, x1, y1 = cx - half, cy - half, cx + half, cy + half
	local zTop = zFloor + Plan.CABANA
	local zBand = zTop - Plan.CABANA_BAND
	for _, c in { { x0, y0 }, { x1 - post, y0 }, { x0, y1 - post }, { x1 - post, y1 - post } } do
		Kit.box(m, "Post", c[1], c[2], zSlab, c[1] + post, c[2] + post, zBand, P.Oak)
	end
	Kit.box(m, "BandS", x0, y0, zBand, x1, y0 + post, zTop, P.Oak)
	Kit.box(m, "BandN", x0, y1 - post, zBand, x1, y1, zTop, P.Oak)
	Kit.box(m, "BandW", x0, y0 + post, zBand, x0 + post, y1 - post, zTop, P.Oak)
	Kit.box(m, "BandE", x1 - post, y0 + post, zBand, x1, y1 - post, zTop, P.Oak)
	local fabric = { decor = true, CastShadow = true }
	local zCanopy = zBand - D.FABRIC_T
	Kit.box(m, "Canopy", x0 + post, y0 + post, zCanopy, x1 - post, y1 - post, zBand, P.Fabric, fabric)
	local zHem = zGround + D.DRAPE_HEM
	for _, side in drapes do
		local x = side == "W" and x0 + post / 2 or x1 - post / 2
		local inward = side == "W" and 1 or -1
		local i, y = 0, y0 + post
		while y + D.PLEAT_W <= y1 - post do
			Kit.boxAt(m, "Drape" .. side, x + inward * (i % 2) * D.PLEAT_STEP, y + D.PLEAT_W / 2, (zHem + zCanopy) / 2,
				D.FABRIC_T, D.PLEAT_W, zCanopy - zHem, 0, P.Fabric, fabric)
			i += 1
			y += D.PLEAT_W
		end
	end
	return flush(folder)
end

return Furniture
