--!strict
-- Furnishing 06. The diagonal bed and north window library share the hearth,
-- the bar stays downstairs. The retreat looks east over the sitting room.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture").fitted
local R = require("./Residence93")
local Plan = require("./Residence93Plan")
local Floor = require("./ResidenceFloorsPlan").top
local Upper = require("./Residence93StructurePlan")
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local S = require("./Residence93SuitesDetails")
local Bath = require("./Residence93Bath")
local Wet = require("./ResidencePlumbing").fitted
local Drapes = require("./Residence93SuitesDrapery")
local Decor = require("./ResidenceSocialDecor").fitted
local Home = require("./ResidencePrivatePlan")
local Fit = require("./Residence93SuitesFit")
local Form = require("./Residence93Form")
local P, ROOM, WET = N.P, R.Room.Primary, R.Room.PrimaryBath
local B, D, SIDES = A.board, A.trim, A.sides
local Space = Plan.rooms
local HALF = Plan.typical / 2
local SCHEME: S.Scheme =
	table.freeze({ room = ROOM, wood = P.Oak, cloth = P.OatmealLinen, accent = S.woven(P.CognacLeather) })
local NAME = table.freeze({
	top = "StoneCap",
	slat = "Fin",
	lamp = "Glow",
	jamb = "Pier",
	cushion = "Cushion",
})

local function hearth(parent: Instance)
	local m = N.model(parent, "LinearHearth")
	local t = A.at(m, 46.7, 35.8, -90)
	local p = t.panel
	local w, d = 3.6, 0.596
	p("Recess", 0, 0, w - 0.12, d - 0.12, Floor, 0.089, P.BlackStone)
	Fit.pad(t, "Stone", 0, 0, w, d, 0.089, 0.309, 0.053, P.Stone)
	p("Firebox", 0, 0, w - 0.08, d - 0.036, 0.309, 0.394, P.Grate)
	p("Back", 0, -0.23, w, 0.136, 0.309, 2.62, P.Walnut)
	for _, side in SIDES do
		p(NAME.jamb, side * (w / 2 - 0.102), 0.054, 0.204, d - 0.164, 0.394, 1.054, P.BlackStone)
	end
	local ember = p("Coals", 0, 0.022, 2.916, 0.296, 0.394, 0.422, P.Ember, D)
	for i = 1, 25 do
		local dx = (i - 13) * 0.113
		local size = 0.083 + (i % 3) * 0.013
		local pebble = p("Pebble", dx, 0.023 + (i % 2 - 0.5) * 0.119, size, size, 0.416, 0.416 + size, P.BlackStone, D)
		assert(pebble:IsA("Part"))
		pebble.Shape = Enum.PartType.Ball
	end
	p("Screen", 0, 0.253, w - 0.408, 0.017, 0.394, 1.054, P.Glass)
	Fit.face(t, "FireSurround", 0, 0.271, w - 0.372, 0.019, 0.376, 1.072, 0.071, P.Brass, 0.028)
	p("Lintel", 0, 0.054, w, d - 0.164, 1.054, 1.194, P.BlackStone)
	p("Mantel", 0, 0.054, w, d - 0.164, 1.194, 2.62, P.Walnut)
	Fit.pad(t, NAME.top, 0, 0, w, d, 2.62, 2.665, 0.046, P.Stone)
	local key = Fit.face(t, "Ignition", 1.696, 0.277, 0.127, 0.014, 0.882, 0.969, 0.032, P.Brass)
	R.device(key, ember, R.Device.Fire, ROOM)
	local tv = p("GalleryDisplay", 0, 0.291, 2.164, 0.042, 1.292, 2.509, P.Lacquer, D)
	Fit.face(t, "MediaFrame", 0, 0.291, 2.226, 0.042, 1.261, 2.54, 0.043, P.Fin, 0.027)
	local on = p("Power", 1.294, 0.284, 0.084, 0.028, 1.368, 1.443, P.Brass, D)
	R.device(on, tv, R.Device.TV, ROOM)
