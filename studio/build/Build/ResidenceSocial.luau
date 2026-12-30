--!strict
-- Edit-only R031 social and outward rooms. One folder per allocation.
-- Metres in the upper GUST frame. Dimensions here are furniture and fixture
-- schedules. Rooms supplies the enclosing walls and ceiling datum.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local F = require("./ResidenceFurniture")
local Wet = require("./ResidencePlumbing")

local Kit, P = N.Kit, N.P
local SIDES = table.freeze({ -1, 1 })
local DECOR = table.freeze({ decor = true })
local WALL = Rooms.wall / 2
local COUNTER = 0.92
local TABLE = 0.76
local SHADE = 0.12
local LIGHT = table.freeze({ task = "Trough", display = "CaseGlow", wash = "RaftDown" })

type Room = Rooms.Room

-- A recessed diffuser and bronze housing. Short pendants stay over furniture,
-- while circulation and display washes sit against the room ceiling.
local function strip(p: Instance, r: Room, u: number, v: number, yaw: number, width: number, drop: number, kind: string)
	local h = r.ceiling - drop
	if drop > 0 then
		for _, side in SIDES do
			local x, y = F.offset(u, v, yaw, side * width * 0.36, 0)
			N.cylinder(p, "Suspension", x, y, h, r.ceiling, 0.015, P.Fin, DECOR)
		end
	end
	F.surface(p, u, v, yaw, width, 0.24, h - SHADE, h, P.Fin)
	local lens = F.surface(p, u, v, yaw, width - 0.08, 0.17, h - SHADE - 0.02, h - SHADE, P.Glow)
	Kit.light(lens, kind)
end

local function carpet(p: Instance, u: number, v: number, yaw: number, width: number, depth: number)
	F.surface(p, u, v, yaw, width, depth, 0, 0.012, P.CharcoalWool)
	F.surface(p, u, v, yaw, width - 0.24, depth - 0.24, 0.012, 0.021, P.OatmealLinen)
end

local function lowTable(p: Instance, u: number, v: number, radius: number)
	local m = N.model(p, "DrumTable")
	N.cylinder(m, "Foot", u, v, 0, 0.05, radius * 0.64, P.Fin)
	N.cylinder(m, "Drum", u, v, 0.05, 0.37, radius * 0.58, P.Oak)
	N.cylinder(m, "Rim", u, v, 0.37, 0.39, radius, P.Brass)
	N.cylinder(m, "Slab", u, v, 0.39, 0.45, radius, P.BlackStone)
end

-- Thrown celadon vessels on sideboards, and in the project room vitrines.
local function vase(p: Instance, u: number, v: number, h: number, size: number)
	local m = N.model(p, "Celadon")
	local base = h
	for _, band in { { 0.12, 0.21 }, { 0.68, 0.34 }, { 0.81, 0.26 }, { 1, 0.14 } } do
		local top = h + size * band[1]
		N.cylinder(m, "Band", u, v, base, top, size * band[2], P.Celadon, DECOR)
		base = top
	end
	N.cylinder(m, "Mouth", u, v, base, base + 0.01, size * 0.105, P.Hood, DECOR)
end

local function loggia(p: Instance, r: Room)
	-- Leave the ceremonial axis unobstructed between the islands up to the sill.
	local u, v = r.u1 - 6, (r.v0 + r.v1) / 2
	local sill = r.u1 - 0.85
	N.box(p, "ObservationLedge", sill - 0.35, v - 4.5, 0, sill + 0.35, v + 4.5, 0.39, P.BlackStone)
	for _, side in SIDES do
		local y = v + side * 4.95
		lowTable(p, u, y, 0.47)
		F.sofa(p, u - 1.68, y, -90 - side * 15, 2.15, 0.98, 2, P.OatmealLinen)
		F.chair(p, u + 1.4, y, 90 + side * 18, 0.94, 0.94, P.CognacLeather)
		F.lamp(p, u, y + side * 1.12, 0, 1.3)
		F.planter(p, sill - 0.8, y + side * 0.55, 0, 0.52, 1.34)
		strip(p, r, u, y + side * 1.5, 0, 5.6, 0, LIGHT.wash)
	end
