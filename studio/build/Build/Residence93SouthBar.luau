--!strict
-- Screened residential bar and its gallery front. The counter stops
-- before the concealed entrance. Refill and clean up from the south.
local N = require("./ResidenceNative")
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local Fit = require("./Residence93SouthFit")
local R = require("./Residence93")
local Wet = require("./ResidencePlumbing")
local P, BOTH, TRIM = N.P, Fit.both, Fit.decor
local ROOM = R.Room.Bar
local REAR = Fit.wall("ListeningNorth")
local SCREEN = Fit.wall("LobbyScreen")
local GALLERY = Fit.wall("ArtWall")
local DISPLAY = REAR.at + REAR.depth / 2
local WIDTH, DEPTH = 5.25, 1.032
local HALF = WIDTH / 2
local HIGH = require("./ResidenceSocialPlan").bar.top
local FRONT = DISPLAY + 0.756
-- The cabinet pull stands 40 mm proud of its track.
local WORK = FRONT + 0.04 + 1.81
local V = WORK + DEPTH / 2
local RAIL = 0.207

-- A dark, scalloped inlay of ridges and a ceramic disc in a deep frame.
-- All layers are on the hall side and stop short of the four-metre ring.
local function art(parent: Instance)
	local m = N.model(parent, "EveningOverHan")
	local y = GALLERY.at + GALLERY.depth / 2
	local w, h, z = 5.32, 2.614, 1.978
	local function field(name: string, inset: number, start: number, d: number, finish: N.Finish)
		N.boxAt(m, name, 0, y + start + d / 2, z, w - inset, d, h - inset, 0, finish, TRIM)
	end
	field("Shadow", 0, 0, 0.038, P.Fin)
	field("Fillet", 0.036, 0.038, 0.012, P.Brass)
	field("Ground", 0.112, 0.05, 0.019, Fit.ink)
	N.tube(m, "Halo", 0.72, y + 0.069, z + 0.334, 0.72, y + 0.081, z + 0.334, 0.713, P.Brass, TRIM)
	N.tube(m, "Moon", 0.72, y + 0.081, z + 0.334, 0.72, y + 0.093, z + 0.334, 0.672, P.Ceramic, TRIM)
	local count = 76
	local pitch = (w - 0.272) / count
	for i = 1, count do
		local x = (i - (count + 1) / 2) * pitch
		local a = 0.492 + 0.44 * (0.5 + 0.5 * math.sin(x * 3)) + 0.24 * math.cos(x * 4.3)
		local b = 0.26 + 0.175 * math.cos(2.22 * x) + 0.081 * math.sin(8 * x)
		local low = z - h / 2 + 0.14
		N.boxAt(m, "InkPeak", x, y + 0.104, low + a / 2, pitch - 0.012, 0.022, a, 0, Fit.moss, TRIM)
		N.boxAt(m, "CopperWater", x, y + 0.123, low + b / 2, pitch - 0.016, 0.016, b, 0, P.Brass, TRIM)
		if i % 3 == 0 then
			N.boxAt(m, "Gilding", x, y + 0.104, low + a + 0.021, pitch - 0.012, 0.022, 0.042, 0, P.Oak, TRIM)
		end
	end
	local rail = z + h / 2 + 0.133
	for _, s in BOTH do
		N.tube(m, "Arm", s * 1.49, y, rail, s * 1.49, y + 0.28, rail, 0.018, P.Brass, TRIM)
	end
	N.boxAt(m, "PictureBar", 0, y + 0.31, rail, 4.507, 0.06, 0.085, 0, P.Fin, TRIM)
	local lens = N.boxAt(m, "Downwash", 0, y + 0.31, rail - 0.0525, 4.473, 0.052, 0.02, 0, P.Glow, TRIM)
	N.Kit.light(lens, "Trough")
end

