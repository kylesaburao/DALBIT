--!strict
-- Wall study 04, fitted corners around the four permanent portals. Keep
-- the receiving enclosure with the architectural shell. The coats, linen,
-- west reading room, laundry, service link and tasting group face the walk.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
local Bath = require("./Residence93Bath")
local R = require("./Residence93")
local Plan = require("./Residence93Plan")
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local Art = require("./Residence93EastCollection")
local P, S, Room = N.P, C.Stock, R.Room
local rooms, half = Plan.rooms, Plan.typical / 2
local D = A.trim

local function powder(parent: Instance)
	local entry, daily = rooms.ArrivalWC, rooms.DailyWC
	local west = N.model(parent, Room.WC1)
	Bath.vanity(west, Room.WC1, entry.u0 + 0.33, 5.93, -90, 2.9)
	Bath.wc(west, Room.WC1, entry.u0 + 0.47, 8.61, -90)
	A.panel(west, -30.68, entry.v0 + half + 0.014, 0, Room.WC1)
	local east = N.model(parent, Room.WC2)
	Bath.vanity(east, Room.WC2, daily.u0 + half + 0.33, 16.5, -90, 2.42)
	Bath.wc(east, Room.WC2, daily.u0 + half + 0.47, 18.95, -90)
	A.panel(east, daily.u1 - half - 0.014, 14.97, 90, Room.WC2)
	C.case(east, 29.5, 14.48, 0, 6.68, 0.63, 0.88, S.Towels)
	C.case(east, 29.44, 19.62, 180, 2.7, 0.48, 0.88, S.Supply)
	F.planter(east, 27.9, 17.3, 0, 0.29, 1.3)
end

local function west(parent: Instance)
	local m = N.model(parent, "ArrivalReading")
	C.wardrobe(m, Room.Arrival, -25.45, 6.46, 180, 2.78, 0.88, 2.84)
	C.case(m, -25.45, 7.54, 0, 2.78, 0.88, 2.84, S.Towels)
	C.case(m, -29.85, 10.5, 0, 5.54, 0.79, 2.57, S.Towels)
	C.case(m, -31.52, 3.55, 180, 2.22, 0.65, 0.91, S.Supply)
	A.panel(m, -27.44, 3.886, 180, Room.Arrival, true)
	Art.books(m, -32.1, 15.76, -90, 6.68, 0.88, 2.26)
	Art.books(m, -22.12, 12.94, 45, 4.08, 0.74, 1.23)
	A.rug(m, -27.95, 15.47, 6.54, 6.39)
	A.sofa(m, -30.05, 15.55, -90, 4.42, 1.28, 4, P.TealVelvet)
	A.books(m, -28.24, 15.55, 90, 2.84, 1.13)
	for _, v in { 14.4, 16.7 } do
		A.chair(m, -26.35, v, 90, 1.45, 1.39, P.CognacLeather)
	end
	F.planter(m, -30.56, 18.13, 0, 0.36, 2.04)
	A.lamp(m, Room.Arrival, -30.4, 12.8, 0, 1.63)
	local s = N.model(parent, "LaundryLounge")
	A.rug(s, -27.47, -16.99, 9.1, 6.53)
	A.sofa(s, -27.5, -14.72, 180, 5.84, 1.39, 5, P.TealVelvet)
	A.books(s, -27.55, -16.61, 0, 3.39, 1.36)
	for _, u in { -29.03, -26.03 } do
		A.chair(s, u, -18.64, 0, 1.56, 1.47, P.CognacLeather)
	end
	F.planter(s, -31.24, -15.14, 0, 0.41, 1.85)
	Art.hang(s, Room.Arrival, "Mist", -27.5, rooms.Laundry.v0 - half, 180, 2.21)
end