end

local function vanity(p: Instance, u: number, v: number, yaw: number)
	local m = N.model(p, "Vanity")
	local h = 0.84
	F.cabinet(m, u, v, yaw, 1.58, 0.65, h, P.Oak)
	local a, b = F.offset(u, v, yaw, 0, 0.055)
	Wet.basin(m, a, b, h, yaw)
	local x, y = F.offset(u, v, yaw, 0, -0.29)
	F.surface(m, x, y, yaw, 1.45, 0.045, h, 2.22, P.Fin)
	x, y = F.offset(u, v, yaw, 0, -0.25)
	F.surface(m, x, y, yaw, 1.31, 0.035, 1.11, 2.15, P.Stainless)
	x, y = F.offset(u, v, yaw, 0, -0.21)
	local lens = F.surface(m, x, y, yaw, 1.15, 0.14, 2.22, 2.28, P.Glow)
	Kit.light(lens, LIGHT.display)
end

local function powder(p: Instance, r: Room)
	-- Offset each basin from the side-lobby opening and face the WC along U.
	for _, side in SIDES do
		local v = (r.v0 + r.v1) / 2 + side
		Wet.WC(p, r.u0 + WALL + 0.36, v, -90)
		vanity(p, r.u0 + 3.35, v + side * (1 - WALL - 0.325), if side > 0 then 180 else 0)
		strip(p, r, r.u0 + 2, v, 0, 1.28, 0, LIGHT.wash)
	end
	strip(p, r, r.u1 - 1.25, (r.v0 + r.v1) / 2, 90, 1.8, 0, LIGHT.wash)
end

local function coats(p: Instance, r: Room)
	local u = (r.u0 + r.u1) / 2
	F.cabinet(p, u, r.v0 + WALL + 0.35, 0, 2.54, 0.7, 2.35, P.Oak)
	F.bench(p, r.u1 - 0.54, r.v0 + 1.88, 90, 1.55, 0.7, 2, P.CognacLeather)
	strip(p, r, u, r.v0 + 1.5, 0, 1.8, 0, LIGHT.task)
end

local function salon(p: Instance, r: Room)
	-- R031 salon centre. Two faces of four and paired return chairs, then
	-- a separate window pair. The arrival from the west fans out behind them.
	local u, v = r.u0 + 6.9, r.v0 + 9.2
	carpet(p, u, v, 0, 8.4, 7)
	F.desk(p, u, v, 0, 2.7, 1.5, 0.42, P.BlackStone)
	for _, side in SIDES do
		local y = v + side * 2.28
		F.sofa(p, u, y, if side > 0 then 180 else 0, 4.2, 1.15, 4, P.TealVelvet)
		F.chair(p, u - 2.96, v + side * 0.84, -90 - side * 16, 1.08, 1.05, P.CognacLeather)
		F.chair(p, u + 5.68, v + side * 1.41, -90 - side * 52, 1, 1.1, P.OatmealLinen)
		F.lamp(p, u + 2.75, y, 0, 1.52)
		strip(p, r, u, y, 0, 4.2, 0, LIGHT.wash)
		F.planter(p, u + 6.2, v + side * 5.96, 0, 0.76, 2.08)
	end
	lowTable(p, u + 6.14, v, 0.53)
	F.cabinet(p, u, r.v1 - 0.54, 180, 5.6, 0.8, COUNTER, P.Oak)
	vase(p, u + 1.8, r.v1 - 0.54, COUNTER, 0.72)
	vase(p, u + 1.28, r.v1 - 0.54, COUNTER, 0.4)
	strip(p, r, u, r.v1 - 1.2, 0, 4.4, 0, LIGHT.task)
end