local function bottles(parent: Instance)
	local m = N.model(parent, "Spirits")
	local centre = 0.773
	local w = 6.907
	local v = (FRONT + DISPLAY) / 2
	local t = A.at(m, centre, v, 0)
	local cold = 1.392
	C.case(m, centre - cold / 2, v, 0, w - cold, FRONT - DISPLAY, 0.897, C.Stock.Glass)
	C.case(m, centre + (w - cold) / 2, v, 0, cold, FRONT - DISPLAY, 0.897, C.Stock.Chilled)
	N.boxAt(m, "BronzeBack", centre, DISPLAY + 0.044, 1.85, w, 0.088, 1.906, 0, P.Fin)
	for row = 1, 3 do
		local h = 0.897 + (row - 1) * 0.603
		local y = v - 0.022
		if row > 1 then
			N.boxAt(m, "Walnut", centre, y, h - 0.036, w, 0.526, 0.072, 0, P.Walnut)
		end
		for i = -9, 9 do
			local a = i * 0.349
			local colour = if (i + row) % 4 == 0 then P.SojuGlass elseif i % 3 == 2 then P.Crystal else P.BrownGlass
			C.bottle(t, a, -0.029, h, colour)
			if i % 2 == 0 then
				N.cylinder(m, "Decanter", centre + a + 0.159, y, h, h + 0.214, 0.074, P.Crystal, TRIM)
				N.cylinder(m, "Shoulder", centre + a + 0.159, y, h + 0.214, h + 0.248, 0.061, P.Crystal, TRIM)
				N.cylinder(m, "Stopper", centre + a + 0.159, y, h + 0.248, h + 0.303, 0.032, P.Brass, TRIM)
			end
		end
		N.tube(
			m,
			"Rail",
			centre - w / 2,
			y + 0.182,
			h + 0.091,
			centre + w / 2,
			y + 0.182,
			h + 0.091,
			0.012,
			P.Brass,
			TRIM
		)
		local light = N.boxAt(m, "BottleWash", centre, y + 0.094, h + 0.514, w - 0.142, 0.21, 0.034, 0, P.Glow, TRIM)
		R.light(N.Kit.light(light, "BackBar"), R.Room.BottleWash)
		R.glow(light, R.Room.BottleWash)
	end
	for _, s in BOTH do
		N.boxAt(m, "Cheek", centre + s * (w / 2 - 0.024), v, 1.807, 0.048, 0.602, 1.82, 0, P.Walnut)
	end
	N.boxAt(m, "Cap", centre, v, 2.754, w, 0.64, 0.074, 0, P.Walnut)
	local glass = C.glass(t, -1.1, 0.241, 0.897)
	local take = t.panel("Take", -1.1, 0.347, 0.14, 0.079, 0.897, 0.923, P.Brass, TRIM)
	R.device(take, glass, R.Device.Glass, ROOM)
end

local function supplies(drawer: Model, u: number, v: number, h: number, index: number)
	local t = A.at(drawer, u, v, 180)
	if index % 2 == 1 then
		for n = -1, 1 do
			C.bottle(t, n * 0.184, 0, h, if n == 0 then P.BrownGlass else P.SojuGlass)
		end
	else
		for n = -1, 1 do
			C.glass(t, n * 0.18, 0, h)
		end
	end
end

local function footrail(parent: Model)
	-- Round the west return only. Leave the eastern walk entirely clear.
	local r = 0.36
	local x0, y0 = -HALF + r, V + DEPTH / 2 - r
	local x, y = x0 - r, y0
	for i = 1, 7 do
		local a = math.pi / 2 * i / 7
		local u, v = x0 - r * math.cos(a), y0 + r * math.sin(a)
		N.tube(parent, "Return", x, y, RAIL, u, v, RAIL, 0.027, P.Brass, TRIM)
		x, y = u, v
	end
	N.tube(parent, "FootRail", x, y, RAIL, HALF - 0.392, y, RAIL, 0.027, P.Brass, TRIM)
	for _, u in { -2.2, 0, 2.18 } do
		N.cylinder(parent, "Support", u, y, 0, RAIL, 0.024, P.Brass, TRIM)
		N.cylinder(parent, "Shoe", u, y, 0, 0.022, 0.082, P.Fin, TRIM)
	end
end

-- Flush paired dimmers on the working side between shaker and sink.
local function dimmers(t: A.Frame)
	local y = -DEPTH / 2 + 0.121
	t.panel("Dimmers", 0.362, y, 0.478, 0.166, HIGH, HIGH + 0.012, P.Fin, TRIM)
	for i, room in { R.Room.BottleWash, R.Room.ApronLight } do
		local x = 0.362 + (i - 1.5) * 0.228
		local key = t.round("Dimmer", x, y, HIGH + 0.012, HIGH + 0.038, 0.062, P.Brass)
		t.panel("Index", x, y + 0.031, 0.011, 0.052, HIGH + 0.038, HIGH + 0.042, P.Lacquer, TRIM)
		R.control(key, R.Control.Brightness, room)
	end
end

