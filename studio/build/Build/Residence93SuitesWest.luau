--!strict
-- Furnishing 07, upper GUST metres. West rooms share a mirrored service
-- layout. Their study, seat groups, outlooks and materials are individual.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture").fitted
local R = require("./Residence93")
local Attr = require("./Residence93Names").Attr
local Plan = require("./Residence93Plan")
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local S = require("./Residence93SuitesDetails")
local Bath = require("./Residence93Bath")
local Drapes = require("./Residence93SuitesDrapery")
local Decor = require("./ResidenceSocialDecor").fitted
local Home = require("./ResidencePrivatePlan")
local Fit = require("./Residence93SuitesFit")
local Form = require("./Residence93Form")
local Floor = require("./ResidenceFloorsPlan").top
local P, Room, D = N.P, R.Room, A.trim
local HALF = Plan.typical / 2
local Space = Plan.rooms
local KING, DEPTH = 2.38, 2.3
-- Move the lounge towards the glazing as one group. The carpet binding
-- sits just inside the full stroke of the two curtain courses.
local WINDOW = -3.4
local LINEN = C.Stock.Towels
local WARDROBE_DEPTH, WARDROBE_HEIGHT = 0.65, 2.33
local IVORY: S.Scheme =
	table.freeze({ room = Room.Suite01, wood = P.Oak, cloth = N.Kit.Finish.Upholstery, accent = P.OatmealLinen })
-- Keep the northern lamp table clear of the garden sensor.
local AMBER: S.Scheme = table.freeze({
	room = Room.Suite02,
	wood = P.Walnut,
	cloth = P.CognacLeather,
	accent = S.woven(P.Brass),
	tableInset = 0.3,
})
local SAGE: S.Scheme =
	table.freeze({ room = Room.Suite03, wood = P.Oak, cloth = P.OatmealLinen, accent = S.woven(P.Celadon) })
local BRONZE: S.Scheme =
	table.freeze({ room = Room.Suite04, wood = P.Fin, cloth = P.CharcoalWool, accent = S.woven(P.CognacLeather) })

local function westBathroom(parent: Model, room: string, bath: Plan.Room, hand: number)
	local m = N.model(parent, room)
	local base = if hand > 0 then bath.v0 else bath.v1
	local function at(delta: number): number
		return base + hand * delta
	end
	Bath.vanity(m, room, bath.u1 - HALF - 0.33, at(4.602), 90, 1.92, 1.142)
	Bath.wc(m, room, bath.u0 + HALF + 0.47, at(2.32), -90)
	Bath.bath(m, room, -51.43, at(0.835), 0, 2.31, 1.19, 1)
	Bath.shower(m, room, -49.11, at(1.056), if hand > 0 then 0 else 180, 1.88, 1.802, 1)
	A.panel(m, -49.87, at(5.686), if hand > 0 then 180 else 0, room)
end

local function westClothes(parent: Model, room: string, walk: Plan.Room, hand: number)
	local centre = (walk.v0 + walk.v1) / 2
	C.wardrobe(parent, room, walk.u1 - HALF - WARDROBE_DEPTH / 2, centre, 90, 3.81, WARDROBE_DEPTH, WARDROBE_HEIGHT)
	local y = if hand > 0 then walk.v0 else walk.v1
	S.mirror(parent, room, -49.92, y + hand * (HALF + 0.019), if hand > 0 then 0 else 180, 1.23)
end