local function dining(p: Instance, r: Room)
	-- R031 draw_dining. The rug, slab, seats and pendant all share the chamfer axis.
	local u, v, yaw = r.u0 + 8.3, r.v1 - 10.2, 45
	local length, width = 4.2, 1.25
	carpet(p, u, v, yaw, 7.6, 4.9)
	F.desk(p, u, v, yaw, length, width, TABLE, P.Oak)
	strip(p, r, u, v, yaw, length - 0.6, r.ceiling - 2.28, LIGHT.task)
	for _, side in SIDES do
		for place = -2, 2 do
			local x, y = F.offset(u, v, yaw, place * 0.85, side * 1.1)
			F.chair(p, x, y, if side > 0 then yaw + 180 else yaw, 0.62, 0.64, P.OatmealLinen)
		end
		local x, y = F.offset(u, v, yaw, side * (length / 2 + 0.55), 0)
		F.chair(p, x, y, yaw + side * 90, 0.65, 0.65, P.CognacLeather)
		x, y = F.offset(u, v, yaw, side * 0.63, 0)
		vase(p, x, y, TABLE, 0.26)
		x, y = F.offset(u, v, yaw, side * 3.7, 0)
		strip(p, r, x, y, yaw + 90, 2.8, 0, LIGHT.wash)
	end
	local hutch = r.u0 + 0.55
	F.cabinet(p, hutch, v - 2, -90, 4.4, 0.78, COUNTER, P.Oak)
	F.lamp(p, hutch, v - 3.44, 0, 0.68, COUNTER)
	strip(p, r, hutch + 0.62, v - 2, 90, 3.9, 0, LIGHT.wash)
end

local function bar(p: Instance, r: Room)
	-- The west counter is offset toward the stools for a serving aisle.
	-- Keep the two approaches at the south end clear of the lounge.
	local u, v, length = r.u0 + 2.16, r.v0 + 6.2, 4.2
	local m = N.model(p, "CocktailCounter")
	F.cabinet(m, u, v, 90, length - 0.24, 0.65, 1, P.Oak)
	N.boxAt(m, "Onyx", u, v, 1.04, 0.99, length, 0.08, 0, P.PolishedBlack)
	N.tube(m, "FootRail", u + 0.57, v - 1.85, 0.19, u + 0.57, v + 1.85, 0.19, 0.035, P.Brass, DECOR)
	for _, side in SIDES do
		local y = v + side * 1.75
		N.tube(m, "Bracket", u + 0.325, y, 0.19, u + 0.57, y, 0.19, 0.025, P.Brass, DECOR)
	end
	for i = 1, 4 do
		F.stool(p, u + 1, v + i - 2.5, 90, 0.58, 0.58, 0.76, P.CognacLeather)
	end
	local wall = r.u0 + WALL
	F.cabinet(m, wall + 0.22, v, -90, length, 0.44, COUNTER, P.BlackStone)
	N.box(m, "BronzeBack", wall, v - 2.1, COUNTER, wall + 0.05, v + 2.1, 2.7, P.SmokedBronze, DECOR)
	for _, h in { COUNTER + 0.58, COUNTER + 1.16, COUNTER + 1.74 } do
		local shelf = F.surface(m, wall + 0.24, v, 90, length, 0.38, h - 0.045, h, P.Glow)
		Kit.light(shelf, LIGHT.display)
		for j = -3, 3 do
			local y, x = v + j * 0.5, wall + 0.23
			local finish = if j % 2 == 0 then P.BrownGlass else P.SojuGlass
			local shoulder = h - 0.32
			N.cylinder(m, "Decanter", x, y, h - 0.58, shoulder, 0.08, finish, DECOR)
			N.cylinder(m, "Neck", x, y, shoulder, shoulder + 0.11, 0.035, finish, DECOR)
		end
	end
	strip(p, r, u, v, 90, length, 0.7, LIGHT.task)
	local x, y = (r.u0 + r.u1) / 2, r.v1 - 3.13
	carpet(p, x, y, 12, 4.95, 4.4)
	for _, side in SIDES do
		local a, b = F.offset(x, y, 12, 0, side * 1.42)
		F.sofa(p, a, b, if side > 0 then 192 else 12, 3, 0.94, 3, P.Oxblood)
		F.lamp(p, x + side * 2.52, y, 0, 1.36)
	end
	lowTable(p, x, y, 0.65)
	strip(p, r, x, y, 12, 2.75, 0, LIGHT.wash)
