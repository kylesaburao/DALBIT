--!strict
-- Furnishing 03 sheet 08 and section B. Ground stacks face two reading
-- bays flanking the six-metre opening. The gallery looks into the void.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local D = require("./ResidenceSocialDecor")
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
	t.panel("Screen", 0, 0, w, 0.12, 0, 2.12, P.Oak)
	local count = math.floor(w / 0.156)
	for _, s in A.sides do
		t.panel("Hanji", 0, 0.066 * s, w - 0.088, 0.012, 0.16, 2.02, P.Fabric, trim)
		for i = 0, count do
			local x = (w - 0.06) * (i / count - 0.5)
			t.panel("Slat", x, 0.091 * s, 0.03, 0.038, 0.13, 2.06, P.Walnut, trim)
		end
	end
end

local function desk(parent: Instance, u: number, v: number, w: number, d: number, room: string)
	local m = F.desk(parent, u, v, 0, w, d, work, P.Walnut)
	local t = A.at(m, u, v, 0)
	A.lamp(m, room, u - w / 2 + 0.37, v, work, 0.51)
	D.book(m, u - w / 2 + 0.93, v, 6, work, P.OatmealLinen)
	t.panel("Paper", 0, 0, 1.38, 0.96, work, work + 0.008, P.Ceramic, trim)
	local x, y = u - 0.54, v - 0.259
	for i = 1, 9 do
		local a, b = u - 0.54 + i * 0.12, v + 0.216 * math.sin(i * 1.31) + 0.063 * math.sin(i * 5)
		N.tube(
			m,
			"InkStroke",
			x,
			y,
			work + 0.014,
			a,
			b,
			work + 0.014,
			0.006,
			if i % 2 == 0 then P.Lacquer else P.Fin,
			trim
		)
		x, y = a, b
	end
	t.round("BrushPot", w / 2 - 0.42, 0.166, work, work + 0.214, 0.078, P.Celadon)
	for i = -1, 1 do
		t.round("Brush", w / 2 - 0.42 + i * 0.034, 0.166, work + 0.214, work + 0.36 + 0.054 * i, 0.011, P.Walnut)
	end
	t.round("Inkstone", w / 2 - 0.43, -0.192, work, work + 0.042, 0.134, P.BlackStone)
end

local function ink(parent: Instance)
	local m = N.model(parent, Room.StudioA)
	local r = Plan.rooms.StudioA
	local shift = r.u0 + 18.5
	local floorShift = r.v0 - 15
	screen(m, shift - 5.5, floorShift + 17.19, 3.62)
	Art.books(m, shift - 5.5, floorShift + 19.54, 0, 3.61, 0.61, 1.68)
	A.rug(m, shift - 12.07, floorShift + 18.22, 6.4, 3.16)
	desk(m, shift - 12.05, floorShift + 18.99, 4.8, 1.27, Room.StudioA)
	A.chair(m, shift - 12.14, floorShift + 17.65, 0, 1.36, 1.16, P.CognacLeather)
	A.chair(m, shift - 10.28, floorShift + 17.7, 0, 1.09, 0.97, P.OatmealLinen)
	C.case(m, shift - 17.96, floorShift + 17.54, -90, 4.25, 0.72, 1.38, C.Stock.Paper)
	C.case(m, shift - 16.23, floorShift + 19.45, 180, 2.36, 0.78, 0.88, C.Stock.Paper)
	local t = A.at(N.model(m, "Archive"), shift - 8.39, floorShift + 19.54, 180)
	local board = A.board
	t.panel("Back", 0, -0.305 - board / 2, 1.94, board, 0, 0.908, P.Walnut)
	t.panel("Base", 0, -0.005, 1.94, 0.6, 0, 0.04, P.Oak)
	t.panel("Cap", 0, -0.005, 1.94, 0.6, 0.873, 0.908, P.Oak)
	for _, s in A.sides do
		t.panel("Side", s * (1.94 - board) / 2, -0.005, board, 0.6, 0.04, 0.873, P.Walnut)
	end
	for i = 0, 3 do
		local bottom = 0.047 + i * 0.211
		t.panel("Shelf", 0, -0.005, 1.94 - 2 * board, 0.6, bottom - 0.007, bottom, P.Oak)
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
	A.sofa(m, 23.33, 39.66, 0, 4.77, 1.6, 4, P.TealVelvet)
	A.books(m, 23.19, 41.5, 0, 2.48, 1.09)
	A.chair(m, 26.79, 41.34, 109, 1.61, 1.62, P.OatmealLinen)
	C.case(m, 28.1, 43.79, 180, 3.23, 0.76, 1.34, C.Stock.Paper)
	Art.books(m, 29.4, 41.36, 90, 3.74, 0.61, 2.34)
	A.tea(A.drum(m, 26.47, 39.81, 0.412), 0, 0, A.low)
	A.lamp(m, Room.StudioB, 20.29, 40.04, 0, 1.46)
	F.planter(m, 20.02, 42.68, 0, 0.58, 2.19)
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
	t.panel("Walnut", 0, -0.392, 2.77, 0.096, 0, 2.78, P.Walnut)
	t.panel("Stand", 0, 0.048, 2.77, 0.784, 0, 0.73, P.Walnut)
	t.panel("Inlay", 0, 0.048, 2.77, 0.784, 0.73, 0.763, P.Brass)
	t.panel("Header", 0, 0.048, 2.77, 0.784, 2.66, 2.78, P.Walnut)
	for i = -10, 10 do
		t.panel("Flute", i * 0.128, -0.304, 0.046, 0.08, 0.763, 2.66, P.Oak, trim)
	end
	Art.jar(m, 0, 43.775, 0.763, 0.416, P.Ceramic)
	for _, s in A.sides do
		A.lamp(m, library, s * 1.04, 43.79, 0.763, 0.69)
	end
	local lens = t.panel("NicheLight", 0, 0.19, 1.73, 0.13, 2.637, 2.66, P.Glow, trim)
	R.light(N.Kit.light(lens, "CaseGlow"), library)
	R.glow(lens, library)
