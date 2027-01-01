--!strict
-- Furnishing 03 sheets 04 and 05. The salon leaves the ring on the
-- open side of D2. All twelve supper places share one diagonal datum.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture").fitted
local D = require("./ResidenceSocialDecor").fitted
local Form = require("./Residence93Form")
local Cut = require("./Residence93FinishesCut")
local floor = require("./ResidenceFloorsPlan").top
local R = require("./Residence93")
local Plan = require("./Residence93Plan")
local C = require("./Residence93EastCabinets")
local A = require("./Residence93EastDetails")
local Art = require("./Residence93EastCollection")
local P, Room = N.P, R.Room
local stock, trim = C.Stock, A.trim
local dinner = table.freeze({ u = 51, v = -33.4, yaw = 45, w = 6.6, d = 1.96 })
local h = A.dining
local function breakfast(parent: Instance)
	local m = N.model(parent, "Breakfast")
	local u, v = 51.84, 14.56
	local t = A.at(m, u, v, 90)
	A.rug(m, u, v, 4.2, 4.67)
	t.round("Foot", 0, 0, 0, 0.06, 0.64, P.Fin)
	t.round("Tulip", 0, 0, 0.06, h - 0.08, 0.29, P.Walnut)
	A.rounded(t, 2.94, 1.88, h - 0.08, h, 0.92, P.Oak)
	for _, s in A.sides do
		A.chair(m, u, v + 1.94 * s, if s == 1 then 180 else 0, 1.08, 0.89, P.TealVelvet)
		A.plate(t, 1.045 * s, 0, h, 0.21, 0.022, P.Ceramic)
		C.glass(t, 1.045 * s, 0.32 * s, h)
		A.edge(t, "Napkin", 0.032, 1.045 * s, -0.31 * s, 0.336, 0.126, h, h + 0.018, P.OatmealLinen, trim)
		for _, j in A.sides do
			local yaw = s * (90 + 13 * j)
			A.chair(m, u + s * 1.495, v + j * 0.62, yaw, 0.98, 0.92, P.TealVelvet)
			A.plate(t, j * 0.55, s * 0.521, h, 0.21, 0.022, P.Ceramic)
			A.edge(t, "Napkin", 0.032, j * 0.831, s * 0.51, 0.113, 0.324, h, h + 0.018, P.OatmealLinen, trim)
			C.glass(t, j * 0.33, s * 0.755, h)
		end
	end
	Form.bowl(m, "FruitBowl", u, v, 0.53, 0.53, h, h + 0.123, t.yaw, 0.265, 0.021, P.Celadon)
	for i = 0, 4 do
		local angle = math.rad(i * 72)
		local fruit = t.round(
			"Pear",
			math.sin(angle) * 0.14,
			math.cos(angle) * 0.14,
			h + 0.021,
			h + 0.179,
			0.079,
			if i == 1 then P.Oak else P.Greens
		)
		fruit.Shape = Enum.PartType.Ball
		t.round("PearStem", math.sin(angle) * 0.14, math.cos(angle) * 0.14, h + 0.172, h + 0.208, 0.007, P.Walnut)
	end
end

