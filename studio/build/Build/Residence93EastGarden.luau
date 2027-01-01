--!strict
-- The garden is composed looking west from the upper bridge. The skyline
-- ledge faces the opposite way, on the lower floor beyond the crossing.
-- overlook builds just the additional fittings in construction coordinates.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
local R = require("./Residence93")
local A = require("./Residence93EastDetails")
local Plan = require("./Residence93Plan")
local Upper = require("./Residence93StructurePlan")
local Floor = require("./ResidenceFloorsPlan")
local P, trim = N.P, A.trim
local room = R.Room.Garden
local NAME = table.freeze({
	tray = "ReflectingTray",
	water = "StillWater",
	pine = "CloudPine",
	knot = "Knot",
	group = "SkyGarden",
	ledge = "SkylineLedge",
	cap = "WalnutRest",
	canopy = "TrainedBoughs",
	bank = "RockGarden",
})
local TREE = table.freeze({ u = 39.8, v = 5.41, base = 0.414, scale = 1.03, yaw = 12 })
local BENDS = table.freeze({
	{ 0.28, -0.095, 1.17 },
	{ -0.06, 0.17, 2.01 },
	{ 0.46, 0.09, 2.87 },
	{ 0.31, 0.24, 3.62 },
})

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

local function knot(u: number, v: number, z: number, scale: number, yaw: number, bend: { number })
	local a, b = F.offset(u, v, yaw, bend[1] * scale, bend[2] * scale)
	return a, b, z + bend[3] * scale
end

