--!strict
-- Wok line, glazed larder, cook's island, breakfast bar and the remote
-- serving pantry. The protected carry through U31 crosses two public walks.
local N = require("./ResidenceNative")
local Wet = require("./ResidencePlumbing")
local R = require("./Residence93")
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local Plan = require("./Residence93Plan")
local P, Room, Stock = N.P, R.Room, C.Stock
local trim = A.trim
local rooms = Plan.rooms
local half = Plan.typical / 2
local bench = 0.93 -- stone work height, with room for an inset hob
local case = C.case
local function induction(parent: Instance, room: string, u: number, v: number, yaw: number, height: number, n: number)
	local t = A.at(N.model(parent, "Induction"), u, v, yaw)
	local width = if n == 3 then 2.45 else 1.52
	t.panel("Cooktop", 0, 0, width, 0.75, height, height + 0.022, P.Lacquer, trim)
	for i = 1, n do
		local x = if n == 3 then (i - 2) * 0.72 else (i % 2 - 0.5) * 0.68
		local y = if n == 3 then 0 else (if i > 2 then 0.14 else -0.17)
		local r = if n == 3 then 0.256 else 0.145
		local z = height + 0.022
		t.round("Trim", x, y, z, z + 0.009, r, P.Fin)
		local burner = t.round("Ring", x, y, z + 0.009, z + 0.016, r - 0.017, P.Hood)
		if i == 1 then
			local dial = t.round("Power", x, 0.32, z, z + 0.035, 0.045, P.Brass)
			R.device(dial, burner, R.Device.Wok, room)
		end
		if i == 2 then
			for j = 0, 4 do
				t.round("Wok", x, y, z + 0.016 + j * 0.024, z + 0.04 + j * 0.024, r * (0.52 + j * 0.12), P.Grate)
			end
			t.round("Greens", x, y, z + 0.136, z + 0.149, r * 0.79, P.Greens)
			local a, b = t.point(x + r, y)
			local c, d = t.point(x + r + 0.245, y)
			N.tube(t.model, "WokHandle", a, b, z + 0.122, c, d, z + 0.189, 0.025, P.Walnut, trim)
		end
	end
end

local function hood(parent: Instance)
	local top = rooms.Prep.ceiling
	local t = A.at(N.model(parent, "CaptureHood"), 28.7, 9.59, -90)
	t.panel("Canopy", 0, 0, 2.69, 1.04, 2.18, 2.35, P.Stainless)
	t.panel("Duct", 0, 0, 1.39, 0.65, 2.35, top, P.Fin)
	for i = -9, 9 do
		t.panel("Louvre", i * 0.127, 0, 0.091, 0.64, 2.145, 2.18, P.Grate, trim)
	end
	local strip = t.panel("Task", 0, 0.42, 2.45, 0.09, 2.16, 2.18, P.Glow, trim)
	R.light(N.Kit.light(strip, "CaseGlow"), Room.Prep)
end

