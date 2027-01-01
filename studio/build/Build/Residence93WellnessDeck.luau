--!strict
-- Two dry tea settings and the paired daybeds on furnishing sheet 09.
-- The floor package supplies the flush timber inlays. Reserve the gap
-- between the daybeds, the pool edge and the full A1 collar walk.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
local Decor = require("./ResidenceSocialDecor").fitted
local R = require("./Residence93")
local Attr = require("./Residence93Names").Attr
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
	Form.rounded(m, "RecessedToe", u, v, w - 2 * TOE, d - 2 * TOE, W.floor, rail - A.board, 0, 0.16, P.Fin)
	A.rounded(t, w, d, rail - A.board, rail, 0.18, P.Walnut)
	local places: { BasePart } = {}
	for _, hand in W.sides do
		local x, width = hand * w / 4, w / 2 - 2 * GAP
		-- Three contiguous pad lengths. A Seat occupies the middle cushion
		-- only, keeping both the wearable pillow end and the foot throw clear.
		local y, seatLength = -0.49, 0.78
		local headEnd, footStart = y - seatLength / 2, y + seatLength / 2
		local limit = d / 2 - 2 * GAP
		local a = u + x
		Form.rounded(
			m,
			"HeadCushion",
			a,
			v + (headEnd - limit) / 2,
			width,
			limit + headEnd,
			rail,
			h,
			0,
			0.11,
			upholstered
		)
		Form.rounded(
			m,
			"LegCushion",
			a,
			v + (footStart + limit) / 2,
			width,
			limit - footStart,
			rail,
			h,
			0,
			0.11,
			upholstered
		)
		local rest = t.panel("Rest", x, y, width, seatLength, rail, h, upholstered, W.seat)
		W.pad(rest, 0.11, upholstered)
		rest:SetAttribute(Attr.LongPad, 0)
		table.insert(places, rest)
		-- Keep the neck cushion clear of the shoulders. The bolster sits
		-- behind the pillow, beyond one metre from the paired hip line.
		local pillow, roll = v - 1.325, v - 1.71
		Form.rounded(m, "Pillow", a, pillow, 1.09, 0.46, h, h + 0.11, 0, 0.19, P.OatmealLinen, TRIM)
		Form.rounded(m, "Piping", a, pillow, 1.12, 0.49, h + 0.11, h + 0.129, 0, 0.205, P.CognacLeather, TRIM)
		Form.rounded(m, "PillowTop", a, pillow, 1.07, 0.44, h + 0.129, h + 0.16, 0, 0.18, P.Fabric, TRIM)
		for _, endSign in W.sides do
			local cf = N.cf(a + endSign * 0.556, roll, h + 0.13) * CFrame.Angles(0, 0, math.pi / 2)
			W.ring(m, "BolsterWelt", cf, 0.13, 0.012, 0.028, P.CognacLeather)
		end
		N.tube(m, "Bolster", u + x - 0.55, roll, h + 0.13, u + x + 0.55, roll, h + 0.13, 0.13, P.OatmealLinen, TRIM)
	end
	R.pair(places[1], places[2], R.Pose.Recline)
	Form.rounded(m, "Throw", u, v + 1.37, w - 0.12, 0.61, h, h + GAP, 0, 0.05, P.Fabric, TRIM)
	for i = 1, 20 do
		local a = u + (i - 10.5) * (w - 0.22) / 20
		N.tube(m, "Tassel", a, v + 1.675, h + GAP / 2, a, v + 1.79, h + GAP / 2, GAP / 3, P.OatmealLinen, TRIM)
	end
	for _, shift in { 1.52, 1.6 } do
		t.panel("Stripe", 0, shift, w - 0.12, GAP, h + GAP, h + GAP * 1.3, P.CognacLeather, TRIM)
	end
	local edge = side * (w / 2 + 0.27)
	Form.rounded(m, "SidePlinth", u + edge, v, 0.38, 3.1, W.floor, h - A.board, 0, 0.12, P.BlackStone)
	Form.rounded(m, "Ledge", u + edge, v, 0.54, 3.22, h - A.board, h, 0, 0.16, P.Oak)
	for i = 1, 3 do
		W.towel(m, u + edge, v + 1.15 - (i - 1) * 0.36, 0, h)
	end
	W.carafe(m, u + edge, v - 0.39, h)
	Decor.tumbler(m, u + edge, v - 0.71, h)
	A.lamp(m, SPA, u + edge, v - 1.25, h, 0.57)
	Form.bowl(m, "Bowl", u + edge, v + 1.44, 0.32, 0.32, h, h + 0.16, 0, 0.16, GAP, P.Celadon, TRIM)
	t.round("Moss", edge, 1.44, h + GAP, h + 0.16, 0.16 - GAP, P.Lawn)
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
	W.ring(m, "TrayLip", N.cf(u, v, base + GAP / 2), 0.56, GAP, GAP / 2, P.Brass)
	tray.round("PotFoot", 0, 0, base, base + GAP, 0.115, P.Fin)
	Form.bowl(m, "Teapot", u, v, 0.306, 0.306, base + GAP, base + 0.17, 0, 0.153, GAP / 2, P.Celadon, TRIM)
	tray.round("Lid", 0, 0, base + 0.17, base + 0.21, 0.146, P.Ceramic)
	W.stone(m, "Finial", u, v, base + 0.24, 0.035, P.Brass)
	local handle = N.cf(u - 0.16, v, base + 0.112) * CFrame.Angles(math.pi / 2, 0, 0)
	W.ring(m, "PotHandle", handle, 0.084, 0.033, 0.021, P.Fin)
	N.tube(m, "Spout", u + 0.12, v, base + 0.1, u + 0.26, v, base + 0.18, 0.035, P.Celadon, TRIM)
	for _, s in W.sides do
		for _, sign in W.sides do
			local x, y = s * 0.32, sign * 0.24
			A.plate(tray, x, y, base, 0.105, GAP, P.Ceramic)
			A.cup(tray, x, y, base + GAP / 2, 0.07, 0.11, P.Celadon)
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
	local centreU, centreV = t.point(0, 0)
	Form.rounded(m, "Plinth", centreU, centreV, width - 0.10, 0.45, W.floor, 0.15, t.yaw, 0.19, P.Fin)
	Form.bowl(m, "Tray", centreU, centreV, width, 0.63, 0.15, 0.43, t.yaw, 0.25, GAP, P.Walnut, TRIM)
	Form.rounded(
		m,
		"Moss",
		centreU,
		centreV,
		width - 2 * GAP,
		0.63 - 2 * GAP,
		0.15 + GAP,
		0.47,
		t.yaw,
		0.25 - GAP,
		P.Lawn,
		TRIM
	)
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