end

local function cinema(p: Instance, r: Room)
	-- Six seats share a flat floor. A dog-leg beside the nearer row shields
	-- the screen from the open gallery, and a free cross-aisle serves the rear.
	local u, face = (r.u0 + r.u1) / 2, r.v1 - 1
	local m = N.model(p, "AcousticWall")
	N.box(m, "Baffle", u - 3.28, face, 0, u + 3.28, face + 0.44, r.ceiling, P.Black)
	N.box(m, "Screen", u - 2.49, face - 0.04, 0.58, u + 2.49, face, 2.84, P.Charcoal, DECOR)
	for _, side in SIDES do
		local x = u + side * 2.89
		F.surface(m, x, face - 0.05, 0, 0.48, 0.1, 0.49, 2.9, P.CharcoalWool)
		local edge = u + side * ((r.u1 - r.u0) / 2 - WALL - 0.1)
		for _, offset in { 1.55, 6.89 } do
			for i = -2, 2 do
				F.surface(m, edge, face - offset + i * 0.49, 90, 0.46, 0.2, 0.18, 3.31, P.CharcoalWool)
			end
			local lens = F.surface(m, edge, face - offset, 90, 2.42, 0.2, 0.145, 0.18, P.Glow)
			Kit.light(lens, LIGHT.display)
		end
	end
	local aisle = r.u1 - Rooms.doorMin - WALL
	N.boxAt(m, "SoundScreen", aisle, face - 3.78, 1.43, 0.12, 2.34, 2.86, 0, P.Oak)
	carpet(p, u - 0.58, face - 4.84, 0, 4.78, 6.48)
	local crest = (Kit.Plan.SEAT_Z + Kit.Detail.STOOL_BACK_H) * N.MetresPerStud
	for _, y in { face - 3.8, face - 6.71 } do
		for i = -1, 1 do
			local x = u - 0.58 + i * 1.56
			F.chair(p, x, y, 0, 1.15, 1.15, P.ClubLeather)
			F.surface(p, x, y - 0.5, 0, 0.89, 0.15, crest, 1.13, P.CharcoalWool)
		end
	end
end

local function induction(p: Instance, r: Room, u: number, v: number)
	local m = N.model(p, "Induction")
	F.surface(m, u, v, 0, 1.5, 0.68, COUNTER, COUNTER + 0.025, P.PolishedBlack)
	for i = -1, 1 do
		for _, side in SIDES do
			local x, y = u + i * 0.45, v + side * 0.153
			N.cylinder(m, "Ring", x, y, COUNTER + 0.025, COUNTER + 0.035, 0.133, P.Fin, DECOR)
			N.cylinder(m, "Zone", x, y, COUNTER + 0.035, COUNTER + 0.045, 0.114, P.Hood, DECOR)
		end
	end
	F.surface(m, u, v, 0, 1.18, 0.59, 2.22, r.ceiling, P.Stainless)
	F.surface(m, u, v, 0, 1.92, 0.94, 2.1, 2.22, P.Fin)
	local grill = F.surface(m, u, v, 0, 1.68, 0.7, 2.06, 2.1, P.Grate)
	Kit.light(grill, LIGHT.display)
end

local function chiller(p: Instance, u: number, v: number)
	local m = N.model(p, "ColdStore")
	N.boxAt(m, "Cooler", u, v, 1.08, 1.57, 0.72, 2.16, 0, P.Fin)
	for _, side in SIDES do
		F.surface(m, u + side * 0.39, v + 0.39, 0, 0.76, 0.06, 0.13, 2.05, P.Stainless)
		F.surface(m, u + side * 0.09, v + 0.46, 0, 0.04, 0.08, 0.81, 1.69, P.Fin)
	end
	F.surface(m, u, v + 0.38, 0, 1.49, 0.04, 2.07, 2.14, P.Grate)
end

