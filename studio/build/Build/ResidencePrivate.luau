--!strict
-- P01–15, the everyday home. Build one furnishing group per R031 allocation,
-- including the reading bay and night foyer inside the primary suite. Metres
-- in draw_plans.py private_detail and draw_bed, heights from finished floor.
-- The shell owns partitions and doors. No furnishings enter the pier bypasses.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local F = require("./ResidenceFurniture")
local Wet = require("./ResidencePlumbing")
local Plan = require("./ResidencePrivatePlan")
local Details = require("./ResidencePrivateDetails")
local Kit, P = N.Kit, N.P
local Private = {}
local SIDES = table.freeze({ -1, 1 })
local DECOR = table.freeze({ decor = true })
local WALL = Rooms.wall / 2
local TRIM = Kit.Detail.BRASS_LINE_D * N.MetresPerStud
local TASK = "Trough"
local DESK_HEIGHT, COUNTER = Plan.deskHeight, Plan.counter
local FURNISHINGS, DETAILS = "Furnishings", "Details"
local TOP = Kit.Detail.FINISH_T * N.MetresPerStud
local OAK, LINEN, WOOL = P.Oak, P.OatmealLinen, P.CharcoalWool
local offset = F.offset
type Room = Rooms.Room

-- A continuous warm diffuser sits below a suspended bronze rail. The rail
-- stops over the table and keeps task light off the glass.
local function pendant(parent: Instance, u: number, v: number, yaw: number, width: number, h: number, ceiling: number)
	local m = N.model(parent, "Pendant")
	for _, side in SIDES do
		local x, y = offset(u, v, yaw, side * width / 3, 0)
		N.cylinder(m, "Drop", x, y, h + 0.1, ceiling, 0.014, P.Fin, DECOR)
	end
	Kit.light(F.surface(m, u, v, yaw, width - TRIM, 0.11, h, h + TRIM, P.Glow), TASK)
	F.surface(m, u, v, yaw, width, 0.14, h + TRIM, h + 0.1, P.Fin)
end

-- A clear head track and two stacked textiles outside the clear aperture.
local function curtains(parent: Instance, u: number, v: number, yaw: number, width: number, h: number)
	local m = N.model(parent, "CurtainTrack")
	local pocket = 0.43
	F.surface(m, u, v, yaw, width + 2 * pocket, 0.36, h - 0.09, h, P.Fin)
	for _, side in SIDES do
		local x, y = offset(u, v, yaw, side * (width + pocket) / 2, 0.09)
		F.surface(m, x, y, yaw, pocket, 0.12, 0.06, h - 0.09, P.Fabric)
		for i = 1, 5 do
			local pleat = pocket / 5
			x, y = offset(u, v, yaw, side * (width / 2 + (i - 0.5) * pleat), -0.075)
			N.cylinder(m, "Blackout", x, y, TRIM, h - 0.09, pleat / 2, LINEN, DECOR)
		end
	end
end

local function tea(parent: Instance, u: number, v: number, h: number)
	local m = N.model(parent, "Tea")
	F.surface(m, u, v, 0, 0.57, 0.32, h, h + TRIM, P.Fin)
	local base = h + TRIM
	for _, side in SIDES do
		local x = u + side * 0.19
		N.cylinder(m, "Cup", x, v, base, base + 0.074, 0.046, P.Celadon, DECOR)
		N.cylinder(m, "Tea", x, v, base + 0.074, base + 0.081, 0.034, P.Walnut, DECOR)
	end
	N.cylinder(m, "Pot", u, v, base, base + 0.145, 0.09, P.Ceramic, DECOR)
	N.cylinder(m, "Lid", u, v, base + 0.145, base + 0.16, 0.065, P.Celadon, DECOR)
	N.tube(m, "Spout", u + 0.05, v, base + 0.08, u + 0.13, v, base + 0.17, 0.018, P.Ceramic, DECOR)
end

