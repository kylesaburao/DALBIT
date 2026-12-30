--!strict
-- Applied joinery, textiles and small objects in the upper GUST frame.
-- Build into the empty Entertaining group. The fitted supports, their
-- collision and all seats remain with ResidenceSocial.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local F = require("./ResidenceFurniture")
local Decor = require("./ResidenceSocialDecor")
local Social = require("./ResidenceSocialPlan")
local Plan = require("./ResidenceEntertainingPlan")
local Walls = require("./ResidenceWalls")

local R, P, Kit = Rooms.byId, N.P, N.Kit
local D, S = Kit.Detail, N.MetresPerStud
local BOARD, INSET, SEAM = D.BOARD_T * S, D.BASE_INSET * S, D.SEAM_W * S
local SEAT, BACK = Kit.Plan.SEAT_Z * S, D.STOOL_BACK_H * S
local BRASS = D.BRASS_LINE_D * S
local BOTH = table.freeze({ -1, 1 })
local DETAIL = table.freeze({ decor = true })

-- Raised frames fit behind the front edge of the counter and stop short
-- of the pull. Tall doors have an additional field above the handrail.
local function cabinet(p: Instance, c: Plan.Case)
	local m = N.model(p, "RaisedJoinery")
	local count, pitch, kick, grip = F.cabinetLayout(c.w, c.top)

	local width, depth = pitch - 3 * SEAM, BRASS * 0.6

	local function field(x: number, lo: number, hi: number)
		for _, side in BOTH do
			local a, b = F.offset(c.u, c.v, c.yaw, x + side * (width - BOARD) / 2, c.d / 2 - BRASS + depth / 2)
			F.surface(m, a, b, c.yaw, BOARD, depth, lo, hi, P.Walnut)
		end
		local a, b = F.offset(c.u, c.v, c.yaw, x, c.d / 2 - BRASS + depth / 2)
		F.surface(m, a, b, c.yaw, width - 2 * BOARD, depth, lo, lo + BOARD, P.Walnut)
		F.surface(m, a, b, c.yaw, width - 2 * BOARD, depth, hi - BOARD, hi, P.Walnut)
		a, b = F.offset(c.u, c.v, c.yaw, x, c.d / 2 - BRASS + depth / 4)
		F.surface(m, a, b, c.yaw, width - 2 * BOARD, depth / 2, hi - BOARD - SEAM, hi - BOARD, P.Brass)
	end
	for i = 1, count do
		local x = (i - (count + 1) / 2) * pitch
		field(x, kick + 2 * SEAM, grip - BRASS - SEAM)
		if c.top - BOARD - 2 * SEAM > grip + 2 * SEAM + 2 * BOARD then
			field(x, grip + SEAM, c.top - BOARD - 2 * SEAM)
		end
	end
end

-- The broad walnut rear spine receives upholstered panels and a brass
-- rail. The upholstery follows the bolster pitch. The arm throw hangs
-- clear of the rear spine and stays visible at the end.
local function sofa(
	p: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	places: number,
	cloth: N.Finish
)
	local m = N.model(p, "ChannelBack")
	local back = D.LOUNGE_BACK_H * S
	local arm = F.sofaArm(width, places)
	local pitch = (width - 2 * arm) / places
	local rail = SEAT - D.CUSHION_T * S + INSET
	local top = back - D.CUSHION_TOP_GAP * S
	local a, b = F.offset(u, v, yaw, 0, -depth / 2 - SEAM / 2)
	F.surface(m, a, b, yaw, width - 2 * INSET, SEAM, rail - SEAM, rail, P.Brass)
	F.surface(m, a, b, yaw, width - 2 * INSET, SEAM, top, top + SEAM, P.Brass)
	for i = 1, places do
		local x = (i - (places + 1) / 2) * pitch
		for j = -1, 1 do
			local thickness = if j == 0 then BOARD else BRASS
			a, b = F.offset(u, v, yaw, x + j * pitch / 3, -(depth + thickness) / 2)
			F.surface(m, a, b, yaw, pitch / 3 - SEAM / 2, thickness, rail, top, cloth)
		end
		a, b = F.offset(u, v, yaw, x, -depth / 2 - BOARD - SEAM / 2)
		F.surface(m, a, b, yaw, SEAM * 2, SEAM, top - 0.21, top - 0.15, P.Brass)
	end
	-- Corded fringe under the throw hem.
	local hem = D.SOFA_ARM_H * S - 0.34
	for i = -4, 4 do
		a, b = F.offset(u, v, yaw, width / 2 + SEAM / 2, i * math.min(0.55, depth / 2) / 10)
		N.cylinder(m, "Fringe", a, b, hem - SEAM, hem, SEAM / 4, P.OatmealLinen, DETAIL)
	end
