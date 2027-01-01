--!strict
-- Furnishing 06. The rollable TV faces the diagonal bed. The fire faces
-- the window sofa. The retreat looks east over the sitting room.
local N = require("./ResidenceNative")
local Reel = require("./Residence93Reel")
local Tag = require("./Residence93Names").Tag
local Furniture = require("./ResidenceFurniture")
local F = Furniture.fitted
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
local BED = table.freeze({ u = 51.6, v = 35.8, yaw = -45, depth = 2.98 })
local SOFA = table.freeze({ u = 46.7, v = 42.56 })
local RUG = table.freeze({ u = 46.5, v = 41.62, width = 4.72, depth = 3.67 })
local DEPTH = 0.596
-- Set the plinth on the parquet, one narrow reveal off the rug binding.
local FIRE = table.freeze({ u = SOFA.u, v = RUG.v - RUG.depth / 2 - 0.067 - DEPTH / 2 })
local SCHEME: S.Scheme =
	table.freeze({ room = ROOM, wood = P.Oak, cloth = P.OatmealLinen, accent = S.woven(P.CognacLeather) })
local NAME = table.freeze({
	chamber = "Bedchamber",
	hearth = "LinearHearth",
	base = "Stone",
	back = "Back",
	ember = "Coals",
	key = "Ignition",
	top = "StoneCap",
	slat = "Fin",
	lamp = "Glow",
	jamb = "Pier",
	cushion = "Cushion",
})

local function hearth(parent: Instance)
	local m = N.model(parent, NAME.hearth)
	local t = A.at(m, FIRE.u, FIRE.v, 0)
	local p = t.panel
	local w, d = 2.31, DEPTH
	p("Recess", 0, 0, w - 0.12, d - 0.12, Floor, 0.089, P.BlackStone)
	Fit.pad(t, NAME.base, 0, 0, w, d, 0.089, 0.309, 0.053, P.Stone)
	p("Firebox", 0, 0, w - 0.08, d - 0.036, 0.309, 0.394, P.Grate)
	p(NAME.back, 0, -0.23, w, 0.136, 0.309, 2.62, P.Walnut)
	for _, side in SIDES do
		p(NAME.jamb, side * (w / 2 - 0.102), 0.054, 0.204, d - 0.164, 0.394, 1.054, P.BlackStone)
	end
	local bed = w - 0.684
	local ember = p(NAME.ember, 0, 0.022, bed, 0.296, 0.394, 0.422, P.Ember, D)
	local stones = math.floor(bed / 0.113)
	for i = 1, stones do
		local dx = bed * ((i - 0.5) / stones - 0.5)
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
	local key = Fit.face(t, NAME.key, w / 2 - 0.104, 0.277, 0.127, 0.014, 0.882, 0.969, 0.032, P.Brass)
	R.device(key, ember, R.Device.Fire, ROOM)
	return m
end

local M, OLED = N.MetresPerStud, Reel.name
local GUIDE = Reel.guide
local SPAN = Reel.width + 2 * GUIDE
local TRIM: N.Options = table.freeze({ decor = true, CastShadow = false })

-- The top plate bears on the finished ceiling. A full-depth cheek on
-- either end captures the travelling axle. The bar fills the feed slot.
local function cassette(t: A.Frame, bottom: number, top: number)
	local p = t.panel
	local skin, nose, tail = 0.02, 0.46, 0.07
	local depth, centre = nose + tail, (nose - tail) / 2
	local width = SPAN + 2 * skin
	local slot = 0.04
	p(OLED.mount, 0, centre, width + 2 * B, depth, top - skin, top, P.Fin, D)
	local cap = top - skin
	p("FrontFascia", 0, nose - skin / 2, width, skin, bottom, cap, P.Oak, D)
	p("RearFascia", 0, skin / 2 - tail, width, skin, bottom, cap, P.Oak, D)
	local function lip(a: number, b: number)
		p("FeedLip", 0, (a + b) / 2, width, b - a, bottom, bottom + skin, P.Fin, D)
	end
	lip(skin - tail, -slot)
	lip(slot, nose - skin)
	for _, side in SIDES do
		local x = side * (width + B) / 2
		p("Bearing", x, centre, B, depth, bottom, cap, P.Walnut, D)
		local a, b = t.point(x + side * B / 2, centre)
		local c, e = t.point(x + side * (B / 2 + skin / 2), centre)
		N.tube(t.model, "AxleCover", a, b, (bottom + cap) / 2, c, e, (bottom + cap) / 2, 0.09, P.Brass, D)
		p("FeedShoe", side * (SPAN + skin) / 2, 0, skin, 2 * slot, bottom, bottom + Reel.rail + Reel.pitch, P.Brass, D)
	end