local function entrance(m: Instance, r: Room)
	-- A short screen turns the arrival toward the east door. The main
	-- sightline ends on a backlit relief of staggered stone strata.
	F.cabinet(m, r.u0 + 0.56, 6.8, -90, 5.6, 0.68, 2.55)
	F.bench(m, 31.1, 7.8, -90, 2.15, 0.72, 2, LINEN)
	for i = 0, 13 do
		N.boxAt(m, "ScreenFin", 30.55, 6.57 + i * 0.19, 1.35, 0.13, 0.155, 2.7, 0, OAK)
	end
	local back = r.v1 - WALL
	local art = N.model(m, "Valley")
	N.box(art, "Frame", 31.3, back - 0.09, 0.75, 35.3, back, 2.95, P.Fin, DECOR)
	N.box(art, "Ground", 31.39, back - 0.12, 0.84, 35.21, back - 0.09, 2.86, P.Stone, DECOR)
	for i, h in { 0.85, 1.26, 1.54, 1.1, 0.83, 0.46, 0.66, 1.16, 0.79, 0.57 } do
		local x = 31.51 + (i - 1) * 0.36
		N.box(
			art,
			"Ridge",
			x,
			back - 0.18,
			0.97,
			x + 0.34,
			back - 0.12,
			0.97 + h,
			if i % 2 == 0 then P.Walnut else P.Charcoal,
			DECOR
		)
	end
	Kit.light(N.box(art, "PictureRail", 31.3, back - 0.35, 2.95, 35.3, back, 3.02, P.Glow, DECOR), "PictureLight")
	F.planter(m, 35.6, 4, 0, 0.38, 1.55)
end

local function living(m: Instance, r: Room)
	local a = Plan.living
	F.chair(m, 56.8, 9.3, 57, 1.1, 1.2, P.CognacLeather)
	F.chair(m, 56.8, 11.2, 85, 1.1, 1.2, P.CognacLeather)
	F.desk(m, a.tableU, a.tableV, 0, 2.4, 1.5, a.tableTop, P.BlackStone)
	tea(m, a.tableU, a.tableV, a.tableTop)
	-- Side-wall media recess with stacked sliding fronts.
	local face = r.v0 + WALL
	F.cabinet(m, 53.8, face + 0.27, 0, 5.5, 0.5, 0.52)
	N.box(m, "Recess", 51.05, face, 0.62, 56.55, face + 0.12, 2.73, P.Fin, DECOR)
	N.box(m, "Display", 52.3, face + 0.12, 0.8, 55.3, face + 0.16, 2.49, P.Water, DECOR)
	for _, side in SIDES do
		N.boxAt(m, "MediaShutter", 53.8 + side * 2.15, face + 0.2, 1.67, 1.18, 0.08, 2.06, 0, OAK, DECOR)
	end
	F.desk(m, a.windowU, a.windowTableV, 0, a.windowTableSize, a.windowTableSize, a.windowTableTop, P.BlackStone)
	F.planter(m, r.u1 - 1.39, 8.55, 0, 0.48, 2.08)
	curtains(m, r.u1 - 0.6, 15.75, -90, 13.5, r.ceiling)
	pendant(m, a.tableU, a.tableV, 0, 2.2, 3.08, r.ceiling)
end

local function breakfast(m: Instance, r: Room)
	local b = Plan.breakfast
	local u, v = b.u, b.v
	F.desk(m, u, v, 0, b.width, b.depth, DESK_HEIGHT, OAK)
	for _, side in SIDES do
		for i = -1, 1 do
			F.chair(m, u + i * b.pitch, v + side, if side < 0 then 0 else 180, 0.55, 0.55, LINEN)
		end
	end
	F.bench(m, r.u1 - 0.9, 23.94, 90, 1.65, 0.7, 2, WOOL)
	F.cabinet(m, b.teaU, b.teaV, 180, 1.55, 0.57, COUNTER)
	tea(m, b.teaU, b.teaV, COUNTER)
	F.surface(m, u, v, 0, 3.6, 3.1, r.ceiling - 0.1, r.ceiling, OAK)
	pendant(m, u, v, 0, 1.55, 2.12, r.ceiling - 0.1)
end