local function trolley(p: Instance, u: number, v: number)
	local m = N.model(p, "ServingCart")
	for _, a in SIDES do
		for _, b in SIDES do
			local x, y = u + a * 0.49, v + b * 0.29
			N.tube(m, "Wheel", x - 0.025, y, 0.08, x + 0.025, y, 0.08, 0.08, P.Hood, DECOR)
			N.cylinder(m, "Post", x, y, 0.16, 0.94, 0.025, P.Stainless, DECOR)
		end
	end
	for _, h in { 0.22, 0.55, 0.9 } do
		F.surface(m, u, v, 0, 1.04, 0.64, h, h + 0.035, P.Stainless)
	end
	N.tube(m, "Handle", u + 0.49, v - 0.29, 0.94, u + 0.49, v + 0.29, 0.94, 0.025, P.Fin, DECOR)
end

-- The household stock sits on the joinery's actual shelf courses. Keep a
-- bay free for returns, and give the lidded jars less depth than the boxes.
local function stores(p: Instance, u: number, v: number, yaw: number, w: number, d: number, h: number, finish: N.Finish)
	local m = F.shelf(p, u, v, yaw, w, d, h, finish)
	local bays, rows, bay, rise = F.shelfLayout(w, h)
	local board = Kit.Detail.BOARD_T * N.MetresPerStud
	for i = 1, bays do
		local offset = (i - (bays + 1) / 2) * bay
		for j = 1, rows do
			local bottom = board + rise * (j - 1)
			local top = bottom + (rise - board) * 0.63
			if (i + j) % 3 == 0 then
				for _, side in SIDES do
					local x, y = F.offset(u, v, yaw, offset + side * bay * 0.17, d * 0.15)
					N.cylinder(m, "Jar", x, y, bottom, top, 0.125, P.Ceramic, DECOR)
					N.cylinder(m, "Lid", x, y, top, top + 0.024, 0.126, P.Oak, DECOR)
				end
			elseif i ~= bays then
				local x, y = F.offset(u, v, yaw, offset, board / 2)
				F.surface(m, x, y, yaw, bay * 0.78, d * 0.77, bottom, top, P.OatmealLinen)
				F.surface(m, x, y, yaw, bay * 0.81, d * 0.8, top, top + 0.04, P.Fin)
			end
		end
	end
end

local function kitchen(p: Instance, r: Room)
	-- The full-width counter on the sheet crosses the service doorway.
	-- End both runs outside the jambs. The island keeps both ends open.
	local u, v = r.u1 - 5.5, r.v0 + 3.5
	local back = r.v0 + 0.63
	F.cabinet(p, u - 2.78, back, 0, 4.76, 0.81, COUNTER, P.Oak)
	F.cabinet(p, r.u1 - 1.79, back, 0, 2.8, 0.81, COUNTER, P.Stainless)
	induction(p, r, u - 2, back)
	Wet.basin(p, r.u1 - 1.79, back, COUNTER, 0)
	F.cabinet(p, u, v, 0, 3.8, 1.25, COUNTER, P.Oak)
	strip(p, r, u, v, 0, 3.4, 0.81, LIGHT.task)
	strip(p, r, r.u1 - 1.8, back, 0, 2.6, 0, LIGHT.task)
	local staging = r.u0 + 3.1
	chiller(p, r.u0 + 1.33, back)
	F.cabinet(p, staging + 0.91, back, 0, 3.35, 0.81, COUNTER, P.Stainless)
	stores(p, staging + 0.54, r.v1 - 0.5, 180, 5.6, 0.65, 2.3, P.Oak)
	for _, side in SIDES do
		trolley(p, staging + side * 0.84, v - 0.22)
	end
	strip(p, r, staging, v, 0, 4.84, 0, LIGHT.task)
end