local function counter(parent: Instance)
	local m = N.model(parent, "StoneCounter")
	local t = A.at(m, 0, V, 0)
	local under = HIGH - 0.109
	local skirt = V + 0.298
	Fit.drawers(m, 0, WORK + 0.383, 180, 3.752, 0.608, under, 5, supplies)
	N.boxAt(m, "Apron", 0, skirt - 0.024, under / 2, 4.39, 0.048, under, 0, P.Walnut)
	for i = -32, 32 do
		N.cylinder(m, "OakFlute", i * 0.067, skirt, 0, under, 0.026, P.Oak, TRIM)
	end
	for _, s in BOTH do
		N.cylinder(m, "FlutedEnd", s * 2.19, V - 0.006, 0, under, 0.296, P.Walnut)
		for i = -7, 7 do
			local a = i * math.pi / 15
			N.cylinder(
				m,
				"OakFlute",
				s * (2.19 + 0.296 * math.cos(a)),
				V - 0.006 + 0.296 * math.sin(a),
				0,
				under,
				0.024,
				P.Oak,
				TRIM
			)
		end
	end
	A.rounded(t, WIDTH - 0.04, DEPTH - 0.04, under, under + 0.022, 0.36, P.Brass)
	A.rounded(t, WIDTH, DEPTH, under + 0.022, HIGH, 0.38, P.PolishedBlack)
	local wash = t.panel("ApronLight", 0, 0.416, 4.13, 0.088, under - 0.032, under, P.Glow, TRIM)
	R.light(N.Kit.light(wash, "CaseGlow"), R.Room.ApronLight)
	R.glow(wash, R.Room.ApronLight)
	footrail(m)
	dimmers(t)
	Wet.basin(m, 1.682, V - 0.058, HIGH, 180)
	local arm = N.boxAt(m, "TaskHood", -1.37, V - 0.065, 2.2, 1.368, 0.415, 0.078, 0, P.Fin, TRIM)
	for _, side in BOTH do
		local x = -1.37 + side * 0.483
		N.cylinder(m, "Drop", x, V - 0.065, 2.239, GALLERY.top, 0.012, P.Brass, TRIM)
	end
	N.Kit.light(arm, "CaseGlow")
	local board = t.panel("IceBoard", -1.37, -0.054, 1.211, 0.535, HIGH, HIGH + 0.031, P.Walnut, TRIM)
	local ice = HIGH + 0.031
	t.panel("Bucket", -1.731, -0.07, 0.351, 0.335, ice, ice + 0.095, P.Stainless, TRIM)
	for i = -1, 1 do
		for j = -1, 1 do
			t.panel("Ice", -1.731 + 0.11 * i, -0.07 + 0.102 * j, 0.087, 0.085, ice + 0.095, ice + 0.17, P.Crystal, TRIM)
		end
	end
	for i = 1, 3 do
		t.round("Citrus", -1.484 + i * 0.156, -0.063, ice, ice + 0.028, 0.067, if i % 2 == 0 then P.Greens else P.Lager)
	end
	local shaker = t.round("Shaker", -0.514, -0.087, HIGH, HIGH + 0.242, 0.079, P.Stainless)
	t.round("Strainer", -0.514, -0.087, HIGH + 0.242, HIGH + 0.301, 0.058, P.Fin)
	R.device(shaker, board, R.Device.Mix, ROOM)
	for _, x in { -2.152, 0.034, 2.141 } do
		Fit.lamp(m, ROOM, x, V + 0.174, HIGH)
	end
end

local function stool(parent: Instance, u: number)
	local m = N.model(parent, "CounterChair")
	local v = -30.88
	local h = N.Kit.Plan.BAR_SEAT_Z * N.MetresPerStud
	N.cylinder(m, "Base", u, v, 0, 0.045, 0.316, P.Fin)
	N.cylinder(m, "Pedestal", u, v, 0.045, h - 0.136, 0.061, P.Brass)
	N.cylinder(m, "Pan", u, v, h - 0.136, h - 0.083, 0.325, P.Fin)
	N.cylinder(m, "Pad", u, v, h - 0.083, h, 0.343, Fit.ink, TRIM)
	local seat = N.boxAt(m, "Stool", u, v, h - 0.036, 0.537, 0.531, 0.074, 180, P.Invisible, Fit.seat)
	R.seat(seat, R.Pose.Sit)
	for _, s in BOTH do
		N.cylinder(m, "Rail", u + s * 0.219, v + 0.276, h - 0.12, h + 0.32, 0.021, P.Brass, TRIM)
	end
	N.boxAt(m, "Back", u, v + 0.301, h + 0.284, 0.603, 0.111, 0.29, 0, Fit.ink)
	N.tube(m, "Piped", u - 0.304, v + 0.303, h + 0.429, u + 0.304, v + 0.303, h + 0.429, 0.019, P.CognacLeather, TRIM)
end

local function build(parent: Instance)
	art(parent)
	counter(parent)
	bottles(parent)
	for _, u in { -1.18, -0.09, 1, 2.09 } do
		stool(parent, u)
	end
	Fit.sofa(parent, -1.462, -24.939, 180, 2.526, 1.163, 2, P.TealVelvet)
	Fit.lamp(parent, ROOM, -2.433, -26.083, 0)
	Fit.sofa(parent, 5.432, SCREEN.at - 0.75, 180, 4.817, 1.125, 4, P.CharcoalWool)
	A.books(parent, 6.101, -29.246, 0, 2.212, 0.78)
	Fit.panel(parent, ROOM, SCREEN.hi - 0.65, SCREEN.at - SCREEN.depth / 2 - 0.014, 180)
	local reveal = Fit.wall("HiddenEntry")
	local face = reveal.at - reveal.depth / 2
	N.box(parent, "GreenReveal", 7.67, face - 0.032, 0.146, 9.115, face, 2.83, Fit.moss, TRIM)
	Fit.drawers(parent, 8.353, face - 0.293, 180, 1.465, 0.492, 0.793, 2, Fit.folios)
	Fit.lamp(parent, R.Room.Listening, 8.505, face - 0.321, 0.793)
end
return table.freeze({ build = build })
