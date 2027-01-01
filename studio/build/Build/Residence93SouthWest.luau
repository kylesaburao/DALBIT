--!strict
-- West of the bar, furnishing sheet 03. Both sound rooms face the west
-- gallery independently. Keep the entire approach west of B1 clear.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local M = N.MetresPerStud
local F = require("./ResidenceFurniture").fitted
local A = require("./Residence93EastDetails")
local Bath = require("./Residence93Bath")
local Fit = require("./Residence93SouthFit")
local C = require("./Residence93EastCabinets")
local R = require("./Residence93")
local Attr = require("./Residence93Names").Attr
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
		Form.rounded(
			p,
			"TimberRail",
			WEST + 0.083,
			v - pitch / 2 + 0.018,
			0.056,
			0.036,
			0,
			TOP,
			0,
			0.017,
			P.Walnut,
			TRIM
		)
		local outer = N.cf(WEST + 0.082, v + 0.018, TOP / 2, -90)
		Fit.face(p, "AcousticTextile", outer, pitch - 0.036, TOP - 0.11, 0.054, 0.108, P.CharcoalWool)
		Fit.bezel(
			p,
			"FeltPiping",
			outer * CFrame.new(0, 0, -0.027 / M),
			pitch - 0.088,
			TOP - 0.162,
			0.009,
			0.082,
			0.009,
			Fit.taupe
		)
	end
	local y = if v0 > DIVIDE.at then v0 else v1
	local side = if v0 > DIVIDE.at then 1 else -1
	N.boxAt(p, "InnerSkin", (WEST + EAST) / 2, y + side * 0.029, TOP / 2, EAST - WEST, 0.058, TOP, 0, P.Walnut, TRIM)
	for i = 1, 10 do
		local w = (EAST - WEST) / 10
		local outer = N.cf(WEST + (i - 0.5) * w, y + side * 0.078, TOP / 2, if side > 0 then 0 else 180)
		Fit.face(p, "Baffle", outer, w - 0.028, TOP - 0.16, 0.04, 0.133, P.CharcoalWool)
		Fit.bezel(
			p,
			"Binding",
			outer * CFrame.new(0, 0, -0.02 / M),
			w - 0.108,
			TOP - 0.24,
			0.011,
			0.093,
			0.014,
			Fit.taupe
		)
	end
	-- Exit guide has its own constant source, independent of the room dimmer.
	local x = EAST - 0.25
	local centre = if side > 0 then ENTRY.doors[2].centre else ENTRY.doors[1].centre
	local exit = N.boxAt(p, "ExitWash", x, centre, TOP - 0.033, 0.26, 1.9, 0.066, 0, P.Glow, TRIM)
	N.Kit.light(exit, "Trough")
end