end

-- Nested china and a lidded pot stand on a turned tray. The round flutes
-- terminate at the underside of the existing brass lip.
local function tea(p: Instance, drum: Plan.Drum)
	local m = N.model(p, "TeaService")
	local u, v, h = drum.u, drum.v, Plan.drumTop
	for i = 1, 16 do
		local x, y = F.offset(u, v, i * 360 / 16, drum.radius * 0.58, 0)
		N.cylinder(m, "Reed", x, y, 0.05, 0.37, 0.018, if i % 4 == 0 then P.Brass else P.Walnut, DETAIL)
	end
	N.cylinder(m, "Salver", u, v, h, h + 0.022, Plan.trayRadius, P.Walnut, DETAIL)
	h += 0.022
	local pot = v + 0.117
	N.cylinder(m, "Foot", u, pot, h, h + 0.024, 0.078, P.Brass, DETAIL)
	N.cylinder(m, "Pot", u, pot, h + 0.024, h + 0.155, 0.11, P.Celadon, DETAIL)
	N.cylinder(m, "Lid", u, pot, h + 0.155, h + 0.18, 0.094, P.Ceramic, DETAIL)
	N.cylinder(m, "Finial", u, pot, h + 0.18, h + 0.21, 0.026, P.Brass, DETAIL)
	N.tube(m, "Spout", u + 0.08, pot, h + 0.067, u + 0.21, pot, h + 0.17, 0.027, P.Celadon, DETAIL)
	for _, side in BOTH do
		N.tube(m, "Bail", u + side * 0.095, pot, h + 0.1, u + side * 0.149, pot, h + 0.265, 0.013, P.Brass, DETAIL)
		local x, y = u + side * 0.14, v - 0.14
		N.cylinder(m, "Saucer", x, y, h, h + 0.018, 0.102, P.Ceramic, DETAIL)
		N.cylinder(m, "Cup", x, y, h + 0.018, h + 0.096, 0.061, P.Celadon, DETAIL)
		N.cylinder(m, "Tea", x, y, h + 0.096, h + 0.102, 0.052, P.Walnut, DETAIL)
	end
	N.tube(m, "Grip", u - 0.16, pot, h + 0.265, u + 0.16, pot, h + 0.265, 0.019, P.Walnut, DETAIL)
end

-- Split reeds are seated in the vase mouth. Buds alternate across each
-- branch at different heights and depths.
local function stems(p: Instance, u: number, v: number, mouth: number, rise: number)
	local m = N.model(p, "Blossom")
	for i = -1, 1 do
		local x, y, h =
			u + i * rise * 0.42, v + rise * (if i == 0 then 0.16 else -0.13), mouth + rise * (1 - 0.24 * math.abs(i))
		N.tube(m, "Stem", u, v, mouth, x, y, h, 0.009, P.Bark, DETAIL)
		for j = 1, 3 do
			local t = j / 3
			local a, b, z = u + (x - u) * t, v + (y - v) * t, mouth + (h - mouth) * t
			N.boxAt(
				m,
				"Bud",
				a,
				b,
				z,
				0.069,
				0.058,
				0.054,
				i * 38 + j * 47,
				if j == 2 then P.OatmealLinen else P.Ceramic,
				DETAIL
			)
		end
	end
end

-- A two-course apron between the table legs, recessed behind the brass
-- edge. The apron is flush with the underside and leaves the knee bays open.
local function apron(p: Instance, u: number, v: number, yaw: number, w: number, d: number, h: number)
	local m = N.model(p, "Apron")
	local top = h - 2 * BOARD - D.INLAY_W * S
	local leg = D.TABLE_LEG * S
	local function rail(x: number, y: number, angle: number, length: number)
		local a, b = F.offset(u, v, yaw, x, y)
		F.surface(m, a, b, angle, length, BOARD, top - BOARD, top, P.Walnut)
		F.surface(m, a, b, angle, length, BRASS, top - BOARD - BRASS / 2, top - BOARD, P.Brass)
	end
	for _, side in BOTH do
		rail(0, side * ((d - leg) / 2 - INSET), yaw, w - 2 * (leg + INSET))
		rail(side * ((w - leg) / 2 - INSET), 0, yaw + 90, d - 2 * (leg + INSET))
	end
end