local function pine(parent: Instance, u: number, v: number, z: number, scale: number, yaw: number)
	local m = N.model(parent, NAME.pine)
	local function point(x: number, y: number)
		return F.offset(u, v, yaw, x * scale, y * scale)
	end
	for i = 1, 5 do
		local x, y = F.offset(u, v, yaw + i * 72, scale * (if i == 3 then 0.52 else 0.39), 0)
		N.tube(m, "Root", x, y, z, u, v, z + scale * 0.16, 0.061 * scale, P.Bark, trim)
	end
	local x, y, h = u, v, z
	for i, bend in BENDS do
		local a, b, high = knot(u, v, z, scale, yaw, bend)
		local radius = (0.154 - 0.023 * i) * scale
		N.tube(m, "Trunk", x, y, h, a, b, high, radius, P.Bark, trim)
		stone(m, NAME.knot, a, b, high, 2 * radius, 2 * radius, 2 * radius, yaw, P.Bark)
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
	local surface = Form.rounded(m, NAME.water, p.u, p.v, w, d, p.bed, p.waterline, 0, r, tower.TowerWater, {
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
	local m = N.model(parent, NAME.tray)
	retainingBank(m)
	wetSection(m)
	shingle(m)
	for i, spot in
		{
			{ TREE.u, TREE.v, 1.213 },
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
	pine(m, TREE.u, TREE.v, TREE.base, TREE.scale, TREE.yaw)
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

-- The trunk's main limbs run almost along the bridge sightline. Train a
-- second, transverse tier from each lower knot, leaving sky between pads.
local function treeKnot(level: number): (number, number, number)
	return knot(TREE.u, TREE.v, TREE.base, TREE.scale, TREE.yaw, BENDS[level])
end

local function crown(parent: Instance)
	local m = N.model(parent, NAME.canopy)
	local function fan(level: number, u: number, v: number, z: number, angle: number, spread: number)
		local x, y, h = treeKnot(level)
		N.tube(m, "Bough", x, y, h, u, v, z, 0.056, P.Bark, trim)
		stone(m, "Elbow", u, v, z, 0.132, 0.124, 0.129, angle, P.Bark)
		for j = -1, 1 do
			local turn = angle + 41 * j
			local a, b = F.offset(u, v, turn, spread * (if j == 0 then 1 else 0.72), 0)
			local high = z + spread * (0.32 + 0.14 * j)
			N.tube(m, "Fork", u, v, z, a, b, high, 0.027, P.Bark, trim)
			stone(m, "Cloud", a, b, high, 0.83, 0.46, 0.214, turn, P.Foliage)
			for k = -2, 2 do
				frond(m, a, b, high + 0.06, turn + 32 * k, 0.364, if k % 2 == 0 then P.Lawn else P.Greens)
			end
		end
	end
	fan(1, 40.96, 4.87, 1.68, -34, 0.69)
	fan(2, 39.93, 6.4, 2.67, 63, 0.53)
	fan(3, 39.87, 4.51, 3.71, -86, 0.59)
end

-- The tall rear stone and two low noses frame the crossing. The open
-- channel on the north is the attendant's skimming run. Each sedge roots
-- in a moss pocket in the lee of a sloping rock, just above the water.
local function bank(parent: Instance)
	local m = N.model(parent, NAME.bank)
	local function cluster(u: number, v: number, yaw: number, height: number)
		local t = A.at(m, u, v, yaw)
		local b, w = POOL.bed, POOL.waterline
		stone(m, "Outcrop", u, v, b + height / 2, 0.47, 0.32, height, yaw, tower.TowerRock)
		local a, c = t.point(-0.199, -0.06)
		stone(m, "Shoulder", a, c, b + 0.32 * height, 0.305, 0.242, 0.64 * height, yaw + 25, P.BlackStone)
		a, c = t.point(0.208, 0.088)
		stone(m, "Toe", a, c, (b + w) / 2, 0.33, 0.27, w - b + 0.066, yaw - 26, P.Paving)
		local x, y = t.point(0.197, 0.104)
		stone(m, "Pocket", x, y, w + 0.027, 0.241, 0.205, 0.113, yaw, P.Lawn)
		for i = -3, 3 do
			local pitch = math.rad(70 - 9 * math.abs(i))
			local span = height * (0.88 - 0.08 * math.abs(i))
			local start = N.cf(x, y, w + 0.062, yaw + i * 29) * CFrame.Angles(0, 0, pitch)
			local cf = start * CFrame.new(span / (2 * N.MetresPerStud), 0, 0)
			Form.place(m, "Sedge", cf, span, 0.049, 0.012, 0.0245, if i % 2 == 0 then P.Greens else P.Foliage, trim)
		end
	end
	cluster(41.16, 5.32, -33, 0.823)
	cluster(44.46, 4.71, 53, 0.612)
	cluster(44.21, 6.01, -37, 0.455)
end

-- A standing rest east of the bridge and south of the gallery axis. Its
-- normal points through the clear lower loggia, away from the sheer stack.
local function skyline(parent: Instance)
	local m = N.model(parent, NAME.ledge)
	local t = A.at(m, 61, -4, -58)
	local d, scale = N.Kit.Detail, N.MetresPerStud
	local top = Floor.top + N.Kit.Plan.BALUSTRADE_H * scale
	local base, foot = top - d.LEAN_LEDGE_T * scale, Floor.top + d.LEAN_FOOT_Z * scale
	local line = d.WELT_D * scale
	local span = 0.486
	for _, side in A.sides do
		local x = side * span
		A.edge(t, "Shoe", 0.071, x, 0, 0.181, 0.317, Floor.top, Floor.top + 0.055, P.BlackStone)
		A.edge(t, "Collar", 0.042, x, 0, 0.125, 0.236, Floor.top + 0.055, Floor.top + 0.077, P.Brass, trim)
		A.edge(t, "Fin", 0.037, x, 0, 0.098, 0.209, Floor.top + 0.077, base - line, P.Walnut)
		A.edge(t, "Saddle", 0.044, x, 0, 0.168, 0.257, base - line, base, P.Fin, trim)
		t.panel("HeelBracket", x, -0.131, 0.041, 0.094, foot - line, foot + line, P.Fin, trim)
	end
	local a, b = t.point(-span, -0.167)
	local c, e = t.point(span, -0.167)
	N.tube(m, "FootRail", a, b, foot, c, e, foot, d.LEDGE_RAIL_R * scale, P.Brass, trim)
	A.edge(t, "Reveal", 0.149, 0, 0, 1.394, 0.298, base, base + line, P.Brass, trim)
	A.edge(t, NAME.cap, 0.16, 0, 0, 1.44, 0.32, base + line, top, P.Walnut)
	-- The gilt disc and tapering reflection run toward the viewer. The
	-- two ends of the rail are bare for resting forearms.
	t.round("Moon", 0, 0.055, top, top + line, 0.061, P.Brass)
	for i, width in { 0.215, 0.162, 0.184, 0.092 } do
		A.edge(t, "Glint", line / 2, 0, -i * 0.029, width, line, top, top + line, P.Brass, trim)
	end
end

local function overlook(parent: Instance): Model
	local m = N.model(parent, NAME.group)
	crown(m)
	bank(m)
	skyline(m)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and not p.CanCollide then
			p.CanQuery = false
		end
	end
	return m
end

local function build(parent: Instance)
	local m = N.model(parent, room)
	tray(m)
	planting(m)
	bridge(m)
	overlook(m)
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
return table.freeze({
	build = build,
	overlook = overlook,
	names = NAME,
	pool = POOL,
	treeKnot = treeKnot,
	knotCount = #BENDS,
})