end

local function windowLibrary(m: Model)
	Decor.rug(m, 46.5, 41.62, 0, 4.72, 3.67, P.OatmealLinen, P.CognacLeather)
	A.sofa(m, 46.7, 42.56, 180, 3.52, 1.256, 3, P.OatmealLinen)
	A.chair(m, 44.99, 40.63, -68, 1.25, 1.221, P.CognacLeather)
	A.chair(m, 48.77, 39.92, 44, 1.22, 1.27, P.TealVelvet)
	A.tea(A.table(m, 46.72, 40.94, 0, 1.56, 0.875), 0, 0, A.low)
	A.drum(m, 48.08, 40.816, 0.333)
	F.planter(m, 49.11, 42.05, 0, 0.362, 1.78)
	F.planter(m, 39.18, 43.65, 0, 0.38, 1.69)
	local divan = F.bench(m, 41.86, 43.43, 0, 3.87, 1.02, 3, P.OatmealLinen)
	local t = A.at(divan, 41.86, 43.43, 0)
	local seat = N.Kit.Plan.SEAT_Z * N.MetresPerStud
	for _, p in divan:GetChildren() do
		if p:IsA("Seat") then
			R.seat(p, R.Pose.Recline)
		end
	end
	for _, side in SIDES do
		local a, b = t.point(side * 1.79, -0.392)
		local c, e = t.point(side * 1.79, 0.012)
		N.tube(divan, "Bolster", a, b, seat + 0.096, c, e, seat + 0.096, 0.096, P.CognacLeather, D)
	end
	for i = 1, 13 do
		t.panel("Quilt", 0.282 * (i - 7), 0.419, 0.012, 0.14, seat, seat + 0.007, P.CognacLeather, D)
	end
	S.desk(m, ROOM, 37.96, 42.16, -90, 3.26, 0.755, P.Oak)
	S.shelves(m, 41.73, 46.42, 180, 4.12, 0.603, P.Oak)
	S.mirror(m, ROOM, 37.519, 39.89, -90, 1.08)
end

local function suite(parent: Instance)
	local m = N.model(parent, "Bedchamber")
	Decor.rug(m, 51.6, 35.8, -45, 5.62, 4.49, P.OatmealLinen, P.CognacLeather)
	S.bed(m, 51.6, 35.8, -45, 3.12, 2.98, SCHEME)
	hearth(m)
	windowLibrary(m)
	Drapes.primary(m)
	C.case(m, 58.1, 32.041, 0, 1.833, 0.743, 0.66, C.Stock.Tea)
	A.lamp(m, ROOM, 58.491, 32.034, 0.66, 0.698)
	F.planter(m, 59.5, 32.106, 0, 0.255, 1.2)
	A.panel(m, 52.742, Space.Sitting.v1 + HALF + 0.014, 0, ROOM)
end

-- The heated slats sit on an oak plinth over a radiant panel.
local function bench(parent: Model)
	local t = A.at(N.model(parent, "WarmBench"), 30.75, 39.7, -90)
	local p = t.panel
	Fit.pad(t, "Plinth", 0, 0, 2, 0.718, Floor, 0.297, 0.109, P.Fin)
	p("HeatExchanger", 0, 0, 2.12, 0.789, 0.297, 0.372, P.Glow, D)
	local slats = 15
	for i = 1, slats do
		Fit.pad(t, NAME.slat, 2.2 * ((i - 0.5) / slats - 0.5), 0, 2.2 / slats - 0.011, 0.9, 0.372, 0.424, 0.051, P.Oak)
	end
	local seats: { BasePart } = {}
	for _, side in SIDES do
		local spot = p(NAME.cushion, side * 0.455, 0.031, 0.876, 0.74, 0.424, 0.449, P.OatmealLinen, Fit.seat)
		table.insert(seats, spot)
	end
	R.pair(seats[1], seats[2], R.Pose.Recline)
	S.light(p(NAME.lamp, 0, 0.388, 1.876, 0.073, 0.263, 0.297, P.Glow, D), WET, Enum.NormalId.Bottom)