local function bench(p: Instance, u: number, v: number, yaw: number, w: number, d: number)
	local m = N.model(p, "BenchRails")
	local foot = math.min(w / 4, Kit.LiftHall.BENCH_PLINTH_W * S)
	local top = SEAT - D.CUSHION_T * S - BOARD
	for _, side in BOTH do
		local y = side * (d / 2 - INSET / 2)
		local a, b = F.offset(u, v, yaw, 0, y)
		F.surface(m, a, b, yaw, w - 2 * INSET, BOARD, top - BOARD, top, P.Walnut)
		for _, sign in BOTH do
			a, b = F.offset(u, v, yaw, sign * (w / 2 - foot), y)
			F.surface(m, a, b, yaw, foot - SEAM, INSET, top - BOARD - BRASS, top - BOARD, P.Brass)
		end
	end
end

local function salon(p: Instance)
	local s = Social.salon
	local top = 0.42
	apron(p, s.u, s.v, 0, 3.05, 1.5, top)
	for _, side in BOTH do
		sofa(p, s.u, s.v + side * s.offset, if side > 0 then 180 else 0, s.sofa, 1.15, 4, P.TealVelvet)
	end
	stems(p, s.u + 1.8, Plan.sideboardV, Plan.counter + 0.72 + 0.01, 0.89)
	local m = N.model(p, "LacquerBox")
	local u, v, h = s.u + 1.236, s.v, top
	N.boxAt(m, "Coffer", u, v, h + 0.079, 0.39, 0.59, 0.158, 0, P.Lacquer, DETAIL)
	F.surface(m, u, v, 0, 0.4, 0.6, h + 0.158, h + 0.17, P.Brass)
	F.surface(m, u, v, 0, 0.41, 0.61, h + 0.17, h + 0.216, P.Walnut)
	for _, side in BOTH do
		F.surface(m, u + side * 0.137, v, 0, 0.024, 0.61, h + 0.216, h + 0.228, P.Brass)
	end
	N.cylinder(m, "Medallion", u, v, h + 0.216, h + 0.229, 0.084, P.Celadon, DETAIL)
end

-- The insert fits between the two stiles, on the *rear* face of the pad.
local function dining(p: Instance)
	local d = Social.dining
	apron(p, d.u, d.v, d.yaw, d.length, d.width, Plan.diningTop)
	for _, place in Social.places do
		local m = N.model(p, "FramedBack")
		local yaw = d.yaw + place.yaw
		local u, v = F.offset(d.u, d.v, d.yaw, place.x, place.y)
		local width = place.w - 2 * INSET - BOARD
		local base = SEAT + SEAM
		local top = SEAT + BACK - BOARD
		local x, y = F.offset(u, v, yaw, 0, (BOARD - place.d) / 2)
		F.surface(m, x, y, yaw, width, BOARD, base, base + BOARD, P.Walnut)
		F.surface(m, x, y, yaw, width, BOARD, top - BOARD, top, P.Walnut)
		for j = -2, 2 do
			local depth = if j % 2 == 0 then BRASS else BOARD
			x, y = F.offset(u, v, yaw, j * width / 5, BOARD - (depth + place.d) / 2)
			local fabric = if place.head then P.Oxblood else P.CognacLeather
			F.surface(m, x, y, yaw, width / 5 - SEAM / 2, depth, base + BOARD, top - BOARD, fabric)
		end
	end
	local m = N.model(p, "CandleService")
	for _, dx in Plan.candles do
		local u, v = F.offset(d.u, d.v, d.yaw, dx, 0)
		local h = Plan.diningTop
		local rim = h + (if dx == 0 then 0.236 else 0.153)
		N.cylinder(m, "Foot", u, v, h, h + 0.03, Plan.candleRadius, P.Brass, DETAIL)
		N.cylinder(m, "Stem", u, v, h + 0.03, rim, 0.028, P.Walnut, DETAIL)
		N.cylinder(m, "Bobeche", u, v, rim, rim + 0.026, 0.077, P.Brass, DETAIL)
		N.cylinder(m, "Taper", u, v, rim + 0.026, rim + 0.203, 0.036, P.Ceramic, DETAIL)
		N.cylinder(m, "Wick", u, v, rim + 0.203, rim + 0.219, 0.006, P.CharcoalWool, DETAIL)
	end
end

