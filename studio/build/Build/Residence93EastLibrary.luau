--!strict
-- Furnishing 03 sheet 08 and section B. Ground stacks face two reading
-- bays flanking the six-metre opening. The enclosed gallery returns to
-- the five-place worktable on the central projection.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
local D = require("./ResidenceSocialDecor").fitted
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local Art = require("./Residence93EastCollection")
local R = require("./Residence93")
local Plan = require("./Residence93Plan")
local Upper = require("./Residence93StructurePlan")
local S = N.MetresPerStud
local P, Room, trim = N.P, R.Room, A.trim
local library = Room.Library
local work = 0.764 -- drafting height for the broad writing and atlas desks
local function screen(parent: Instance, u: number, v: number, w: number)
	local t = A.at(N.model(parent, "PaperScreen"), u, v, 0)
	A.face(t, "Screen", 0.57, 0, 0, w, 0.12, 0, 2.12, P.Oak)
	for _, s in A.sides do
		local a, b = t.point(0, 0.081 * s)
		local cf = N.cf(a, b, 1.09, t.yaw) * CFrame.Angles(math.pi / 2, 0, 0)
		Form.rimAt(t.model, "MoonWindow", cf, w - 0.06, 1.92, 0.04, 0.56, 0.058, P.Walnut)
		A.face(t, "Hanji", 0.51, 0, 0.066 * s, w - 0.162, 0.012, 0.184, 1.996, P.Fabric, trim)
		for _, side in A.sides do
			a, b = t.point(side * w * 0.252, 0.087 * s)
			Form.rimAt(
				t.model,
				"Lattice",
				N.cf(a, b, 1.09, t.yaw) * CFrame.Angles(math.pi / 2, 0, 0),
				1.32,
				1.32,
				0.03,
				0.66,
				0.025,
				P.Oak
			)
		end
	end
end

local function desk(parent: Instance, u: number, v: number, w: number, d: number, room: string)
	local m = F.desk(parent, u, v, 0, w, d, work, P.Walnut)
	local t = A.at(m, u, v, 0)
	A.lamp(m, room, u - w / 2 + 0.37, v, work, 0.51)
	D.book(m, u - w / 2 + 0.93, v, 6, work, P.OatmealLinen)
	local Relief = require("./Residence93Relief")
	local paper = t.panel("Paper", 0, 0, 1.38, 0.96, work, work + 0.008, P.Ceramic, trim)
	Relief.study(paper, room).Parent = m
	local x, y = t.point(w / 2 - 0.42, 0.166)
	Form.bowl(m, "BrushPot", x, y, 0.156, 0.156, work, work + 0.214, t.yaw, 0.078, 0.011, P.Celadon)
	for i = -1, 1 do
		local a, b = t.point(w / 2 - 0.42 + i * 0.02, 0.166)
		local c, e = t.point(w / 2 - 0.42 + i * 0.069, 0.166 + 0.032 * i)
		local tip = work + 0.359 + 0.026 * i
		N.tube(m, "Brush", a, b, work + 0.011, c, e, tip, 0.011, P.Walnut, trim)
		N.cylinder(m, "Ferrule", c, e, tip, tip + 0.025, 0.012, P.Brass, trim)
		N.cylinder(m, "Bristles", c, e, tip + 0.025, tip + 0.062, 0.012, P.Charcoal, trim)
	end
	x, y = t.point(w / 2 - 0.43, -0.192)
	Form.bowl(m, "Inkstone", x, y, 0.266, 0.231, work, work + 0.042, 0, 0.093, 0.031, P.BlackStone)
	N.cylinder(m, "Ink", x, y, work + 0.031, work + 0.036, 0.08, P.Lacquer, trim)
end

-- Fit the paper bays between the west lining and the tea and paper
-- returns. Leave room for the projecting pulls at both ends of travel.
local function paperBays(parent: Instance): Model
	local r = Plan.rooms.StudioA
	local depth = 0.4
	local u = r.u0 + Plan.typical / 2 + 0.01 + depth / 2
	return C.case(parent, u, r.v0 + 2.54, -90, 4.25, depth, 1.38, C.Stock.Paper)