local function scullery(p: Instance, r: Room)
	local u, v = r.u1 - 0.65, (r.v0 + r.v1) / 2
	local m = N.model(p, "WashLine")
	F.cabinet(m, u, v, 90, 6.8, 0.86, COUNTER, P.Stainless)
	for _, side in SIDES do
		Wet.basin(m, u, v + side * 0.37, COUNTER, 90)
	end
	for i = 0, 12 do
		local y = v - 1.42 - i * 0.115
		F.surface(m, u, y, 0, 0.61, 0.045, COUNTER, COUNTER + 0.12, P.Fin)
	end
	F.surface(m, u - 0.61, v, 90, 2.3, 0.14, 0, 0.018, P.Grate)
	strip(m, r, u, v, 90, 6, 0, LIGHT.task)
	F.cabinet(p, r.u0 + 0.57, v, -90, 6.7, 0.74, 2.33, P.Oak)
	stores(p, (r.u0 + r.u1) / 2, r.v0 + 0.55, 0, 4.4, 0.69, 2.21, P.Stainless)
	trolley(p, r.u0 + 2.1, v - 1.6)
	strip(p, r, r.u0 + 2, v, 90, 4.7, 0, LIGHT.wash)
end

local function pantry(p: Instance, r: Room)
	local v = (r.v0 + r.v1) / 2
	F.cabinet(p, r.u0 + 0.58, v, -90, 6.87, 0.72, 2.35, P.Oak)
	chiller(p, r.u1 - 2.76, r.v0 + 0.65)
	stores(p, r.u1 - 0.59, v, 90, 6.64, 0.7, 2.31, P.Oak)
	F.cabinet(p, r.u1 - 2.9, r.v1 - 0.56, 180, 2.82, 0.76, COUNTER, P.BlackStone)
	stores(p, r.u1 - 3.74, v, 90, 3.75, 0.71, 1.83, P.Oak)
	strip(p, r, r.u0 + 2.63, v, 90, 5.4, 0, LIGHT.task)
	strip(p, r, r.u1 - 2.21, v, 90, 4, 0, LIGHT.task)
end

local function guestBed(p: Instance, u: number, v: number)
	local m = N.model(p, "GuestBed")
	carpet(m, u, v, 0, 3.85, 2.68)
	N.boxAt(m, "Toe", u, v, 0.11, 1.95, 1.83, 0.22, 0, P.Fin)
	N.boxAt(m, "Platform", u, v, 0.26, 2.2, 2, 0.08, 0, P.Oak)
	N.boxAt(m, "Mattress", u, v, 0.42, 2.19, 1.99, 0.24, 0, P.OatmealLinen)
	F.surface(m, u - 0.31, v, 0, 1.58, 2.04, 0.54, 0.61, P.Fabric)
	F.surface(m, u - 0.8, v, 0, 0.43, 2.06, 0.61, 0.645, P.TealVelvet)
	N.boxAt(m, "Headboard", u + 1.25, v, 0.63, 0.3, 2.6, 1.26, 0, P.Oak)
	for _, side in SIDES do
		F.surface(m, u + 0.8, v + side * 0.49, 0, 0.51, 0.85, 0.54, 0.69, P.Fabric)
		F.surface(m, u + 1.08, v + side * 0.63, 0, 0.04, 1.23, 0.7, 1.2, P.OatmealLinen)
		local y = v + side * 1.77
		F.cabinet(m, u + 0.95, y, 90, 0.74, 0.68, 0.54, P.Oak)
		F.lamp(m, u + 0.95, y, 0, 0.53, 0.54)
	end
end