local function pantry(parent: Instance, r: Room)
	local m = N.model(parent, "Pantry")
	local u, v, width, height = r.u0 + 0.59, 17.5, 2.32, 2.48
	local bays, rows, bay, rise = F.shelfLayout(width, height)
	F.shelf(m, u, v, -90, width, 0.5, height)
	for i = 1, bays do
		local y = v + (i - (bays + 1) / 2) * bay
		for row = 0, rows - 1 do
			local base = Kit.Detail.BOARD_T * N.MetresPerStud + row * rise
			for j = -1, 1 do
				local centre = y + j * bay / 4
				local top = base + rise * (if j == 0 then 0.66 else 0.51)
				N.cylinder(
					m,
					"Canister",
					u,
					centre,
					base,
					top,
					0.103,
					if row % 2 == 0 then P.Ceramic else P.BrownGlass,
					DECOR
				)
				N.cylinder(m, "Stopper", u, centre, top, top + TRIM, 0.104, OAK, DECOR)
			end
		end
	end
	F.cabinet(m, 49.83, 16.58, 0, 1.4, 0.68, 2.43, P.Stainless)
	F.cabinet(m, 49.83, 18.49, 180, 1.4, 0.58, COUNTER)
	N.box(m, "Grinder", 49.35, 18.31, COUNTER, 49.68, 18.64, COUNTER + 0.32, P.Fin, DECOR)
	N.cylinder(m, "Hopper", 49.51, 18.47, COUNTER + 0.32, COUNTER + 0.51, 0.14, P.SmokedBronze, DECOR)
end

local function kitchen(m: Instance, r: Room)
	-- The carrier aisle from the gallery runs between the island and
	-- preparation run. Both tall banks stop short of the door reveals.
	local work = COUNTER - TOP
	F.cabinet(m, 51.4, 21.7, 180, 3.1, 1.05, work)
	F.surface(m, 51.4, 21.7, 0, 3.2, 1.15, work, COUNTER, P.Stone)
	F.cabinet(m, 51.625, 24.325, 180, 6.05, 0.59, work)
	F.surface(m, 51.625, 24.325, 0, 6.15, 0.65, work, COUNTER, P.Stone)
	Wet.basin(m, 50.2, 24.285, COUNTER, 180)
	local oven = F.cabinet(m, 48.225, 20.55, -90, 2.1, 0.65, 2.45)
	N.boxAt(oven, "Oven", 48.6, 20.55, 1.04, 0.1, 0.8, 1.26, 0, P.Fin, DECOR)
	N.boxAt(oven, "Glass", 48.66, 20.55, 1.04, 0.02, 0.69, 1.16, 0, P.Water, DECOR)
	for _, h in { 0.72, 1.36 } do
		N.boxAt(oven, "Handle", 48.71, 20.55, h + 0.22, 0.08, 0.7, TRIM, 0, P.Brass, DECOR)
	end
	F.surface(m, 52.6, 24.325, 0, 1.28, 0.54, COUNTER, COUNTER + 0.015, P.Lacquer)
	for _, side in SIDES do
		local x = 52.6 + side * 0.29
		N.cylinder(m, "Zone", x, 24.325, COUNTER + 0.015, COUNTER + 0.025, 0.193, P.Fin, DECOR)
		N.cylinder(m, "Induction", x, 24.325, COUNTER + 0.025, COUNTER + 0.033, 0.182, P.Black, DECOR)
	end
	N.box(m, "Backsplash", 48.55, 24.65, COUNTER, 54.7, 24.8, 1.86, P.Paving)
	N.box(m, "RangeHood", 51.84, 24.02, 1.86, 53.36, 24.8, 2.16, P.Fin)
	Kit.light(F.surface(m, 52.6, 24.3, 0, 1.32, 0.22, 1.83, 1.86, P.Glow), TASK)
	pendant(m, 51.4, 21.7, 0, 2.8, 2.32, r.ceiling)
	pantry(m, r)
end

