--!strict
-- The grand, seasonal sweets, south window conversations and screened
-- botanical alcove. The cabinet backs face the pantry walk on its own axis.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
local A = require("./Residence93EastDetails")
local D = require("./ResidenceSocialDecor").fitted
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
		Form.rounded(
			t.model,
			"Pedal",
			KEY_U + i * 0.067,
			KEY_V + 0.21,
			0.044,
			0.269,
			0.112,
			0.135,
			0,
			0.021,
			P.Brass,
			TRIM
		)
		t.round("Rod", i * 0.067, 0.328, 0.135, 0.603, 0.009, P.Fin)
	end
	local key = t.panel("Piano", 0, 0.172, 1.27, 0.043, 0.893, 0.922, P.Brass, TRIM)
	R.device(key, lid, R.Device.Piano, PIANO)
	for _, p in { { -0.71, 0.289 }, { 0.71, 0.289 }, { -0.423, LENGTH - 0.263 } } do
		local x, y = p[1], p[2]
		t.round("Caster", x, y, 0, 0.056, 0.066, P.Brass)
		Form.rounded(t.model, "Leg", KEY_U + x, KEY_V + y, 0.105, 0.105, 0.105, 0.602, 0, 0.019, P.Lacquer)
		t.round("Socket", x, y, 0.558, 0.602, 0.095, P.Brass)
		t.round("Reed", x, y, 0.141, 0.157, 0.079, P.Brass)
		t.round("Foot", x, y, 0.056, 0.115, 0.079, P.Fin)
	end
end

