--!strict
-- Complete room additions, in construction space. Each drawing is shared by
-- a fresh fit-out and an in-place upgrade. Loose items rest on finished tops.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Decor = require("./ResidenceSocialDecor")
local Plan = require("./ResidencePrivatePlan")
local Rooms = require("./ResidenceRooms")
local P = N.P
local LINEN, WOOL, TEAL = P.OatmealLinen, P.CharcoalWool, P.TealVelvet
local SIDES = table.freeze({ -1, 1 })
local DECOR = table.freeze({ decor = true })
local TOP = Plan.deskHeight
local COUNTER = Plan.counter
local MAT = 0.008
type Room = Rooms.Room

local function books(m: Instance, u: number, v: number, yaw: number, base: number)
	local h = Decor.book(m, u, v, yaw, base, P.Oxblood)
	Decor.book(m, u, v, yaw + 8, h, TEAL)
end

-- A shallow ceramic bottle with a brass lip and an asymmetric spray.
local function branches(parent: Instance, u: number, v: number, h: number)
	local m = N.model(parent, "BranchVase")
	N.cylinder(m, "Foot", u, v, h, h + 0.025, 0.083, P.Fin, DECOR)
	N.cylinder(m, "Vessel", u, v, h + 0.025, h + 0.24, 0.113, P.Celadon, DECOR)
	N.cylinder(m, "Neck", u, v, h + 0.24, h + 0.31, 0.052, P.Celadon, DECOR)
	N.cylinder(m, "Lip", u, v, h + 0.31, h + 0.32, 0.056, P.Brass, DECOR)
	for i, yaw in { 10, 127, 209 } do
		local x, y = F.offset(u, v, yaw, 0.19, 0)
		local high = h + 0.52 + i * 0.08
		N.tube(m, "Twig", u, v, h + 0.32, x, y, high, 0.008, P.Bark, DECOR)
		N.boxAt(m, "Leaf", x, y, high, 0.16, 0.083, 0.03, yaw, P.Foliage, DECOR)
	end
end

local function living(m: Instance)
	local a = Plan.living
	Decor.rug(m, 54.35, 11.91, 0, 7.65, 7.2, WOOL, LINEN)
	Decor.sofa(m, a.u, a.v, 180, a.width, a.depth, a.places, LINEN)
	F.lamp(m, a.lampU, a.v, 0, 1.68, Decor.rugTop)
	local top = 0.55
	F.desk(m, a.endU, a.v, 0, a.endSize, a.endSize, top, P.Walnut)
	F.lamp(m, a.endU, a.v, 0, 0.65, top)
	books(m, a.tableU - 0.78, a.tableV + 0.08, -22, a.tableTop)
	branches(m, a.tableU + 0.78, a.tableV - 0.19, a.tableTop)
	Decor.rug(m, a.windowU - 0.55, a.windowV, 0, 2.52, 3.92, LINEN, TEAL)
	Decor.sofa(m, a.windowU, a.windowV, -90, a.windowWidth, a.windowDepth, 2, TEAL)
	F.lamp(m, a.windowU, a.windowTableV, 0, 0.55, a.windowTableTop)
end

local function breakfast(m: Instance)
	local b = Plan.breakfast
	for _, side in SIDES do
		for i = -1, 1 do
			local place = N.model(m, "BreakfastPlace")
			local u, v = b.u + i * b.pitch, b.v + side * b.settingOffset
			local h = TOP + MAT
			F.surface(place, u, v, 0, b.matWidth, b.matDepth, TOP, h, LINEN)
			N.cylinder(place, "Plate", u, v, h, h + 0.018, 0.134, P.Ceramic, DECOR)
			N.cylinder(place, "BowlFoot", u, v, h + 0.018, h + 0.038, 0.057, P.Fin, DECOR)
			N.cylinder(place, "RiceBowl", u, v, h + 0.038, h + 0.1, 0.089, P.Celadon, DECOR)
			N.cylinder(place, "Rim", u, v, h + 0.1, h + 0.11, 0.092, P.Ceramic, DECOR)
			for _, edge in SIDES do
				local x = u + side * 0.2 + edge * 0.015
				N.tube(place, "Chopstick", x, v - 0.114, h + MAT, x, v + 0.114, h + MAT, MAT, P.Walnut, DECOR)
			end
			Decor.tumbler(place, u - side * 0.21, v - side * 0.11, h)
		end
	end
	F.lamp(m, b.teaU + 0.53, b.teaV, 0, 0.46, COUNTER)
end