local CHAIR, TIER = "Recliner", "ScreeningTier"
local REAR, PITCH = -36.74, 3.8
local STEPS, RISE, RUN = 7, 0.186, 0.235
local function recliner(parent: Instance, u: number, v: number, side: number, elevation: number)
	local m = N.model(parent, CHAIR)
	local t = A.at(m, u, v, 180)
	local h = Fit.seatTop + 0.092
	local w = 1.278
	local function base(
		name: string,
		y: number,
		width: number,
		depth: number,
		low: number,
		high: number,
		material: N.Finish
	)
		local a, b = t.point(0, y)
		Form.rounded(m, name, a, b, width, depth, low, high, 180, 0.119, material)
	end
	base("Inset", -0.13, w - 0.24, 1.41, 0, 0.113, P.BlackStone)
	base("ReclineMechanism", -0.13, w - 0.13, 1.51, 0.113, h - 0.206, P.Fin)
	local x, y = t.point(0, -0.058)
	Form.rounded(m, "Cushion", x, y, 0.926, 0.827, h - 0.206, h, 180, 0.128, Fit.taupe, TRIM)
	Form.rim(m, "Piping", x, y, 0.935, 0.836, h - 0.037, h - 0.024, 180, 0.1325, 0.009, P.CognacLeather, TRIM)
	local seat = t.panel("Seat", 0, -0.058, 0.926, 0.827, h - 0.024, h + 0.001, P.Invisible, Fit.seat)
	seat:SetAttribute(Attr.LongPad, 0)
	-- The tilted rear shell and the legrest both stay in the 1.90 m
	-- deployed envelope. Head roll and lumbar welt face the user.
	x, y = t.point(0, -0.68)
	local cf = N.cf(x, y, 0.821, 180) * CFrame.Angles(math.rad(18), 0, 0)
	Fit.face(m, "Back", cf, 0.919, 1.05, 0.189, 0.141, Fit.taupe)
	Fit.face(m, "Shell", cf * CFrame.new(0, 0, 0.106 / M), 0.922, 1.043, 0.024, 0.137, P.Walnut)
	Fit.bezel(m, "ShellEdge", cf * CFrame.new(0, 0, 0.118 / M), 0.851, 0.968, 0.008, 0.101, 0.011, P.Brass)
	for _, s in BOTH do
		local a, b = t.point(s * 0.482, -0.637)
		N.tube(m, "Hinge", a, b, h, a - s * 0.024, b, h, 0.097, P.Fin, TRIM)
	end
	local roll = cf * CFrame.new(0, 0.331 / M, -0.136 / M)
	Fit.face(m, "HeadRoll", roll, 0.76, 0.277, 0.102, 0.103, P.OatmealLinen)
	Fit.bezel(m, "HeadSeam", roll, 0.767, 0.284, 0.016, 0.107, 0.011, P.CognacLeather)
	Fit.face(m, "LowerRoll", cf * CFrame.new(0, -0.222 / M, -0.135 / M), 0.827, 0.21, 0.105, 0.089, Fit.taupe)
	base("Footrest", 0.656, 0.927, 0.588, 0.219, 0.423, Fit.taupe)
	x, y = t.point(0, 0.656)
	Form.rim(m, "Stitch", x, y, 0.851, 0.512, 0.422, 0.428, 180, 0.081, 0.008, P.OatmealLinen, TRIM)
	for _, s in BOTH do
		local a, b = t.point(s * 0.552, -0.227)
		Form.rounded(m, "Arm", a, b, 0.174, 1.288, 0.246, 0.596, 180, 0.083, Fit.taupe)
		local function top(name: string, lo: number, hi: number, finish: N.Finish)
			if side ~= s then
				Form.rounded(m, name, a, b, 0.174, 1.288, lo, hi, 180, 0.083, finish, TRIM)
				return
			end
			local stock = Instance.new("Folder")
			local shell = Form.rounded(stock, name, a, b, 0.174, 1.288, lo, hi, 180, 0.083, finish, TRIM)
			local dx, dy = t.point(side * 0.552, 0.208)
			local drill = N.cylinder(stock, "Bore", dx, dy, lo - 0.04, hi + 0.04, 0.071, finish, TRIM)
			Form.combine(m, name, { shell }, { drill }, finish, TRIM)
			stock:Destroy()
		end
		top("ArmPad", 0.596, 0.664, Fit.taupe)
		top("Leather", 0.664, 0.709, P.CognacLeather)
	end
	x, y = t.point(side * 0.552, 0.208)
	Form.bowl(m, "DrinksWell", x, y, 0.142, 0.142, 0.596, 0.709, 180, 0.071, 0.008, P.Hood, TRIM)
	Form.rim(m, "CupRing", x, y, 0.156, 0.156, 0.709, 0.724, 180, 0.078, 0.015, P.Brass, TRIM)
	if elevation > 0 then
		local lift = CFrame.new(0, elevation / M, 0)
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") then
				p.CFrame = lift * p.CFrame
			end
		end
	end
	return seat
end