end

-- The shower opens east into the dry aisle. Align both north edges to
-- leave a full cross-aisle across the sliding towel fronts by the window.
local function bathingPair(parent: Instance)
	local room = Space.BathPrimary
	local inset = HALF + 0.08 -- service gap behind each fixture
	local north = 44.3
	local showerWidth, showerDepth = 3.2, 2.3
	local tubWidth, tubDepth = 2.8, 1.8
	local west = room.u0 + inset + showerDepth / 2
	local east = room.u1 - inset - tubWidth / 2
	Bath.shower(parent, WET, west, north - showerWidth / 2, -90, showerWidth, showerDepth, 2)
	Bath.bath(parent, WET, east, north - tubDepth / 2, 0, tubWidth, tubDepth, 2)
end

local function bathroom(parent: Instance)
	local m = N.model(parent, WET)
	Bath.vanity(m, WET, 32.9, 36.97, 180, 3.82)
	Decor.rug(m, 32.9, 35.76, 0, 3.465, 0.743, P.OatmealLinen, P.CognacLeather)
	Bath.wc(m, WET, 32.5, 37.97, 0)
	bench(m)
	bathingPair(m)
	F.planter(m, 36.737, 41.459, 0, 0.362, 1.537)
	F.planter(m, 30.651, 34.886, 0, 0.32, 1.279)
	C.case(m, 33.46, 46.669, 180, 4.44, 0.516, 1.02, C.Stock.Towels)
	A.panel(m, 35.721, Space.BathPrimary.v0 + HALF + 0.014, 0, WET)
end

local function study(parent: Instance)
	local m = N.model(parent, "Study")
	Decor.rug(m, 35.505, 29.165, 0, 2.503, 3.55, P.OatmealLinen, P.CognacLeather)
	S.desk(m, ROOM, 35.42, 29.12, 180, 2.241, 0.981, P.Walnut)
	A.chair(m, 35.551, 30.489, 180, 1.04, 1.014, P.CharcoalWool)
	A.chair(m, 31.391, 30.069, -147, 0.973, 0.914, P.TealVelvet)
	F.planter(m, 31.536, 27.776, 0, 0.398, 1.854)
	S.shelves(m, 30.374, 29.205, -90, 3.891, 2.415, P.Walnut)
	S.shelves(m, 37.043, 29.205, 90, 3.891, 2.415, P.Oak)
	A.panel(m, 31.88, Space.Study.v0 + HALF + 0.014, 0, ROOM)
end

local function dressing(parent: Instance)
	local m = N.model(parent, "Dressing")
	local d = 0.745
	local h = 2.435
	local west, east = Space.DressingWest, Space.DressingEast
	for _, room in { west, east } do
		local u = (room.u0 + room.u1) / 2
		Decor.rug(m, u, 29.622, 0, 2.38, 3.038, P.OatmealLinen, P.CognacLeather)
		C.case(m, room.u0 + HALF + d / 2, 29.2, -90, 3.935, d, h, C.Stock.Coats)
		S.mirror(m, ROOM, u, room.v0 + HALF + 0.019, 0, 1.677)
	end
	C.case(m, west.u1 - HALF - d / 2, 29.2, 90, 3.935, d, h, C.Stock.Coats)
	A.bench(m, 39.93, 28.452, 180, 1.606, 0.81, 2, P.CharcoalWool)
	C.case(m, east.u1 - HALF - d / 2, 29.782, 90, 2.851, d, h, C.Stock.Towels)
	local stack = east.u1 - HALF - C.machine.d / 2
	C.appliance(m, ROOM, stack, 27.721, 90, Floor, false)
	C.appliance(m, ROOM, stack, 27.721, 90, Floor + C.machine.h, true)
	local folding = Home.counter
	C.case(m, 45.02, 27.584, 0, 2.995, 0.646, folding, C.Stock.Towels)
	local t = A.at(m, 45.02, 27.584, 0)
	for i = 1, 3 do
		Fit.pad(
			t,
			"PressedShirt",
			-0.723,
			0,
			0.458,
			0.427,
			folding + (i - 1) * 0.047,
			folding + i * 0.047,
			0.044,
			if i == 2 then P.CharcoalWool else P.Fabric,
			D
		)
	end
	local top = folding + 3 * 0.047
	local collarU, collarV = t.point(-0.723, -0.116)
	Form.rim(m, "Collar", collarU, collarV, 0.184, 0.147, top, top + 0.034, 0, 0.071, 0.017, P.Fabric)
	for i = 1, 3 do
		t.round("Button", -0.723, 0.057 * i, top, top + 0.008, 0.009, P.Stone)
	end
	A.bench(m, 45.073, 28.545, 180, 0.831, 0.724, 1, P.OatmealLinen)