local function ivory(parent: Instance)
	local m = N.model(parent, IVORY.room)
	local room = IVORY.room
	local u, v = -56.37, 8.015
	Decor.rug(m, u + 0.33, v, 0, 4.62, 3.74, P.OatmealLinen, P.CognacLeather)
	S.bed(m, u, v, -90, KING, DEPTH, IVORY)
	S.television(m, room, -53.07, v, 90, 2.78, IVORY.wood)
	Decor.rug(m, WINDOW - 57.48, 12.26, 0, 4.44, 3.71, P.Fabric, P.OatmealLinen)
	A.sofa(m, WINDOW - 56.24, 12.25, 90, 2.78, 1.28, 2, IVORY.cloth)
	A.bench(m, WINDOW - 58, 12.22, -90, 0.87, 0.73, 1, IVORY.accent)
	A.books(m, WINDOW - 58.14, 11.2, 0, 1.53, 0.745)
	S.desk(m, room, WINDOW - 57.72, 15.38, 180, 3.54, 0.78, P.Oak)
	local console = WINDOW - 59.36
	C.case(m, console, 9.55, -90, 1.95, 0.67, 0.705, C.Stock.Tea)
	A.lamp(m, room, console, 9.96, 0.705, 0.708)
	-- The tree form is seeded by the point of construction. Translate
	-- each finished plant so the foliage follows the pot unchanged.
	local shift = CFrame.new(N.cf(0, 0, 0).RightVector * (WINDOW / N.MetresPerStud))
	for _, plant in { F.planter(m, -59.18, 7.13, 0, 0.46, 2.17), F.planter(m, -59.41, 14.48, 0, 0.272, 1.12) } do
		for _, part in plant:GetDescendants() do
			if part:IsA("BasePart") then
				part.CFrame = shift * part.CFrame
			end
		end
	end
	S.moon(m, room, -56.26, Space.Suite01.v0 + HALF + 0.028, 0, 2.72, P.Oak, 1)
	A.panel(m, -51.58, Space.Suite01.v1 - HALF - 0.014, 180, room)
	Drapes.west(m, 6.5, 15)
	westClothes(m, room, Space.Walk01, 1)
	westBathroom(m, Room.Suite01Bath, Space.Bath01, 1)
end

-- Three pressed specimens on linen. A brass fillet sets each mount
-- into the walnut writing wall. Local +V faces the writer.
local function herbarium(parent: Instance, v: number)
	local m = N.model(parent, "Herbarium")
	local t = A.at(m, Space.Fern.u1 - HALF - A.board, v, 90)
	local face = A.board
	t.panel("Wainscot", 0, 0, 3.94, 2 * face, Floor, 2.74, P.Walnut)
	for i, colour in { P.Foliage, P.Celadon, P.TealVelvet } do
		local x = (i - 2) * 1.19
		Fit.face(t, "Fillet", x, face + 0.012, 1.036, 0.024, 0.989, 2.503, 0.059, P.Brass, 0.018)
		Fit.face(t, "Mount", x, face + 0.008, 1, 0.016, 1.007, 2.485, 0.041, P.OatmealLinen)
		local front = face + 0.025
		t.panel("Rachis", x, front, 0.018, 0.018, 1.21, 2.29, P.Walnut, D)
		for j = 1, 6 do
			local z = 1.32 + j * 0.139
			local length = 0.352 - 0.019 * (j - 3) ^ 2
			for _, side in A.sides do
				local angle = math.rad(19 + j * 2 + i * 2)
				local u, y = t.point(x + side * (length * math.cos(angle) / 2 + 0.009), front)
				local cf = N.cf(u, y, z + length * math.sin(angle) / 2, t.yaw) * CFrame.Angles(0, 0, side * angle)
				Form.place(m, "Pinna", cf * CFrame.Angles(-math.pi / 2, 0, 0), length, 0.076, 0.016, 0.038, colour, D)
			end
		end
		t.panel("Label", x, front, 0.24, 0.018, 1.083, 1.147, P.Brass, D)
	end
end