local function row(parent: Instance, v: number, elevation: number)
	for _, s in BOTH do
		local centre = AXIS + s * 1.322
		local left = recliner(parent, centre + 0.652, v, -1, elevation)
		local right = recliner(parent, centre - 0.652, v, 1, elevation)
		R.pair(left, right, R.Pose.Recline)
	end
end

-- A full-width stepped aisle is open on both sides. Each tread is a
-- walkable block. Brass and the shadow strip are flush furniture trim.
local function rear(parent: Instance)
	local tier = N.model(parent, TIER)
	local crest, width = REAR - 1.36, 5.32
	for i = 1, STEPS do
		local start = crest - (STEPS - i) * RUN
		local finish = if i == STEPS then REAR + 1 else start + RUN
		local top = i * RISE
		N.box(tier, "Tread", AXIS - width / 2, start, 0, AXIS + width / 2, finish, top, P.Walnut)
		N.boxAt(tier, "Nosing", AXIS, start + 0.024, top + 0.002, width, 0.018, 0.004, 0, P.Brass, TRIM)
		N.boxAt(tier, "Reveal", AXIS, start - 0.003, top - 0.039, width, 0.006, 0.026, 0, P.Fin, TRIM)
	end
	row(parent, REAR, STEPS * RISE)
end

local SCREEN_V, CASING, HEAD = -43.98, 6.32, N.Kit.Residence.ViewHead
local function switch(m: Instance, i: number)
	local u, v = A.at(m, EAST - 0.027, -38.84, 90).point(i * 0.176, 0.04)
	return N.cf(u, v, 1.14, 90)
end

local function screenKey(m: Instance, name: string, i: number)
	return Fit.face(m, name, switch(m, i), 0.134, 0.132, 0.026, 0.031, P.Brass)
end

-- Keep the complete image at its original aspect ratio under the fixed
-- pelmet. The lower edge clears occupied front seats from both postures.
local function projection(m: Instance)
	local height = HEAD - 0.84
	local width = height * CASING / 2.868
	local screen =
		N.boxAt(m, "ProjectionSurface", AXIS, SCREEN_V, HEAD - height / 2, width, 0.041, height, 0, P.Ceramic, TRIM)
	R.slide(screenKey(m, "Roll", 1), screen, R.Slide.Screen, Vector3.new(0, screen.Size.Y, 0))
	R.device(screenKey(m, "Show", 0), screen, R.Device.Cinema, CIN)
end

