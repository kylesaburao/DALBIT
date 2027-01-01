--!strict
-- Two dry tea settings and the paired daybeds on furnishing sheet 09.
-- The floor package supplies the flush timber inlays. Reserve the gap
-- between the daybeds, the pool edge and the full A1 collar walk.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Decor = require("./ResidenceSocialDecor")
local R = require("./Residence93")
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local W = require("./Residence93WellnessKit")
local Plan = require("./Residence93Plan")
local P, TRIM, SPA = N.P, W.trim, R.Room.Spa
local BED = table.freeze({ middle = -50.69, v = -35.16, width = 2.76, depth = 3.80, aisle = 2.16 })
local GAP = N.Kit.Detail.SEAM_W * N.MetresPerStud
local TOE = N.Kit.Detail.BASE_INSET * N.MetresPerStud

local function windowBay(parent: Instance)
	local m = N.model(parent, "TeaCourt")
	local u, top = -55.84, 0.88
	local bankV = Plan.rooms.Gym.v0 - 2.49
	C.case(m, u, bankV, 180, 5.2, 0.72, top, C.Stock.Tea)
	for i = 1, 4 do
		W.towel(m, u - 2.58 + i * 0.48, bankV, 0, top)
	end
	W.carafe(m, u + 0.8, bankV, top)
	Decor.tumbler(m, u + 1.12, bankV, top)
	A.lamp(m, SPA, u + 1.87, bankV, top, 0.68)
	for _, side in W.sides do
		F.planter(m, u + side * 3.16, bankV - 0.32, 0, 0.39, 1.8)
	end
	A.rug(m, u, -22.95, 6.5, 4.18)
	A.sofa(m, u, -21.94, 180, 3.69, 1.29, 3, P.OatmealLinen)
	for _, side in W.sides do
		A.chair(m, u + side * 2.32, -24.02, side * 38, 1.24, 1.12, P.TealVelvet)
	end
	local table = A.table(m, u, -23.61, 0, 2.26, 1.06)
	A.tea(table, 0.46, 0, A.low)
	Decor.book(m, u - 0.52, -23.6, 6, A.low, P.OatmealLinen)
end

local function daybed(parent: Instance, side: number)
	local m = N.model(parent, "Daybed")
	local w, d = BED.width, BED.depth
	local u, v = BED.middle + side * (w + BED.aisle) / 2, BED.v
	local t = A.at(m, u, v, 0)
	local upholstered = if side < 0 then P.OatmealLinen else P.TealVelvet
	local h = W.seatTop + 0.11
	local rail = h - N.Kit.Detail.CUSHION_T * N.MetresPerStud
	t.panel("RecessedToe", 0, 0, w - 2 * TOE, d - 2 * TOE, W.floor, rail - A.board, P.Fin)
	A.rounded(t, w, d, rail - A.board, rail, 0.18, P.Walnut)
	local places: { BasePart } = {}
	for _, hand in W.sides do
		local x, width = hand * w / 4, w / 2 - 2 * GAP
		-- Three contiguous pad lengths. A Seat occupies the middle cushion
		-- only, keeping both the wearable pillow end and the foot throw clear.
		local y, seatLength = -0.49, 0.78
		local headEnd, footStart = y - seatLength / 2, y + seatLength / 2
		local limit = d / 2 - 2 * GAP
		t.panel("HeadCushion", x, (headEnd - limit) / 2, width, limit + headEnd, rail, h, upholstered)
		t.panel("LegCushion", x, (footStart + limit) / 2, width, limit - footStart, rail, h, upholstered)
		table.insert(places, t.panel("Rest", x, y, width, seatLength, rail, h, upholstered, W.seat))
		t.panel("Pillow", x, -1.42, 1.09, 0.57, h, h + 0.18, P.OatmealLinen, TRIM)
		t.panel("Piping", x, -1.42, 1.12, 0.60, h + 0.18, h + 0.199, P.CognacLeather, TRIM)
		t.panel("PillowTop", x, -1.42, 1.07, 0.55, h + 0.199, h + 0.25, P.Fabric, TRIM)
		N.tube(
			m,
			"Bolster",
			u + x - 0.55,
			v - 0.96,
			h + 0.13,
			u + x + 0.55,
			v - 0.96,
			h + 0.13,
			0.13,
			P.OatmealLinen,
			TRIM
		)
	end
	R.pair(places[1], places[2], R.Pose.Recline)
	t.panel("Throw", 0, 1.37, w - 0.12, 0.61, h, h + GAP, P.Fabric, TRIM)
	for _, shift in { 1.52, 1.6 } do
		t.panel("Stripe", 0, shift, w - 0.12, GAP, h + GAP, h + GAP * 1.3, P.CognacLeather, TRIM)
	end
	local edge = side * (w / 2 + 0.27)
	t.panel("SidePlinth", edge, 0, 0.38, 3.1, W.floor, h - A.board, P.BlackStone)
	t.panel("Ledge", edge, 0, 0.54, 3.22, h - A.board, h, P.Oak)
	for i = 1, 3 do
		W.towel(m, u + edge, v + 1.15 - (i - 1) * 0.36, 0, h)
	end
	W.carafe(m, u + edge, v - 0.39, h)
	Decor.tumbler(m, u + edge, v - 0.71, h)
	A.lamp(m, SPA, u + edge, v - 1.25, h, 0.57)
	t.round("Bowl", edge, 1.44, h, h + 0.16, 0.16, P.Celadon)
	W.fern(m, u + edge, v + 1.44, 0, h + 0.16, 0.2)
	local light = t.panel("LowGlow", 0, -d / 2 + TOE / 2, w - 0.4, TOE, 0.1, 0.13, P.Glow, TRIM)
	W.wash(light, Enum.NormalId.Back, SPA)