end

local function ink(parent: Instance)
	local m = N.model(parent, Room.StudioA)
	local r = Plan.rooms.StudioA
	local shift = r.u1
	local floorShift = r.v0 - 15
	screen(m, shift - 5.5, floorShift + 17.19, 3.62)
	Art.books(m, shift - 5.5, floorShift + 19.54, 0, 3.61, 0.61, 1.68)
	A.rug(m, shift - 12.07, floorShift + 18.22, 6.4, 3.16)
	desk(m, shift - 12.05, floorShift + 18.99, 4.8, 1.27, Room.StudioA)
	A.chair(m, shift - 12.14, floorShift + 17.65, 0, 1.36, 1.16, P.CognacLeather)
	A.chair(m, shift - 10.28, floorShift + 17.7, 0, 1.09, 0.97, P.OatmealLinen)
	paperBays(m)
	C.case(m, shift - 16.23, floorShift + 19.45, 180, 2.36, 0.78, 0.88, C.Stock.Paper)
	local t = A.at(N.model(m, "Archive"), shift - 8.39, floorShift + 19.54, 180)
	local board = A.board
	t.panel("Back", 0, -0.305 - board / 2, 1.94, board, 0, 0.908, P.Walnut)
	A.edge(t, "Base", 0.044, 0, -0.005, 1.94, 0.6, 0, 0.04, P.Oak)
	A.edge(t, "Cap", 0.044, 0, -0.005, 1.94, 0.6, 0.873, 0.908, P.Oak)
	for _, s in A.sides do
		A.edge(t, "Side", 0.015, s * (1.94 - board) / 2, -0.005, board, 0.6, 0.04, 0.873, P.Walnut)
	end
	for i = 0, 3 do
		local bottom = 0.047 + i * 0.211
		A.edge(t, "Shelf", 0.029, 0, -0.005, 1.94 - 2 * board, 0.6, bottom - 0.007, bottom, P.Oak)
		C.drawer(
			t.model,
			shift - 8.39,
			floorShift + 19.54,
			180,
			1.94 - 2 * board - 0.01,
			0.59,
			bottom,
			0.186,
			C.Stock.Paper
		)
	end
	C.case(m, shift - 16.08, floorShift + 15.43, 0, 2.68, 0.52, 0.94, C.Stock.Tea)
	A.rug(m, shift - 1.89, floorShift + 18.03, 3.36, 3.43)
	A.sofa(m, shift - 1.14, floorShift + 18.07, 90, 2.99, 1.36, 3, P.TealVelvet)
	A.tea(A.drum(m, shift - 2.69, floorShift + 18.27, 0.54), 0, 0, A.low)
	A.lamp(m, Room.StudioA, shift - 2.69, floorShift + 19.36, 0, 1.36)
	F.planter(m, shift - 16.4, floorShift + 18.1, 0, 0.44, 1.65)
	A.panel(m, -26.57, r.v0 + Plan.typical / 2 + 0.014, 0, Room.StudioA)
	Art.hang(m, Room.StudioA, "HighPass", -31.7, r.v0 + Plan.typical / 2, 0, 2.26)
end