local function screens(parent: Instance)
	local m = N.model(parent, "Projection")
	Fit.face(m, "Remote", N.cf(EAST - 0.027, -38.84, 1.14, 90), 0.56, 0.28, 0.054, 0.044, P.Lacquer)
	for i = -1, 1 do
		Fit.bezel(m, "SwitchBead", switch(m, i), 0.149, 0.147, 0.021, 0.037, 0.009, P.Fin)
	end
	local function roller(v: number, w: number)
		local head = HEAD
		local r = math.min(0.068, (TOP - head) / 2)
		local mid = head + r
		N.tube(m, "Roller", AXIS - w / 2, v, mid, AXIS + w / 2, v, mid, r, P.Fin, TRIM)
		Form.rounded(m, "Pelmet", AXIS, v, w + 0.075, r * 2, mid, TOP, 0, r, P.Walnut, TRIM)
		for _, s in BOTH do
			local a = AXIS + s * w / 2
			N.tube(m, "Cap", a, v, mid, a + s * 0.03, v, mid, r, P.Brass, TRIM)
		end
	end
	local window, span = -Plan.faceV + 0.14, 8.34
	roller(window, span)
	local panel =
		N.boxAt(m, "Blackout", AXIS, window, (HEAD + Fit.floor) / 2, span, 0.041, HEAD - Fit.floor, 0, P.Black, TRIM)
	R.slide(screenKey(m, "Shade", -1), panel, R.Slide.Blackout, Vector3.new(0, panel.Size.Y, 0))
	local v = SCREEN_V
	roller(v, CASING)
	projection(m)
	for _, s in BOTH do
		local x = AXIS + s * 3.73
		Form.rounded(m, "Isolation", x, v, 0.749, 0.74, 0, 0.106, 0, 0.107, P.Fin)
		Form.rounded(m, "Speaker", x, v, 0.668, 0.636, 0.106, 1.66, 0, 0.084, P.Lacquer)
		Form.rim(m, "Shoe", x, v, 0.681, 0.649, 0.101, 0.123, 0, 0.09, 0.019, P.Brass, TRIM)
		Fit.bezel(m, "Rear", N.cf(x, v - 0.32, 0.883), 0.483, 1.339, 0.01, 0.081, 0.015, P.Walnut)
		for _, screw in BOTH do
			local a = x + screw * 0.117
			N.tube(m, "Post", a, v - 0.318, 0.41, a, v - 0.358, 0.41, 0.028, P.Brass, TRIM)
		end
		for _, h in { 0.462, 1.082, 1.47 } do
			local r = if h > 1.4 then 0.082 else 0.24
			Fit.bezel(m, "Welt", N.cf(x, v + 0.338, h), 2 * r, 2 * r, 0.045, r, r * 0.137, P.Fin)
			Fit.bezel(m, "Gasket", N.cf(x, v + 0.361, h), 2 * r, 2 * r, 0.005, r, r * 0.035, P.Brass)
			N.tube(m, "Cone", x, v + 0.318, h, x, v + 0.355, h, r * 0.865, P.Grate, TRIM)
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
		local x = u - 0.43 + i * 0.358
		Form.rim(parent, "Foot", x, v, 0.177, 0.177, 0.944, 0.956, 0, 0.0885, 0.015, P.Ceramic, TRIM)
		Form.bowl(parent, "SnackBowl", x, v, 0.316, 0.316, 0.956, 1.057, 0, 0.158, 0.011, P.Ceramic, TRIM)
		Form.rim(parent, "Rim", x, v, 0.318, 0.318, 1.057, 1.062, 0, 0.159, 0.012, P.Brass, TRIM)
		for j = 1, 5 do
			local a, b = F.offset(x, v, j * 72, 0.082, 0)
			for n = 0, 3 + (i + j) % 2 do
				local lo = 0.967 + n * 0.024
				N.cylinder(
					parent,
					"RiceCracker",
					a,
					b,
					lo,
					lo + 0.024,
					0.043,
					if n % 2 == 1 then P.Oak else P.CognacLeather,
					TRIM
				)
			end
		end
	end
	rear(parent)
	row(parent, REAR - PITCH, 0)
	Fit.panel(parent, CIN, EAST - 0.014, -39.52, 90)
	screens(parent)
end

local function microphone(m: Instance, x: number, y: number, h: number)
	local yaw = -34
	local function section(name: string, start: number, finish: number, radius: number, material: N.Finish)
		local a, b = F.offset(x, y, yaw, 0, start)
		local c, d = F.offset(x, y, yaw, 0, finish)
		N.tube(m, name, a, b, h, c, d, h, radius, material, TRIM)
	end
	section("Microphone", -0.168, 0.128, 0.034, P.Grate)
	section("Collar", 0.128, 0.156, 0.041, P.Brass)
	section("Mesh", 0.156, 0.246, 0.058, P.Fin)
	section("Ferrule", 0.191, 0.203, 0.061, P.Stainless)
	local a, b = F.offset(x, y, yaw, 0, 0.246)
	Fit.bead(m, "Cap", a, b, h, 0.052, P.Fin)
	section("Cell", -0.181, -0.168, 0.033, P.Brass)
	a, b = F.offset(x, y, yaw, 0, -0.064)
	Form.rounded(m, "Rest", a, b, 0.134, 0.213, h - 0.064, h - 0.034, yaw, 0.046, P.Walnut, TRIM)
	for _, s in BOTH do
		local dx, dy = F.offset(a, b, yaw, s * 0.044, 0)
		Form.rounded(m, "Cradle", dx, dy, 0.022, 0.117, h - 0.034, h - 0.003, yaw, 0.011, P.Brass, TRIM)
	end
