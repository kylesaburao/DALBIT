--!strict
-- The grand, seasonal sweets, south window conversations and screened
-- botanical alcove. The cabinet backs face the pantry walk on its own axis.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local A = require("./Residence93EastDetails")
local D = require("./ResidenceSocialDecor")
local Fit = require("./Residence93SouthFit")
local R = require("./Residence93")
local P, BOTH, TRIM = N.P, Fit.both, Fit.decor
local PIANO, SWEETS, QUIET = R.Room.Piano, R.Room.Wagashi, R.Room.Alcove
local KEY_U, KEY_V = 14.17, -29.02
local LENGTH = 2.77
local SERVICE = Fit.wall("ServiceSouth")
local SCREEN = Fit.wall("LoungeEast")

local function keyboard(t: A.Frame)
	local count = 52
	local pitch = 1.455 / count
	local sharp = table.freeze({ true, false, true, true, false, true, true }) -- A through G
	local lid = t.panel("Fallboard", 0, 0.213, 1.473, 0.055, 0.793, 0.989, P.Lacquer)
	for i = 1, count do
		local x = (i - (count + 1) / 2) * pitch
		t.panel("Ivory", x, 0.091, pitch - 0.002, 0.182, 0.736, 0.788, P.Ceramic, TRIM)
		if i < count and sharp[(i - 1) % #sharp + 1] then
			t.panel("Ebony", x + pitch / 2, 0.128, 0.016, 0.108, 0.788, 0.821, P.Hood, TRIM)
		end
	end
	t.panel("Lyre", 0, 0.366, 0.18, 0.119, 0.174, 0.632, P.Lacquer)
	for i = -1, 1 do
		t.panel("Pedal", i * 0.067, 0.21, 0.044, 0.269, 0.112, 0.135, P.Brass, TRIM)
		t.round("Rod", i * 0.067, 0.328, 0.135, 0.603, 0.009, P.Fin)
	end
	local key = t.panel("Piano", 0, 0.172, 1.27, 0.043, 0.893, 0.922, P.Brass, TRIM)
	R.device(key, lid, R.Device.Piano, PIANO)
	for _, p in { { -0.71, 0.289 }, { 0.71, 0.289 }, { -0.423, LENGTH - 0.263 } } do
		local x, y = p[1], p[2]
		t.round("Caster", x, y, 0, 0.056, 0.066, P.Brass)
		t.panel("Leg", x, y, 0.108, 0.108, 0.056, 0.622, P.Lacquer)
		t.round("Foot", x, y, 0.056, 0.115, 0.079, P.Fin)
	end
end

-- Sections run between matching stations of the rim, soundboard and
-- raised lid. All three share the same curved cheek and bass hinge.
local function soundboard(m: Instance, t: A.Frame)
	local left = -0.808
	local angle = math.rad(31)
	local hinge = N.cf(KEY_U + left, KEY_V, 0.97) * CFrame.Angles(0, 0, angle)
	local outline = {
		{ 0, 0.81 },
		{ 1.117, 0.81 },
		{ 1.37, 0.664 },
		{ 1.66, 0.277 },
		{ 1.817, 0.101 },
		{ 2.203, -0.011 },
		{ 2.508, -0.068 },
		{ 2.677, -0.225 },
		{ LENGTH, -0.408 },
	}
	for i = 2, #outline do
		local a, b = outline[i - 1], outline[i]
		local steps = if a[2] == b[2] then 1 else 5
		local d = (b[1] - a[1]) / steps
		for j = 1, steps do
			local y = a[1] + (j - 0.5) * d
			local right = a[2] + (b[2] - a[2]) * (j - 0.5) / steps
			local w, x = right - left, (left + right) / 2
			t.panel("Soundboard", x, y, w, d, 0.622, 0.736, P.Lacquer)
			if i > 2 then
				t.panel("Plate", x - 0.018, y, w - 0.082, d, 0.736, 0.779, P.Walnut, TRIM)
			end
			local lid = t.panel("Lid", x, y, w, d, 0.97, 1.015, P.Lacquer, TRIM)
			lid.CFrame = hinge * CFrame.new(w / 2 / N.MetresPerStud, 0.0225 / N.MetresPerStud, -y / N.MetresPerStud)
		end
		local x0, y0 = t.point(a[2], a[1])
		local x1, y1 = t.point(b[2], b[1])
		local length = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
		local turn = math.deg(math.atan2(y1 - y0, x1 - x0))
		N.boxAt(m, "BentRim", (x0 + x1) / 2, (y0 + y1) / 2, 0.851, length, 0.066, 0.274, turn, P.Lacquer)
		N.tube(m, "BrassLip", x0, y0, 0.989, x1, y1, 0.989, 0.013, P.Brass, TRIM)
	end
	t.panel("Spine", left, 0.5 * LENGTH, 0.065, LENGTH, 0.736, 0.97, P.Lacquer)
	t.panel("Tail", -0.61, LENGTH - 0.02, 0.41, 0.04, 0.736, 0.97, P.Lacquer)
	t.panel("Harp", 0, 0.331, 1.48, 0.154, 0.736, 0.819, P.Brass, TRIM)
	local x, y = t.point(0.79, 1.12)
	N.tube(m, "Prop", x, y, 0.912, x - 0.39, y + 0.084, 0.97 + (0.4 - left) * math.tan(angle), 0.022, P.Fin, TRIM)
	for i = 0, 37 do
		local a = i / 37
		local b, c = t.point(-0.689 + a * 1.378, 0.329)
		local e, f = t.point(-0.609 + a * 1.253, 2.584 - 1.55 * math.sqrt(a))
		N.tube(m, "String", b, c, 0.826, e, f, 0.832, 0.004, P.Brass, TRIM)
		N.cylinder(m, "Pin", b, c, 0.818, 0.843, 0.008, P.Fin, TRIM)
		N.cylinder(m, "BridgePin", e, f, 0.736, 0.843, 0.009, P.Fin, TRIM)
	end
end

local function piano(parent: Instance)
	local m = N.model(parent, "ConcertGrand")
	local t = A.at(m, KEY_U, KEY_V, 0)
	D.rug(parent, 13.009, -27.895, 0, 6.725, 5.29, P.OatmealLinen, Fit.taupe)
	keyboard(t)
	soundboard(m, t)
	A.bench(parent, KEY_U, -29.66, 0, 1.256, 0.456, 2, Fit.ink)
	Fit.sofa(parent, 16.77, -27.493, 90, 3.308, 1.211, 3, P.TealVelvet)
	A.drum(parent, 16.745, -29.707, 0.336)
	Fit.lamp(parent, PIANO, 16.745, -29.707, A.low)
	F.planter(parent, 17.522, -29.325, 0, 0.296, 1.39)
	Fit.panel(parent, PIANO, SCREEN.at + SCREEN.depth / 2 + 0.014, -27.38, -90)
	-- Keep a full aisle behind the cold case. Applied timber panels sit
	-- inside the 0.2 m margin between the service wall and that aisle.
	local w = SERVICE.hi - SERVICE.lo
	local pitch = w / 16
	for i = 1, 16 do
		local x = SERVICE.lo + (i - 0.5) * pitch
		local y = SERVICE.at - SERVICE.depth / 2
		N.boxAt(parent, "FittedPanel", x, y - 0.021, 1.252, pitch - 0.018, 0.042, 2.096, 0, P.Walnut, TRIM)
		N.boxAt(parent, "Reveal", x, y - 0.051, 1.978, pitch - 0.018, 0.018, 0.033, 0, P.Brass, TRIM)
	end
end

local function sweet(parent: Instance, x: number, y: number, h: number, finish: N.Finish)
	N.cylinder(parent, "Saucer", x, y, h, h + 0.013, 0.121, P.Ceramic, TRIM)
	N.cylinder(parent, "Washi", x, y, h + 0.013, h + 0.02, 0.093, P.OatmealLinen, TRIM)
	local mochi = N.cylinder(parent, "Nerikiri", x, y, h + 0.02, h + 0.088, 0.063, finish, TRIM)
	for i = 1, 5 do
		local a, b = F.offset(x, y, i * 72, 0.031, 0)
		N.cylinder(parent, "Petal", a, b, h + 0.088, h + 0.102, 0.019, P.Ceramic, TRIM)
	end
	return mochi
end

local function swivel(parent: Instance, u: number, v: number, yaw: number)
	local m = N.model(parent, "Swivel")
	local h = N.Kit.Plan.SEAT_Z * N.MetresPerStud
	local t = A.at(m, u, v, yaw)
	t.round("Foot", 0, 0, 0, 0.046, 0.438, P.Fin)
	t.round("Bearing", 0, 0, 0.046, h - 0.212, 0.114, P.Brass)
	t.round("Pan", 0, 0, h - 0.212, h - 0.162, 0.483, P.Walnut)
	t.round("Pad", 0, 0, h - 0.162, h, 0.525, P.TealVelvet)
	local seat = N.boxAt(m, "Seat", u, v, h - 0.049, 0.672, 0.662, 0.1, yaw, P.Invisible, Fit.seat)
	R.seat(seat, R.Pose.Sit)
	for i = -10, 10 do
		local angle = i * 10
		local a, b = F.offset(u, v, yaw + angle, 0, -0.527)
		local rise = 0.428 + 0.137 * math.cos(math.rad(angle))
		N.boxAt(m, "Channel", a, b, h + (rise - 0.158) / 2, 0.089, 0.165, rise + 0.158, yaw + angle, P.TealVelvet)
		N.boxAt(m, "Welt", a, b, h + rise + 0.007, 0.088, 0.147, 0.014, yaw + angle, P.CognacLeather, TRIM)
	end
end

local function sweets(parent: Instance)
	local u, v = 23.491, -34.484
	local m = N.model(parent, "Wagashi")
	local front = -31.59
	local flavours = table.freeze({ P.Oak, P.Celadon, P.Lager, P.Walnut, P.Ceramic })
	D.rug(m, u, v + 0.471, 0, 7.21, 6.678, P.OatmealLinen, P.CognacLeather)
	Fit.drawers(m, u, front, 180, 5.414, 0.643, 0.921, 6, function(drawer, x, y, z, index)
		local cool = N.boxAt(drawer, "ChillTray", x, y, z + 0.028, 0.738, 0.402, 0.056, 0, P.Stainless, TRIM)
		for j = -1, 1 do
			local food = sweet(drawer, x + j * 0.247, y, z + 0.056, flavours[(index + j) % #flavours + 1])
			if j == 0 then
				R.device(cool, food, R.Device.Wagashi, SWEETS)
			end
		end
	end)
	for _, s in BOTH do
		Fit.lamp(m, SWEETS, u + s * 2.294, front, 0.921)
		swivel(m, u + s * 2.565, v, if s > 0 then 76 else -76)
	end
	Fit.sofa(m, u, -36.336, 0, 4.48, 1.231, 4, P.OatmealLinen)
	local t = A.at(m, u, v, 0)
	local h = A.low
	t.panel("OakFoot", 0, 0, 2.261, 0.726, 0, h - 0.076, P.Walnut)
	A.rounded(t, 3.051, 1.208, h - 0.076, h - 0.052, 0.544, P.Brass)
	A.rounded(t, 3.023, 1.178, h - 0.052, h, 0.54, P.Lacquer)
	for i = 1, 5 do
		local x = u + (i - 3) * 0.475
		local food = sweet(m, x, v - 0.108, h, flavours[i])
		local button = N.cylinder(m, "Pick", x, v + 0.188, h, h + 0.027, 0.068, P.Brass, TRIM)
		R.device(button, food, R.Device.Wagashi, SWEETS)
	end
	t.round("TeaCaddy", 0, 0.371, h, h + 0.118, 0.086, P.Celadon)
	t.round("Lid", 0, 0.371, h + 0.118, h + 0.144, 0.09, P.Walnut)
	for _, s in BOTH do
		t.round("Cup", s * 0.331, 0.36, h, h + 0.098, 0.075, P.Ceramic)
		t.round("Tea", s * 0.331, 0.36, h + 0.098, h + 0.104, 0.059, P.BrownGlass)
	end
	A.panel(parent, 28.874, -31.5, 90, SWEETS)
end

local function windows(parent: Instance)
	local u, v = 22.17, -40.319
	D.rug(parent, u, v, 0, 8.062, 5.873, P.OatmealLinen, Fit.taupe)
	Fit.sofa(parent, 19.562, v, -90, 3.713, 1.383, 3, P.TealVelvet)
	Fit.sofa(parent, 24.734, v, 90, 3.713, 1.421, 3, P.OatmealLinen)
	A.books(parent, u, v - 0.96, 90, 2.092, 1.064)
	local t = A.table(parent, u, v + 1.125, 0, 1.471, 1.128)
	A.tea(t, 0, 0, A.low)
	Fit.lamp(parent, QUIET, 25.975, -38.485, 0)
	F.planter(parent, 18.418, -42.938, 0, 0.426, 1.58)
	F.planter(parent, 26.46, -42.938, 0, 0.426, 1.52)
	-- A separate pair tucked below C1. The shelf stops before the glass.
	D.rug(parent, 14, -42.311, 0, 7.054, 2.957, P.OatmealLinen, P.Walnut)
	A.chair(parent, 12.446, -42.017, -78, 1.506, 1.473, Fit.ink)
	A.chair(parent, 15.323, -42.017, 77, 1.506, 1.473, P.CognacLeather)
	A.books(parent, 13.841, -42.084, 0, 0.798, 0.79)
	F.planter(parent, 16.942, -42.465, 0, 0.397, 1.511)
	Fit.drawers(parent, 13.91, -44.011, 0, 7.438, 0.536, 0.724, 7, Fit.folios)
	Fit.lamp(parent, QUIET, 11, -44.011, 0.724)
end

-- Each leaf and its supporting stem are set in the tangent plane of
-- the canopy, continuing the wall pattern over the curve.
local function botanical(m: Instance, frame: CFrame, width: number, height: number, i: number)
	local function mark(
		name: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		angle: number,
		stock: N.Finish
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(w, h, d) / N.MetresPerStud
		p.CFrame = frame
			* CFrame.new(x / N.MetresPerStud, y / N.MetresPerStud, z / N.MetresPerStud)
			* CFrame.Angles(0, 0, angle)
		N.Kit.finish(p, stock, TRIM)
		p.Parent = m
	end
	mark("BotanicalField", 0, 0, 0, width, height, 0.068, 0, Fit.moss)
	for col = -5, 5 do
		local x = col * width / 12
		mark("Stem", x, 0, 0.039, 0.012, height, 0.01, 0, P.Brass)
		local n = math.max(1, math.floor(height / 0.226))
		for j = 1, n do
			local side = if (col + i + j) % 2 == 0 then 1 else -1
			local y = height * ((j - 0.5) / n - 0.5)
			mark(
				"Leaf",
				x + side * 0.089,
				y,
				0.05,
				0.214,
				0.055,
				0.012,
				side * 0.458,
				if j % 2 == 0 then P.Walnut else P.Oak
			)
		end
	end
end

local function alcove(parent: Instance)
	local m = N.model(parent, "Canopy")
	local x0, x1, v = 26.65, 34.885, -38.75
	local u = (x0 + x1) / 2
	local w = x1 - x0
	local h, r = 2.094, 0.914
	N.box(m, "Backing", x0, v - 0.042, 0, x1, v + 0.042, h, P.Walnut)
	local y = v - 0.076
	botanical(m, N.cf(u, y, h / 2), w, h, 0)
	for i = 1, 6 do
		local step = math.pi / 12
		local a = (i - 0.5) * step
		local frame = N.cf(u, y - r * (1 - math.cos(a)), h + r * math.sin(a)) * CFrame.Angles(a, 0, 0)
		botanical(m, frame, w, 2 * r * math.tan(step / 2), i)
	end
	local depth = 1.983
	botanical(m, N.cf(u, y - r - depth / 2, h + r) * CFrame.Angles(math.pi / 2, 0, 0), w, depth, 7)
	local tableU, tableV = 31, -41.489
	Fit.sofa(parent, 28.456, tableV, -90, 2.767, 1.084, 2, P.OatmealLinen)
	Fit.sofa(parent, 33.657, tableV, 90, 2.767, 1.084, 2, Fit.moss)
	local t = A.drum(parent, tableU, tableV, 0.735)
	A.tea(t, 0, 0, A.low)
	for _, s in BOTH do
		local x = tableU + s * 0.974
		N.cylinder(m, "Cord", x, tableV, 2.258, h + r - 0.034, 0.009, P.Fin, TRIM)
		N.cylinder(m, "Cap", x, tableV, 2.204, 2.258, 0.135, P.Brass, TRIM)
		local light = N.cylinder(m, "Silk", x, tableV, 1.933, 2.204, 0.139, P.Fabric, TRIM)
		R.light(N.Kit.light(light, "Lamp"), QUIET)
		R.glow(light, QUIET)
	end
	local side = A.at(m, x1 - 0.655, v - 0.28, 180)
	side.panel("Coffer", 0, 0, 1.084, 0.316, 0.52, 1.984, P.Walnut)
	for i = 1, 2 do
		local bottom = 0.484 + (i - 1) * 0.66
		side.panel("Shelf", 0, 0.196, 1.084, 0.39, bottom, bottom + 0.045, P.Fin)
		for j = -1, 1 do
			side.round("Celadon", j * 0.29, 0.271, bottom + 0.045, bottom + 0.294, 0.087, P.Celadon)
			side.round("Neck", j * 0.29, 0.271, bottom + 0.294, bottom + 0.377, 0.037, P.Ceramic)
		end
	end
	local light = side.panel("Wash", 0, 0.218, 0.944, 0.23, 1.833, 1.868, P.Glow, TRIM)
	R.light(N.Kit.light(light, "CaseGlow"), QUIET)
	A.panel(parent, 27.172, y - 0.071, 180, QUIET)
end

return table.freeze({ piano = piano, sweets = sweets, windows = windows, alcove = alcove })