local function drawing(parent: Instance)
	local m = N.model(parent, Room.StudioB)
	local r = Plan.rooms.StudioB
	-- The lower storage bank ends at the clear west pass. Keep the two
	-- metre doorway and its recess clear of the freestanding paper screen.
	screen(m, 23.15, 29.34, 3.74)
	C.case(m, 23.15, 29.82, 0, 3.58, 0.7, 0.84, C.Stock.Supply)
	C.case(m, 19, 29.6, -90, 4.6, 0.6, 1.42, C.Stock.Paper)
	C.case(m, 27.62, 27.6, 0, 4.18, 0.73, 1.32, C.Stock.Paper)
	A.rug(m, 24.08, 34.45, 6.69, 5.14)
	desk(m, 24.1, 34.56, 4.7, 1.85, Room.StudioB)
	for _, x in { 23.04, 25.16 } do
		A.chair(m, x, 32.91, 0, 1.27, 1.09, P.CognacLeather)
	end
	A.chair(m, 24.13, 36.36, 180, 1.57, 1.21, P.TealVelvet)
	C.case(m, 29.3, 35.47, 90, 7.82, 0.91, 0.98, C.Stock.Paper)
	Art.books(m, 19.02, 35.8, -90, 4.83, 0.61, 2.32)
	A.rug(m, 23.89, 40.93, 8.73, 4.51)
	A.sofa(m, 23.89, 39.66, 0, 4.77, 1.6, 4, P.TealVelvet)
	A.books(m, 24.18, 41.5, 0, 2.48, 1.09)
	A.chair(m, 27.32, 41.37, 109, 1.61, 1.62, P.OatmealLinen)
	C.case(m, 28.1, 43.79, 180, 3.23, 0.76, 1.34, C.Stock.Paper)
	Art.books(m, 29.4, 41.36, 90, 3.74, 0.61, 2.34)
	A.tea(A.drum(m, 27.15, 39.46, 0.412), 0, 0, A.low)
	A.lamp(m, Room.StudioB, 19.05, 39.84, 0, 1.46)
	F.planter(m, 19.54, 43.35, 0, 0.58, 2.19)
	F.planter(m, 28.52, 29.32, 0, 0.49, 1.57)
	A.panel(m, 20.29, r.v0 + Plan.typical / 2 + 0.014, 0, Room.StudioB)
	Art.hang(m, Room.StudioB, "Foothills", r.u1 - Plan.typical / 2, 35.47, 90, 2.34)
end

local function stacks(parent: Instance)
	local m = N.model(parent, "MoonJarNiche")
	for _, s in A.sides do
		Art.books(m, 13.2 * s, 43.93, 180, 8.7, 0.61, 2.78)
		Art.books(m, 2.66 * s, 43.93, 180, 2.4, 0.61, 2.78)
	end
	local t = A.at(m, 0, 43.84, 180)
	A.face(t, "Walnut", 0.09, 0, -0.392, 2.77, 0.096, 0, 2.78, P.Walnut)
	A.edge(t, "Stand", 0.123, 0, 0.048, 2.77, 0.784, 0, 0.73, P.Walnut)
	A.edge(t, "Inlay", 0.123, 0, 0.048, 2.77, 0.784, 0.73, 0.763, P.Brass)
	A.edge(t, "Header", 0.123, 0, 0.048, 2.77, 0.784, 2.66, 2.78, P.Walnut)
	local a, b = t.point(0, -0.345)
	Form.rimAt(
		m,
		"Halo",
		N.cf(a, b, 1.706, t.yaw) * CFrame.Angles(math.pi / 2, 0, 0),
		1.751,
		1.751,
		0.037,
		0.8755,
		0.039,
		P.Brass
	)
	Art.jar(m, 0, 43.775, 0.763, 0.416, P.Ceramic)
	for _, s in A.sides do
		A.lamp(m, library, s * 1.04, 43.79, 0.763, 0.69)
	end
	local lens = A.edge(t, "NicheLight", 0.065, 0, 0.19, 1.73, 0.13, 2.637, 2.66, P.Glow, trim)
	R.light(N.Kit.light(lens, "CaseGlow"), library)
	R.glow(lens, library)
end

