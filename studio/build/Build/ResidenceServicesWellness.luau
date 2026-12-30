--!strict
-- R031 W01–06 in upper GUST metres. The frame carries the pool bed and
-- returns. The interior shell owns the separate dry path and all wet screens.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local F = require("./ResidenceFurniture")
local Bath = require("./ResidencePlumbing")
local Kit, P, L = N.Kit, N.P, N.Plan
local R = Rooms.byId
local HALF = Rooms.wall / 2
local LINE = Kit.Detail.BRASS_LINE_D * N.MetresPerStud
local PAD = Kit.Detail.CUSHION_T * N.MetresPerStud
local SEAT = Kit.Plan.SEAT_Z * N.MetresPerStud
local TRIM = table.freeze({ decor = true })
local SIT = table.freeze({ className = "Seat" })

-- The deck and dry rest bay share the same chaise. The ottoman and head
-- bolster leave just the sitting cushion active, facing down the chaise.
local function chaise(parent: Instance, u: number, v: number, front: number)
	local m = N.model(parent, "Chaise")
	local x = 0.6
	local h = SEAT + PAD / 2
	local yaw = if front > 0 then 0 else 180
	N.boxAt(m, "RecessedFoot", u, v, (h - PAD - LINE) / 2, 0.86, 1.96, h - PAD - LINE, 0, P.Fin)
	N.box(m, "Tray", u - x, v - 1.15, h - PAD - LINE, u + x, v + 1.15, h - PAD, P.Oak)
	N.boxAt(m, "ChaiseSeat", u, v - 0.33 * front, h - PAD / 2, 1.12, 0.76, PAD, yaw, P.OatmealLinen, SIT)
	N.boxAt(m, "FootPad", u, v + 0.59 * front, h - PAD / 2, 1.12, 1.04, PAD, 0, P.OatmealLinen)
	N.boxAt(m, "HeadRest", u, v - 0.93 * front, h + 0.11, 1.12, 0.36, 0.22 + 2 * PAD, 0, P.OatmealLinen)
	N.tube(
		m,
		"Bolster",
		u - 0.48,
		v - 0.80 * front,
		h + 0.39,
		u + 0.48,
		v - 0.80 * front,
		h + 0.39,
		0.13,
		P.CharcoalWool,
		TRIM
	)
end

local function poolAccess(parent: Instance, u: number)
	local m = N.model(parent, "PoolSteps")
	local v = L.Pool.v1
	local edge = v - 0.24
	local drop = L.PoolDepth / 5
	for _, x in { u - 0.34, u + 0.34 } do
		N.cylinder(m, "Handrail", x, edge, -4 * drop, 0.77, 0.032, P.Stainless)
		N.cylinder(m, "Stanchion", x, v + 0.35, 0, 0.77, 0.032, P.Stainless)
		N.tube(m, "Grip", x, edge, 0.77, x, v + 0.35, 0.77, 0.032, P.Stainless)
		N.cylinder(m, "Socket", x, v + 0.35, 0, 0.06, 0.065, P.Fin, TRIM)
	end
	for i = 1, 4 do
		local h = -i * drop
		N.box(m, "Tread", u - 0.32, edge - 0.09, h - LINE, u + 0.32, edge + 0.09, h, P.Stainless)
		N.box(m, "GripStrip", u - 0.29, edge - 0.056, h, u + 0.29, edge + 0.056, h + LINE / 2, P.Grate, TRIM)
	end
end

local function pool(parent: Instance)
	local p = L.Pool
	local u0, v0, u1, v1 = p.u0, p.v0, p.u1, p.v1
	local centre = (v0 + v1) / 2
	local bottom = -L.PoolDepth
	local m = N.model(parent, "LapPool")
	-- Water is a non-solid architectural volume inside the existing shell.
	-- A pale vitreous finish keeps the lane and turn marks visible.
	N.box(m, "Water", u0, v0, bottom, u1, v1, 0, P.Glass, { decor = true, Reflectance = P.Water.Reflectance })
	N.box(m, "Liner", u0, v0, bottom, u1, v1, bottom + LINE, P.Paving, TRIM)
	for _, side in { -1, 1 } do
		local v = if side < 0 then v0 else v1
		local u = if side < 0 then u0 else u1
		N.box(m, "LongTile", u0, v, bottom + LINE, u1, v - side * LINE, 0, P.Ceramic, TRIM)
		N.box(m, "EndTile", u, v0 + LINE, bottom + LINE, u - side * LINE, v1 - LINE, 0, P.Ceramic, TRIM)
		N.box(m, "EdgeDrain", u0, v, 0, u1, v + side * 0.15, LINE, P.Grate, TRIM)
		N.box(m, "EndCoping", u, v0 - 0.15, 0, u + side * 0.15, v1 + 0.15, LINE, P.BlackStone, TRIM)
		for i = 0, 9 do
			local middle = u0 + (i + 0.5) * (u1 - u0) / 10
			N.boxAt(
				m,
				"DrainCover",
				middle,
				v + side * 0.075,
				LINE * 1.25,
				(u1 - u0) / 10 - LINE,
				0.09,
				LINE / 2,
				0,
				P.Stainless,
				TRIM
			)
		end
		local mark = u - side * 1.5
		N.box(
			m,
			"TurnMark",
			mark,
			centre - 0.54,
			bottom + LINE,
			mark + side * 0.2,
			centre + 0.54,
			bottom + 2 * LINE,
			P.BlackStone,
			TRIM
		)
		poolAccess(m, u - side * 1.05)
	end
	N.box(
		m,
		"Lane",
		u0 + 1.5,
		centre - 0.1,
		bottom + LINE,
		u1 - 1.5,
		centre + 0.1,
		bottom + 2 * LINE,
		P.BlackStone,
		TRIM
	)
	for _, u in { u0 + 3, u0 + 5.2, u1 - 5.2, u1 - 3 } do
		chaise(parent, u, R.W01.v1 - 1.5, -1)
	end
	for _, u in { u0 + 4.1, u1 - 4.1 } do
		N.cylinder(parent, "TeaDrum", u, R.W01.v1 - 1.5, 0, 0.4, 0.31, P.BlackStone)
	end
	F.planter(parent, u0 - 2, v1 + 2, 0, 0.54, 1.85)