local function cocktailBar(p: Instance)
	local s, bar = Social.lounge, Social.bar
	for _, side in BOTH do
		local u, v = F.offset(s.u, s.v, s.yaw, 0, side * 1.42)
		sofa(p, u, v, if side > 0 then s.yaw + 180 else s.yaw, 3.32, 0.94, 3, P.Oxblood)
	end
	local m = N.model(p, "BottleGallery")
	local wall = R.S03.u0 + Rooms.wall / 2
	for row = 0, 2 do
		local h = Plan.counter + row * 0.58
		for i = -3, 3 do
			local x, y = wall + 0.23, bar.v + i * 0.5
			local metal = if (row + i) % 2 == 0 then P.Brass else P.Stainless
			N.cylinder(m, "Collar", x, y, h + 0.328, h + 0.35, 0.042, metal, DETAIL)
			N.cylinder(m, "Stopper", x, y, h + 0.37, h + 0.415, 0.045, P.Crystal, DETAIL)
		end
		N.tube(
			m,
			"GalleryRail",
			wall + 0.393,
			bar.v - 2,
			h + 0.14,
			wall + 0.393,
			bar.v + 2,
			h + 0.14,
			0.014,
			P.Brass,
			DETAIL
		)
		for _, side in BOTH do
			N.cylinder(m, "Post", wall + 0.393, bar.v + side * 1.97, h, h + 0.14, 0.018, P.Fin, DETAIL)
		end
	end
	-- Fluted guest face, behind the brass rail and its two brackets.
	local face = bar.u + 0.325
	for i = -16, 16 do
		local y = bar.v + i * 0.115
		N.boxAt(
			m,
			"Tambour",
			face + 0.013,
			y,
			0.6,
			0.026,
			0.079,
			0.69,
			0,
			if i % 4 == 0 then P.Brass else P.Oak,
			DETAIL
		)
	end
end

local function cinema(p: Instance)
	local c = Social.cinema
	for _, row in c.rows do
		for i = -1, 1 do
			local m = N.model(p, "ReclinerTrim")
			local u, v = c.u + c.offset + i * c.pitch, c.face - row
			local back = v - c.size / 2
			local bottom = SEAT + BACK
			for j = -2, 2 do
				local depth = if j % 2 == 0 then BOARD else BRASS
				N.boxAt(
					m,
					"Quilt",
					u + j * 0.194,
					back - depth / 2,
					(bottom + 1.2) / 2,
					0.182,
					depth,
					1.2 - bottom,
					0,
					P.CognacLeather,
					DETAIL
				)
			end
			for _, side in BOTH do
				local x = u + side * (c.size / 2 + 0.08)
				N.tube(
					m,
					"Piping",
					x - 0.064,
					v - 0.44,
					0.66,
					x - 0.064,
					v + 0.218,
					0.66,
					0.009,
					P.CognacLeather,
					DETAIL
				)
				N.tube(
					m,
					"Piping",
					x + 0.064,
					v - 0.44,
					0.66,
					x + 0.064,
					v + 0.218,
					0.66,
					0.009,
					P.CognacLeather,
					DETAIL
				)
				F.surface(m, x, v + 0.071, 0, 0.092, 0.23, 0.66, 0.671, P.Fin)
				for j = -1, 1 do
					N.cylinder(
						m,
						"Switch",
						x,
						v + 0.071 + j * 0.067,
						0.671,
						0.684,
						0.022,
						if j == 0 then P.Brass else P.Black,
						DETAIL
					)
				end
			end
		end
	end
end

local function kitchen(p: Instance)
	local m = N.model(p, "PastryBoard")
	local u, v, h = Social.island.u - 0.8, Social.island.v, Plan.counter + 0.046
	local y = v + 0.146
	N.tube(m, "RollingPin", u - 0.243, y, h + 0.055, u + 0.243, y, h + 0.055, 0.055, P.Oak, DETAIL)
	for _, side in BOTH do
		N.tube(m, "Ferrule", u + side * 0.243, y, h + 0.055, u + side * 0.268, y, h + 0.055, 0.041, P.Brass, DETAIL)
		N.tube(m, "Grip", u + side * 0.268, y, h + 0.055, u + side * 0.38, y, h + 0.055, 0.027, P.Walnut, DETAIL)
	end
	for j = -1, 1 do
		local x = u + j * 0.253
		N.cylinder(m, "Bowl", x, v - 0.125, h, h + 0.084, 0.089, P.Celadon, DETAIL)
		N.cylinder(m, "Rim", x, v - 0.125, h + 0.084, h + 0.099, 0.099, P.Ceramic, DETAIL)
		N.cylinder(m, "Well", x, v - 0.125, h + 0.099, h + 0.105, 0.078, P.Celadon, DETAIL)
	end
end