local function kitchen(m: Instance)
	local board = COUNTER + 0.038
	F.surface(m, 51.35, 21.7, 0, 0.92, 0.52, COUNTER, board, P.Walnut)
	for i = 0, 3 do
		local x = 51.06 + i * 0.19
		N.cylinder(
			m,
			"Seasoning",
			x,
			21.7,
			board,
			board + 0.128,
			0.079,
			if i % 2 == 0 then P.Ceramic else P.Celadon,
			DECOR
		)
		N.cylinder(m, "Lid", x, 21.7, board + 0.128, board + 0.15, 0.082, P.Oak, DECOR)
	end
	branches(m, 50.23, 21.58, COUNTER)
	for i = 0, 2 do
		local x = 53.91 + i * 0.23
		local neck = COUNTER + 0.24 + i * 0.044
		N.cylinder(m, "Oil", x, 24.34, COUNTER, neck, 0.077, P.BrownGlass, DECOR)
		N.cylinder(m, "Neck", x, 24.34, neck, neck + 0.09, 0.035, P.BrownGlass, DECOR)
		N.cylinder(m, "Stopper", x, 24.34, neck + 0.09, neck + 0.12, 0.038, P.Oak, DECOR)
	end
end

-- Raised quilt channels end at a turned-down cuff. The blanket follows
-- both long sides of the mattress, with a woven stripe above each hem.
local function bedding(m: Instance)
	local b = Plan.bed
	local function layer(
		label: string,
		t: number,
		d0: number,
		d1: number,
		w: number,
		h0: number,
		h1: number,
		cloth: N.Finish
	)
		local u, v = F.offset(b.u, b.v, b.yaw, t, -(d0 + d1) / 2)
		N.boxAt(m, label, u, v, (h0 + h1) / 2, w, d1 - d0, h1 - h0, b.yaw, cloth, DECOR)
	end
	local turn = b.head - 0.83
	local quilt = b.top + 0.105
	local shoulder = quilt - 0.022
	layer("Quilt", 0, b.foot, turn, b.width, b.top, shoulder, LINEN)
	local channels = 9
	local pitch = b.width / channels
	for i = 1, channels do
		local x = (i - (channels + 1) / 2) * pitch
		layer("Baffle", x, b.foot, turn - 0.18, pitch - MAT, shoulder, quilt, P.Fabric)
	end
	layer("TurnDown", 0, turn - 0.18, turn, b.width, shoulder, quilt + 0.038, P.Fabric)
	local front, back = b.foot + 0.07, b.foot + 0.61
	layer("Throw", 0, front, back, b.width, quilt, quilt + 0.035, TEAL)
	for _, side in SIDES do
		local x = side * (b.width / 2 + 0.016)
		layer("Drape", x, front, back, 0.032, 0.31, quilt + 0.035, TEAL)
		layer("Stripe", x, front, back, 0.032, 0.285, 0.31, LINEN)
		layer("Fringe", x, front, back, 0.032, 0.24, 0.285, TEAL)
		local centre = side * b.width / 4
		local p0, p1 = turn + 0.05, b.head - 0.06
		layer("Pillow", centre, p0, p1, 0.93, b.top, b.top + 0.09, LINEN)
		layer("Piping", centre, p0 - 0.01, p1 + 0.01, 0.95, b.top + 0.09, b.top + 0.109, WOOL)
		layer("PillowTop", centre, p0, p1, 0.93, b.top + 0.109, b.top + 0.19, P.Fabric)
		layer("Sham", centre, p0 + 0.24, p1, 0.86, b.top + 0.19, b.top + 0.37, LINEN)
		layer("Wing", side * (b.wing - 0.045), 7.02, 8, 0.09, 0, 1.55, P.Walnut)
		layer("WingPad", side * (b.wing - 0.12), 7.08, 7.85, 0.06, 0.34, 1.47, TEAL)
		layer("Cap", side * (b.wing - 0.045), 7.02, 8, 0.09, 1.55, 1.575, P.Brass)
	end
end

local function bedroom(m: Instance)
	local b = Plan.bed
	bedding(m)
	local u, v = F.offset(b.u, b.v, b.yaw, 0, -(b.foot + b.head) / 2)
	Decor.rug(m, u, v, b.yaw, 2 * b.wing, b.length, LINEN, TEAL)
	for _, side in SIDES do
		local x, y = F.offset(b.u, b.v, b.yaw, side * b.tableT, -b.chairD)
		local top = 0.48
		F.desk(m, x, y, b.yaw, b.tableSize, b.tableSize, top, P.Walnut)
		F.lamp(m, x, y, 0, 0.54, top)
		x, y = F.offset(b.u, b.v, b.yaw, side * 1.62, -b.consoleD)
		books(m, x, y, b.yaw, b.consoleTop)
	end
end

local function reading(m: Instance)
	Decor.rug(m, 61.13, 28.57, 0, 3.5, 5.32, LINEN, WOOL)
	local couch = Plan.reading
	Decor.dress(m, couch.u, couch.v, 0, couch.w, couch.d, 2, WOOL)
	books(m, 60.31, couch.cabinetV, 0, couch.cabinetTop)
	branches(m, 62.02, couch.cabinetV, couch.cabinetTop)
end

local function library(m: Instance)
	Decor.rug(m, 22.08, 27.31, 0, 6.5, 4.66, WOOL, TEAL)
	local couch = Plan.library
	Decor.dress(m, couch.u, couch.v, 180, couch.w, couch.d, 2, LINEN)
	books(m, couch.deskU, 28.55, -71, TOP)
	local h = TOP + MAT
	F.surface(m, 27.13, 29.24, 0, 0.51, 0.61, TOP, h, P.CognacLeather)
	F.surface(m, 27.16, 29.26, 0, 0.33, 0.43, h, h + MAT, P.Ceramic)
	N.tube(m, "Pen", 26.93, 29.18, h + MAT, 26.93, 29.37, h + MAT, MAT, P.Brass, DECOR)