local function living(parent: Instance)
	local m = N.model(parent, Room.Everyday)
	breakfast(m)
	C.case(m, 51.07, 20.85, 180, 2.96, 0.91, 0.92, stock.Tea)
	local t = A.at(m, 50.69, 20.87, 180)
	A.edge(t, "Espresso", 0.062, 0, -0.16, 1.37, 0.33, 0.92, 1.45, P.Lacquer)
	A.edge(t, "Crown", 0.067, 0, 0.08, 1.37, 0.65, 1.45, 1.52, P.Stainless)
	for i = -1, 1 do
		t.round("Portafilter", 0.41 * i, 0.146, 1.36, 1.45, 0.086, P.Brass)
		t.round("GroupHead", 0.41 * i, 0.146, 1.327, 1.36, 0.041, P.Fin)
		local a, b = t.point(0.41 * i, 0.218)
		local c, e = t.point(0.41 * i, 0.366)
		N.tube(m, "Grip", a, b, 1.394, c, e, 1.394, 0.018, P.Walnut, trim)
		A.face(t, "Pressure", 0.045, 0.41 * i, 0.016, 0.09, 0.021, 1.183, 1.273, P.SmokedBronze, trim)
		A.plate(t, 0.41 * i, 0.161, 0.92, 0.133, 0.016, P.Stainless)
		local cup = A.cup(t, 0.41 * i, 0.161, 0.928, 0.093, 0.131, P.Ceramic)
		if i == 0 then
			R.device(cup, cup, R.Device.Glass, Room.Everyday)
		end
	end
	A.panel(m, 48.71, Plan.rooms.Sitting.v0 - Plan.typical / 2 - 0.014, 180, Room.Everyday)
	A.lamp(m, Room.Everyday, 52.19, 20.85, 0.92, 0.55)
	F.planter(m, 49.83, 19.57, 0, 0.41, 1.72)
	A.rug(m, 57.53, 16.19, 4.31, 8.16)
	A.sofa(m, 56.43, 16.13, -90, 4.46, 1.43, 4, P.TealVelvet)
	A.sofa(m, 58.02, 12.91, 0, 2.75, 1.36, 2, P.OatmealLinen)
	A.chair(m, 58.61, 18.89, 140, 1.56, 1.46, P.CognacLeather)
	A.books(m, 58.08, 16.29, 90, 2.33, 1.21)
	A.tea(A.drum(m, 58.65, 14.35, 0.456), 0, 0, A.low)
	A.lamp(m, Room.Everyday, 56.54, 19.04, A.low, 0.47)
	A.drum(m, 56.54, 19.04, 0.448)
	F.planter(m, 55.95, 12.76, 0, 0.34, 1.15)
	F.planter(m, 59.09, 20.53, 0, 0.41, 1.62)
end