local function laundry(parent: Instance)
	local m = N.model(parent, Room.Laundry)
	local l = rooms.Laundry
	local d = C.machine.d
	for i = 0, 3 do
		C.appliance(m, Room.Laundry, -31.19 + 1.36 * i, l.v1 - half - d / 2, 180, 0, i % 2 == 1)
	end
	for i = 0, 2 do
		C.case(m, -30.51 + 1.36 * i, -4.57, 180, 0.47, 0.8, C.machine.h, S.Supply)
	end
	C.case(m, -25.88, -4.57, 180, 1.36, 0.8, C.machine.h, S.Supply)
	C.case(m, -24.56, -7.18, 90, 5.48, 0.98, 2.44, S.Towels)
	-- Back parallel to the southwest chamfer, with its pull facing the bench.
	C.case(m, -22.91, -11.47, 135, 1.12, 0.5, 1.28, S.Supply)
	A.panel(m, l.u0 + half + 0.014, -7.74, -90, Room.Laundry)
	A.bench(m, -28.15, -12.43, 0, 8.65, 0.9, 8, P.OatmealLinen)
	local u, v = -28.22, -8.6
	local h = 0.925
	F.desk(m, u, v, 0, 3.53, 2.82, h, P.Oak)
	for i = 1, 4 do
		local z = h + (i - 1) * 0.081
		local cloth = if i == 2 then P.OatmealLinen else P.Ceramic
		Form.rounded(m, "FoldedLinen", u - 0.62, v + 0.26, 1.02, 1.16, z, z + 0.081, 5, 0.056, cloth, D)
		local x, y = F.offset(u - 0.62, v + 0.26, 5, 0, 0.574)
		A.face(A.at(m, x, y, 5), "LinenEdge", 0.008, 0, 0.009, 0.919, 0.006, z + 0.027, z + 0.048, P.OatmealLinen, D)
	end
	N.cylinder(m, "Soap", u + 0.77, v - 0.38, h, h + 0.24, 0.13, P.Celadon, D)
	N.cylinder(m, "Cap", u + 0.77, v - 0.38, h + 0.24, h + 0.28, 0.12, P.Fin, D)
	N.cylinder(m, "Stem", u + 0.77, v - 0.38, h + 0.28, h + 0.34, 0.018, P.Stainless, D)
	Form.rounded(m, "Pump", u + 0.7, v - 0.38, 0.231, 0.059, h + 0.34, h + 0.371, 0, 0.0295, P.Fin, D)
	Form.bowl(m, "Hamper", u + 0.64, v + 0.529, 0.92, 0.683, h, h + 0.44, -4, 0.103, 0.035, P.Oak)
	for i = -1, 1 do
		local x, y = F.offset(u + 0.64, v + 0.529, -4, i * 0.259, 0)
		local a, b = F.offset(x, y, -4, 0, -0.281)
		local c, e = F.offset(x, y, -4, 0, 0.281)
		for j = 1, 2 do
			local high = h + 0.163 + (j - 1) * 0.25
			N.tube(m, "RolledLinen", a, b, high, c, e, high, 0.125, if i == 0 then P.TealVelvet else P.Ceramic, D)
		end
	end
	Art.hang(m, Room.Laundry, "Orbit", u, l.v0 + half, 0, 2.02)
	C.case(m, -28.49, -3.55, 0, 8.5, 0.62, 0.93, S.China)
end

