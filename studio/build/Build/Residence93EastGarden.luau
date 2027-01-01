--!strict
-- A freestanding reflecting tray, shaped pine and three low groups. Guard
-- planting hangs on the garden side of the bridge, outside its clear width.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
local R = require("./Residence93")
local A = require("./Residence93EastDetails")
local Plan = require("./Residence93Plan")
local Upper = require("./Residence93StructurePlan")
local P, trim = N.P, A.trim
local room = R.Room.Garden

local function stone(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	z: number,
	w: number,
	d: number,
	h: number,
	yaw: number,
	finish: N.Finish
)
	local block = N.boxAt(parent, name, u, v, z, w, d, h, yaw, finish, trim)
	assert(block:IsA("Part"), "Native box must be a Part")
	block.Shape = Enum.PartType.Ball
end

local function frond(parent: Instance, u: number, v: number, z: number, angle: number, length: number, shade: N.Finish)
	local pitch = math.rad(26)
	local x, y = F.offset(u, v, angle, 0.45 * length, 0)
	local cf = N.cf(x, y, z + 0.22 * length, angle) * CFrame.Angles(0, 0, pitch)
	Form.place(parent, "Leaf", cf, length, length * 0.244, length * 0.056, length * 0.122, shade, trim)
end

local function pine(parent: Instance, u: number, v: number, z: number, scale: number, yaw: number)
	local m = N.model(parent, "CloudPine")
	local function point(x: number, y: number)
		return F.offset(u, v, yaw, x * scale, y * scale)
	end
	for i = 1, 5 do
		local x, y = F.offset(u, v, yaw + i * 72, scale * (if i == 3 then 0.52 else 0.39), 0)
		N.tube(m, "Root", x, y, z, u, v, z + scale * 0.16, 0.061 * scale, P.Bark, trim)
	end
	local x, y, h = u, v, z
	for i, bend in { { 0.28, -0.095, 1.17 }, { -0.06, 0.17, 2.01 }, { 0.46, 0.09, 2.87 }, { 0.31, 0.24, 3.62 } } do
		local a, b = point(bend[1], bend[2])
		local high = z + bend[3] * scale
		local radius = (0.154 - 0.023 * i) * scale
		N.tube(m, "Trunk", x, y, h, a, b, high, radius, P.Bark, trim)
		stone(m, "Knot", a, b, high, 2 * radius, 2 * radius, 2 * radius, yaw, P.Bark)
		for _, sign in A.sides do
			local branch = sign * (1.59 - 0.185 * i)
			local c, e = point(bend[1] + branch, bend[2] + sign * 0.38)
			local tip = high + (0.16 + 0.13 * sign) * scale
			N.tube(m, "Limb", a, b, high, c, e, tip, radius * 0.58, P.Bark, trim)
			for j = -2, 2 do
				local turn = yaw + 72 * j + 23 * i
				local dx, dy = F.offset(c, e, turn, scale * 0.39, 0)
				local crown = tip + scale * (0.26 + 0.085 * (j % 3))
				N.tube(m, "Twig", c, e, tip, dx, dy, crown, 0.031 * scale, P.Bark, trim)
				for k = -1, 1 do
					frond(
						m,
						dx,
						dy,
						crown + scale * 0.055,
						turn + k * 51,
						scale * 0.419,
						if k == 0 then P.Lawn else P.Foliage
					)
				end
				stone(
					m,
					"Needles",
					dx,
					dy,
					crown,
					scale * 0.89,
					scale * 0.58,
					scale * 0.31,
					turn,
					if j == 1 then P.Lawn else P.Foliage
				)
			end
		end
		x, y, h = a, b, high
	end
end

-- All tray elevations are above the uncut tower slab. The off-centre
-- opening leaves a wider bank for the tree on the west.
local TRAY = table.freeze({ u = 41.85, v = 5.35, width = 7.53, depth = 4.17, corner = 1.44, base = 0.029 })
local POOL = table.freeze({
	u = 42.26,
	v = 5.51,
	width = 6.35,
	depth = 3.4,
	corner = 1.32,
	jamb = 0.052,
	bed = 0.041,
	waterline = 0.261,
	coping = 0.289,
})
local tower = N.Kit.SeoulTowers.Finish