-- The chamber's transverse direction is the chamfer tangent. Positive d is
-- inward from the R031 glass line. Keep the whole centre in front of the bed
-- clear at eye height, with armchairs set outside that strip.
local function bedroom(m: Instance, r: Room)
	local b = Plan.bed
	local yaw = b.yaw
	local function at(t: number, d: number): (number, number)
		return offset(b.u, b.v, yaw, t, -d)
	end
	local function layer(
		name: string,
		t: number,
		d: number,
		w: number,
		length: number,
		h0: number,
		h1: number,
		finish: N.Finish
	)
		local x, y = at(t, d)
		N.boxAt(m, name, x, y, (h0 + h1) / 2, w, length, h1 - h0, yaw, finish)
	end
	local width, length, foot = b.width, b.length, b.foot
	local mid = foot + length / 2
	layer("Plinth", 0, mid, width - 0.28, length - 0.28, 0, 0.21, P.Fin)
	layer("OakFrame", 0, mid, width, length, 0.21, 0.3, OAK)
	layer("Mattress", 0, mid, width, length, 0.3, b.top, LINEN)
	layer("Headboard", 0, 8.175, 2 * b.wing, 0.35, 0, 1.55, OAK)
	for i = -3, 3 do
		layer("Tuft", i * 0.77, 7.95, 0.75, 0.1, 0.34, 1.47, LINEN)
	end
	local u, v = at(0, b.consoleD)
	F.cabinet(m, u, v, yaw + 180, 4.7, 0.52, b.consoleTop)
	tea(m, u, v, b.consoleTop)
	for _, side in SIDES do
		local x, y = at(side * 1.75, 7.525)
		F.cabinet(m, x, y, yaw, 0.7, 0.65, 0.55)
		F.lamp(m, x, y, 0, 0.47, 0.55)
		x, y = at(side * b.chairT, b.chairD)
		F.chair(m, x, y, yaw + side * b.chairYaw, b.chairWidth, b.chairDepth, LINEN)
	end
	u, v = at(0, b.raftD)
	local soffit = r.ceiling - b.raftDrop
	F.surface(m, u, v, yaw, b.raftWidth, b.raftLength, soffit, r.ceiling, P.Paving)
	Kit.light(F.surface(m, u, v, yaw, b.raftStripWidth, b.raftStripDepth, soffit - TRIM, soffit, P.Glow), "RaftDown")
	u, v = at(0, 0.6)
	curtains(m, u, v, yaw, Kit.Residence.DiagonalWidth, r.ceiling)
end

local function reading(m: Instance, r: Room)
	curtains(m, r.u1 - 0.6, 28.75, -90, 5.5, r.ceiling)
	local couch = Plan.reading
	F.sofa(m, couch.u, couch.v, 0, couch.w, couch.d, 2, WOOL)
	F.chair(m, 60.75, 28.15, -73, 0.96, 1, LINEN)
	F.chair(m, 60.75, 30.06, -107, 0.96, 1, LINEN)
	F.desk(m, 61.35, 29.1, 0, 0.64, 0.54, 0.47, P.BlackStone)
	tea(m, 61.35, 29.1, 0.47)
	F.lamp(m, 60, 29.1, 0, 1.45)
	F.cabinet(m, 61.15, couch.cabinetV, 0, 2.73, 0.38, couch.cabinetTop)
end

local function foyer(m: Instance, r: Room)
	local start, finish = r.poly[1], r.poly[2]
	local yaw = math.deg(math.atan2(finish[2] - start[2], finish[1] - start[1]))
	local u, v = offset(start[1], start[2], yaw, 4.61, 0.42)
	F.cabinet(m, u, v, yaw, 1.75, 0.4, 0.8)
	F.lamp(m, u, v, 0, 0.42, 0.8)
	local x, y = offset(start[1], start[2], yaw, 2.53, 0.86)
	F.chair(m, x, y, yaw, 0.83, 0.81, LINEN)
	local p, q = offset(start[1], start[2], yaw, 1.22, WALL + TRIM / 2)
	Kit.light(F.surface(m, p, q, yaw, 2.1, TRIM, 0.15, 0.2, P.Glow), "WordmarkWash")
end