-- The herbarium drawer slides in its own two oak runners beside the
-- kneehole. The pressed leaves and labels belong to the moving tray.
local function specimens(t: A.Frame)
	local x, y, w, d = -0.96, 0.145, 0.82, 0.63
	local z, h = 0.484, 0.144
	local u, v = t.point(x, y)
	local tray = C.drawer(t.model, u, v, t.yaw, w, d, z, h, C.Stock.Paper)
	local case = A.at(tray, u, v, t.yaw)
	for _, side in A.sides do
		local rail = x + side * (w / 2 + 0.03)
		t.panel(
			"Runner",
			rail,
			y,
			0.048,
			d,
			z - 0.026,
			Home.deskHeight - 2 * A.board - N.Kit.Detail.INLAY_W * N.MetresPerStud,
			P.Oak
		)
		t.panel("Guide", rail - side * 0.036, y, 0.024, d, z - 0.026, z - 0.006, P.Brass, D)
	end
	local sheet = z + h - A.board
	for i, colour in { P.Foliage, P.TealVelvet, P.CognacLeather } do
		local at = (i - 2) * 0.213
		case.panel("Vein", at, 0.052, 0.008, 0.224, sheet, sheet + 0.007, P.Walnut, D)
		for j = 1, 3 do
			for _, side in A.sides do
				local a, b = case.point(at + side * 0.035, j * 0.06 - 0.066)
				Form.rounded(
					tray,
					"PressedLeaf",
					a,
					b,
					0.082,
					0.032,
					sheet,
					sheet + 0.006,
					t.yaw + side * 32,
					0.016,
					colour,
					D
				)
			end
		end
		case.panel("Accession", at, 0.2, 0.089, 0.028, sheet, sheet + 0.006, P.Brass, D)
	end
end

local function instruments(t: A.Frame)
	local top, scale = Home.deskHeight, N.MetresPerStud
	local x = 0.811
	A.edge(t, "SpecimenCard", 0.016, x, 0.132, 0.273, 0.372, top, top + 0.009, P.Fabric, D)
	A.edge(t, "Lanceolate", 0.045, x, 0.132, 0.09, 0.218, top + 0.009, top + 0.016, P.Foliage, D)
	t.panel("Midrib", x, 0.15, 0.008, 0.217, top + 0.016, top + 0.022, P.Brass, D)
	t.round("Counterweight", x, -0.23, top, top + 0.033, 0.114, P.Walnut)
	t.round("Post", x, -0.23, top + 0.033, top + 0.341, 0.016, P.Brass)
	t.panel("Arm", x, -0.113, 0.023, 0.234, top + 0.259, top + 0.289, P.Fin, D)
	local u, v = t.point(x, 0.132)
	Form.rim(t.model, "LensRing", u, v, 0.265, 0.265, top + 0.256, top + 0.292, 0, 0.1325, 0.013, P.Brass)
	t.round("Magnifier", x, 0.132, top + 0.263, top + 0.285, 0.1195, P.Glass)
	-- Tilt the reference volume toward the writing chair. All offsets
	-- from the inclined board follow its normal and bottom edge.
	local a, b = t.point(-0.824, -0.029)
	local pitch = math.rad(-27)
	local plane = N.cf(a, b, top + 0.143, t.yaw) * CFrame.Angles(pitch, 0, 0)
	A.edge(t, "Plinth", 0.02, -0.824, -0.029, 0.483, 0.385, top, top + 0.026, P.Walnut, D)
	for _, side in A.sides do
		t.round("Stay", -0.824 + side * 0.184, -0.156, top + 0.026, top + 0.197, 0.014, P.Brass)
	end
	local function place(
		name: string,
		dx: number,
		dy: number,
		dz: number,
		w: number,
		d: number,
		h: number,
		finish: N.Finish
	)
		local cf = plane * CFrame.new(dx / scale, dz / scale, -dy / scale)
		Form.place(t.model, name, cf, w, d, h, 0.011, finish, D)
	end
	place("BookCradle", 0, 0, 0, 0.551, 0.412, 0.023, P.Walnut)
	place("Stop", 0, 0.181, 0.039, 0.536, 0.028, 0.055, P.Brass)
	place("Binding", 0, 0, 0.018, 0.496, 0.334, 0.013, P.TealVelvet)
	for _, side in A.sides do
		place("Vellum", side * 0.122, 0, 0.041, 0.235, 0.322, 0.033, P.Fabric)
		for j = 1, 3 do
			place("Plate", side * 0.122, 0.066 * (j - 2), 0.061, 0.137, 0.026, 0.007, P.Celadon)
		end
	end