end

-- A single west-wall television leaves the entrance and the walk from
-- the table open. The lower cabinet remains usable under the sound bar.
local function television(parent: Instance, v: number, button: BasePart): (number, BasePart)
	local m = N.model(parent, "KaraokeDisplay")
	local u = WEST + 0.245
	local w = 3.68
	local h = w * 9 / 16
	local yaw = -90
	local z = 2.196
	local t = A.at(m, u, v, yaw)
	local function frame(offset: number)
		local x, y = t.point(0, offset)
		return N.cf(x, y, z, yaw)
	end
	Fit.face(m, "WallPlate", frame(-0.117), 2.41, 1.58, 0.036, 0.106, P.Fin)
	for _, s in BOTH do
		t.panel("Vesa", s * 0.848, -0.082, 0.114, 0.04, z - 0.53, z + 0.53, P.Brass, TRIM)
	end
	Fit.face(m, "Bezel", frame(0), w + 0.087, h + 0.087, 0.126, 0.04, P.Lacquer)
	local display = t.panel("Screen", 0, 0.072, w, 0.018, z - h / 2, z + h / 2, P.Black, TRIM)
	Fit.bezel(m, "Edge", frame(0.071), w + 0.088, h + 0.088, 0.018, 0.039, 0.027, P.Fin)
	R.device(button, display, R.Device.Karaoke, KARA)
	local a, b = t.point(0, 0.025)
	Fit.face(m, "Soundbar", N.cf(a, b, 0.716, yaw), 2.59, 0.139, 0.152, 0.059, P.Hood)
	a, b = t.point(0, 0.105)
	Fit.face(m, "Grille", N.cf(a, b, 0.716, yaw), 2.561, 0.121, 0.009, 0.053, P.Grate)
	for _, s in BOTH do
		a, b = t.point(s * 1.136, 0.111)
		Fit.bezel(m, "Tweeter", N.cf(a, b, 0.716, yaw), 0.098, 0.098, 0.008, 0.049, 0.006, P.Brass)
	end
	C.case(parent, WEST + 0.487, v, yaw, 2.993, 0.64, 0.597, C.Stock.Glass)
	return u + 0.081, display
end