local function guest(p: Instance, r: Room)
	-- Room-fitouts sheet uses the SW corner as its local origin. Keep a
	-- clear line across the vestibule between dressing and bathroom.
	local x, y = r.u0, r.v0
	guestBed(p, x + 3.7, y + 9)
	F.desk(p, x + 3.7, r.v1 - 0.58, 180, 2.12, 0.8, TABLE, P.Oak)
	F.chair(p, x + 3.7, r.v1 - 1.44, 0, 0.65, 0.65, P.CognacLeather)
	F.lamp(p, x + 4.46, r.v1 - 0.58, 0, 0.46, TABLE)
	F.sofa(p, x + 2.6, y + 1.43, 0, 3.2, 0.93, 3, P.CharcoalWool)
	F.chair(p, x + 5.53, y + 2.9, 116, 0.9, 0.9, P.OatmealLinen)
	lowTable(p, x + 2.74, y + 2.98, 0.47)
	F.planter(p, x + 6.89, y + 1.05, 0, 0.48, 1.38)
	strip(p, r, x + 3, y + 2.77, 0, 3, 0, LIGHT.wash)
	strip(p, r, x + 1.52, y + 9, 90, 3.5, 0, LIGHT.wash)
	F.cabinet(p, x + 8.57, y + 2.5, -90, 4.05, 0.65, 2.55, P.Oak)
	F.bench(p, r.u1 - 0.83, y + 2.17, 90, 1.8, 0.68, 2, P.CognacLeather)
	strip(p, r, x + 10.24, y + 2.5, 90, 3.2, 0, LIGHT.task)
	strip(p, r, x + 10.24, y + 6, 0, 2.5, 0, LIGHT.wash)
	vanity(p, x + 10.94, r.v1 - WALL - 0.325, 180)
	Wet.WC(p, r.u1 - WALL - 0.36, y + 8.96, 90)
	local wall = x + 8 + WALL
	Wet.shower(p, wall, y + 11.19, -90)
	F.surface(p, wall + 0.84, y + 11.19, 0, 1.68, 1.83, 0, 0.038, P.Paving)
	F.surface(p, wall + 0.84, y + 10.26, 0, 1.68, 0.03, 0, 2.45, P.Glass)
	F.surface(p, wall + 0.84, y + 12.12, 0, 1.68, 0.03, 0, 2.45, P.Glass)
	F.surface(p, wall + 0.3, y + 11.19, 0, 0.1, 1.31, 0.038, 0.05, P.Grate)
	strip(p, r, x + 10.41, y + 10, 90, 3.6, 0, LIGHT.task)
end

local function vitrine(p: Instance, u: number, v: number)
	local m = N.model(p, "Vitrine")
	F.cabinet(m, u, v, 0, 1.95, 0.87, COUNTER, P.Oak)
	for _, side in SIDES do
		F.surface(m, u, v + side * 0.4, 0, 1.9, 0.025, COUNTER, 1.81, P.Glass)
		F.surface(m, u + side * 0.94, v, 0, 0.02, 0.775, COUNTER, 1.81, P.Glass)
		vase(m, u + side * 0.43, v, COUNTER, 0.48 + side * 0.11)
	end
	local lid = F.surface(m, u, v, 0, 1.95, 0.87, 1.81, 1.88, P.Fin)
	Kit.light(lid, LIGHT.display)
end

local function project(p: Instance, r: Room)
	-- Work stays in the broad northern bay. The display stands in the
	-- spur between the archive link and the open partition.
	local u, v = r.u1 - 5.45, r.v1 - 5.91
	F.desk(p, u, v, 0, 2.4, 1.4, TABLE, P.Oak)
	for _, side in SIDES do
		F.chair(p, u + side * 1.7, v, side * 90, 0.71, 0.7, P.CognacLeather)
		F.chair(p, u - side * 0.55, v + side * 1.24, if side > 0 then 180 else 0)
	end
	F.cabinet(p, u, r.v1 - 0.63, 180, 7.8, 0.84, 2.53, P.Oak)
	F.surface(p, r.u1 - WALL - 0.04, v, 90, 5.1, 0.08, 0.76, 2.86, P.OatmealLinen)
	strip(p, r, u, v, 0, 2.55, 0.97, LIGHT.task)
	strip(p, r, u, r.v1 - 1.71, 0, 6, 0, LIGHT.wash)
	local track = r.v0 + 5.21
	F.surface(p, u, track, 0, 9.86, 0.22, r.ceiling - 0.09, r.ceiling, P.Fin)
	for _, side in SIDES do
		F.surface(p, u + side * 4.04, track, 0, 1.78, 0.12, 0.05, r.ceiling - 0.09, P.SmokedBronze)
	end
	for _, x in { r.u0 + 1.74, r.u0 + 7.75, r.u1 - 2.05 } do
		vitrine(p, x, r.v0 + 2.82)
	end
	strip(p, r, r.u0 + 5.02, r.v0 + 2.82, 0, 8.2, 0, LIGHT.wash)
	strip(p, r, u, r.v0 + 2.82, 0, 6, 0, LIGHT.wash)
