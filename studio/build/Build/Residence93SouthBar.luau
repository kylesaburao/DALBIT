--!strict
-- Screened residential bar and its gallery front. The counter stops
-- before the concealed entrance. Refill and clean up from the south.
local N = require("./ResidenceNative")
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local Fit = require("./Residence93SouthFit")
local R = require("./Residence93")
local Wet = require("./ResidencePlumbing").fitted
local Form = require("./Residence93Form")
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

-- The illuminated frame faces the south gallery across the ring.
local function art(parent: Instance)
	local Relief = require("./Residence93Relief")
	local m = N.model(parent, "EveningOverHan")
	local y = GALLERY.at + GALLERY.depth / 2
	local w, h, z = 5.32, 2.614, 1.978
	local function field(name: string, inset: number, start: number, d: number, finish: N.Finish): BasePart
		return N.boxAt(m, name, 0, y + start + d / 2, z, w - inset, d, h - inset, 0, finish, TRIM)
	end
	field("Shadow", 0, 0, 0.038, P.Fin)
	field("Fillet", 0.036, 0.038, 0.012, P.Brass)
	local ground = field("Ground", 0.112, 0.05, 0.019, Fit.ink)
	Relief.han(ground).Parent = m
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
	Fit.face(m, "BronzeBack", N.cf(centre, DISPLAY + 0.044, 1.85), w, 1.906, 0.088, 0.143, P.Fin)
	for i = -4, 4 do
		local x = centre + i * 0.738
		Fit.face(m, "SmokedPanel", N.cf(x, DISPLAY + 0.097, 1.814), 0.712, 1.805, 0.017, 0.296, P.SmokedBronze)
		Fit.bezel(m, "PanelEdge", N.cf(x, DISPLAY + 0.107, 1.814), 0.718, 1.81, 0.009, 0.299, 0.011, P.Brass)
	end
	for row = 1, 3 do
		local h = 0.897 + (row - 1) * 0.603
		local y = v - 0.022
		if row > 1 then
			Form.rounded(m, "Walnut", centre, y, w, 0.526, h - 0.072, h, 0, 0.108, P.Walnut)
			Form.rim(m, "ShelfBand", centre, y, w + 0.004, 0.534, h - 0.049, h - 0.038, 0, 0.112, 0.008, P.Brass, TRIM)
		end
		for i = -9, 9 do
			local a = i * 0.349
			local colour = if (i + row) % 4 == 0 then P.SojuGlass elseif i % 3 == 2 then P.Crystal else P.BrownGlass
			C.bottle(t, a, -0.029, h, colour)
			if i % 2 == 0 then
				local x = centre + a + 0.159
				Form.bowl(m, "Decanter", x, y, 0.148, 0.148, h, h + 0.201, 0, 0.067, 0.01, P.Crystal, TRIM)
				N.cylinder(m, "Spirit", x, y, h + 0.011, h + 0.118, 0.058, N.Kit.Finish.BarBrown, TRIM)
				N.cylinder(m, "Shoulder", x, y, h + 0.201, h + 0.223, 0.063, P.Crystal, TRIM)
				Form.rim(m, "Neck", x, y, 0.064, 0.064, h + 0.223, h + 0.255, 0, 0.032, 0.009, P.Brass, TRIM)
				Fit.bead(m, "Stopper", x, y, h + 0.274, 0.03, P.Crystal)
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
	Form.rounded(m, "Cap", centre, v, w, 0.64, 2.717, 2.791, 0, 0.138, P.Walnut)
	Form.rim(m, "CapInlay", centre, v, w + 0.005, 0.651, 2.748, 2.765, 0, 0.141, 0.011, P.Brass, TRIM)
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
	Fit.arc(parent, "Return", N.cf(x0, y0, RAIL, 225), r - 0.027, r + 0.027, 90, 0.054, P.Brass)
	local x, y = x0, y0 + r
	N.tube(parent, "FootRail", x, y, RAIL, HALF - 0.392, y, RAIL, 0.027, P.Brass, TRIM)
	for _, u in { -2.2, 0, 2.18 } do
		N.cylinder(parent, "Support", u, y, 0, RAIL, 0.024, P.Brass, TRIM)
		N.cylinder(parent, "Shoe", u, y, 0, 0.022, 0.082, P.Fin, TRIM)
		N.cylinder(parent, "Ferrule", u, y, 0.022, 0.045, 0.052, P.Brass, TRIM)
		N.tube(parent, "Collar", u - 0.036, y, RAIL, u + 0.036, y, RAIL, 0.034, P.Fin, TRIM)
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