end

local function dressing(m: Instance, r: Room)
	local v = (r.v0 + r.v1) / 2
	local h = COUNTER + 0.04
	F.surface(m, 22.15, v, 0, 0.9, 0.49, COUNTER, h, P.CognacLeather)
	for i = 0, 2 do
		local x = 21.91 + i * 0.24
		local top = h + 0.1 + i * 0.042
		N.cylinder(m, "Flacon", x, v, h, top, 0.071, if i == 0 then P.Celadon else P.SmokedBronze, DECOR)
		N.cylinder(m, "Collar", x, v, top, top + 0.026, 0.038, P.Brass, DECOR)
		N.cylinder(m, "Cap", x, v, top + 0.026, top + 0.07, 0.05, P.Walnut, DECOR)
	end
	F.lamp(m, 23.45, v, 0, 0.52, COUNTER)
end

local function linens(m: Instance, u: number, v: number, h: number)
	local thickness = 0.051
	for i = 1, 4 do
		local top = h + thickness
		local finish = if i % 2 == 0 then LINEN else WOOL
		F.surface(m, u, v, 0, 0.49, 0.35, h, top, finish)
		N.tube(
			m,
			"Fold",
			u - 0.245,
			v + 0.175,
			(h + top) / 2,
			u + 0.245,
			v + 0.175,
			(h + top) / 2,
			thickness / 2,
			finish,
			DECOR
		)
		h = top
	end
end

-- The studio strip between keyboard and window carries either swatches
-- with drawing pencils or a mixer with staggered faders and brass caps.
local function tools(m: Instance, u: number, v: number, drawing: boolean)
	local base = TOP + MAT
	local h = base + MAT
	F.surface(m, u, v, 0, 1.18, 0.4, TOP, base, P.CognacLeather)
	F.surface(m, u, v, 0, 1.06, 0.34, base, h, if drawing then P.Ceramic else P.Fin)
	for i, colour in { P.Walnut, P.Oxblood, TEAL, LINEN, WOOL, P.Oak } do
		local x = u + (i - 3.5) * 0.17
		if drawing then
			F.surface(m, x, v + 0.045, 0, 0.14, 0.16, h, h + MAT, colour)
			N.tube(m, "Pencil", x - 0.071, v - 0.08, h + MAT, x + 0.071, v - 0.08, h + MAT, MAT, P.Oak, DECOR)
		else
			F.surface(m, x, v, 0, 0.035, 0.27, h, h + MAT, P.Lacquer)
			F.surface(m, x, v + (i % 4 - 1.5) * 0.057, 0, 0.092, 0.038, h + MAT, h + MAT + 0.035, P.Brass)
		end
	end
end

local function studio(m: Instance, r: Room)
	local s = Plan.studio
	local u = (r.u0 + r.u1) / 2
	local side = math.sign(u)
	tools(m, u, s.deskV + 0.19, r == Rooms.byId.P13)
	Decor.dress(m, side * s.sofaU, s.sofaV, side * 90, s.sofaWidth, s.sofaDepth, 2, LINEN)
	Decor.rug(m, u, s.sofaV, 0, 5.15, 3.74, LINEN, TEAL)
	local top = 0.44
	F.desk(m, u, s.sofaV, 90, 1.65, 0.76, top, P.Walnut)
	books(m, u, s.sofaV - 0.42, 67, top)
	Decor.tumbler(m, u, s.sofaV + 0.47, top)
	-- Pair at the window, clear of the desk and the curtain pockets.
	local v = s.meetingV
	Decor.rug(m, u, v, 0, 4.38, 2.54, WOOL, LINEN)
	for _, sign in SIDES do
		F.chair(m, u + sign * s.chairOffset, v, sign * s.chairYaw, s.chairSize, s.chairSize, TEAL)
	end
	F.desk(m, u, v, 0, s.tableSize, s.tableSize, top, P.BlackStone)
	F.lamp(m, u, v, 0, 0.49, top)
	branches(m, side * 4.31, r.v0 + 0.6, COUNTER)
	books(m, side * 6.7, r.v0 + 0.6, 15, COUNTER)
end

local DETAILS: { [string]: (Instance, Room) -> () } = {
	P02 = living,
	P03 = breakfast,
	P04 = kitchen,
	P05 = bedroom,
	P06 = reading,
	P08 = dressing,
	P09 = dressing,
	P10 = function(m, r)
		for _, side in SIDES do
			linens(m, if side < 0 then r.u0 + 0.6 else r.u1 - 0.6, 40.64, Plan.vanityTop)
		end
	end,
	P11 = library,
	P13 = studio,
	P14 = studio,
	P15 = function(m)
		for _, side in SIDES do
			linens(m, Plan.foldU + side * 1.35, Plan.foldV, COUNTER)
		end
	end,
}
return table.freeze(DETAILS)