end

local function readingChair(parent: Instance)
	local m = N.model(parent, "ReadingChair")
	local t = A.at(m, -55.89, 37.14, 142)
	local h = N.Kit.Plan.SEAT_Z * N.MetresPerStud + 0.084
	A.edge(t, "Pedestal", 0.118, 0, -0.07, 1.024, 1.16, Floor, 0.187, P.Walnut, nil)
	A.edge(t, "Cushion", 0.137, 0, -0.03, 0.878, 0.878, 0.187, h, P.CognacLeather, D)
	local pad = t.panel("Seat", 0, -0.03, 0.828, 0.831, h - 0.025, h, P.Invisible, Fit.seat)
	pad:SetAttribute(Attr.LongPad, 0)
	R.seat(pad, R.Pose.Recline)
	for _, side in A.sides do
		A.edge(t, "Arm", 0.085, side * 0.535, -0.113, 0.185, 1.093, 0.187, 0.605, P.Walnut, nil)
		A.edge(t, "ArmPad", 0.085, side * 0.535, -0.113, 0.185, 1.093, 0.605, 0.683, P.CognacLeather, D)
	end
	local u, v = t.point(0, -0.646)
	local back = N.cf(u, v, 0.807, t.yaw) * CFrame.Angles(math.rad(18), 0, 0)
	local face = CFrame.Angles(-math.pi / 2, 0, 0)
	Form.place(m, "Back", back * face, 0.875, 1.075, 0.184, 0.127, P.CognacLeather, D)
	local roll = back * CFrame.new(0, 0.331 / N.MetresPerStud, -0.132 / N.MetresPerStud)
	Form.place(m, "HeadRoll", roll * face, 0.713, 0.265, 0.099, 0.113, P.OatmealLinen, D)
	A.edge(t, "Plinth", 0.091, 0, 0.701, 0.681, 0.352, Floor, 0.212, P.Walnut, nil)
	A.edge(t, "Footrest", 0.139, 0, 0.701, 0.873, 0.552, 0.212, h - 0.024, P.CognacLeather, nil)
end

-- The planters divide two rooms within the chamfer. Keep the entry
-- landing clear across the full width of the automatic opening.
local function fern(study: Instance)
	local v = 31.78
	herbarium(study, v)
	Decor.rug(study, -55.86, v, 90, 4.14, 2.91, P.CharcoalWool, P.CognacLeather)
	local desk = S.desk(study, AMBER.room, -55.11, v, 90, 3.64, 0.95, AMBER.wood)
	local t = A.at(desk, -55.11, v, 90)
	specimens(t)
	instruments(t)
	S.shelves(study, -Plan.faceU + 0.22, 31.86, -90, 3.91, 2.68, AMBER.wood)
	S.shelves(study, Space.Fern.u1 - HALF - 0.2, 39.27, 90, 3.9, 2.18, AMBER.wood)
	local yaw = -135
	Decor.rug(study, -59.85, 35.51, yaw, 3.9, 2.95, P.OatmealLinen, P.TealVelvet)
	A.sofa(study, -60.52, 36.18, yaw, 2.72, 1.18, 2, P.TealVelvet)
	A.books(study, -59.91, 35.11, yaw, 1.53, 0.57)
	readingChair(study)
end