end

local function treadmill(parent: Instance, u: number, v: number)
	local m = N.model(parent, "Treadmill")
	N.boxAt(m, "MotorDeck", u, v, 0.09, 2.2, 0.95, 0.18, 0, P.Grate)
	N.boxAt(m, "Belt", u + 0.05, v, 0.2, 1.95, 0.69, 0.04, 0, P.Hood)
	for _, s in { -1, 1 } do
		local y = v + s * 0.41
		N.boxAt(m, "FootRail", u, y, 0.21, 2.2, 0.12, 0.06, 0, P.Fin)
		N.segment(m, "Upright", u - 0.84, y, 0.24, u - 0.68, y, 1.24, 0.08, P.Stainless)
		N.tube(m, "Handle", u - 0.72, y, 1.06, u - 0.15, y, 1.06, 0.042, P.Hood)
	end
	N.boxAt(m, "Console", u - 0.68, v, 1.24, 0.12, 0.95, 0.35, 0, P.Black)
	N.boxAt(m, "Display", u - 0.61, v, 1.24, 0.02, 0.64, 0.27, 0, P.EclipseGlass, TRIM)
	N.boxAt(m, "Pace", u - 0.595, v, 1.19, 0.01, 0.32, 0.015, 0, P.Glow, TRIM)
end

local function gym(parent: Instance)
	-- Movement rectangle and three cardio stations from social_wellness_plan.
	N.box(parent, "MovementBay", -58.5, -21.5, 0, -52.5, -17.5, LINE, P.CharcoalWool, TRIM)
	for _, v in { -8, -11.5, -15 } do
		treadmill(parent, -57, v)
	end
	local rack = N.model(parent, "FreeWeights")
	local x = R.W02.u1 - 1.3
	for _, v in { -14.8, -12, -9.9 } do
		N.boxAt(rack, "Support", x, v, 0.47, 0.48, 0.07, 0.94, 0, P.Grate)
	end
	for _, h in { 0.39, 0.94 } do
		N.boxAt(rack, "Shelf", x, -12.35, h, 0.56, 5.1, 0.05, 0, P.Fin)
		for i = 1, 10 do
			local v = -15 + i * 0.48
			local r = 0.14 - 0.009 * math.floor((i - 1) / 2)
			local z = h + 0.025 + r
			N.tube(rack, "Handle", x - 0.16, v, z, x + 0.16, v, z, 0.023, P.Stainless, TRIM)
			for _, s in { -1, 1 } do
				N.tube(rack, "Weight", x + s * 0.16, v, z, x + s * 0.23, v, z, r, P.Hood, TRIM)
			end
		end
	end
	local bench = N.model(parent, "WeightBench")
	N.boxAt(bench, "Plinth", x - 1.65, -12, 0.15, 0.32, 1.65, 0.3, 0, P.Fin)
	N.boxAt(bench, "Pad", x - 1.65, -12, 0.375, 0.52, 1.84, 0.15, 90, P.ClubLeather, SIT)
	F.cabinet(parent, -50.7, R.W02.v0 + 0.52, 0, 4.4, 0.7, 2.15, P.Oak)
	F.sofa(parent, -53.6, -5, 180, 2.3, 0.85, 2, P.CharcoalWool)
end

local function towels(parent: Instance, u: number, v: number, h: number)
	for i = 1, 3 do
		local start = h + (i - 1) * 0.075
		N.boxAt(
			parent,
			"FoldedTowel",
			u,
			v,
			start + 0.0375,
			0.5,
			0.36,
			0.075,
			0,
			if i == 2 then P.OatmealLinen else P.Fabric,
			TRIM
		)
	end
end