local function readingBench(parent: Instance, u: number)
	local v, w, d = 19.6, 3.89, 1.27
	local scale, detail = N.MetresPerStud, N.Kit.Detail
	local back = detail.SOFA_BACK_T * scale
	local t = A.at(N.model(parent, "ReadingBench"), u, v, 0)
	A.bench(t.model, u, v + back / 2, 0, w, d - back, 3, P.TealVelvet)
	local top = detail.LOUNGE_BACK_H * scale
	local bottom = (N.Kit.Plan.SEAT_Z - detail.CUSHION_T - detail.BOARD_T) * scale
	local board = A.board
	A.face(t, "Spine", 0.076, 0, (board - d) / 2, w, board, 0, top, P.Walnut)
	A.edge(t, "HeadRail", 0.07, 0, (board + back - d) / 2, w, back - board, top - board, top, P.Oak)
	for i = -1, 1 do
		A.face(
			t,
			"Bolster",
			0.104,
			i * w / 3,
			(board + back - d) / 2,
			w / 3 - detail.SEAM_W * scale,
			back - board,
			0,
			top - board,
			P.TealVelvet
		)
		A.face(
			t,
			"Welt",
			0.006,
			i * w / 3,
			back - d / 2 + 0.005,
			w / 3 - detail.SEAM_W * scale,
			0.01,
			top - 0.12,
			top - 0.107,
			P.OatmealLinen,
			D
		)
	end
	-- Span between the two existing stone feet, stopping each box at
	-- the rear cross member. The cap bears on the middle stile as well.
	local span = w - 3 * N.Kit.LiftHall.BENCH_PLINTH_W * scale
	local drawerDepth = 0.56
	local rear = d / 2 - drawerDepth
	t.panel("CrossMember", 0, rear - board / 2, span, board, 0, bottom, P.Walnut)
	t.panel("Divider", 0, (d - drawerDepth) / 2, board, drawerDepth, 0, bottom, P.Walnut)
	local bay = (span - board) / 2
	for _, s in A.sides do
		local x = s * (bay + board) / 2
		A.edge(t, "Runner", 0.023, x, (d - drawerDepth) / 2, bay, drawerDepth, 0, 0.026, P.Oak)
		C.drawer(t.model, u + x, v + (d - drawerDepth) / 2, 0, bay - 0.018, drawerDepth, 0.026, 0.123, S.Towels)
	end
end

local function north(parent: Instance)
	local m = N.model(parent, "NorthWalk")
	for _, sign in A.sides do
		Art.books(m, sign * 10.04, 18.47, 0, 11.02, 0.64, 0.88)
		for _, x in { 5.07, 10.04, 15.01 } do
			A.lamp(m, Room.Gallery, sign * x, 18.47, 0.88, 0.47)
		end
	end
	A.panel(m, 3.77, 18.014, 0, Room.Gallery, true)
	for _, x in { -12.86, -7.22 } do
		A.rug(m, x, 20.26, 5.2, 2.94)
		readingBench(m, x)
		A.books(m, x, 21.1, 0, 2.38, 0.77)
		F.planter(m, x + 2.29, 19.65, 0, 0.24, 0.9)
	end
	for _, x in { 6.05, 8.62, 11.42, 13.99 } do
		A.chair(m, x, 19.72, 0, 1.33, 1.25, P.CognacLeather)
		A.books(m, x, 21.14, 0, 1.34, 0.69)
	end
	for _, x in { 7.335, 12.705 } do
		A.drum(m, x, 19.72, 0.365)
		A.lamp(m, Room.Gallery, x, 19.72, A.low, 0.48)
	end
	F.planter(m, 15.15, 19.86, 0, 0.36, 1.86)
end

local wineWest = table.freeze({ u = 24.49, v = -7.02, yaw = -90, width = 5.65, depth = 0.86, height = 2.47 })

-- The corner behind the perpendicular wine bank uses a fixed pane beside its fixed light.
local function winePane(parent: Instance): BasePart
	local w = wineWest
	return C.cornerPane(A.at(parent, w.u, w.v, w.yaw), w.width, w.depth, w.height)
end