-- The chair and lamp stay south of the route to the study door.
-- Its west jamb lands beyond the head of the king and both lamp tables.
local function amber(parent: Instance)
	local m = N.model(parent, AMBER.room)
	local room = AMBER.room
	local u, v = -56.27, 26.945
	Decor.rug(m, u + 0.34, v, 0, 4.67, 3.74, P.CognacLeather, P.OatmealLinen)
	S.bed(m, u, v, -90, KING, DEPTH, AMBER)
	S.television(m, room, -53.07, v, 90, 2.78, P.Walnut)
	Decor.rug(m, -57.79, 21.04, 0, 4.7, 3.51, P.OatmealLinen, P.CharcoalWool)
	A.sofa(m, -58.78, 20.995, -90, 2.72, 1.24, 2, P.CognacLeather)
	A.chair(m, -56.8, 22, 55, 1.08, 1.08, P.OatmealLinen)
	A.books(m, -56.58, 20.47, 0, 1.53, 0.76)
	A.lamp(m, room, -55.68, 22.34, 0, 1.52)
	C.case(m, -52.25, 19.56, 0, 1.86, 0.72, 0.76, C.Stock.Tea)
	F.planter(m, -60.11, 20.38, 0, 0.425, 1.61)
	S.moon(m, room, -58.53, Space.Suite02.v0 + HALF + 0.028, 0, 2.86, P.Walnut, 2)
	A.panel(m, -52.39, Space.Suite02.v0 + HALF + 0.014, 0, room)
	Drapes.west(m, 20, 28)
	westClothes(m, room, Space.Walk02, -1)
	westBathroom(m, Room.Suite02Bath, Space.Bath02, -1)
	local study = N.model(m, "FernStudy")
	fern(study)
	for i, tree in { { -59.34, 31.64, 0.32 }, { -58.32, 33, 0.37 }, { -56.72, 34.49, 0.48 }, { -54.96, 35.69, 0.56 } } do
		F.planter(study, tree[1], tree[2], i * 20, tree[3], tree[3] * 4.5)
	end
end

-- The 03 daybed lies along the window. A single full-length cushion
-- keeps the occupant's legs out of the approach to the writing desk.
local function daybed(parent: Instance)
	local t = A.at(N.model(parent, "Daybed"), -44.84, 43.36, -90)
	local w, d = 1.275, 2.97
	local top = N.Kit.Plan.SEAT_Z * N.MetresPerStud
	local welt = N.Kit.Detail.WELT_D * N.MetresPerStud
	Fit.pad(t, "Shadow", 0, 0, w - 0.24, d - 0.26, Floor, 0.14, 0.129, P.Fin)
	A.rounded(t, w, d, 0.14, 0.22, 0.136, SAGE.wood)
	A.rounded(t, w - 0.03, d - 0.03, 0.22, top - welt, 0.122, SAGE.cloth)
	Fit.pad(t, "Welt", 0, 0, w - 0.03, d - 0.03, top - welt, top, 0.122, SAGE.accent, D)
	Fit.pad(t, "DayPad", 0, 0, w - 0.06, d - 0.29, top, top + 0.043, 0.111, SAGE.accent, D)
	local pad = t.panel("DayCushion", 0, 0, w - 0.06, d - 0.29, top, top + 0.043, SAGE.accent, Fit.support)
	R.seat(pad, R.Pose.Lie)
	Fit.pad(t, "Headrest", 0, -1.13, w - 0.17, 0.12, top + 0.043, top + 0.173, 0.055, SAGE.cloth, D)
	local a, b = t.point(-0.55, -1.322)
	local x, y = t.point(0.55, -1.322)
	N.tube(t.model, "Bolster", a, b, top + 0.17, x, y, top + 0.17, 0.127, SAGE.accent, D)
	for _, sign in A.sides do
		local i, j = t.point(sign * 0.55, -1.322)
		local k, l = t.point(sign * 0.568, -1.322)
		N.tube(t.model, "EndCap", i, j, top + 0.17, k, l, top + 0.17, 0.113, SAGE.cloth, D)
		t.panel("Piping", 0, 1.091 + sign * 0.028, w - 0.06, welt, top + 0.043, top + 0.043 + welt, SAGE.cloth, D)
	end
end