end

-- The inclined links fit inside the housing even with the picture wound
-- all the way in. Each link has its own hinge. No seams cross the front.
local function backing(m: Model, frame: CFrame)
	local radius = Reel.radius(Reel.leader)
	local axle = frame * CFrame.new(0, Reel.axis / M, Reel.spindle(radius) / M)
	local drum = Form.place(m, OLED.axle, axle, SPAN + 2 * B, 2 * Reel.core, 2 * Reel.core, 0, P.Hood, TRIM)
	assert(drum:IsA("Part"))
	drum.Shape = Enum.PartType.Cylinder
	for i = 1, Reel.count do
		local y, z, turn = Reel.link(i, Reel.leader, radius)
		local cf = frame * CFrame.new(0, y / M, z / M) * CFrame.Angles(turn, 0, 0)
		-- Rolled knuckles meet along the pitch line. Both ends ride in
		-- the side channels. Extrude one shared die along the axle.
		Form.place(
			m,
			OLED.link .. i,
			cf * CFrame.Angles(0, 0, Reel.extrusion),
			Reel.pitch,
			Reel.back,
			Reel.width + 2 * Reel.tongue,
			Reel.back / 2,
			P.Grate,
			TRIM
		)
	end
end

-- A C section captures the batten ends. Cut the channel at the origin,
-- then set only its length for the straight run below the cassette.
local function channel(m: Model, frame: CFrame, side: number)
	local name = if side < 0 then OLED.left else OLED.right
	local origin = CFrame.new()
	local strip = Form.place(m, name, origin, 1, 2, 1, 0, P.Fin, TRIM)
	local gap = origin * CFrame.new(-side / (2 * M), 0, (Reel.film + Reel.back) / (2 * M * GUIDE))
	local cut = Form.place(m, name, gap, 1, (Reel.back + Reel.film) / GUIDE, 2, 0, P.Fin, TRIM)
	local rail = Form.combine(m, name, { strip }, { cut }, P.Fin, TRIM)
	rail.Size = Vector3.new(GUIDE, Reel.leader, GUIDE * 2) / M
	rail.CFrame = frame * CFrame.new(side * (Reel.width + GUIDE) / (2 * M), 0, 0)
end

-- Fit a separate TV key at the free outer end of each bedside switch
-- plate. Read the real stone-top datum in either construction or world.
local function controls(m: Model, king: Instance, panel: BasePart, world: CFrame?)
	local bed = N.cf(BED.u, BED.v, 0, BED.yaw)
	local sides: { [number]: boolean } = {}
	for _, stand in king:GetChildren() do
		if stand.Name ~= S.name.stand then
			continue
		end
		local plate = stand:FindFirstChild(S.name.plate)
		assert(plate ~= nil and plate:IsA("BasePart"), "Residence93: missing bedside plate")
		local cf = if world ~= nil then world:ToObjectSpace(plate.CFrame) else plate.CFrame
		local side = math.sign(bed:PointToObjectSpace(cf.Position).X)
		assert(not sides[side], "Residence93: duplicate bedside station")
		sides[side] = true
		local x = side * (plate.Size.X / 2 + 0.11 / M)
		local key = cf * CFrame.new(x, 0, 0)
		Form.place(m, "Keywell", key, 0.18, plate.Size.Z * M, plate.Size.Y * M, 0.038, P.Fin, D)
		local face = key * CFrame.new(0, (plate.Size.Y + 0.014 / M) / 2, 0)
		local on = Form.place(m, OLED.power, face, 0.115, 0.065, 0.014, 0.024, P.Brass, D)
		R.device(on, panel, R.Device.TV, ROOM)
	end
	assert(sides[-1] and sides[1], "Residence93: missing bedside station")
	-- The setting shared by both pillows sits on the headboard centre seam.
	local t = A.at(m, BED.u, BED.v, BED.yaw)
	local back = -BED.depth / 2
	Fit.face(t, "CinemaPlate", 0, back + 0.009, 0.154, 0.018, 1.164, 1.276, 0.032, P.Fin)
	local film = Fit.face(t, OLED.movie, 0, back + 0.024, 0.111, 0.012, 1.188, 1.252, 0.019, P.Brass)
	R.movie(film, panel)