-- Both wardrobes share this exact fit-out. The two short returns leave
-- a full-width opening and a try-on area in front of the tall mirror.
local function dressing(m: Instance, r: Room)
	local v = (r.v0 + r.v1) / 2
	local run = r.u0 + 0.625
	for _, side in SIDES do
		F.cabinet(m, run, v + side * 1.76, -90, 1.48, 0.65, 2.56)
		F.cabinet(m, r.u1 - 0.725, v + side * 1.75, 90, 1.5, 0.65, 2.56)
	end
	N.box(m, "WardrobeBack", run - 0.325, v - 1.02, 0, run - 0.28, v + 1.02, 2.56, OAK)
	F.cabinet(m, run + 0.025, v, -90, 2.04, 0.6, 0.66)
	N.box(m, "Cornice", run - 0.28, v - 1.02, 2.46, run + 0.325, v + 1.02, 2.56, OAK)
	N.tube(m, "HangingRail", run, v - 1.02, 2.21, run, v + 1.02, 2.21, 0.018, P.Fin, DECOR)
	for i = 1, 8 do
		local y = v + (i - 4.5) * 0.19
		N.boxAt(m, "Garment", run, y, 1.36, 0.44, 0.12, 1.13, 0, if i % 3 == 0 then LINEN else WOOL, DECOR)
		N.tube(m, "Hook", run, y, 1.925, run, y, 2.21, 0.012, P.Brass, DECOR)
	end
	F.cabinet(m, 22.7, v, 0, 2.34, 0.92, COUNTER - TOP)
	F.surface(m, 22.7, v, 0, 2.4, 1, COUNTER - TOP, COUNTER, P.Stone)
	F.chair(m, 24.69, v - 1.66, 20, 0.78, 0.78, LINEN)
	local face = r.v1 - WALL
	N.box(m, "MirrorFrame", 23.75, face - 0.082, 0.11, 25.61, face, 2.56, P.Fin, DECOR)
	N.box(m, "DressingMirror", 23.82, face - 0.11, 0.18, 25.54, face - 0.082, 2.49, P.Stainless, DECOR)
	pendant(m, 22.7, v, 0, 1.97, 2.43, r.ceiling)
end

local function wetBay(m: Instance, left: number, right: number, back: number)
	local x = (left + right) / 2
	local inner = back + WALL
	Wet.WC(m, (left + x) / 2, inner + 0.36, 0)
	local centre = (right + x) / 2
	Wet.shower(m, centre, inner, 0)
	N.box(m, "Drain", centre - 0.44, inner + 0.2, 0, centre + 0.44, inner + 0.28, 0.018, P.Grate, DECOR)
	N.box(m, "ShowerChannel", x - TRIM, inner, 0, x + TRIM, inner + 1.55, TRIM, P.Brass)
	N.box(m, "PrivacyGlass", x - 0.014, inner, TRIM, x + 0.014, inner + 1.55, 2.18, P.SmokedBronze)
	N.box(m, "Capping", x - TRIM, inner, 2.18, x + TRIM, inner + 1.55, 2.21, P.Brass)
end

local function bath(m: Instance, r: Room)
	local split = 32.5
	wetBay(m, r.u0, split, r.v0)
	wetBay(m, split, r.u1, r.v0)
	for _, side in SIDES do
		local x = if side < 0 then r.u0 + 0.6 else r.u1 - 0.6
		local yaw = side * 90
		local v = 39.56
		F.cabinet(m, x, v, yaw, 3.12, 0.56, Plan.vanityTop - TOP)
		F.surface(m, x, v, yaw, 3.18, 0.6, Plan.vanityTop - TOP, Plan.vanityTop, P.Stone)
		Wet.basin(m, x - side * 0.018, v, Plan.vanityTop, yaw)
		local wall = x + side * (0.6 - WALL)
		N.boxAt(m, "WallMirror", wall - side * TRIM, v, 1.84, 2 * TRIM, 1.8, 1.52, 0, P.Stainless, DECOR)
		for _, endSign in SIDES do
			N.boxAt(
				m,
				"VanityLight",
				wall - side * TRIM,
				v + endSign * 0.97,
				1.84,
				2 * TRIM,
				0.06,
				1.52,
				0,
				P.Glow,
				DECOR
			)
		end
		pendant(m, x, v, yaw, 1.78, 2.76, r.ceiling)
	end
	-- Inset bowl with a wall on all four sides and a deck-mounted filler.
	local u, v, w, d, h = 32.9, 42.4, 2.3, 1.05, 0.62
	F.surface(m, u, v, 0, w, d, 0, 0.12, P.Stone)
	for _, side in SIDES do
		N.boxAt(m, "TubEnd", u + side * (w / 2 - TOP / 2), v, (h + 0.12) / 2, TOP, d, h - 0.12, 0, P.Ceramic)
		N.boxAt(m, "TubRim", u, v + side * (d / 2 - TOP / 2), (h + 0.12) / 2, w - 2 * TOP, TOP, h - 0.12, 0, P.Ceramic)
	end
	N.cylinder(m, "BathWaste", u + 0.78, v, 0.12, 0.13, 0.05, P.Fin, DECOR)
	N.cylinder(m, "BathTap", u, v + 0.69, 0, 0.8, 0.035, P.Brass, DECOR)
	N.tube(m, "Filler", u, v + 0.69, 0.8, u, v + 0.29, 0.8, 0.03, P.Brass, DECOR)
	F.cabinet(m, 30.9, r.v1 - 0.51, 180, 1.66, 0.51, 2.41)
	local towels = F.cabinet(m, 34.95, r.v1 - 0.51, 180, 1.66, 0.51, COUNTER)
	for i = 0, 2 do
		local x = 34.43 + i * 0.52
		N.tube(
			towels,
			"Towel",
			x - 0.23,
			r.v1 - 0.51,
			COUNTER + 0.11,
			x + 0.23,
			r.v1 - 0.51,
			COUNTER + 0.11,
			0.11,
			LINEN,
			DECOR
		)
	end