local function preparation(parent: Instance)
	local m = N.model(parent, Room.Prep)
	case(m, 28.65, 7.75, -90, 7.13, 0.95, bench, Stock.Spices)
	induction(m, Room.Prep, 28.68, 9.59, -90, bench, 3)
	hood(m)
	local line = A.at(m, 28.68, 7.1, -90)
	for i = -2, 2 do
		line.round(
			"CondimentJar",
			i * 0.39,
			0,
			bench,
			bench + 0.162,
			0.107,
			if i % 2 == 0 then P.Celadon else P.Ceramic
		)
		line.round("Cap", i * 0.39, 0, bench + 0.162, bench + 0.185, 0.11, P.Walnut)
	end
	case(m, 36.36, 8.18, 90, 7.82, 0.97, bench, Stock.China)
	for _, v in { 9.8, 10.85 } do
		Wet.basin(m, 36.34, v, bench, 90)
	end
	for i = 1, 8 do
		N.boxAt(m, "Drainboard", 36.34, 7.52 + i * 0.185, bench + 0.01, 0.72, 0.073, 0.02, 0, P.Stainless, trim)
	end
	case(m, 31.5, 13.37, 180, 3.02, 0.93, 2.42, Stock.Chilled)
	A.panel(m, rooms.Prep.u1 - half - 0.014, 12.76, 90, Room.Prep)
	case(m, 34.24, 4.72, 0, 2.83, 0.83, bench, Stock.Supply)
	for i = -1, 1 do
		local u = 34.24 + i * 0.81
		N.cylinder(m, "Pot", u, 4.72, bench, bench + 0.22, 0.24, P.Stainless, trim)
		N.cylinder(m, "SaucepanLid", u, 4.72, bench + 0.22, bench + 0.251, 0.253, P.Fin, trim)
		N.cylinder(m, "Knob", u, 4.72, bench + 0.251, bench + 0.302, 0.038, P.Walnut, trim)
	end
	local island = A.at(N.model(m, "PrepBlock"), 32.32, 9.12, 0)
	island.panel("Plinth", 0, 0, 2.15, 3.37, 0, 0.1, P.Fin)
	island.panel("EndGrain", 0, 0, 2.35, 3.52, 0.1, bench - 0.09, P.Oak)
	A.rounded(island, 2.51, 3.7, bench - 0.09, bench, 0.23, P.Stone)
	island.panel("Board", -0.34, 0.57, 1.31, 1.45, bench, bench + 0.062, P.Oak, trim)
	island.panel("Knife", -0.65, 0.54, 0.091, 0.34, bench + 0.062, bench + 0.081, P.Stainless, trim)
	island.panel("Grip", -0.65, 0.28, 0.058, 0.18, bench + 0.062, bench + 0.104, P.Walnut, trim)
	for i = 1, 3 do
		island.round("PrepBowl", 0.75, i * 0.57 - 0.38, bench, bench + 0.175, 0.247, P.Ceramic)
		island.round(
			"Ingredient",
			0.75,
			i * 0.57 - 0.38,
			bench + 0.175,
			bench + 0.19,
			0.21,
			if i == 1 then P.Greens else P.Oak
		)
		C.bottle(island, i * 0.44 - 1.04, -1.16, bench, P.BrownGlass)
	end
end

local function storage(parent: Instance)
	local m = N.model(parent, "Larder")
	case(m, 24.57, 7.23, -90, 5.55, 0.8, 2.32, Stock.Spices)
	case(m, 27.53, 7.69, 90, 6.66, 0.67, 2.32, Stock.Supply)
	case(m, 26, 4.59, 0, 1.85, 0.8, 2.32, Stock.China)
	case(m, 24.57, 13.51, 180, 3, 0.62, 2.32, Stock.China)
	case(m, 23, 11.82, -45, 2.65, 0.64, 2.32, Stock.Tea)
	local t = A.at(m, 25.87, 8.1, 0)
	local lens = t.panel("Task", 0, 0, 0.28, 4.68, rooms.Larder.ceiling - 0.036, rooms.Larder.ceiling, P.Glow, trim)
	R.light(N.Kit.light(lens, "CaseGlow"), Room.Prep)
end

local function steamOvens(parent: Instance)
	local m = N.model(parent, "SteamOvens")
	-- The oven fronts, glass and bar pulls sit inside the 600 mm return.
	local face = rooms.Prep.u1 + half
	local t = A.at(m, face + 0.126, 11.55, -90)
	t.panel("Housing", 0, 0.087, 4.66, 0.426, 0, 2.34, P.Walnut)
	for i = -1, 1 do
		local x = 1.31 * i
		t.panel("Inset", x, 0.31, 1.12, 0.02, 0.54, 1.86, P.Stainless, trim)
		t.panel("Recess", x, 0.334, 0.98, 0.028, 0.68, 1.54, P.Grate, trim)
		for j = 1, 3 do
			t.panel("Rack", x, 0.363, 0.91, 0.03, 0.64 + j * 0.21, 0.67 + j * 0.21, P.Stainless, trim)
		end
		t.panel("Door", x, 0.393, 0.96, 0.03, 0.68, 1.54, P.EclipseGlass, trim)
		t.panel("Pull", x, 0.441, 0.85, 0.066, 1.45, 1.5, P.Fin, trim)
		t.panel("Touchscreen", x, 0.336, 0.72, 0.032, 1.64, 1.76, P.Lacquer, trim)
		t.panel("Steam", x - 0.19, 0.36, 0.217, 0.016, 1.68, 1.72, P.Glow, trim)
	end
end