end

local function arc(parent: Instance)
	local m = N.model(parent, "CurvedStacks")
	for _, pier in N.Plan.Piers do
		if pier.name == "C4" or pier.name == "B4" then
			local right = pier.u > 0
			local radius = pier.r + N.Kit.Plan.CLEAR_COLUMN * S + 0.493
			local delta = 10
			local width = 2 * (radius - 0.29) * math.tan(math.rad(delta / 2)) - 0.014
			for i = -5, 5 do
				local angle = i * delta + (if right then 180 else 0)
				local u, v = F.offset(pier.u, pier.v, angle, radius, 0)
				if right then
					Art.books(m, u, v, angle - 90, width, 0.58, 1.026)
				else
					N.boxAt(m, "ArcInlay", u, v, D.rugTop / 2, width, 0.234, D.rugTop, angle + 90, P.Brass, trim)
				end
				if math.abs(i) == 5 then
					A.lamp(m, library, u, v, if right then 1.026 else D.rugTop, 0.32)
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
		t.panel("OpenPage", s * 0.517, 0, 1, 1.02, work, work + 0.032, P.Ceramic, trim)
	end
	for i = -3, 3 do
		local x, y = t.point(i * 0.256, math.sin(i) * 0.22)
		N.boxAt(m, "Coast", x, y, work + 0.039, 0.213, 0.224, 0.014, i * 23, P.Celadon, trim)
	end
	N.cylinder(m, "Court", 8.26, 28.43, 0, 0.27, 1.05, P.Fin)
	N.cylinder(m, "Moss", 8.26, 28.43, 0.27, 0.32, 1.015, P.Lawn, trim)
	F.planter(m, 8.25, 29.1, 0, 0.76, 2.34)
	for _, s in A.sides do
		F.planter(m, 8.26 + 0.38 * s, 27.61, 0, 0.32, 1.17)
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
	-- Build static reading pieces from their own finish plane. Their seat
	-- references are local, and all geometry moves before the root is placed.
	local rise = CFrame.new(0, Upper.level / S, 0)
	for _, part in m:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = rise * part.CFrame
		end
	end
end

local function build(parent: Instance)
	local m = N.model(parent, library)
	stacks(m)
	arc(m)
	windows(m)
	westBays(m)
	atlas(m)
	reading(m)
	ink(parent)
	drawing(parent)
end
return table.freeze({ build = build })