end

local function bar(parent: Model)
	local m = N.model(parent, "Nightcap")
	local top = Home.counter
	local u, v = 58.25, 22.05
	C.case(m, u, v, 0, 2.9, 0.699, top, C.Stock.Chilled)
	local t = A.at(m, u, v, 0)
	for i = 1, 5 do
		C.bottle(t, -1.218 + i * 0.163, -0.163, top, if i % 2 == 0 then P.BrownGlass else P.SojuGlass)
	end
	for i = 1, 2 do
		local glass = C.glass(t, -0.859 + i * 0.197, 0.128, top)
		R.device(glass, glass, R.Device.Glass, ROOM)
		A.stool(m, u + i - 2, 23.108, 180, 0.677, 0.66)
	end
	Fit.pad(t, "Mat", 0.324, 0, 0.423, 0.522, top, top + 0.021, 0.042, P.Grate, D)
	t.round("Shaker", 0.324, 0, top + 0.021, top + 0.244, 0.071, P.Stainless)
	local lid = t.round("Mix", 0.324, 0, top + 0.244, top + 0.308, 0.053, P.Brass)
	R.device(lid, lid, R.Device.Mix, ROOM)
	local basinU, basinV = t.point(1.007, 0.022)
	Wet.basin(m, basinU, basinV, top, 0)
	C.case(m, 59.378, 23.416, 90, 1.837, 0.631, top, C.Stock.Glass)
	A.tea(A.at(m, 59.378, 23.416, 90), 0, 0, top)
end

local function sitting(parent: Instance)
	local m = N.model(parent, "Sitting")
	bar(m)
	C.case(m, 50.132, 21.903, 0, 2.952, 0.497, 0.755, C.Stock.Tea)
	C.case(m, 49.851, 31.033, 180, 3.648, 0.552, 0.817, C.Stock.China)
	A.lamp(m, ROOM, 48.412, 31.033, 0.817, 0.642)
	S.moon(m, ROOM, 49.851, 31.37, 180, 2.61, P.Oak, 4)
	Decor.rug(m, 56.865, 27.83, 0, 5.24, 3.887, P.OatmealLinen, P.CognacLeather)
	-- The rear landing post is one guard width beyond the stair void.
	-- Reserve 1.84 m from that post to the rearmost applied channel.
	local w, d = 3.16, 1.16
	local u = Upper.void[3] + Upper.guard + 1.84 + d / 2 + B + N.Kit.Detail.SEAM_W * N.MetresPerStud
	local sofa = A.sofa(m, u, 27.94, -90, w, d, 3, P.OatmealLinen)
	local t = A.at(sofa, u, 27.94, -90)
	local arm = N.Kit.Detail.SOFA_ARM_H * N.MetresPerStud
	for _, s in SIDES do
		Fit.pad(t, "Wing", s * (w / 2 - 0.082), -0.242, 0.164, 0.559, arm, 1.13, 0.077, P.CognacLeather, D)
	end
	A.bench(m, u + d / 2 + 0.375, 26.973, -90, 1.046, 0.628, 1, P.CognacLeather)
	A.books(m, 56.869, 28.095, 0, 0.893, 1.551)
	A.drum(m, 56.927, 26.903, 0.317)
	A.chair(m, 58.632, 28.746, 114, 1.216, 1.219, P.CognacLeather)
	A.chair(m, 58.69, 27.033, 71, 1.208, 1.212, P.TealVelvet)
	A.lamp(m, ROOM, 59.649, 27.816, 0, 1.562)
	A.panel(m, 56.39, Space.Sitting.v0 + HALF + 0.014, 0, ROOM)