local function island(parent: Instance)
	local m = N.model(parent, Room.Kitchen)
	steamOvens(m)
	-- Turn the housing toward the pass and leave the D3 keep-out clear.
	case(m, 37.51, 15.29, 90, 2.28, 0.96, bench, Stock.Supply)
	induction(m, Room.Kitchen, 37.57, 15.16, 90, bench, 4)
	A.panel(m, 36.72, rooms.Prep.v1 + half + 0.014, 0, Room.Kitchen)
	local u, v = 41, 17.7
	local p, q = Plan.ring[2], Plan.ring[3]
	local yaw = math.deg(math.atan2(q[2] - p[2], q[1] - p[1]))
	local t = A.at(N.model(m, "Island"), u, v, yaw)
	local width = 7.64
	t.panel("Toe", 0, 0, width - 0.86, 0.62, 0, 0.11, P.Fin)
	local run, pitch = width - 0.66, 0.748
	local cheek = (run - 9 * pitch) / 2
	local low, high = 0.37, 0.65
	-- Shallow kitchen linen trays keep the brass pulls clear of D3 at full extension.
	local depth = 0.21
	local drawerLine = depth / 2 - 0.415
	local halfDepth, stop = 0.38, drawerLine + depth / 2 + 0.01
	local centre, reach = (stop - halfDepth) / 2, halfDepth + stop
	t.panel("Back", 0, (stop + halfDepth) / 2, run, halfDepth - stop, 0.11, bench - 0.1, P.Walnut)
	t.panel("Lower", 0, centre, run, reach, 0.11, low, P.Walnut)
	t.panel("Apron", 0, centre, run, reach, high, bench - 0.1, P.Walnut)
	for _, s in A.sides do
		t.panel("End", s * (run - cheek) / 2, centre, cheek, reach, low, high, P.Walnut)
	end
	for i = -4, 4 do
		local a, b = t.point(i * pitch, drawerLine)
		C.drawer(t.model, a, b, yaw + 180, pitch - 0.012, depth, low, high - low - 0.004, Stock.Towels)
		if i < 4 then
			t.panel("Divider", (i + 0.5) * pitch, centre, 0.008, reach, low, high, P.Oak)
		end
	end
	A.rounded(t, width, 1.17, bench - 0.1, bench, 0.44, P.Stone)
	local a, b = t.point(-2.33, 0)
	Wet.basin(m, a, b, bench, yaw + 180)
	t.panel("ChoppingBoard", -0.87, 0, 1.05, 0.69, bench, bench + 0.046, P.Oak, trim)
	for i = 0, 3 do
		local x = 0.38 + 0.95 * i
		a, b = t.point(x, 1.022)
		A.stool(m, a, b, yaw + 180, 0.79, 0.67)
		t.round("BreakfastPlate", x, 0, bench, bench + 0.03, 0.199, P.Ceramic)
		t.round("ChopsticksCup", x - 0.28, 0, bench, bench + 0.13, 0.056, P.Celadon)
	end
	local top = rooms.Daily.ceiling
	for _, sign in A.sides do
		t.round("Drop", 2.21 * sign, 0, 2.78, top, 0.013, P.Fin)
	end
	t.panel("Pelmet", 0, 0, 5.42, 0.19, 2.66, 2.78, P.Walnut, trim)
	local glow = t.panel("Lamp", 0, 0, 5.23, 0.146, 2.636, 2.66, P.Glow, trim)
	R.light(N.Kit.light(glow, "Trough"), Room.Kitchen)
	R.glow(glow, Room.Kitchen)
end

local function pantry(parent: Instance)
	local m = N.model(parent, Room.Pantry)
	local p = rooms.Pantry
	A.panel(m, 29.57, p.v1 - half - 0.014, 180, Room.Pantry)
	case(m, 32.91, -31.44, 0, 5.8, 0.89, bench, Stock.China)
	case(m, 35.26, -27.07, 180, 2.86, 0.81, 2.28, Stock.Glass)
	Wet.basin(m, 31.22, -31.44, bench, 0)
	local t = A.at(m, 34.55, -31.44, 0)
	for i = -2, 2 do
		for j = 1, 3 do
			local z = bench + (j - 1) * 0.035
			t.round("Charger", i * 0.46, 0, z, z + 0.035, 0.184, if j == 2 then P.Fin else P.Ceramic)
		end
	end
	A.lamp(m, Room.Pantry, 32.34, -31.44, bench, 0.6)
end
local function build(parent: Instance)
	preparation(parent)
	storage(parent)
	island(parent)
	pantry(parent)
end
return table.freeze({ build = build })