end

local function evening(parent: Instance)
	local m = N.model(parent, "EveningTea")
	local u, v = -46.76, -40.99
	A.rug(m, -46.04, -41.62, 4.45, 3.82)
	A.sofa(m, -46.02, -42.81, 0, 4.08, 1.24, 4, P.TealVelvet)
	A.sofa(m, -44.65, -40.96, 90, 2.15, 1.25, 2, P.TealVelvet)
	local tray = A.table(m, u, v, 0, 2.08, 1.24)
	tray.round("TeaTray", 0, 0, A.low, A.low + GAP, 0.56, P.Lacquer)
	local base = A.low + GAP
	tray.round("Pot", 0, 0, base, base + 0.17, 0.153, P.Celadon)
	tray.round("Lid", 0, 0, base + 0.17, base + 0.21, 0.146, P.Ceramic)
	tray.round("Finial", 0, 0, base + 0.21, base + 0.26, 0.035, P.Brass)
	N.tube(m, "Spout", u + 0.1, v, base + 0.1, u + 0.26, v, base + 0.18, 0.035, P.Celadon, TRIM)
	for _, s in W.sides do
		for _, sign in W.sides do
			local x, y = s * 0.32, sign * 0.24
			tray.round("Saucer", x, y, base, base + 0.023, 0.105, P.Ceramic)
			tray.round("Cup", x, y, base + 0.023, base + 0.11, 0.07, P.Celadon)
			tray.round("Tea", x, y, base + 0.11, base + 0.12, 0.058, P.BrownGlass)
		end
	end
	local ledge = -48.36
	F.desk(m, ledge, v, -90, 1.78, 0.62, 0.8, P.Oak)
	W.carafe(m, ledge, v, 0.8)
	W.towel(m, ledge, v + 0.5, 0, 0.8)
	A.lamp(m, SPA, ledge, v - 0.57, 0.8, 0.56)
	A.lamp(m, SPA, -43.36, -42.07, 0, 1.51)
	F.planter(m, -43.08, -43.1, 0, 0.43, 1.74)
	F.planter(m, -48.53, -42.34, 0, 0.31, 1.25)
end

local function fernBed(parent: Instance)
	local m = N.model(parent, "FernBed")
	local t = A.at(m, -51.49, -39.78, -45)
	local width = 5.52
	t.panel("Plinth", 0, 0, width - 0.10, 0.45, W.floor, 0.15, P.Fin)
	t.panel("Tray", 0, 0, width, 0.63, 0.15, 0.43, P.Walnut)
	t.panel("Moss", 0, 0, width - 0.06, 0.57, 0.43, 0.47, P.Lawn, TRIM)
	for i = 1, 7 do
		local a, b = t.point((i - 4) * width / 7, 0)
		W.fern(m, a, b, t.yaw, 0.47, 0.39)
	end
end

local function build(parent: Instance)
	windowBay(parent)
	for _, side in W.sides do
		daybed(parent, side)
	end
	fernBed(parent)
	evening(parent)
end

return table.freeze({ build = build })