local function sage(parent: Instance)
	local m = N.model(parent, SAGE.room)
	local room = SAGE.room
	local u = -51.83
	Decor.rug(m, u, 37.92, 0, 3.96, 3.94, SAGE.cloth, SAGE.accent)
	S.bed(m, u, 37.25, 0, KING, DEPTH, SAGE)
	S.television(m, room, u, 40.6, 180, 2.35, P.Oak)
	S.shelves(m, u, 40.9, 0, 2.26, 1.18, P.Oak)
	A.panel(m, Space.Suite03.u1 - HALF - 0.014, 38.55, 90, room)
	local bay = N.model(m, "WritingBay")
	Decor.rug(bay, -44.45, 42.51, 0, 5.39, 3.29, SAGE.cloth, SAGE.accent)
	daybed(bay)
	A.books(bay, -42.48, 43.12, 0, 1.28, 0.82)
	A.lamp(bay, room, -46.96, 43.17, 0, 1.53)
	F.planter(bay, -48.03, 43.23, 0, 0.45, 1.973)
	S.desk(bay, room, -39.7, 42.52, 90, 3.04, 0.81, P.Oak)
	Drapes.north(m, -42)
	C.wardrobe(m, room, -48.1, 30.938, 0, 2.62, WARDROBE_DEPTH, WARDROBE_HEIGHT)
	S.mirror(m, room, -46.719, 32.24, 90, 1.08)
	local bath = N.model(m, Room.Suite03Bath)
	Bath.vanity(bath, bath.Name, -53.57, 35.03, -90, 1.32, 1.027)
	Bath.wc(bath, bath.Name, -50.17, 33.046, 90)
	Bath.bath(bath, bath.Name, -50.98, 31.35, 0, 2.17, 1.11, 1)
	Bath.shower(bath, bath.Name, -52.99, 31.57, 0, 1.752, 1.814, 1)
	A.panel(bath, -52.62, 35.686, 180, bath.Name)
end

local function bronze(parent: Instance)
	local m = N.model(parent, BRONZE.room)
	local room = BRONZE.room
	local u, v = -26.87, 41.04
	Decor.rug(m, u + 1.01, v, 0, 4.51, 4.14, P.CharcoalWool, P.OatmealLinen)
	S.bed(m, u, v, -90, KING, DEPTH, BRONZE)
	-- A shallow bench at the foot of the king leaves the turn around the bath clear.
	A.bench(m, u + 1.39, v, -90, 1.64, 0.45, 2, P.CognacLeather)
	S.television(m, room, -22.06, v, 90, 2.41, P.Fin)
	S.desk(m, room, -27.55, 37.33, -90, 2.72, 0.79, P.Walnut)
	A.chair(m, -24.64, 43.44, -23, 1.29, 1.07, P.CharcoalWool)
	A.drum(m, -26.1, 43.41, 0.384)
	A.lamp(m, room, -26.1, 43.41, A.low, 0.748)
	F.planter(m, -27.51, 43.57, 0, 0.375, 1.68)
	Drapes.north(m, -23)
	C.wardrobe(m, room, -19.053, 40.9, 90, 2.63, WARDROBE_DEPTH, WARDROBE_HEIGHT)
	S.mirror(m, room, -20.65, 39.519, 0, 1.18)
	A.panel(m, -23.314, 35.49, 90, room)
	local bath = N.model(m, Room.Suite04Bath)
	Bath.vanity(bath, bath.Name, -19.03, 38.49, 90, 1.567, 1.09)
	Bath.wc(bath, bath.Name, -22.63, 36.579, -90)
	Bath.bath(bath, bath.Name, -21.72, 35.18, 0, 2.25, 1.104, 1)
	Bath.shower(bath, bath.Name, -19.726, 35.394, 0, 1.697, 1.712, 1)
	A.panel(bath, -19.953, 39.286, 180, bath.Name)
end