end

local function bookcase(parent: Instance, u: number, v: number, yaw: number, width: number, height: number)
	local detail, scale = Kit.Detail, N.MetresPerStud
	local m = F.shelf(parent, u, v, yaw, width, 0.42, height)
	local bays, rows, bay, rise = F.shelfLayout(width, height)
	local board, spine, depth = detail.BOARD_T * scale, detail.BOOK_W * scale, detail.BOOK_D * scale
	local colours = { P.Walnut, P.Fin, P.Stone, P.BlackStone, LINEN }
	for i = 1, bays do
		local x = (i - (bays + 1) / 2) * bay
		for j = 0, rows - 1 do
			local base = j * rise + board
			if (i + j) % 4 == 0 then
				local a, b = offset(u, v, yaw, x, board / 2)
				N.cylinder(m, "Vessel", a, b, base, base + 0.18, 0.118, P.Celadon, DECOR)
				N.cylinder(m, "Neck", a, b, base + 0.18, base + 0.25, 0.06, P.Celadon, DECOR)
			else
				local copies = math.floor((bay - board) / spine) - 1 - (i + j) % 4
				for k = 1, copies do
					local a, b = offset(u, v, yaw, x + (k - (copies + 1) / 2) * spine, board / 2)
					local h = (detail.BOOK_H - detail.BOOK_DROP * ((k + i) % detail.BOOK_SIZES)) * scale
					local finish = colours[(i * 2 + j + k) % #colours + 1]
					N.boxAt(m, "Volume", a, b, base + h / 2, spine, depth, h, yaw, finish, DECOR)
				end
			end
		end
	end
end

local function library(m: Instance, r: Room)
	-- Open middle, reading lamps and a narrow writing table at the court.
	bookcase(m, 22.1, r.v1 - 0.46, 180, 6.7, 2.76)
	bookcase(m, 22.1, r.v0 + 0.46, 0, 6.7, 2.76)
	local couch = Plan.library
	F.sofa(m, couch.u, couch.v, 180, couch.w, couch.d, 2, LINEN)
	F.lamp(m, 21.96, 28.79, 0, 1.55)
	F.chair(m, 22.08, 25.72, -18, 0.94, 1, P.CognacLeather)
	F.chair(m, 24.23, 25.72, 18, 0.94, 1, P.CognacLeather)
	F.desk(m, 23.15, 25.92, 0, 0.64, 0.64, 0.45, P.BlackStone)
	tea(m, 23.15, 25.92, 0.45)
	F.desk(m, couch.deskU, 29.16, -90, 2, 0.85, DESK_HEIGHT)
	F.chair(m, 26.11, 29.16, -90, 0.7, 0.75, WOOL)
	F.lamp(m, couch.deskU, 29.87, 0, 0.49, DESK_HEIGHT)
end

local function court(m: Instance, r: Room)
	local u, v = 32.5, 27
	-- A single specimen in a stone kerb. Low fronds under its crown
	-- leave the two entries in sight and a dry path along the north.
	N.cylinder(m, "Kerb", u, v, 0, 0.26, 2.02, P.BlackStone)
	N.cylinder(m, "Loam", u, v, 0.26, 0.29, 1.92, P.Lawn, DECOR)
	F.planter(m, u, v, 0, 1.25, 2.93)
	for i = 0, 11 do
		local yaw = i * 30
		local x, y = offset(u, v, yaw, 1.59, 0)
		for _, turn in { -65, 0, 65, 180 } do
			local a, b = offset(x, y, yaw + turn, 0.23, 0)
			N.segment(m, "Frond", x, y, 0.29, a, b, if turn == 0 then 0.62 else 0.48, 0.105, P.Foliage, DECOR)
		end
	end
	F.bench(m, u, r.v1 - 0.74, 180, 2.38, 0.68, 3, P.Stone)
	Kit.light(F.surface(m, u, v, 0, 1.58, 1.58, r.ceiling - 0.1, r.ceiling, P.Glow), TASK)
end

local function studio(m: Instance, r: Room)
	local u = (r.u0 + r.u1) / 2
	local side = math.sign(u)
	local toward, away = 90 * side, -90 * side
	-- Matched 2.4 m writing surfaces with narrow side wings complete the
	-- 3.3 m station. Each side screen is at right angles to the window.
	local s = Plan.studio
	local v = s.deskV
	F.desk(m, u, v, 0, 2.4, 1, DESK_HEIGHT)
	for _, sign in SIDES do
		F.cabinet(m, u + sign * 1.425, v, 180, 0.45, 0.85, DESK_HEIGHT)
	end
	local x = u + side * 0.98
	F.surface(m, x, v, 0, 0.31, 0.49, DESK_HEIGHT, DESK_HEIGHT + TRIM, P.Fin)
	N.boxAt(m, "Stand", x, v, DESK_HEIGHT + TRIM + 0.14, TRIM, 0.09, 0.28, 0, P.Fin, DECOR)
	N.boxAt(m, "Monitor", x, v, DESK_HEIGHT + TRIM + 0.5, 0.06, 0.86, 0.44, 0, P.Fin, DECOR)
	N.boxAt(m, "Screen", x - side * 0.04, v, DESK_HEIGHT + TRIM + 0.5, 0.02, 0.82, 0.4, 0, P.Water, DECOR)
	F.surface(m, u, v - 0.26, 0, 0.52, 0.17, DESK_HEIGHT, DESK_HEIGHT + 0.021, P.Lacquer)
	F.lamp(m, u - side * 1.39, v, 0, 0.52, DESK_HEIGHT)
	F.chair(m, u, 38.8, 0, 0.7, 0.7, WOOL)
	F.sofa(m, side * s.sofaU, s.sofaV, toward, s.sofaWidth, s.sofaDepth, 2, LINEN)
	F.cabinet(m, side * 3.59, s.sofaV, away, 3.79, 0.63, 0.75)
	N.boxAt(m, "PresentationWall", side * 3.31, s.sofaV, 1.94, 0.22, 3.67, 1.95, 0, OAK)
	N.boxAt(m, "PresentationPanel", side * 3.44, s.sofaV, 1.94, 0.04, 3.39, 1.76, 0, P.Charcoal)
	F.cabinet(m, side * 5.64, r.v0 + 0.6, 0, 3.9, 0.76, COUNTER)
	F.cabinet(m, side * 9.63, 33.04, 0, 2.23, 0.56, 2.39)
	local call = N.model(m, "CallBooth")
	F.desk(call, side * 9.65, r.v0 + 0.71, 0, 1.86, 0.72, DESK_HEIGHT)
	F.chair(call, side * 9.65, r.v0 + 1.84, 180, 0.67, 0.66, WOOL)
	F.lamp(call, side * 10.26, r.v0 + 0.71, 0, 0.46, DESK_HEIGHT)
	pendant(m, u, 39, 0, 2.8, 2.75, r.ceiling)
	local cut = Kit.Residence
	curtains(
		m,
		side * (cut.StudioInner + cut.StudioOuter) / 2,
		Rooms.innerGlass[5][2] - 0.6,
		0,
		cut.StudioOuter - cut.StudioInner,
		r.ceiling
	)
end

local function utility(m: Instance, r: Room)
	local v = Plan.foldV
	local fold = F.cabinet(m, Plan.foldU, v, 0, 4, 0.78, COUNTER, P.Stone)
	for _, side in SIDES do
		local x = Plan.foldU + side * 0.54
		N.boxAt(fold, "Appliance", x, v + 0.45, 0.45, 1.025, 0.12, 0.88, 0, P.Stainless)
		N.tube(fold, "Gasket", x, v + 0.51, 0.41, x, v + 0.561, 0.41, 0.29, P.Fin, DECOR)
		N.tube(fold, "Drum", x, v + 0.561, 0.41, x, v + 0.58, 0.41, 0.245, P.Water, DECOR)
		N.boxAt(fold, "Control", x, v + 0.52, 0.8, 0.68, 0.02, 0.07, 0, P.Black, DECOR)
		local basket = side * 0.41 + 34.81
		N.boxAt(m, "Hamper", basket, v, 0.33, 0.68, 0.69, 0.66, 0, LINEN)
		for i = 1, 5 do
			N.boxAt(m, "Vent", basket, v + 0.357, i * 0.102, 0.49, 0.024, 0.035, 0, P.Fin, DECOR)
		end
	end
	local dry = r.v1 - 0.64
	F.cabinet(m, 30.76, dry, 180, 2.8, 0.72, 2.53)
	F.cabinet(m, 35.22, dry, 180, 1.34, 0.72, 2.53)
	N.tube(m, "DryingRail", 32.16, dry, 1.98, 34.55, dry, 1.98, 0.026, P.Brass, DECOR)
	for i = 1, 6 do
		local x = 32.48 + (i - 1) * 0.35
		N.tube(m, "Hanger", x, dry, 1.98, x, dry, 1.79, 0.014, P.Fin, DECOR)
		N.boxAt(m, "Linen", x, dry, 1.32, 0.12, 0.54, 0.94, 0, if i % 2 == 0 then WOOL else LINEN, DECOR)
	end
	pendant(m, Plan.foldU, v, 0, 3.25, 2.52, r.ceiling)
end

local FITOUT: { [string]: (Instance, Room) -> () } = table.freeze({
	P01 = entrance,
	P02 = living,
	P03 = breakfast,
	P04 = kitchen,
	P05 = bedroom,
	P06 = reading,
	P07 = foyer,
	P08 = dressing,
	P09 = dressing,
	P10 = bath,
	P11 = library,
	P12 = court,
	P13 = studio,
	P14 = studio,
	P15 = utility,
})

function Private.build(parent: Instance)
	for _, room in Rooms.list do
		local draw = FITOUT[room.id]
		if draw ~= nil then
			local chunk, flush = Kit.chunk(FURNISHINGS)
			draw(chunk, room)
			local detail = Details[room.id]
			if detail ~= nil then
				detail(N.model(chunk, DETAILS), room)
			end
			flush(Kit.folder(parent, room.id))
		end
	end
end

-- The writer supplies the installed Private folder and an empty backup.
-- Validate all targets first. Frame only the new pieces, once, before flush.
function Private.upgrade(parent: Instance, archive: Instance, onFrame: (Instance) -> ())
	assert(#archive:GetChildren() == 0, "ResidencePrivate: backup occupied")
	local changes: { { room: Room, target: Instance, removed: { Instance } } } = {}
	for _, room in Rooms.list do
		local id = room.id
		if Details[id] == nil then
			continue
		end
		local group = assert(parent:FindFirstChild(id), id)
		local target = assert(group:FindFirstChild(FURNISHINGS), id)
		assert(target:FindFirstChild(DETAILS) == nil, `ResidencePrivate: {id} already dressed`)
		local children = target:GetChildren()
		local names: { string } = {}
		for _, child in children do
			table.insert(names, child.Name)
		end
		local removed: { Instance } = {}
		for _, index in Plan.replacements(id, names) do
			table.insert(removed, children[index])
		end
		table.insert(changes, { room = room, target = target, removed = removed })
	end
	for _, change in changes do
		local room = change.room
		local chunk, flush = Kit.chunk(DETAILS)
		Details[room.id](chunk, room)
		onFrame(chunk)
		for _, item in change.removed do
			item.Parent = Kit.folder(archive, room.id)
		end
		flush(change.target)
	end
end

return table.freeze(Private)