end

-- An upholstered two-person daybed faces the open east edge. Its toe
-- starts above the stair return so the whole upper arrival stays clear.
local function retreat(parent: Instance)
	local m = N.model(parent, "Retreat")
	local h = Upper.level
	-- Keep the rear rail out of the stair guard. A shallow backrest
	-- leaves a full lying surface and a clear east approach to both pads.
	local w, d = 3.407, 2.155
	local u = Upper.void[3] + 0.315 + d / 2
	local v = Upper.void[2] + w / 2 + 0.14
	local t = A.at(m, u, v, -90)
	local p = t.panel
	Fit.pad(t, "Reveal", 0, 0, w - 0.164, d - 0.189, h, h + 0.143, 0.144, P.Fin)
	A.rounded(t, w, d, h + 0.143, h + 0.226, 0.163, P.Oak)
	p("Spine", 0, -d / 2 + 0.029, w, 0.058, h + 0.226, h + 0.957, P.Walnut)
	local seats: { BasePart } = {}
	for _, side in SIDES do
		local x = side * 0.773
		Fit.pad(t, "QuiltedPad", x, 0.03, 1.53, d - 0.07, h + 0.226, h + 0.421, 0.087, P.OatmealLinen, D)
		local spot = p("Divan", x, 0.103, 1.528, d - 0.22, h + 0.398, h + 0.421, P.OatmealLinen, Fit.support)
		table.insert(seats, spot)
		Fit.face(t, "Roll", x, 0.1075 - d / 2, 1.515, 0.095, h + 0.421, h + 0.917, 0.119, P.CognacLeather)
		Fit.pad(t, "Arm", side * 1.627, 0.063, 0.131, d - 0.126, h + 0.226, h + 0.615, 0.06, P.Oak)
	end
	R.pair(seats[1], seats[2], R.Pose.Lie)
	local tableU, tableV = 54.246, 28.731
	N.cylinder(m, "Foot", tableU, tableV, h, h + 0.032, 0.353, P.BlackStone)
	N.cylinder(m, "Stand", tableU, tableV, h + 0.032, h + 0.301, 0.233, P.Walnut)
	N.cylinder(m, "Neck", tableU, tableV, h + 0.301, h + 0.321, 0.29, P.Brass)
	N.cylinder(m, "RoundTop", tableU, tableV, h + 0.321, h + 0.369, 0.451, P.Oak)
	A.tea(A.at(m, tableU, tableV, 0), 0, 0, h + 0.369)
	A.lamp(m, ROOM, 53.18, 28.855, h, 1.347)
	local shelves = A.at(m, 50.487, 29.14, 180)
	shelves.panel("Case", 0, 0, 3.354, 0.324, h, h + 0.406, P.Walnut)
	Fit.pad(shelves, "Ledge", 0, 0, 3.47, 0.374, h + 0.406, h + 0.451, 0.071, P.Oak)
	for i = 1, 8 do
		local a, b = shelves.point(-1.52 + i * 0.317, 0)
		Decor.book(m, a, b, 180, h + 0.451, if i % 2 == 0 then P.OatmealLinen else P.CognacLeather)
	end
end

local function build(parent: Instance)
	local m = N.model(parent, ROOM)
	suite(m)
	bathroom(m)
	study(m)
	dressing(m)
	sitting(m)
	retreat(m)
end
return table.freeze({ build = build, bathingPair = bathingPair })