local function scullery(p: Instance)
	local m = N.model(p, "DrainBoard")
	local u, v, h = Plan.washU, Plan.washV - 1.42, Plan.counter
	-- Plates stand in alternate slots between the thirteen drying ribs.
	for i = 0, 5 do
		local y = v - (2 * i + 0.5) * 0.115
		local radius = if i < 3 then 0.164 else 0.131
		local z = h + radius
		N.tube(m, "China", u, y - 0.014, z, u, y + 0.014, z, radius, P.Ceramic, DETAIL)
		N.tube(m, "Glaze", u, y + 0.014, z, u, y + 0.022, z, radius * 0.77, P.Celadon, DETAIL)
	end
	for i = 0, 3 do
		local y = Plan.washV + 1.52 + i * 0.35
		for j = 0, 3 do
			local z = h + j * 0.042
			N.cylinder(m, "Foot", u, y, z, z + 0.021, 0.087, P.Celadon, DETAIL)
			N.cylinder(m, "Plate", u, y, z + 0.021, z + 0.042, 0.144, P.Ceramic, DETAIL)
		end
	end
end

local function pantry(p: Instance)
	local m = N.model(p, "CoffeePress")
	local u, v, h = Plan.pantryU, Plan.pantryV, Plan.counter
	F.surface(m, u, v, 0, 1.17, 0.52, h, h + 0.036, P.Oak)
	h += 0.036
	N.cylinder(m, "Stand", u, v, h, h + 0.036, 0.136, P.Fin, DETAIL)
	N.cylinder(m, "Beaker", u, v, h + 0.036, h + 0.278, 0.102, P.Glass, DETAIL)
	N.cylinder(m, "Filter", u, v, h + 0.051, h + 0.076, 0.095, P.Stainless, DETAIL)
	N.cylinder(m, "Lid", u, v, h + 0.278, h + 0.313, 0.119, P.Fin, DETAIL)
	N.cylinder(m, "Plunger", u, v, h + 0.076, h + 0.36, 0.012, P.Stainless, DETAIL)
	N.cylinder(m, "Knob", u, v, h + 0.36, h + 0.409, 0.037, P.Walnut, DETAIL)
	for _, z in { h + 0.086, h + 0.244 } do
		N.tube(m, "Bracket", u + 0.093, v, z, u + 0.19, v, z, 0.013, P.Brass, DETAIL)
	end
	N.cylinder(m, "Handle", u + 0.19, v, h + 0.073, h + 0.257, 0.022, P.Walnut, DETAIL)
	for _, side in BOTH do
		local x = u + side * 0.389
		N.cylinder(m, "Saucer", x, v, h, h + 0.02, 0.123, P.Celadon, DETAIL)
		N.cylinder(m, "Mug", x, v, h + 0.02, h + 0.163, 0.081, P.Ceramic, DETAIL)
		N.cylinder(m, "Interior", x, v, h + 0.163, h + 0.17, 0.068, P.Fin, DETAIL)
	end
end

local TELEVISION = "Television"
local function television(parent: Instance, frame: CFrame?): Model
	assert(parent:FindFirstChild(TELEVISION) == nil, "ResidenceEntertaining: television already fitted")
	local tv = Plan.television(Walls.proud)
	local m = N.model(parent, TELEVISION)
	local function face(
		name: string,
		x: number,
		z: number,
		width: number,
		height: number,
		rear: number,
		front: number,
		finish: N.Finish
	)
		local part = N.boxAt(
			m,
			name,
			tv.u + x,
			(rear + front) / 2,
			tv.centre + z,
			width,
			rear - front,
			height,
			180,
			finish,
			DETAIL
		)
		if frame ~= nil then
			part.CFrame = frame * part.CFrame
		end
	end
	local edge = tv.bezel
	local outer = tv.width + 2 * edge
	face("WallPlate", 0, 0, 1.06, 0.47, tv.wall, tv.plate, P.Fin)
	for _, side in BOTH do
		face("Bracket", side * 0.38, 0, 0.092, 0.42, tv.plate, tv.bracket, P.Black)
	end
	face("Chassis", 0, 0, outer, tv.height + 2 * edge, tv.bracket, tv.back, P.Fin)
	for _, side in BOTH do
		face("Rail", 0, side * (tv.height + edge) / 2, outer, edge, tv.back, tv.rim, P.Black)
		face("Bezel", side * (tv.width + edge) / 2, 0, edge, tv.height, tv.back, tv.rim, P.Black)
	end
	face("Screen", 0, 0, tv.width, tv.height, tv.back, tv.rim, P.Lacquer)
	face("Glass", 0, 0, tv.width, tv.height, tv.rim, tv.front, P.Glass)
	face("Receiver", 0, -(tv.height + edge) / 2, 0.093, edge / 2, tv.rim, tv.front, P.Grate)
	return m
end