local function changing(parent: Instance)
	local r = R.W03
	local wallFace = r.v1 - HALF
	for _, offset in { 1.3, 3.5 } do
		local u = r.u0 + offset
		F.cabinet(parent, u - 0.37, r.v1 - 0.42, 180, 0.84, 0.52, 2.22, P.Oak)
		N.boxAt(parent, "ValetShelf", u + 0.45, wallFace - 0.18, 1.81, 0.66, 0.36, 0.06, 0, P.Oak)
		for _, x in { u + 0.29, u + 0.61 } do
			N.tube(parent, "Peg", x, wallFace, 1.6, x, wallFace - 0.2, 1.6, 0.029, P.Brass, TRIM)
		end
	end
	F.bench(parent, r.u0 + 2.4, r.v0 + 6.45, 90, 1.16, 0.54, 2, P.OatmealLinen)
	local u, v = r.u0 + 9, r.v0 + 7.2
	F.cabinet(parent, u, v, 180, 2, 0.55, 0.91, P.Oak)
	for _, x in { u - 0.56, u + 0.56 } do
		towels(parent, x, v, 0.91)
	end
end

local function showers(parent: Instance)
	local r = R.W04
	local width = (r.u1 - r.u0) / 2
	for i = 1, 2 do
		local u = r.u0 + (i - 0.5) * width
		local face = r.v0 + HALF
		Bath.shower(parent, u, face, 0)
		N.boxAt(parent, "Drain", u, face + 0.32, LINE / 2, width - 0.56, 0.12, LINE, 0, P.Grate, TRIM)
		for _, x in { u - 0.68, u + 0.68 } do
			N.cylinder(parent, "MixerShelf", x, face + 0.14, 1.03, 1.07, 0.14, P.Fin, TRIM)
		end
	end
	local wc = R.W03
	local u, v = wc.u0 + 6, wc.v1 - HALF
	Bath.WC(parent, u - 0.52, v - 0.4, 180)
	F.cabinet(parent, u + 0.53, v - 0.35, 180, 0.86, 0.64, 0.78, P.Oak)
	Bath.basin(parent, u + 0.53, v - 0.35, 0.78, 180)
	N.boxAt(parent, "Mirror", u + 0.53, v - 0.02, 1.56, 0.8, 0.04, 1, 0, P.Stainless, TRIM)
end

local function sauna(parent: Instance)
	local r = R.W05
	local u, v = R.W03.u0 + HALF, R.W03.v0 + HALF
	local length = r.u1 - HALF - u
	-- A low ventilated bench, a slatted return and a concealed glow rail.
	for i = 1, 4 do
		local x = u + (i - 0.5) * length / 4
		N.boxAt(parent, "BenchFrame", x, v + 0.48, SEAT / 2, length / 4 - 0.06, 0.68, SEAT, 0, P.Walnut)
		N.boxAt(parent, "HotBench", x, v + 0.48, SEAT + LINE, length / 4 - 0.02, 0.82, 2 * LINE, 0, P.Oak, SIT)
	end
	for i = 1, 8 do
		N.boxAt(parent, "Lining", u + length / 2, v + 0.035, 0.35 + i * 0.22, length, 0.07, 0.205, 0, P.Oak)
	end
	N.boxAt(parent, "BackLight", u + length / 2, v + 0.08, 0.56, length - 0.12, 0.02, 0.04, 0, P.Glow, TRIM)
	local x, y = u + 0.4, v + 2.14
	N.cylinder(parent, "Heater", x, y, 0, 0.75, 0.33, P.Fin)
	for i = 1, 6 do
		local a = math.pi * i / 3
		N.cylinder(
			parent,
			"HeatStone",
			x + 0.2 * math.cos(a),
			y + 0.2 * math.sin(a),
			0.75,
			0.82,
			0.095,
			P.BlackStone,
			TRIM
		)
	end
	N.cylinder(parent, "CentreStone", x, y, 0.75, 0.85, 0.1, P.Charcoal, TRIM)
end

local function rest(parent: Instance)
	local r = R.W06
	local v = r.v0 + 3.2
	for _, u in { r.u0 + 3.3, r.u0 + 7.3 } do
		chaise(parent, u, v, 1)
	end
	local u = r.u0 + 5.3
	N.cylinder(parent, "SideTable", u, v, 0, 0.45, 0.42, P.BlackStone)
	N.cylinder(parent, "TeaTray", u, v, 0.45, 0.48, 0.35, P.Brass)
	for _, s in { -1, 1 } do
		N.cylinder(parent, "TeaCup", u + s * 0.13, v, 0.48, 0.57, 0.065, P.Ceramic, TRIM)
	end
	F.cabinet(parent, r.u1 - 0.58, v, 90, 2.4, 0.72, 0.9, P.Oak)
	F.lamp(parent, r.u1 - 0.58, v + 0.68, 90, 0.53, 0.9)
	F.planter(parent, r.u1 - 1.3, r.v0 + 1.1, 0, 0.48, 1.8)
end

return table.freeze({ W01 = pool, W02 = gym, W03 = changing, W04 = showers, W05 = sauna, W06 = rest })
