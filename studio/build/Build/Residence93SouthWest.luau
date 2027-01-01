--!strict
-- West of the bar, furnishing sheet 03. Both sound rooms face the west
-- gallery independently. Keep the entire approach west of B1 clear.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture").fitted
local A = require("./Residence93EastDetails")
local Bath = require("./Residence93Bath")
local Fit = require("./Residence93SouthFit")
local C = require("./Residence93EastCabinets")
local R = require("./Residence93")
local Plan = require("./Residence93Plan")
local P, BOTH, TRIM = N.P, Fit.both, Fit.decor
local CIN, KARA, REC = R.Room.Cinema, R.Room.Karaoke, R.Room.Records
local WALL = Fit.wall("SoundBarrier")
local WEST = WALL.at + WALL.depth / 2
local ENTRY = Fit.wall("SoundLobby")
local EAST = ENTRY.at - ENTRY.depth / 2
local DIVIDE = Fit.wall("Screening")
local TOP = Plan.rooms.Cinema.ceiling
local AXIS = (Plan.rooms.Cinema.u0 + Plan.rooms.Cinema.u1) / 2
local function lining(m: Instance, v0: number, v1: number)
	local p = N.model(m, "AcousticLining")
	local n = math.ceil((v1 - v0) / 0.86)
	local pitch = (v1 - v0) / n
	N.box(p, "Absorber", WEST, v0, 0, WEST + 0.055, v1, TOP, P.Hood, TRIM)
	for i = 1, n do
		local v = v0 + (i - 0.5) * pitch
		N.boxAt(p, "TimberRail", WEST + 0.083, v - pitch / 2 + 0.018, TOP / 2, 0.056, 0.036, TOP, 0, P.Walnut, TRIM)
		N.boxAt(
			p,
			"AcousticTextile",
			WEST + 0.082,
			v + 0.018,
			TOP / 2,
			0.054,
			pitch - 0.036,
			TOP - 0.11,
			0,
			P.CharcoalWool,
			TRIM
		)
	end
	local y = if v0 > DIVIDE.at then v0 else v1
	local side = if v0 > DIVIDE.at then 1 else -1
	N.boxAt(p, "InnerSkin", (WEST + EAST) / 2, y + side * 0.029, TOP / 2, EAST - WEST, 0.058, TOP, 0, P.Walnut, TRIM)
	for i = 1, 10 do
		local w = (EAST - WEST) / 10
		N.boxAt(
			p,
			"Baffle",
			WEST + (i - 0.5) * w,
			y + side * 0.078,
			TOP / 2,
			w - 0.028,
			0.04,
			TOP - 0.16,
			0,
			P.CharcoalWool,
			TRIM
		)
	end
	-- Exit guide has its own constant source, independent of the room dimmer.
	local x = EAST - 0.25
	local centre = if side > 0 then ENTRY.doors[2].centre else ENTRY.doors[1].centre
	local exit = N.boxAt(p, "ExitWash", x, centre, TOP - 0.033, 0.26, 1.9, 0.066, 0, P.Glow, TRIM)
	N.Kit.light(exit, "Trough")
end