local function guest(p: Instance)
	local seat, g = Social.guestSofa, Social.guest
	sofa(p, seat.u, seat.v, 0, seat.width, seat.depth, seat.places, P.CharcoalWool)
	television(p)
	local m = N.model(p, "GuestSuite")
	-- Cushioned crown on the oak headboard with inlaid brass stops.
	local x = g.u + 1.25
	F.surface(m, x, g.v, 0, 0.3, 2.6, 1.26, 1.298, P.Brass)
	for i = -4, 4 do
		local y = g.v + i * 0.28
		local top = 1.66 - math.abs(i) * 0.042
		F.surface(m, x, y, 0, 0.23, 0.263, 1.298, top, P.TealVelvet)
		F.surface(m, x, y, 0, 0.23, 0.263, top, top + 0.023, P.Walnut)
	end
	for _, side in BOTH do
		local y = g.v + side * 0.49
		F.surface(m, g.u + 0.88, y, 0, 0.046, 0.75, 0.915, 0.929, P.TealVelvet)
		F.surface(m, g.u - 0.8 + side * 0.144, g.v, 0, 0.025, 1.76, 0.645, 0.658, P.OatmealLinen)
	end
end

-- Cloisonné bands encircle the installed celadons. Each pair has its
-- own enamel pattern and a different rhythm of inlaid bosses.
local function ceramics(p: Instance)
	for i, u in Plan.vitrines do
		local m = N.model(p, "VesselStudies")
		for _, side in BOTH do
			local x, v, h = u + side * 0.43, Plan.displayV, Plan.counter
			local size = 0.48 + side * 0.11
			local radius = size * 0.34
			N.cylinder(m, "FootRing", x, v, h + size * 0.04, h + size * 0.09, size * 0.23, P.Brass, DETAIL)
			N.cylinder(m, "NeckRing", x, v, h + size * 0.86, h + size * 0.92, size * 0.16, P.Brass, DETAIL)
			for _, s in BOTH do
				local z = h + size * (0.4 + s * 0.21)
				N.cylinder(m, "Fillet", x, v, z, z + 0.012, radius + 0.007, P.Fin, DETAIL)
			end
			local count = 4 + 2 * i
			for j = 1, count do
				local angle = j * 360 / count
				local a, b = F.offset(x, v, angle, radius - 0.006, 0)
				local c, d = F.offset(x, v, angle, radius + 0.012, 0)
				local z = h + size * (0.405 + side * (if j % 2 == 0 then 0.05 else -0.05))
				local finish = if i == 1 then P.Ceramic elseif i == 2 then P.Brass else P.Lacquer
				N.tube(m, "Enamel", a, b, z, c, d, z, size * 0.081, finish, DETAIL)
			end
		end
	end
end

local PAPER = "ProfileStudy"
local RELIEF = "TideRelief"
local SURFACE = "Surface"
local function studio(p: Instance)
	ceramics(p)
	local u, v = R.Q02.u1 - Rooms.wall / 2 - 0.08, Social.studio.v
	for i = -1, 1 do
		local m = N.model(p, PAPER)
		local y = v + i * 1.53
		F.surface(m, u - 0.009, y, 0, 0.018, 1.26, 1.02, 2.57, P.Ceramic)
		for _, side in BOTH do
			N.tube(m, "Pin", u - 0.018, y + side * 0.54, 2.49, u - 0.05, y + side * 0.54, 2.49, 0.026, P.Brass, DETAIL)
		end
	end
end

local function archive(p: Instance)
	local r = R.Q03
	local u, v = (r.u0 + r.u1) / 2, r.v0 + 2.85
	local m = N.model(p, "ArchivePacking")
	for i = 0, 2 do
		local h = Plan.counter + i * 0.112
		F.surface(m, u - 0.48, v, 0, 0.97, 0.74, h, h + 0.085, if i == 1 then P.TealVelvet else P.OatmealLinen)
		F.surface(m, u - 0.48, v, 0, 0.99, 0.76, h + 0.085, h + 0.112, P.Walnut)
		for _, side in BOTH do
			N.boxAt(m, "Clasp", u - 0.48 + side * 0.319, v + 0.389, h + 0.076, 0.083, 0.018, 0.063, 0, P.Brass, DETAIL)
		end
	end
	for i = -1, 1 do
		local y = v + i * 0.184
		local x, h = u + 0.59, Plan.counter + 0.086
		N.tube(m, "DrawingRoll", x - 0.39, y, h, x + 0.39, y, h, 0.081, P.OatmealLinen, DETAIL)
		for _, side in BOTH do
			local a = x + side * 0.233
			N.tube(m, "Binding", a - 0.027, y, h, a + 0.027, y, h, 0.086, P.CognacLeather, DETAIL)
			N.tube(m, "Core", x + side * 0.39, y, h, x + side * 0.401, y, h, 0.047, P.Walnut, DETAIL)
		end
	end
end