end

local function archive(p: Instance, r: Room)
	local u, v = (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2
	-- Unbroken trolley spine from the archive link into the packing bay,
	-- and a cross aisle at the east entry.
	for _, side in SIDES do
		local y = v + side * 3.77
		F.cabinet(p, r.u0 + 0.7, y, -90, 5.83, 0.9, 2.49, P.Oak)
		F.cabinet(p, r.u1 - 0.58, y, 90, 4.64, 0.75, 2.49, P.Paving)
		strip(p, r, u, y, 90, 4.9, 0, LIGHT.task)
	end
	F.desk(p, u, r.v0 + 2.85, 0, 2.44, 1.26, COUNTER, P.Stone)
	F.desk(p, r.u0 + 0.68, v, -90, 1.36, 0.73, TABLE, P.Oak)
	F.stool(p, r.u0 + 1.52, v, 90, 0.57, 0.57, Kit.Plan.SEAT_Z * N.MetresPerStud)
	F.lamp(p, r.u0 + 0.68, v - 0.47, 0, 0.55, TABLE)
	trolley(p, u + 1.65, r.v0 + 5.1)
end

local function winter(p: Instance, r: Room)
	-- The clipped winter room tapers northward. Set the viewing bench on
	-- the diagonal and leave both the middle and the east approach open.
	local u, v = r.u0, r.v0
	F.bench(p, u + 6.29, v + 6.62, 45, 3.4, 0.75, 4, P.OatmealLinen)
	F.planter(p, u + 2.02, v + 2.5, 0, 0.61, 1.48)
	F.planter(p, u + 10.72, v + 11, 0, 0.62, 1.69)
	for _, island in { { 4.95, 2.27 }, { 9.65, 7.58 } } do
		local x, y = u + island[1], v + island[2]
		lowTable(p, x, y, 0.45)
		for _, side in SIDES do
			F.chair(p, x + side * 1.44, y, side * 70, 0.96, 0.96, P.TealVelvet)
		end
		strip(p, r, x, y, 45, 2.95, 0, LIGHT.wash)
	end
end

local function collection(p: Instance, r: Room)
	local u, v = r.u0 + WALL, (r.v0 + r.v1) / 2
	F.bench(p, u + 5.4, v, 90, 3, 0.74, 4, P.OatmealLinen)
	F.cabinet(p, r.u1 - 0.37, r.v0 + 2.38, 90, 2.6, 0.41, 1.12, P.Oak)
	-- Three reliefs: a continuous wave sampled in bronze and stone,
	-- with a different crest captured in each frame.
	for i = -1, 1 do
		local m = N.model(p, "Tide")
		local y = v + i * 4.14
		F.surface(m, u + 0.037, y, 90, 3.05, 0.074, 0.72, 2.94, P.Fin)
		F.surface(m, u + 0.09, y, 90, 2.9, 0.032, 0.8, 2.86, P.Stone)
		for j = -6, 6 do
			local h = 1.69 + 0.55 * math.cos(j * 0.52 + i * 1.8)
			local finish = if j % 3 == 0 then P.Brass else P.BlackStone
			F.surface(m, u + 0.15, y + j * 0.21, 90, 0.165, 0.088, 0.9, h, finish)
		end
		strip(m, r, u + 0.72, y, 90, 2.82, 0, LIGHT.task)
	end
end

local FIT: { [string]: (Instance, Room) -> () } = table.freeze({
	A06 = loggia,
	A07 = powder,
	A07B = coats,
	S01 = salon,
	S02 = dining,
	S03 = bar,
	S04 = cinema,
	S05 = kitchen,
	S06 = scullery,
	S07 = pantry,
	Q01 = guest,
	Q02 = project,
	Q03 = archive,
	Q04 = winter,
	Q05 = collection,
})

local function build(parent: Instance)
	for _, room in Rooms.list do
		local fit = FIT[room.id]
		if fit ~= nil then
			fit(Kit.folder(parent, room.id), room)
		end
	end
end

return table.freeze({ build = build })