local function recliner(parent: Instance, u: number, v: number, side: number)
	local m = N.model(parent, "Recliner")
	local t = A.at(m, u, v, 180)
	local p = t.panel
	local h = Fit.seatTop + 0.092
	local w = 1.278
	p("Inset", 0, -0.13, w - 0.24, 1.41, 0, 0.113, P.BlackStone)
	p("ReclineMechanism", 0, -0.13, w - 0.13, 1.51, 0.113, h - 0.206, P.Fin)
	p("Cushion", 0, -0.058, 0.926, 0.827, h - 0.206, h - 0.037, Fit.taupe, TRIM)
	p("Piping", 0, -0.058, 0.935, 0.836, h - 0.037, h - 0.024, P.CognacLeather, TRIM)
	local seat = p("Seat", 0, -0.058, 0.926, 0.827, h - 0.024, h, Fit.taupe, Fit.seat)
	local function slope(
		name: string,
		y: number,
		z: number,
		width: number,
		d: number,
		rise: number,
		angle: number,
		finish: N.Finish
	)
		local a, b = t.point(0, y)
		local part = N.boxAt(m, name, a, b, z, width, d, rise, 180, finish, TRIM)
		part.CFrame *= CFrame.Angles(math.rad(angle), 0, 0)
	end
	slope("Back", -0.682, 0.738, 1, 0.278, 1.05, 14, Fit.taupe)
	slope("HeadRoll", -0.621, 1.119, 0.76, 0.162, 0.246, 14, P.OatmealLinen)
	p("Footrest", 0, 0.656, 0.927, 0.588, 0.219, 0.423, Fit.taupe)
	for _, s in BOTH do
		p("Arm", s * 0.552, -0.227, 0.174, 1.288, 0.246, 0.664, Fit.taupe)
		p("Leather", s * 0.552, -0.227, 0.174, 1.288, 0.664, 0.709, P.CognacLeather, TRIM)
		p("Stitch", s * 0.419, 0.656, 0.008, 0.545, 0.423, 0.428, P.OatmealLinen, TRIM)
		p("Seam", 0, 0.656 + s * 0.268, 0.818, 0.008, 0.423, 0.428, P.OatmealLinen, TRIM)
	end
	t.round("CupRing", side * 0.552, 0.208, 0.709, 0.726, 0.078, P.Brass)
	t.round("DrinksWell", side * 0.552, 0.208, 0.726, 0.729, 0.065, P.Hood)
	return seat
end

local function screens(parent: Instance)
	local m = N.model(parent, "Projection")
	-- Each roller keeps its head fixed and compresses the sheet vertically.
	local t = A.at(m, EAST - 0.027, -38.84, 90)
	t.panel("Remote", 0, 0, 0.56, 0.054, 1, 1.28, P.Lacquer, TRIM)
	local function key(name: string, i: number)
		return t.panel(name, i * 0.176, 0.04, 0.134, 0.026, 1.074, 1.206, P.Brass, TRIM)
	end
	local function roller(
		name: string,
		button: BasePart,
		kind: R.Slide,
		v: number,
		z: number,
		w: number,
		stock: N.Finish
	)
		local head = N.Kit.Residence.ViewHead
		N.boxAt(m, "Roller", AXIS, v, (TOP + head) / 2, w + 0.075, 0.146, TOP - head, 0, P.Fin, TRIM)
		local panel = N.boxAt(m, name, AXIS, v, (head + z) / 2, w, 0.041, head - z, 0, stock, TRIM)
		R.slide(button, panel, kind, Vector3.new(0, panel.Size.Y, 0))
		return panel
	end
	roller("Blackout", key("Shade", -1), R.Slide.Blackout, -Plan.faceV + 0.14, Fit.floor, 8.34, P.Black)
	local v = -43.98
	local screen = roller("ProjectionSurface", key("Roll", 1), R.Slide.Screen, v, 0.432, 6.32, P.Ceramic)
	R.device(key("Show", 0), screen, R.Device.Cinema, CIN)
	for _, s in BOTH do
		local x = AXIS + s * 3.73
		N.boxAt(m, "Isolation", x, v, 0.053, 0.749, 0.74, 0.106, 0, P.Fin)
		N.boxAt(m, "Speaker", x, v, 0.883, 0.668, 0.636, 1.554, 0, P.Lacquer)
		for _, h in { 0.462, 1.082, 1.47 } do
			local r = if h > 1.4 then 0.082 else 0.24
			N.tube(m, "Cone", x, v + 0.318, h, x, v + 0.355, h, r, P.Grate, TRIM)
			N.tube(m, "DustCap", x, v + 0.355, h, x, v + 0.385, h, r * 0.41, P.Fin, TRIM)
		end
	end
end

