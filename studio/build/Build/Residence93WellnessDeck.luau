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
local D, S, BOARD = N.Kit.Detail, N.MetresPerStud, A.board
local COURT, EVENING, ARRIVAL = "TeaCourt", "EveningTea", "SpaArrival"
local BENCH, SOFA, CHAIR = "Bench", "Sofa", "Chair"
local TEA_U = -55.84
local CHANGE = "ChangingBays"

-- Eased oak slats over dark stretchers. The open joints across the
-- exposed foot of each lounger and the seat fronts drain onto the deck.
local function slats(t: A.Frame, w: number, d: number, rail: number)
	local reveal = GAP / 2
	local count = math.ceil(d / (4 * BOARD))
	local pitch = (d + reveal) / count
	for i = 1, count do
		local y = (i - (count + 1) / 2) * pitch
		A.edge(t, "DeckSlat", GAP, 0, y, w, pitch - reveal, rail - BOARD, rail, P.Oak)
	end
end

local function lounge(
	parent: Instance,
	name: string,
	u: number,
	v: number,
	yaw: number,
	w: number,
	d: number,
	n: number
)
	local arm = if name == SOFA then F.sofaArm(w, n) else 0
	local back = if name == BENCH then 0 elseif name == SOFA then D.SOFA_BACK_T * S else D.BACK_T * S
	local m, rail = F.padded(parent, name, u, v, yaw, w - 2 * arm, d, back, n, P.CognacLeather)
	A.seating(m, R.Pose.Sit)
	local t = A.at(m, u, v, yaw)
	slats(t, w, d, rail)
	local foot = D.SABOT_H * S
	local section = 2 * BOARD
	local rows = if n >= 3 then 3 else 2
	for i = 1, rows do
		local x = ((i - 1) / (rows - 1) - 0.5) * (w - 2 * TOE - section)
		A.edge(t, "Bearer", GAP, x, 0, section, d - 2 * TOE, rail - 2 * BOARD, rail - BOARD, P.Walnut)
		for _, sign in W.sides do
			local y = sign * (d / 2 - TOE - section / 2)
			A.edge(t, "Sabot", GAP, x, y, section, section, W.floor, foot, P.Brass)
			A.edge(t, "Leg", GAP, x, y, section, section, foot, rail - 2 * BOARD, P.Walnut)
		end
	end
	if back == 0 then
		return
	end
	local high = if name == SOFA then D.LOUNGE_BACK_H * S else W.seatTop + D.STOOL_BACK_H * S
	local rear = (BOARD - d) / 2
	for _, sign in W.sides do
		local x = sign * (w / 2 - math.max(arm, section) / 2)
		A.edge(t, "Stile", GAP / 2, x, rear, section, BOARD, rail, high, P.Walnut)
		if arm > 0 then
			local underside = D.SOFA_ARM_H * S - BOARD
			local span = d - 2 * back
			for _, hand in W.sides do
				A.edge(t, "ArmPost", GAP, x, hand * (span / 2 - TOE), section, section, rail, underside, P.Walnut)
			end
			A.edge(t, "ArmRail", TOE, x, 0, arm, span, underside, underside + BOARD, P.Oak)
		end
	end
	local count = if name == SOFA then 5 else 3
	local start = W.seatTop + GAP
	local pitch = (high - start + BOARD) / count
	for i = 1, count do
		local top = start + pitch * i - BOARD
		A.face(t, "BackSlat", GAP, 0, rear + BOARD, w, BOARD, top - pitch + BOARD, top, P.Oak)
	end
end

local function arrivalSeats(parent: Instance)
	lounge(parent, BENCH, -44.61, -7.09, 180, 2.26, 0.71, 2)
end

local function teaSeats(parent: Instance)
	lounge(parent, SOFA, TEA_U, -21.94, 180, 3.69, 1.29, 3)
	for _, side in W.sides do
		lounge(parent, CHAIR, TEA_U + side * 2.32, -24.02, side * 38, 1.24, 1.12, 1)
	end
end

local function eveningSeats(parent: Instance)
	lounge(parent, SOFA, -46.02, -42.81, 0, 4.08, 1.24, 4)
	lounge(parent, SOFA, -44.65, -40.96, 90, 2.15, 1.25, 2)
end

local function windowBay(parent: Instance)
	local m = N.model(parent, COURT)
	local u, top = TEA_U, 0.88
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
	teaSeats(m)
	local table = A.table(m, u, -23.61, 0, 2.26, 1.06)
	A.tea(table, 0.46, 0, A.low)
	Decor.book(m, u - 0.52, -23.6, 6, A.low, P.OatmealLinen)
end