-- Cut both pentagons from the same grain frame, parallel with the SE
-- gallery. Plane the four square sides, then use the actual inset to
-- hollow out the border. Working thick at the origin avoids wafer cuts.
local function salonRug(parent: Instance)
	local m = N.model(parent, "BoundRug")
	local a, b = Plan.ring[6], Plan.ring[7]
	local gradient = (a[2] - b[2]) / (a[1] - b[1])
	local yaw = math.deg(math.atan(gradient))
	local edge = b[2] + Plan.ringWidth / 2 * math.sqrt(1 + gradient ^ 2)
	local west, east, south, north = 41.5, 44, -19, -17.75
	local left, top, binding = 38, -16.27, 0.125
	local outline: Cut.Path = {
		{ west, south },
		{ b[1] + (south - edge) / gradient, south },
		{ east, edge + (east - b[1]) * gradient },
		{ east, north },
		{ west, north },
	}
	local M = N.MetresPerStud
	local centreU, centreV = (west + east) / 2, (south + north) / 2
	local span = 2 * (east - west)
	local function blank(u: number, v: number, w: number, d: number, angle: number, gauge: number): BasePart
		local piece = Instance.new("Part")
		piece.Anchored = true
		piece.Size = Vector3.new(w, gauge, d) / M
		piece.CFrame = CFrame.new((u - centreU) / M, 0, (centreV - v) / M) * CFrame.Angles(0, math.rad(angle), 0)
		return piece
	end
	local function cut(path: Cut.Path, name: string, cloth: N.Finish, centre: BasePart?): BasePart
		local p = Cut.bounds(Cut.turn(path, -yaw, 0, 0))
		local u, v = F.offset(0, 0, yaw, (p.u0 + p.u1) / 2, (p.v0 + p.v1) / 2)
		local bolt = blank(u, v, p.u1 - p.u0, p.v1 - p.v0, yaw, 1)
		local rect = Cut.bounds(path)
		local trimSides = {
			blank(rect.u0 - span / 2, centreV, span, span, 0, 3),
			blank(rect.u1 + span / 2, centreV, span, span, 0, 3),
			blank(centreU, rect.v0 - span / 2, span, span, 0, 3),
			blank(centreU, rect.v1 + span / 2, span, span, 0, 3),
		}
		if centre then
			local die = centre:Clone()
			die.Size = Vector3.new(centre.Size.X, 3 / M, centre.Size.Z)
			table.insert(trimSides, die)
		end
		return Form.combine(m, name, { bolt }, trimSides, cloth, trim)
	end
	-- Keep rectangular courses on their grain. Only the clipped corner
	-- needs a sloping blank. Its oriented envelope also clears pier D2.
	local function course(x: number, y: number, right: number, high: number, shade: N.Finish)
		F.surface(m, (x + right) / 2, (y + high) / 2, 0, right - x, high - y, floor, D.rugTop, shade)
	end
	course(left, south, west, south + binding, P.CharcoalWool)
	course(left, south + binding, left + binding, top - binding, P.CharcoalWool)
	course(left, top - binding, east, top, P.CharcoalWool)
	course(east - binding, north, east, top - binding, P.CharcoalWool)
	course(left + binding, south + binding, west, north, P.OatmealLinen)
	course(left + binding, north, east - binding, top - binding, P.OatmealLinen)
	local inner = Cut.offset(outline, binding)
	inner[1][1], inner[5][1] = west, west
	inner[4][2], inner[5][2] = north, north
	local insert = cut(inner, "WovenField", P.OatmealLinen, nil)
	local border = cut(outline, "MitredBinding", P.CharcoalWool, insert)
	local origin = N.cf(centreU, centreV, (floor + D.rugTop) / 2)
	for _, fabric in { insert, border } do
		fabric.Size = Vector3.new(fabric.Size.X, (D.rugTop - floor) / M, fabric.Size.Z)
		fabric.CFrame = origin * fabric.CFrame
	end
end

local function salon(parent: Instance)
	local m = N.model(parent, Room.Salon)
	A.rug(m, 54.6, -18.12, 9.5, 10.15)
	A.sofa(m, 51.1, -18.72, -90, 5.35, 1.49, 5, P.TealVelvet)
	A.sofa(m, 55.45, -14.17, 180, 4.62, 1.49, 4, P.OatmealLinen)
	A.sofa(m, 54.1, -22.43, 0, 3.4, 1.3, 3, P.CognacLeather)
	A.chair(m, 57.87, -20.8, 50, 1.7, 1.64, P.TealVelvet)
	A.chair(m, 58.02, -17.37, 102, 1.7, 1.64, P.CharcoalWool)
	A.books(m, 54.45, -18.35, 90, 3.66, 1.6)
	A.tea(A.drum(m, 55.73, -20.85, 0.69), 0, 0, A.low)
	A.lamp(m, Room.Salon, 58.56, -18.88, 0, 1.27)
	A.lamp(m, Room.Salon, 51.35, -22.11, 0, 1.21)
	F.planter(m, 58.89, -13.55, 0, 0.47, 2.16)
	F.planter(m, 51.32, -13.91, 0, 0.41, 1.25)
	C.case(m, 55.34, -24.85, 0, 5.33, 0.75, 0.94, stock.Glass)
	A.lamp(m, Room.Salon, 57.6, -24.85, 0.94, 0.51)
	A.panel(m, 58.7, Plan.rooms.Salon.v0 + Plan.typical / 2 + 0.014, 0, Room.Salon)
	Art.hang(m, Room.Salon, "Pendulum", 55.34, Plan.rooms.Salon.v0 + Plan.typical / 2, 0, 2.19)
	local s = N.model(m, "QuieterEdge")
	salonRug(s)
	A.sofa(s, 41, -17.05, 180, 3.95, 1.21, 3, P.CognacLeather)
	A.books(s, 41, -18.44, 0, 2.15, 0.7)
	F.planter(s, 38.27, -17.2, 0, 0.37, 1.69)
	F.planter(s, 35.29, -18.92, 0, 0.45, 1.99)