end

local function oled(parent: Instance, king: Instance, world: CFrame?)
	local m = N.model(parent, OLED.unit)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	-- Beyond the foot aisle, on the bed side of the ceiling light.
	local u, v = Furniture.offset(BED.u, BED.v, BED.yaw, 0, 3.36)
	local t = A.at(m, u, v, BED.yaw + 180)
	local ceiling = Space.Primary.ceiling - N.Kit.Detail.BRASS_LINE_D * M
	local bottom = ceiling - Reel.casing
	local seat, feed = bottom + Reel.rail, bottom + Reel.rail + Reel.leader
	cassette(t, bottom, ceiling)
	backing(m, N.cf(u, v, feed, t.yaw))
	local panel = t.panel(OLED.panel, 0, 0, Reel.width, Reel.film, seat, feed, P.Lacquer, TRIM)
	panel:AddTag(Tag.Fabric)
	for _, side in SIDES do
		channel(m, panel.CFrame, side)
	end
	Fit.pad(t, OLED.bar, 0, 0, SPAN, 0.074, bottom, seat, 0.022, P.Brass, TRIM)
	controls(m, king, panel, world)
	return m
end

local function windowLibrary(m: Model)
	Decor.rug(m, RUG.u, RUG.v, 0, RUG.width, RUG.depth, P.OatmealLinen, P.CognacLeather)
	A.sofa(m, SOFA.u, SOFA.v, 180, 3.52, 1.256, 3, P.OatmealLinen)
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
	local m = N.model(parent, NAME.chamber)
	Decor.rug(m, BED.u, BED.v, BED.yaw, 5.62, 4.49, P.OatmealLinen, P.CognacLeather)
	local king = S.bed(m, BED.u, BED.v, BED.yaw, 3.12, BED.depth, SCHEME)
	hearth(m)
	oled(m, king)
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
	local laundry = require("./Residence93Laundry")
	local m = N.model(parent, laundry.names.dressing)
	local d, h = laundry.depth, laundry.height
	local west, east = Space.DressingWest, Space.DressingEast
	for _, room in { west, east } do
		local u = (room.u0 + room.u1) / 2
		Decor.rug(m, u, 29.622, 0, 2.38, 3.038, P.OatmealLinen, P.CognacLeather)
		C.wardrobe(m, ROOM, room.u0 + HALF + d / 2, 29.2, -90, 3.935, d, h)
		S.mirror(m, ROOM, u, room.v0 + HALF + 0.019, 0, 1.677)
	end
	C.wardrobe(m, ROOM, west.u1 - HALF - d / 2, 29.2, 90, 3.935, d, h)
	A.bench(m, 39.93, 28.452, 180, 1.606, 0.81, 2, P.CharcoalWool)
	C.case(m, east.u1 - HALF - d / 2, laundry.linenV, 90, laundry.linenWidth, d, h, C.Stock.Towels)
	laundry.build(m)
	local folding = Home.counter
	local t = A.at(m, 44.297, laundry.foldV, 0)
	for i = 1, 3 do
		Fit.pad(
			t,
			"PressedShirt",
			0,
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
	local collarU, collarV = t.point(0, -0.116)
	Form.rim(m, "Collar", collarU, collarV, 0.184, 0.147, top, top + 0.034, 0, 0.071, 0.017, P.Fabric)
	for i = 1, 3 do
		t.round("Button", 0, 0.057 * i, top, top + 0.008, 0.009, P.Stone)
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
		C.glass(t, -0.859 + i * 0.197, 0.128, top)
		A.stool(m, u + i - 2, 23.108, 180, 0.677, 0.66)
	end
	Fit.pad(t, "Mat", 0.324, 0, 0.423, 0.522, top, top + 0.021, 0.042, P.Grate, D)
	t.round("Shaker", 0.324, 0, top + 0.021, top + 0.244, 0.071, P.Stainless)
	t.round("Mix", 0.324, 0, top + 0.244, top + 0.308, 0.053, P.Brass)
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
return table.freeze({
	build = build,
	bathingPair = bathingPair,
	hearth = hearth,
	hearthAt = FIRE,
	sofa = SOFA,
	oled = oled,
	name = NAME,
})