-- Cut circular stock between two true radial planes. Short concentric
-- sectors meet edge-to-edge and keep each envelope clear of the pier.
local function arcTrim(parent: Instance, u: number, v: number, radius: number, right: boolean)
	local angle = math.rad(11)
	local width = if right then 0.316 else 0.117
	local inner, outer = radius - width, radius + width
	local min = inner * math.cos(angle)
	local extent = 2 * outer
	local holder = Instance.new("Model")
	local stock = Form.place(
		holder,
		"Blank",
		CFrame.new((min + outer) / (2 * S), 0, 0),
		outer - min + 0.02,
		extent * math.sin(angle) + 0.02,
		0.5,
		0,
		P.Oak,
		trim
	)
	local cuts = {
		Form.place(holder, "Inside", CFrame.new(), 2 * inner, 2 * inner, 1, inner, P.Oak, trim),
		Form.rimAt(holder, "Outside", CFrame.new(), extent + 2, extent + 2, 1, outer + 1, 1, P.Oak),
	}
	for _, s in A.sides do
		local plane = CFrame.Angles(0, s * angle, 0) * CFrame.new(0, 0, -s * outer / S)
		table.insert(cuts, Form.place(holder, "Mitre", plane, extent * 2, extent, 1, 0, P.Oak, trim))
	end
	local part = Form.combine(
		holder,
		if right then "ArcCrown" else "ArcInlay",
		{ stock },
		cuts,
		if right then P.Walnut else P.Brass,
		trim
	)
	local low, high = if right then 1.026 else require("./ResidenceFloorsPlan").top, if right then 1.054 else D.rugTop
	part.Size = Vector3.new(part.Size.X, (high - low) / S, part.Size.Z)
	for i = -2, 2 do
		local panel = part:Clone()
		panel.Name = part.Name
		N.Kit.finish(panel, if right then P.Walnut else P.Brass, trim)
		panel.CFrame = N.cf(u, v, (low + high) / 2, i * 22 + (if right then 180 else 0)) * part.CFrame
		panel.Parent = parent
	end
	holder:Destroy()
	return high
end

local function arc(parent: Instance)
	local m = N.model(parent, "CurvedStacks")
	for _, pier in N.Plan.Piers do
		if pier.name == "C4" or pier.name == "B4" then
			local right = pier.u > 0
			local radius = pier.r + N.Kit.Plan.CLEAR_COLUMN * S + 0.493
			local trimTop = arcTrim(m, pier.u, pier.v, radius, right)
			local delta = 10
			local width = 2 * (radius - 0.29) * math.tan(math.rad(delta / 2)) - 0.014
			for i = -5, 5 do
				local angle = i * delta + (if right then 180 else 0)
				local u, v = F.offset(pier.u, pier.v, angle, radius, 0)
				if right then
					Art.books(m, u, v, angle - 90, width, 0.58, 1.026)
				end
				if math.abs(i) == 5 then
					A.lamp(m, library, u, v, trimTop, 0.32)
				end
			end
		end
	end
end

local function windows(parent: Instance)
	local m = N.model(parent, "WindowReading")
	for _, s in A.sides do
		A.rug(m, 13.9 * s, 41.77, 7.3, 3.02)
	end
	A.sofa(m, -14.33, 41.07, 0, 3.28, 1.32, 3, P.TealVelvet)
	A.books(m, -14.32, 42.51, 0, 2.01, 0.83)
	A.chair(m, -11.86, 41.97, 100, 1.34, 1.27, P.CognacLeather)
	F.planter(m, -17.06, 42.58, 0, 0.394, 1.36)
	A.lamp(m, library, -16.56, 41.58, 0, 1.36)
	desk(m, 13.85, 42.37, 4.02, 1.38, library)
	for _, x in { 12.7, 15.1 } do
		A.chair(m, x, 41.01, 0, 1.12, 1.04, P.CognacLeather)
	end
	F.planter(m, 17.04, 41.56, 0, 0.51, 2.13)
	A.rug(m, -6.14, 41.44, 5.4, 3.28)
	A.sofa(m, -6.2, 40.77, 0, 4.23, 1.52, 4, P.OatmealLinen)
	A.books(m, -6.23, 42.41, 0, 2.27, 0.96)
	A.lamp(m, library, -4.09, 42.27, 0, 1.33)
	F.planter(m, -8.49, 42.46, 0, 0.39, 1.68)
	A.rug(m, 6.19, 41.36, 5.48, 3.42)
	A.chair(m, 4.64, 41.35, -28, 1.58, 1.56, P.TealVelvet)
	A.chair(m, 7.49, 41.35, 28, 1.58, 1.56, P.TealVelvet)
	A.tea(A.drum(m, 6.06, 42.24, 0.52), 0, 0, A.low)
	A.lamp(m, library, 6.06, 40.38, 0, 0.66)
	F.planter(m, 8.52, 42.93, 0, 0.32, 1.36)