local function bottleRoom(parent: Instance)
	local m = N.model(parent, Room.Wine)
	local w = wineWest
	C.case(m, w.u, w.v, w.yaw, w.width, w.depth, w.height, S.Wine, true)
	C.case(m, 27.28, -4.49, 180, 4.63, 0.71, 2.47, S.Wine)
	C.case(m, 29.22, -7.58, 90, 4.43, 0.78, 2.47, S.Glass)
	local light = Form.rounded(m, "Display", 24.49, -7.015, 0.86, 5.63, 2.47, 2.49, 0, 0.088, P.Glow, D)
	R.light(N.Kit.light(light, "CaseGlow"), Room.Wine)
	R.glow(light, Room.Wine)
	A.panel(m, rooms.PantryLink.u0 - half - 0.014, -5.12, 90, Room.Wine)
	local t = N.model(parent, Room.Tasting)
	A.rug(t, 24.5, -16.98, 9.48, 5.9)
	for _, sign in A.sides do
		A.sofa(
			t,
			24.5 + 3.28 * sign,
			-16.8,
			90 * sign,
			4.89,
			1.39,
			4,
			if sign == 1 then P.TealVelvet else P.CognacLeather
		)
	end
	local tableTop = A.table(t, 24.5, -16.8, 0, 2.1, 3.67)
	C.bottle(tableTop, 0, 0, A.low, P.BrownGlass)
	for _, sign in A.sides do
		local glass = C.glass(tableTop, sign * 0.63, 0, A.low)
		R.device(glass, glass, R.Device.Glass, Room.Tasting)
	end
	A.lamp(t, Room.Tasting, 24.5, -15.77, A.low, 0.45)
	A.panel(t, rooms.PantryLink.u0 - half - 0.014, -12.2, 90, Room.Tasting)
end

-- A continuous dado backs the sofa, planting and the accessible china display.
local function ledge(parent: Instance): Model
	local m = N.model(parent, "CeramicLedge")
	local t = A.at(m, 32.72, -12.51, -90)
	local width, depth, top = 16.21, 0.75, 0.79
	A.edge(t, "Dado", 0.058, 0, 0, width, depth, 0, top - A.board, P.Walnut)
	A.edge(t, "Counter", 0.072, 0, 0, width, depth, top - A.board, top, P.Stone)
	return m
end

local function east(parent: Instance)
	local m = N.model(parent, Room.MorningBooth)
	A.rug(m, 23.04, 17.29, 5.55, 5.89)
	A.sofa(m, 23.03, 14.96, 0, 5.29, 1.44, 5, P.TealVelvet)
	A.books(m, 23.05, 17.14, 0, 3.61, 1.18)
	for _, x in { 21.85, 24.25 } do
		A.chair(m, x, 18.88, 180, 1.34, 1.27, P.OatmealLinen)
	end
	A.lamp(m, Room.MorningBooth, 20.86, 19.33, 0, 1.73)
	A.panel(m, rooms.DailyWC.u0 - half - 0.014, 17.2, 90, Room.MorningBooth)
	local link = N.model(parent, "CeramicWalk")
	for _, side in A.sides do
		local yaw = if side == 1 then 180 else 0
		C.case(link, 26.3, side * 3.55, yaw, 4.37, 0.63, 0.9, S.China)
		C.case(link, 35.2, side * 3.55, yaw, 3.45, 0.63, 0.9, S.China)
		Art.hang(link, Room.Gallery, if side == 1 then "Indigo" else "Counterweight", 26.3, side * 3.9, yaw, 2.25)
		A.lamp(link, Room.Gallery, 35.86, side * 3.55, 0.9, 0.48)
	end
	Art.hang(link, Room.Salon, "Tide", rooms.PantryLink.u1 + half, -11.75, -90, 2.24)
	A.sofa(link, 33.94, -11.75, -90, 5.68, 1.46, 5, P.TealVelvet)
	A.books(link, 35.83, -11.75, 90, 3.4, 1.24)
	for _, v in { -8.4, -15.07 } do
		A.lamp(link, Room.Salon, 33.94, v, 0, 1.54)
	end
	C.case(link, 33.78, -18.03, -90, 4.25, 1, 0.96, S.China)
	for i = 0, 5 do
		Art.jar(link, 33.78, -19.66 + 0.65 * i, 0.96, 0.15 + i % 3 * 0.041, if i % 2 == 0 then P.Celadon else P.Ceramic)
	end
	ledge(link)
	for _, x in { -18.51, 18.51 } do
		for _, v in { -17.61, 17.61 } do
			F.planter(link, x, v, 0, 0.47, 2.32)
		end
	end
end

local function build(parent: Instance)
	powder(parent)
	west(parent)
	laundry(parent)
	north(parent)
	bottleRoom(parent)
	east(parent)
end
return table.freeze({ build = build, ledge = ledge, winePane = winePane })