-- Removable wall lining fronts the services in the strip behind 02.
-- Sliding access panels park over the fixed cheek, preserving the aisle.
local function linen(m: Instance)
	local service = N.model(m, "UtilityStrip")
	local y = Space.Fern.v0 + HALF
	for i = 1, 3 do
		local t = A.at(service, -53.9 + (i - 0.5) * 1.9, y, 0)
		t.panel("ShadowBox", 0, 0.055, 1.9, 0.11, 0.11, 2.13, P.Grate)
		for _, s in A.sides do
			t.round("Feed", 0.26 * s, 0.152, 0, 2.11, 0.034, P.Stainless)
			t.round("Sleeve", 0.26 * s, 0.152, 0.87, 1.01, 0.045, P.Brass)
			local a, b = t.point(s * 0.26, 0.181)
			local c, d = t.point(s * 0.26, 0.191)
			N.tube(service, "IsolationValve", a, b, 0.937, c, d, 0.937, 0.071, P.Fin, D)
			t.panel("Lever", s * 0.26, 0.199, 0.139, 0.016, 0.925, 0.949, P.Brass, D)
		end
		t.panel("Skirt", 0, 0.113, 1.9, 0.226, 0, 0.11, P.Fin)
		t.panel("Fixed", 0.475, 0.212, 0.94, 0.027, 0.11, 2.13, P.Walnut)
		local x, b = t.point(-0.475, 0.251)
		local pull = N.model(service, "RemovableFace")
		local panel = A.at(pull, x, b, 0)
		Fit.face(panel, "Veneer", 0, 0, 0.94, 0.028, 0.11, 2.13, 0.036, P.Walnut)
		Fit.face(panel, "Frame", 0, 0.018, 0.857, 0.008, 0.159, 2.081, 0.032, P.Fin, 0.014)
		local grip = Fit.face(panel, "Tab", -0.315, 0.022, 0.16, 0.016, 1, 1.075, 0.03, P.Brass)
		R.slide(grip, pull, R.Slide.Cabinet, grip.CFrame.RightVector * (0.95 / N.MetresPerStud))
	end
	C.case(m, -47.414, 10.52, -90, 5.92, 0.726, 2.35, LINEN)
	S.moon(m, Room.Lounge, -Plan.faceU + 0.028, 17.5, -90, 2.36, P.Walnut, 3)
end

local function lounge(parent: Instance)
	local m = N.model(parent, Room.Lounge)
	Decor.rug(m, -41.84, 20.01, 0, 7.62, 5.42, P.CognacLeather, P.OatmealLinen)
	A.sofa(m, -42.05, 18.08, 0, 4.66, 1.43, 4, P.TealVelvet)
	A.sofa(m, -42.47, 21.73, 180, 3.63, 1.32, 3, P.CognacLeather)
	A.chair(m, -39.12, 20.54, 123, 1.41, 1.37, P.TealVelvet)
	A.books(m, -42.13, 19.93, 0, 2.86, 1.15)
	A.drum(m, -44.42, 19.72, 0.53)
	A.lamp(m, Room.Lounge, -44.42, 19.72, A.low, 0.762)
	F.planter(m, -45.02, 22.01, 0, 0.44, 1.83)
	F.planter(m, -38.49, 17.94, 0, 0.49, 2.06)
	A.panel(m, Space.Suite01.u1 + HALF + 0.014, 14.52, -90, Room.Lounge)
	linen(m)
end