end

local function westBays(parent: Instance)
	local m = N.model(parent, "WestReading")
	A.rug(m, -6.14, 34.69, 5.48, 7.01)
	A.sofa(m, -7.94, 34.8, -90, 4.56, 1.52, 4, P.TealVelvet)
	A.books(m, -6.02, 34.92, 90, 2.84, 1.31)
	A.chair(m, -4.21, 33.47, 119, 1.43, 1.35, P.OatmealLinen)
	A.chair(m, -4.23, 36.24, 66, 1.43, 1.35, P.OatmealLinen)
	A.tea(A.drum(m, -4.26, 34.81, 0.43), 0, 0, A.low)
	A.lamp(m, library, -7.89, 37.64, 0, 1.41)
	F.planter(m, -7.54, 31.78, 0, 0.412, 1.47)
	A.bench(m, -5.54, 31.96, 0, 1.74, 0.95, 2, P.CharcoalWool)
	A.rug(m, -7.5, 27.85, 5, 2.7)
	A.chair(m, -8.96, 27.75, -71, 1.32, 1.27, P.CognacLeather)
	A.chair(m, -6.04, 27.75, 71, 1.32, 1.27, P.CognacLeather)
	A.tea(A.drum(m, -7.5, 28.11, 0.52), 0, 0, A.low)
	A.lamp(m, library, -5.43, 28.8, 0, 0.71)
	A.rug(m, -14.72, 29.04, 6.7, 4.68)
	A.sofa(m, -14.45, 27.68, 0, 4.16, 1.42, 4, P.TealVelvet)
	A.books(m, -14.48, 29.19, 0, 2.19, 0.97)
	A.chair(m, -16.9, 29.67, -117, 1.35, 1.29, P.CognacLeather)
	A.chair(m, -12.71, 29.98, 125, 1.39, 1.31, P.CognacLeather)
	Art.books(m, -14.42, 31.17, 180, 3.19, 0.61, 1.03)
	F.planter(m, -17.66, 27.61, 0, 0.386, 1.51)
	A.panel(m, Plan.rooms.StudioA.u1 + Plan.typical / 2 + 0.014, 28.96, -90, library)
end

local function atlas(parent: Instance)
	local m = N.model(parent, "AtlasTable")
	A.rug(m, 13.97, 29.09, 7.37, 4.92)
	local t = A.at(m, 13.95, 29.2, 0)
	F.desk(m, 13.95, 29.2, 0, 4.48, 1.74, work, P.Walnut)
	for _, s in A.sides do
		for i = -1, 1 do
			A.chair(m, 13.95 + 1.48 * i, 29.2 + 1.57 * s, if s == 1 then 180 else 0, 1.03, 0.97, P.CognacLeather)
		end
		A.lamp(m, library, 13.95 + s * 1.86, 29.2, work, 0.48)
		A.edge(t, "OpenPage", 0.036, s * 0.517, 0, 1, 1.02, work, work + 0.032, P.Ceramic, trim)
	end
	-- The open atlas carries clusters of islands across both pages.
	for i, p in
		{
			{ -0.66, 0.19, 0.47, 0.285, -29 },
			{ -0.47, -0.036, 0.265, 0.353, 28 },
			{ -0.274, -0.25, 0.21, 0.09, -14 },
			{ 0.424, -0.023, 0.47, 0.323, 16 },
			{ 0.681, 0.15, 0.326, 0.213, 25 },
			{ 0.646, -0.285, 0.128, 0.062, 18 },
		}
	do
		local x, y = t.point(p[1], p[2])
		Form.rounded(
			m,
			"Coast",
			x,
			y,
			p[3],
			p[4],
			work + 0.032,
			work + 0.036 + i * 0.001,
			p[5],
			math.min(p[3], p[4]) / 2,
			P.Celadon,
			trim
		)
	end
	N.cylinder(m, "Court", 8.26, 28.43, 0, 0.27, 1.05, P.Fin)
	N.cylinder(m, "Moss", 8.26, 28.43, 0.27, 0.32, 1.015, P.Lawn, trim)
	F.planter(m, 8.25, 29.1, 0, 0.76, 2.34)
	for _, s in A.sides do
		F.planter(m, 8.26 + 0.38 * s, 27.61, 0, 0.32, 1.17)
	end