local function retainingBank(m: Model)
	local t, p, scale = TRAY, POOL, N.MetresPerStud
	Form.rounded(m, "Foundation", t.u, t.v, t.width, t.depth, 0, t.base, 0, t.corner, P.BlackStone)
	-- Cut the stone and turf to one aperture. The footing, submerged
	-- bed and stepping stones carry feet. A hull across the void would
	-- make an avatar stand above the water.
	local mould = Instance.new("Model")
	local shift = CFrame.new((p.u - t.u) / scale, 0, (t.v - p.v) / scale)
	local function apron(name: string, w: number, d: number, r: number, lo: number, hi: number, finish: N.Finish)
		local stock = Form.place(mould, name, CFrame.new(), w, d, 1, r, finish, trim)
		local cavity = Form.place(mould, "Recess", shift, p.width, p.depth, 2, p.corner, P.BlackStone, trim)
		local pierced = Form.combine(m, name, { stock }, { cavity }, finish, trim)
		pierced.Size = Vector3.new(pierced.Size.X, (hi - lo) / scale, pierced.Size.Z)
		pierced.CFrame = N.cf(t.u, t.v, (hi + lo) / 2)
	end
	apron("Kerb", t.width, t.depth, t.corner, t.base, 0.153, P.BlackStone)
	apron("Bank", 7.36, 4.03, 1.33, 0.153, 0.225, P.Lawn)
	mould:Destroy()
end

local function wetSection(m: Model)
	local p = POOL
	local w, d, r = p.width - 2 * p.jamb, p.depth - 2 * p.jamb, p.corner - p.jamb
	Form.rounded(
		m,
		"StreamBed",
		p.u,
		p.v,
		w,
		d,
		TRAY.base,
		p.bed,
		0,
		r,
		P.BlackStone,
		{ color = tower.TowerGuardGlass[2] }
	)
	Form.rim(m, "Liner", p.u, p.v, p.width, p.depth, TRAY.base, p.waterline - 0.032, 0, p.corner, p.jamb, P.BlackStone)
	Form.rim(m, "Watermark", p.u, p.v, p.width, p.depth, p.waterline - 0.032, p.waterline, 0, p.corner, p.jamb, P.Fin)
	Form.rim(m, "Shore", p.u, p.v, p.width, p.depth, p.waterline, p.coping, 0, p.corner, p.jamb, P.Paving)
	local surface = Form.rounded(m, "StillWater", p.u, p.v, w, d, p.bed, p.waterline, 0, r, tower.TowerWater, {
		decor = true,
		Transparency = tower.TowerGuardGlass.Transparency,
		Reflectance = P.SmokedBronze.Reflectance,
		CastShadow = false,
	})
	R.water(surface, room, false)
end