local function mixing(m: Model, t: A.Frame)
	local board =
		Form.rounded(m, "IceBoard", -1.37, V - 0.054, 1.211, 0.535, HIGH, HIGH + 0.031, 0, 0.058, P.Walnut, TRIM)
	local ice = HIGH + 0.031
	Form.bowl(m, "Bucket", -1.731, V - 0.07, 0.351, 0.335, ice, ice + 0.095, 0, 0.055, 0.011, P.Stainless, TRIM)
	for i = -1, 1 do
		for j = -1, 1 do
			Form.rounded(
				m,
				"Ice",
				-1.731 + 0.101 * i,
				V - 0.07 + 0.096 * j,
				0.083,
				0.081,
				ice + 0.011,
				ice + 0.104 + 0.013 * ((i + j) % 3),
				11 * i,
				0.018,
				P.Crystal,
				TRIM
			)
		end
	end
	for i = 1, 3 do
		local x = -1.484 + i * 0.156
		t.round("Citrus", x, -0.063, ice, ice + 0.023, 0.067, if i % 2 == 0 then P.Greens else P.Lager)
		t.round("Pith", x, -0.063, ice + 0.023, ice + 0.029, 0.054, P.Ceramic)
		for j = 1, 7 do
			local theta = 2 * math.pi * j / 7
			t.round(
				"Flesh",
				x + 0.032 * math.cos(theta),
				-0.063 + 0.032 * math.sin(theta),
				ice + 0.029,
				ice + 0.032,
				0.013,
				P.Lager
			)
		end
	end
	local x, y = -0.514, -0.087
	local shaker = t.round("Shaker", x, y, HIGH, HIGH + 0.203, 0.079, P.Stainless)
	t.round("Seal", x, y, HIGH + 0.203, HIGH + 0.222, 0.082, P.Brass)
	t.round("Shoulder", x, y, HIGH + 0.222, HIGH + 0.243, 0.069, P.Stainless)
	t.round("Strainer", x, y, HIGH + 0.243, HIGH + 0.276, 0.051, P.Fin)
	for j = 1, 10 do
		local angle = math.pi * j / 5
		t.round(
			"Piercing",
			x + 0.037 * math.cos(angle),
			y + 0.037 * math.sin(angle),
			HIGH + 0.276,
			HIGH + 0.28,
			0.006,
			P.Hood
		)
	end
	t.round("Cap", x, y, HIGH + 0.276, HIGH + 0.3, 0.026, P.Brass)
	R.device(shaker, board, R.Device.Mix, ROOM)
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
	Form.rim(m, "StoneInlay", 0, V, WIDTH - 0.128, DEPTH - 0.128, HIGH, HIGH + 0.003, 0, 0.316, 0.009, P.Brass, TRIM)
	Form.rounded(m, "RecessedToe", 0, V, 4.606, 0.583, 0, 0.088, 0, 0.279, P.Fin, TRIM)
	local wash = t.panel("ApronLight", 0, 0.416, 4.13, 0.088, under - 0.032, under, P.Glow, TRIM)
	R.light(N.Kit.light(wash, "CaseGlow"), R.Room.ApronLight)
	R.glow(wash, R.Room.ApronLight)
	footrail(m)
	dimmers(t)
	Wet.basin(m, 1.682, V - 0.058, HIGH, 180)
	local arm = Form.rounded(m, "TaskHood", -1.37, V - 0.065, 1.368, 0.415, 2.161, 2.239, 0, 0.205, P.Fin, TRIM)
	Form.rim(m, "TaskShade", -1.37, V - 0.065, 1.372, 0.419, 2.091, 2.162, 0, 0.207, 0.022, P.Brass, TRIM)
	Form.rounded(m, "Opal", -1.37, V - 0.065, 1.318, 0.364, 2.119, 2.16, 0, 0.178, P.Ceramic, TRIM)
	for _, side in BOTH do
		local x = -1.37 + side * 0.483
		N.cylinder(m, "Drop", x, V - 0.065, 2.239, GALLERY.top, 0.012, P.Brass, TRIM)
		N.cylinder(m, "Canopy", x, V - 0.065, GALLERY.top - 0.047, GALLERY.top, 0.086, P.Fin, TRIM)
	end
	N.Kit.light(arm, "CaseGlow")
	mixing(m, t)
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
	Fit.arc(m, "Back", N.cf(u, v, h + 0.284, 180), 0.298, 0.388, 121, 0.284, Fit.ink)
	Fit.arc(m, "Piped", N.cf(u, v, h + 0.434, 180), 0.294, 0.392, 121, 0.016, P.CognacLeather)
	Fit.arc(m, "InnerRoll", N.cf(u, v, h + 0.277, 180), 0.264, 0.298, 116, 0.206, Fit.taupe)
	Form.rim(m, "SeatWelt", u, v, 0.692, 0.692, h - 0.069, h - 0.056, 0, 0.346, 0.014, P.CognacLeather)
	N.cylinder(m, "Collar", u, v, 0.045, 0.096, 0.113, P.Fin, TRIM)
	Form.rim(m, "FootBead", u, v, 0.584, 0.584, 0.045, 0.051, 0, 0.292, 0.011, P.Brass)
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
	local revealFrame = N.cf(8.3925, face - 0.016, 1.488, 180)
	Fit.face(parent, "GreenReveal", revealFrame, 1.445, 2.684, 0.032, 0.206, Fit.moss)
	Fit.bezel(parent, "RevealBraid", N.cf(8.3925, face - 0.036, 1.765, 180), 1.322, 1.934, 0.009, 0.187, 0.014, P.Brass)
	Fit.drawers(parent, 8.353, face - 0.293, 180, 1.465, 0.492, 0.793, 2, Fit.folios)
	Fit.lamp(parent, R.Room.Listening, 8.505, face - 0.321, 0.793)
end
return table.freeze({ build = build })