local function tide(p: Instance, t: Plan.Tide, index: number)
	local m = N.model(p, RELIEF)
	local stone = t.u + Plan.stoneFace
	local y = t.moon
	local h = Plan.moonHeight
	N.tube(m, "Halo", stone, y, h, stone + 0.023, y, h, t.radius + Plan.halo, P.Fin, DETAIL)
	N.tube(m, "Moon", stone + 0.023, y, h, stone + 0.062, y, h, t.radius, P.Brass, DETAIL)
	N.tube(
		m,
		"Pearl",
		stone + 0.062,
		y,
		h,
		stone + 0.074,
		y,
		h,
		t.radius * 0.82,
		if index == 2 then P.Ceramic else P.Celadon,
		DETAIL
	)
	local sign = math.sign(t.v - y)
	for i = 1, index + 1 do
		local a = t.v + sign * (0.23 + i * 0.247)
		local z = 2.55 + 0.091 * math.sin(i * 1.9 + index)
		for _, side in BOTH do
			N.tube(
				m,
				"Wing",
				stone + 0.01,
				a,
				z,
				stone + 0.01,
				a + side * 0.11,
				z + 0.066 + side * 0.022,
				0.017,
				P.Lacquer,
				DETAIL
			)
		end
	end
	for _, side in BOTH do
		F.surface(m, t.u + 0.095, t.v + side * 1.485, 0, 0.042, 0.039, 0.76, 2.9, P.Brass)
		F.surface(m, t.u + 0.095, t.v, 0, 0.042, 2.931, 1.81 + side * 1.05, 1.85 + side * 1.05, P.Brass)
	end
end

local function powder(p: Instance)
	local r = R.A07
	local m = N.model(p, "VanitySet")
	for _, side in BOTH do
		local u, v, h = r.u0 + 3.35, (r.v0 + r.v1) / 2 + side * (2 - Rooms.wall / 2 - 0.325), 0.84
		F.surface(m, u + 0.539, v, 0, 0.352, 0.283, h, h + 0.024, P.Walnut)
		for j = -1, 1 do
			local x = u + 0.539 + j * 0.107
			N.cylinder(m, "Flacon", x, v, h + 0.024, h + 0.162, 0.044, if j == 0 then P.Celadon else P.Ceramic, DETAIL)
			N.cylinder(m, "Cap", x, v, h + 0.162, h + 0.21, 0.029, P.Brass, DETAIL)
		end
		for i = 1, 3 do
			local z = h + (i - 1) * 0.047
			F.surface(m, u - 0.526, v, 0, 0.325, 0.26, z, z + 0.047, P.OatmealLinen)
			F.surface(m, u - 0.526, v - side * 0.14, 0, 0.325, 0.02, z, z + 0.047, P.TealVelvet)
		end
	end
end

local function picture(parent: Instance, frame: CFrame, index: number)
	local m = N.model(parent, Plan.titles[index])
	for _, mark in Plan.draw(index) do
		local part = Instance.new("Part")
		local depth = 0.003 + mark.depth * 0.006
		local cf = frame * CFrame.new(mark.x / S, mark.y / S, depth / (2 * S))
		part.Name = if mark.round then "Petal" else "Stroke"
		if mark.round then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(depth, mark.h, mark.w) / S
			part.CFrame = cf * CFrame.Angles(0, math.pi / 2, 0)
		else
			part.Size = Vector3.new(mark.w, mark.h, depth) / S
			part.CFrame = cf * CFrame.Angles(0, 0, mark.angle)
		end
		Kit.finish(part, P[mark.ink], DETAIL)
		part.Parent = m
	end
end

local function hang(collection: Instance, work: Instance, frame: CFrame)
	local u = R.Q02.u1 - Rooms.wall / 2 - 0.08 - 0.018
	local s = Social.studio
	for i, t in Plan.tides do
		picture(collection, frame * N.cf(t.u + Plan.stoneFace, t.v, 0, 90), i)
		picture(work, frame * N.cf(u, s.v + (i - 2) * 1.53, 1.795, -90), i + 3)
	end
	picture(work, frame * N.cf(s.u, s.v, Plan.diningTop + 0.02, 12) * CFrame.Angles(-math.pi / 2, 0, 0), 7)
end

local GROUP = table.freeze({ joinery = "Joinery", entertaining = "Entertaining", social = "Social" })
local function groups(residence: Instance)
	local joinery = assert(residence:FindFirstChild(GROUP.joinery))
	local parent = assert(joinery:FindFirstChild(GROUP.entertaining))
	return assert(parent:FindFirstChild(R.Q05.id)), assert(parent:FindFirstChild(R.Q02.id))
end