local function daybed(parent: Instance, side: number)
	local m = N.model(parent, "Daybed")
	local w, d = BED.width, BED.depth
	local u, v = BED.middle + side * (w + BED.aisle) / 2, BED.v
	local t = A.at(m, u, v, 0)
	local upholstered = P.CognacLeather
	local h = W.seatTop + 0.11
	local rail = h - N.Kit.Detail.CUSHION_T * N.MetresPerStud
	Form.rounded(m, "RecessedToe", u, v, w - 2 * TOE, d - 2 * TOE, W.floor, rail - A.board, 0, 0.16, P.Fin)
	slats(t, w, d, rail)
	local places: { BasePart } = {}
	for _, hand in W.sides do
		local x, width = hand * w / 4, w / 2 - 2 * GAP
		-- Three contiguous pad lengths. A Seat occupies the middle cushion
		-- only. The slatted footboard extends beyond the leg cushion.
		local y, seatLength = -0.49, 0.78
		local headEnd, footStart = y - seatLength / 2, y + seatLength / 2
		local limit = d / 2 - 2 * GAP
		local foot = limit - 10 * BOARD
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
			v + (footStart + foot) / 2,
			width,
			foot - footStart,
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
		Form.rounded(m, "Pillow", a, pillow, 1.09, 0.46, h, h + 0.11, 0, 0.19, upholstered, TRIM)
		Form.rounded(m, "Piping", a, pillow, 1.12, 0.49, h + 0.11, h + 0.129, 0, 0.205, P.CognacLeather, TRIM)
		Form.rounded(m, "PillowTop", a, pillow, 1.07, 0.44, h + 0.129, h + 0.16, 0, 0.18, upholstered, TRIM)
		for _, endSign in W.sides do
			local cf = N.cf(a + endSign * 0.556, roll, h + 0.13) * CFrame.Angles(0, 0, math.pi / 2)
			W.ring(m, "BolsterWelt", cf, 0.13, 0.012, 0.028, P.CognacLeather)
		end
		N.tube(m, "Bolster", u + x - 0.55, roll, h + 0.13, u + x + 0.55, roll, h + 0.13, 0.13, upholstered, TRIM)
	end
	R.pair(places[1], places[2], R.Pose.Recline)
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
	local m = N.model(parent, EVENING)
	local u, v = -46.76, -40.99
	A.rug(m, -46.04, -41.62, 4.45, 3.82)
	eveningSeats(m)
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

local function beds(parent: Instance)
	for _, side in W.sides do
		daybed(parent, side)
	end
end

-- Flank the changing door on the deck side, leaving both its sensor and
-- pocket clear. The low shoe rack fits between the two pairs of feet.
local function changing(parent: Instance): Model
	local group = N.model(parent, CHANGE)
	local stool = N.model(group, "Footwear")
	local seatU, seatV, width, depth = -50.95, -24.24, 1.25, 0.58
	lounge(stool, BENCH, seatU, seatV, 180, width, depth, 1)
	local t = A.at(stool, seatU, seatV, 180)
	local span = width - 2 * TOE - 4 * BOARD
	for _, sign in W.sides do
		local v = sign * (depth / 2 - TOE - BOARD)
		A.edge(t, "RackRail", GAP / 2, 0, v, span, BOARD, GAP, GAP + BOARD / 2, P.Walnut, TRIM)
	end
	local pitch = span / 9
	for i = -4, 4 do
		A.edge(
			t,
			"ShoeSlat",
			GAP / 2,
			i * pitch,
			0,
			pitch - GAP,
			depth - 2 * TOE,
			GAP + BOARD / 2,
			GAP + BOARD,
			P.Oak,
			TRIM
		)
	end

	-- A recessed dark lining, open brass rim and a bath sheet resting over
	-- the front lip distinguish the return from the fresh rolled towels.
	local bin = N.model(group, "UsedTowels")
	local u, v, h, w, d = -48.13, -24.30, 0.91, 0.87, 0.62
	local base = A.at(bin, u, v, 180)
	A.edge(base, "Foot", TOE, 0, 0, w - 2 * TOE, d - 2 * TOE, W.floor, TOE, P.Fin)
	Form.bowl(bin, "Liner", u, v, w - 2 * BOARD, d - 2 * BOARD, TOE, h - GAP, 0, TOE, BOARD, P.Grate, {})
	Form.rim(bin, "Mouth", u, v, w, d, h - GAP, h, 0, TOE, 2 * BOARD, P.Brass, TRIM)
	for _, sign in W.sides do
		A.edge(base, "Stave", GAP / 2, sign * (w - BOARD) / 2, 0, BOARD, d - 2 * BOARD, TOE, h - GAP, P.Walnut)
		for i = -4, 4 do
			local step = (w - BOARD) / 9
			A.edge(base, "Stave", GAP / 2, i * step, sign * (d - BOARD) / 2, step - GAP / 2, BOARD, TOE, h - GAP, P.Oak)
		end
	end
	local cloth = 0.29
	for i = 1, 3 do
		local top = h - TOE - (3 - i) * 0.12
		local bottom = if i == 1 then TOE + BOARD else top - 0.12
		Form.rounded(bin, "Gather", u, v, w - 5 * BOARD, d - 5 * BOARD, bottom, top, i * 2 - 4, TOE, P.Fabric, TRIM)
	end
	A.edge(base, "FoldOver", GAP, 0, d / 2 - TOE, cloth, 2 * TOE + 2 * GAP, h, h + GAP, P.OatmealLinen, TRIM)
	for _, side in W.sides do
		local at = d / 2 - TOE + side * (TOE + GAP / 2)
		local low = if side > 0 then h - 0.29 else h - TOE
		A.face(base, "Drape", GAP, 0, at, cloth, GAP, low, h, P.OatmealLinen, TRIM)
	end
	A.face(base, "Selvedge", GAP / 2, 0, d / 2 + GAP * 1.25, cloth, GAP / 2, h - 0.25, h - 0.22, P.TealVelvet, TRIM)
	return group
end

local function build(parent: Instance)
	windowBay(parent)
	beds(parent)
	fernBed(parent)
	evening(parent)
	changing(parent)
end

-- Install the same dry furniture into the existing courts in Edit.
local seating: { [string]: (Instance) -> () } = table.freeze({
	[SPA] = beds,
	[COURT] = teaSeats,
	[ARRIVAL] = arrivalSeats,
	[EVENING] = eveningSeats,
})
return table.freeze({ build = build, arrival = ARRIVAL, seating = seating, changing = changing, bays = CHANGE })