local function cinema(parent: Instance)
	local edge = DIVIDE.at - DIVIDE.depth / 2
	lining(parent, -Plan.faceV, edge)
	Fit.vent(parent, -26.6, -34, TOP)
	local u, v = -23.94, edge - 0.485
	C.case(parent, u, v, 180, 6.29, 0.694, 0.944, C.Stock.Glass)
	for _, s in BOTH do
		Fit.lamp(parent, CIN, u + s * 2.71, v, 0.944)
	end
	for i = -1, 1 do
		C.bottle(A.at(parent, u, v, 0), 1.41 + i * 0.198, 0, 0.944, P.BrownGlass)
		N.cylinder(parent, "SnackBowl", u - 0.43 + i * 0.358, v, 0.944, 1.057, 0.158, P.Ceramic, TRIM)
		for j = 1, 5 do
			local a, b = F.offset(u - 0.43 + i * 0.358, v, j * 72, 0.08, 0)
			N.cylinder(parent, "RiceCracker", a, b, 1.057, 1.082, 0.043, P.Oak, TRIM)
		end
	end
	for _, row in { -36.74, -36.74 - 3.8 } do
		for _, s in BOTH do
			local centre = AXIS + s * 1.322
			local left = recliner(parent, centre + 0.652, row, -1)
			local right = recliner(parent, centre - 0.652, row, 1)
			R.pair(left, right, R.Pose.Recline)
		end
	end
	Fit.panel(parent, CIN, EAST - 0.014, -39.52, 90)
	screens(parent)
end

local function microphone(m: Instance, x: number, y: number, h: number)
	local yaw = -34
	local function section(name: string, start: number, finish: number, radius: number, material: N.Finish)
		local a, b = F.offset(x, y, yaw, 0, start)
		local c, d = F.offset(x, y, yaw, 0, finish)
		return N.tube(m, name, a, b, h, c, d, h, radius, material, TRIM)
	end
	local body = section("Microphone", -0.168, 0.128, 0.034, P.Grate)
	local collar = section("Collar", 0.128, 0.156, 0.041, P.Brass)
	local head = section("Mesh", 0.156, 0.246, 0.058, P.Fin)
	N.boxAt(m, "Rest", x - 0.06, y - 0.09, h - 0.049, 0.119, 0.079, 0.029, yaw, P.Walnut, TRIM)
	R.device(head, body, R.Device.Mic, KARA)
	R.prop(body, { collar, head })
end

local function karaoke(parent: Instance)
	local edge = DIVIDE.at + DIVIDE.depth / 2
	lining(parent, edge, Plan.rooms.Karaoke.v1 - WALL.depth / 2)
	Fit.vent(parent, -27.4, -31.6, TOP)
	local u, v = -23.765, -29.14
	local radius = 6.34 / 2
	N.cylinder(parent, "Rug", u, v, Fit.floor, Fit.floor + 0.012, radius + 0.214, Fit.taupe, TRIM)
	N.cylinder(parent, "Binding", u, v, Fit.floor + 0.012, Fit.floor + 0.021, radius + 0.132, P.OatmealLinen, TRIM)
	N.cylinder(parent, "DeepPile", u, v, Fit.floor + 0.021, Fit.floor + 0.028, radius + 0.098, Fit.moss, TRIM)
	Fit.crescent(parent, { u = u, v = v, r = radius, depth = 1.113, start = 60, span = 248, count = 10 }, Fit.moss)
	for _, s in BOTH do
		Fit.lamp(parent, KARA, -27.07, v + s * 2.86, 0)
		F.planter(parent, -26.24, v + s * 2.86, 0, 0.266, 1.1)
	end
	local tableTop = A.table(parent, u, v, 0, 2.31, 1.37)
	local h = A.low
	A.rounded(tableTop, 2.21, 1.27, h, h + 0.037, 0.4, P.Glow)
	h += 0.037
	local base = tableTop.panel("Controller", 0, 0, 0.452, 0.356, h, h + 0.038, P.Lacquer, TRIM)
	R.light(N.Kit.light(base, "Lamp"), KARA)
	for i, p in { { -19.97, -26.18, 165, 1.59 }, { -20.27, -31.3, 72, 2.19 } } do
		local x, y, yaw, w = p[1], p[2], p[3], p[4]
		local t = A.at(N.model(parent, "KaraokeDisplay"), x, y, yaw)
		t.panel("Foot", 0, 0, w * 0.62, 0.413, 0, 0.066, P.Fin)
		t.panel("Spine", 0, 0, 0.134, 0.099, 0.066, 0.969, P.Fin)
		t.panel("Bezel", 0, 0, w, 0.133, 0.969, 2.18, P.Lacquer)
		local display = t.panel("Screen", 0, 0.078, w - 0.064, 0.023, 1, 2.15, P.Black, TRIM)
		local side = if i == 1 then -1 else 1
		local key = tableTop.panel("Queue", side * 0.096, 0, 0.14, 0.205, h + 0.038, h + 0.048, P.Brass, TRIM)
		R.device(key, display, R.Device.Karaoke, KARA)
		microphone(parent, u + side * 0.57, v, h + 0.064)
	end
	C.case(parent, -19.326, -31.557, 90, 1.798, 0.64, 0.76, C.Stock.Glass)
	Fit.panel(parent, KARA, EAST - 0.014, -30.47, 90)