-- Follow the S-shaped cheek in the same plane for the soundboard,
-- the gold edge on its underside, and the hinged lid.
local function cheek(): { Fit.Node }
	local nodes: { Fit.Node } = { { at = 0, rise = 1.618 }, { at = 1.038, rise = 1.618 } }
	local function trace(n: number, y1: number, x1: number, y2: number, x2: number, y3: number, x3: number)
		local start = nodes[#nodes]
		for i = 1, n do
			local s = i / n
			local a, b, c, d = (1 - s) ^ 3, 3 * (1 - s) ^ 2 * s, 3 * (1 - s) * s * s, s ^ 3
			table.insert(
				nodes,
				{ at = a * start.at + b * y1 + c * y2 + d * y3, rise = a * start.rise + b * x1 + c * x2 + d * x3 }
			)
		end
	end
	trace(12, 1.391, 1.618, 1.617, 1.018, 1.866, 0.898)
	trace(7, 2.048, 0.81, 2.304, 0.8, 2.468, 0.742)
	trace(7, 2.617, 0.69, 2.741, 0.552, LENGTH, 0.4)
	return nodes
end

local function soundboard(m: Instance, t: A.Frame)
	local left = -0.808
	local angle = math.rad(31)
	local axis = N.cf(KEY_U + left, KEY_V, 0)
	local nodes = cheek()
	local function plate(name: string, y: number, tilt: number, thickness: number, stock: N.Finish, opts: N.Options?)
		local cf = axis * CFrame.new(0, y / N.MetresPerStud, 0) * CFrame.Angles(0, 0, tilt - math.pi / 2)
		return Fit.profile(m, name, cf, thickness, nodes, stock, opts)
	end
	plate("Soundboard", 0.679, 0, 0.114, P.Walnut, { CanCollide = true })
	plate("Underside", 0.612, 0, 0.02, P.Lacquer, TRIM)
	plate("Lid", 0.994, angle, 0.05, P.Lacquer, TRIM)
	-- The rim is formed by overlapping bent staves joined as one casting.
	local blanks = Instance.new("Folder")
	local parts: { BasePart } = {}
	for i = 2, #nodes do
		local a, b = nodes[i - 1], nodes[i]
		local x0, y0 = t.point(left + a.rise, a.at)
		local x1, y1 = t.point(left + b.rise, b.at)
		local span = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
		local turn = math.deg(math.atan2(y1 - y0, x1 - x0))
		table.insert(
			parts,
			N.boxAt(
				blanks,
				"Cheek",
				(x0 + x1) / 2,
				(y0 + y1) / 2,
				0.86,
				span + 0.009,
				0.066,
				0.248,
				turn,
				P.Lacquer,
				TRIM
			)
		)
		N.tube(m, "BrassLip", x0, y0, 0.989, x1, y1, 0.989, 0.009, P.Brass, TRIM)
		local function lifted(x: number, y: number)
			return KEY_U + left + x * math.cos(angle), KEY_V + y, 0.994 + x * math.sin(angle)
		end
		local u, v, h = lifted(a.rise, a.at)
		local x, y, z = lifted(b.rise, b.at)
		N.tube(m, "LidEdge", u, v, h, x, y, z, 0.008, P.Brass, TRIM)
	end
	Form.combine(m, "BentRim", parts, {}, P.Lacquer, TRIM)
	blanks:Destroy()
	t.panel("Spine", left, 0.5 * LENGTH, 0.065, LENGTH, 0.736, 0.97, P.Lacquer)
	t.panel("Tail", -0.61, LENGTH - 0.02, 0.41, 0.04, 0.736, 0.97, P.Lacquer)
	Form.rounded(m, "Harp", KEY_U, KEY_V + 0.331, 1.48, 0.154, 0.736, 0.819, 0, 0.052, P.Brass, TRIM)
	local x, y = t.point(0.79, 1.12)
	N.tube(m, "Prop", x, y, 0.912, x - 0.39, y + 0.084, 0.967 + (0.4 - left) * math.tan(angle), 0.022, P.Fin, TRIM)
	for i = 0, 37 do
		local a = i / 37
		local b, c = t.point(-0.689 + a * 1.378, 0.329)
		local e, f = t.point(-0.609 + a * 1.253, 2.584 - 1.55 * math.sqrt(a))
		N.tube(
			m,
			"String",
			b,
			c,
			0.826,
			e,
			f,
			0.832,
			if i < 9 then 0.004 else 0.0025,
			if i < 9 then P.Brass else P.Stainless,
			TRIM
		)
		N.cylinder(m, "Pin", b, c, 0.818, 0.843, 0.008, P.Fin, TRIM)
		N.cylinder(m, "BridgePin", e, f, 0.736, 0.843, 0.009, P.Fin, TRIM)
	end
end

local function pianoTrim(m: Instance, t: A.Frame)
	for _, x in BOTH do
		Form.rounded(
			m,
			"KeyCheek",
			KEY_U + x * 0.77,
			KEY_V + 0.088,
			0.079,
			0.232,
			0.702,
			0.839,
			0,
			0.029,
			P.Lacquer,
			TRIM
		)
		local a, b = t.point(x * 0.057, 0.33)
		local e, f = t.point(x * 0.323, 0.474)
		N.tube(m, "LyreBrace", a, b, 0.219, e, f, 0.612, 0.014, P.Brass, TRIM)
	end
	for i = 1, 4 do
		local y = KEY_V + i * 0.563
		N.tube(m, "Hinge", KEY_U - 0.834, y - 0.121, 0.983, KEY_U - 0.834, y + 0.121, 0.983, 0.017, P.Brass, TRIM)
		for _, s in BOTH do
			Fit.bead(m, "Finial", KEY_U - 0.834, y + s * 0.124, 0.983, 0.019, P.Fin)
		end
	end
	for _, p in { { -0.67, 2.4 }, { -0.285, 1.72 }, { 0.071, 1.24 }, { 0.514, 0.893 } } do
		local a, b = t.point(p[1], 0.424)
		local e, f = t.point(p[1] - 0.036, p[2])
		N.tube(m, "Strut", a, b, 0.77, e, f, 0.785, 0.026, P.Brass, TRIM)
		N.tube(m, "Underbrace", a, b, 0.603, e, f, 0.598, 0.031, P.Walnut, TRIM)
		N.cylinder(m, "Bolt", e, f, 0.736, 0.818, 0.03, P.Brass, TRIM)
	end
end

local function piano(parent: Instance)
	local m = N.model(parent, "ConcertGrand")
	local t = A.at(m, KEY_U, KEY_V, 0)
	D.rug(parent, 13.009, -27.895, 0, 6.725, 5.29, P.OatmealLinen, Fit.taupe)
	keyboard(t)
	soundboard(m, t)
	pianoTrim(m, t)
	A.bench(parent, KEY_U, -29.66, 0, 1.256, 0.456, 2, Fit.ink)
	Fit.sofa(parent, 16.77, -27.493, 90, 3.308, 1.211, 3, P.TealVelvet)
	A.drum(parent, 16.745, -29.707, 0.336)
	Fit.lamp(parent, PIANO, 16.745, -29.707, A.low)
	F.planter(parent, 17.832, -29.325, 0, 0.296, 1.39)
	Fit.panel(parent, PIANO, SCREEN.at + SCREEN.depth / 2 + 0.014, -27.38, -90)
	-- Keep a full aisle behind the cold case. Applied timber panels sit
	-- inside the 0.2 m margin between the service wall and that aisle.
	local w = SERVICE.hi - SERVICE.lo
	local pitch = w / 16
	for i = 1, 16 do
		local x = SERVICE.lo + (i - 0.5) * pitch
		local y = SERVICE.at - SERVICE.depth / 2
		Fit.face(parent, "FittedPanel", N.cf(x, y - 0.021, 1.252, 180), pitch - 0.018, 2.096, 0.042, 0.021, P.Walnut)
		Fit.bezel(parent, "Bookmatch", N.cf(x, y - 0.045, 1.183, 180), pitch - 0.096, 1.454, 0.006, 0.11, 0.009, P.Oak)
		N.boxAt(parent, "Reveal", x, y - 0.051, 1.978, pitch - 0.018, 0.018, 0.033, 0, P.Brass, TRIM)
	end
end

local function sweet(parent: Instance, x: number, y: number, h: number, finish: N.Finish)
	local t = A.at(parent, x, y, 0)
	A.plate(t, 0, 0, h, 0.11, 0.023, P.Ceramic)
	t.round("Washi", 0, 0, h + 0.012, h + 0.018, 0.081, P.OatmealLinen)
	local mochi = Fit.bead(parent, "Nerikiri", x, y, h + 0.065, 0.047, finish)
	local petals: { BasePart } = {}
	for i = 1, 5 do
		local a, b = F.offset(x, y, i * 72, 0.034, 0)
		table.insert(petals, Fit.bead(parent, "Petal", a, b, h + 0.063, 0.031, finish))
	end
	table.insert(petals, Fit.bead(parent, "Pollen", x, y, h + 0.109, 0.01, P.Ceramic))
	R.prop(mochi, petals)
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
	Form.rim(m, "BearingRace", u, v, 0.645, 0.645, 0.046, 0.057, yaw, 0.3225, 0.018, P.Brass, TRIM)
	for _, s in BOTH do
		Fit.arc(m, "Channel", N.cf(u, v, h + 0.149, yaw + s * 53), 0.446, 0.609, 106, 0.602, P.TealVelvet)
		Fit.arc(m, "Welt", N.cf(u, v, h + 0.459, yaw + s * 53), 0.442, 0.614, 106, 0.018, P.CognacLeather)
		local a, b = t.point(s * 0.508, 0.147)
		N.cylinder(m, "EndRoll", a, b, h - 0.152, h + 0.467, 0.079, P.TealVelvet, TRIM)
	end
	local roll = N.cf(u, v, h + 0.168, yaw) * CFrame.new(0, 0, 0.337 / N.MetresPerStud)
	Fit.face(m, "Lumbar", roll, 0.552, 0.321, 0.144, 0.117, Fit.moss)
end

local function sweets(parent: Instance)
	local u, v = 23.491, -34.484
	local m = N.model(parent, "Wagashi")
	local front = -31.59
	local flavours = table.freeze({ P.Oak, P.Celadon, P.Lager, P.Walnut, P.Ceramic })
	D.rug(m, u, v + 0.471, 0, 7.21, 6.678, P.OatmealLinen, P.CognacLeather)
	Fit.drawers(m, u, front, 180, 5.414, 0.643, 0.921, 6, function(drawer, x, y, z, index)
		local cool =
			Form.bowl(drawer, "ChillTray", x, y, 0.688, 0.402, z, z + 0.056, 0, 0.042, 0.009, P.Stainless, TRIM)
		for j = -1, 1 do
			local food = sweet(drawer, x + j * 0.222, y, z + 0.009, flavours[(index + j) % #flavours + 1])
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
	Form.rounded(m, "OakFoot", u, v, 2.261, 0.726, 0, h - 0.076, 0, 0.361, P.Walnut)
	Form.rim(m, "Toe", u, v, 2.279, 0.744, 0.028, 0.046, 0, 0.369, 0.022, P.Brass, TRIM)
	A.rounded(t, 3.051, 1.208, h - 0.076, h - 0.052, 0.544, P.Brass)
	A.rounded(t, 3.023, 1.178, h - 0.052, h, 0.54, P.Lacquer)
	for i = 1, 5 do
		local x = u + (i - 3) * 0.475
		local food = sweet(m, x, v - 0.108, h, flavours[i])
		local button = N.cylinder(m, "Pick", x, v + 0.188, h, h + 0.027, 0.068, P.Brass, TRIM)
		R.device(button, food, R.Device.Wagashi, SWEETS)
	end
	Form.bowl(m, "TeaCaddy", u, v + 0.371, 0.172, 0.172, h, h + 0.118, 0, 0.086, 0.012, P.Celadon, TRIM)
	t.round("Knop", 0, 0.371, h + 0.144, h + 0.169, 0.029, P.Brass)
	t.round("Lid", 0, 0.371, h + 0.118, h + 0.144, 0.09, P.Walnut)
	for _, s in BOTH do
		A.cup(t, s * 0.331, 0.36, h, 0.075, 0.098, P.Ceramic)
		t.round("Tea", s * 0.331, 0.36, h + 0.068, h + 0.076, 0.058, P.BrownGlass)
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

-- A plum branch relief follows the inner radius of the canopy without
-- faceted backing panels. Distance is measured along the unfolded lining.
local function botanical(m: Instance, u: number, v: number, w: number, h: number, r: number, depth: number)
	local rise = h + math.pi * r / 2
	local run = rise + depth
	local thickness = 0.068
	N.boxAt(m, "BotanicalField", u, v, h / 2, w, thickness, h, 0, Fit.moss, TRIM)
	local curve = N.cf(u, v - r, h) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0, 3 * math.pi / 4, 0)
	Fit.arc(m, "CurvedLining", curve, r - thickness / 2, r + thickness / 2, 90, w, Fit.moss)
	N.boxAt(m, "BotanicalField", u, v - r - depth / 2, h + r, w, depth, thickness, 0, Fit.moss, TRIM)
	for _, s in BOTH do
		local x = u + s * (w / 2 + 0.015)
		local frame = N.cf(x, v - r, h) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0, 3 * math.pi / 4, 0)
		Fit.arc(m, "BowedEdge", frame, r - 0.051, r + 0.051, 90, 0.03, P.Brass)
		N.boxAt(m, "Heel", x, v, h / 2, 0.03, 0.102, h, 0, P.Brass, TRIM)
		N.boxAt(m, "Reed", x, v - r - depth / 2, h + r, 0.03, depth, 0.102, 0, P.Brass, TRIM)
	end
	local function point(x: number, s: number, inset: number)
		local a = math.clamp((s - h) / r, 0, math.pi / 2)
		local y = v - r + (r - inset) * math.cos(a) - math.max(0, s - rise)
		local z = math.min(s, h) + (r - inset) * math.sin(a)
		return u + x, y, z, a
	end
	local function twig(x0: number, t0: number, x1: number, t1: number, radius: number)
		local a, b, c = point(x0, t0, 0.044)
		local d, e, f = point(x1, t1, 0.044)
		N.tube(m, "Twig", a, b, c, d, e, f, radius, P.Brass, TRIM)
	end
	local function blossom(x: number, y: number, angle: number)
		local a, b, c, rake = point(x, y, 0.062)
		local frame = N.cf(a, b, c) * CFrame.Angles(rake, 0, 0)
		for i = 1, 5 do
			local cf = frame
				* CFrame.Angles(0, 0, angle + i * 2 * math.pi / 5)
				* CFrame.new(0.058 / N.MetresPerStud, 0, 0)
			Fit.face(m, "Petal", cf, 0.106, 0.073, 0.016, 0.036, P.Ceramic)
		end
		Fit.bead(m, "Stamen", a, b, c, 0.028, P.Brass)
	end
	for k = -3, 3 do
		local function branch(s: number)
			return k * w / 8.27 + 0.23 * math.sin(k * 1.3 + s * 1.81) + 0.09 * math.sin(s * 3.44 + k)
		end
		local high = run - 0.18 - 0.19 * (k % 3)
		for j = 1, 32 do
			local start = (j - 1) * high / 32 + 0.08
			local stop = j * high / 32 + 0.08
			local x = branch(stop)
			twig(branch(start), start, x, stop, 0.017 - 0.009 * j / 32)
			if j % 3 == 0 then
				local side = if (j + k) % 2 == 0 then -1 else 1
				local dx = x + side * (0.177 + 0.053 * math.sin(j - k))
				twig(x, stop, dx, stop + 0.122, 0.008)
				local a, b, c, tilt = point(dx, stop + 0.122, 0.058)
				local frame = N.cf(a, b, c) * CFrame.Angles(tilt, 0, 0) * CFrame.Angles(0, 0, side * 0.69)
				Fit.face(m, "Leaf", frame, 0.231, 0.078, 0.024, 0.038, if j % 2 == 0 then P.Oak else P.Celadon)
				if (j + k) % 4 == 1 then
					blossom(x, stop, j + k)
				end
			end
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
	botanical(m, u, y, w, h, r, 1.983)
	local tableU, tableV = 31, -41.489
	Fit.sofa(parent, 28.456, tableV, -90, 2.767, 1.084, 2, P.OatmealLinen)
	Fit.sofa(parent, 33.657, tableV, 90, 2.767, 1.084, 2, Fit.moss)
	local t = A.drum(parent, tableU, tableV, 0.735)
	A.tea(t, 0, 0, A.low)
	for _, s in BOTH do
		local x = tableU + s * 0.974
		N.cylinder(m, "Cord", x, tableV, 2.258, h + r - 0.034, 0.009, P.Fin, TRIM)
		N.cylinder(m, "Cap", x, tableV, 2.204, 2.258, 0.135, P.Brass, TRIM)
		local light = Form.rim(m, "Silk", x, tableV, 0.278, 0.278, 1.933, 2.204, 0, 0.139, 0.008, P.Fabric, TRIM)
		Form.rim(m, "FinishingRing", x, tableV, 0.285, 0.285, 1.921, 1.933, 0, 0.1425, 0.012, P.Brass, TRIM)
		N.cylinder(m, "Lens", x, tableV, 1.952, 1.967, 0.131, P.Ceramic, TRIM)
		N.cylinder(m, "Collar", x, tableV, 2.258, 2.321, 0.039, P.Brass, TRIM)
		N.cylinder(m, "Rose", x, tableV, h + r - 0.061, h + r - 0.034, 0.097, P.Fin, TRIM)
		R.light(N.Kit.light(light, "Lamp"), QUIET)
		R.glow(light, QUIET)
	end
	local side = A.at(m, x1 - 0.655, v - 0.28, 180)
	local cx, cy = side.point(0, 0.076)
	Fit.bezel(m, "Coffer", N.cf(cx, cy, 1.252, 180), 1.116, 1.497, 0.582, 0.114, 0.058, P.Walnut)
	Fit.bezel(m, "Reveal", N.cf(cx, cy - 0.299, 1.252, 180), 1.085, 1.466, 0.018, 0.099, 0.011, P.Brass)
	side.panel("SilkBack", 0, -0.179, 1.027, 0.037, 0.555, 1.956, Fit.ink, TRIM)
	for i = 1, 2 do
		local bottom = 0.484 + (i - 1) * 0.66
		side.panel("Shelf", 0, 0.125, 1.01, 0.487, bottom + 0.08, bottom + 0.125, P.Fin)
		bottom += 0.08
		for j = -1, 1 do
			local a, b = side.point(j * 0.29, 0.143)
			local foot = bottom + 0.045
			local radius = 0.101 - j * j * 0.016
			side.round("Foot", j * 0.29, 0.143, foot, foot + 0.045, radius * 0.682, P.Walnut)
			Fit.bead(m, "Celadon", a, b, foot + radius + 0.022, radius, if i == 1 then P.Celadon else P.Ceramic)
			local mouth = foot + 0.305 + j * 0.034
			Form.bowl(
				m,
				"Neck",
				a,
				b,
				0.079,
				0.079,
				foot + 2 * radius + 0.011,
				mouth,
				0,
				0.0395,
				0.009,
				P.Celadon,
				TRIM
			)
			Form.rim(m, "GiltLip", a, b, 0.089, 0.089, mouth, mouth + 0.01, 0, 0.0445, 0.011, P.Brass, TRIM)
		end
	end
	local light = side.panel("Wash", 0, 0.218, 0.944, 0.23, 1.867, 1.902, P.Glow, TRIM)
	R.light(N.Kit.light(light, "CaseGlow"), QUIET)
	A.panel(parent, 27.172, y - 0.071, 180, QUIET)
end

return table.freeze({ piano = piano, sweets = sweets, windows = windows, alcove = alcove })