local STRANDS: { [string]: number } = table.freeze({ Spindrift = 13, Stud = 13, Swell = 12, Undertow = 12 })
local function selectArt(residence: Instance, frame: CFrame): { BasePart }
	local result: { BasePart } = {}
	local collection, work = groups(residence)
	local social = assert(residence:FindFirstChild(GROUP.social))
	local tol = D.JOINT_TOL * S
	local function grab(p: Instance, name: string, count: number, w: number?, h: number?, d: number?)
		local n = 0
		for _, part in p:GetChildren() do
			if part.Name ~= name or not part:IsA("BasePart") then
				continue
			end
			local size = part.Size * S
			if
				(w == nil or math.abs(size.X - w) <= tol)
				and (h == nil or math.abs(size.Y - h) <= tol)
				and (d == nil or math.abs(size.Z - d) <= tol)
			then
				assert(part.Anchored and not part.CanCollide and #part:GetChildren() == 0, part:GetFullName())
				table.insert(result, part)
				n += 1
			end
		end
		assert(n == count, p:GetFullName() .. " " .. name .. " count " .. n)
	end
	local function panels(p: Instance, name: string, visit: (Instance) -> ())
		local count = 0
		for _, model in p:GetChildren() do
			if model.Name == name then
				assert(model:IsA("Model"), model:GetFullName())
				visit(model)
				count += 1
			end
		end
		assert(count == #Plan.tides, name)
	end
	for _, title in Plan.titles do
		assert(collection:FindFirstChild(title) == nil and work:FindFirstChild(title) == nil, title)
	end
	panels(assert(social:FindFirstChild(R.Q05.id)), Social.collection.name, function(model)
		grab(model, SURFACE, 13, 0.165, nil, 0.088)
	end)
	panels(collection, RELIEF, function(model)
		for name, count in STRANDS do
			grab(model, name, count, nil, nil, nil)
		end
	end)
	panels(work, PAPER, function(model)
		grab(model, SURFACE, 11, nil, 0.081, nil)
	end)
	grab(work, SURFACE, 5, 0.073, 0.008, nil)
	local s = Social.studio
	local centre = frame * N.cf(s.u, s.v, Plan.diningTop + 0.024, 12)
	for _, part in result do
		if part.Parent == work then
			local pos = centre:PointToObjectSpace(part.Position) * S
			assert(math.abs(pos.X) < 0.71 / 2 and math.abs(pos.Y) <= tol and math.abs(pos.Z) <= tol, part:GetFullName())
		end
	end
	return result
end

local function paintings(residence: Instance, backup: Instance, frame: CFrame)
	assert(#backup:GetChildren() == 0, "ResidenceEntertaining: occupied archive")
	local collection, work = groups(residence)
	for _, part in selectArt(residence, frame) do
		part.Parent = backup
	end
	hang(collection, work, frame)
end
local function build(parent: Instance)
	local function group(r: Rooms.Room)
		return Kit.folder(parent, r.id)
	end
	for _, c in Plan.cases do
		cabinet(group(c.room), c)
	end
	for _, drum in Plan.drums do
		tea(group(drum.room), drum)
		if drum.room == R.A06 then
			local u, v = drum.u - 1.68, drum.v
			local yaw = -90 - math.sign(v) * 15
			Decor.dress(group(R.A06), u, v, yaw, 2.15, 0.98, 2, P.OatmealLinen)
			sofa(group(R.A06), u, v, yaw, 2.15, 0.98, 2, P.OatmealLinen)
		end
	end
	powder(group(R.A07))
	bench(group(R.A07B), R.A07B.u1 - 0.54, R.A07B.v0 + 1.88, 90, 1.55, 0.7)
	bench(group(R.Q01), R.Q01.u1 - 0.83, R.Q01.v0 + 2.17, 90, 1.8, 0.68)
	bench(group(R.Q04), R.Q04.u0 + 6.29, R.Q04.v0 + 6.62, 45, 3.4, 0.75)
	bench(group(R.Q05), R.Q05.u0 + Rooms.wall / 2 + 5.4, (R.Q05.v0 + R.Q05.v1) / 2, 90, 3, 0.74)
	salon(group(R.S01))
	dining(group(R.S02))
	cocktailBar(group(R.S03))
	cinema(group(R.S04))
	kitchen(group(R.S05))
	scullery(group(R.S06))
	pantry(group(R.S07))
	guest(group(R.Q01))
	studio(group(R.Q02))
	hang(group(R.Q05), group(R.Q02), CFrame.new())
	archive(group(R.Q03))
	for i, t in Plan.tides do
		tide(group(R.Q05), t, i)
	end
end

return table.freeze({ build = build, paintings = paintings, selectArt = selectArt, television = television })