local function karaoke(parent: Instance)
	local edge = DIVIDE.at + DIVIDE.depth / 2
	lining(parent, edge, Plan.rooms.Karaoke.v1 - WALL.depth / 2)
	Fit.vent(parent, -27.4, -31.6, TOP)
	local u, v = -23.765, -29.14
	local r = 3.363
	Form.rim(parent, "Rug", u, v, r * 2, r * 2, Fit.floor, Fit.floor + 0.025, 0, r, 0.095, Fit.taupe, TRIM)
	r -= 0.095
	Form.rim(parent, "Binding", u, v, r * 2, r * 2, Fit.floor, Fit.floor + 0.026, 0, r, 0.034, P.OatmealLinen, TRIM)
	N.cylinder(parent, "DeepPile", u, v, Fit.floor, Fit.floor + 0.028, r - 0.034, Fit.moss, TRIM)
	for _, s in BOTH do
		Fit.lamp(parent, KARA, -27.07, v + s * 2.86, 0)
		F.planter(parent, -26.24, v + s * 2.86, 0, 0.266, 1.1)
	end
	local tableTop = A.table(parent, u, v, 0, 2.31, 1.37)
	local m = tableTop.model
	local h = A.low
	local luminous = A.rounded(tableTop, 2.21, 1.27, h, h + 0.037, 0.4, P.Glow)
	R.glow(luminous, KARA)
	Form.rim(m, "DiffuserTrim", u, v, 2.235, 1.295, h, h + 0.037, 0, 0.4125, 0.0125, P.Brass, TRIM)
	h += 0.037
	local base = Form.rounded(m, "Controller", u, v, 0.452, 0.356, h, h + 0.038, 0, 0.084, P.Lacquer, TRIM)
	R.light(N.Kit.light(base, "Lamp"), KARA)
	local key = Form.rounded(m, "Queue", u, v, 0.32, 0.222, h + 0.038, h + 0.048, 0, 0.056, P.Brass, TRIM)
	local view, display = television(parent, v, key)
	for _, s in BOTH do
		microphone(m, u + s * 0.57, v, h + 0.064)
		for _, dx in { -0.579, 0.697 } do
			local x, y = u + dx, v + s * 0.538
			Form.rounded(m, "Remote", x, y, 0.221, 0.125, h, h + 0.02, 0, 0.058, P.Lacquer, TRIM)
			local queue =
				Form.rounded(m, "SeatedQueue", x, y, 0.188, 0.095, h + 0.02, h + 0.034, 0, 0.047, P.Brass, TRIM)
			R.device(queue, display, R.Device.Karaoke, KARA)
		end
		-- Split the rotated crescent on its east centreline so the
		-- approach reaches the table directly between the two wings.
		Fit.crescent(parent, {
			u = u,
			v = v,
			r = 3.345,
			depth = 1.056,
			start = if s > 0 then 30 else -116,
			span = 86,
			count = 5,
			screenU = view,
		}, Fit.moss)
	end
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
	-- The binding wraps a full-width backing. The shorter sage pile
	-- stands just 3 mm proud of the oatmeal lip.
	N.cylinder(parent, "WoolBorder", u, v, Fit.floor, Fit.floor + 0.021, 2.942, P.OatmealLinen, TRIM)
	N.cylinder(parent, "SagePile", u, v, Fit.floor + 0.021, Fit.floor + 0.024, 2.855, Fit.moss, TRIM)
	Fit.crescent(parent, { u = u, v = v, r = 2.952, depth = 1.082, start = 102, span = 107, count = 5 }, P.TealVelvet)
	A.chair(parent, -6.754, -40.76, 65, 1.34, 1.32, P.CognacLeather)
	local t = A.drum(parent, -8.468, -39.94, 0.64)
	A.tea(t, 0, 0, A.low)
	Fit.lamp(parent, REC, -8, -37.93, 0)
	Fit.lamp(parent, REC, -11.156, -41.613, 0)
	Fit.bins(parent, -7.575, -34.903, 0, 3.5, 1.119, 5)
	-- Stop short of the perpendicular bank's fully extended first drawer.
	Fit.drawers(parent, -11.23, -43.937, 0, 13.09, 0.704, 0.774, 12, Fit.folios)
	Fit.drawers(parent, -3.55, -39.702, 90, 8.9, 0.71, 0.774, 8, Fit.folios)
	for i = 0, 3 do
		local x = -16.79 + i * 3.647
		Fit.sleeve(parent, x, -44.014, 0, 0.774, if i % 2 == 0 then Fit.ink else P.Celadon)
		Fit.lamp(parent, REC, x + 0.67, -43.951, 0.774)
	end
	for i = 0, 2 do
		local y = -42.76 + i * 2.98
		Fit.sleeve(parent, -3.56, y, 90, 0.774, P.Brass)
		Fit.lamp(parent, REC, -3.55, y + 0.731, 0.774)
	end
	F.planter(parent, -17.601, -42.405, 0, 0.419, 1.69)
	Fit.panel(parent, REC, Plan.rooms.Bar.u0 - Plan.typical / 2 - 0.014, -33.4, 90)
end

return table.freeze({
	cinema = cinema,
	karaoke = karaoke,
	powder = powder,
	records = records,
	rear = rear,
	projection = projection,
	chair = CHAIR,
	tier = TIER,
	divide = REAR - PITCH / 2,
})