local function board(parent: Instance, u: number, v: number, h: number)
	local t = A.at(N.model(parent, "Baduk"), u, v, 0)
	local size, pitch = 0.97, 0.048
	Fit.pad(t, "Goban", 0, 0, size, size, h, h + 0.075, 0.031, P.Oak)
	for i = -9, 9 do
		t.panel("File", i * pitch, 0, 0.008, 18 * pitch, h + 0.075, h + 0.083, P.Fin, D)
		t.panel("Rank", 0, i * pitch, 18 * pitch, 0.008, h + 0.083, h + 0.091, P.Fin, D)
	end
	for _, x in { -6, 0, 6 } do
		for _, y in { -6, 0, 6 } do
			t.round("StarPoint", x * pitch, y * pitch, h + 0.091, h + 0.094, 0.012, P.Fin)
		end
	end
	for i, pos in
		{
			{ 3, 6 },
			{ 4, 6 },
			{ 5, 5 },
			{ 3, 5 },
			{ -4, -6 },
			{ -5, -6 },
			{ -4, -5 },
			{ -6, -6 },
			{ -3, -5 },
			{ -5, -4 },
			{
				6,
				-6,
			},
			{
				-6,
				6,
			},
		}
	do
		local base = h + (if pos[1] % 6 == 0 and pos[2] % 6 == 0 then 0.094 else 0.091)
		t.round(
			"Stone",
			pos[1] * pitch,
			pos[2] * pitch,
			base,
			base + 0.022,
			0.022,
			if i % 2 == 0 then P.Ceramic else P.Lacquer
		)
	end
	for _, s in A.sides do
		local x, y, r = s * 0.734, s * 0.425, 0.126
		local a, b = t.point(x, y)
		Form.bowl(t.model, "Bowl", a, b, 2 * r, 2 * r, h, h + 0.121, 0, r, 0.014, P.Walnut)
		local lidX, base = if s > 0 then x + 0.308 else x, if s > 0 then h else h + 0.121
		t.round("Lid", lidX, y, base, base + 0.025, 0.136, P.Lacquer)
		t.round("Knob", lidX, y, base + 0.025, base + 0.044, 0.044, P.Walnut)
		if s > 0 then
			t.round("Reserve", x, y, h + 0.014, h + 0.078, r - 0.015, P.Ceramic)
			for i = 1, 8 do
				local angle = math.pi * i / 4
				t.round(
					"Counter",
					x + 0.077 * math.cos(angle),
					y + 0.077 * math.sin(angle),
					h + 0.078,
					h + 0.1,
					0.022,
					P.Ceramic
				)
			end
		end
	end
end

local function snug(parent: Instance)
	local m = N.model(parent, Room.Snug)
	A.sofa(m, -32.75, 43.21, 180, 3.88, 1.33, 3, P.CharcoalWool)
	A.chair(m, -30.29, 41.73, 61, 1.246, 1.149, P.CognacLeather)
	Decor.rug(m, -32.33, 42.25, 0, 6.67, 3.67, P.OatmealLinen, P.CognacLeather)
	A.books(m, -32.61, 41.71, 0, 2.39, 1.03)
	F.planter(m, -35.53, 43.35, 0, 0.431, 2.036)
	A.lamp(m, Room.Snug, -29.4, 43.18, 0, 1.68)
	S.shelves(m, -35.996, 36.55, -90, 4.28, 1.63, P.Walnut)
	S.shelves(m, -29.074, 37.2, 90, 5.86, 2.282, P.Walnut)
	local x, y = -32.628, 36.66
	Decor.rug(m, x, y, 0, 5.25, 4.284, P.CognacLeather, P.OatmealLinen)
	F.desk(m, x, y, 0, 3.31, 1.52, Home.deskHeight, P.Walnut)
	for _, s in A.sides do
		for _, side in A.sides do
			A.chair(m, x + side * 0.952, y + s * 1.389, if s > 0 then 180 else 0, 0.917, 0.876, P.OatmealLinen)
		end
	end
	board(m, x, y, Home.deskHeight)
	Decor.book(m, x + 1.164, y, 0, Home.deskHeight, P.CharcoalWool)
	A.lamp(m, Room.Snug, x - 1.287, y, Home.deskHeight, 0.57)
	A.panel(m, Space.Reading.u0 + HALF + 0.014, 41.4, -90, Room.Snug)
end
local function build(parent: Instance)
	ivory(parent)
	amber(parent)
	sage(parent)
	bronze(parent)
	lounge(parent)
	snug(parent)
end
return table.freeze({ build = build, fern = fern })