end

local function raise(m: Model)
	-- Seat references are local. Move the complete installation from its
	-- own finished floor before carrying it through the building frame.
	local rise = CFrame.new(0, Upper.level / S, 0)
	for _, part in m:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = rise * part.CFrame
		end
	end
end

local function reading(parent: Instance)
	local m = N.model(parent, "UpperReadingRoom")
	local back = Upper.decks.library[4] - Upper.guard
	local v = back - 0.434
	Art.books(m, 0, back - 0.228, 180, 5.6, 0.442, 2.18)
	for _, s in A.sides do
		Art.books(m, 8.58 * s, 41.56, 90 * s, 2.33, 0.478, 2.18)
		for _, u in { 4.15, 6.64 } do
			A.chair(m, u * s, v, 180, 1.41, 0.805, if s == 1 then P.CognacLeather else P.OatmealLinen)
		end
		A.tea(A.drum(m, 5.396 * s, v, 0.349), 0, 0, A.low)
		A.lamp(m, library, 7.7 * s, v, 0, 1.314)
	end
	raise(m)
end

local STUDY = "SharedStudy"
local WORKTOP = "Worktop"
local board = A.board
local inlay = N.Kit.Detail.INLAY_W * S
local under = work - 2 * board - inlay
local depth = 1.74

-- Open to the reader below the apron. The inset brass lip retains the bag
-- while the deep shelf and its two sides stop short of the leg space.
local function bag(t: A.Frame)
	local x, width, reach = 0.413, 0.388, 0.465
	local low = under - 0.462
	local front = -reach / 2
	A.edge(t, "BagShelf", board, x, 0, width, reach, low, low + board, P.Walnut)
	t.panel("BagLip", x, front + inlay, width - 2 * board, inlay, low + board, low + board + inlay, P.Brass)
	t.panel("BagBack", x, -front - board / 2, width, board, low + board, under, P.Oak)
	for _, hand in A.sides do
		A.face(
			t,
			"BagSide",
			board,
			x + hand * (width - board) / 2,
			-board / 2,
			board,
			reach - board,
			low + board,
			under,
			P.Walnut
		)
	end
end

-- Remove the full socket mortise from the shared top. The outlet and
-- contacts sit on the lower brass carrier, below the writing surface.
local function power(t: A.Frame): BasePart
	local x, y, w, d = -0.482, 0.284, 0.236, 0.124
	local base = work - board
	local cut = t.panel("Mortise", x, y, w, d, base - inlay, work + inlay, P.Fin)
	local u, v = t.point(x, y)
	Form.rim(t.model, "PowerRim", u, v, w, d, base, work, t.yaw, 0, inlay, P.Brass)
	t.panel("Outlet", x, y, w - 2 * inlay, d - 2 * inlay, base, base + inlay, P.Fin, trim)
	for _, hand in A.sides do
		local at = x + hand * 0.052
		t.round("Socket", at, y, base + inlay, base + 0.025, 0.032, P.Hood)
		for _, pin in A.sides do
			t.round("Contact", at + pin * 0.013, y, base + 0.025, base + 0.029, 0.005, P.Fin)
		end
	end
	return cut