end

local function powder(parent: Instance)
	local wc = Plan.rooms.BarWC
	local room = R.Room.WC3
	local inner = Plan.typical / 2
	Bath.wc(parent, room, -12.36, wc.v1 - inner - 0.47, 180)
	Bath.vanity(parent, room, wc.u0 + inner + 0.33, -29.642, -90, 2.457)
	F.planter(parent, -15.264, -26.803, 0, 0.315, 1.36)
	A.panel(parent, -14.48, wc.v0 + inner + 0.014, 0, room)
end

local function records(parent: Instance)
	local u, v = -8, -40.18
	N.cylinder(parent, "WoolBorder", u, v, Fit.floor, Fit.floor + 0.012, 2.942, P.OatmealLinen, TRIM)
	N.cylinder(parent, "SagePile", u, v, Fit.floor + 0.012, Fit.floor + 0.024, 2.855, Fit.moss, TRIM)
	Fit.crescent(parent, { u = u, v = v, r = 2.952, depth = 1.082, start = 102, span = 107, count = 5 }, P.TealVelvet)
	A.chair(parent, -6.754, -40.76, 65, 1.34, 1.32, P.CognacLeather)
	local t = A.drum(parent, -8.468, -39.94, 0.64)
	A.tea(t, 0, 0, A.low)
	Fit.lamp(parent, REC, -8, -37.93, 0)
	Fit.lamp(parent, REC, -11.156, -41.613, 0)
	Fit.bins(parent, REC, -7.575, -34.903, 0, 3.5, 1.119, 5)
	-- Stop short of the perpendicular bank's fully extended first drawer.
	Fit.drawers(parent, -11.23, -43.937, 0, 13.09, 0.704, 0.774, 12, Fit.folios)
	Fit.drawers(parent, -3.55, -39.702, 90, 8.9, 0.71, 0.774, 8, Fit.folios)
	for i = 0, 3 do
		local x = -16.79 + i * 3.647
		Fit.sleeve(parent, REC, x, -44.014, 0, 0.774, if i % 2 == 0 then Fit.ink else P.Celadon)
		Fit.lamp(parent, REC, x + 0.67, -43.951, 0.774)
	end
	for i = 0, 2 do
		local y = -42.76 + i * 2.98
		Fit.sleeve(parent, REC, -3.56, y, 90, 0.774, P.Brass)
		Fit.lamp(parent, REC, -3.55, y + 0.731, 0.774)
	end
	F.planter(parent, -17.601, -42.405, 0, 0.419, 1.69)
	Fit.panel(parent, REC, Plan.rooms.Bar.u0 - Plan.typical / 2 - 0.014, -33.4, 90)
end

return table.freeze({ cinema = cinema, karaoke = karaoke, powder = powder, records = records })