end

local function setting(parent: Instance, x: number, y: number, yaw: number, head: boolean)
	local u, v = F.offset(dinner.u, dinner.v, dinner.yaw, x, y)
	local angle = dinner.yaw + yaw
	local t = A.at(N.model(parent, "Cover"), u, v, angle)
	local a, b = t.point(0, if head then -0.55 else -0.57)
	A.chair(
		t.model,
		a,
		b,
		angle,
		if head then 1 else 0.88,
		if head then 0.95 else 0.9,
		if head then P.CognacLeather else P.TealVelvet
	)
	A.edge(t, "Placemat", 0.047, 0, 0.355, 0.81, 0.59, h, h + 0.009, P.OatmealLinen, trim)
	A.plate(t, 0, 0.32, h + 0.009, 0.221, 0.014, P.Brass)
	A.plate(t, 0, 0.32, h + 0.016, 0.208, 0.024, P.Ceramic)
	A.plate(t, 0, 0.32, h + 0.028, 0.124, 0.055, P.Celadon)
	A.edge(t, "Napkin", 0.033, -0.304, 0.32, 0.122, 0.41, h + 0.009, h + 0.03, P.CharcoalWool, trim)
	A.edge(t, "Band", 0.015, -0.304, 0.32, 0.133, 0.058, h + 0.03, h + 0.042, P.Brass, trim)
	A.edge(t, "Rest", 0.025, 0.285, 0.32, 0.124, 0.052, h + 0.009, h + 0.033, P.Fin, trim)
	for i = 1, 2 do
		local stick = 0.236 + i * 0.033
		local p, q = t.point(stick, 0.15)
		local c, e = t.point(stick, 0.49)
		N.tube(t.model, "Chopstick", p, q, h + 0.0395, c, e, h + 0.0395, 0.0065, P.Stainless, trim)
		c, e = t.point(stick, 0.196)
		N.tube(t.model, "LacquerGrip", p, q, h + 0.0395, c, e, h + 0.0395, 0.0075, P.Fin, trim)
	end
	C.glass(t, 0.311, 0.559, h + 0.009)
end

local function lantern(t: A.Frame, x: number)
	local m = N.model(t.model, "PendantLantern")
	local u, v = t.point(x, 0)
	local z = 2.32
	local top = Plan.rooms.Dining.ceiling
	N.cylinder(m, "Suspension", u, v, top - 0.07, top, 0.15, P.Walnut, trim)
	N.cylinder(m, "Drop", u, v, z + 0.74, top - 0.07, 0.018, P.Brass, trim)
	N.cylinder(m, "Crown", u, v, z + 0.68, z + 0.74, 0.372, P.Fin, trim)
	local paper =
		Form.rim(m, "Shade", u, v, 0.814, 0.814, z + 0.034, z + 0.68, t.yaw, 0.407, 0.013, N.Kit.Finish.Screen)
	for i = 0, 11 do
		local a, b = F.offset(u, v, i * 30, 0.407, 0)
		N.cylinder(m, "Rib", a, b, z + 0.034, z + 0.68, 0.012, P.Oak, trim)
	end
	Form.rim(m, "Rim", u, v, 0.84, 0.84, z, z + 0.034, t.yaw, 0.42, 0.045, P.Brass)
	N.cylinder(m, "Pool", u, v, z - 0.017, z, 0.375, P.Glow, trim)
	R.light(N.Kit.light(paper, "Chandelier"), Room.Dining)
end