end

local function place(parent: Instance, index: number, x: number, side: number): BasePart
	local v, yaw = Upper.desk.v, if side > 0 then 180 else 0
	local m = N.model(parent, "Place" .. index)
	local t = A.at(m, x, v + side * depth / 4, yaw)
	local cover = if index % 2 == 1 then P.TealVelvet else P.CognacLeather
	A.chair(m, x, v + side * Upper.desk.row, yaw, 1.03, 0.93, cover)
	bag(t)
	local circuit = STUDY .. index
	local u, z = t.point(-0.52, 0.012)
	A.lamp(m, circuit, u, z, work, 0.394)
	A.edge(t, "Controls", 0.04, -0.52, -0.264, 0.248, 0.126, work, work + inlay, P.Fin, trim)
	local function button(offset: number, stock: N.Finish): BasePart
		return t.round("Switch", -0.52 + offset, -0.264, work + inlay, work + 2 * inlay, 0.044, stock)
	end
	R.control(button(-0.054, P.Brass), R.Control.Scene, circuit)
	R.control(button(0.054, P.Oak), R.Control.Brightness, circuit)
	local pad = work + 0.008
	A.edge(t, "Blotter", 0.036, 0, -0.05, 0.748, 0.646, work, pad, P.CharcoalWool, trim)
	A.edge(t, "Folio", 0.011, -0.043, -0.034, 0.434, 0.512, pad, pad + 0.006, P.Ceramic, trim)
	local a, b = t.point(0.287, -0.174)
	local c, e = t.point(0.287, 0.083)
	N.tube(m, "Pen", a, b, pad + 0.012, c, e, pad + 0.012, 0.012, P.Lacquer, trim)
	local f, g = t.point(0.287, 0.15)
	N.tube(m, "NibCap", c, e, pad + 0.012, f, g, pad + 0.012, 0.012, P.Brass, trim)
	u, z = t.point(0.557, 0.004)
	D.book(m, u, z, yaw, work, cover)
	return power(t)
end

local function study(parent: Instance): Model
	local m, flush = N.Kit.chunk(STUDY)
	local v = Upper.desk.v
	local deskModel = F.desk(m, 0, v, 0, 4.56, depth, work, P.Walnut)
	local top = deskModel:FindFirstChild(WORKTOP)
	assert(top and top:IsA("BasePart"), "missing study worktop")
	local cuts: { BasePart } = {}
	for i, x in { -1.46, 0, 1.46, -0.91, 0.91 } do
		table.insert(cuts, place(m, i, x, if i <= 3 then -1 else 1))
	end
	Form.combine(deskModel, top.Name, { top }, cuts, P.Walnut)
	local reference = N.model(m, "ReferenceShelf")
	local side = Upper.study[3] - Upper.guard - 0.243
	Art.books(reference, side, v, 90, 3.26, 0.46, 2.08)
	local ledge = 1.06
	Art.books(reference, -side, v, -90, 3.26, 0.46, ledge)
	Art.jar(reference, -side, v, ledge, 0.192, P.Celadon)
	for _, hand in A.sides do
		local at = v + hand * 0.893
		local h = D.book(reference, -side, at, 90, ledge, P.OatmealLinen)
		D.book(reference, -side, at, 90 + hand * 7, h, P.Lacquer)
	end
	raise(m)
	return flush(parent)
end

local function build(parent: Instance)
	local m = N.model(parent, library)
	stacks(m)
	arc(m)
	windows(m)
	westBays(m)
	atlas(m)
	reading(m)
	study(m)
	ink(parent)
	drawing(parent)
end
return table.freeze({ build = build, study = study, studyName = STUDY, paperBays = paperBays })