-- Small, irregular shingle fans leave the middle clear and give a
-- submerged depth reference from both sides of the garden.
local function shingle(m: Model)
	local rocks = { P.Paving, tower.TowerRock, P.BlackStone, tower.TowerGiwa }
	for i, bank in
		{
			{ 41.48, 6.67 },
			{ 42.78, 6.51 },
			{ 44.21, 6.24 },
			{ 44.69, 5.48 },
			{ 44.25, 4.7 },
			{ 43.68, 4.38 },
			{
				42.29,
				4.39,
			},
		}
	do
		for j = 1, 9 do
			local angle = i * 29 + j * 137.5
			local x, y = F.offset(bank[1], bank[2], angle, 0.128 * math.sqrt(j - 1), 0)
			local r = 0.044 + 0.009 * ((i + 3 * j) % 6)
			stone(m, "Pebble", x, y, POOL.bed + r * 0.9, 2 * r, 2 * r, 2 * r, angle, rocks[1 + (i + j) % #rocks])
		end
	end
	for i = 1, 4 do
		local x, y = 41.64 + 0.47 * i, 5.24 + 0.14 * math.sin(i)
		local angle = 84 + 9 * i
		Form.rounded(m, "Footing", x, y, 0.36, 0.268, POOL.bed, POOL.waterline - 0.014, angle, 0.134, P.BlackStone)
		Form.rounded(
			m,
			"SteppingStone",
			x,
			y,
			0.513,
			0.379,
			POOL.waterline - 0.014,
			POOL.waterline + 0.084,
			angle,
			0.177,
			tower.TowerRock
		)
	end
end

local function tray(parent: Instance)
	local m = N.model(parent, "ReflectingTray")
	retainingBank(m)
	wetSection(m)
	shingle(m)
	for i, spot in
		{
			{ 39.8, 5.41, 1.213 },
			{ 39.24, 4.48, 0.56 },
			{ 40.43, 6.57, 0.58 },
			{ 41.72, 5.96, 0.41 },
			{ 41.7, 4.31, 0.63 },
			{
				43,
				4.13,
				0.35,
			},
		}
	do
		local x, y, r = spot[1], spot[2], spot[3]
		local crest = 0.479
		stone(m, "Island", x, y, (POOL.bed + crest) / 2, 2 * r, 1.94 * r, crest - POOL.bed, 17 * i, P.Lawn)
		for j = 1, 5 do
			local a, b = F.offset(x, y, 72 * j, r * 0.44, 0)
			stone(m, "Moss", a, b, 0.445, 0.95 * r, 0.71 * r, 0.38 * r, 72 * j, P.Foliage)
		end
	end
	pine(m, 39.8, 5.41, 0.414, 1.03, 12)
	for _, u in { 39.22, 40.65 } do
		N.cylinder(m, "Well", u, 4.47, POOL.bed, 0.514, 0.086, P.Fin, trim)
		Form.rim(m, "Lip", u, 4.47, 0.19, 0.19, 0.514, 0.565, 0, 0.095, 0.016, P.Brass)
		local glow = N.cylinder(m, "WellLight", u, 4.47, 0.514, 0.565, 0.079, P.Glow, trim)
		R.light(N.Kit.light(glow, "Lamp"), room)
	end
end

local function planting(parent: Instance)
	local m = N.model(parent, "LinkGarden")
	local t = A.at(m, 35.26, -5.84, 0)
	A.rounded(t, 3.87, 3.28, 0, 0.256, 0.69, P.Stone)
	A.rounded(t, 3.68, 3.09, 0.256, 0.315, 0.61, P.Lawn)
	for _, p in { { 34.14, -4.99, 0.36 }, { 36.14, -5.58, 0.59 }, { 34.67, -6.5, 0.41 } } do
		pine(m, p[1], p[2], 0.315, p[3], 8)
	end
	for i = 0, 6 do
		stone(m, "Bank", 33.89 + i * 0.447, -6.74, 0.346, 0.56, 0.41, 0.29, i * 67, P.Paving)
	end
end

local function bridge(parent: Instance)
	local deck = Upper.decks.garden
	local h, u = Upper.level, deck[1]
	for _, s in A.sides do
		local v = 4.48 * s
		local t = A.at(N.model(parent, "SpecimenRail"), u - 0.139, v, 90)
		Form.bowl(t.model, "Trough", u - 0.139, v, 1.63, 0.278, h, h + 0.171, 90, 0.101, 0.021, P.Fin)
		A.edge(t, "Soil", 0.08, 0, 0, 1.57, 0.235, h + 0.021, h + 0.165, P.Bark, trim)
		for i = -4, 4 do
			local a, b = t.point(i * 0.161, 0)
			local high = h + 0.336 + 0.045 * (i % 3)
			N.tube(t.model, "Stem", a, b, h + 0.165, a, b, high, 0.012, P.Bark, trim)
			for j = -2, 2 do
				frond(
					t.model,
					a,
					b,
					high - 0.045 + math.abs(j) * 0.021,
					180 + 37 * j + 3 * i,
					0.213 - 0.019 * math.abs(j),
					if j == 0 then P.Lawn else P.Foliage
				)
			end
		end
	end
end

local function build(parent: Instance)
	local m = N.model(parent, room)
	tray(m)
	planting(m)
	bridge(m)
	for _, s in A.sides do
		A.rug(m, 53.7, 4.25 * s, 6.25, 2.2)
		A.sofa(
			m,
			53.56,
			4.45 * s,
			if s == 1 then 180 else 0,
			4.16,
			1.35,
			4,
			if s == 1 then P.TealVelvet else P.OatmealLinen
		)
		for _, u in { 51, 56.14 } do
			A.drum(m, u, 4.3 * s, 0.36)
			A.lamp(m, room, u, 4.3 * s, A.low, 0.4)
		end
	end
	A.rug(m, 41.95, -5.39, 7.65, 4.31)
	A.sofa(m, 41.72, -6.56, 0, 4.15, 1.36, 4, P.TealVelvet)
	A.chair(m, 39.16, -4.46, -115, 1.4, 1.36, P.OatmealLinen)
	A.chair(m, 44.73, -4.54, 117, 1.42, 1.38, P.OatmealLinen)
	local t = A.table(m, 41.93, -4.86, 0, 2.67, 1.12)
	A.tea(t, 0, 0, A.low)
	A.drum(m, 44.56, -6.66, 0.35)
	A.lamp(m, room, 44.56, -6.66, A.low, 0.43)
	F.planter(m, 39.03, -6.65, 0, 0.49, 1.53)
	-- The solid prep return faces the garden between the pond and ovens.
	A.panel(m, Plan.rooms.Prep.u1 + Plan.typical / 2 + 0.014, 8.3, -90, room)
end
return table.freeze({ build = build })