local function tableForTwelve(parent: Instance)
	local m = N.model(parent, "SupperForTwelve")
	local t = A.at(m, dinner.u, dinner.v, dinner.yaw)
	D.rug(m, dinner.u, dinner.v, dinner.yaw, 8.86, 4.78, P.OatmealLinen, P.TealVelvet)
	for _, s in A.sides do
		A.edge(t, "Foot", 0.225, s * 1.88, 0, 0.78, 1.31, 0, 0.045, P.Fin)
		A.edge(t, "Pedestal", 0.198, s * 1.88, 0, 0.48, 0.97, 0.045, h - 0.15, P.Walnut)
		lantern(t, s * 1.72)
		for i = -2, 2 do
			setting(m, i * 1.08, s * dinner.d / 2, if s == 1 then 180 else 0, false)
		end
		setting(m, s * dinner.w / 2, 0, 90 * s, true)
	end
	A.edge(t, "Apron", 0.321, 0, 0, 5.94, 1.29, h - 0.15, h - 0.115, P.Oak)
	A.rounded(t, 6.27, 1.66, h - 0.115, h - 0.073, 0.48, P.Brass)
	A.rounded(t, dinner.w, dinner.d, h - 0.073, h, 0.59, P.Walnut)
	A.edge(t, "Runner", 0.152, 0, 0, 5.3, 0.44, h, h + 0.009, P.OatmealLinen, trim)
	Art.jar(m, dinner.u, dinner.v, h + 0.009, 0.163, P.Celadon)
end

local function dinnerService(parent: Instance)
	local m = N.model(parent, Room.Dining)
	tableForTwelve(m)
	C.case(m, 40.25, -26.18, 180, 5.6, 0.86, 0.94, stock.China)
	for _, x in { 38.04, 42.46 } do
		A.lamp(m, Room.Dining, x, -26.18, 0.94, 0.57)
	end
	A.panel(m, Plan.rooms.Dining.u0 + Plan.typical / 2 + 0.014, -27.57, -90, Room.Dining)
	Art.hang(m, Room.Dining, "Fulcrum", 40.25, Plan.rooms.Dining.v1 - Plan.typical / 2, 180, 2.32)
	F.desk(m, 41.1, -29, 0, 3.8, 1.42, 0.93, P.Stone)
	A.tea(A.at(m, 41.1, -29, 0), 0.75, 0, 0.93)
	D.book(m, 40.43, -29, 5, 0.93, P.Walnut)
	F.planter(m, 44.07, -28.16, 0, 0.51, 2.05)
	C.case(m, 37.62, -41.48, -90, 4.2, 0.78, 1.22, stock.Supply)
	A.rug(m, 43.25, -42.05, 7.4, 3.55)
	A.sofa(m, 43.3, -43.13, 0, 4.8, 1.08, 4, P.CognacLeather)
	A.books(m, 43.2, -41.52, 0, 2.5, 0.91)
	A.chair(m, 40.35, -41.8, -118, 1.15, 1.1, P.TealVelvet)
	A.chair(m, 46.24, -41.8, 132, 1.15, 1.1, P.TealVelvet)
	F.planter(m, 38.83, -43.26, 0, 0.39, 1.59)
	F.planter(m, 47.89, -43.32, 0, 0.41, 2.24)
	A.lamp(m, Room.Dining, 46.48, -43.03, 0, 1.38)
	C.case(m, 55.78, -26.18, 180, 5.53, 0.83, 0.95, stock.Tea)
	A.lamp(m, Room.Dining, 57.88, -26.18, 0.95, 0.48)
	A.rug(m, 57.59, -29.62, 3.98, 4.28)
	A.chair(m, 56.34, -28.4, -135, 1.42, 1.35, P.TealVelvet)
	A.chair(m, 58.58, -30.4, 45, 1.42, 1.35, P.TealVelvet)
	A.tea(A.drum(m, 57.48, -29.39, 0.44), 0, 0, A.low)
	F.planter(m, 58.96, -28.26, 0, 0.38, 1.46)
end

local function build(parent: Instance)
	living(parent)
	salon(parent)
	dinnerService(parent)
end
return table.freeze({ build = build })
